% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [success, Grid, chosen_key] = GRIM_ExecuteBDStep(Grid, skip_keys)
% GRIM_ExecuteBDStep  Try to complete one restoration step
%
%   1. Searches BD (incrementing depth until targets appear)
%   2. Builds mixed gen+CL priority list
%   3. Tries each target in priority order:
%        EnergizePath → OPF → commit if feasible
%   4. Skips targets whose key is in skip_keys
%
%   Returns:
%     success    - 1 if a target was committed, 0 otherwise
%     Grid       - updated Grid (committed if success, unchanged if not)
%     chosen_key - string key of committed target ('gen_3', 'cl_2', etc.)

success    = 0;
chosen_key = '';

%% ---- Update LEG state (fuel depletion, urgency) ----
if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
    Grid = LEG_UpdateState(Grid);
end

maxDepth    = max(Grid.Bus.ID);
prev_nBus   = 0;

%% ---- Step counter (Grid.step was already incremented by caller) ----
step_num = Grid.step;

fprintf('\n~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~\n');
fprintf('Step=%d\n', step_num);

%% ---- Depth loop: expand BD until targets found or exhausted ----
Grid_clean = Grid;  % fallback if no targets found at any depth
stepFreqBound = false;  % true if any candidate this step was freq-check rejected

% Check if LEG buses are unreachable (need full depth expansion)
legBusesNeeded = [];
if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
    legOn_check = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', step_num - 1);
    for li = 1:length(Grid.Load.LEG.ID)
        if legOn_check(li) == 0
            legBusesNeeded = [legBusesNeeded, double(Grid.Load.LEG.BusID(li))]; %#ok<AGROW>
        end
    end
end

for D = 1:maxDepth
    Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', step_num, D);

    % Build topology and find reachable buses
    Grid = GRM1_FormTM(Grid);
    Grid = GRM1_DepthBusSet(Grid);

    curr_nBus = length(Grid.Bus.BusSet);
    if D > 1 && curr_nBus == prev_nBus
        % Don't break early if LEG buses still not in BusSet
        allLEGFound = isempty(legBusesNeeded) || ...
            all(ismember(legBusesNeeded, Grid.Bus.BusSet));
        if allLEGFound
            fprintf('  [DEPTH] D=%d: no new buses (%d). Stopping.\n', D, curr_nBus);
            break;
        else
            fprintf('  [DEPTH] D=%d: no new buses, but LEG bus(es) still unreachable. Continuing.\n', D);
        end
    end
    prev_nBus = curr_nBus;

    if D == 1
        fprintf('~~~~~~~~~~~~~~~~~~~~~~~~~\nD=%d\n', D);
    else
        fprintf('Increase depth. D=%d\n', D);
    end
    HITS_Logger(Grid, 'depth', D);

    % Build priority list from BD
    Grid = GRM1_BuildPriorityList(Grid);
    plist = Grid.PriorityList;

    if isempty(plist)
        continue;   % no targets at this depth, go deeper
    end

    % Save the full Grid BEFORE any attempt so we can revert on failure
    Grid_clean = Grid;

    %% ---- Try each target in priority order ----
    for idx = 1:length(plist)
        target = plist(idx);
        key    = sprintf('%s_%d', target.type, target.id);

        % Skip if blacklisted
        if ~isempty(skip_keys) && any(strcmp(key, skip_keys))
            fprintf('  [SKIP] %s (previously tried)\n', key);
            continue;
        end

        % Restore clean state for this attempt
        Grid = Grid_clean;

        % Set current target
        Grid.CurrentTarget     = target;
        Grid.CurrentTarget_Key = key;

        % For backward compat: set fields used by OPF / CalculateTime
        if strcmp(target.type, 'gen')
            Grid.GeneratorsWaitForStart = target.id;
            Grid.NextGeneratorReference = 1;
        else
            Grid.GeneratorsWaitForStart = [];
            Grid.NextGeneratorReference = 0;
        end

        % For LEG targets: compute the ramp increment for OPF
        if strcmp(target.type, 'leg')
            Grid.CurrentLEGStep = LEG_PrepareStep(Grid, target.id);
        else
            Grid.CurrentLEGStep = [];
        end

        % Energize path to this single target
        Grid.Success = [];  % clear stale OPF result before path search
        Grid = GRM1_EnergizePath(Grid);

        % Check if EnergizePath flagged unreachable
        if isfield(Grid, 'Success') && isscalar(Grid.Success) && Grid.Success == 0 && Grid.BranchTime == 0
            fprintf('  Target %s (bus %d): no path. Skipping.\n', key, target.bus);
            continue;
        end

        % ---- Frequency/RoCoF pre-check (skipped entirely when disabled) ----
        if Grid.Config.EnableFreqCheck
            allTime_fc      = GetStepValue(Grid, 'Grid.Time', step_num - 1) + Grid.BranchTime;
            genOn_prev_fc   = GetStepValue(Grid, 'Grid.Generator.IsOn', step_num - 1);
            genStartTime_fc = Grid.Generator.StartTime;
            genCrank_fc     = Grid.Generator.TimeToCrank;

            % Units mid-crank (StartTime set, still inside TimeToCrank) are a
            % load, not a source -- they contribute zero inertia (sec.2).
            crankingNow_fc = (genStartTime_fc > 0) & ...
                             (allTime_fc < genStartTime_fc + genCrank_fc);
            genOnline_fc = (genOn_prev_fc(:) > 0) & ~crankingNow_fc(:);

            switch target.type
                case 'cl'
                    dP_step_fc = Grid.Load.CriticalLoad.P(target.id);
                case 'leg'
                    dP_step_fc = Grid.CurrentLEGStep.delta_p;
                otherwise   % 'gen': crank load = StartRequirement
                    dP_step_fc = Grid.Generator.StartRequirement(target.id);
            end

            [fc_pass, fc_dP_allowed, fc_info] = GRIM_FreqCheck( ...
                Grid.Generator.H, Grid.Generator.Capacity, genOnline_fc, ...
                dP_step_fc, Grid.Config);

            if ~fc_pass
                stepFreqBound = true;
                fprintf(['  Target %s (bus %d): FREQ CHECK FAILED ' ...
                    '(dP_step=%.4f > dP_allowed=%.4f, RoCoF=%.4f Hz/s). Skipping.\n'], ...
                    key, target.bus, dP_step_fc, fc_dP_allowed, fc_info.RoCoF_at_dP);
                continue;
            end
        end

        % Run OPF
        Grid = GRM1_OPF(Grid);

        HITS_Logger(Grid, 'opf_attempt', target.id, Grid.Success);

        if Grid.Success == 1
            fprintf('  Target %s (bus %d): OPF SUCCEED!\n', key, target.bus);

            if Grid.Config.EnableFreqCheck
                fc_record             = fc_info;
                fc_record.target_type = target.type;
                fc_record.target_id   = target.id;
                fc_record.dP_step     = dP_step_fc;
                fc_record.dP_allowed  = fc_dP_allowed;
                Grid = UpdateStepValue(Grid, 'Grid.FreqCheck', step_num, fc_record);
            end

            % Compute time and commit
            % Both gen and CL targets: online generators may ramp
            Grid = GRM1_CalculateTime(Grid);
            Grid = GRM1_UpdateGrid(Grid);

            % LEG-specific: update p_grid and check completion
            if strcmp(target.type, 'leg')
                Grid = LEG_CommitStep(Grid, target.id);
            end

            % Reset idle counter on successful non-idle step
            Grid.ConsecIdle = 0;

            success    = 1;
            chosen_key = key;
            Grid.ConsecIdle = 0;  % reset consecutive idle counter
            Grid = local_BumpFreqBind(Grid, stepFreqBound);

            HITS_Logger(Grid, 'step_end');
            return;
        else
            fprintf('  Target %s (bus %d): OPF FAILED.\n', key, target.bus);
        end
    end
    % All targets at this depth failed; try deeper
end

% If we get here, no target at any depth succeeded
fprintf('  [BD] All targets exhausted at step %d.\n', step_num);

% Check if idle step is needed: all gens started but CLs/LEGs still pending
allGenOn = all(GetStepValue(Grid_clean, 'Grid.Generator.IsOn', step_num - 1) > 0);
clOn_prev = GetStepValue(Grid_clean, 'Grid.Load.CriticalLoad.IsOn', step_num - 1);
anyCLOff  = any(clOn_prev == 0);
anyLEGOff = false;
if isfield(Grid_clean.Load, 'LEG') && ~isempty(Grid_clean.Load.LEG.ID)
    legOn_prev = GetStepValue(Grid_clean, 'Grid.Load.LEG.IsOn', step_num - 1);
    anyLEGOff = any(legOn_prev == 0);
end

% Track consecutive idle steps to prevent infinite loops
if ~isfield(Grid_clean, 'ConsecIdle'); Grid_clean.ConsecIdle = 0; end
maxConsecIdle = 5;

if allGenOn && (anyCLOff || anyLEGOff) && Grid_clean.ConsecIdle < maxConsecIdle
    % --- Idle step: advance time by dt, ramp generators, no new target ---
    pendingStr = '';
    if anyCLOff; pendingStr = sprintf('%d CL(s)', sum(clOn_prev == 0)); end
    if anyLEGOff
        if ~isempty(pendingStr); pendingStr = [pendingStr ', ']; end
        pendingStr = [pendingStr sprintf('%d LEG(s)', sum(legOn_prev == 0))];
    end
    fprintf('  [IDLE] All gens started, %s pending. Advancing time by dt. (idle #%d)\n', ...
        pendingStr, Grid_clean.ConsecIdle + 1);

    Grid = Grid_clean;
    dt = Grid.Parameters.TimeStep;
    t_prev = GetStepValue(Grid, 'Grid.Time', step_num - 1);
    t_now  = t_prev + dt;

    % Copy previous step state to current step
    Grid = UpdateStepValue(Grid, 'Grid.Bus.IsOn',                    step_num, GetStepValue(Grid, 'Grid.Bus.IsOn', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Bus.TimeOn',                  step_num, GetStepValue(Grid, 'Grid.Bus.TimeOn', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Line.IsOn',                   step_num, GetStepValue(Grid, 'Grid.Line.IsOn', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Transformer.IsOn',            step_num, GetStepValue(Grid, 'Grid.Transformer.IsOn', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Generator.IsOn',              step_num, GetStepValue(Grid, 'Grid.Generator.IsOn', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn',      step_num, clOn_prev);
    Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn',  step_num, GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', step_num, GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.Q_Out', step_num, GetStepValue(Grid, 'Grid.Load.DispatchableLoad.Q_Out', step_num - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Time',                        step_num, t_now);

    % Update generator P_Out via ramping trajectory
    genPOut = GetStepValue(Grid, 'Grid.Generator.P_Out', step_num - 1);
    nG = length(Grid.Generator.ID);
    for gi = 1:nG
        sr = Grid.Generator.StartRequirement(gi);
        if sr < 1e-10; continue; end  % BS gen: no ramping update needed
        st = Grid.Generator.StartTime(gi);
        if st <= 0; continue; end     % not started
        t1 = st + Grid.Generator.TimeToCrank(gi);
        if t_now > t1
            k_ramp  = Grid.Generator.RampingRate(gi) / 60;
            C_gross = Grid.Generator.Capacity(gi) + sr;
            gross   = min(k_ramp * (t_now - t1), C_gross);
            P_traj  = gross - sr;
            genPOut(gi) = max(genPOut(gi), P_traj);
        elseif t_now > st
            % Still cranking
            genPOut(gi) = -sr;
        end
    end
    Grid = UpdateStepValue(Grid, 'Grid.Generator.P_Out', step_num, genPOut);

    % Propagate LEG state to current step
    if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
        Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.IsOn',     step_num, GetStepValue(Grid, 'Grid.Load.LEG.IsOn', step_num - 1));
        Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.p_grid',   step_num, GetStepValue(Grid, 'Grid.Load.LEG.p_grid', step_num - 1));
        Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.T_remain', step_num, GetStepValue(Grid, 'Grid.Load.LEG.T_remain', step_num - 1));
        Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.rho',      step_num, GetStepValue(Grid, 'Grid.Load.LEG.rho', step_num - 1));
        Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.U',        step_num, GetStepValue(Grid, 'Grid.Load.LEG.U', step_num - 1));
    end

    success    = 1;
    chosen_key = 'idle';
    Grid.ConsecIdle = Grid_clean.ConsecIdle + 1;

    % Mark this step as idle
    if ~isfield(Grid, 'IdleSteps'); Grid.IdleSteps = []; end
    Grid.IdleSteps(end+1) = step_num;

    % Set fields for HITS_Logger compatibility
    Grid.GeneratorTimePresent = dt;
    Grid.BranchTime = 0;

    Grid = local_BumpFreqBind(Grid, stepFreqBound);

    % Log idle step
    HITS_Logger(Grid, 'step_end');
    return;
end

% If max consecutive idle reached, warn
if allGenOn && (anyCLOff || anyLEGOff) && Grid_clean.ConsecIdle >= maxConsecIdle
    fprintf('  [IDLE] Max consecutive idle steps (%d) reached. Returning failure.\n', maxConsecIdle);
end

% Restore clean state (undo any partial temp modifications)
Grid = Grid_clean;
Grid = local_BumpFreqBind(Grid, stepFreqBound);

end

%% ================= helpers =================
function Grid = local_BumpFreqBind(Grid, stepFreqBound)
% local_BumpFreqBind  Count steps where the freq/RoCoF check rejected at
%   least one candidate target this step (Grid.Config.EnableFreqCheck
%   must be on for stepFreqBound to ever be true; no-op otherwise).
if Grid.Config.EnableFreqCheck && stepFreqBound
    if ~isfield(Grid, 'FreqCheck_BindCount')
        Grid.FreqCheck_BindCount = 0;
    end
    Grid.FreqCheck_BindCount = Grid.FreqCheck_BindCount + 1;
end
end
