% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later


function Grid = LEG_CommitStep(Grid, legID)
% LEG_CommitStep  After successful OPF, update LEG grid power and status
%
%   Increments p_grid by the ramp step. If p_grid reaches P_nom, sets
%   IsOn = 1 (fully reconnected).

step = Grid.step;
ls   = Grid.CurrentLEGStep;

p_grid_prev = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', step - 1);
legOn_prev  = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', step - 1);

p_grid_new = p_grid_prev;
legOn_new  = legOn_prev;

p_grid_new(legID) = p_grid_prev(legID) + ls.delta_p;

% Check completion
if p_grid_new(legID) >= Grid.Load.LEG.P_nom(legID) - 1e-8
    p_grid_new(legID) = Grid.Load.LEG.P_nom(legID);
    legOn_new(legID)  = 1;
    fprintf('  [LEG] LEG %d fully reconnected (P_grid = %.4f pu)\n', ...
        legID, p_grid_new(legID));
else
    fprintf('  [LEG] LEG %d ramp step: P_grid = %.4f / %.4f pu\n', ...
        legID, p_grid_new(legID), Grid.Load.LEG.P_nom(legID));
end

Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.p_grid', step, p_grid_new);
Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.IsOn',   step, legOn_new);

% Propagate T_remain, rho, U to current step
Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.T_remain', step, ...
    GetStepValue(Grid, 'Grid.Load.LEG.T_remain', step - 1));
Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.rho', step, ...
    GetStepValue(Grid, 'Grid.Load.LEG.rho', step - 1));
Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.U', step, ...
    GetStepValue(Grid, 'Grid.Load.LEG.U', step - 1));

% Clean up
Grid.CurrentLEGStep = [];

end
