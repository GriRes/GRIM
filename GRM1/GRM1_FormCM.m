% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_FormCM(Grid)
% GRM1_FormCM  Form the system connectivity matrix (adjacency matrix)
%   CM(i,j) = 1 if buses i and j are connected by a line or transformer.

nBuses = max(Grid.Bus.ID);
nLines = max(Grid.Line.ID);
nTrans = max(Grid.Transformer.ID);
lineI  = Grid.Line.I;
lineJ  = Grid.Line.J;
tranI  = Grid.Transformer.I;
tranJ  = Grid.Transformer.J;

CM = sparse(eye(nBuses, nBuses));
for i = 1:nLines
    CM(lineI(i), lineJ(i)) = 1;
    CM(lineJ(i), lineI(i)) = 1;
end
for i = 1:nTrans
    CM(tranI(i), tranJ(i)) = 1;
    CM(tranJ(i), tranI(i)) = 1;
end

Grid.CM = CM;
