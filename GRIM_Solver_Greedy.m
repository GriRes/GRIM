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

maxSteps = Grid.Config.MaxSteps;

% Extend step budget for LEG ramp steps
if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
    nLEG_gs = length(Grid.Load.LEG.ID);
    legExtra_gs = 0;
    for li = 1:nLEG_gs
        rampSteps = ceil(Grid.Load.LEG.P_nom(li) / ...
            (Grid.Load.LEG.R_max(li) * Grid.Parameters.TimeStep));
        legExtra_gs = legExtra_gs + rampSteps;
    end
    maxSteps = maxSteps + legExtra_gs;
    fprintf('[GREEDY] LEG step budget: +%d steps (total max = %d)\n', ...
        legExtra_gs, maxSteps);
end

fprintf('[GRIM] Greedy solver (incremental, no backtracking) active.\n\n');

%% =================== Main Loop ===================
% Terminate when all NBS generators started AND all CLs connected AND all LEGs reconnected
while any(GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step) == 0) || ...
      any(GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step) == 0) || ...
      LEG_AnyPending(Grid)

    pre_step_Grid = Grid;
    Grid.step     = Grid.step + 1;

    if Grid.step > maxSteps
        fprintf('[GREEDY] Safety limit (%d steps) reached. Aborting.\n', maxSteps);
        break;
    end

    % Initialize step fields
    Grid.Bus.BusSet = [];
    Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', Grid.step, ...
                           Grid.Parameters.Depth - 1);

    %% ---- Execute one BD step (no skip list) ----
    [step_ok, Grid, ~] = GRIM_ExecuteBDStep(Grid, {});

    if step_ok
        continue;  % next step
    end

    %% ---- BD exhausted: greedy gives up ----
    fprintf('\n');
    fprintf('  [GREEDY] Step %d FAILED -- no feasible target at any depth.\n', Grid.step);
    fprintf('  [GREEDY] Restoration INCOMPLETE (try backtrack mode).\n\n');
    Grid = pre_step_Grid;   % restore to last committed state
    HITS_Logger(Grid, 'failed');
    break;
end
