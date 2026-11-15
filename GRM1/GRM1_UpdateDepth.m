% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


if isempty(Grid.Bus.BusOnTemp) ...
        || length(Grid.Bus.BusSet) < max(Grid.Bus.ID)
    Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', Grid.step, ...
        GetStepValue(Grid, 'Grid.Parameters.D', Grid.step) + 1);
    if GetStepValue(Grid, 'Grid.Parameters.D', Grid.step) == 1
        disp('~~~~~~~~~~~~~~~~~~~~~~~~~');
        disp(['D=', num2str(GetStepValue(Grid, 'Grid.Parameters.D', Grid.step))]);
    else
        disp(['Increase depth. D=', num2str(GetStepValue(Grid, 'Grid.Parameters.D', Grid.step))]);
    end
else
    if nnz(Grid.Bus.BusSet) == max(Grid.Bus.ID)
        break;
    end
end
