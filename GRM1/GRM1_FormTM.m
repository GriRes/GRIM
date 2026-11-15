% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_FormTM(Grid)
% GRM1_FormTM  Form the energized topology matrix
%   TM(i,j) = 1 if buses i and j are connected by an ENERGIZED branch.

nBuses = max(Grid.Bus.ID);
lineI  = Grid.Line.I;
lineJ  = Grid.Line.J;
tranI  = Grid.Transformer.I;
tranJ  = Grid.Transformer.J;
lineOn = GetStepValue(Grid, 'Grid.Line.IsOn', Grid.step - 1);
tranOn = GetStepValue(Grid, 'Grid.Transformer.IsOn', Grid.step - 1);

TM = sparse(eye(nBuses, nBuses));
for i = 1:max(Grid.Line.ID)
    if lineOn(i) == 1
        TM(lineI(i), lineJ(i)) = 1;
        TM(lineJ(i), lineI(i)) = 1;
    end
end
for i = 1:max(Grid.Transformer.ID)
    if tranOn(i) == 1
        TM(tranI(i), tranJ(i)) = 1;
        TM(tranJ(i), tranI(i)) = 1;
    end
end

Grid.TM = TM;
