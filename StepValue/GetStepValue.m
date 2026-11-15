% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Value = GetStepValue(Grid, VaribleString, step)
% GetStepValue  Retrieve a step-indexed variable from the Grid structure
%   Value = GetStepValue(Grid, 'Grid.Generator.IsOn', step)
%   Returns [] if the field does not exist for the given step.
try
    eval(['Value=', VaribleString, '.Step_', num2str(step), ';']);
catch
    Value = [];
end
