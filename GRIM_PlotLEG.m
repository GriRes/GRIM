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


function GRIM_PlotLEG(Grid, systemName)
% GRIM_PlotLEG  Plot AIDC (LEG) reconnection status over time
%
%   Four subplots:
%     (a) p_grid — load transferred from diesel to grid (ramp progress)
%     (b) T_remain — remaining fuel time (depletion curve)
%     (c) Urgency U = (1/Priority) / T_remain
%     (d) rho — cold-start flag (0=hot, 1=fuel exhausted)
%
%   Usage:
%     GRIM_PlotLEG(Grid, 'IEEE30')
%     GRIM_PlotLEG('IEEE30')        % load from Monitoring/

if nargin < 2; systemName = 'System'; end

% Handle string input (load from file)
if ischar(Grid) || isstring(Grid)
    systemName = char(Grid);
    grimRoot = fileparts(which('GRIM_Run'));
    fpath = fullfile(grimRoot, 'Monitoring', ['GRIM_results_' systemName '.mat']);
    if ~exist(fpath, 'file')
        error('Cannot find: %s', fpath);
    end
    tmp = load(fpath);
    Grid = tmp.Grid;
end

% Check LEG exists
if ~isfield(Grid.Load, 'LEG') || isempty(Grid.Load.LEG.ID)
    fprintf('  No LEG data in this Grid. Nothing to plot.\n');
    return;
end

nLEG   = length(Grid.Load.LEG.ID);
nSteps = Grid.step;

%% ---- Extract time series ----
time    = zeros(nSteps + 1, 1);
pgrid   = zeros(nSteps + 1, nLEG);
tremain = zeros(nSteps + 1, nLEG);
urgency = zeros(nSteps + 1, nLEG);
rho     = zeros(nSteps + 1, nLEG);

for s = 0:nSteps
    time(s+1) = GetStepValue(Grid, 'Grid.Time', s);

    pg = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', s);
    tr = GetStepValue(Grid, 'Grid.Load.LEG.T_remain', s);
    ur = GetStepValue(Grid, 'Grid.Load.LEG.U', s);
    rh = GetStepValue(Grid, 'Grid.Load.LEG.rho', s);

    if ~isempty(pg); pgrid(s+1, :)   = pg(:)'; end
    if ~isempty(tr); tremain(s+1, :) = tr(:)'; end
    if ~isempty(ur); urgency(s+1, :) = ur(:)'; end
    if ~isempty(rh); rho(s+1, :)     = rh(:)'; end
end

%% ---- Colours ----
clrs = lines(max(nLEG, 3));

%% ---- Build legend labels ----
legLabels = cell(nLEG, 1);
for i = 1:nLEG
    legLabels{i} = sprintf('LEG %d "%s" (Bus %d)', ...
        Grid.Load.LEG.ID(i), Grid.Load.LEG.Name{i}, Grid.Load.LEG.BusID(i));
end

%% ---- Create figure ----
fig = figure('Name', sprintf('GRIM — AIDC (LEG) Status: %s', systemName), ...
    'NumberTitle','off', 'Color','w', ...
    'Position', [100 100 900 700]);

% ---- (a) p_grid: ramp progress ----
ax1 = subplot(4, 1, 1, 'Parent', fig);
hold(ax1, 'on');
for i = 1:nLEG
    stairs(ax1, time, pgrid(:, i), '-', 'Color', clrs(i,:), 'LineWidth', 2);
    % Draw P_nom reference line
    yline(ax1, Grid.Load.LEG.P_nom(i), '--', 'Color', clrs(i,:), ...
        'LineWidth', 1, 'Alpha', 0.5);
end
ylabel(ax1, 'p_{grid} (pu)');
title(ax1, sprintf('AIDC (LEG) Reconnection Status — %s', systemName), ...
    'FontSize', 13, 'FontWeight', 'bold');
legend(ax1, legLabels, 'Location', 'eastoutside', 'FontSize', 8);
grid(ax1, 'on');
set(ax1, 'XTickLabel', []);

% ---- (b) T_remain: fuel depletion ----
ax2 = subplot(4, 1, 2, 'Parent', fig);
hold(ax2, 'on');
for i = 1:nLEG
    plot(ax2, time, tremain(:, i) / 60, '-', 'Color', clrs(i,:), 'LineWidth', 2);
    % Draw delta_min safety margin
    yline(ax2, Grid.Load.LEG.Delta_min(i) / 60, ':', 'Color', clrs(i,:), ...
        'LineWidth', 1, 'Alpha', 0.5);
end
ylabel(ax2, 'T_{remain} (hours)');
grid(ax2, 'on');
set(ax2, 'XTickLabel', []);

% ---- (c) Urgency ----
ax3 = subplot(4, 1, 3, 'Parent', fig);
hold(ax3, 'on');
for i = 1:nLEG
    semilogy(ax3, time, max(urgency(:, i), 1e-8), '-', 'Color', clrs(i,:), 'LineWidth', 2);
end
ylabel(ax3, 'Urgency U');
set(ax3, 'YScale', 'log');
grid(ax3, 'on');
set(ax3, 'XTickLabel', []);

% ---- (d) rho: cold-start flag ----
ax4 = subplot(4, 1, 4, 'Parent', fig);
hold(ax4, 'on');
for i = 1:nLEG
    stairs(ax4, time, rho(:, i) + (i-1)*0.05, '-', 'Color', clrs(i,:), 'LineWidth', 2);
end
ylabel(ax4, '\rho (cold-start)');
xlabel(ax4, 'Time (min)');
ylim(ax4, [-0.1, 1.2]);
set(ax4, 'YTick', [0 1], 'YTickLabel', {'Hot','Cold'});
grid(ax4, 'on');

% Link x-axes
linkaxes([ax1, ax2, ax3, ax4], 'x');
xlim(ax1, [0, max(time) * 1.05]);

%% ---- Save figure ----
grimRoot = fileparts(which('GRIM_Run'));
outDir = fullfile(grimRoot, 'Monitoring');
if ~exist(outDir, 'dir'); mkdir(outDir); end
outFile = fullfile(outDir, sprintf('GRIM_LEG_%s.png', systemName));
try
    saveas(fig, outFile);
    fprintf('  LEG plot saved: %s\n', outFile);
catch
    fprintf('  (Could not save LEG plot to file)\n');
end

end
