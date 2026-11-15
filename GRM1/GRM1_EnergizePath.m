% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_EnergizePath(Grid)
% GRM1_EnergizePath  Energize the shortest path to ONE target bus
%
%   v3b3 incremental logic:
%     - Routes to Grid.CurrentTarget.bus ONLY (not to all reachable loads)
%     - Energizes all branches along the Dijkstra shortest path
%     - Passively connects dispatchable loads on newly energized buses
%     - If target is a generator, marks it as GenOnTemp = 1
%     - If target is a critical load, marks it as on for this step

%% ---- Read committed state from previous step ----
busOn        = GetStepValue(Grid, 'Grid.Bus.IsOn',            Grid.step - 1);
lineOn       = GetStepValue(Grid, 'Grid.Line.IsOn',           Grid.step - 1);
tranOn       = GetStepValue(Grid, 'Grid.Transformer.IsOn',    Grid.step - 1);
genOn        = GetStepValue(Grid, 'Grid.Generator.IsOn',      Grid.step - 1);
criLoadOn    = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn',      Grid.step - 1);
disLoadOn    = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn',   Grid.step - 1);
time_last    = GetStepValue(Grid, 'Grid.Time',                Grid.step - 1);
busOn_time   = GetStepValue(Grid, 'Grid.Bus.TimeOn',          Grid.step - 1);

%% ---- Target ----
% Use ALL energized buses as potential sources (not just BS-gen buses).
% This enables routing from any already-online bus, which:
%   (a) is essential for Partial-Blackout mode
%   (b) improves path selection in normal mode at later steps
fromBus = find(busOn > 0);
fromBus = fromBus(:)';           % ensure row vector
toBus   = Grid.CurrentTarget.bus;

%% ---- Form distance matrix & compute shortest path ----
Grid = GRM1_FormDM(Grid);

% Special case: target bus is already energized → trivial path (no new branches)
if toBus > 0 && toBus <= length(busOn) && busOn(toBus) > 0
    energize_path = [toBus];  % degenerate path — no branches to close
else
    % Dijkstra from each energized bus; keep the shortest path
    energize_path = [];
    best_cost     = Inf;
    for si = 1:length(fromBus)
        [path_i, cost_i] = GRM1_Dijkstra(fromBus(si), toBus, Grid.DM);
        if ~isempty(path_i) && cost_i < best_cost
            energize_path = path_i;
            best_cost     = cost_i;
        end
    end
end

if isempty(energize_path)
    % No path exists
    Grid.BranchTime             = 0;
    Grid.Bus.BusOnTemp          = busOn;
    Grid.Bus.TimeOnTemp         = busOn_time;
    Grid.Transformer.TranOnTemp = tranOn;
    Grid.Line.LineOnTemp        = lineOn;
    Grid.Generator.GenOnTemp    = genOn;
    Grid.Success                = 0;
    return;
end

%% ---- Energize all branches along the path ----
branch_time = 0;
newBuses    = [];

for j = 1:length(energize_path) - 1
    busA = energize_path(j);
    busB = energize_path(j+1);

    % Try line
    lineID = GRM1_GetBranchID(Grid.Line, busA, busB);
    if lineID > 0
        if lineOn(lineID) == 1; continue; end        % already energized
        lineOn(lineID)       = 1;
        busOn(busB)          = 1;
        branch_time          = branch_time + Grid.Line.Time(lineID);
        busOn_time(busB)     = time_last + branch_time;
        newBuses             = [newBuses, busB]; %#ok<AGROW>
        continue;
    end

    % Try transformer
    tranID = GRM1_GetBranchID(Grid.Transformer, busA, busB);
    if tranID > 0
        if tranOn(tranID) == 1; continue; end
        tranOn(tranID)       = 1;
        busOn(busB)          = 1;
        branch_time          = branch_time + Grid.Transformer.Time(tranID);
        busOn_time(busB)     = time_last + branch_time;
        newBuses             = [newBuses, busB]; %#ok<AGROW>
        continue;
    end
end

%% ---- Mark the target ----
if strcmp(Grid.CurrentTarget.type, 'gen')
    genOn(Grid.CurrentTarget.id) = 1;
elseif strcmp(Grid.CurrentTarget.type, 'cl')
    criLoadOn(Grid.CurrentTarget.id) = 1;
end

%% ---- Passive pickup: dispatchable loads on newly energized buses ----
allNewBuses = unique([newBuses, toBus]);
for i = 1:length(allNewBuses)
    bi = allNewBuses(i);
    for di = 1:length(Grid.Load.DispatchableLoad.BusID)
        if double(Grid.Load.DispatchableLoad.BusID(di)) == bi
            disLoadOn(di) = 1;
        end
    end
end

%% ---- Passive pickup: small critical loads on intermediate buses ----
% If a newly energized intermediate bus has a CL small enough to be
% covered by current generation, connect it passively.
genPOut   = GetStepValue(Grid, 'Grid.Generator.P_Out', Grid.step - 1);
genOnIdx  = find(genOn > 0);
totalPgen = 0;
for i = 1:length(genOnIdx)
    gi = genOnIdx(i);
    if genPOut(gi) > 0; totalPgen = totalPgen + genPOut(gi); end
end
for i = 1:length(newBuses)
    bi = newBuses(i);
    for ci = 1:length(Grid.Load.CriticalLoad.BusID)
        if double(Grid.Load.CriticalLoad.BusID(ci)) == bi ...
                && criLoadOn(ci) == 0
            if totalPgen > Grid.Load.CriticalLoad.P(ci)
                criLoadOn(ci) = 1;
            end
        end
    end
end

%% ---- Output ----
Grid.BranchTime             = branch_time;
Grid.Bus.BusOnTemp          = busOn;
Grid.Bus.TimeOnTemp         = busOn_time;
Grid.Transformer.TranOnTemp = tranOn;
Grid.Line.LineOnTemp        = lineOn;
Grid.Generator.GenOnTemp    = genOn;

Grid = UpdateStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn',    Grid.step, criLoadOn);
Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', Grid.step, disLoadOn);

end
