% ************************************************************
%    GRIM(TM) - Generic Restoration Intelligent Milestone
%    Version 3.0.0 (2026)
%
%    A tool of the GriRes(TM) Suite
%    (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% Author:   Dr. Francis Yunhe Hou
% Contact:  yunhe.hou@gmail.com
% Website:  https://github.com/GriRes/GRIM
%
% ============================================================
% LICENSE
% ============================================================
% This program is free software: you can redistribute it and/or
% modify it under the terms of the GNU General Public License as
% published by the Free Software Foundation, either version 3 of
% the License, or (at your option) any later version.
%
% This program is distributed in the hope that it will be useful,
% but WITHOUT ANY WARRANTY; without even the implied warranty of
% MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
% GNU General Public License for more details.
%
% You should have received a copy of the GNU General Public License
% along with this program. If not, see <https://www.gnu.org/licenses/>.
%
% DUAL LICENSING:
%   This software is also available under a commercial license for
%   closed-source or proprietary use where GPL terms cannot be met.
%   Contact: yunhe.hou@gmail.com
%
% ============================================================
% AI-ASSISTED DEVELOPMENT NOTICE
% ============================================================
% Portions of this software were developed with the assistance of
% AI-based programming tools (including OpenAI ChatGPT, Anthropic
% Claude, and xAI Grok). All AI-generated code has been reviewed,
% tested, and validated by the author. The author assumes full
% responsibility for the correctness and quality of the final code.
%
% ============================================================
% HERITAGE & EVOLUTION
% ============================================================
% GRIM v3.0 is the open-source continuation and significant
% evolution of prior work on power system restoration decision
% support tools. It builds directly upon the Generic Restoration
% Milestone (GRM) methodology, originally developed and published in:
%
%   Y. Hou et al., "Computation of Milestones for Decision Support
%   during System Restoration," IEEE Trans. Power Syst., vol. 26,
%   no. 3, pp. 1399-1409, Aug. 2011.
%
% Previous implementations include:
%   HITS (Healing Touch for Power Systems) - open-source MATLAB
%   toolbox, versions 1.0 and 2.0, developed by Prof. Zhijun Qin,
%   released under the permissive 3-clause BSD license.
%
% ============================================================
% CITATION
% ============================================================
% If you use this software, please cite BOTH:
%   [1] Y. Hou, C.-C. Liu, K. Sun, P. Zhang, S. Liu, and
%       D. Mizumura, "Computation of Milestones for Decision
%       Support during System Restoration," IEEE Trans. Power
%       Syst., vol. 26, pp. 1399-1409, 2011.
%   [2] K. Sun, Y. Hou, W. Sun, and J. Qi, Power System Control
%       Under Cascading Failures, John Wiley & Sons, 2019.
%
% GRIM(TM) and GriRes(TM) are trademarks of Francis Yunhe Hou.
% ************************************************************


function GRIM_Run(systemName, solverMode, noPrompt, configOverride)

%% =================== Parse arguments ===================
if nargin < 4, configOverride = struct(); end
if nargin < 3, noPrompt = false; end
if nargin < 2, solverMode = ''; end
if nargin < 1, systemName = ''; end

%% =================== Interactive menu ===================
if isempty(systemName)
    grimRoot = fileparts(mfilename('fullpath'));
    gridDataDir = fullfile(grimRoot, 'GridData');
    entries = dir(gridDataDir);
    systems = {};
    for k = 1:length(entries)
        if entries(k).isdir && ~strcmp(entries(k).name,'.') && ~strcmp(entries(k).name,'..')
            genFile = fullfile(gridDataDir, entries(k).name, [entries(k).name '_gen.txt']);
            if exist(genFile, 'file')
                systems{end+1} = entries(k).name; %#ok<AGROW>
            end
        end
    end
    systems = sort(systems);

    fprintf('\n');
    fprintf('  ============================================================\n');
    fprintf('    GRIM(TM) v3.0.0 - Generic Restoration Intelligent Milestone\n');
    fprintf('    A tool of the GriRes(TM) Suite (Grid Resilience Suite)\n');
    fprintf('  ============================================================\n');
    fprintf('\n  Available systems:\n');
    fprintf('  (Built-in demo systems and any user-created systems in GridData/)\n\n');
    for k = 1:length(systems)
        fprintf('    [%d]  %s\n', k, systems{k});
    end
    fprintf('\n');
    sel = input('  Select system number: ');
    if isempty(sel) || sel < 1 || sel > length(systems)
        fprintf('  Invalid selection. Exiting.\n');
        return;
    end
    systemName = systems{sel};
end

if isempty(solverMode)
    fprintf('\n  Solver modes:\n');
    fprintf('    [1]  Backtrack  (default - tries alternatives, undoes failed steps)\n');
    fprintf('    [2]  Greedy     (fast single-path, no backtracking)\n');
    fprintf('\n');
    sel = input('  Select mode [1]: ');
    if isempty(sel) || sel == 1
        solverMode = 'backtrack';
    elseif sel == 2
        solverMode = 'greedy';
    else
        fprintf('  Invalid selection. Using backtrack.\n');
        solverMode = 'backtrack';
    end
    fprintf('\n');
end

solverMode = lower(solverMode);
if ~ismember(solverMode, {'greedy','backtrack'})
    warning('Unknown solver mode "%s". Using backtrack.', solverMode);
    solverMode = 'backtrack';
end

%% =================== Setup ===================
clearvars -except systemName solverMode noPrompt configOverride;                % <-- CHANGED: keep noPrompt

clc;

grimRoot = fileparts(mfilename('fullpath'));

% Set data file names (unified naming convention)
AreaFile             = [systemName '_area.txt'];
BusFile              = [systemName '_bus.txt'];
CriticaLoadFile      = [systemName '_criticalLoad.txt'];
DispatchableLoadFile = [systemName '_dispatchableLoad.txt'];
GeneratorFile        = [systemName '_gen.txt'];
LineFile             = [systemName '_line.txt'];
TransformerFile      = [systemName '_tran.txt'];

% Function handles
GRM1_WaitForStart    = 'GRM1_WaitForStart';
GRM1_EnergizePath    = 'GRM1_EnergizePath';
GRM1_OPF             = 'GRM1_OPF';
GRM1_SortGenerators  = 'GRM1_SortGenerators';
GRM1_UpdateGrid      = 'GRM1_UpdateGrid';

% Add paths
GRMs_PathAdd;

% Create Monitoring/ folder for intermediate diagnostic files
monDir = fullfile(grimRoot, 'Monitoring');
if ~exist(monDir, 'dir'); mkdir(monDir); end

% Clear old diagnostic files
diagFile = fullfile(monDir, 'opf_diag.txt');
fid_d = fopen(diagFile, 'w'); if fid_d > 0; fclose(fid_d); end

% Initialize (loads data, displays banner, preprocesses)
Initialization;

% Apply user config overrides (if any)
if ~isempty(fieldnames(configOverride))
    fns = fieldnames(configOverride);
    for ci = 1:length(fns)
        Grid.Config.(fns{ci}) = configOverride.(fns{ci});
    end
    % Re-sync Parameters that derive from Config
    Grid.Parameters.TimeStep = Grid.Config.TimeStep;
    Grid.Parameters.Depth    = Grid.Config.InitDepth;
end

fprintf('  System:  %s\n', systemName);
fprintf('  Mode:    %s\n', solverMode);
fprintf('  --------------------------------------------------------\n');

% Echo active configuration so user can verify Settings took effect
qmNames = {'Fixed','Ratio','Circle','Linear'};
qmIdx = min(Grid.Config.GenQModel + 1, 4);
fprintf('  Config:  TimeStep=%g  GenQModel=%d (%s)\n', ...
    Grid.Config.TimeStep, Grid.Config.GenQModel, qmNames{qmIdx});
fprintf('           Vmin=%.2f  Vmax=%.2f  CrankQP=%.2f\n', ...
    Grid.Config.Vmin, Grid.Config.Vmax, Grid.Config.CrankQPratio);
if Grid.Config.GenQModel == 1
    fprintf('           QratioUpper=%.2f  QratioLower=%.2f\n', ...
        Grid.Config.GenQPratioUpper, Grid.Config.GenQPratioLower);
elseif Grid.Config.GenQModel == 3
    fprintf('           LinearQmaxRatio=%.2f  LinearQminAtPmax=%.2f\n', ...
        Grid.Config.LinearQmaxRatio, Grid.Config.LinearQminAtPmax);
end
fprintf('  --------------------------------------------------------\n\n');

%% =================== Dispatch to solver ===================
switch solverMode
    case 'greedy'
        GRIM_Solver_Greedy;
    case 'backtrack'
        GRIM_Solver_Backtrack;
end

%% =================== Output ===================
HITS_Logger(Grid, 'final');
GRMs_ShowResults;
OPF_Monitor_Export(Grid, fullfile(monDir, 'opf'));

outMat = fullfile(monDir, sprintf('GRIM_results_%s.mat', systemName));
save(outMat, 'Grid');
fprintf('Workspace saved to %s\n', outMat);

% Generate markdown report in the Monitoring/ directory
nBus = length(Grid.Bus.ID);
reportFile = fullfile(monDir, sprintf('GRIM_Report_%s.md', systemName));
GRIM_ReportExport(Grid, systemName, solverMode, reportFile, nBus);

fprintf('\n');
fprintf('  ============================================================\n');
fprintf('  Results report:  Monitoring/GRIM_Report_%s.md\n', systemName);
fprintf('  (Markdown file - recommended viewers: VS Code, Typora,\n');
fprintf('   any web browser with Markdown extension, or GitHub.)\n');
fprintf('  Monitoring data: Monitoring/\n');
fprintf('  ============================================================\n');

%% =================== Interactive Plot ===================
if ~noPrompt                                                     % <-- CHANGED: skip when GUI calls
    fprintf('\n');
    sel = input('  Generate power trajectory plot? [Y/n]: ', 's');
    if isempty(sel) || strcmpi(sel, 'y') || strcmpi(sel, 'yes')
        GRIM_PlotPower(Grid, systemName);
        fprintf('\n');
    end
end

end