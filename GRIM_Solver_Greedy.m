% GRIM(TM) — Generic Restoration Intelligent Milestone v3.0.0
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

fprintf('[GRIM] Greedy solver (incremental, no backtracking) active.\n\n');

%% =================== Main Loop ===================
% Terminate when all NBS generators have been started AND all CLs connected
while any(GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step) == 0) || ...
      any(GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step) == 0)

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
