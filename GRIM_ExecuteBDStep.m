% GRIM(TM) — Generic Restoration Intelligent Milestone v3.0.0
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

maxDepth    = max(Grid.Bus.ID);
prev_nBus   = 0;

%% ---- Step counter (Grid.step was already incremented by caller) ----
step_num = Grid.step;

fprintf('\n~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~\n');
fprintf('Step=%d\n', step_num);

%% ---- Depth loop: expand BD until targets found or exhausted ----
Grid_clean = Grid;  % fallback if no targets found at any depth
for D = 1:maxDepth
    Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', step_num, D);

    % Build topology and find reachable buses
    Grid = GRM1_FormTM(Grid);
    Grid = GRM1_DepthBusSet(Grid);

    curr_nBus = length(Grid.Bus.BusSet);
    if D > 1 && curr_nBus == prev_nBus
        fprintf('  [DEPTH] D=%d: no new buses (%d). Stopping.\n', D, curr_nBus);
        break;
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

        % Energize path to this single target
        Grid = GRM1_EnergizePath(Grid);

        % Check if EnergizePath flagged unreachable
        if isfield(Grid, 'Success') && Grid.Success == 0 && Grid.BranchTime == 0
            fprintf('  Target %s (bus %d): no path. Skipping.\n', key, target.bus);
            continue;
        end

        % Run OPF
        Grid = GRM1_OPF(Grid);

        HITS_Logger(Grid, 'opf_attempt', target.id, Grid.Success);

        if Grid.Success == 1
            fprintf('  Target %s (bus %d): OPF SUCCEED!\n', key, target.bus);

            % Compute time and commit
            % Both gen and CL targets: online generators may ramp
            Grid = GRM1_CalculateTime(Grid);
            Grid = GRM1_UpdateGrid(Grid);

            success    = 1;
            chosen_key = key;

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

% Check if idle step is needed: all gens started but CLs still pending
allGenOn = all(GetStepValue(Grid_clean, 'Grid.Generator.IsOn', step_num - 1) > 0);
clOn_prev = GetStepValue(Grid_clean, 'Grid.Load.CriticalLoad.IsOn', step_num - 1);
anyCLOff  = any(clOn_prev == 0);

if allGenOn && anyCLOff
    % --- Idle step: advance time by dt, ramp generators, no new target ---
    fprintf('  [IDLE] All gens started, %d CL(s) pending. Advancing time by dt.\n', ...
        sum(clOn_prev == 0));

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

    success    = 1;
    chosen_key = 'idle';

    % Mark this step as idle
    if ~isfield(Grid, 'IdleSteps'); Grid.IdleSteps = []; end
    Grid.IdleSteps(end+1) = step_num;

    % Set fields for HITS_Logger compatibility
    Grid.GeneratorTimePresent = dt;
    Grid.BranchTime = 0;

    % Log idle step
    HITS_Logger(Grid, 'step_end');
    return;
end

% Restore clean state (undo any partial temp modifications)
Grid = Grid_clean;

end
