% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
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


function LEGData = GRMs_GetData_LEG(LEGFileName)
% GRMs_GetData_LEG  Read LEG (Load with Embedded Generation) data
%
%   Returns empty struct with correct field names if file does not exist.
%   This ensures backward compatibility — systems without _leg.txt work
%   identically to a system that has no LEG data.
%
%   File format (tab/comma delimited, % comment header):
%     ID, Name, BusID, P_nom, Q_nom, Priority, T_fuel_h, Delta_min, R_max, P_gen

if ~exist(LEGFileName, 'file')
    LEGData.ID        = [];
    LEGData.Name      = {};
    LEGData.BusID     = [];
    LEGData.P_nom     = [];
    LEGData.Q_nom     = [];
    LEGData.Priority  = [];
    LEGData.T_fuel_h  = [];
    LEGData.Delta_min = [];
    LEGData.R_max     = [];
    LEGData.P_gen     = [];
    LEGData.IsOn.Step_0     = [];
    LEGData.p_grid.Step_0   = [];
    LEGData.T_remain.Step_0 = [];
    LEGData.rho.Step_0      = [];
    LEGData.U.Step_0        = [];
    return;
end

fid = fopen(LEGFileName);
Data = textscan(fid, '%d%s%d%f%f%d%f%f%f%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
fclose(fid);

LEGData.ID        = Data{1};
LEGData.Name      = Data{2};
LEGData.BusID     = Data{3};
LEGData.P_nom     = Data{4};
LEGData.Q_nom     = Data{5};
LEGData.Priority  = Data{6};
LEGData.T_fuel_h  = Data{7};
LEGData.Delta_min = Data{8};
LEGData.R_max     = Data{9};
LEGData.P_gen     = Data{10};

% A row cut short, or a non-numeric entry in a numeric column, stops the
% reader early and leaves the columns with unequal lengths.
nRows = cellfun(@numel, Data);
if any(nRows ~= nRows(1))
    error('GRIM:Input', ['leg file %s: rows are incomplete or contain a non-numeric ' ...
        'entry (columns were read with %d to %d rows).'], LEGFileName, min(nRows), max(nRows));
end

nLEG = length(LEGData.ID);
LEGData.IsOn.Step_0     = zeros(nLEG, 1);   % 0=not yet reconnected, 1=fully reconnected
LEGData.p_grid.Step_0   = zeros(nLEG, 1);   % current power drawn from grid (pu)
LEGData.T_remain.Step_0 = LEGData.T_fuel_h * 60;  % convert hours → minutes
LEGData.rho.Step_0      = zeros(nLEG, 1);   % 0=hot-switch, 1=cold-start (fuel exhausted)
LEGData.U.Step_0        = zeros(nLEG, 1);   % urgency index

% Compute initial urgency: U = (1/Priority) / T_remain
for i = 1:nLEG
    pri = double(LEGData.Priority(i));
    if pri < 1; pri = 1; end
    weight = 1.0 / pri;
    if LEGData.T_remain.Step_0(i) > 0
        LEGData.U.Step_0(i) = weight / LEGData.T_remain.Step_0(i);
    else
        LEGData.U.Step_0(i) = 1e6;
    end
end

fprintf('  [LEG] Loaded %d LEG(s) from %s\n', nLEG, LEGFileName);
for i = 1:nLEG
    fprintf('    LEG %d "%s": Bus %d, P_nom=%.3f, T_fuel=%.1fh, R_max=%.4f\n', ...
        LEGData.ID(i), LEGData.Name{i}, LEGData.BusID(i), ...
        LEGData.P_nom(i), LEGData.T_fuel_h(i), LEGData.R_max(i));
end

end
