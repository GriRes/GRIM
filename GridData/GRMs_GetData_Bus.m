% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function BusData = GRMs_GetData_Bus(BusFileName)
fid = fopen(BusFileName);

% Try reading 7 columns (new format: ..., Vmax, Vmin)
Data = textscan(fid, '%d%s%d%f%f%f%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');

if isempty(Data{1}) || isempty(Data{6}) || all(isnan(Data{6}))
    % Fallback: re-read with 5 columns (old format)
    frewind(fid);
    Data = textscan(fid, '%d%s%d%f%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    hasVlimits = false;
else
    hasVlimits = true;
end

fclose(fid);

BusData.ID   = Data{1};
BusData.Name = Data{2};
BusData.Area = Data{3};
BusData.V    = Data{4};
BusData.Deta = Data{5};

if hasVlimits
    BusData.Vmax = Data{6};
    BusData.Vmin = Data{7};
else
    BusData.Vmax = [];    % empty = use Grid.Config global defaults
    BusData.Vmin = [];
end

BusData.IsOn.Step_0   = zeros(size(Data{1}));
BusData.TimeOn.Step_0 = zeros(size(Data{1}));
