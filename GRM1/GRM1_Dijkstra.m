% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [r_path, r_cost] = GRM1_Dijkstra(pathS, pathE, transmat)
% GRM1_Dijkstra  Dijkstra's shortest-path algorithm
%   [path, cost] = GRM1_Dijkstra(startNode, endNode, adjacencyMatrix)
%
%   Originally implemented by Yi Wang, 2005.
%   This version supports detecting cyclic paths.

if size(transmat, 1) ~= size(transmat, 2)
    error('GRM1_Dijkstra: transition matrix must be square');
end

noOfNode = size(transmat, 1);
parent   = zeros(1, noOfNode);
distance = Inf * ones(1, noOfNode);
queue    = [];

% Initialize from the start node
for i = 1:noOfNode
    if transmat(pathS, i) ~= Inf
        distance(i) = transmat(pathS, i);
        parent(i)   = pathS;
        queue       = [queue, i]; %#ok<AGROW>
    end
end

% Breadth-first relaxation
while ~isempty(queue)
    hopS  = queue(1);
    queue = queue(2:end);
    for hopE = 1:noOfNode
        if distance(hopE) > distance(hopS) + transmat(hopS, hopE)
            distance(hopE) = distance(hopS) + transmat(hopS, hopE);
            parent(hopE)   = hopS;
            queue           = [queue, hopE]; %#ok<AGROW>
        end
    end
end

% Back-trace the shortest path
r_path = pathE;
i = parent(pathE);
while i ~= pathS && i ~= 0
    r_path = [i, r_path]; %#ok<AGROW>
    i      = parent(i);
end
if i == pathS
    r_path = [i, r_path];
else
    r_path = [];
end

r_cost = distance(pathE);
