% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRMs_Preprocessing(Grid)
% GRMs_Preprocessing  Build initial restoration state from raw data
%
%   Identifies black-start generators, sets initial bus/line/transformer
%   states, and filters usable branches.

%% Generator preprocessing
Grid.Generator.BlackStartID    = Grid.Generator.ID(Grid.Generator.BlackStartFlag == 1);
Grid.Generator.NotBlackStartID = Grid.Generator.ID(Grid.Generator.BlackStartFlag == 0);
Grid.Generator.IsOn.Step_0(Grid.Generator.BlackStartID)   = 1;
Grid.Generator.StartTime(Grid.Generator.BlackStartID)      = 0;

%% Bus preprocessing: energize buses connected to black-start generators
BlackStartID     = find(Grid.Generator.BlackStartFlag == 1);
Grid.Bus.BusOnID = Grid.Generator.BusID(BlackStartID);
for i = 1:length(BlackStartID)
    Grid.Bus.IsOn.Step_0(Grid.Bus.ID == Grid.Bus.BusOnID(i))   = 1;
    Grid.Bus.TimeOn.Step_0(Grid.Bus.ID == Grid.Bus.BusOnID(i)) = ...
        Grid.Generator.TimeToCrank(BlackStartID(i));
end

%% Line preprocessing: filter usable lines and renumber
Grid.Line.UseableLine = Grid.Line.OriginalID(Grid.Line.OriginalUseableFlag == 1);
if isempty(Grid.Line.UseableLine)
    % No usable line (the network may consist of transformers only):
    % create the fields empty so later code can rely on them.
    Grid.Line.ID   = [];
    Grid.Line.Name = {};
    Grid.Line.I    = [];
    Grid.Line.J    = [];
    Grid.Line.R    = [];
    Grid.Line.X    = [];
    Grid.Line.B    = [];
    Grid.Line.Time = [];
end
for i = 1:length(Grid.Line.UseableLine)
    TempID = find(Grid.Line.OriginalID == Grid.Line.UseableLine(i));
    Grid.Line.ID(i)   = i;
    Grid.Line.Name(i) = Grid.Line.OriginalName(TempID);
    Grid.Line.I(i)    = Grid.Line.OriginalI(TempID);
    Grid.Line.J(i)    = Grid.Line.OriginalJ(TempID);
    Grid.Line.R(i)    = Grid.Line.OriginalR(TempID);
    Grid.Line.X(i)    = Grid.Line.OriginalX(TempID);
    Grid.Line.B(i)    = Grid.Line.OriginalB(TempID);
    Grid.Line.Time(i) = Grid.Line.OriginalTime(TempID);
end
Grid.Line.IsOn.Step_0 = zeros(size(Grid.Line.ID));

%% Transformer preprocessing: filter usable transformers and renumber
if isempty(Grid.Transformer.OriginalID)
    Grid.Transformer.UseableTrans = [];
    Grid.Transformer.ID    = [];
    Grid.Transformer.Name  = {};
    Grid.Transformer.I     = [];
    Grid.Transformer.J     = [];
    Grid.Transformer.R     = [];
    Grid.Transformer.X     = [];
    Grid.Transformer.K     = [];
    Grid.Transformer.Time  = [];
else
    Grid.Transformer.UseableTrans = Grid.Transformer.OriginalID(Grid.Transformer.OriginalUseableFlag == 1);
    for i = 1:length(Grid.Transformer.UseableTrans)
        TempID = find(Grid.Transformer.OriginalID == Grid.Transformer.UseableTrans(i));
        Grid.Transformer.ID(i)   = i;
        Grid.Transformer.Name(i) = Grid.Transformer.OriginalName(TempID);
        Grid.Transformer.I(i)    = Grid.Transformer.OriginalI(TempID);
        Grid.Transformer.J(i)    = Grid.Transformer.OriginalJ(TempID);
        Grid.Transformer.R(i)    = Grid.Transformer.OriginalR(TempID);
        Grid.Transformer.X(i)    = Grid.Transformer.OriginalX(TempID);
        Grid.Transformer.K(i)    = Grid.Transformer.OriginalK(TempID);
        Grid.Transformer.Time(i) = Grid.Transformer.OriginalTime(TempID);
    end
end
Grid.Transformer.IsOn.Step_0 = zeros(size(Grid.Transformer.ID));
