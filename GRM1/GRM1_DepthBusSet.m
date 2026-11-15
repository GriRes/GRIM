% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_DepthBusSet(Grid)
% GRM1_DepthBusSet  Find all buses reachable within D hops from energized buses
%
%   Uses the connectivity matrix CM and topology matrix TM to determine
%   which buses can be reached by energizing up to D new branches from
%   the currently energized bus set.

CM       = Grid.CM;
TM       = Grid.TM;
Depth    = GetStepValue(Grid, 'Grid.Parameters.D', Grid.step);
busOnSet = Grid.Bus.BusOnID;
nBuses   = max(Grid.Bus.ID);

BusSet = [];
if Depth == 0
    % All buses are already energized
    BusSet = (1:nBuses)';
    Grid.Bus.BusSet = BusSet;
    return;
end

tmp = CM;
for i = 1:Depth
    tmp = tmp * TM;
    % Extract columns corresponding to energized buses
    tmp1 = tmp(:, busOnSet);
    for jj = 1:nnz(busOnSet)
        for ii = 1:nBuses
            if tmp1(ii, jj) > 0
                % Bus ii is reachable; update topology to include it
                BusSet = [BusSet; ii]; %#ok<AGROW>
                TM(ii, busOnSet(jj)) = 1;
                TM(busOnSet(jj), ii) = 1;
            end
        end
    end
end

BusSet = unique(BusSet);
Grid.Bus.BusSet = BusSet;
