% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_FormDM(Grid)
% GRM1_FormDM  Form the distance matrix for shortest-path routing
%
%   Uses |B|-weighted edges (charging susceptance) to avoid Ferranti
%   overvoltage on long, lightly loaded lines.  Transformers receive a
%   large penalty to discourage multi-transformer paths.
%   Already-energized branches have zero weight (free to traverse).

nBuses = max(Grid.Bus.ID);
lineI  = Grid.Line.I;
lineJ  = Grid.Line.J;
lineB  = Grid.Line.B;
tranI  = Grid.Transformer.I;
tranJ  = Grid.Transformer.J;
lineOn = GetStepValue(Grid, 'Grid.Line.IsOn', Grid.step - 1);
tranOn = GetStepValue(Grid, 'Grid.Transformer.IsOn', Grid.step - 1);

B_BIG = 100;   % transformer penalty constant

DM = Inf * ones(nBuses, nBuses);
for i = 1:max(Grid.Line.ID)
    if lineOn(i) == 0
        w = abs(lineB(i));
        if w < 1e-10; w = 1e-10; end
        DM(lineI(i), lineJ(i)) = w;
        DM(lineJ(i), lineI(i)) = w;
    else
        DM(lineI(i), lineJ(i)) = 0;
        DM(lineJ(i), lineI(i)) = 0;
    end
end
for i = 1:max(Grid.Transformer.ID)
    if tranOn(i) == 0
        DM(tranI(i), tranJ(i)) = B_BIG;
        DM(tranJ(i), tranI(i)) = B_BIG;
    else
        DM(tranI(i), tranJ(i)) = 0;
        DM(tranJ(i), tranI(i)) = 0;
    end
end

Grid.DM = DM;
