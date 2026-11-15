% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function HITS_Logger(Grid, event, varargin)
%HITS_Logger  Diagnostic logger for HITS restoration process
%
%   HITS_Logger(Grid, 'init')          - Open log file, print header
%   HITS_Logger(Grid, 'step_begin')    - Print step header
%   HITS_Logger(Grid, 'depth', D)      - Print depth change
%   HITS_Logger(Grid, 'opf_attempt', targetGenID, success) - OPF result
%   HITS_Logger(Grid, 'step_end')      - Print full system state after successful crank
%   HITS_Logger(Grid, 'final')         - Print summary and close log
%
%   Output: screen + HITS_log.txt in current directory

    persistent fid;

    switch event
        case 'init'
            grimRoot = fileparts(which('GRIM_Run'));
            fid = fopen(fullfile(grimRoot, 'Monitoring', 'HITS_log.txt'), 'w');
            hdr = sprintf([...
                '================================================================\n'...
                '  GRIM Version 4.0.0  --  Restoration Diagnostic Log\n'...
                '  Generic Restoration Intelligent Milestone\n'...
                '  Date: %s\n'...
                '  TimeStep: %g min\n'...
                '================================================================\n'], ...
                datestr(now), Grid.Parameters.TimeStep);
            dualPrint(fid, hdr);

            % Print generator table
            nGen = length(Grid.Generator.ID);
            dualPrint(fid, '\n--- Generator Parameters ---\n');
            dualPrint(fid, sprintf('%-4s %-5s %-6s %-4s %-7s %-6s %-7s %-8s %-6s\n', ...
                'ID', 'Bus', 'Cap', 'BS', 'Ramp', 'SR', 'Crank', 'MinOut%', 'Pmax'));
            for i = 1:nGen
                dualPrint(fid, sprintf('%-4d %-5d %-6.2f %-4d %-7.2f %-6.3f %-7.0f %-8.1f %-6.2f\n', ...
                    Grid.Generator.ID(i), ...
                    Grid.Generator.BusID(i), ...
                    Grid.Generator.Capacity(i), ...
                    Grid.Generator.BlackStartFlag(i), ...
                    Grid.Generator.RampingRate(i), ...
                    Grid.Generator.StartRequirement(i), ...
                    Grid.Generator.TimeToCrank(i), ...
                    Grid.Generator.MinOutputRate(i)*100, ...
                    Grid.Generator.Pmax(i)));
            end

            % Print load table
            nCri = length(Grid.Load.CriticalLoad.ID);
            nDisp = length(Grid.Load.DispatchableLoad.ID);
            dualPrint(fid, '\n--- Critical Loads ---\n');
            dualPrint(fid, sprintf('%-4s %-5s %-6s %-6s %-8s\n', 'ID', 'Bus', 'P', 'Q', 'Priority'));
            for i = 1:nCri
                dualPrint(fid, sprintf('%-4d %-5d %-6.3f %-6.3f %-8d\n', ...
                    Grid.Load.CriticalLoad.ID(i), ...
                    Grid.Load.CriticalLoad.BusID(i), ...
                    Grid.Load.CriticalLoad.P(i), ...
                    Grid.Load.CriticalLoad.Q(i), ...
                    Grid.Load.CriticalLoad.Priority(i)));
            end
            dualPrint(fid, '\n--- Dispatchable Loads ---\n');
            dualPrint(fid, sprintf('%-4s %-5s %-6s %-6s %-6s %-6s %-6s\n', ...
                'ID', 'Bus', 'P', 'Pmin', 'Pmax', 'Q', 'Blks'));
            for i = 1:nDisp
                dualPrint(fid, sprintf('%-4d %-5d %-6.3f %-6.3f %-6.3f %-6.3f %-6d\n', ...
                    Grid.Load.DispatchableLoad.ID(i), ...
                    Grid.Load.DispatchableLoad.BusID(i), ...
                    Grid.Load.DispatchableLoad.P(i), ...
                    Grid.Load.DispatchableLoad.Pmin(i), ...
                    Grid.Load.DispatchableLoad.Pmax(i), ...
                    Grid.Load.DispatchableLoad.Q(i), ...
                    Grid.Load.DispatchableLoad.Blocks(i)));
            end

            % Print network
            nLine = length(Grid.Line.ID);
            nTran = length(Grid.Transformer.ID);
            dualPrint(fid, sprintf('\n--- Network: %d lines, %d transformers, %d buses ---\n', ...
                nLine, nTran, length(Grid.Bus.ID)));

        case 'step_begin'
            dualPrint(fid, sprintf(['\n' ...
                '########################################################\n' ...
                '  STEP %d   |   System Time = %.1f min\n' ...
                '########################################################\n'], ...
                Grid.step, getTime(Grid, Grid.step-1)));

            % Show which generators are ON at start of this step
            genIsOn = GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step-1);
            if ~isempty(genIsOn)
                onIDs = find(genIsOn > 0);
            else
                onIDs = find(Grid.Generator.IsOn.Step_0 > 0);
            end
            dualPrint(fid, sprintf('  Generators ON: %s\n', mat2str(onIDs(:)')));

            % Show generator outputs
            genP = GetStepValue(Grid, 'Grid.Generator.P_Out', Grid.step-1);
            if ~isempty(genP)
                dualPrint(fid, '  Gen P_Out (pu):\n');
                for k = 1:length(onIDs)
                    gi = onIDs(k);
                    sr = Grid.Generator.StartRequirement(gi);
                    if genP(gi) <= -sr + 1e-6
                        tag = ' [Cranking]';
                    else
                        tag = '';
                    end
                    dualPrint(fid, sprintf('    Gen %d (Bus %d): P = %+.4f%s\n', ...
                        gi, Grid.Generator.BusID(gi), genP(gi), tag));
                end
            end

            % Show dispatchable load outputs
            dispP = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', Grid.step-1);
            if ~isempty(dispP) && any(dispP ~= 0)
                dualPrint(fid, '  DispLoad P_Out (pu):\n');
                for k = 1:length(dispP)
                    if dispP(k) ~= 0
                        dualPrint(fid, sprintf('    Load %d (Bus %d): P = %.4f\n', ...
                            k, Grid.Load.DispatchableLoad.BusID(k), dispP(k)));
                    end
                end
            end

            % Show energized buses
            busOn = GetStepValue(Grid, 'Grid.Bus.IsOn', Grid.step-1);
            if ~isempty(busOn)
                dualPrint(fid, sprintf('  Buses ON: %s\n', mat2str(find(busOn(:)'>0))));
            end

        case 'depth'
            D = varargin{1};
            dualPrint(fid, sprintf('  >> Search depth D = %d\n', D));

        case 'opf_attempt'
            targetID = varargin{1};
            success = varargin{2};
            % v3b3: support both gen and CL targets
            if isfield(Grid, 'CurrentTarget') && isstruct(Grid.CurrentTarget) ...
                    && strcmp(Grid.CurrentTarget.type, 'cl')
                targetBus = Grid.CurrentTarget.bus;
                if success
                    dualPrint(fid, sprintf('  [OK]  Connect CL %d (Bus %d) -> SUCCESS\n', ...
                        targetID, targetBus));
                else
                    dualPrint(fid, sprintf('  [--]  Connect CL %d (Bus %d) -> FAILED\n', ...
                        targetID, targetBus));
                end
            else
                if success
                    dualPrint(fid, sprintf('  [OK]  Crank Gen %d (Bus %d) -> SUCCESS\n', ...
                        targetID, Grid.Generator.BusID(targetID)));
                else
                    dualPrint(fid, sprintf('  [--]  Crank Gen %d (Bus %d) -> FAILED\n', ...
                        targetID, Grid.Generator.BusID(targetID)));
                end
            end

        case 'step_end'
            % Called after successful crank + UpdateGrid
            isIdle = isfield(Grid, 'IdleSteps') && ismember(Grid.step, Grid.IdleSteps);
            if isIdle
                dualPrint(fid, sprintf('\n  --- State after Step %d (IDLE — waiting for gen ramp) ---\n', Grid.step));
            else
                dualPrint(fid, sprintf('\n  --- State after Step %d ---\n', Grid.step));
            end

            t_now = getTime(Grid, Grid.step);
            dualPrint(fid, sprintf('  System Time: %.1f min\n', t_now));
            dualPrint(fid, sprintf('  Ramping Time this step: %.1f min\n', Grid.GeneratorTimePresent));
            dualPrint(fid, sprintf('  Branch Time this step: %.1f min\n', Grid.BranchTime));

            % Generator state table
            genIsOn = GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step);
            genP = GetStepValue(Grid, 'Grid.Generator.P_Out', Grid.step);
            if ~isempty(genIsOn) && ~isempty(genP)
                onIDs = find(genIsOn > 0);
                dualPrint(fid, sprintf('\n  %-4s %-5s %-10s %-10s %-10s %-10s\n', ...
                    'Gen', 'Bus', 'P_Out', 'Capacity', 'StartTime', 'Status'));
                dualPrint(fid, sprintf('  %s\n', repmat('-',1,55)));
                for k = 1:length(onIDs)
                    gi = onIDs(k);
                    st = Grid.Generator.StartTime(gi);
                    cap = Grid.Generator.Capacity(gi);
                    sr = Grid.Generator.StartRequirement(gi);
                    pout = genP(gi);
                    crank = Grid.Generator.TimeToCrank(gi);
                    crankEnd = st + crank;
                    if pout <= -sr + 1e-6
                        status = sprintf('Cranking(done@%.0f)', crankEnd);
                    elseif pout < cap * Grid.Generator.MinOutputRate(gi)
                        status = 'Ramping';
                    else
                        status = 'Online';
                    end
                    dualPrint(fid, sprintf('  %-4d %-5d %+10.4f %-10.2f %-10.1f %-s\n', ...
                        gi, Grid.Generator.BusID(gi), pout, cap, st, status));
                end
            end

            % Dispatchable load state
            dispP = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', Grid.step);
            if ~isempty(dispP) && any(dispP ~= 0)
                dualPrint(fid, sprintf('\n  %-4s %-5s %-10s %-10s\n', 'Load', 'Bus', 'P_Out', 'Pmax'));
                dualPrint(fid, sprintf('  %s\n', repmat('-',1,35)));
                for k = 1:length(dispP)
                    if dispP(k) ~= 0
                        dualPrint(fid, sprintf('  %-4d %-5d %-10.4f %-10.3f\n', ...
                            k, Grid.Load.DispatchableLoad.BusID(k), ...
                            dispP(k), Grid.Load.DispatchableLoad.Pmax(k)));
                    end
                end
            end

            % Energized buses and branches
            busOn = GetStepValue(Grid, 'Grid.Bus.IsOn', Grid.step);
            lineOn = GetStepValue(Grid, 'Grid.Line.IsOn', Grid.step);
            tranOn = GetStepValue(Grid, 'Grid.Transformer.IsOn', Grid.step);
            if ~isempty(busOn)
                dualPrint(fid, sprintf('\n  Buses ON (%d/%d): %s\n', ...
                    nnz(busOn), length(busOn), mat2str(find(busOn(:)'>0))));
            end
            if ~isempty(lineOn)
                onIdx = find(lineOn > 0);
                if ~isempty(onIdx)
                    lineStr = '';
                    for k = 1:length(onIdx)
                        li = onIdx(k);
                        lineStr = [lineStr sprintf('L%d(%d-%d) ', li, Grid.Line.I(li), Grid.Line.J(li))];
                    end
                    dualPrint(fid, sprintf('  Lines ON (%d/%d): %s\n', length(onIdx), length(lineOn), lineStr));
                end
            end
            if ~isempty(tranOn)
                onIdx = find(tranOn > 0);
                if ~isempty(onIdx)
                    tranStr = '';
                    for k = 1:length(onIdx)
                        ti = onIdx(k);
                        tranStr = [tranStr sprintf('T%d(%d-%d) ', ti, Grid.Transformer.I(ti), Grid.Transformer.J(ti))];
                    end
                    dualPrint(fid, sprintf('  Trans ON (%d/%d): %s\n', length(onIdx), length(tranOn), tranStr));
                end
            end

            % Lines NOT energized
            if ~isempty(lineOn)
                offIdx = find(lineOn == 0);
                if ~isempty(offIdx)
                    offStr = '';
                    for k = 1:length(offIdx)
                        li = offIdx(k);
                        offStr = [offStr sprintf('L%d(%d-%d) ', li, Grid.Line.I(li), Grid.Line.J(li))];
                    end
                    dualPrint(fid, sprintf('  Lines OFF: %s\n', offStr));
                end
            end

            % Power balance summary
            if ~isempty(genP) && ~isempty(genIsOn)
                totalGen = sum(genP(genIsOn > 0));
                totalLoad = 0;
                if ~isempty(dispP); totalLoad = totalLoad + sum(dispP); end
                criP = 0;
                if isfield(Grid.Load, 'CriticalLoad')
                    criOnBuses = find(busOn > 0);
                    for k = 1:length(Grid.Load.CriticalLoad.ID)
                        if any(criOnBuses == Grid.Load.CriticalLoad.BusID(k))
                            criP = criP + Grid.Load.CriticalLoad.P(k);
                        end
                    end
                end
                netBalance = totalGen - totalLoad - criP;
                dualPrint(fid, sprintf('\n  Power Balance: Gen=%.4f  DispLoad=%.4f  CriLoad=%.4f  Mismatch=%.6f pu\n', ...
                    totalGen, totalLoad, criP, netBalance));
            end

        case 'failed'
            dualPrint(fid, sprintf('\n  *** FAILED: Could not crank any generator at Step %d ***\n', Grid.step));

        case 'final'
            dualPrint(fid, '\n================================================================\n');
            dualPrint(fid, '  RESTORATION SUMMARY\n');
            dualPrint(fid, '================================================================\n');

            nGen = length(Grid.Generator.ID);
            t_last = getTime(Grid, Grid.step);

            % --- Per-generator milestone table ---
            dualPrint(fid, sprintf('\n  %-4s %-5s %-8s %-10s %-10s %-12s %-12s\n', ...
                'Gen', 'Bus', 'Cap', 'StartTime', 'CrankDone', 'MinOutTime', 'Status'));
            dualPrint(fid, sprintf('  %s\n', repmat('-',1,70)));

            maxCrankDone = 0;
            maxMinOutTime = 0;

            for i = 1:nGen
                st = Grid.Generator.StartTime(i);
                cap = Grid.Generator.Capacity(i);
                crank = Grid.Generator.TimeToCrank(i);
                rp = Grid.Generator.RampingRate(i);
                amin = Grid.Generator.MinOutputRate(i);

                if Grid.Generator.BlackStartFlag(i) == 1
                    status = 'BlackStart';
                    crankDone = 0;
                    minOutTime = 0;
                elseif st > 0
                    crankDone = st + crank;
                    % Time to ramp from -SR to Capacity*MinOutputRate
                    sr = Grid.Generator.StartRequirement(i);
                    pMinOut = cap * amin;
                    rampTime = (pMinOut + sr) / (rp / 60);  % minutes
                    minOutTime = crankDone + rampTime;
                    status = sprintf('Start@%.1f', st);
                    maxCrankDone = max(maxCrankDone, crankDone);
                    maxMinOutTime = max(maxMinOutTime, minOutTime);
                else
                    status = 'NOT started';
                    crankDone = NaN;
                    minOutTime = NaN;
                end
                dualPrint(fid, sprintf('  %-4d %-5d %-8.2f %-10.1f %-10.1f %-12.1f %-12s\n', ...
                    i, Grid.Generator.BusID(i), cap, st, crankDone, minOutTime, status));
            end

            % --- Timeline ---
            dualPrint(fid, '\n  Step Timeline:\n');
            for s = 0:Grid.step
                fieldname = sprintf('Step_%d', s);
                if isfield(Grid.Time, fieldname)
                    t = Grid.Time.(fieldname);
                    dualPrint(fid, sprintf('    Step %d: t = %.1f min\n', s, t));
                end
            end

            % --- Restoration milestones ---
            % M1 = max(last NBS gen started, last CL connected)
            maxStartTime = 0;
            for i = 1:nGen
                if Grid.Generator.BlackStartFlag(i) == 1; continue; end
                st = Grid.Generator.StartTime(i);
                if st > 0
                    maxStartTime = max(maxStartTime, st);
                end
            end
            % Find last CL connection time
            nCL_h = length(Grid.Load.CriticalLoad.ID);
            lastCLTime = 0;
            for ci = 1:nCL_h
                for s = 1:Grid.step
                    clOn_s = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', s);
                    if ~isempty(clOn_s) && clOn_s(ci)
                        lastCLTime = max(lastCLTime, getTime(Grid, s));
                        break;  % found first step this CL is on
                    end
                end
            end
            tM1 = max(maxStartTime, lastCLTime);
            dualPrint(fid, '\n  ========== MILESTONES ==========\n');
            dualPrint(fid, sprintf('  M1  All gen cranking & CL connected: %.1f min\n', tM1));
            dualPrint(fid, sprintf('  M2  All generators finished cranking: %.1f min\n', maxCrankDone));
            dualPrint(fid, sprintf('  M3  All generators at minimum output: %.1f min\n', maxMinOutTime));
            dualPrint(fid, '  =================================\n');

            % --- Energized vs unused lines ---
            lastLineOn = GetStepValue(Grid, 'Grid.Line.IsOn', Grid.step);
            lastTranOn = GetStepValue(Grid, 'Grid.Transformer.IsOn', Grid.step);
            if ~isempty(lastLineOn)
                onIdx = find(lastLineOn > 0);
                offIdx = find(lastLineOn == 0);
                dualPrint(fid, sprintf('\n  Lines energized (%d/%d):', length(onIdx), length(lastLineOn)));
                for k = 1:length(onIdx)
                    li = onIdx(k);
                    dualPrint(fid, sprintf(' L%d(%d-%d)', li, Grid.Line.I(li), Grid.Line.J(li)));
                end
                dualPrint(fid, sprintf('\n  Lines unused    (%d/%d):', length(offIdx), length(lastLineOn)));
                for k = 1:length(offIdx)
                    li = offIdx(k);
                    dualPrint(fid, sprintf(' L%d(%d-%d)', li, Grid.Line.I(li), Grid.Line.J(li)));
                end
                dualPrint(fid, '\n');
            end
            if ~isempty(lastTranOn)
                onIdx = find(lastTranOn > 0);
                offIdx = find(lastTranOn == 0);
                if ~isempty(offIdx)
                    dualPrint(fid, sprintf('  Transformers unused (%d/%d):', length(offIdx), length(lastTranOn)));
                    for k = 1:length(offIdx)
                        ti = offIdx(k);
                        dualPrint(fid, sprintf(' T%d(%d-%d)', ti, Grid.Transformer.I(ti), Grid.Transformer.J(ti)));
                    end
                    dualPrint(fid, '\n');
                end
            end

            % --- Unenergized buses ---
            lastBusOn = GetStepValue(Grid, 'Grid.Bus.IsOn', Grid.step);
            if ~isempty(lastBusOn)
                offBus = find(lastBusOn == 0);
                if ~isempty(offBus)
                    dualPrint(fid, sprintf('  Buses NOT energized: %s\n', mat2str(offBus(:)')));
                end
            end

            dualPrint(fid, '\n================================================================\n');

            if fid > 0
                fclose(fid);
                fid = -1;
                fprintf('  Log saved to: Monitoring/HITS_log.txt\n');
            end
    end
end

function dualPrint(fid, str)
    fprintf('%s', str);
    if fid > 0
        fprintf(fid, '%s', str);
    end
end

function t = getTime(Grid, step)
    fieldname = sprintf('Step_%d', step);
    if isfield(Grid.Time, fieldname)
        t = Grid.Time.(fieldname);
    else
        t = 0;
    end
end
