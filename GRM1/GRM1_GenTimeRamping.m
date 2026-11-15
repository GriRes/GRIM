% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [genTimeRamping, k0] = GRM1_GenTimeRamping(Grid)
% GRM1_GenTimeRamping  Compute ramping time for each online generator
%
%   Based on current and previous output levels, computes the time each
%   generator needs to ramp to its new dispatch point.
%
%   Outputs:
%     genTimeRamping  - vector of ramping times (minutes) per online gen
%     k0              - system average ramping rate (pu/hr)

genCap    = Grid.Generator.Capacity;
genSR     = Grid.Generator.StartRequirement;
genOn     = Grid.Generator.GenOnTemp;
genPLast  = GetStepValue(Grid, 'Grid.Generator.P_Out', Grid.step - 1);
genPNow   = Grid.Generator.P_OutPresent;
genRP     = Grid.Generator.RampingRate;
genAmin   = Grid.Generator.MinOutputRate;
genCrank  = Grid.Generator.TimeToCrank;
allTime   = GetStepValue(Grid, 'Grid.Time', Grid.step - 1) + Grid.BranchTime;
genStTime = Grid.Generator.StartTime;
timeNeed  = Grid.BranchTime;
genTimeRamping = [];

genOnId = find(genOn > 0);
nGen    = nnz(genOnId);

for i = 1:nGen
    gi = genOnId(i);
    if genPNow(gi) <= -genSR(gi)
        % Still in cranking phase: ramping time is zero
        time = 0.0;
    else
        if genPNow(gi) <= genCap(gi) * genAmin(gi) - genSR(gi)
            % Below minimum output: compute time including cranking remainder
            time = max(0, (genPNow(gi) - genSR(gi)) / (genRP(gi)/60) ...
                + genCrank(gi) - (allTime - genStTime(gi)));
        else
            if genPLast(gi) == -genSR(gi)
                % Just finished cranking: include cranking time in calculation
                time = max(0, (genPNow(gi) - genSR(gi)) / (genRP(gi)/60) ...
                    + genCrank(gi) - (allTime - genStTime(gi)));
            else
                % Normal ramping: time = |delta_P| / ramp_rate - branch_time
                time = max(0, abs(genPNow(gi) - genPLast(gi)) / (genRP(gi)/60) - timeNeed);
            end
        end
    end
    genTimeRamping = [genTimeRamping; time]; %#ok<AGROW>
end

k0 = sum(genPNow(genOnId) - genPLast(genOnId)) / (max(genTimeRamping) + timeNeed) * 60;
