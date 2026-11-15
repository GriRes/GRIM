% ************************************************************
%    GRIM(TM) - Generic Restoration Intelligent Milestone
%    Version 4.0.0 (2026)
%
%    A tool of the GriRes(TM) Suite
%    (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.
%
% AI-ASSISTED DEVELOPMENT NOTICE:
% Portions of this software were developed with the assistance of
% AI-based programming tools. All AI-generated code has been reviewed,
% tested, and validated by the author.
% ************************************************************


function GRIM_CheckConnectivity(Grid, initBuses, initLines, initTrans)
% GRIM_CheckConnectivity  Verify all specified buses are fully connected
%
%   Performs a single-source BFS from the first bus in initBuses, traversing
%   only the specified closed branches.  If any bus in initBuses is not
%   reachable, throws an error listing the disconnected buses.
%
%   Inputs:
%     Grid       - initialized Grid structure (after Preprocessing)
%     initBuses  - vector of energized bus IDs
%     initLines  - vector of closed line IDs (post-preprocessing)
%     initTrans  - vector of closed transformer IDs (post-preprocessing)

if isempty(initBuses)
    error('GRIM:PartialBlackout', 'No energized buses specified.');
end

%% ---- Build adjacency from specified branches ----
adj = containers.Map('KeyType','int32','ValueType','any');

for i = 1:length(initLines)
    lid = initLines(i);
    if lid < 1 || lid > length(Grid.Line.ID), continue; end
    bI = int32(Grid.Line.I(lid));
    bJ = int32(Grid.Line.J(lid));
    if ~adj.isKey(bI), adj(bI) = []; end
    if ~adj.isKey(bJ), adj(bJ) = []; end
    adj(bI) = [adj(bI), bJ];
    adj(bJ) = [adj(bJ), bI];
end

for i = 1:length(initTrans)
    tid = initTrans(i);
    if tid < 1 || tid > length(Grid.Transformer.ID), continue; end
    bI = int32(Grid.Transformer.I(tid));
    bJ = int32(Grid.Transformer.J(tid));
    if ~adj.isKey(bI), adj(bI) = []; end
    if ~adj.isKey(bJ), adj(bJ) = []; end
    adj(bI) = [adj(bI), bJ];
    adj(bJ) = [adj(bJ), bI];
end

%% ---- BFS from first bus ----
startBus = int32(initBuses(1));
visited  = containers.Map('KeyType','int32','ValueType','logical');
visited(startBus) = true;
queue = startBus;
head  = 1;

while head <= length(queue)
    cur = queue(head);  head = head + 1;
    if adj.isKey(cur)
        nbrs = adj(cur);
        for ni = 1:length(nbrs)
            nb = nbrs(ni);
            if ~visited.isKey(nb)
                visited(nb) = true;
                queue(end+1) = nb; %#ok<AGROW>
            end
        end
    end
end

%% ---- Check all specified buses are reached ----
unreached = [];
for i = 1:length(initBuses)
    bid = int32(initBuses(i));
    if ~visited.isKey(bid)
        unreached(end+1) = initBuses(i); %#ok<AGROW>
    end
end

if ~isempty(unreached)
    error('GRIM:PartialBlackout', ...
        ['Energized region is NOT fully connected.\n' ...
         'Bus(es) %s cannot be reached from bus %d\n' ...
         'through the selected branches.\n\n' ...
         'Please add more branches or remove isolated buses.'], ...
        mat2str(unreached), initBuses(1));
end

fprintf('  [PB] Connectivity check: PASS (%d buses, %d lines, %d trans)\n', ...
    length(initBuses), length(initLines), length(initTrans));

end
