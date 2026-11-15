% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_WaitForStart(Grid)
% GRM1_WaitForStart  Identify generators, critical and dispatchable loads
%   that are within D hops of the energized network and waiting to be started.

%% Input
genOn      = GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step - 1);
busOn      = GetStepValue(Grid, 'Grid.Bus.IsOn', Grid.step - 1);
disLoadOn  = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', Grid.step - 1);
criLoadOn  = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step - 1);

%% Build energized topology matrix and determine reachable bus set
Grid = GRM1_FormTM(Grid);
Grid = GRM1_DepthBusSet(Grid);

%% Find NBS generators within reachable bus set that are not yet started
toNBSGenBusSet = intersect(Grid.Generator.BusID(Grid.Generator.NotBlackStartID), Grid.Bus.BusSet);
genFilter      = ismember(Grid.Generator.BusID, toNBSGenBusSet);
toNBSGenSet    = Grid.Generator.ID(genFilter > 0);
toNBSGenSet    = intersect(toNBSGenSet, Grid.Generator.ID(genOn == 0));

%% Find dispatchable loads within reachable bus set
toDispatchableLoadBusSet = intersect(Grid.Load.DispatchableLoad.BusID, Grid.Bus.BusSet);
loadFilter               = ismember(Grid.Load.DispatchableLoad.BusID, toDispatchableLoadBusSet);
toDispatchableLoadSet    = Grid.Load.DispatchableLoad.ID(loadFilter > 0);
disLoadOn(toDispatchableLoadSet) = 1;

%% Find critical loads within reachable bus set
toCriLoadBusSet = intersect(Grid.Load.CriticalLoad.BusID, Grid.Bus.BusSet);
loadFilter      = ismember(Grid.Load.CriticalLoad.BusID, toCriLoadBusSet);
toCriLoadSet    = Grid.Load.CriticalLoad.ID(loadFilter > 0);
criLoadOn(toCriLoadSet) = 1;

%% Output
Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', Grid.step, disLoadOn);
Grid = UpdateStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step, criLoadOn);

Grid.GeneratorsWaitForStart       = toNBSGenSet;
Grid.CriticalLoadWaitForStart     = toCriLoadSet;
Grid.DispatchableLoadWaitForStart = toDispatchableLoadSet;
