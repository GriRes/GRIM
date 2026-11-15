% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


if Grid.Success == 1
    disp(['Try cranking the generator ID=', ...
        num2str(Grid.GeneratorsWaitForStart(Grid.NextGeneratorReference)), ', and SUCCEED!']);
else
    disp(['Try cranking the generator ID=', ...
        num2str(Grid.GeneratorsWaitForStart(Grid.NextGeneratorReference)), ', and FAILED!']);
end
