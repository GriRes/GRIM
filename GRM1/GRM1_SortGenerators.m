% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_SortGenerators(Grid)
% GRM1_SortGenerators  Rank NBS generators by startup cost-effectiveness
%
%   Primary key: Priority (descending, from data file)
%   Secondary key: R_g / SR_g (ramping rate per unit start requirement)
%     Higher ratio = cheaper and faster to start.

toNBSGenSet = Grid.GeneratorsWaitForStart;
genPriority = Grid.Generator.Priority;
genRP       = Grid.Generator.RampingRate;
genSR       = Grid.Generator.StartRequirement;

if nnz(toNBSGenSet) == 0
    return;
end

% Bubble sort by (priority desc, R/SR desc)
for i = 1:nnz(toNBSGenSet)
    for j = i+1:nnz(toNBSGenSet)
        gi = toNBSGenSet(i);
        gj = toNBSGenSet(j);
        score_i = genRP(gi) / max(genSR(gi), 1e-6);
        score_j = genRP(gj) / max(genSR(gj), 1e-6);
        if (genPriority(gj) > genPriority(gi)) ...
            || (genPriority(gj) == genPriority(gi) && score_j > score_i)
            toNBSGenSet([i, j]) = toNBSGenSet([j, i]);
        end
    end
end

Grid.GeneratorsWaitForStart = toNBSGenSet;
