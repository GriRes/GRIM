% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later


function Grid = LEG_UpdateState(Grid)
% LEG_UpdateState  Update fuel remaining, cold-start flag, and urgency
%
%   Called at the beginning of each step, BEFORE BuildPriorityList.
%   Updates step-1 state so BuildPriorityList reads current values.

step = Grid.step;
if step < 1; return; end

nLEG = length(Grid.Load.LEG.ID);
dt   = Grid.Parameters.TimeStep;  % minutes

T_remain_prev = GetStepValue(Grid, 'Grid.Load.LEG.T_remain', step - 1);
rho_prev      = GetStepValue(Grid, 'Grid.Load.LEG.rho', step - 1);
p_grid_prev   = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', step - 1);

T_remain_new = zeros(nLEG, 1);
rho_new      = zeros(nLEG, 1);
U_new        = zeros(nLEG, 1);

for i = 1:nLEG
    P_nom = Grid.Load.LEG.P_nom(i);
    pri   = double(Grid.Load.LEG.Priority(i));
    if pri < 1; pri = 1; end
    weight = 1.0 / pri;

    if p_grid_prev(i) >= P_nom
        % Already fully reconnected — no fuel consumption
        T_remain_new(i) = T_remain_prev(i);  % frozen
        rho_new(i) = 0;
        U_new(i)   = 0;
    else
        % Still on diesel (fully or partially)
        % Diesel supplies (P_nom - p_grid), fuel burns proportionally
        diesel_fraction = (P_nom - p_grid_prev(i)) / max(P_nom, 1e-6);
        fuel_consumed   = dt * diesel_fraction;  % minutes of full-load equivalent
        T_remain_new(i) = max(T_remain_prev(i) - fuel_consumed, 0);

        % Cold-start check: once cold, stays cold
        if T_remain_new(i) <= 0
            rho_new(i) = 1;
        else
            rho_new(i) = rho_prev(i);
        end

        % Urgency: U = (1/Priority) / T_remain
        if T_remain_new(i) > 0
            U_new(i) = weight / T_remain_new(i);
        else
            U_new(i) = 1e6;  % very high but not Inf
        end
    end
end

% Write updated state to step-1 (BuildPriorityList reads step-1)
Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.T_remain', step - 1, T_remain_new);
Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.rho',      step - 1, rho_new);
Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.U',        step - 1, U_new);

% Verbose output
fprintf('  [LEG STATE] Step %d:\n', step);
for i = 1:nLEG
    statusStr = 'WAITING';
    if p_grid_prev(i) >= Grid.Load.LEG.P_nom(i)
        statusStr = 'DONE';
    elseif p_grid_prev(i) > 0
        statusStr = 'RAMPING';
    elseif rho_new(i) == 1
        statusStr = 'COLD-START';
    end
    fprintf('    LEG %d "%s" (Bus %d): p_grid=%.4f/%.4f  T_rem=%.1fmin  rho=%d  U=%.6f  [%s]\n', ...
        Grid.Load.LEG.ID(i), Grid.Load.LEG.Name{i}, Grid.Load.LEG.BusID(i), ...
        p_grid_prev(i), Grid.Load.LEG.P_nom(i), T_remain_new(i), ...
        rho_new(i), U_new(i), statusStr);
end

end
