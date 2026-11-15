% ************************************************************
%    GRIM(TM) - Generic Restoration Intelligent Milestone
%    Version 4.0.0 (2026)
%
%    A tool of the GriRes(TM) Suite
%    (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% Author:   Dr. Francis Yunhe Hou
% Contact:  fyhou@vt.edu, yunhe.hou@gmail.com
% Profile:  https://ece.vt.edu/people/profile/francis-hou.html
% Homepage: https://francisyhou.github.io
% Website:  https://github.com/GriRes/GRIM
%
% ============================================================
% LICENSE
% ============================================================
% This program is free software: you can redistribute it and/or
% modify it under the terms of the GNU General Public License as
% published by the Free Software Foundation, either version 3 of
% the License, or (at your option) any later version.
%
% This program is distributed in the hope that it will be useful,
% but WITHOUT ANY WARRANTY; without even the implied warranty of
% MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
% GNU General Public License for more details.
%
% You should have received a copy of the GNU General Public License
% along with this program. If not, see <https://www.gnu.org/licenses/>.
%
% DUAL LICENSING:
%   This software is also available under a commercial license for
%   closed-source or proprietary use where GPL terms cannot be met.
%   Contact: fyhou@vt.edu, yunhe.hou@gmail.com
%
% ============================================================
% AI-ASSISTED DEVELOPMENT NOTICE
% ============================================================
% Portions of this software were developed with the assistance of
% Claude, an AI system made by Anthropic. All AI-generated code has
% been reviewed, tested, and validated by the author. The author
% assumes full responsibility for the correctness and quality of the
% final code.
%
% ============================================================
% HERITAGE & EVOLUTION
% ============================================================
% GRIM v3.0 is the open-source continuation and significant
% evolution of prior work on power system restoration decision
% support tools. It builds directly upon the Generic Restoration
% Milestone (GRM) methodology, originally developed and published in:
%
%   Y. Hou et al., "Computation of Milestones for Decision Support
%   during System Restoration," IEEE Trans. Power Syst., vol. 26,
%   no. 3, pp. 1399-1409, Aug. 2011.
%
% Previous implementations include:
%   HITS (Healing Touch for Power Systems) - open-source MATLAB
%   toolbox, versions 1.0 and 2.0, developed by Prof. Zhijun Qin,
%   released under the permissive 3-clause BSD license.
%
% ============================================================
% CITATION
% ============================================================
% If you use this software, please cite BOTH:
%   [1] Y. Hou, C.-C. Liu, K. Sun, P. Zhang, S. Liu, and
%       D. Mizumura, "Computation of Milestones for Decision
%       Support during System Restoration," IEEE Trans. Power
%       Syst., vol. 26, pp. 1399-1409, 2011.
%   [2] K. Sun, Y. Hou, W. Sun, and J. Qi, Power System Control
%       Under Cascading Failures, John Wiley & Sons, 2019.
%
% GRIM(TM) and GriRes(TM) are trademarks of Francis Yunhe Hou.
% ************************************************************


function GRIM_ReportExport(Grid, systemName, solverMode, reportFile, nBus, showInputData)
% GRIM_ReportExport  Generate a comprehensive Markdown restoration report
%
%   GRIM_ReportExport(Grid, systemName, solverMode, reportFile, nBus)
%   GRIM_ReportExport(Grid, systemName, solverMode, reportFile, nBus, showInputData)
%
%   showInputData: logical flag controlling display of raw input data.
%                  Default = true when nBus <= 30, false otherwise.
%                  Can be overridden by GUI settings in future versions.

if nargin < 6
    % Determine from Config
    if isfield(Grid, 'Config') && ~isempty(Grid.Config.ReportShowInput)
        showInputData = Grid.Config.ReportShowInput;
    elseif isfield(Grid, 'Config')
        showInputData = (nBus <= Grid.Config.ReportMaxBusForInput);
    else
        showInputData = (nBus <= 30);
    end
end

fid = fopen(reportFile, 'w');
if fid < 0
    warning('Cannot open report file: %s', reportFile);
    return;
end

nGen  = length(Grid.Generator.ID);
nCL   = length(Grid.Load.CriticalLoad.ID);
nDL   = length(Grid.Load.DispatchableLoad.ID);
nLine = length(Grid.Line.ID);
nTran = length(Grid.Transformer.ID);
S     = Grid.step;  % total committed steps

%% =================== 1. Header ===================
fprintf(fid, '# GRIM Restoration Report: %s\n\n', systemName);
fprintf(fid, '**GRIM  --  Generic Restoration Intelligent Milestone Version 4.0.0**\n\n');
fprintf(fid, '| Parameter | Value |\n');
fprintf(fid, '|-----------|-------|\n');
fprintf(fid, '| System | %s |\n', systemName);
fprintf(fid, '| Solver Mode | %s |\n', solverMode);
fprintf(fid, '| Date | %s |\n', datestr(now, 0));
fprintf(fid, '| Buses | %d |\n', nBus);
fprintf(fid, '| Lines | %d |\n', nLine);
fprintf(fid, '| Transformers | %d |\n', nTran);
fprintf(fid, '| Generators | %d |\n', nGen);
fprintf(fid, '| Critical Loads | %d |\n', nCL);
fprintf(fid, '| Dispatchable Loads | %d |\n', nDL);
fprintf(fid, '| Time Step (dt) | %d min |\n', Grid.Parameters.TimeStep);
fprintf(fid, '| Total Steps | %d |\n', S);
fprintf(fid, '\n---\n\n');


%% =================== 2. Input Data (optional) ===================
if showInputData
    fprintf(fid, '## Input Data\n\n');

    % Generator data
    fprintf(fid, '### Generators\n\n');
    fprintf(fid, '| ID | Bus | Capacity | BS | Ramp (pu/hr) | SR | Crank (min) | MinOut%% | Pmax | Priority |\n');
    fprintf(fid, '|----|-----|----------|----|-------------|-----|-------------|---------|------|----------|\n');
    for i = 1:nGen
        fprintf(fid, '| %d | %d | %.2f | %d | %.2f | %.3f | %.0f | %.0f | %.2f | %d |\n', ...
            Grid.Generator.ID(i), Grid.Generator.BusID(i), ...
            Grid.Generator.Capacity(i), Grid.Generator.BlackStartFlag(i), ...
            Grid.Generator.RampingRate(i), Grid.Generator.StartRequirement(i), ...
            Grid.Generator.TimeToCrank(i), Grid.Generator.MinOutputRate(i)*100, ...
            Grid.Generator.Pmax(i), Grid.Generator.Priority(i));
    end
    fprintf(fid, '\n');

    % Bus data
    fprintf(fid, '### Buses\n\n');
    fprintf(fid, '| ID | Name | Area |\n');
    fprintf(fid, '|----|------|------|\n');
    for i = 1:nBus
        fprintf(fid, '| %d | %s | %d |\n', Grid.Bus.ID(i), Grid.Bus.Name{i}, Grid.Bus.Area(i));
    end
    fprintf(fid, '\n');

    % Line data
    fprintf(fid, '### Lines\n\n');
    fprintf(fid, '| ID | From | To | R | X | B | Time (min) |\n');
    fprintf(fid, '|----|------|----|---|---|---|------------|\n');
    for i = 1:nLine
        fprintf(fid, '| %d | %d | %d | %.4f | %.4f | %.4f | %d |\n', ...
            Grid.Line.ID(i), Grid.Line.I(i), Grid.Line.J(i), ...
            Grid.Line.R(i), Grid.Line.X(i), Grid.Line.B(i), Grid.Line.Time(i));
    end
    fprintf(fid, '\n');

    % Transformer data
    if nTran > 0
        fprintf(fid, '### Transformers\n\n');
        fprintf(fid, '| ID | From | To | R | X | Tap | Time (min) |\n');
        fprintf(fid, '|----|------|----|---|---|-----|------------|\n');
        for i = 1:nTran
            fprintf(fid, '| %d | %d | %d | %.4f | %.4f | %.3f | %d |\n', ...
                Grid.Transformer.ID(i), Grid.Transformer.I(i), Grid.Transformer.J(i), ...
                Grid.Transformer.R(i), Grid.Transformer.X(i), Grid.Transformer.K(i), Grid.Transformer.Time(i));
        end
        fprintf(fid, '\n');
    end

    % Critical loads
    if nCL > 0
        fprintf(fid, '### Critical Loads\n\n');
        fprintf(fid, '| ID | Bus | P (pu) | Q (pu) | Priority |\n');
        fprintf(fid, '|----|-----|--------|--------|----------|\n');
        for i = 1:nCL
            fprintf(fid, '| %d | %d | %.3f | %.3f | %d |\n', ...
                Grid.Load.CriticalLoad.ID(i), Grid.Load.CriticalLoad.BusID(i), ...
                Grid.Load.CriticalLoad.P(i), Grid.Load.CriticalLoad.Q(i), ...
                Grid.Load.CriticalLoad.Priority(i));
        end
        fprintf(fid, '\n');
    end

    % Dispatchable loads
    if nDL > 0
        fprintf(fid, '### Dispatchable Loads\n\n');
        fprintf(fid, '| ID | Bus | P | Pmax | Q | Qmax | Blocks |\n');
        fprintf(fid, '|----|-----|---|------|---|------|--------|\n');
        for i = 1:nDL
            fprintf(fid, '| %d | %d | %.3f | %.3f | %.3f | %.3f | %d |\n', ...
                Grid.Load.DispatchableLoad.ID(i), Grid.Load.DispatchableLoad.BusID(i), ...
                Grid.Load.DispatchableLoad.P(i), Grid.Load.DispatchableLoad.Pmax(i), ...
                Grid.Load.DispatchableLoad.Q(i), Grid.Load.DispatchableLoad.Qmax(i), ...
                Grid.Load.DispatchableLoad.Blocks(i));
        end
        fprintf(fid, '\n');
    end

    fprintf(fid, '---\n\n');
end


%% =================== Pre-compute per-step target info ===================
% Extract from OPF_Monitor: which target was committed at each step
stepAction = cell(S, 1);     % e.g. 'Crank Gen'
stepTargetName = cell(S, 1); % e.g. 'G3' or 'CL1'

if isfield(Grid, 'OPF_Monitor') && ~isempty(Grid.OPF_Monitor)
    mon = Grid.OPF_Monitor;
    succIdx = find([mon.success] == 1);
    for k = 1:length(succIdx)
        r = mon(succIdx(k));
        sn = r.step;
        if sn < 1 || sn > S; continue; end
        if strcmp(r.targetType, 'gen')
            gid = r.targetGenID;
            gname = '';
            if gid >= 1 && gid <= nGen
                gname = strtrim(Grid.Generator.Name{gid});
            end
            if isempty(gname); gname = sprintf('G%d', gid); end
            stepAction{sn}     = 'Crank Gen';
            stepTargetName{sn} = sprintf('%s (bus %d)', gname, r.targetBus);
        elseif strcmp(r.targetType, 'cl')
            clid = r.targetCLID;
            clname = '';
            if clid >= 1 && clid <= nCL
                clname = strtrim(Grid.Load.CriticalLoad.Name{clid});
            end
            if isempty(clname); clname = sprintf('CL%d', clid); end
            stepAction{sn}     = 'Connect CL';
            stepTargetName{sn} = sprintf('%s (bus %d)', clname, r.targetBus);
        elseif strcmp(r.targetType, 'dispatch')
            stepAction{sn}     = 'Dispatch';
            stepTargetName{sn} = '(none)';
        end
    end
end
for k = 1:S
    if isempty(stepAction{k})
        % Check if this is an idle step
        if isfield(Grid, 'IdleSteps') && ismember(k, Grid.IdleSteps)
            stepAction{k}     = 'Idle';
            stepTargetName{k} = '(ramping)';
        else
            stepAction{k}     = '—';
        end
    end
    if isempty(stepTargetName{k}); stepTargetName{k} = '—'; end
end

% Per-step times (index 1 = step 0, index S+1 = step S)
stepTime = zeros(S+1, 1);
for s = 0:S
    fn = sprintf('Step_%d', s);
    if isfield(Grid.Time, fn)
        stepTime(s+1) = Grid.Time.(fn);
    end
end


%% =================== 3. Step-by-Step Restoration Timeline ===================
fprintf(fid, '## Step-by-Step Restoration Timeline\n\n');
fprintf(fid, '| Step | Time (min) | Action | Target | New Branches | Buses ON | ΣPgen | GenCrank | CL Load | DL Load |\n');
fprintf(fid, '|------|------------|--------|--------|--------------|----------|-------|----------|---------|--------|\n');

% Step 0
busOn0 = GetStepValue(Grid, 'Grid.Bus.IsOn', 0);
nBusOn0 = 0;
if ~isempty(busOn0); nBusOn0 = nnz(busOn0); end
bsName = '';
for gi = 1:nGen
    if Grid.Generator.BlackStartFlag(gi) == 1
        bsName = strtrim(Grid.Generator.Name{gi});
        break;
    end
end
fprintf(fid, '| 0 | 0.0 | Initialize | %s (BS) | — | %d/%d | 0.0000 | 0.0000 | 0.0000 | 0.0000 |\n', ...
    bsName, nBusOn0, nBus);

for s = 1:S
    t = stepTime(s+1);

    % New branches: diff line and transformer IsOn
    lineOn_prev = GetStepValue(Grid, 'Grid.Line.IsOn', s-1);
    lineOn_now  = GetStepValue(Grid, 'Grid.Line.IsOn', s);
    tranOn_prev = GetStepValue(Grid, 'Grid.Transformer.IsOn', s-1);
    tranOn_now  = GetStepValue(Grid, 'Grid.Transformer.IsOn', s);
    busOn_now   = GetStepValue(Grid, 'Grid.Bus.IsOn', s);
    nBusOn      = 0;
    if ~isempty(busOn_now); nBusOn = nnz(busOn_now); end

    newBr = {};
    if ~isempty(lineOn_prev) && ~isempty(lineOn_now)
        newLines = find(lineOn_now(:) & ~lineOn_prev(:));
        for j = 1:length(newLines)
            li = newLines(j);
            newBr{end+1} = sprintf('L%d(%d-%d)', li, Grid.Line.I(li), Grid.Line.J(li)); %#ok<AGROW>
        end
    end
    if ~isempty(tranOn_prev) && ~isempty(tranOn_now)
        newTrans = find(tranOn_now(:) & ~tranOn_prev(:));
        for j = 1:length(newTrans)
            ti = newTrans(j);
            newBr{end+1} = sprintf('T%d(%d-%d)', ti, Grid.Transformer.I(ti), Grid.Transformer.J(ti)); %#ok<AGROW>
        end
    end
    if isempty(newBr)
        brStr = '(none)';
    else
        brStr = strjoin(newBr, ', ');
    end

    % ΣPgen = sum of ALL P_Out (net generation, includes negative cranking)
    genP = GetStepValue(Grid, 'Grid.Generator.P_Out', s);
    genOn = GetStepValue(Grid, 'Grid.Generator.IsOn', s);
    sumPgen = 0;
    crankSR = 0;
    if ~isempty(genP) && ~isempty(genOn)
        for gi = 1:nGen
            if ~genOn(gi); continue; end
            sumPgen = sumPgen + genP(gi);
            if genP(gi) < 0
                crankSR = crankSR + abs(genP(gi));
            end
        end
    end

    % CL Load = sum of connected critical load P
    clLoad = 0;
    clOn = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', s);
    if ~isempty(clOn)
        for ci = 1:nCL
            if clOn(ci); clLoad = clLoad + Grid.Load.CriticalLoad.P(ci); end
        end
    end

    % DL Load = sum of dispatched load P_Out
    dlLoad = 0;
    dlP = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', s);
    if ~isempty(dlP)
        dlLoad = sum(dlP);
    end

    fprintf(fid, '| %d | %.1f | %s | %s | %s | %d/%d | %.4f | %.4f | %.4f | %.4f |\n', ...
        s, t, stepAction{s}, stepTargetName{s}, brStr, nBusOn, nBus, ...
        sumPgen, crankSR, clLoad, dlLoad);
end
fprintf(fid, '\n');


%% =================== 4. Generator Status per Step ===================
fprintf(fid, '## Generator Status per Step\n\n');
fprintf(fid, '| Step | Time | Gen | Bus | Status | P_out | Pmin | Pmax | StartTime |\n');
fprintf(fid, '|------|------|-----|-----|--------|-------|------|------|-----------|\n');

for s = 0:S
    t    = stepTime(s+1);
    genP = GetStepValue(Grid, 'Grid.Generator.P_Out', s);
    genOn = GetStepValue(Grid, 'Grid.Generator.IsOn', s);

    for gi = 1:nGen
        if isempty(genOn) || ~genOn(gi); continue; end

        gname = strtrim(Grid.Generator.Name{gi});
        gbus  = Grid.Generator.BusID(gi);
        st    = Grid.Generator.StartTime(gi);
        cap   = Grid.Generator.Capacity(gi);
        sr    = Grid.Generator.StartRequirement(gi);
        rp    = Grid.Generator.RampingRate(gi);
        crank = Grid.Generator.TimeToCrank(gi);
        amin  = Grid.Generator.MinOutputRate(gi);
        pmax_rated = Grid.Generator.Pmax(gi);

        pout = 0;
        if ~isempty(genP); pout = genP(gi); end

        % Determine status and approximate [Pmin, Pmax]
        if Grid.Generator.BlackStartFlag(gi) == 1
            if s == 0
                status = 'Online(BS)';
            else
                status = 'Ramping';
            end
            pmin_disp = 0;
            pmax_disp = min(rp/60 * t, pmax_rated);
        elseif st <= 0
            % Should not happen since genOn(gi)==true, but guard
            status = 'Offline';
            pmin_disp = 0;
            pmax_disp = 0;
        elseif t < st + crank
            status = sprintf('Cranking(done@%.0f)', st + crank);
            pmin_disp = -sr;
            pmax_disp = -sr;
        elseif pout < cap * amin - 1e-6
            status = 'Ramping';
            pmin_disp = pout;
            pmax_disp = min(pout + rp/60*Grid.Parameters.TimeStep, pmax_rated);
        else
            status = 'Producing';
            pmin_disp = cap * amin;
            pmax_disp = min(pout + rp/60*Grid.Parameters.TimeStep, pmax_rated);
        end

        fprintf(fid, '| %d | %.1f | %s | %d | %s | %.4f | %.4f | %.4f | %.1f |\n', ...
            s, t, gname, gbus, status, pout, pmin_disp, pmax_disp, st);
    end
end
fprintf(fid, '\n');


%% =================== 5. Critical Load Status ===================
if nCL > 0
    fprintf(fid, '## Critical Load Status\n\n');

    % Only print rows when status changes or at final step
    fprintf(fid, '| Step | Time | CL | Bus | P (pu) | Status | Connected at |\n');
    fprintf(fid, '|------|------|----|-----|--------|--------|--------------|\n');

    clConnStep = zeros(nCL, 1);
    clPrevOn   = zeros(nCL, 1);

    for s = 0:S
        t    = stepTime(s+1);
        clOn = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', s);
        if isempty(clOn); clOn = zeros(nCL, 1); end

        for ci = 1:nCL
            isOn  = clOn(ci);
            wasOn = clPrevOn(ci);

            if (isOn && ~wasOn) || (s == S)
                clname = strtrim(Grid.Load.CriticalLoad.Name{ci});
                clbus  = Grid.Load.CriticalLoad.BusID(ci);
                clP    = Grid.Load.CriticalLoad.P(ci);

                if isOn && ~wasOn
                    clConnStep(ci) = s;
                    connStr   = sprintf('Step %d (t=%.1f)', s, t);
                    statusStr = '**Connected**';
                elseif isOn
                    connStr   = sprintf('Step %d (t=%.1f)', clConnStep(ci), stepTime(clConnStep(ci)+1));
                    statusStr = 'Connected';
                else
                    connStr   = '—';
                    statusStr = 'Not connected';
                end

                fprintf(fid, '| %d | %.1f | %s | %d | %.3f | %s | %s |\n', ...
                    s, t, clname, clbus, clP, statusStr, connStr);
            end

            clPrevOn(ci) = isOn;
        end
    end
    fprintf(fid, '\n');
end


%% =================== 6. Dispatchable Load Status ===================
if nDL > 0
    fprintf(fid, '## Dispatchable Load Status\n\n');

    % Print when status or output changes
    fprintf(fid, '| Step | Time | DL | Bus | Status | P_out | Pmax |\n');
    fprintf(fid, '|------|------|----|-----|--------|-------|------|\n');

    dlPrevOn = zeros(nDL, 1);
    dlPrevP  = zeros(nDL, 1);

    for s = 0:S
        t    = stepTime(s+1);
        dlOn = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', s);
        dlP  = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', s);
        if isempty(dlOn); dlOn = zeros(nDL, 1); end
        if isempty(dlP);  dlP  = zeros(nDL, 1); end

        for di = 1:nDL
            isOn     = dlOn(di);
            wasOn    = dlPrevOn(di);
            pChanged = abs(dlP(di) - dlPrevP(di)) > 1e-6;

            if (isOn ~= wasOn) || pChanged || (s == S)
                dlname = strtrim(Grid.Load.DispatchableLoad.Name{di});
                dlbus  = Grid.Load.DispatchableLoad.BusID(di);
                dlPmax = Grid.Load.DispatchableLoad.Pmax(di);

                if isOn
                    if dlP(di) > 1e-6
                        statusStr = 'Active';
                    else
                        statusStr = 'Connected';
                    end
                else
                    statusStr = 'Offline';
                end

                fprintf(fid, '| %d | %.1f | %s | %d | %s | %.4f | %.3f |\n', ...
                    s, t, dlname, dlbus, statusStr, dlP(di), dlPmax);
            end

            dlPrevOn(di) = isOn;
            dlPrevP(di)  = dlP(di);
        end
    end
    fprintf(fid, '\n');
end


%% =================== 7. Generator Milestones ===================
fprintf(fid, '## Generator Milestones\n\n');
fprintf(fid, '| Gen | Bus | Capacity | Start Time | Crank Done | Min Output Time | Status |\n');
fprintf(fid, '|-----|-----|----------|------------|------------|-----------------|--------|\n');

maxStartTime  = 0;
maxCrankDone  = 0;
maxMinOutTime = 0;

for i = 1:nGen
    st    = Grid.Generator.StartTime(i);
    cap   = Grid.Generator.Capacity(i);
    crank = Grid.Generator.TimeToCrank(i);
    rp    = Grid.Generator.RampingRate(i);
    amin  = Grid.Generator.MinOutputRate(i);

    if Grid.Generator.BlackStartFlag(i) == 1
        status     = 'BlackStart';
        crankDone  = 0;
        minOutTime = 0;
    elseif st > 0
        crankDone  = st + crank;
        pMinOut    = cap * amin;
        sr         = Grid.Generator.StartRequirement(i);
        rampTime   = (pMinOut + sr) / (rp / 60);
        minOutTime = crankDone + rampTime;
        status     = sprintf('Start@%.1f', st);
        maxStartTime  = max(maxStartTime, st);
        maxCrankDone  = max(maxCrankDone, crankDone);
        maxMinOutTime = max(maxMinOutTime, minOutTime);
    else
        status     = 'NOT started';
        crankDone  = NaN;
        minOutTime = NaN;
    end
    fprintf(fid, '| %d | %d | %.2f | %.1f | %.1f | %.1f | %s |\n', ...
        i, Grid.Generator.BusID(i), cap, st, crankDone, minOutTime, status);
end
fprintf(fid, '\n');

% Milestone summary — M1 includes last CL connection
lastCLTime = 0;
for ci = 1:nCL
    for s = 1:S
        clOn_s = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', s);
        if ~isempty(clOn_s) && clOn_s(ci)
            lastCLTime = max(lastCLTime, stepTime(s+1));
            break;  % first step this CL is on
        end
    end
end
tM1 = max(maxStartTime, lastCLTime);

fprintf(fid, '### Milestones\n\n');
fprintf(fid, '| Milestone | Description | Time (min) |\n');
fprintf(fid, '|-----------|-------------|------------|\n');
fprintf(fid, '| M1 | All gen cranking & CL connected | %.1f |\n', tM1);
fprintf(fid, '| M2 | All NBS generators finished cranking | %.1f |\n', maxCrankDone);
fprintf(fid, '| M3 | All NBS generators at minimum output | %.1f |\n', maxMinOutTime);
fprintf(fid, '\n');


%% =================== 8. Network Energization Progress ===================
fprintf(fid, '## Network Energization Progress\n\n');
fprintf(fid, '| Step | Time | Buses ON | Lines ON | Trans ON | New Buses | New Branches |\n');
fprintf(fid, '|------|------|----------|----------|----------|-----------|---------------|\n');

prevBusOn  = [];
prevLineOn = [];
prevTranOn = [];

for s = 0:S
    t = stepTime(s+1);
    busOn  = GetStepValue(Grid, 'Grid.Bus.IsOn', s);
    lineOn = GetStepValue(Grid, 'Grid.Line.IsOn', s);
    tranOn = GetStepValue(Grid, 'Grid.Transformer.IsOn', s);

    % Skip steps with no data (solver exited before completing this step)
    if isempty(busOn); break; end

    nBusOn_s  = 0; nLineOn_s = 0; nTranOn_s = 0;
    if ~isempty(busOn);  nBusOn_s  = nnz(busOn);  end
    if ~isempty(lineOn); nLineOn_s = nnz(lineOn); end
    if ~isempty(tranOn); nTranOn_s = nnz(tranOn); end

    % New buses
    if isempty(prevBusOn)
        newBuses = find(busOn(:));
    else
        newBuses = find(busOn(:) & ~prevBusOn(:));
    end
    if isempty(newBuses)
        newBusStr = '—';
    else
        newBusStr = ['{' strjoin(arrayfun(@num2str, newBuses', 'Uni', false), ',') '}'];
    end

    % New branches
    newBr = {};
    if ~isempty(prevLineOn) && ~isempty(lineOn)
        nl = find(lineOn(:) & ~prevLineOn(:));
        for j = 1:length(nl)
            newBr{end+1} = sprintf('L%d', nl(j)); %#ok<AGROW>
        end
    elseif isempty(prevLineOn) && ~isempty(lineOn)
        nl = find(lineOn(:));
        for j = 1:length(nl)
            newBr{end+1} = sprintf('L%d', nl(j)); %#ok<AGROW>
        end
    end
    if ~isempty(prevTranOn) && ~isempty(tranOn)
        nt = find(tranOn(:) & ~prevTranOn(:));
        for j = 1:length(nt)
            newBr{end+1} = sprintf('T%d', nt(j)); %#ok<AGROW>
        end
    elseif isempty(prevTranOn) && ~isempty(tranOn)
        nt = find(tranOn(:));
        for j = 1:length(nt)
            newBr{end+1} = sprintf('T%d', nt(j)); %#ok<AGROW>
        end
    end
    if isempty(newBr)
        brStr = '—';
    else
        brStr = strjoin(newBr, ', ');
    end

    fprintf(fid, '| %d | %.1f | %d/%d | %d/%d | %d/%d | %s | %s |\n', ...
        s, t, nBusOn_s, nBus, nLineOn_s, nLine, nTranOn_s, nTran, newBusStr, brStr);

    prevBusOn  = busOn;
    prevLineOn = lineOn;
    prevTranOn = tranOn;
end
fprintf(fid, '\n');


%% =================== 9. OPF Solver Performance ===================
if isfield(Grid, 'OPF_Monitor') && ~isempty(Grid.OPF_Monitor)
    mon = Grid.OPF_Monitor;
    N   = length(mon);
    nOK = sum([mon.success] == 1);

    fprintf(fid, '## OPF Solver Performance\n\n');
    fprintf(fid, '| Metric | Value |\n');
    fprintf(fid, '|--------|-------|\n');
    fprintf(fid, '| Total OPF calls | %d |\n', N);
    fprintf(fid, '| Successful | %d |\n', nOK);
    fprintf(fid, '| Failed | %d |\n', N - nOK);
    fprintf(fid, '| Success rate | %.0f%% |\n', 100*nOK/max(N,1));

    succIdx = find([mon.success] == 1);
    if ~isempty(succIdx)
        allVmin = [mon(succIdx).Vmin];
        allVmax = [mon(succIdx).Vmax];
        fprintf(fid, '| Voltage envelope | [%.4f, %.4f] pu |\n', min(allVmin), max(allVmax));

        allLoss = [mon(succIdx).total_Ploss];
        fprintf(fid, '| Max active loss | %.6f pu |\n', max(allLoss));
    end
    fprintf(fid, '\n');

    % Per-call detail table
    fprintf(fid, '### OPF Call Details\n\n');
    fprintf(fid, '| # | Step | Time | Target | OK? | Vmin | Vmax | Pgen | Pload | Ploss |\n');
    fprintf(fid, '|---|------|------|--------|-----|------|------|------|-------|-------|\n');
    for k = 1:N
        r = mon(k);
        % Build target string
        if strcmp(r.targetType, 'gen')
            tgtStr = sprintf('G%d (gen)', r.targetGenID);
        elseif strcmp(r.targetType, 'cl')
            tgtStr = sprintf('CL%d', r.targetCLID);
        elseif strcmp(r.targetType, 'dispatch')
            tgtStr = 'dispatch';
        else
            tgtStr = '?';
        end

        if r.success
            fprintf(fid, '| %d | %d | %.1f | %s | Yes | %.4f | %.4f | %.4f | %.4f | %.6f |\n', ...
                k, r.step, r.time, tgtStr, r.Vmin, r.Vmax, ...
                r.total_Pgen, r.total_Pload, r.total_Ploss);
        else
            fprintf(fid, '| %d | %d | %.1f | %s | No | — | — | — | — | — |\n', ...
                k, r.step, r.time, tgtStr);
        end
    end
    fprintf(fid, '\n');
end


%% =================== Frequency Security (if enabled) ===================
if isfield(Grid, 'Config') && isfield(Grid.Config, 'EnableFreqCheck') && ...
   Grid.Config.EnableFreqCheck && isfield(Grid, 'FreqCheck')
    fprintf(fid, '## Frequency Security\n\n');
    fprintf(fid, 'RoCoF-based load-pickup constraint (`EnableFreqCheck`) was active for this run.\n\n');
    fprintf(fid, '| Config | Value |\n');
    fprintf(fid, '|--------|-------|\n');
    fprintf(fid, '| RoCoFmax | %.3f Hz/s |\n', Grid.Config.RoCoFmax);
    fprintf(fid, '| SysFreq | %.1f Hz |\n', Grid.Config.SysFreq);
    fprintf(fid, '| FreqMargin | %.2f |\n', Grid.Config.FreqMargin);
    fprintf(fid, '\n');

    fprintf(fid, '| Step | Target | dP_step (pu) | dP_allowed (pu) | Implied RoCoF (Hz/s) | Margin used |\n');
    fprintf(fid, '|------|--------|---------------|------------------|-----------------------|-------------|\n');
    for k = 1:S
        fc = GetStepValue(Grid, 'Grid.FreqCheck', k);
        if isempty(fc); continue; end
        tgtStr = sprintf('%s_%d', fc.target_type, fc.target_id);
        if fc.dP_allowed > 0
            marginStr = sprintf('%.0f%%', 100 * fc.dP_step / fc.dP_allowed);
        else
            marginStr = '—';
        end
        fprintf(fid, '| %d | %s | %.4f | %.4f | %.4f | %s |\n', ...
            k, tgtStr, fc.dP_step, fc.dP_allowed, fc.RoCoF_at_dP, marginStr);
    end
    fprintf(fid, '\n');
end


%% =================== 10. Final Network State ===================
fprintf(fid, '## Final Network State\n\n');

lastBusOn  = GetStepValue(Grid, 'Grid.Bus.IsOn', S);
lastLineOn = GetStepValue(Grid, 'Grid.Line.IsOn', S);
lastTranOn = GetStepValue(Grid, 'Grid.Transformer.IsOn', S);

if ~isempty(lastBusOn)
    nBusOn_f = nnz(lastBusOn);
    offBus   = find(lastBusOn == 0);
    fprintf(fid, '- **Buses energized:** %d / %d\n', nBusOn_f, nBus);
    if ~isempty(offBus)
        fprintf(fid, '- **Buses NOT energized:** %s\n', mat2str(offBus(:)'));
    end
end
if ~isempty(lastLineOn)
    nLineOn_f = nnz(lastLineOn);
    offLine   = find(lastLineOn == 0);
    fprintf(fid, '- **Lines energized:** %d / %d\n', nLineOn_f, nLine);
    if ~isempty(offLine)
        fprintf(fid, '- **Lines NOT energized:** %s\n', mat2str(offLine(:)'));
    end
end
if ~isempty(lastTranOn)
    nTranOn_f = nnz(lastTranOn);
    offTran   = find(lastTranOn == 0);
    fprintf(fid, '- **Transformers energized:** %d / %d\n', nTranOn_f, nTran);
    if ~isempty(offTran)
        fprintf(fid, '- **Transformers NOT energized:** %s\n', mat2str(offTran(:)'));
    end
end

% CL final summary
if nCL > 0
    lastCLon = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', S);
    if ~isempty(lastCLon)
        nCLon = nnz(lastCLon);
        fprintf(fid, '- **Critical loads connected:** %d / %d\n', nCLon, nCL);
        offCL = find(lastCLon == 0);
        if ~isempty(offCL)
            offNames = {};
            for ci = 1:length(offCL)
                offNames{end+1} = sprintf('%s(bus %d)', ...
                    strtrim(Grid.Load.CriticalLoad.Name{offCL(ci)}), ...
                    Grid.Load.CriticalLoad.BusID(offCL(ci))); %#ok<AGROW>
            end
            fprintf(fid, '- **CLs NOT connected:** %s\n', strjoin(offNames, ', '));
        end
    end
end

% DL final summary
if nDL > 0
    lastDLon = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', S);
    lastDLp  = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', S);
    if ~isempty(lastDLon)
        nDLon = nnz(lastDLon);
        totalDLp = 0;
        if ~isempty(lastDLp); totalDLp = sum(lastDLp); end
        fprintf(fid, '- **Dispatchable loads connected:** %d / %d  (total P = %.4f pu)\n', nDLon, nDL, totalDLp);
    end
end
fprintf(fid, '\n');


%% =================== Partial-Blackout Info (if applicable) ===================
if isfield(Grid, 'PartialBlackout') && isstruct(Grid.PartialBlackout) && ...
   isfield(Grid.PartialBlackout, 'Enable') && Grid.PartialBlackout.Enable
    pb = Grid.PartialBlackout;
    fprintf(fid, '## Partial-Blackout Initial State\n\n');
    fprintf(fid, 'Restoration started from a **partially energized** grid.\n\n');

    fprintf(fid, '**Energized buses:** %s  (%d buses)\n\n', ...
        mat2str(pb.InitBuses), length(pb.InitBuses));
    fprintf(fid, '**Closed lines:** %s\n\n', mat2str(pb.InitLines));
    fprintf(fid, '**Closed transformers:** %s\n\n', mat2str(pb.InitTrans));

    % Show auto-derived generators
    genOn0 = GetStepValue(Grid, 'Grid.Generator.IsOn', 0);
    onGens = find(genOn0 > 0);
    fprintf(fid, '**Auto-derived online generators:** %s\n\n', mat2str(onGens));
    if ~isempty(onGens)
        fprintf(fid, '| Gen ID | Name | Bus | Capacity (MW) |\n');
        fprintf(fid, '|--------|------|-----|---------------|\n');
        for gi = 1:length(onGens)
            gid = onGens(gi);
            fprintf(fid, '| %d | %s | %d | %.1f |\n', ...
                gid, Grid.Generator.Name{gid}, Grid.Generator.BusID(gid), ...
                Grid.Generator.Capacity(gid));
        end
        fprintf(fid, '\n');
    end

    % Extra loads
    if isfield(pb, 'ExtraLoads') && ~isempty(pb.ExtraLoads.BusID)
        el = pb.ExtraLoads;
        fprintf(fid, '**Extra bus loads:**\n\n');
        fprintf(fid, '| Bus ID | P (MW) | Q (MVAr) |\n');
        fprintf(fid, '|--------|--------|----------|\n');
        for ei = 1:length(el.BusID)
            fprintf(fid, '| %d | %.2f | %.2f |\n', el.BusID(ei), el.P(ei), el.Q(ei));
        end
        fprintf(fid, '\n');
    end

    % Show initial P_Out
    pout0 = GetStepValue(Grid, 'Grid.Generator.P_Out', 0);
    if ~isempty(pout0)
        fprintf(fid, '**Initial generator dispatch (P_Out.Step_0):**\n\n');
        fprintf(fid, '| Gen ID | Bus | P_Out (MW) |\n');
        fprintf(fid, '|--------|-----|------------|\n');
        for gi = 1:length(onGens)
            gid = onGens(gi);
            fprintf(fid, '| %d | %d | %.2f |\n', gid, Grid.Generator.BusID(gid), pout0(gid));
        end
        fprintf(fid, '\n');
    end
end


%% =================== Validation Results (if applicable) ===================
if isfield(Grid, 'ValidationResults') && ~isempty(Grid.ValidationResults)
    vr = Grid.ValidationResults;
    fprintf(fid, '## Validation Results\n\n');
    fprintf(fid, 'Solver mode: **validate** (user-defined sequence)\n\n');

    % Summary counts
    nVR    = length(vr);
    nOK    = sum([vr.success] == 1 & ~strcmp({vr.reason},'already_online'));
    nAlr   = sum(strcmp({vr.reason},'already_online'));
    nFail  = sum([vr.success] == 0);
    fprintf(fid, '| Metric | Count |\n');
    fprintf(fid, '|--------|-------|\n');
    fprintf(fid, '| Total targets | %d |\n', nVR);
    fprintf(fid, '| Succeeded | %d |\n', nOK);
    fprintf(fid, '| Already online | %d |\n', nAlr);
    fprintf(fid, '| Failed | %d |\n', nFail);
    fprintf(fid, '\n');

    % Detailed table
    fprintf(fid, '| Step | Target | Bus | Result | Reason | Time (min) |\n');
    fprintf(fid, '|------|--------|-----|--------|--------|------------|\n');
    for vi = 1:nVR
        r = vr(vi);
        if r.success, resStr = 'OK'; else, resStr = '**FAIL**'; end
        if r.time > 0, tStr = sprintf('%.1f', r.time); else, tStr = '--'; end
        fprintf(fid, '| %d | %s_%d | %d | %s | %s | %s |\n', ...
            r.step, r.type, r.id, r.bus, resStr, r.reason, tStr);
    end
    fprintf(fid, '\n');

    if nFail == 0
        fprintf(fid, '> **VALIDATION PASSED** — all targets feasible.\n\n');
    else
        fprintf(fid, '> **VALIDATION FAILED** — %d target(s) infeasible.\n\n', nFail);
    end
end


%% =================== Footer ===================
fprintf(fid, '---\n\n');
fprintf(fid, '*Report generated by GRIM Version 4.0.0 on %s*\n', datestr(now, 0));
fprintf(fid, '*Monitoring data available in the `Monitoring/` folder.*\n');

fclose(fid);
fprintf('  Report written to: %s\n', reportFile);
