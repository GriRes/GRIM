% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


GRM1_LoopInit;
HITS_Logger(Grid, 'init');

%% =================== Backtrack state ===================
bt_snapshots    = {};     % bt_snapshots{k} = Grid BEFORE step k
bt_chosen       = {};     % bt_chosen{k}    = target key chosen at step k
bt_skip         = {};     % bt_skip{k}      = cell array of keys to skip at step k
bt_maxBacktrack = Grid.Config.MaxBacktrack;
bt_maxSteps     = Grid.Config.MaxSteps;

% Extend step budget for LEG ramp steps
if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
    nLEG_bt = length(Grid.Load.LEG.ID);
    legExtraSteps = 0;
    for li = 1:nLEG_bt
        % Each LEG needs P_nom / (R_max * dt) steps to ramp
        rampSteps = ceil(Grid.Load.LEG.P_nom(li) / ...
            (Grid.Load.LEG.R_max(li) * Grid.Parameters.TimeStep));
        legExtraSteps = legExtraSteps + rampSteps;
    end
    bt_maxSteps = bt_maxSteps + legExtraSteps;
    fprintf('[BACKTRACK] LEG step budget: +%d steps (total max = %d)\n', ...
        legExtraSteps, bt_maxSteps);
end

fprintf('[GRIM] Backtracking solver (incremental, 2-layer BD) active.\n\n');

%% =================== Main Loop ===================
% Terminate when all NBS generators started AND all CLs connected AND all LEGs reconnected
while any(GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step) == 0) || ...
      any(GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step) == 0) || ...
      LEG_AnyPending(Grid)

    %% ---- Prepare next step ----
    pre_step_Grid = Grid;                % snapshot BEFORE step increment
    Grid.step     = Grid.step + 1;
    next_step     = Grid.step;

    if next_step > bt_maxSteps
        fprintf('[BACKTRACK] Safety limit (%d steps) reached. Aborting.\n', bt_maxSteps);
        break;
    end

    % Save snapshot and ensure skip list exists
    bt_snapshots{next_step} = pre_step_Grid;
    if length(bt_skip) < next_step || ~iscell(bt_skip{next_step})
        bt_skip{next_step} = {};
    end

    % Initialize step-level fields
    Grid.Bus.BusSet             = [];
    IncreaseDepthFlag           = 1;  %#ok<NASGU>  (for HITS_Logger compat)
    Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', Grid.step, ...
                           Grid.Parameters.Depth - 1);

    %% ---- Execute one BD step ----
    [step_ok, Grid, chosen_key] = GRIM_ExecuteBDStep(Grid, bt_skip{next_step});

    if step_ok
        bt_chosen{Grid.step} = chosen_key;
        continue;  % proceed to next step
    end

    %% ---- Check if only LEGs are pending (gen+CL all done) ----
    %  When only LEG ramp steps remain, backtracking is counterproductive
    %  because undoing a gen/CL step won't help a LEG OPF that fails due
    %  to voltage limits. Detect this and exit gracefully.
    allGenDone = all(GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step - 1) > 0);
    allCLDone  = all(GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step - 1) > 0);
    legPending_bt = false;
    if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
        legOn_bt = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', Grid.step - 1);
        legPending_bt = any(legOn_bt == 0);
    end
    onlyLEGpending = allGenDone && allCLDone && legPending_bt;

    if onlyLEGpending
        fprintf('\n  [BACKTRACK] Only LEG targets remain but OPF cannot complete them.\n');
        fprintf('  [BACKTRACK] Declaring LEG restoration INCOMPLETE.\n');
        Grid = pre_step_Grid;  % restore to last committed state
        HITS_Logger(Grid, 'failed');
        break;
    end

    %% ---- BD exhausted: backtrack up to 2 layers ----
    fprintf('\n  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n');
    fprintf('  [BACKTRACK] Step %d FAILED -- no feasible target.\n', Grid.step);
    fprintf('  !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n');

    backtrack_ok = false;

    for layer = 1:bt_maxBacktrack
        % Which step to redo?  Roll back from current Grid.step
        rollback_to = Grid.step - 1;

        if rollback_to < 1
            fprintf('  [BACKTRACK] Layer %d: cannot go before step 1.\n', layer);
            break;
        end

        % Ensure there was a choice at rollback_to that we can skip
        if rollback_to > length(bt_chosen) || isempty(bt_chosen{rollback_to})
            fprintf('  [BACKTRACK] Layer %d: no recorded choice at step %d.\n', ...
                layer, rollback_to);
            break;
        end

        % Add the old choice to the skip list for rollback_to
        old_key = bt_chosen{rollback_to};

        % An idle (waiting) step has no alternative: the state before it
        % is unchanged, so every target fails again and the step idles
        % again. Undoing it would only repeat the same sequence without
        % end, so the search stops here.
        if strcmp(old_key, 'idle')
            fprintf('  [BACKTRACK] Layer %d: step %d was an idle step with no alternative.\n', ...
                layer, rollback_to);
            break;
        end
        bt_skip{rollback_to}{end+1} = old_key;

        fprintf('  [BACKTRACK] Layer %d: undo step %d (was %s). Skip list: {%s}\n', ...
            layer, rollback_to, old_key, strjoin(bt_skip{rollback_to}, ', '));

        % Clear skip lists for all subsequent steps (fresh slate)
        for ss = (rollback_to + 1) : length(bt_skip)
            bt_skip{ss} = {};
        end

        % Restore state to BEFORE rollback_to
        if rollback_to <= length(bt_snapshots) && ~isempty(bt_snapshots{rollback_to})
            Grid = bt_snapshots{rollback_to};
            % Grid.step is now rollback_to - 1 (from the snapshot)
            fprintf('  [BACKTRACK] Restored to before step %d (time=%.1f)\n', ...
                rollback_to, GetStepValue(Grid, 'Grid.Time', Grid.step));
        else
            fprintf('  [BACKTRACK] No snapshot for step %d.\n', rollback_to);
            break;
        end

        % Re-attempt: increment step and retry
        Grid.step = Grid.step + 1;   % = rollback_to
        Grid.Bus.BusSet = [];
        Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', Grid.step, ...
                               Grid.Parameters.Depth - 1);

        [step_ok, Grid, chosen_key] = GRIM_ExecuteBDStep(Grid, bt_skip{rollback_to});

        if step_ok
            bt_chosen{Grid.step} = chosen_key;
            backtrack_ok = true;
            fprintf('  [BACKTRACK] Layer %d succeeded with %s at step %d.\n', ...
                layer, chosen_key, Grid.step);
            break;
        else
            fprintf('  [BACKTRACK] Layer %d: step %d also exhausted.\n', ...
                layer, rollback_to);
            % Grid.step = rollback_to; next layer iteration:
            % rollback_to = Grid.step - 1 = rollback_to - 1 (goes further back)
        end
    end

    if ~backtrack_ok
        fprintf('\n  [BACKTRACK] Exhausted all alternatives (max %d layers).\n', bt_maxBacktrack);
        fprintf('  [BACKTRACK] Restoration INCOMPLETE.\n\n');
        HITS_Logger(Grid, 'failed');
        break;
    end
end
