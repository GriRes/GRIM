% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function ID = GRM1_GetBranchID(Data, left, right)
% GRM1_GetBranchID  Find a branch ID by its endpoint buses
%   ID = GRM1_GetBranchID(Grid.Line, fromBus, toBus)
%   Returns 0 if no matching branch is found.
lineI = Data.I;
lineJ = Data.J;
for i = 1:length(lineI)
    if (left == lineI(i) && right == lineJ(i)) || (left == lineJ(i) && right == lineI(i))
        ID = i;
        return;
    end
end
ID = 0;
