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

outFile = fullfile(monDir, 'GRIM_TestSuite_Report.txt');
fOut = fopen(outFile, 'w');
pfc = @(varargin) dualPrint(fOut, varargin{:});

pfc('================================================================\n');
pfc('  GRIM Comprehensive Restoration Test Suite\n');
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
allResults = struct('system',{}, 'complete',{}, 'steps',{}, 'time_s',{}, ...
                    'nErr',{}, 'nWarn',{}, 'findings',{});
tTotal = tic;

for si = 1:nSys
    sysName = testSystems{si, 1};
    solver  = testSystems{si, 2};

    pfc('\n========================================\n');
    pfc('  SYSTEM: %s\n', sysName);
    pfc('========================================\n');

    ts = tic;
    try
        GRIM_Run(sysName, solver, true, struct());
        runOK = true;
    catch me
        runOK = false;
        errMsg = me.message;
        if length(errMsg) > 200; errMsg = [errMsg(1:197) '...']; end
    end
    elapsed = toc(ts);

    if ~runOK
        pfc('  [CRASH] %.1fs  %s\n', elapsed, errMsg);
        allResults(end+1) = struct('system',sysName, 'complete',false, ...
            'steps',0, 'time_s',elapsed, 'nErr',1, 'nWarn',0, ...
            'findings',{{sprintf('ERR CRASH: %s', errMsg)}});
        continue;
    end

    %% ---- Load Grid ----
    matFile = fullfile(monDir, sprintf('GRIM_results_%s.mat', sysName));
    if ~exist(matFile, 'file')
        pfc('  [ERROR] No .mat file\n');
        allResults(end+1) = struct('system',sysName, 'complete',false, ...
            'steps',0, 'time_s',elapsed, 'nErr',1, 'nWarn',0, ...
            'findings',{{'ERR: No results file'}});
        continue;
    end
    d = load(matFile, 'Grid'); G = d.Grid;

    S     = G.step;
    nGen  = length(G.Generator.Capacity);
    nBus  = length(G.Bus.ID);
    nLine = length(G.Line.ID);
    nTran = length(G.Transformer.ID);
    nCL   = length(G.Load.CriticalLoad.ID);
    nDL   = length(G.Load.DispatchableLoad.ID);

    genCap  = G.Generator.Capacity;
    genBS   = G.Generator.BlackStartFlag;
    genRP   = G.Generator.RampingRate;
    genSR   = G.Generator.StartRequirement;
    genCT   = double(G.Generator.TimeToCrank);
    genST   = G.Generator.StartTime;
    genPmax = G.Generator.Pmax;
    genAmin = G.Generator.MinOutputRate;

    %% ---- Extract per-step arrays ----
    stepTime = zeros(1, S+1);
    genP     = zeros(nGen, S+1);
    genOn    = zeros(nGen, S+1);
    busOn    = zeros(nBus, S+1);
    lineOn   = zeros(nLine, S+1);
    tranOn   = zeros(nTran, S+1);
    clOn     = zeros(nCL, S+1);
    dlP      = zeros(nDL, S+1);
    dlOn     = zeros(nDL, S+1);

    for s = 0:S
        stepTime(s+1) = sg(G, 'Grid.Time', s, 0);
        pv = sg(G, 'Grid.Generator.P_Out', s, zeros(nGen,1));
        if numel(pv)==nGen; genP(:,s+1)=pv; end
        gv = sg(G, 'Grid.Generator.IsOn', s, zeros(nGen,1));
        if numel(gv)==nGen; genOn(:,s+1)=gv; end
        bv = sg(G, 'Grid.Bus.IsOn', s, zeros(nBus,1));
        if numel(bv)==nBus; busOn(:,s+1)=bv; end
        lv = sg(G, 'Grid.Line.IsOn', s, zeros(nLine,1));
        if numel(lv)==nLine; lineOn(:,s+1)=lv; end
        tv = sg(G, 'Grid.Transformer.IsOn', s, zeros(nTran,1));
        if numel(tv)==nTran; tranOn(:,s+1)=tv; end
        cv = sg(G, 'Grid.Load.CriticalLoad.IsOn', s, zeros(nCL,1));
        if numel(cv)==nCL; clOn(:,s+1)=cv; end
        dv = sg(G, 'Grid.Load.DispatchableLoad.P_Out', s, zeros(nDL,1));
        if numel(dv)==nDL; dlP(:,s+1)=dv; end
        ov = sg(G, 'Grid.Load.DispatchableLoad.IsOn', s, zeros(nDL,1));
        if numel(ov)==nDL; dlOn(:,s+1)=ov; end
    end

    % Detect valid steps (incomplete restorations)
    validS = S;
    for s = S:-1:1
        if stepTime(s+1) < stepTime(s) - 1e-6
            validS = s - 1;
        end
    end
    incomplete = (validS < S);

    findings = {};
    nErr = 0; nWarn = 0;

    %% =============== R: RESTORATION COMPLETENESS ===============

    % R1: All NBS generators started
    nbsIdx   = find(genBS == 0);
    nNBS     = length(nbsIdx);
    started  = sum(genST(nbsIdx) > 0);
    if started < nNBS
        findings{end+1} = sprintf('ERR  R1: %d/%d NBS gens started (missing: %s)', ...
            started, nNBS, mat2str(nbsIdx(genST(nbsIdx)==0)'));
        nErr = nErr + 1;
    end

    % R2: All CLs connected
    clFinal  = clOn(:, validS+1);
    clConn   = sum(clFinal > 0);
    if clConn < nCL
        missing = find(clFinal == 0)';
        findings{end+1} = sprintf('ERR  R2: %d/%d CLs connected (missing: %s)', ...
            clConn, nCL, mat2str(missing));
        nErr = nErr + 1;
    end

    restorationComplete = (started == nNBS) && (clConn == nCL);

    pfc('  Steps: %d | Gens: %d (BS:%d NBS:%d) | CL: %d | DL: %d\n', ...
        S, nGen, sum(genBS), nNBS, nCL, nDL);
    pfc('  Restoration: %s', iif(restorationComplete, 'COMPLETE', 'INCOMPLETE'));
    if incomplete; pfc(' (valid steps: %d/%d)', validS, S); end
    pfc(' | Time: %.1fs\n', elapsed);

    %% =============== G: GENERATOR STATE MACHINE ===============

    % G1: Cranking gen must consume (P ≤ 0)
    for gi = 1:nGen
        if genBS(gi)==1; continue; end
        st = genST(gi); if st==0; continue; end
        crankDone = st + genCT(gi);
        for s = 1:validS
            t = stepTime(s+1);
            if genOn(gi,s+1)==0; continue; end
            if t >= st && t < crankDone - 0.01
                p = genP(gi, s+1);
                if p > 0.005
                    findings{end+1} = sprintf('ERR  G1: G%d step %d (t=%.1f, crank til %.1f): P=+%.4f (should be <=0)', ...
                        gi, s, t, crankDone, p);
                    nErr = nErr + 1;
                end
            end
        end
    end

    % G2: Post-CrankDone gen should be able to produce
    for gi = 1:nGen
        if genBS(gi)==1; continue; end
        st = genST(gi); if st==0; continue; end
        crankDone = st + genCT(gi);
        % Check last valid step: if t >> crankDone, gen should produce > 0
        if validS > 0
            tFinal = stepTime(validS+1);
            if tFinal > crankDone + 30 && genOn(gi,validS+1)>0
                pFinal = genP(gi, validS+1);
                if pFinal < -genSR(gi) - 0.01
                    findings{end+1} = sprintf('WARN G2: G%d still at P=%.4f at t=%.1f (CrkDone=%.1f, should ramp up)', ...
                        gi, pFinal, tFinal, crankDone);
                    nWarn = nWarn + 1;
                end
            end
        end
    end

    % G3: Ramp rate
    for gi = 1:nGen
        rp = genRP(gi);
        for s = 2:validS
            dt = stepTime(s+1) - stepTime(s);
            if dt <= 0.01; continue; end
            if genOn(gi,s)~=genOn(gi,s+1); continue; end  % state change
            st = genST(gi);
            if st>0 && abs(stepTime(s)-st)<0.5; continue; end  % just started
            maxRamp = rp * (dt/60);
            dp = abs(genP(gi,s+1) - genP(gi,s));
            excess = dp - maxRamp;
            if excess > 0.005
                pctOver = excess / maxRamp * 100;
                sev = iif(pctOver > 20, 'ERR ', 'WARN');
                findings{end+1} = sprintf('%s G3: G%d step %d->%d (dt=%.1f): |dP|=%.4f, limit=%.4f (+%.0f%%)', ...
                    sev, gi, s-1, s, dt, dp, maxRamp, pctOver);
                if pctOver > 20; nErr=nErr+1; else; nWarn=nWarn+1; end
            end
        end
    end

    % G4: Output within bounds
    for gi = 1:nGen
        sr = genSR(gi); pm = genPmax(gi);
        for s = 1:validS
            p = genP(gi,s+1);
            if p < -sr - 0.01
                findings{end+1} = sprintf('ERR  G4: G%d step %d: P=%.4f < -SR=%.4f', gi, s, p, -sr);
                nErr = nErr + 1;
            end
            if p > pm + 0.01
                findings{end+1} = sprintf('ERR  G4: G%d step %d: P=%.4f > Pmax=%.4f', gi, s, p, pm);
                nErr = nErr + 1;
            end
        end
    end

    % G5: BS gen P_Out = 0 at step 0
    bsIdx = find(genBS == 1);
    for k = 1:length(bsIdx)
        gi = bsIdx(k);
        if abs(genP(gi,1)) > 0.001
            findings{end+1} = sprintf('ERR  G5: BS G%d has P=%.4f at step 0 (should be 0)', gi, genP(gi,1));
            nErr = nErr + 1;
        end
    end

    %% =============== N: NETWORK TOPOLOGY ===============

    % N1: Connectivity — BFS from BS bus at each step
    bsBus = G.Generator.BusID(bsIdx(1));
    bsBusIdx = find(G.Bus.ID == bsBus);
    lineI = G.Line.I; lineJ = G.Line.J;
    tranI = G.Transformer.I; tranJ = G.Transformer.J;

    for s = 1:validS
        bOn = busOn(:,s+1) > 0;
        lOn = lineOn(:,s+1) > 0;
        tOn = tranOn(:,s+1) > 0;

        nBusOn = sum(bOn);
        if nBusOn <= 1; continue; end

        % BFS from BS bus
        visited = false(nBus,1);
        if ~bOn(bsBusIdx); continue; end  % BS bus not on (shouldn't happen)
        queue = bsBusIdx;
        visited(bsBusIdx) = true;

        while ~isempty(queue)
            cur = queue(1); queue(1) = [];
            curBusID = G.Bus.ID(cur);
            % Check lines
            for li = 1:nLine
                if ~lOn(li); continue; end
                neighbor = 0;
                if lineI(li) == curBusID
                    neighbor = find(G.Bus.ID == lineJ(li));
                elseif lineJ(li) == curBusID
                    neighbor = find(G.Bus.ID == lineI(li));
                end
                if neighbor > 0 && ~visited(neighbor) && bOn(neighbor)
                    visited(neighbor) = true;
                    queue(end+1) = neighbor;
                end
            end
            % Check transformers
            for ti = 1:nTran
                if ~tOn(ti); continue; end
                neighbor = 0;
                if tranI(ti) == curBusID
                    neighbor = find(G.Bus.ID == tranJ(ti));
                elseif tranJ(ti) == curBusID
                    neighbor = find(G.Bus.ID == tranI(ti));
                end
                if neighbor > 0 && ~visited(neighbor) && bOn(neighbor)
                    visited(neighbor) = true;
                    queue(end+1) = neighbor;
                end
            end
        end

        % Check: all energized buses should be reachable
        onButNotReached = find(bOn & ~visited);
        if ~isempty(onButNotReached)
            isoBuses = G.Bus.ID(onButNotReached)';
            findings{end+1} = sprintf('ERR  N1: Step %d: %d isolated bus(es): %s', ...
                s, length(onButNotReached), mat2str(isoBuses));
            nErr = nErr + 1;
        end
    end

    % N2: Bus/branch monotonicity
    for bi = 1:nBus
        wasOn = false;
        for s = 0:validS
            isOn = busOn(bi,s+1) > 0;
            if wasOn && ~isOn
                findings{end+1} = sprintf('ERR  N2: Bus %d de-energized at step %d', G.Bus.ID(bi), s);
                nErr = nErr + 1; break;
            end
            if isOn; wasOn=true; end
        end
    end
    for li = 1:nLine
        wasOn = false;
        for s = 0:validS
            if lineOn(li,s+1)>0
                if ~wasOn; wasOn=true; end
            else
                if wasOn
                    findings{end+1} = sprintf('ERR  N2: Line %d de-energized at step %d', li, s);
                    nErr = nErr + 1; break;
                end
            end
        end
    end
    for ti = 1:nTran
        wasOn = false;
        for s = 0:validS
            if tranOn(ti,s+1)>0
                if ~wasOn; wasOn=true; end
            else
                if wasOn
                    findings{end+1} = sprintf('ERR  N2: Tran %d de-energized at step %d', ti, s);
                    nErr = nErr + 1; break;
                end
            end
        end
    end

    % N3: CL bus must be energized
    for ci = 1:nCL
        clBus = G.Load.CriticalLoad.BusID(ci);
        busIdx = find(G.Bus.ID == clBus);
        if isempty(busIdx); continue; end
        for s = 1:validS
            if clOn(ci,s+1)>0 && busOn(busIdx,s+1)==0
                findings{end+1} = sprintf('ERR  N3: CL%d (bus %d) ON but bus OFF at step %d', ci, clBus, s);
                nErr = nErr + 1;
            end
        end
    end

    % N4: Energized branch endpoints both energized
    for s = 1:validS
        for li = 1:nLine
            if lineOn(li,s+1)==0; continue; end
            bi = find(G.Bus.ID==lineI(li)); bj = find(G.Bus.ID==lineJ(li));
            if ~isempty(bi) && busOn(bi,s+1)==0
                findings{end+1} = sprintf('ERR  N4: Line %d ON but bus %d OFF at step %d', li, lineI(li), s);
                nErr = nErr + 1;
            end
            if ~isempty(bj) && busOn(bj,s+1)==0
                findings{end+1} = sprintf('ERR  N4: Line %d ON but bus %d OFF at step %d', li, lineJ(li), s);
                nErr = nErr + 1;
            end
        end
        for ti = 1:nTran
            if tranOn(ti,s+1)==0; continue; end
            bi = find(G.Bus.ID==tranI(ti)); bj = find(G.Bus.ID==tranJ(ti));
            if ~isempty(bi) && busOn(bi,s+1)==0
                findings{end+1} = sprintf('ERR  N4: Tran %d ON but bus %d OFF at step %d', ti, tranI(ti), s);
                nErr = nErr + 1;
            end
            if ~isempty(bj) && busOn(bj,s+1)==0
                findings{end+1} = sprintf('ERR  N4: Tran %d ON but bus %d OFF at step %d', ti, tranJ(ti), s);
                nErr = nErr + 1;
            end
        end
    end

    %% =============== P: POWER BALANCE ===============

    % P1: Generation adequacy — Sum(Gen) ≥ Sum(CL) at each step
    for s = 1:validS
        totalGen = sum(max(genP(:,s+1), 0));  % positive generation only
        totalCL  = sum(G.Load.CriticalLoad.P(clOn(:,s+1)>0));
        if totalGen < totalCL - 0.01 && totalCL > 0
            deficit = totalCL - totalGen;
            findings{end+1} = sprintf('WARN P1: Step %d: Gen=%.4f < CL=%.4f (deficit=%.4f)', ...
                s, totalGen, totalCL, deficit);
            nWarn = nWarn + 1;
        end
    end

    % P2: Power balance at each step
    pfc('\n  Power Balance:\n');
    pfc('    Step  Time    Gen      CL       DL       Mismatch\n');
    for s = 1:validS
        totalGen = sum(genP(:,s+1));
        totalCL  = sum(G.Load.CriticalLoad.P(clOn(:,s+1)>0));
        totalDL  = sum(dlP(:,s+1));
        mismatch = totalGen - totalCL - totalDL;
        flag = '';
        if abs(mismatch) > 0.15; flag = ' <<<'; end
        pfc('    %3d   %5.1f   %+7.4f  %7.4f  %7.4f  %+8.4f%s\n', ...
            s, stepTime(s+1), totalGen, totalCL, totalDL, mismatch, flag);
    end

    % P3: DL dispatch within limits
    for di = 1:nDL
        pmax_dl = G.Load.DispatchableLoad.Pmax(di);
        for s = 1:validS
            dp = dlP(di, s+1);
            if dp < -0.001
                findings{end+1} = sprintf('ERR  P3: DL%d step %d: P=%.4f < 0', di, s, dp);
                nErr = nErr + 1;
            end
            if dp > pmax_dl + 0.01
                findings{end+1} = sprintf('ERR  P3: DL%d step %d: P=%.4f > Pmax=%.4f', di, s, dp, pmax_dl);
                nErr = nErr + 1;
            end
        end
    end

    %% =============== T: TIMELINE ===============

    % T1: Monotonicity
    for s = 2:(validS+1)
        if stepTime(s) < stepTime(s-1) - 1e-6
            findings{end+1} = sprintf('ERR  T1: Step %d t=%.2f < Step %d t=%.2f', ...
                s-1, stepTime(s), s-2, stepTime(s-1));
            nErr = nErr + 1;
        end
    end

    % T2: Gen StartTime consistency
    for gi = 1:nGen
        if genBS(gi)==1; continue; end
        st = genST(gi); if st==0; continue; end
        % Find first step where genOn > 0
        firstOn = 0;
        for s = 1:validS
            if genOn(gi,s+1) > 0
                firstOn = stepTime(s+1);
                break;
            end
        end
        if firstOn > 0 && firstOn < st - 0.1
            findings{end+1} = sprintf('ERR  T2: G%d ON at t=%.1f but StartTime=%.1f', gi, firstOn, st);
            nErr = nErr + 1;
        end
    end

    %% =============== M: MILESTONES & REPORT ===============

    % Compute milestones
    maxST = 0; maxCD = 0; maxMO = 0;
    for gi = 1:nGen
        if genBS(gi)==1; continue; end
        st = genST(gi); if st==0; continue; end
        maxST = max(maxST, st);
        cd = st + genCT(gi);
        maxCD = max(maxCD, cd);
        pMin = genCap(gi) * genAmin(gi);
        rampT = (pMin + genSR(gi)) / (genRP(gi)/60);
        maxMO = max(maxMO, cd + rampT);
    end
    lastCL = 0;
    for ci = 1:nCL
        for s = 1:validS
            if clOn(ci,s+1)>0; lastCL = max(lastCL, stepTime(s+1)); break; end
        end
    end
    tM1 = max(maxST, lastCL);
    tM2 = maxCD;
    tM3 = maxMO;

    pfc('\n  Milestones: M1=%.1f  M2=%.1f  M3=%.1f\n', tM1, tM2, tM3);

    % M1: Check report
    reportFile = fullfile(monDir, sprintf('GRIM_Report_%s.md', sysName));
    if exist(reportFile, 'file')
        fid_r = fopen(reportFile,'r');
        rpt = fread(fid_r,Inf,'*char')'; fclose(fid_r);

        tokM1 = regexp(rpt, 'M1\s*\|[^|]+\|\s*([\d\.]+)', 'tokens');
        tokM2 = regexp(rpt, 'M2\s*\|[^|]+\|\s*([\d\.]+)', 'tokens');
        tokM3 = regexp(rpt, 'M3\s*\|[^|]+\|\s*([\d\.]+)', 'tokens');
        if ~isempty(tokM1) && abs(str2double(tokM1{1}{1})-tM1)>0.2
            findings{end+1} = sprintf('ERR  M1: Report M1=%.1f vs computed=%.1f', str2double(tokM1{1}{1}), tM1);
            nErr = nErr+1;
        end
        if ~isempty(tokM2) && abs(str2double(tokM2{1}{1})-tM2)>0.2
            findings{end+1} = sprintf('ERR  M1: Report M2=%.1f vs computed=%.1f', str2double(tokM2{1}{1}), tM2);
            nErr = nErr+1;
        end
        if ~isempty(tokM3) && abs(str2double(tokM3{1}{1})-tM3)>0.2
            findings{end+1} = sprintf('ERR  M1: Report M3=%.1f vs computed=%.1f', str2double(tokM3{1}{1}), tM3);
            nErr = nErr+1;
        end
    end

    %% =============== PRINT FINDINGS ===============
    pfc('\n  --- Findings (%d ERR, %d WARN) ---\n', nErr, nWarn);
    if isempty(findings)
        pfc('  (none)\n');
    else
        for fi = 1:length(findings)
            pfc('  %s\n', findings{fi});
        end
    end

    % Generator table
    pfc('\n  Gen  BS  Start   CrkDone  Status       P_final\n');
    for gi = 1:nGen
        st = genST(gi);
        pf = genP(gi, validS+1);
        if genBS(gi)==1
            pfc('  G%-2d  BS  0.0     0.0      BlackStart   %+.4f\n', gi, pf);
        elseif st > 0
            cd = st + genCT(gi);
            pfc('  G%-2d  --  %-7.1f %-7.1f  Started      %+.4f\n', gi, st, cd, pf);
        else
            pfc('  G%-2d  --  --      --       NOT started  %+.4f\n', gi, pf);
        end
    end

    % P_Out table (compact)
    pfc('\n  P_Out:\n');
    maxShow = min(nGen, 10);
    hdr = '    Stp  Time  ';
    for gi = 1:maxShow; hdr = [hdr sprintf(' G%-4d', gi)]; end
    pfc('%s\n', hdr);
    for s = 0:validS
        ln = sprintf('    %2d  %5.1f  ', s, stepTime(s+1));
        for gi = 1:maxShow; ln = [ln sprintf(' %+.3f', genP(gi,s+1))]; end
        pfc('%s\n', ln);
    end
    if validS < S
        pfc('    ... %d stale step(s) from incomplete restoration\n', S-validS);
    end

    allResults(end+1) = struct('system',sysName, 'complete',restorationComplete, ...
        'steps',validS, 'time_s',elapsed, 'nErr',nErr, 'nWarn',nWarn, ...
        'findings',{findings});
end

%% =================== GRAND SUMMARY ===================
tElapsed = toc(tTotal);

pfc('\n\n================================================================\n');
pfc('  GRAND SUMMARY\n');
pfc('================================================================\n');
pfc('  Systems: %d  |  Time: %.1fs\n\n', nSys, tElapsed);

pfc('  %-10s  Complete  Steps  Time   ERR  WARN  Status\n', 'System');
pfc('  %-10s  --------  -----  -----  ---  ----  ------\n', '----------');
for i = 1:length(allResults)
    r = allResults(i);
    if r.nErr==0 && r.nWarn==0
        st = 'CLEAN';
    elseif r.nErr==0
        st = 'WARN';
    else
        st = 'FAIL';
    end
    pfc('  %-10s  %-8s  %3d    %4.1fs  %3d  %4d  %s\n', ...
        r.system, iif(r.complete,'Yes','NO'), r.steps, r.time_s, ...
        r.nErr, r.nWarn, st);
end

% Categorized error summary
allFindings = {};
for i = 1:length(allResults)
    for fi = 1:length(allResults(i).findings)
        allFindings{end+1} = sprintf('[%s] %s', allResults(i).system, allResults(i).findings{fi});
    end
end

if ~isempty(allFindings)
    % Group by check ID
    checkIDs = {'R1','R2','G1','G2','G3','G4','G5','N1','N2','N3','N4','P1','P2','P3','T1','T2','M1'};
    pfc('\n  --- Issues by Category ---\n');
    for ci = 1:length(checkIDs)
        cid = checkIDs{ci};
        matches = {};
        for fi = 1:length(allFindings)
            if contains(allFindings{fi}, [' ' cid ':']) || contains(allFindings{fi}, [' ' cid ' '])
                matches{end+1} = allFindings{fi};
            end
        end
        if ~isempty(matches)
            pfc('\n  %s (%d):\n', cid, length(matches));
            for mi = 1:min(length(matches), 5)
                pfc('    %s\n', matches{mi});
            end
            if length(matches) > 5
                pfc('    ... and %d more\n', length(matches)-5);
            end
        end
    end
end

totalErr  = sum([allResults.nErr]);
totalWarn = sum([allResults.nWarn]);
nClean = sum([allResults.nErr]==0 & [allResults.nWarn]==0);
nComplete = sum([allResults.complete]);

pfc('\n  ────────────────────────────────────\n');
pfc('  Total: %d ERR, %d WARN across %d systems\n', totalErr, totalWarn, nSys);
pfc('  Clean: %d/%d  |  Complete restorations: %d/%d\n', nClean, nSys, nComplete, nSys);
pfc('  ────────────────────────────────────\n');

pfc('\n================================================================\n');
fclose(fOut);
fprintf('\n  Report saved: %s\n', outFile);
fprintf('  >>> Paste this file to Claude for review <<<\n\n');

%% =================== Helpers ===================

function val = sg(G, field, step, default)
    try
        val = GetStepValue(G, field, step);
        if ~isnumeric(val) || isempty(val); val = default; end
    catch
        val = default;
    end
    if numel(default)==1 && numel(val)>1; val = val(1); end
end

function s = iif(cond, a, b)
    if cond; s = a; else; s = b; end
end

function dualPrint(fid, varargin)
    fprintf(varargin{:});
    fprintf(fid, varargin{:});
end
