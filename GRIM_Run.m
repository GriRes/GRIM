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
% Author:   Dr. Francis Yunhe Hou
% Contact:  fyhou@vt.edu, yunhe.hou@gmail.com
% Profile:  https://ece.vt.edu/people/profile/francis-hou.html
% Homepage: https://francisyhou.github.io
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
%   Contact: fyhou@vt.edu, yunhe.hou@gmail.com
%
% ============================================================
% AI-ASSISTED DEVELOPMENT NOTICE
% ============================================================
% Portions of this software were developed with the assistance of
% Claude, an AI system made by Anthropic. All AI-generated code has
% been reviewed, tested, and validated by the author. The author
% assumes full responsibility for the correctness and quality of the
% final code.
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
    fprintf('    GRIM(TM) Version 4.0.0 - Generic Restoration Intelligent Milestone\n');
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
    fprintf('    [3]  Validate   (verify user-defined restoration sequence)\n');
    fprintf('\n');
    sel = input('  Select mode [1]: ');
    if isempty(sel) || sel == 1
        solverMode = 'backtrack';
    elseif sel == 2
        solverMode = 'greedy';
    elseif sel == 3
        solverMode = 'validate';
    else
        fprintf('  Invalid selection. Using backtrack.\n');
        solverMode = 'backtrack';
    end
    fprintf('\n');
end

solverMode = lower(solverMode);
if ~ismember(solverMode, {'greedy','backtrack','validate'})
    error('GRIM:Input', ...
        'Unknown solver mode "%s". Use ''backtrack'', ''greedy'' or ''validate''.', solverMode);
end

%% =================== Setup ===================
clearvars -except systemName solverMode noPrompt configOverride;                % <-- CHANGED: keep noPrompt

clc;

grimRoot = fileparts(mfilename('fullpath'));

% Set data file names (unified naming convention)
% Stop with a clear message if the system or one of its files is missing.
addpath(grimRoot);
GRIM_CheckInputs('files', systemName, grimRoot);

AreaFile             = [systemName '_area.txt'];
BusFile              = [systemName '_bus.txt'];
CriticaLoadFile      = [systemName '_criticalLoad.txt'];
DispatchableLoadFile = [systemName '_dispatchableLoad.txt'];
GeneratorFile        = [systemName '_gen.txt'];
LineFile             = [systemName '_line.txt'];
TransformerFile      = [systemName '_tran.txt'];
LEGFile              = [systemName '_leg.txt'];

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
    GRIM_CheckInputs('config', Grid, configOverride, solverMode);
    % Re-sync Parameters that derive from Config
    Grid.Parameters.TimeStep = Grid.Config.TimeStep;
    Grid.Parameters.Depth    = Grid.Config.InitDepth;
else
    GRIM_CheckInputs('config', Grid, configOverride, solverMode);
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

%% =================== Partial-Blackout Initialization ===================
% If PartialBlackout.Enable is true, apply initial state overrides:
%   1. User specifies energized buses + closed branches + optional extra loads
%   2. Auto-derive: gens/CL/DL on those buses
%   3. Connectivity check
%   4. Run initial-state OPF to verify feasibility and set P_Out.Step_0
pbEnable = false;
if isfield(configOverride, 'PartialBlackout') && ...
   isstruct(configOverride.PartialBlackout) && ...
   isfield(configOverride.PartialBlackout, 'Enable') && ...
   configOverride.PartialBlackout.Enable
    pbEnable = true;
end

if pbEnable
    pb = configOverride.PartialBlackout;
    initBuses = [];  if isfield(pb,'InitOnBuses'), initBuses = pb.InitOnBuses; end
    initLines = [];  if isfield(pb,'InitOnLines'), initLines = pb.InitOnLines; end
    initTrans = [];  if isfield(pb,'InitOnTrans'), initTrans = pb.InitOnTrans; end
    extraLoads = struct('BusID',[],'P',[],'Q',[]);
    if isfield(pb,'ExtraLoads'), extraLoads = pb.ExtraLoads; end

    fprintf('  ============================================================\n');
    fprintf('  PARTIAL-BLACKOUT MODE\n');
    fprintf('    Energized buses:      %s\n', mat2str(initBuses));
    fprintf('    Closed lines:         %s\n', mat2str(initLines));
    fprintf('    Closed transformers:  %s\n', mat2str(initTrans));
    if ~isempty(extraLoads.BusID)
        fprintf('    Extra loads:          %d bus(es)\n', length(extraLoads.BusID));
    end
    fprintf('  ============================================================\n');

    % Connectivity check (errors if not fully connected)
    GRIM_CheckConnectivity(Grid, initBuses, initLines, initTrans);

    nBus  = length(Grid.Bus.ID);
    nLine = length(Grid.Line.ID);
    nTran = length(Grid.Transformer.ID);
    nGen  = length(Grid.Generator.ID);
    nCL   = length(Grid.Load.CriticalLoad.ID);
    nDL   = length(Grid.Load.DispatchableLoad.ID);

    % --- Bus: read existing Step_0 (column vector), modify in place ---
    pb_busOn = Grid.Bus.IsOn.Step_0;
    for i = 1:length(initBuses)
        bIdx = find(Grid.Bus.ID == initBuses(i), 1);
        if ~isempty(bIdx), pb_busOn(bIdx) = 1; end
    end

    % --- Branches: read existing Step_0, modify in place ---
    pb_lineOn = Grid.Line.IsOn.Step_0;
    for i = 1:length(initLines)
        if initLines(i) >= 1 && initLines(i) <= nLine
            pb_lineOn(initLines(i)) = 1;
        end
    end
    pb_tranOn = Grid.Transformer.IsOn.Step_0;
    for i = 1:length(initTrans)
        if initTrans(i) >= 1 && initTrans(i) <= nTran
            pb_tranOn(initTrans(i)) = 1;
        end
    end

    % --- Generators: read existing Step_0, all gens on energized buses → online ---
    pb_genOn = GetStepValue(Grid, 'Grid.Generator.IsOn', 0);
    genP0    = Grid.Generator.P_Out.Step_0;
    for gi = 1:nGen
        gbus = double(Grid.Generator.BusID(gi));
        bIdx = find(Grid.Bus.ID == gbus, 1);
        if ~isempty(bIdx) && pb_busOn(bIdx)
            pb_genOn(gi) = 1;
            Grid.Generator.StartTime(gi) = -10000;
            genP0(gi) = Grid.Generator.Capacity(gi) * 0.5;
        end
    end

    % --- CL on energized buses → served (match ID vector orientation) ---
    pb_clOn = zeros(size(Grid.Load.CriticalLoad.ID));
    for ci = 1:nCL
        cbus = double(Grid.Load.CriticalLoad.BusID(ci));
        bIdx = find(Grid.Bus.ID == cbus, 1);
        if ~isempty(bIdx) && pb_busOn(bIdx)
            pb_clOn(ci) = 1;
        end
    end

    % --- DL on energized buses → on, P=0 Q=0 (OPF dispatches) ---
    pb_dlOn = zeros(size(Grid.Load.DispatchableLoad.ID));
    for di = 1:nDL
        dbus = double(Grid.Load.DispatchableLoad.BusID(di));
        bIdx = find(Grid.Bus.ID == dbus, 1);
        if ~isempty(bIdx) && pb_busOn(bIdx)
            pb_dlOn(di) = 1;
        end
    end

    % Apply to Step_0
    Grid.Generator.IsOn.Step_0              = pb_genOn;
    Grid.Generator.P_Out.Step_0             = genP0;
    Grid.Bus.IsOn.Step_0                    = pb_busOn;
    Grid.Line.IsOn.Step_0                   = pb_lineOn;
    Grid.Transformer.IsOn.Step_0            = pb_tranOn;
    Grid.Load.CriticalLoad.IsOn.Step_0      = pb_clOn;
    Grid.Load.DispatchableLoad.IsOn.Step_0  = pb_dlOn;
    Grid.Load.DispatchableLoad.P_Out.Step_0 = zeros(size(Grid.Load.DispatchableLoad.ID));
    Grid.Load.DispatchableLoad.Q_Out.Step_0 = zeros(size(Grid.Load.DispatchableLoad.ID));

    % --- LEG on energized buses → available but not yet reconnected ---
    if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
        nLEG_pb = length(Grid.Load.LEG.ID);
        Grid.Load.LEG.IsOn.Step_0     = zeros(nLEG_pb, 1);  % still needs ramping
        Grid.Load.LEG.p_grid.Step_0   = zeros(nLEG_pb, 1);
        % T_remain, rho, U already set by GRMs_GetData_LEG
    end

    % Set TimeOn for energized buses
    for bi = 1:nBus
        if pb_busOn(bi) > 0
            Grid.Bus.TimeOn.Step_0(bi) = 0;
        end
    end

    % Store extra loads and PB info in Grid (for OPF and report)
    Grid.PartialBlackout.Enable     = true;
    Grid.PartialBlackout.InitBuses  = initBuses;
    Grid.PartialBlackout.InitLines  = initLines;
    Grid.PartialBlackout.InitTrans  = initTrans;
    Grid.PartialBlackout.ExtraLoads = extraLoads;
    Grid.PartialBlackout.BusOn0     = pb_busOn;

    % Print auto-derived summary
    pbGenIDs = find(pb_genOn > 0);
    fprintf('  Auto-derived online gens: %s\n', mat2str(pbGenIDs));
    fprintf('  Auto-derived served CLs:  %s\n', mat2str(find(pb_clOn > 0)));
    fprintf('  Auto-derived served DLs:  %s\n', mat2str(find(pb_dlOn > 0)));

    % Run initial-state OPF to verify feasibility and set P_Out.Step_0
    Grid = GRIM_ValidateInitialState(Grid);

    % Clean up init_check OPF artifacts so they don't interfere with solver
    if isfield(Grid, 'OPF_Monitor')
        Grid = rmfield(Grid, 'OPF_Monitor');
    end
    if isfield(Grid, 'CurrentTarget')
        Grid = rmfield(Grid, 'CurrentTarget');
    end
    if isfield(Grid, 'CurrentTarget_Key')
        Grid = rmfield(Grid, 'CurrentTarget_Key');
    end
    if isfield(Grid, 'Success')
        Grid = rmfield(Grid, 'Success');
    end
    if isfield(Grid, 'AllBus')
        Grid = rmfield(Grid, 'AllBus');
    end
    if isfield(Grid.Generator, 'OPF_ActiveIDs')
        Grid.Generator = rmfield(Grid.Generator, 'OPF_ActiveIDs');
    end
else
    Grid.PartialBlackout.Enable = false;
end

%% =================== Dispatch to solver ===================
switch solverMode
    case 'greedy'
        GRIM_Solver_Greedy;
    case 'backtrack'
        GRIM_Solver_Backtrack;
    case 'validate'
        if isfield(configOverride, 'UserSequence') && ~isempty(configOverride.UserSequence)
            valSeq = configOverride.UserSequence;
        else
            error('GRIM:Validate', ...
                'Validation mode requires configOverride.UserSequence.\n  Use GRIM_GUI or pass the sequence via configOverride.');
        end
        valStop = true;
        if isfield(configOverride, 'StopOnFail')
            valStop = configOverride.StopOnFail;
        end
        valAutoComplete = false;
        if isfield(configOverride, 'AutoComplete')
            valAutoComplete = configOverride.AutoComplete;
        end
        [Grid, valResults] = GRIM_Solver_Validate(Grid, valSeq, valStop, valAutoComplete); %#ok<ASGLU>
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

% Generate LEG status plot if LEGs are present
if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
    try
        GRIM_PlotLEG(Grid, systemName);
    catch ME_leg
        fprintf('  Warning: LEG plot failed: %s\n', ME_leg.message);
    end
    % Generate dedicated AIDC markdown report
    legReportFile = fullfile(monDir, sprintf('GRIM_LEG_Report_%s.md', systemName));
    try
        GRIM_ReportLEG(Grid, systemName, legReportFile);
    catch ME_lr
        fprintf('  Warning: LEG report failed: %s\n', ME_lr.message);
    end
end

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