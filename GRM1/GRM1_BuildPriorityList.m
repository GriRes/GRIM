% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_BuildPriorityList(Grid)
% GRM1_BuildPriorityList  Build mixed gen+CL priority list from BD
%
%   Constructs an ordered target list for the current step.  Each entry
%   is a struct with fields: type ('gen'|'cl'), id, bus, sortKey.
%
%   Ranking rules:
%     1. Critical loads whose P demand is LESS than the current total
%        online generation rank FIRST.  Among qualifying CLs, smaller
%        P ranks higher (easier to absorb, better OPF chance).
%     2. NBS generators follow, ranked by  R_g / SR_g  descending
%        (same criterion as the original GRM1_SortGenerators).
%     3. CLs whose P demand exceeds current generation are excluded
%        from the list (they wait until more generation comes online).
%     4. Dispatchable loads are NEVER targets -- they are picked up
%        passively when a path happens to energize their bus.

%% ---- Current total generation (positive P only) ----
genOn   = GetStepValue(Grid, 'Grid.Generator.IsOn',    Grid.step - 1);
genPOut = GetStepValue(Grid, 'Grid.Generator.P_Out',    Grid.step - 1);

genOnIdx  = find(genOn > 0);
totalPgen = 0;
for i = 1:length(genOnIdx)
    gi = genOnIdx(i);
    if genPOut(gi) > 0
        totalPgen = totalPgen + genPOut(gi);
    end
end

%% ---- NBS generators in BD, not yet started ----
toNBSGenBusSet = intersect( ...
    double(Grid.Generator.BusID(Grid.Generator.NotBlackStartID)), ...
    Grid.Bus.BusSet);
genFilter   = ismember(double(Grid.Generator.BusID), toNBSGenBusSet);
toNBSGenSet = Grid.Generator.ID(genFilter > 0);
toNBSGenSet = intersect(toNBSGenSet, Grid.Generator.ID(genOn == 0));

%% ---- Critical loads in BD, not yet connected ----
criLoadOn  = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step - 1);
toCLBusSet = intersect( ...
    double(Grid.Load.CriticalLoad.BusID), Grid.Bus.BusSet);
clFilter   = ismember(double(Grid.Load.CriticalLoad.BusID), toCLBusSet);
toCLSet    = Grid.Load.CriticalLoad.ID(clFilter > 0);
% Keep only those not already on
toCLSet    = toCLSet(criLoadOn(toCLSet) == 0);

%% ---- Build CL entries (qualifying: totalPgen > CL.P) ----
clEntries = struct('type',{},'id',{},'bus',{},'sortKey',{},'priority',{});
for i = 1:length(toCLSet)
    clID = toCLSet(i);
    clP  = Grid.Load.CriticalLoad.P(clID);
    if totalPgen > clP
        e.type     = 'cl';
        e.id       = double(clID);
        e.bus      = double(Grid.Load.CriticalLoad.BusID(clID));
        e.sortKey  = clP;          % smaller P → higher priority
        e.priority = double(Grid.Load.CriticalLoad.Priority(clID));
        clEntries(end+1) = e;     %#ok<AGROW>
    end
end
% Sort CL entries
if ~isempty(clEntries)
    if isfield(Grid, 'Config') && Grid.Config.UsePriority
        % Priority ascending, then P ascending
        [~, idx] = sortrows([[clEntries.priority]', [clEntries.sortKey]'], [1, 2]);
    else
        % Original: P ascending only
        [~, idx] = sort([clEntries.sortKey], 'ascend');
    end
    clEntries = clEntries(idx);
end

%% ---- Build gen entries ----
genEntries = struct('type',{},'id',{},'bus',{},'sortKey',{},'priority',{});
genRP = Grid.Generator.RampingRate;
genSR = Grid.Generator.StartRequirement;

for i = 1:length(toNBSGenSet)
    gi = toNBSGenSet(i);
    score = genRP(gi) / max(genSR(gi), 1e-6);
    e.type     = 'gen';
    e.id       = double(gi);
    e.bus      = double(Grid.Generator.BusID(gi));
    e.sortKey  = score;
    e.priority = double(Grid.Generator.Priority(gi));
    genEntries(end+1) = e;         %#ok<AGROW>
end
% Sort gen entries
if ~isempty(genEntries)
    if isfield(Grid, 'Config') && Grid.Config.UsePriority
        % Priority ascending, then R/SR descending
        [~, idx] = sortrows([[genEntries.priority]', -[genEntries.sortKey]'], [1, 2]);
    else
        % Original: R/SR descending only
        [~, idx] = sort([genEntries.sortKey], 'descend');
    end
    genEntries = genEntries(idx);
end

%% ---- LEG in BD, not yet fully reconnected ----
urgentLEG = struct('type',{},'id',{},'bus',{},'sortKey',{},'priority',{});
normalLEG = struct('type',{},'id',{},'bus',{},'sortKey',{},'priority',{});

if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
    legOn     = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', Grid.step - 1);
    leg_pgrid = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', Grid.step - 1);
    legU      = GetStepValue(Grid, 'Grid.Load.LEG.U', Grid.step - 1);
    legTrem   = GetStepValue(Grid, 'Grid.Load.LEG.T_remain', Grid.step - 1);

    % LEGs whose bus is in the BD and not yet fully reconnected
    toLEGBusSet = intersect(double(Grid.Load.LEG.BusID), Grid.Bus.BusSet);
    legFilter   = ismember(double(Grid.Load.LEG.BusID), toLEGBusSet);
    toLEGSet    = Grid.Load.LEG.ID(legFilter > 0);
    toLEGSet    = toLEGSet(legOn(toLEGSet) == 0);

    dt = Grid.Parameters.TimeStep;
    for i = 1:length(toLEGSet)
        legID = toLEGSet(i);
        ramp_increment = Grid.Load.LEG.R_max(legID) * dt;
        current_pgrid  = leg_pgrid(legID);
        remaining      = Grid.Load.LEG.P_nom(legID) - current_pgrid;
        step_demand    = min(ramp_increment, remaining);

        % Qualifying check: grid can absorb the step increment
        if totalPgen > (current_pgrid + step_demand)
            e.type     = 'leg';
            e.id       = double(legID);
            e.bus      = double(Grid.Load.LEG.BusID(legID));
            e.sortKey  = legU(legID);   % urgency (higher = more urgent)
            e.priority = double(Grid.Load.LEG.Priority(legID));

            % Dual-layer: urgent if T_remain < 2 * Delta_min
            urgencyThreshold = 2 * Grid.Load.LEG.Delta_min(legID);
            if legTrem(legID) < urgencyThreshold
                urgentLEG(end+1) = e;  %#ok<AGROW>
                fprintf('  [LEG PRI] LEG %d URGENT (T_rem=%.0f < %.0f)\n', ...
                    legID, legTrem(legID), urgencyThreshold);
            else
                normalLEG(end+1) = e;  %#ok<AGROW>
            end
        end
    end

    % Sort each group by urgency DESCENDING
    if ~isempty(urgentLEG)
        [~, idx] = sort([urgentLEG.sortKey], 'descend');
        urgentLEG = urgentLEG(idx);
    end
    if ~isempty(normalLEG)
        [~, idx] = sort([normalLEG.sortKey], 'descend');
        normalLEG = normalLEG(idx);
    end
end

%% ---- Combine: dual-layer priority ----
%  Normal:  [CL, Gen, normalLEG]   — build grid first, LEG ramps last
%  Urgent:  [urgentLEG, CL, Gen, normalLEG] — fuel-critical LEGs jump queue
allEntries = [urgentLEG, clEntries, genEntries, normalLEG];
if isempty(allEntries)
    Grid.PriorityList = struct('type',{},'id',{},'bus',{},'sortKey',{},'priority',{});
else
    Grid.PriorityList = allEntries;
end

end
