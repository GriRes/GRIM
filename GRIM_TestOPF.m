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

outFile = fullfile(monDir, 'GRIM_OPF_Validation.txt');
fOut = fopen(outFile, 'w');

pf = @(varargin) fprintf(fOut, varargin{:});
pfc = @(varargin) dualPrint(fOut, varargin{:});

pfc('================================================================\n');
pfc('  GRIM OPF / FixB Deep Validation\n');
pfc('  %s\n', datestr(now));
pfc('================================================================\n\n');

%% =================== Systems to test ===================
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
    runErr = '';

    % Clean opf_diag before run
    diagFile = fullfile(monDir, 'opf_diag.txt');
    if exist(diagFile, 'file'); delete(diagFile); end

    try
        GRIM_Run(sysName, solver, true, struct());
    catch me
        runOK = false;
        runErr = me.message;
        if length(runErr) > 200; runErr = [runErr(1:197) '...']; end
    end
    elapsed = toc(ts);

    if ~runOK
        pfc('  [CRASH] %.1fs  %s\n', elapsed, runErr);
        r.system = sysName; r.ok = false; r.steps = 0;
        r.time_s = elapsed; r.checks = struct(); r.errors = {runErr};
        allResults(end+1) = r;
        continue;
    end

    %% ---- Load Grid results ----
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

    nSteps   = G.step;
    nGen     = length(G.Generator.Capacity);
    genSR    = G.Generator.StartRequirement;
    genCrank = double(G.Generator.TimeToCrank);
    genST    = G.Generator.StartTime;
    genBS    = G.Generator.BlackStartFlag;

    errors = {};

    %% ======== CHECK 1 & 2: Parse opf_diag.txt ========
    chk1_fail = {};  % post-CrankDone cranking
    chk2_fail = {};  % FixB modified Active gen
    chk3_fail = {};  % BS Pmin != 0

    % Build step time array from Grid (robust for incomplete restorations)
    stepTimes = zeros(1, nSteps+1);  % step 0..nSteps
    for ss = 0:nSteps
        try
            val = GetStepValue(G, 'Grid.Time', ss);
            if isscalar(val)
                stepTimes(ss+1) = val;
            else
                stepTimes(ss+1) = 0;
            end
        catch
            stepTimes(ss+1) = 0;
        end
    end

    if exist(diagFile, 'file')
        fid = fopen(diagFile, 'r');
        raw = fread(fid, Inf, '*char')'; fclose(fid);
        lines = strsplit(raw, {'\n', '\r'});

        for li = 1:length(lines)
            ln = strtrim(lines{li});

            % CHECK 1: Find "Crank gen N" lines in OPF headers
            % Pattern: "Crank  gen N: bus=B Pnow=... (fixed load)"
            tok = regexp(ln, 'Crank\s+gen\s+(\d+):\s+bus=(\d+)\s+Pnow=([\-\d\.]+)', 'tokens');
            if ~isempty(tok)
                gid = str2double(tok{1}{1});
                % Find which step this belongs to
                stepNum = findLastStep(lines, li);
                if stepNum > 0 && stepNum <= nSteps
                    stepTime = stepTimes(stepNum + 1);  % +1 for 0-indexed
                    crankDone = genST(gid) + genCrank(gid);
                    if ~isnan(crankDone) && stepTime > crankDone + 0.01
                        msg = sprintf('Step %d (t=%.1f): G%d classified Crank but CrankDone=%.1f', ...
                            stepNum, stepTime, gid, crankDone);
                        chk1_fail{end+1} = msg;
                    end
                end
            end

            % CHECK 2: FixB modified on OPF-Active gen
            tok2 = regexp(ln, 'gen\s+(\d+):\s+P_traj=([\-\d\.]+),\s+P_old=([\-\d\.]+)\s*->\s*P_new=([\-\d\.]+)\s*\[MODIFIED\]', 'tokens');
            if ~isempty(tok2)
                gid = str2double(tok2{1}{1});
                % Check if this gen was OPF-Active (search backward for OPF block)
                wasActive = checkIfActive(lines, li, gid);
                if wasActive
                    stepNum = findLastStep(lines, li);
                    msg = sprintf('Step %d: FixB [MODIFIED] G%d but it was OPF-Active', stepNum, gid);
                    chk2_fail{end+1} = msg;
                end
            end

            % CHECK 3: BS gen Pmin > 0 at Step 1
            tok3 = regexp(ln, 'Active\s+gen\s+(\d+):\s+bus=\d+\s+Pmin=([\-\d\.]+)', 'tokens');
            if ~isempty(tok3)
                gid = str2double(tok3{1}{1});
                pmin = str2double(tok3{1}{2});
                if genBS(gid) == 1
                    stepNum = findLastStep(lines, li);
                    if stepNum == 1 && pmin > 0.001
                        msg = sprintf('Step %d: BS gen G%d has Pmin=%.4f (should be ~0)', stepNum, gid, pmin);
                        chk3_fail{end+1} = msg;
                    end
                end
            end
        end
    else
        errors{end+1} = 'opf_diag.txt not found';
    end

    %% ======== CHECK 4: Mismatch per step ========
    chk4_fail = {};
    hitsFile = fullfile(monDir, 'HITS_log.txt');
    if exist(hitsFile, 'file')
        fid = fopen(hitsFile, 'r');
        hitsRaw = fread(fid, Inf, '*char')'; fclose(fid);
        % Find all Mismatch values
        tokM = regexp(hitsRaw, 'Mismatch=([\-\d\.]+)\s*pu', 'tokens');
        for mi = 1:length(tokM)
            mm = str2double(tokM{mi}{1});
            if abs(mm) > 0.15
                msg = sprintf('Step %d: Mismatch=%.4f pu (>0.15)', mi, mm);
                chk4_fail{end+1} = msg;
            end
        end
    end

    %% ======== CHECK 5: OPF success ========
    chk5_fail = {};
    if exist(diagFile, 'file')
        tokS = regexp(raw, '\[OPF\]\s+success\s*=\s*(\d+)', 'tokens');
        for oi = 1:length(tokS)
            if str2double(tokS{oi}{1}) ~= 1
                msg = sprintf('OPF call %d failed', oi);
                chk5_fail{end+1} = msg;
            end
        end
    end

    %% ======== CHECK 6: Voltage ========
    chk6_fail = {};
    if exist(diagFile, 'file')
        tokV = regexp(raw, 'Vmin=([\d\.]+)\s*\(bus\s+\d+\)\s+Vmax=([\d\.]+)', 'tokens');
        for vi = 1:length(tokV)
            vmin = str2double(tokV{vi}{1});
            vmax = str2double(tokV{vi}{2});
            if vmin < 0.85
                msg = sprintf('OPF %d: Vmin=%.4f < 0.85', vi, vmin);
                chk6_fail{end+1} = msg;
            end
            if vmax > 1.15
                msg = sprintf('OPF %d: Vmax=%.4f > 1.15', vi, vmax);
                chk6_fail{end+1} = msg;
            end
        end
    end

    %% ======== Aggregate ========
    checks.chk1 = chk1_fail;
    checks.chk2 = chk2_fail;
    checks.chk3 = chk3_fail;
    checks.chk4 = chk4_fail;
    checks.chk5 = chk5_fail;
    checks.chk6 = chk6_fail;

    allErrors = [chk1_fail chk2_fail chk3_fail chk4_fail chk5_fail chk6_fail errors];
    sysOK = isempty(allErrors);

    % Print results
    pfc('  Steps: %d  |  Time: %.1fs\n', nSteps, elapsed);
    pfc('  CHK1 Post-CrankDone Crank:   %s\n', chkStr(chk1_fail));
    pfc('  CHK2 FixB Active Override:    %s\n', chkStr(chk2_fail));
    pfc('  CHK3 BS Gen Pmin=0:           %s\n', chkStr(chk3_fail));
    pfc('  CHK4 Mismatch < 0.15:         %s\n', chkStr(chk4_fail));
    pfc('  CHK5 All OPF Success:         %s\n', chkStr(chk5_fail));
    pfc('  CHK6 Voltage Bounds:          %s\n', chkStr(chk6_fail));

    if sysOK
        pfc('  >>> ALL CHECKS PASSED <<<\n');
    else
        pfc('  >>> %d ISSUE(S) <<<\n', length(allErrors));
        for ei = 1:length(allErrors)
            pfc('    - %s\n', allErrors{ei});
        end
    end

    % Print OPF step summary from diag
    if exist(diagFile, 'file')
        pfc('\n  OPF Step Summary:\n');
        tokStep = regexp(raw, '\[OPF\]\s+Step\s+(\d+)\s+\|\s+target\s+(\w+\s*\d+)\s+\(bus\s+(\d+)\)\s+\|\s+(\d+)\s+active,\s+(\d+)\s+cranking,\s+(\d+)\s+loads', 'tokens');
        for ti = 1:length(tokStep)
            t = tokStep{ti};
            pfc('    Step %s: target %s @bus%s | %s active, %s crank, %s loads\n', ...
                t{1}, strtrim(t{2}), t{3}, t{4}, t{5}, t{6});
        end
    end

    % Print FixB summary
    if exist(diagFile, 'file')
        pfc('\n  FixB Summary:\n');
        fixbLines = regexp(raw, '\[FixB\][^\n]+', 'match');
        for fi = 1:length(fixbLines)
            pfc('    %s\n', strtrim(fixbLines{fi}));
        end
        % Count MODIFIED
        nMod = length(regexp(raw, '\[MODIFIED\]'));
        pfc('    Total [MODIFIED]: %d\n', nMod);
    end

    % Print Power Balance summary from HITS_log
    if exist(hitsFile, 'file')
        pfc('\n  Power Balance per Step:\n');
        tokPB = regexp(hitsRaw, 'Power Balance: Gen=([\-\d\.]+)\s+DispLoad=([\-\d\.]+)\s+CriLoad=([\-\d\.]+)\s+Mismatch=([\-\d\.]+)', 'tokens');
        for pi = 1:length(tokPB)
            p = tokPB{pi};
            mm = str2double(p{4});
            flag = '';
            if abs(mm) > 0.15; flag = ' <<<'; end
            pfc('    Step %d: Gen=%.4f DL=%.4f CL=%.4f Mismatch=%.4f%s\n', ...
                pi, str2double(p{1}), str2double(p{2}), str2double(p{3}), mm, flag);
        end
    end

    r.system = sysName; r.ok = sysOK; r.steps = nSteps;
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

pfc('\n  %-10s  %-6s  Steps  Time   CHK1 CHK2 CHK3 CHK4 CHK5 CHK6\n', 'System', 'Result');
pfc('  %-10s  %-6s  -----  -----  ---- ---- ---- ---- ---- ----\n', '----------', '------');
for i = 1:length(allResults)
    r = allResults(i);
    if r.ok; st = 'PASS'; else; st = 'FAIL'; end
    c = r.checks;
    if isstruct(c) && isfield(c, 'chk1')
        pfc('  %-10s  %-6s  %3d    %4.1fs  %s %s %s %s %s %s\n', ...
            r.system, st, r.steps, r.time_s, ...
            chkMark(c.chk1), chkMark(c.chk2), chkMark(c.chk3), ...
            chkMark(c.chk4), chkMark(c.chk5), chkMark(c.chk6));
    else
        pfc('  %-10s  %-6s  %3d    %4.1fs  CRASH\n', ...
            r.system, st, r.steps, r.time_s);
    end
end

if nFail == 0
    pfc('\n  >>> ALL %d SYSTEMS PASSED ALL CHECKS <<<\n', nSys);
else
    pfc('\n  >>> %d SYSTEM(S) WITH ISSUES <<<\n', nFail);
    for i = 1:length(allResults)
        if ~allResults(i).ok
            pfc('\n  %s:\n', allResults(i).system);
            for ei = 1:length(allResults(i).errors)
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

function s = chkStr(fails)
    if isempty(fails)
        s = 'OK';
    else
        s = sprintf('FAIL (%d)', length(fails));
    end
end

function s = chkMark(fails)
    if isempty(fails); s = ' OK '; else; s = sprintf('F(%d)', length(fails)); end
end

function stepNum = findLastStep(lines, lineIdx)
    % Search backward for [OPF] Step N or [FixB] Step N
    stepNum = 0;
    for k = lineIdx:-1:max(1, lineIdx-50)
        tok = regexp(lines{k}, '\[(?:OPF|FixB)\]\s+Step\s+(\d+)', 'tokens');
        if ~isempty(tok)
            stepNum = str2double(tok{1}{1});
            return;
        end
    end
end

function wasActive = checkIfActive(lines, fixbLineIdx, genID)
    % Search backward in the SAME step's OPF block for "Active gen N"
    wasActive = false;
    pattern = sprintf('Active\\s+gen\\s+%d:', genID);
    for k = fixbLineIdx:-1:max(1, fixbLineIdx-40)
        if ~isempty(regexp(lines{k}, pattern, 'once'))
            wasActive = true;
            return;
        end
        % Stop if we hit a previous FixB block
        if ~isempty(regexp(lines{k}, '^\[FixB\]', 'once')) && k < fixbLineIdx
            return;
        end
    end
end

function dualPrint(fid, varargin)
    fprintf(varargin{:});
    fprintf(fid, varargin{:});
end
