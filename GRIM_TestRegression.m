% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later

function ok = GRIM_TestRegression(mode)
% GRIM_TestRegression  Cross-release regression harness with golden files
%
%   GRIM_TestRegression('golden')  — run all scenarios, write
%       Monitoring/regression_golden.csv (do this ONCE on a trusted build)
%   GRIM_TestRegression()          — run all scenarios, write
%       Monitoring/regression_current.csv, compare against golden,
%       print PASS/FAIL per scenario. Returns true if all pass.
%
%   Scenarios covered:
%     R01-R05  Standard full-blackout, backtrack solver
%     R06      Standard full-blackout, greedy solver
%     R07-R08  LEG (AIDC) systems, backtrack solver
%     R09      Partial-Blackout on Grid7 (buses/lines pre-energized)
%     R10      Validation mode on Grid7 (fixed user sequence)
%     R11      Grid39 backtrack, EnableFreqCheck=true, default RoCoFmax
%              (0.5 Hz/s) -- constraint pass path, expect freqBind=0
%     R12      Grid39 backtrack, EnableFreqCheck=true, RoCoFmax=0.1
%              (artificially tightened) -- constraint bind path, expect
%              freqBind>0. NOTE: at this system's initial condition
%              (single black-start unit), 0.1 Hz/s is tight enough to
%              reject every NBS crank candidate, so restoration deadlocks
%              at step 1 (INCOMPLETE) -- that deadlock is itself the
%              locked-in golden behavior for this scenario.
%     R13      Grid39 backtrack, EnableFreqCheck=true, RoCoFmax=0.20 --
%              experimentally determined during development by sweeping 0.30
%              down to 0.10 in steps of 0.05
%              sec.A): the first value where the constraint both binds
%              (freqBind>0) and restoration still completes normally.
%              Validates the "changes behavior but doesn't block" path,
%              distinct from R11 (never binds) and R12 (always deadlocks).
%     R14      IEEE30 backtrack, EnableFreqCheck=true, default RoCoFmax --
%              second system exercising a real (non-DefaultInertiaH) H
%              column, to rule out Grid39-only coincidence. ACTUAL behavior
%              observed: freqBind=1 (does NOT match R04's freqBind=0 as
%              originally hypothesized) -- IEEE30_gen.txt's synthetic H
%              allocation happens to make cl_1's pickup (0.33 pu) exceed
%              dP_allowed by a small margin at step 4, swapping cl_1/cl_2
%              order vs. R04. Restoration still completes in the same step
%              count; this is the constraint correctly doing its job given
%              the chosen H data, not a solver defect. Locked in as-is.
%     R15      Grid7DC backtrack, EnableFreqCheck=true, default RoCoFmax --
%              first combined run of LEG_PrepareStep's FreqCheck branch
%              with the ExecuteBDStep check point. Grid7DC_gen.txt
%              deliberately has NO H column (DefaultInertiaH fallback),
%              complementing R14's real-H coverage. Result: freqBind=0,
%              metrics identical to R07; LEG p_grid ramps monotonically
%              0->0.10 pu across steps 3-7, T_remain freezes once IsOn=1,
%              rho stays 0 (never cold-started) -- verified via
%              GRIM_PhysicsAsserts, no anomaly.
%     R16      Grid7FC backtrack, EnableFreqCheck=true -- Grid7FC is Grid7
%              with every unit set to H=5.0 s exactly (GridData/Grid7FC/),
%              chosen so step 1's dP_allowed has a closed-form hand-calc:
%              only gen 1 (BS, Capacity=1.50, H=5.0) is online at step 0,
%              so H_sys_kinetic = 5.0*1.50 = 7.5; with default
%              RoCoFmax=0.5, SysFreq=60, FreqMargin=0.8:
%                dP_allowed = 0.8 * 2*0.5*7.5/60 = 0.8 * 0.125 = 0.1000000000
%              Verified against Grid.FreqCheck.Step_1.dP_allowed to <1e-9
%              by a dedicated assertion below (hardcoded expected value,
%              never read from golden -- see local_r16_handcalc_check).
%
%   Metrics per scenario (numeric tolerance TOL):
%     nSteps, T_final (min), sumGenP_final, sumDLP_final, nCLon_final,
%     legDone (LEG systems: all LEGs fully reconnected 0/1),
%     legColdStarts (count of rho==1 at final step),
%     freqBind (count of steps where the RoCoF constraint rejected at
%     least one candidate; 0 for scenarios with EnableFreqCheck off or
%     comfortably inside the limit),
%     physOK (1 iff GRIM_PhysicsAsserts found zero violations on the
%     committed step sequence; independent of golden -- see Constraints/
%     GRIM_PhysicsAsserts.m)
%
%   NOTE: scenario definitions must remain untouched between golden and
%   current runs. Adding scenarios requires regenerating the golden file.

if nargin < 1, mode = 'compare'; end
TOL = 1e-6;

grimRoot = fileparts(which('GRIM_Run'));
monDir   = fullfile(grimRoot, 'Monitoring');
if ~exist(monDir, 'dir'), mkdir(monDir); end
goldFile = fullfile(monDir, 'regression_golden.csv');
currFile = fullfile(monDir, 'regression_current.csv');

%% ---- Scenario table ----
S = {};
% id, system, solver, configOverride
S{end+1} = {'R01', 'Grid7',    'backtrack', struct()};
S{end+1} = {'R02', 'Grid12',   'backtrack', struct()};
S{end+1} = {'R03', 'IEEE14',   'backtrack', struct()};
S{end+1} = {'R04', 'IEEE30',   'backtrack', struct()};
S{end+1} = {'R05', 'Grid39',   'backtrack', struct()};
S{end+1} = {'R06', 'Grid7',    'greedy',    struct()};
S{end+1} = {'R07', 'Grid7DC',  'backtrack', struct()};
S{end+1} = {'R08', 'IEEE30DC', 'backtrack', struct()};

% R09: Partial-Blackout on Grid7.
% NOTE: bus/line/transformer IDs below assume the bundled Grid7 data.
% Buses {1,2} energized via line 1, gen at bus 1 online.
pb = struct();
pb.Enable      = true;
pb.InitOnBuses = [1 2];
pb.InitOnLines = [1];
pb.InitOnTrans = [];
S{end+1} = {'R09', 'Grid7', 'backtrack', struct('PartialBlackout', pb)};

% R10: Validation mode on Grid7 with a fixed hand-made sequence.
% NOTE: gen/cl IDs assume the bundled Grid7 data (edit if data changes).
seq = struct('type', {}, 'id', {});
seq(1).type = 'gen'; seq(1).id = 2;
seq(2).type = 'gen'; seq(2).id = 3;
seq(3).type = 'cl';  seq(3).id = 1;
S{end+1} = {'R10', 'Grid7', 'validate', ...
    struct('UserSequence', seq, 'StopOnFail', false)};

% R11: Grid39 with frequency/RoCoF checking on, default RoCoFmax (0.5 Hz/s).
% Verifies the pass path -- Grid39's normal restoration stays comfortably
% inside the limit at every step, so this should behave like R05 with
% freqBind=0.
S{end+1} = {'R11', 'Grid39', 'backtrack', struct('EnableFreqCheck', true)};

% R12: Same system, RoCoFmax tightened to 0.1 Hz/s. Verifies the bind
% path -- see NOTE above the scenario list for why this specific value
% deadlocks Grid39 at step 1.
S{end+1} = {'R12', 'Grid39', 'backtrack', ...
    struct('EnableFreqCheck', true, 'RoCoFmax', 0.1)};

% R13: Grid39, RoCoFmax=0.20 -- binds (freqBind=2) but restoration still
% completes. See docstring above for the search that found this value.
S{end+1} = {'R13', 'Grid39', 'backtrack', ...
    struct('EnableFreqCheck', true, 'RoCoFmax', 0.20)};

% R14: IEEE30 with a real H column (IEEE30_gen.txt, 3.5-6.0s by capacity).
% See docstring above -- actual behavior (freqBind=1) differs from R04,
% locked in as observed.
S{end+1} = {'R14', 'IEEE30', 'backtrack', struct('EnableFreqCheck', true)};

% R15: Grid7DC, no H column (DefaultInertiaH fallback) -- first LEG x
% FreqCheck combination run. See docstring above.
S{end+1} = {'R15', 'Grid7DC', 'backtrack', struct('EnableFreqCheck', true)};

% R16: Grid7FC (Grid7 clone, all units H=5.0s) -- closed-form hand-calc
% target for Grid.FreqCheck.Step_1.dP_allowed. See docstring above.
S{end+1} = {'R16', 'Grid7FC', 'backtrack', struct('EnableFreqCheck', true)};

%% ---- Run all scenarios ----
nS = numel(S);
rows = cell(nS, 1);
runOK = true(nS, 1);

for k = 1:nS
    [id, sysName, solver, cfg] = S{k}{:};
    fprintf('\n================ [%s] %s / %s ================\n', ...
        id, sysName, solver);
    try
        GRIM_Run(sysName, solver, true, cfg);
        matFile = fullfile(monDir, sprintf('GRIM_results_%s.mat', sysName));
        d = load(matFile, 'Grid');  G = d.Grid;
        rows{k} = local_metrics(id, sysName, solver, G);

        if strcmp(id, 'R16')
            r16ok = local_r16_handcalc_check(G);
            if ~r16ok, runOK(k) = false; end
        end
    catch ME
        runOK(k) = false;
        fprintf(2, '[%s] RUN FAILED: %s\n', id, ME.message);
        rows{k} = sprintf('%s,%s,%s,RUN_FAILED,0,0,0,0,0,0,0,0', id, sysName, solver);
    end
end

%% ---- Write current CSV ----
fid = fopen(currFile, 'w');
fprintf(fid, 'id,system,solver,nSteps,T_final,sumGenP,sumDLP,nCLon,legDone,legCold,freqBind,physOK\n');
for k = 1:nS, fprintf(fid, '%s\n', rows{k}); end
fclose(fid);
fprintf('\nCurrent results written to %s\n', currFile);

%% ---- Golden mode: promote and exit ----
if strcmpi(mode, 'golden')
    copyfile(currFile, goldFile);
    fprintf('GOLDEN reference written to %s\n', goldFile);
    fprintf('Commit this file. Future runs will compare against it.\n');
    ok = all(runOK);
    return;
end

%% ---- Compare against golden ----
if ~exist(goldFile, 'file')
    fprintf(2, ['No golden file found. Run GRIM_TestRegression(''golden'') ' ...
        'once on a trusted build first.\n']);
    ok = false;
    return;
end

gold = local_read_csv(goldFile);
curr = local_read_csv(currFile);

nPass = 0; nFail = 0;
fprintf('\n================ REGRESSION SUMMARY ================\n');
for k = 1:nS
    id = S{k}{1};
    gi = find(strcmp({gold.id}, id), 1);
    ci = find(strcmp({curr.id}, id), 1);
    if isempty(gi)
        fprintf('  [%s] SKIP (not in golden — regenerate golden to include)\n', id);
        continue;
    end
    g = gold(gi); c = curr(ci);
    diffs = {};
    fields = {'nSteps','T_final','sumGenP','sumDLP','nCLon','legDone','legCold','freqBind','physOK'};
    for fi = 1:numel(fields)
        f = fields{fi};
        if abs(g.(f) - c.(f)) > TOL
            diffs{end+1} = sprintf('%s: %.6g -> %.6g', f, g.(f), c.(f)); %#ok<AGROW>
        end
    end
    if isempty(diffs) && runOK(k)
        fprintf('  [%s] PASS  (%s/%s)\n', id, c.system, c.solver);
        nPass = nPass + 1;
    else
        fprintf(2, '  [%s] FAIL  (%s/%s)  %s\n', id, c.system, c.solver, ...
            strjoin(diffs, '; '));
        nFail = nFail + 1;
    end
end
fprintf('====================================================\n');
fprintf('  %d passed, %d failed (tolerance %.0e)\n', nPass, nFail, TOL);
ok = (nFail == 0) && all(runOK);
end

%% ================= helpers =================
function row = local_metrics(id, sysName, solver, G)
sN  = G.step;
T   = GetStepValue(G, 'Grid.Time', sN);
if isempty(T)
    % G.step was attempted but never committed (e.g. restoration deadlocked
    % and backtrack/greedy gave up before writing this step's values) --
    % report metrics as of the last step that actually committed.
    sN = sN - 1;
    T  = GetStepValue(G, 'Grid.Time', sN);
end
gp  = GetStepValue(G, 'Grid.Generator.P_Out', sN);
dlp = GetStepValue(G, 'Grid.Load.DispatchableLoad.P_Out', sN);
cl  = GetStepValue(G, 'Grid.Load.CriticalLoad.IsOn', sN);

legDone = 0; legCold = 0;
if isfield(G.Load, 'LEG') && ~isempty(G.Load.LEG.ID)
    pg  = GetStepValue(G, 'Grid.Load.LEG.p_grid', sN);
    rho = GetStepValue(G, 'Grid.Load.LEG.rho',    sN);
    legDone = double(all(pg >= G.Load.LEG.P_nom - 1e-8));
    legCold = sum(rho == 1);
end

freqBind = 0;
if isfield(G, 'FreqCheck_BindCount')
    freqBind = G.FreqCheck_BindCount;
end

[physOKbool, physFailures] = GRIM_PhysicsAsserts(G);
physOK = double(physOKbool);
if ~physOKbool
    fprintf(2, '  [%s] PhysicsAsserts FAILED (%d violation(s)):\n', id, length(physFailures));
    for pi = 1:length(physFailures)
        fprintf(2, '    - %s\n', physFailures{pi});
    end
end

row = sprintf('%s,%s,%s,%d,%.6f,%.6f,%.6f,%d,%d,%d,%d,%d', ...
    id, sysName, solver, sN, T, sum(gp), sum(dlp), sum(cl > 0), ...
    legDone, legCold, freqBind, physOK);
end

function rec = local_read_csv(fname)
fid = fopen(fname, 'r');
header = fgetl(fid); %#ok<NASGU>
rec = struct('id',{},'system',{},'solver',{},'nSteps',{},'T_final',{}, ...
    'sumGenP',{},'sumDLP',{},'nCLon',{},'legDone',{},'legCold',{},'freqBind',{},'physOK',{});
while true
    ln = fgetl(fid);
    if ~ischar(ln), break; end
    p = strsplit(ln, ',');
    if numel(p) < 10, continue; end
    r.id = p{1}; r.system = p{2}; r.solver = p{3};
    if strcmp(p{4}, 'RUN_FAILED')
        r.nSteps = -1; r.T_final = -1; r.sumGenP = -1; r.sumDLP = -1;
        r.nCLon = -1; r.legDone = -1; r.legCold = -1; r.freqBind = -1; r.physOK = -1;
    else
        r.nSteps  = str2double(p{4});  r.T_final = str2double(p{5});
        r.sumGenP = str2double(p{6});  r.sumDLP  = str2double(p{7});
        r.nCLon   = str2double(p{8});  r.legDone = str2double(p{9});
        r.legCold = str2double(p{10});
        if numel(p) >= 11
            r.freqBind = str2double(p{11});
        else
            r.freqBind = 0;  % pre-freqBind golden format (10 columns)
        end
        if numel(p) >= 12
            r.physOK = str2double(p{12});
        else
            r.physOK = 1;  % pre-physOK golden format (11 columns)
        end
    end
    rec(end+1) = r; %#ok<AGROW>
end
fclose(fid);
end

function ok = local_r16_handcalc_check(G)
% local_r16_handcalc_check  R16 dedicated assertion (independent of golden)
%
%   Grid7FC: all 4 units H=5.0s. At step 1 only gen 1 (BS, Capacity=1.50,
%   H=5.0) is online, so H_sys_kinetic = 5.0*1.50 = 7.5. With default
%   RoCoFmax=0.5, SysFreq=60, FreqMargin=0.8:
%     dP_allowed = FreqMargin * 2*RoCoFmax*H_sys_kinetic/SysFreq
%                = 0.8 * 2*0.5*7.5/60 = 0.8 * 0.125 = 0.1
%   This expected value is hardcoded here -- it never comes from golden.
TOL = 1e-9;
EXPECTED_DP_ALLOWED = 0.1;

fc1 = GetStepValue(G, 'Grid.FreqCheck', 1);
if isempty(fc1)
    fprintf(2, '  [R16] HANDCALC FAILED: Grid.FreqCheck.Step_1 does not exist.\n');
    ok = false;
    return;
end

diffVal = abs(fc1.dP_allowed - EXPECTED_DP_ALLOWED);
if diffVal < TOL
    fprintf('  [R16] HANDCALC OK: dP_allowed=%.10f matches hand calc %.10f (diff=%.2e)\n', ...
        fc1.dP_allowed, EXPECTED_DP_ALLOWED, diffVal);
    ok = true;
else
    fprintf(2, '  [R16] HANDCALC FAILED: dP_allowed=%.10f vs expected %.10f (diff=%.2e > %.0e)\n', ...
        fc1.dP_allowed, EXPECTED_DP_ALLOWED, diffVal, TOL);
    ok = false;
end
end
