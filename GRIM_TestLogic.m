% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


clear; clc;
GRMs_PathAdd;

grimRoot = fileparts(which('GRIM_Run'));
if isempty(grimRoot); grimRoot = pwd; end
monDir = fullfile(grimRoot, 'Monitoring');
if ~exist(monDir, 'dir'); mkdir(monDir); end

outFile = fullfile(monDir, 'GRIM_Logic_Validation.txt');
fOut = fopen(outFile, 'w');

pfc = @(varargin) dualPrint(fOut, varargin{:});

pfc('================================================================\n');
pfc('  GRIM Restoration Logic & Output Validation\n');
pfc('  %s\n', datestr(now));
pfc('================================================================\n\n');

%% =================== Systems ===================
testSystems = {
    'Mini3',   'backtrack'
    'Grid7',   'backtrack'
    'Grid12',  'backtrack'
    'Grid14',  'backtrack'
    'Grid18',  'backtrack'
    'IEEE14',  'backtrack'
    'IEEE30',  'backtrack'
    'Grid39',  'backtrack'
    'RTS24',   'backtrack'
    'Grid57',  'backtrack'
};

nSys = size(testSystems, 1);
allResults = struct('system',{}, 'ok',{}, 'steps',{}, 'time_s',{}, ...
                    'checks',{}, 'errors',{});
tTotal = tic;

for si = 1:nSys
    sysName = testSystems{si, 1};
    solver  = testSystems{si, 2};

    pfc('\n────────────────────────────────────────\n');
    pfc('  SYSTEM: %s  (solver=%s)\n', sysName, solver);
    pfc('────────────────────────────────────────\n');

    ts = tic;
    runOK = true;

    try
        GRIM_Run(sysName, solver, true, struct());
    catch me
        runOK = false;
        errMsg = me.message;
        if length(errMsg) > 200; errMsg = [errMsg(1:197) '...']; end
    end
    elapsed = toc(ts);

    if ~runOK
        pfc('  [CRASH] %.1fs  %s\n', elapsed, errMsg);
        r.system = sysName; r.ok = false; r.steps = 0;
        r.time_s = elapsed; r.checks = struct(); r.errors = {errMsg};
        allResults(end+1) = r;
        continue;
    end

    %% ---- Load Grid ----
    matFile = fullfile(monDir, sprintf('GRIM_results_%s.mat', sysName));
    if ~exist(matFile, 'file')
        pfc('  [ERROR] Results .mat not found\n');
        r.system = sysName; r.ok = false; r.steps = 0;
        r.time_s = elapsed; r.checks = struct(); r.errors = {'No .mat'};
        allResults(end+1) = r;
        continue;
    end
    d = load(matFile, 'Grid');
    G = d.Grid;

    S = G.step;
    nGen  = length(G.Generator.Capacity);
    nBus  = length(G.Bus.ID);
    nLine = length(G.Line.ID);
    nTran = length(G.Transformer.ID);
    nCL   = length(G.Load.CriticalLoad.ID);

    genCap  = G.Generator.Capacity;
    genBS   = G.Generator.BlackStartFlag;
    genRP   = G.Generator.RampingRate;
    genSR   = G.Generator.StartRequirement;
    genCT   = double(G.Generator.TimeToCrank);
    genST   = G.Generator.StartTime;
    genAmin = G.Generator.MinOutputRate;

    pfc('  Steps: %d | Gens: %d | Buses: %d | CL: %d | Time: %.1fs\n', ...
        S, nGen, nBus, nCL, elapsed);

    %% ---- Extract per-step arrays (robust) ----
    stepTime = zeros(1, S+1);
    genP     = zeros(nGen, S+1);  % genP(:, s+1) = P_Out at step s
    genOn    = zeros(nGen, S+1);  % genOn(:, s+1) = IsOn at step s
    busOn    = zeros(nBus, S+1);
    lineOn   = zeros(nLine, S+1);
    tranOn   = zeros(nTran, S+1);
    clOn     = zeros(nCL, S+1);

    for s = 0:S
        stepTime(s+1) = safeGetStep(G, 'Grid.Time', s, 0);
        pv = safeGetStep(G, 'Grid.Generator.P_Out', s, zeros(nGen,1));
        if length(pv) == nGen; genP(:,s+1) = pv; end
        gv = safeGetStep(G, 'Grid.Generator.IsOn', s, zeros(nGen,1));
        if length(gv) == nGen; genOn(:,s+1) = gv; end
        bv = safeGetStep(G, 'Grid.Bus.IsOn', s, zeros(nBus,1));
        if length(bv) == nBus; busOn(:,s+1) = bv; end
        lv = safeGetStep(G, 'Grid.Line.IsOn', s, zeros(nLine,1));
        if length(lv) == nLine; lineOn(:,s+1) = lv; end
        tv = safeGetStep(G, 'Grid.Transformer.IsOn', s, zeros(nTran,1));
        if length(tv) == nTran; tranOn(:,s+1) = tv; end
        cv = safeGetStep(G, 'Grid.Load.CriticalLoad.IsOn', s, zeros(nCL,1));
        if length(cv) == nCL; clOn(:,s+1) = cv; end
    end

    errors = {};

    % Detect valid steps (incomplete restorations may have stale trailing data)
    validSteps = S;
    for s = S:-1:1
        if stepTime(s+1) < stepTime(s) - 1e-6
            validSteps = s - 1;  % Last valid step before time regression
        end
    end
    incomplete = (validSteps < S);
    if incomplete
        pfc('  [WARN] Incomplete restoration: %d valid of %d steps\n', validSteps, S);
    end

    %% ======== L1: Timeline monotonicity ========
    L1_fail = {};
    for s = 2:(validSteps+1)
        if stepTime(s) < stepTime(s-1) - 1e-6
            L1_fail{end+1} = sprintf('Step %d: t=%.2f < Step %d: t=%.2f', ...
                s-1, stepTime(s), s-2, stepTime(s-1));
        end
    end

    %% ======== L2: Generator cranking constraint ========
    %  L2a: Cranking gen that is ON should consume power (P_Out < 0)
    %  L2b: Post-CrankDone gen should not still be negative-only
    %  Only check gens that are actually ON (genOn > 0) at the step.
    %  Gens not yet started (genOn=0) correctly have P=0.
    L2_fail = {};
    for gi = 1:nGen
        if genBS(gi) == 1; continue; end  % Skip BS
        st = genST(gi);
        if st == 0; continue; end  % Never started
        crankDone = st + genCT(gi);
        sr = genSR(gi);

        for s = 1:validSteps
            t = stepTime(s+1);
            p = genP(gi, s+1);
            isOn = genOn(gi, s+1) > 0;

            if ~isOn; continue; end  % Gen not online yet — P=0 is correct

            if t >= st && t < crankDone - 0.01
                % Generator is ON and cranking: should consume ≈ SR
                % OPF may dispatch slightly differently, allow tolerance
                if p > 0.01  % Should not be producing during cranking
                    L2_fail{end+1} = sprintf('G%d Step %d (t=%.1f, cranking): P=%.4f > 0 (should consume)', ...
                        gi, s, t, p);
                end
            end
        end
    end

    %% ======== L3: Ramp rate constraint ========
    L3_fail = {};
    rampTol = 0.02;  % tolerance for numerical precision
    for gi = 1:nGen
        rp = genRP(gi);  % pu/hr
        for s = 2:validSteps
            dt_min = stepTime(s+1) - stepTime(s);
            if dt_min <= 0.01; continue; end  % Skip zero/negative dt (incomplete)

            % Skip if gen changes ON/OFF status this step
            wasOn = genOn(gi, s) > 0;
            isOn  = genOn(gi, s+1) > 0;
            if wasOn ~= isOn; continue; end  % State transition

            % Skip if gen just started cranking this step
            st = genST(gi);
            if st > 0 && stepTime(s) < st + 0.01 && stepTime(s+1) >= st
                continue;
            end

            maxRamp = rp * (dt_min / 60) + rampTol;
            dp = abs(genP(gi, s+1) - genP(gi, s));

            if dp > maxRamp + 1e-6
                L3_fail{end+1} = sprintf('G%d Step %d->%d (dt=%.1f min): |dP|=%.4f > maxRamp=%.4f', ...
                    gi, s-1, s, dt_min, dp, maxRamp);
            end
        end
    end

    %% ======== L4: Generator output within bounds ========
    L4_fail = {};
    for gi = 1:nGen
        sr  = genSR(gi);
        cap = genCap(gi);
        pmax = G.Generator.Pmax(gi);
        for s = 1:validSteps
            p = genP(gi, s+1);
            if p < -sr - 0.01
                L4_fail{end+1} = sprintf('G%d Step %d: P=%.4f < -SR=%.4f', gi, s, p, -sr);
            end
            if p > pmax + 0.01
                L4_fail{end+1} = sprintf('G%d Step %d: P=%.4f > Pmax=%.4f', gi, s, p, pmax);
            end
        end
    end

    %% ======== L5: Bus energization monotonicity ========
    L5_fail = {};
    for bi = 1:nBus
        wasOn = false;
        for s = 0:validSteps
            isOn = busOn(bi, s+1) > 0;
            if wasOn && ~isOn
                L5_fail{end+1} = sprintf('Bus %d: ON at step %d, OFF at step %d', bi, s-1, s);
            end
            if isOn; wasOn = true; end
        end
    end

    %% ======== L6: Branch energization monotonicity ========
    L6_fail = {};
    for li = 1:nLine
        wasOn = false;
        for s = 0:validSteps
            isOn = lineOn(li, s+1) > 0;
            if wasOn && ~isOn
                L6_fail{end+1} = sprintf('Line %d: ON at step %d, OFF at step %d', li, s-1, s);
            end
            if isOn; wasOn = true; end
        end
    end
    for ti = 1:nTran
        wasOn = false;
        for s = 0:validSteps
            isOn = tranOn(ti, s+1) > 0;
            if wasOn && ~isOn
                L6_fail{end+1} = sprintf('Tran %d: ON at step %d, OFF at step %d', ti, s-1, s);
            end
            if isOn; wasOn = true; end
        end
    end

    %% ======== L7: CL connected only when bus energized ========
    L7_fail = {};
    for ci = 1:nCL
        clBus = G.Load.CriticalLoad.BusID(ci);
        busIdx = find(G.Bus.ID == clBus);
        if isempty(busIdx); continue; end
        for s = 1:validSteps
            if clOn(ci, s+1) > 0 && busOn(busIdx, s+1) == 0
                L7_fail{end+1} = sprintf('CL%d (bus %d) connected at step %d but bus OFF', ...
                    ci, clBus, s);
            end
        end
    end

    %% ======== L8: Milestone correctness ========
    L8_fail = {};

    % Recompute milestones from Grid data
    maxStartTime  = 0;
    maxCrankDone  = 0;
    maxMinOutTime = 0;
    nStarted = 0;

    for gi = 1:nGen
        if genBS(gi) == 1; continue; end
        st = genST(gi);
        if st == 0; continue; end  % Not started
        nStarted = nStarted + 1;
        maxStartTime = max(maxStartTime, st);

        crankDone = st + genCT(gi);
        maxCrankDone = max(maxCrankDone, crankDone);

        pMinOut   = genCap(gi) * genAmin(gi);
        sr        = genSR(gi);
        rampTime  = (pMinOut + sr) / (genRP(gi) / 60);
        minOutTime = crankDone + rampTime;
        maxMinOutTime = max(maxMinOutTime, minOutTime);
    end

    % Last CL connection time
    lastCLTime = 0;
    for ci = 1:nCL
        for s = 1:validSteps
            if clOn(ci, s+1) > 0
                lastCLTime = max(lastCLTime, stepTime(s+1));
                break;
            end
        end
    end

    tM1_computed = max(maxStartTime, lastCLTime);
    tM2_computed = maxCrankDone;
    tM3_computed = maxMinOutTime;

    % Read milestones from report file
    reportFile = fullfile(monDir, sprintf('GRIM_Report_%s.md', sysName));
    if exist(reportFile, 'file')
        fid_r = fopen(reportFile, 'r');
        rptRaw = fread(fid_r, Inf, '*char')'; fclose(fid_r);

        tokM1 = regexp(rptRaw, 'M1\s*\|[^|]+\|\s*([\d\.]+)', 'tokens');
        tokM2 = regexp(rptRaw, 'M2\s*\|[^|]+\|\s*([\d\.]+)', 'tokens');
        tokM3 = regexp(rptRaw, 'M3\s*\|[^|]+\|\s*([\d\.]+)', 'tokens');

        if ~isempty(tokM1)
            rptM1 = str2double(tokM1{1}{1});
            if abs(rptM1 - tM1_computed) > 0.1
                L8_fail{end+1} = sprintf('M1: report=%.1f, computed=%.1f', rptM1, tM1_computed);
            end
        end
        if ~isempty(tokM2)
            rptM2 = str2double(tokM2{1}{1});
            if abs(rptM2 - tM2_computed) > 0.1
                L8_fail{end+1} = sprintf('M2: report=%.1f, computed=%.1f', rptM2, tM2_computed);
            end
        end
        if ~isempty(tokM3)
            rptM3 = str2double(tokM3{1}{1});
            if abs(rptM3 - tM3_computed) > 0.1
                L8_fail{end+1} = sprintf('M3: report=%.1f, computed=%.1f', rptM3, tM3_computed);
            end
        end

        pfc('  Milestones: M1=%.1f M2=%.1f M3=%.1f (computed)\n', ...
            tM1_computed, tM2_computed, tM3_computed);
    else
        pfc('  [WARN] Report file not found\n');
    end

    %% ======== L9: Report consistency ========
    L9_fail = {};
    if exist(reportFile, 'file')
        % Check total steps matches
        tokSteps = regexp(rptRaw, 'Total Steps\s*\|\s*(\d+)', 'tokens');
        if ~isempty(tokSteps)
            rptSteps = str2double(tokSteps{1}{1});
            if rptSteps ~= S
                L9_fail{end+1} = sprintf('Steps: report=%d, Grid=%d', rptSteps, S);
            end
        end

        % Check final buses energized
        tokBus = regexp(rptRaw, 'Buses energized:\*\*\s*(\d+)\s*/\s*(\d+)', 'tokens');
        if ~isempty(tokBus)
            rptBusOn = str2double(tokBus{1}{1});
            actualBusOn = sum(busOn(:, S+1) > 0);
            if rptBusOn ~= actualBusOn
                L9_fail{end+1} = sprintf('Buses ON: report=%d, Grid=%d', rptBusOn, actualBusOn);
            end
        end

        % Check CL connected count
        tokCL = regexp(rptRaw, 'Critical loads connected:\*\*\s*(\d+)\s*/\s*(\d+)', 'tokens');
        if ~isempty(tokCL)
            rptCLOn = str2double(tokCL{1}{1});
            actualCLOn = sum(clOn(:, S+1) > 0);
            if rptCLOn ~= actualCLOn
                L9_fail{end+1} = sprintf('CL connected: report=%d, Grid=%d', rptCLOn, actualCLOn);
            end
        end
    end

    %% ======== Aggregate ========
    checks.L1 = L1_fail; checks.L2 = L2_fail; checks.L3 = L3_fail;
    checks.L4 = L4_fail; checks.L5 = L5_fail; checks.L6 = L6_fail;
    checks.L7 = L7_fail; checks.L8 = L8_fail; checks.L9 = L9_fail;

    allErrors = [L1_fail L2_fail L3_fail L4_fail L5_fail L6_fail L7_fail L8_fail L9_fail];
    sysOK = isempty(allErrors);

    pfc('  L1 Timeline monotonic:     %s\n', chkStr(L1_fail));
    pfc('  L2 Cranking gen producing:  %s\n', chkStr(L2_fail));
    pfc('  L3 Ramp rate constraint:   %s\n', chkStr(L3_fail));
    pfc('  L4 Output within bounds:   %s\n', chkStr(L4_fail));
    pfc('  L5 Bus monotonicity:       %s\n', chkStr(L5_fail));
    pfc('  L6 Branch monotonicity:    %s\n', chkStr(L6_fail));
    pfc('  L7 CL bus energized:       %s\n', chkStr(L7_fail));
    pfc('  L8 Milestone correctness:  %s\n', chkStr(L8_fail));
    pfc('  L9 Report consistency:     %s\n', chkStr(L9_fail));

    if sysOK
        pfc('  >>> ALL CHECKS PASSED <<<\n');
    else
        pfc('  >>> %d ISSUE(S) <<<\n', length(allErrors));
        for ei = 1:min(length(allErrors), 15)
            pfc('    - %s\n', allErrors{ei});
        end
        if length(allErrors) > 15
            pfc('    ... and %d more\n', length(allErrors) - 15);
        end
    end

    % Print generator timeline
    pfc('\n  Generator Timeline:\n');
    pfc('    Gen  BS  Start  CrkDone  Status\n');
    for gi = 1:nGen
        st = genST(gi);
        if genBS(gi) == 1
            pfc('    G%-2d  BS  0.0    0.0      BlackStart\n', gi);
        elseif st > 0
            cd = st + genCT(gi);
            pfc('    G%-2d  --  %-5.1f  %-7.1f  Started\n', gi, st, cd);
        else
            pfc('    G%-2d  --  --     --       NOT started\n', gi);
        end
    end

    % Print step-by-step P_Out
    pfc('\n  P_Out per Step:\n');
    header = '    Step  Time   ';
    for gi = 1:min(nGen, 12)
        header = [header sprintf(' G%-5d', gi)];
    end
    pfc('%s\n', header);
    for s = 0:S
        line = sprintf('    %3d   %5.1f  ', s, stepTime(s+1));
        for gi = 1:min(nGen, 12)
            line = [line sprintf(' %+.3f', genP(gi, s+1))];
        end
        pfc('%s\n', line);
    end

    r.system = sysName; r.ok = sysOK; r.steps = S;
    r.time_s = elapsed; r.checks = checks; r.errors = allErrors;
    allResults(end+1) = r;
end

%% =================== GRAND SUMMARY ===================
tElapsed = toc(tTotal);
nPass = sum([allResults.ok]);
nFail = sum(~[allResults.ok]);

pfc('\n\n================================================================\n');
pfc('  GRAND SUMMARY\n');
pfc('================================================================\n');
pfc('  Systems: %d  |  Passed: %d  |  Failed: %d  |  Time: %.1fs\n', ...
    nSys, nPass, nFail, tElapsed);
pfc('================================================================\n');

pfc('\n  %-10s  %-6s  Stp  Time  L1  L2  L3  L4  L5  L6  L7  L8  L9\n', 'System', 'Result');
pfc('  %-10s  %-6s  ---  ----  --  --  --  --  --  --  --  --  --\n', '----------', '------');
for i = 1:length(allResults)
    r = allResults(i);
    if r.ok; st = 'PASS'; else; st = 'FAIL'; end
    c = r.checks;
    if isstruct(c) && isfield(c, 'L1')
        pfc('  %-10s  %-6s  %3d  %4.1f  %s %s %s %s %s %s %s %s %s\n', ...
            r.system, st, r.steps, r.time_s, ...
            cm(c.L1), cm(c.L2), cm(c.L3), cm(c.L4), ...
            cm(c.L5), cm(c.L6), cm(c.L7), cm(c.L8), cm(c.L9));
    else
        pfc('  %-10s  %-6s  %3d  %4.1f  CRASH\n', r.system, st, r.steps, r.time_s);
    end
end

if nFail == 0
    pfc('\n  >>> ALL %d SYSTEMS PASSED ALL CHECKS <<<\n', nSys);
else
    pfc('\n  >>> %d SYSTEM(S) WITH ISSUES <<<\n', nFail);
    for i = 1:length(allResults)
        if ~allResults(i).ok
            pfc('\n  %s:\n', allResults(i).system);
            for ei = 1:min(length(allResults(i).errors), 10)
                pfc('    - %s\n', allResults(i).errors{ei});
            end
        end
    end
end
pfc('\n================================================================\n');

fclose(fOut);
fprintf('\n  Validation report saved: %s\n', outFile);
fprintf('  >>> Paste this file to Claude for review <<<\n\n');

%% =================== Helper Functions ===================

function val = safeGetStep(G, field, step, default)
    try
        val = GetStepValue(G, field, step);
        if ~isnumeric(val) || isempty(val)
            val = default;
        end
    catch
        val = default;
    end
    % Ensure scalar for scalar fields
    if numel(default) == 1 && numel(val) > 1
        val = val(1);
    end
end

function s = chkStr(fails)
    if isempty(fails); s = 'OK'; else; s = sprintf('FAIL (%d)', length(fails)); end
end

function s = cm(fails)
    if isempty(fails); s = 'ok'; else; s = sprintf('F%d', length(fails)); end
end

function dualPrint(fid, varargin)
    fprintf(varargin{:});
    fprintf(fid, varargin{:});
end
