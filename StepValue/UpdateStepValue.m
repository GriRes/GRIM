% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = UpdateStepValue(Grid, VaribleString, step, value)
% UpdateStepValue  Write a step-indexed variable into the Grid structure
%   Grid = UpdateStepValue(Grid, 'Grid.Generator.IsOn', step, value)
eval([VaribleString, '.Step_', num2str(step), '=value;']);
