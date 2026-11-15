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


function GRIM_DataGen()
%GRIM_DataGen  GUI tool to generate GRIM data files from a MATPOWER case
%
%   GRIM_DataGen       Launch the generator GUI
%
%   Workflow:
%     1. Enter MATPOWER case name and click Load
%     2. Configure network settings (area, branch times)
%     3. Edit generator restoration parameters
%     4. Select critical and dispatchable loads
%     5. Click Generate to write all 7 GRIM data files
%
%   Requires: MATPOWER installed and on the MATLAB path
%   Place in GRIM_V3/ directory alongside GRIM_Run.m

%% ===== Locate GRIM root =====
grimRoot = findGrimRoot();
gridDataRoot = fullfile(grimRoot, 'GridData');
if ~exist(gridDataRoot, 'dir'); mkdir(gridDataRoot); end

% Ensure MatpowerCase/ exists and is on the path
mpCaseDir = fullfile(grimRoot, 'MatpowerCase');
if ~exist(mpCaseDir, 'dir'); mkdir(mpCaseDir); end
addpath(mpCaseDir);

%% ===== Color scheme (light, matching DataEditor) =====
clr.bg      = [0.95 0.96 0.97];
clr.panel   = [0.94 0.95 0.97];
clr.text    = [0.15 0.15 0.20];
clr.dim     = [0.45 0.48 0.55];
clr.accent  = [0.00 0.55 0.40];
clr.warn    = [0.85 0.25 0.15];
clr.gold    = [0.75 0.55 0.05];
clr.blue    = [0.15 0.45 0.78];
clr.purple  = [0.45 0.30 0.72];
clr.crank   = [0.88 0.35 0.12];
clr.ramp    = [0.10 0.50 0.85];
clr.tblAlt  = [0.93 0.95 0.97];

%% ===== State =====
S.mpc       = [];       % MATPOWER case
S.baseMVA   = 100;
S.nBus      = 0;
S.nGen      = 0;
S.nBranch   = 0;
S.origBusID = [];
S.busMap    = [];        % origID -> newID
S.needRenum = false;
S.lineIdx   = [];
S.tranIdx   = [];
S.lineTime  = [];
S.tranTime  = [];
S.busAreaIdx = [];
S.nArea     = 1;
S.loaded    = false;

% Load default branch time ranges from Config
try dgCfg = GRIM_Config(); catch, dgCfg = struct('LineTimeMin',2,'LineTimeMax',5,'TranTimeMin',5,'TranTimeMax',6); end

%% ===== Main figure =====
fig = figure('Name', 'GRIM Data Generator', ...
    'NumberTitle', 'off', 'MenuBar', 'none', 'ToolBar', 'none', ...
    'Color', clr.bg, 'Position', [50 50 1480 840], ...
    'Resize', 'on');

%% ===== Top bar =====
uicontrol(fig, 'Style', 'text', 'String', 'GRIM', ...
    'Position', [16 798 55 30], 'FontSize', 14, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.accent, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
uicontrol(fig, 'Style', 'text', 'String', 'Data Generator', ...
    'Position', [72 798 130 30], 'FontSize', 12, ...
    'ForegroundColor', clr.dim, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');

% MATPOWER case selector (scans MatpowerCase/ folder)
uicontrol(fig, 'Style', 'text', 'String', 'Case (MatpowerCase/):', ...
    'Position', [210 803 130 20], 'FontSize', 10, ...
    'ForegroundColor', clr.text, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'right');
caseList = scanMatpowerCases(grimRoot);
hCasePop = uicontrol(fig, 'Style', 'popupmenu', ...
    'String', caseList, 'Value', 1, ...
    'Position', [345 801 150 24], 'FontSize', 10);
hLoadBtn = uicontrol(fig, 'Style', 'pushbutton', 'String', 'Load Case', ...
    'Position', [503 801 80 26], 'FontSize', 10, 'FontWeight', 'bold', ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', clr.blue, ...
    'Callback', @onLoadCase);

% System name
uicontrol(fig, 'Style', 'text', 'String', 'System Name:', ...
    'Position', [590 803 90 20], 'FontSize', 10, ...
    'ForegroundColor', clr.text, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'right');
hSysEdit = uicontrol(fig, 'Style', 'edit', 'String', '', ...
    'Position', [685 802 110 24], 'FontSize', 10);

% Generate button
hGenBtn = uicontrol(fig, 'Style', 'pushbutton', 'String', 'Generate Files', ...
    'Position', [810 799 120 28], 'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', [0 0 0], 'BackgroundColor', [0.20 0.78 0.55], ...
    'Enable', 'off', 'Callback', @onGenerate);

% Status
hStatusLbl = uicontrol(fig, 'Style', 'text', 'String', ...
    'Place MATPOWER case*.m files in MatpowerCase/ folder, then select and Load.', ...
    'Position', [950 801 510 22], 'FontSize', 10, ...
    'ForegroundColor', clr.blue, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');

%% ===== Tab group =====
hTabGroup = uitabgroup(fig, 'Position', [0.01 0.01 0.98 0.94]);

% ===================== Tab 1: Network =====================
tabNet = uitab(hTabGroup, 'Title', ' Network ', 'BackgroundColor', clr.bg);

% --- Case info panel (top-left) ---
hCaseInfo = uicontrol(tabNet, 'Style', 'text', 'String', '  No case loaded.', ...
    'Units', 'normalized', 'Position', [0.01 0.82 0.35 0.16], ...
    'FontSize', 10, 'ForegroundColor', clr.text, ...
    'BackgroundColor', clr.panel, 'HorizontalAlignment', 'left');

% --- Area config ---
uicontrol(tabNet, 'Style', 'text', 'String', 'Area Config:', ...
    'Units', 'normalized', 'Position', [0.37 0.93 0.08 0.03], ...
    'FontSize', 10, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.text, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hAreaPop = uicontrol(tabNet, 'Style', 'popupmenu', ...
    'String', {'Single area (merge all)'}, 'Value', 1, ...
    'Units', 'normalized', 'Position', [0.46 0.935 0.18 0.03], ...
    'FontSize', 10, 'Callback', @onAreaChange);

% --- Line time range ---
uicontrol(tabNet, 'Style', 'text', 'String', 'Line Time (min):', ...
    'Units', 'normalized', 'Position', [0.37 0.88 0.10 0.03], ...
    'FontSize', 10, 'ForegroundColor', clr.text, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
uicontrol(tabNet, 'Style', 'text', 'String', 'Min:', ...
    'Units', 'normalized', 'Position', [0.48 0.88 0.03 0.03], ...
    'FontSize', 10, 'ForegroundColor', clr.dim, 'BackgroundColor', clr.bg);
hLineTMin = uicontrol(tabNet, 'Style', 'edit', 'String', num2str(dgCfg.LineTimeMin), ...
    'Units', 'normalized', 'Position', [0.515 0.883 0.04 0.03], ...
    'FontSize', 10, 'Callback', @onBranchTimeChange);
uicontrol(tabNet, 'Style', 'text', 'String', 'Max:', ...
    'Units', 'normalized', 'Position', [0.56 0.88 0.03 0.03], ...
    'FontSize', 10, 'ForegroundColor', clr.dim, 'BackgroundColor', clr.bg);
hLineTMax = uicontrol(tabNet, 'Style', 'edit', 'String', num2str(dgCfg.LineTimeMax), ...
    'Units', 'normalized', 'Position', [0.595 0.883 0.04 0.03], ...
    'FontSize', 10, 'Callback', @onBranchTimeChange);

% --- Transformer time range ---
uicontrol(tabNet, 'Style', 'text', 'String', 'Tran Time (min):', ...
    'Units', 'normalized', 'Position', [0.37 0.84 0.10 0.03], ...
    'FontSize', 10, 'ForegroundColor', clr.text, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
uicontrol(tabNet, 'Style', 'text', 'String', 'Min:', ...
    'Units', 'normalized', 'Position', [0.48 0.84 0.03 0.03], ...
    'FontSize', 10, 'ForegroundColor', clr.dim, 'BackgroundColor', clr.bg);
hTranTMin = uicontrol(tabNet, 'Style', 'edit', 'String', num2str(dgCfg.TranTimeMin), ...
    'Units', 'normalized', 'Position', [0.515 0.843 0.04 0.03], ...
    'FontSize', 10, 'Callback', @onBranchTimeChange);
uicontrol(tabNet, 'Style', 'text', 'String', 'Max:', ...
    'Units', 'normalized', 'Position', [0.56 0.84 0.03 0.03], ...
    'FontSize', 10, 'ForegroundColor', clr.dim, 'BackgroundColor', clr.bg);
hTranTMax = uicontrol(tabNet, 'Style', 'edit', 'String', num2str(dgCfg.TranTimeMax), ...
    'Units', 'normalized', 'Position', [0.595 0.843 0.04 0.03], ...
    'FontSize', 10, 'Callback', @onBranchTimeChange);

uicontrol(tabNet, 'Style', 'pushbutton', 'String', 'Recalculate Times', ...
    'Units', 'normalized', 'Position', [0.65 0.84 0.12 0.04], ...
    'FontSize', 10, 'FontWeight', 'bold', ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', clr.blue, ...
    'Callback', @onBranchTimeChange);

% --- Line table ---
uicontrol(tabNet, 'Style', 'text', 'String', 'Lines', ...
    'Units', 'normalized', 'Position', [0.01 0.78 0.08 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.blue, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hLineTable = uitable(tabNet, ...
    'Units', 'normalized', 'Position', [0.01 0.28 0.52 0.50], ...
    'FontSize', 9, 'ColumnEditable', [false false false false false false false false true], ...
    'BackgroundColor', [1 1 1; clr.tblAlt], 'ForegroundColor', clr.text);

% --- Transformer table ---
uicontrol(tabNet, 'Style', 'text', 'String', 'Transformers', ...
    'Units', 'normalized', 'Position', [0.01 0.24 0.12 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.purple, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hTranTable = uitable(tabNet, ...
    'Units', 'normalized', 'Position', [0.01 0.01 0.52 0.23], ...
    'FontSize', 9, 'ColumnEditable', [false false false false false false false false true], ...
    'BackgroundColor', [1 1 1; clr.tblAlt], 'ForegroundColor', clr.text);

% --- Topology preview (right side) ---
hTopoAx = axes(tabNet, 'Units', 'normalized', 'Position', [0.56 0.01 0.42 0.78], ...
    'Color', [1 1 1], 'XColor', 'none', 'YColor', 'none', 'Box', 'on');
title(hTopoAx, 'Topology Preview', 'Color', clr.text, 'FontSize', 11);

% ===================== Tab 2: Generators =====================
tabGen = uitab(hTabGroup, 'Title', ' Generators ', 'BackgroundColor', clr.bg);

uicontrol(tabGen, 'Style', 'pushbutton', 'String', 'Apply Defaults', ...
    'Units', 'normalized', 'Position', [0.01 0.96 0.10 0.035], ...
    'FontSize', 10, 'FontWeight', 'bold', ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', clr.blue, ...
    'Callback', @onApplyDefaults, ...
    'TooltipString', 'Auto-fill ramp/SR/crank based on capacity & BS flag');

hGenTable = uitable(tabGen, ...
    'Units', 'normalized', 'Position', [0.01 0.01 0.56 0.95], ...
    'FontSize', 10, ...
    'BackgroundColor', [1 1 1; clr.tblAlt], 'ForegroundColor', clr.text, ...
    'CellSelectionCallback', @onGenSelect, ...
    'CellEditCallback', @onGenTableEdit);

% Gen plot (right side)
hGenAx = axes(tabGen, 'Units', 'normalized', 'Position', [0.60 0.06 0.38 0.50], ...
    'Color', [1 1 1], 'XColor', clr.dim, 'YColor', clr.dim, ...
    'GridColor', clr.tblAlt, 'GridAlpha', 0.5, 'Box', 'on', 'FontSize', 9);

hGenInfo = uicontrol(tabGen, 'Style', 'text', 'String', '', ...
    'Units', 'normalized', 'Position', [0.59 0.58 0.39 0.39], ...
    'FontSize', 10, 'ForegroundColor', clr.text, ...
    'BackgroundColor', clr.panel, 'HorizontalAlignment', 'left');

S.selGen = 1;

% ===================== Tab 3: Loads =====================
tabLoad = uitab(hTabGroup, 'Title', ' Loads ', 'BackgroundColor', clr.bg);

% --- Bus load listing (left) ---
uicontrol(tabLoad, 'Style', 'text', 'String', 'Buses with Load (click to toggle CL/DL)', ...
    'Units', 'normalized', 'Position', [0.01 0.96 0.35 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.text, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hBusLoadTable = uitable(tabLoad, ...
    'Units', 'normalized', 'Position', [0.01 0.01 0.40 0.95], ...
    'FontSize', 10, ...
    'BackgroundColor', [1 1 1; clr.tblAlt], 'ForegroundColor', clr.text, ...
    'CellEditCallback', @onBusLoadEdit);

% --- Critical Loads (right-top) ---
uicontrol(tabLoad, 'Style', 'text', 'String', 'Critical Loads', ...
    'Units', 'normalized', 'Position', [0.43 0.96 0.15 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', [0.80 0.15 0.35], 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hCLTable = uitable(tabLoad, ...
    'Units', 'normalized', 'Position', [0.43 0.52 0.55 0.44], ...
    'FontSize', 10, 'ColumnEditable', [false false true true true], ...
    'BackgroundColor', [1 1 1; clr.tblAlt], 'ForegroundColor', clr.text, ...
    'CellEditCallback', @onCLTableEdit);

% --- Dispatchable Loads (right-bottom) ---
uicontrol(tabLoad, 'Style', 'text', 'String', 'Dispatchable Loads', ...
    'Units', 'normalized', 'Position', [0.43 0.48 0.20 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', [0.80 0.45 0.10], 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hDLTable = uitable(tabLoad, ...
    'Units', 'normalized', 'Position', [0.43 0.01 0.55 0.46], ...
    'FontSize', 10, 'ColumnEditable', [false false true true true true true true true], ...
    'BackgroundColor', [1 1 1; clr.tblAlt], 'ForegroundColor', clr.text, ...
    'CellEditCallback', @onDLTableEdit);


%% ===============================================================
%%  STATE: gen/CL/DL data arrays (built after case load)
%% ===============================================================
G = struct('BusID',{}, 'Cap',{}, 'BS',{}, 'Ramp',{}, 'SR',{}, ...
    'Crank',{}, 'Pmin',{}, 'Pmax',{}, 'MO',{}, 'Pri',{});
CL = struct('BusID',{}, 'P',{}, 'Q',{}, 'Pri',{});
DL = struct('BusID',{}, 'P',{}, 'Pmin',{}, 'Pmax',{}, 'Q',{}, ...
    'Qmin',{}, 'Qmax',{}, 'Blocks',{});


%% ===============================================================
%%  CALLBACK: Load Case
%% ===============================================================
function onLoadCase(~,~)
    items = get(hCasePop, 'String');
    caseName = items{get(hCasePop, 'Value')};
    if isempty(caseName) || caseName(1) == '('
        setStatus('No case files found. Copy case*.m into MatpowerCase/ folder.', true);
        return;
    end

    try
        S.mpc = loadcase(caseName);
    catch
        setStatus(['Failed to load "' caseName '". Check MatpowerCase/ folder and MATPOWER path.'], true);
        return;
    end

    S.baseMVA   = S.mpc.baseMVA;
    S.nBus      = size(S.mpc.bus, 1);
    S.nGen      = size(S.mpc.gen, 1);
    S.nBranch   = size(S.mpc.branch, 1);
    S.origBusID = S.mpc.bus(:, 1);

    % Bus renumbering
    maxOrig = max(S.origBusID);
    S.busMap = zeros(maxOrig, 1);
    for i = 1:S.nBus
        S.busMap(S.origBusID(i)) = i;
    end
    S.needRenum = ~isequal(S.origBusID(:), (1:S.nBus)');

    % Separate lines / transformers
    tap = S.mpc.branch(:, 9);
    S.lineIdx = find(tap == 0);
    S.tranIdx = find(tap ~= 0);

    % Area
    areaList = unique(S.mpc.bus(:, 7));
    nAreaOrig = length(areaList);
    areaStrs = {'Single area (merge all)'};
    if nAreaOrig > 1
        areaStrs{2} = sprintf('Keep original %d areas', nAreaOrig);
    end
    set(hAreaPop, 'String', areaStrs, 'Value', 1);
    S.nArea = 1;
    S.busAreaIdx = ones(S.nBus, 1);

    % Default system name
    defName = sprintf('Grid%d', S.nBus);
    set(hSysEdit, 'String', defName);

    % Compute branch times
    computeBranchTimes();

    % Build generator defaults
    buildGenDefaults();

    S.loaded = true;
    set(hGenBtn, 'Enable', 'on');

    % Populate all
    populateCaseInfo();
    populateLineTranTables();
    populateGenTable();
    drawTopology();
    populateBusLoadTable();
    refreshCLDLTables();
    drawGenPlot();

    renStr = '';
    if S.needRenum; renStr = ' (renumbered)'; end
    setStatus(sprintf('Loaded %s: %d buses%s, %d gen, %d lines, %d trans', ...
        caseName, S.nBus, renStr, S.nGen, length(S.lineIdx), length(S.tranIdx)));
end


%% ===============================================================
%%  CALLBACK: Area change
%% ===============================================================
function onAreaChange(~,~)
    if ~S.loaded; return; end
    val = get(hAreaPop, 'Value');
    areaList = unique(S.mpc.bus(:, 7));
    if val == 1
        S.nArea = 1;
        S.busAreaIdx = ones(S.nBus, 1);
    else
        S.nArea = length(areaList);
        S.busAreaIdx = zeros(S.nBus, 1);
        for i = 1:S.nBus
            S.busAreaIdx(i) = find(areaList == S.mpc.bus(i, 7));
        end
    end
    populateCaseInfo();
end


%% ===============================================================
%%  COMPUTE BRANCH TIMES
%% ===============================================================
function computeBranchTimes()
    tLMin = str2double(get(hLineTMin, 'String'));
    tLMax = str2double(get(hLineTMax, 'String'));
    tTMin = str2double(get(hTranTMin, 'String'));
    tTMax = str2double(get(hTranTMax, 'String'));
    if isnan(tLMin); tLMin=2; end
    if isnan(tLMax); tLMax=5; end
    if isnan(tTMin); tTMin=5; end
    if isnan(tTMax); tTMax=6; end

    nLine = length(S.lineIdx);
    nTran = length(S.tranIdx);

    if nLine > 0
        Zl = sqrt(S.mpc.branch(S.lineIdx,3).^2 + S.mpc.branch(S.lineIdx,4).^2);
        zR = max(Zl) - min(Zl);
        if zR > 0; Zn = (Zl - min(Zl))/zR; else; Zn = 0.5*ones(size(Zl)); end
        S.lineTime = round(tLMin + Zn*(tLMax - tLMin));
    else
        S.lineTime = [];
    end

    if nTran > 0
        Xt = abs(S.mpc.branch(S.tranIdx, 4));
        xR = max(Xt) - min(Xt);
        if xR > 0; Xn = (Xt - min(Xt))/xR; else; Xn = 0.5*ones(size(Xt)); end
        S.tranTime = round(tTMin + Xn*(tTMax - tTMin));
    else
        S.tranTime = [];
    end
end

function onBranchTimeChange(~,~)
    if ~S.loaded; return; end
    computeBranchTimes();
    populateLineTranTables();
    setStatus('Branch restoration times recalculated.');
end


%% ===============================================================
%%  BUILD GENERATOR DEFAULTS
%% ===============================================================
function buildGenDefaults()
    G = struct('BusID',{}, 'Cap',{}, 'BS',{}, 'Ramp',{}, 'SR',{}, ...
        'Crank',{}, 'Pmin',{}, 'Pmax',{}, 'MO',{}, 'Pri',{});
    for g = 1:S.nGen
        origBus = S.mpc.gen(g, 1);
        newBus  = S.busMap(origBus);
        capPU   = round(S.mpc.gen(g,9) / S.baseMVA * 100) / 100;
        isBS    = (g == 1);  % default: first gen is BS

        if isBS
            bs=1; ramp=round(capPU*0.5*100)/100; sr_=0; cr=0; mo=0.10;
        else
            bs=0; ramp=round(capPU*0.5*100)/100;
            sr_=round(capPU*0.05*1000)/1000;
            if capPU >= 3.0; cr=6; mo=0.15;
            elseif capPU >= 0.5; cr=8; mo=0.20;
            else; cr=10; mo=0.20;
            end
        end
        G(g).BusID=newBus; G(g).Cap=capPU; G(g).BS=bs;
        G(g).Ramp=ramp; G(g).SR=sr_; G(g).Crank=cr;
        G(g).Pmin=0; G(g).Pmax=capPU; G(g).MO=mo; G(g).Pri=1;
    end
    % Store in parent scope by assigning to outer variable via nested func
    assignG(G);
end

function onApplyDefaults(~,~)
    if ~S.loaded; return; end
    % Re-derive defaults from current BS flags
    tdata = get(hGenTable, 'Data');
    nG = size(tdata, 1);
    for g = 1:nG
        capPU = G(g).Cap;
        isBS  = G(g).BS;
        if isBS
            G(g).Ramp=round(capPU*0.5*100)/100; G(g).SR=0; G(g).Crank=0; G(g).MO=0.10;
        else
            G(g).Ramp=round(capPU*0.5*100)/100;
            G(g).SR=round(capPU*0.05*1000)/1000;
            if capPU >= 3.0; G(g).Crank=6; G(g).MO=0.15;
            elseif capPU >= 0.5; G(g).Crank=8; G(g).MO=0.20;
            else; G(g).Crank=10; G(g).MO=0.20;
            end
        end
        G(g).Pmin=0; G(g).Pmax=capPU; G(g).Pri=1;
    end
    populateGenTable();
    drawGenPlot();
    setStatus('Generator defaults applied based on capacity and BS flag.');
end


%% ===============================================================
%%  POPULATE TABLES
%% ===============================================================
function populateCaseInfo()
    if ~S.loaded
        set(hCaseInfo, 'String', '  No case loaded.');
        return;
    end
    items = get(hCasePop, 'String');
    caseName = items{get(hCasePop, 'Value')};
    s = sprintf('  Case: %s    Base: %.0f MVA\n', caseName, S.baseMVA);
    s = [s sprintf('  Buses: %d    Generators: %d\n', S.nBus, S.nGen)];
    s = [s sprintf('  Lines: %d    Transformers: %d\n', length(S.lineIdx), length(S.tranIdx))];
    s = [s sprintf('  Areas: %d', S.nArea)];
    if S.needRenum
        s = [s sprintf('    [Renumbered to 1~%d]', S.nBus)];
    end
    set(hCaseInfo, 'String', s);
end

function populateLineTranTables()
    nLine = length(S.lineIdx);
    data = cell(nLine, 9);
    for i = 1:nLine
        k = S.lineIdx(i);
        fromBus = S.busMap(S.mpc.branch(k, 1));
        toBus   = S.busMap(S.mpc.branch(k, 2));
        data{i,1} = i;
        data{i,2} = sprintf('L%d', i);
        data{i,3} = true;
        data{i,4} = fromBus;
        data{i,5} = toBus;
        data{i,6} = S.mpc.branch(k,3);
        data{i,7} = S.mpc.branch(k,4);
        data{i,8} = S.mpc.branch(k,5);
        data{i,9} = double(S.lineTime(i));
    end
    set(hLineTable, 'Data', data, ...
        'ColumnName', {'ID','Name','Useable','From','To','R','X','B','Time(min)'}, ...
        'ColumnFormat', {'numeric','char','logical','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false false false false false false false false true], ...
        'ColumnWidth', {35 50 55 45 45 75 75 75 65});

    nTran = length(S.tranIdx);
    data = cell(nTran, 9);
    for i = 1:nTran
        k = S.tranIdx(i);
        fromBus = S.busMap(S.mpc.branch(k, 1));
        toBus   = S.busMap(S.mpc.branch(k, 2));
        data{i,1} = i;
        data{i,2} = sprintf('T%d', i);
        data{i,3} = true;
        data{i,4} = fromBus;
        data{i,5} = toBus;
        data{i,6} = S.mpc.branch(k,3);
        data{i,7} = S.mpc.branch(k,4);
        data{i,8} = S.mpc.branch(k,9);
        data{i,9} = double(S.tranTime(i));
    end
    set(hTranTable, 'Data', data, ...
        'ColumnName', {'ID','Name','Useable','From','To','R','X','K','Time(min)'}, ...
        'ColumnFormat', {'numeric','char','logical','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false false false false false false false false true], ...
        'ColumnWidth', {35 50 55 45 45 75 75 75 65});
end

function populateGenTable()
    nG = length(G);
    data = cell(nG, 12);
    for g = 1:nG
        origBus = S.mpc.gen(g, 1);
        data{g,1}  = g;
        data{g,2}  = double(origBus);
        data{g,3}  = G(g).BusID;
        data{g,4}  = G(g).Cap;
        data{g,5}  = logical(G(g).BS);
        data{g,6}  = G(g).Ramp;
        data{g,7}  = G(g).SR;
        data{g,8}  = G(g).Crank;
        data{g,9}  = G(g).Pmin;
        data{g,10} = G(g).Pmax;
        data{g,11} = G(g).MO;
        data{g,12} = G(g).Pri;
    end
    set(hGenTable, 'Data', data, ...
        'ColumnName', {'ID','OrigBus','NewBus','Capacity','BS','RampRate','SR','CrankTime','Pmin','Pmax','MinOutRate','Priority'}, ...
        'ColumnFormat', {'numeric','numeric','numeric','numeric','logical','numeric','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false false false true true true true true true true true true], ...
        'ColumnWidth', {30 60 55 70 30 72 60 72 50 55 78 55});
end


%% ===============================================================
%%  GEN TABLE EDIT & PLOT
%% ===============================================================
function onGenSelect(~, evt)
    if ~isempty(evt.Indices)
        S.selGen = evt.Indices(1,1);
        drawGenPlot();
    end
end

function onGenTableEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData;
    switch c
        case 4;  G(r).Cap = v; G(r).Pmax = v;
                 td = get(hGenTable, 'Data'); td{r,10}=v; set(hGenTable, 'Data', td);
        case 5;  G(r).BS = int32(v);
        case 6;  G(r).Ramp = v;
        case 7;  G(r).SR = v;
        case 8;  G(r).Crank = v;
        case 9;  G(r).Pmin = v;
        case 10; G(r).Pmax = v; G(r).Cap = v;
                 td = get(hGenTable, 'Data'); td{r,4}=v; set(hGenTable, 'Data', td);
        case 11; G(r).MO = v;
        case 12; G(r).Pri = v;
    end
    if r == S.selGen; drawGenPlot(); end
end

function drawGenPlot()
    if isempty(G); return; end
    gi = S.selGen;
    if gi < 1 || gi > length(G); return; end

    cap     = G(gi).Cap;
    isBS    = G(gi).BS;
    rampH   = G(gi).Ramp;
    sr      = G(gi).SR;
    tCrank  = double(G(gi).Crank);
    pMinOut = cap * G(gi).MO;
    rampM   = rampH / 60;

    if isBS
        if rampM > 0
            tMinOut = pMinOut / rampM;
            tMax    = cap / rampM;
        else
            tMinOut = 0; tMax = 0;
        end
        tEnd = tMax * 1.25 + 5;
        segT = {[0 tMinOut], [tMinOut tMax], [tMax tEnd]};
        segP = {[0 pMinOut], [pMinOut cap],  [cap cap]};
        segC = {clr.ramp, clr.ramp, clr.accent};
        segW = {2.5, 2.5, 2.0};
    else
        tCE = tCrank;
        if rampM > 0
            tMinOut = tCE + pMinOut / rampM;
            tMax    = tCE + cap / rampM;
        else
            tMinOut = tCE; tMax = tCE;
        end
        tEnd = tMax * 1.15 + 5;
        segT = {[0 tCE], [tCE tCE], [tCE tMinOut], [tMinOut tMax], [tMax tEnd]};
        segP = {[-sr -sr], [-sr 0], [0 pMinOut], [pMinOut cap], [cap cap]};
        segC = {clr.crank, clr.dim, clr.ramp, clr.ramp, clr.accent};
        segW = {2.5, 1.5, 2.5, 2.5, 2.0};
    end

    cla(hGenAx); hold(hGenAx, 'on');

    ybot = -sr*1.6 - 0.02;
    if ybot >= 0; ybot = -0.03; end
    ytop = cap * 1.22;
    if ytop <= 0; ytop = 0.1; end
    yR = ytop - ybot;

    % Shade cranking
    if ~isBS && tCrank > 0 && sr > 0
        fill(hGenAx, [0 tCrank tCrank 0], [0 0 -sr -sr], clr.crank, ...
            'FaceAlpha', 0.08, 'EdgeColor', 'none');
    end

    % Reference lines
    line(hGenAx, [0 tEnd], [cap cap], 'Color', clr.accent, 'LineWidth', 1.0);
    if pMinOut > 0
        line(hGenAx, [0 tEnd], [pMinOut pMinOut], 'Color', clr.gold, ...
            'LineStyle', '--', 'LineWidth', 1.2);
    end
    line(hGenAx, [0 tEnd], [0 0], 'Color', clr.dim, 'LineWidth', 0.5);

    % Curve segments
    for si = 1:numel(segT)
        plot(hGenAx, segT{si}, segP{si}, 'Color', segC{si}, 'LineWidth', segW{si});
    end

    % Markers
    if isBS
        plot(hGenAx, 0, 0, 'o', 'MarkerSize', 9, 'MarkerFaceColor', clr.gold, 'MarkerEdgeColor', 'none');
        if rampM > 0
            plot(hGenAx, tMinOut, pMinOut, 's', 'MarkerSize', 9, 'MarkerFaceColor', clr.gold, 'MarkerEdgeColor', 'none');
            plot(hGenAx, tMax, cap, 'd', 'MarkerSize', 10, 'MarkerFaceColor', clr.accent, 'MarkerEdgeColor', 'none');
        end
    else
        plot(hGenAx, 0, -sr, 'v', 'MarkerSize', 9, 'MarkerFaceColor', clr.crank, 'MarkerEdgeColor', 'none');
        plot(hGenAx, tCrank, 0, '^', 'MarkerSize', 9, 'MarkerFaceColor', clr.ramp, 'MarkerEdgeColor', 'none');
        if rampM > 0 && pMinOut > 0
            plot(hGenAx, tMinOut, pMinOut, 's', 'MarkerSize', 9, 'MarkerFaceColor', clr.gold, 'MarkerEdgeColor', 'none');
        end
        if rampM > 0
            plot(hGenAx, tMax, cap, 'd', 'MarkerSize', 10, 'MarkerFaceColor', clr.accent, 'MarkerEdgeColor', 'none');
        end
        if tCrank > 0
            yb = -sr - yR*0.06;
            line(hGenAx, [0 tCrank], [yb yb], 'Color', clr.crank, 'LineWidth', 1);
            line(hGenAx, [0 0], [yb yb+yR*0.02], 'Color', clr.crank, 'LineWidth', 1);
            line(hGenAx, [tCrank tCrank], [yb yb+yR*0.02], 'Color', clr.crank, 'LineWidth', 1);
            text(hGenAx, tCrank/2, yb - yR*0.03, sprintf('CrankTime = %g min', tCrank), ...
                'Color', clr.crank, 'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        end
    end

    % Right-column labels (fixed slots, no overlap)
    lblX = tEnd * 0.97;
    slot = @(pct) ybot + yR * pct;

    text(hGenAx, lblX, slot(0.95), sprintf('Pmax = %.3f pu', G(gi).Pmax), ...
        'Color', clr.accent, 'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
    if rampM > 0
        text(hGenAx, lblX, slot(0.80), sprintf('Full @%.1f min', tMax), ...
            'Color', clr.accent, 'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
        text(hGenAx, lblX, slot(0.65), sprintf('Ramp = %.2f pu/hr', rampH), ...
            'Color', clr.ramp, 'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
    end
    if pMinOut > 0
        text(hGenAx, lblX, slot(0.50), sprintf('MinOut = %.3f (%.0f%%)', pMinOut, G(gi).MO*100), ...
            'Color', clr.gold, 'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
    end
    if ~isBS
        text(hGenAx, lblX, slot(0.30), sprintf('SR = %.4f pu', sr), ...
            'Color', clr.crank, 'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
    else
        text(hGenAx, lblX, slot(0.30), 'BS Start (t=0)', ...
            'Color', clr.gold, 'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'right');
    end

    hold(hGenAx, 'off');
    set(hGenAx, 'Color', [1 1 1], 'XColor', clr.dim, 'YColor', clr.dim, ...
        'GridColor', clr.tblAlt, 'GridAlpha', 0.4, 'FontSize', 9);
    grid(hGenAx, 'on');
    xlabel(hGenAx, 'Time (min)', 'Color', clr.text, 'FontSize', 10);
    ylabel(hGenAx, 'Power (pu)', 'Color', clr.text, 'FontSize', 10);
    if isBS; bsTag='BS'; else; bsTag='NBS'; end
    title(hGenAx, sprintf('G%d @ Bus %d [%s]', gi, G(gi).BusID, bsTag), ...
        'Color', clr.text, 'FontSize', 11);
    xlim(hGenAx, [-1 tEnd]); ylim(hGenAx, [ybot ytop]);

    % Info panel
    fmt = '  Generator G%d    Bus: %d (orig: %d)    [%s]\n';
    fmt = [fmt '  -----------------------------------------------\n'];
    fmt = [fmt '  Capacity    = %.4f pu     Pmax  = %.4f pu\n'];
    fmt = [fmt '  RampRate    = %.4f pu/hr  (%.5f pu/min)\n'];
    fmt = [fmt '  SR          = %.4f pu     CrankTime = %g min\n'];
    fmt = [fmt '  MinOutRate  = %.2f        MinOut = %.4f pu\n'];
    fmt = [fmt '  Priority    = %d\n'];
    origBus = S.mpc.gen(gi, 1);
    infoStr = sprintf(fmt, gi, G(gi).BusID, origBus, bsTag, ...
        cap, G(gi).Pmax, rampH, rampM, sr, tCrank, ...
        G(gi).MO, pMinOut, G(gi).Pri);
    set(hGenInfo, 'String', infoStr);
end


%% ===============================================================
%%  LOAD TAB: Bus list with CL/DL checkboxes
%% ===============================================================
function populateBusLoadTable()
    % Show buses with Pd > 0, with CL/DL checkboxes
    loadRows = find(S.mpc.bus(:,3) > 0);
    nL = length(loadRows);
    data = cell(nL, 7);
    for i = 1:nL
        b = loadRows(i);
        origID = S.origBusID(b);
        newID  = S.busMap(origID);
        data{i,1} = double(origID);
        data{i,2} = newID;
        data{i,3} = S.mpc.bus(b,3);           % Pd MW
        data{i,4} = S.mpc.bus(b,4);           % Qd MVar
        data{i,5} = round(S.mpc.bus(b,3)/S.baseMVA * 1000)/1000;  % Pd pu
        data{i,6} = false;                     % CL checkbox
        data{i,7} = false;                     % DL checkbox
    end
    set(hBusLoadTable, 'Data', data, ...
        'ColumnName', {'OrigBus','NewBus','Pd(MW)','Qd(MVar)','Pd(pu)','CL','DL'}, ...
        'ColumnFormat', {'numeric','numeric','numeric','numeric','numeric','logical','logical'}, ...
        'ColumnEditable', [false false false false false true true], ...
        'ColumnWidth', {60 60 70 70 65 35 35});
end

function onBusLoadEdit(~, evt)
    if ~S.loaded; return; end
    r = evt.Indices(1); c = evt.Indices(2);
    tdata = get(hBusLoadTable, 'Data');
    origID = tdata{r, 1};
    newID  = tdata{r, 2};
    bi     = find(S.origBusID == origID, 1);

    if c == 6  % CL toggled
        if tdata{r,6}  % checked
            % Add to CL
            n = length(CL) + 1;
            CL(n).BusID = newID;
            CL(n).P   = round(S.mpc.bus(bi,3)/S.baseMVA * 1000)/1000;
            CL(n).Q   = round(S.mpc.bus(bi,4)/S.baseMVA * 1000)/1000;
            CL(n).Pri = 1;
        else  % unchecked
            % Remove from CL
            idx = find([CL.BusID] == newID, 1);
            if ~isempty(idx); CL(idx) = []; end
        end
        refreshCLDLTables();
    elseif c == 7  % DL toggled
        if tdata{r,7}
            n = length(DL) + 1;
            Pd = round(S.mpc.bus(bi,3)/S.baseMVA * 1000)/1000;
            Qd = round(S.mpc.bus(bi,4)/S.baseMVA * 1000)/1000;
            DL(n).BusID  = newID;
            DL(n).P      = Pd;
            DL(n).Pmin   = 0;
            DL(n).Pmax   = Pd;
            DL(n).Q      = Qd;
            DL(n).Qmin   = -round(abs(Qd)*1.3*1000)/1000;
            DL(n).Qmax   =  round(abs(Qd)*1.3*1000)/1000;
            DL(n).Blocks = 3;
        else
            idx = find([DL.BusID] == newID, 1);
            if ~isempty(idx); DL(idx) = []; end
        end
        refreshCLDLTables();
    end
end

function refreshCLDLTables()
    % CL table
    nCL = length(CL);
    data = cell(nCL, 5);
    for i = 1:nCL
        data{i,1} = i;
        data{i,2} = CL(i).BusID;
        data{i,3} = CL(i).P;
        data{i,4} = CL(i).Q;
        data{i,5} = CL(i).Pri;
    end
    set(hCLTable, 'Data', data, ...
        'ColumnName', {'ID','Bus','P (pu)','Q (pu)','Priority'}, ...
        'ColumnFormat', {'numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false false true true true], ...
        'ColumnWidth', {40 55 90 90 70});

    % DL table
    nDL = length(DL);
    data = cell(nDL, 10);
    for i = 1:nDL
        data{i,1}  = i;
        data{i,2}  = DL(i).BusID;
        data{i,3}  = DL(i).P;
        data{i,4}  = DL(i).Pmin;
        data{i,5}  = DL(i).Pmax;
        data{i,6}  = DL(i).Q;
        data{i,7}  = DL(i).Qmin;
        data{i,8}  = DL(i).Qmax;
        data{i,9}  = DL(i).Blocks;
    end
    set(hDLTable, 'Data', data, ...
        'ColumnName', {'ID','Bus','P','Pmin','Pmax','Q','Qmin','Qmax','Blocks'}, ...
        'ColumnFormat', {'numeric','numeric','numeric','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false false true true true true true true true], ...
        'ColumnWidth', {35 50 65 55 55 65 55 55 50});
end

function onCLTableEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData;
    switch c
        case 3; CL(r).P = v;
        case 4; CL(r).Q = v;
        case 5; CL(r).Pri = v;
    end
end

function onDLTableEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData;
    switch c
        case 3; DL(r).P = v;
        case 4; DL(r).Pmin = v;
        case 5; DL(r).Pmax = v;
        case 6; DL(r).Q = v;
        case 7; DL(r).Qmin = v;
        case 8; DL(r).Qmax = v;
        case 9; DL(r).Blocks = v;
    end
end


%% ===============================================================
%%  TOPOLOGY PREVIEW
%% ===============================================================
function drawTopology()
    if ~S.loaded; return; end

    nBus = S.nBus;
    allI = zeros(length(S.lineIdx)+length(S.tranIdx), 1);
    allJ = allI;
    cnt = 0;
    for k = 1:length(S.lineIdx)
        cnt = cnt + 1;
        allI(cnt) = S.busMap(S.mpc.branch(S.lineIdx(k), 1));
        allJ(cnt) = S.busMap(S.mpc.branch(S.lineIdx(k), 2));
    end
    for k = 1:length(S.tranIdx)
        cnt = cnt + 1;
        allI(cnt) = S.busMap(S.mpc.branch(S.tranIdx(k), 1));
        allJ(cnt) = S.busMap(S.mpc.branch(S.tranIdx(k), 2));
    end
    allI = allI(1:cnt); allJ = allJ(1:cnt);

    pos = computeLayout(nBus, allI, allJ);

    cla(hTopoAx); hold(hTopoAx, 'on');

    % Lines
    for k = 1:length(S.lineIdx)
        fi = S.busMap(S.mpc.branch(S.lineIdx(k),1));
        ti = S.busMap(S.mpc.branch(S.lineIdx(k),2));
        plot(hTopoAx, [pos(fi,1) pos(ti,1)], [pos(fi,2) pos(ti,2)], ...
            '-', 'Color', [0.65 0.75 0.88], 'LineWidth', 1.0);
    end
    % Transformers
    for k = 1:length(S.tranIdx)
        fi = S.busMap(S.mpc.branch(S.tranIdx(k),1));
        ti = S.busMap(S.mpc.branch(S.tranIdx(k),2));
        plot(hTopoAx, [pos(fi,1) pos(ti,1)], [pos(fi,2) pos(ti,2)], ...
            '-', 'Color', [0.70 0.60 0.85], 'LineWidth', 2.0);
    end
    % Buses
    genBuses = zeros(1, S.nGen);
    for g = 1:S.nGen; genBuses(g) = S.busMap(S.mpc.gen(g,1)); end
    for i = 1:nBus
        if ismember(i, genBuses)
            fc = clr.blue;
        elseif S.mpc.bus(i,3) > 0
            fc = [0.85 0.35 0.50];
        else
            fc = clr.dim;
        end
        msz = 6;
        if nBus > 50; msz = 4; end
        if nBus > 100; msz = 3; end
        plot(hTopoAx, pos(i,1), pos(i,2), 'o', 'MarkerSize', msz, ...
            'MarkerFaceColor', fc, 'MarkerEdgeColor', fc*0.7, 'LineWidth', 1);
        if nBus <= 40
            text(hTopoAx, pos(i,1)+0.02, pos(i,2)+0.02, sprintf('%d', i), ...
                'Color', clr.text, 'FontSize', 7);
        end
    end

    hold(hTopoAx, 'off');
    set(hTopoAx, 'Color', [1 1 1], 'XColor', 'none', 'YColor', 'none');
    title(hTopoAx, sprintf('Topology: %d buses, %d branches', nBus, S.nBranch), ...
        'Color', clr.text, 'FontSize', 11);
    axis(hTopoAx, 'equal'); axis(hTopoAx, 'tight');
end


%% ===============================================================
%%  GENERATE FILES
%% ===============================================================
function onGenerate(~,~)
    if ~S.loaded; return; end

    sysName = strtrim(get(hSysEdit, 'String'));
    if isempty(sysName)
        setStatus('Please enter a system name.', true);
        return;
    end

    outDir = fullfile(gridDataRoot, sysName);

    % Check if directory already exists — prompt for overwrite
    if exist(outDir, 'dir')
        ans_ = questdlg( ...
            sprintf('System "%s" already exists in GridData/.\nOverwrite existing files?', sysName), ...
            'Overwrite Confirmation', 'Overwrite', 'Cancel', 'Cancel');
        if ~strcmp(ans_, 'Overwrite')
            setStatus('Generation cancelled. Change the System Name and try again.');
            return;
        end
    else
        mkdir(outDir);
    end
    prefix = sysName;

    % Read line/tran times from tables (user may have edited individually)
    ltData = get(hLineTable, 'Data');
    for i = 1:size(ltData,1)
        v = ltData{i,9};
        if ~isempty(v) && isnumeric(v); S.lineTime(i) = round(v); end
    end
    ttData = get(hTranTable, 'Data');
    for i = 1:size(ttData,1)
        v = ttData{i,9};
        if ~isempty(v) && isnumeric(v); S.tranTime(i) = round(v); end
    end

    nLine = length(S.lineIdx);
    nTran = length(S.tranIdx);

    % ---- area ----
    fid = fopen(fullfile(outDir, [prefix '_area.txt']), 'w');
    for a = 1:S.nArea
        if a > 1; fprintf(fid, '\n'); end
        fprintf(fid, '%d', a);
    end
    fclose(fid);

    % ---- bus ----
    fid = fopen(fullfile(outDir, [prefix '_bus.txt']), 'w');
    fprintf(fid, '%%\tID,\tName,\tArea,\tV,\tDelta');
    for i = 1:S.nBus
        fprintf(fid, '\n\t%d,\tbus%03d,\t%d,\t1,\t0', i, i, S.busAreaIdx(i));
    end
    fclose(fid);

    % ---- line ----
    fid = fopen(fullfile(outDir, [prefix '_line.txt']), 'w');
    fprintf(fid, '%%\tID,\tName,\tUseableFlag,\tI,\tJ,\tR,\tX,\tB,\tTime');
    for i = 1:nLine
        k = S.lineIdx(i);
        fromBus = S.busMap(S.mpc.branch(k, 1));
        toBus   = S.busMap(S.mpc.branch(k, 2));
        fprintf(fid, '\n\t%d,\tL%d,\t1,\t%d,\t%d,\t%.6f,\t%.6f,\t%.6f,\t%d', ...
            i, i, fromBus, toBus, ...
            S.mpc.branch(k,3), S.mpc.branch(k,4), S.mpc.branch(k,5), S.lineTime(i));
    end
    fclose(fid);

    % ---- tran ----
    fid = fopen(fullfile(outDir, [prefix '_tran.txt']), 'w');
    fprintf(fid, '%%\tID,\tName,\tUseableFlag,\tI,\tJ,\tR,\tX,\tK,\tTime');
    for i = 1:nTran
        k = S.tranIdx(i);
        fromBus = S.busMap(S.mpc.branch(k, 1));
        toBus   = S.busMap(S.mpc.branch(k, 2));
        fprintf(fid, '\n\t%d,\tT%d,\t1,\t%d,\t%d,\t%.6f,\t%.6f,\t%.3f,\t%d', ...
            i, i, fromBus, toBus, ...
            S.mpc.branch(k,3), S.mpc.branch(k,4), S.mpc.branch(k,9), S.tranTime(i));
    end
    fclose(fid);

    % ---- gen ----
    fid = fopen(fullfile(outDir, [prefix '_gen.txt']), 'w');
    fprintf(fid, ['%%\tID,\tName,\tBusID,\tCapacity,\tBlackStartFlag,' ...
        '\tRampingRate,\tStartRequirement,\tTimeToCrank(min),' ...
        '\tPmin,\tPmax,\tMinOutputRate,\tPriority']);
    for g = 1:length(G)
        if G(g).SR == 0; srS = '0'; else; srS = sprintf('%.3f', G(g).SR); end
        if G(g).Pmin == 0; pmS = '0'; else; pmS = sprintf('%.2f', G(g).Pmin); end
        fprintf(fid, '\n\t%d,\tG%d,\t%d,\t%.2f,\t%d,\t%.2f,\t%s,\t%d,\t%s,\t%.2f,\t%.2f,\t%d', ...
            g, g, G(g).BusID, G(g).Cap, G(g).BS, ...
            G(g).Ramp, srS, G(g).Crank, ...
            pmS, G(g).Pmax, G(g).MO, G(g).Pri);
    end
    fclose(fid);

    % ---- criticalLoad ----
    fid = fopen(fullfile(outDir, [prefix '_criticalLoad.txt']), 'w');
    fprintf(fid, '%%\tID,\tName,\tBusID,\tP,\tQ,\tPriority');
    for i = 1:length(CL)
        fprintf(fid, '\n\t%d,\tCL%d,\t%d,\t%.3f,\t%.3f,\t%d', ...
            i, i, CL(i).BusID, CL(i).P, CL(i).Q, CL(i).Pri);
    end
    fclose(fid);

    % ---- dispatchableLoad ----
    fid = fopen(fullfile(outDir, [prefix '_dispatchableLoad.txt']), 'w');
    fprintf(fid, '%%\tID,\tName,\tBusID,\tP,\tPmin,\tPmax,\tQ,\tQmin,\tQmax,\tBlocks');
    for i = 1:length(DL)
        fprintf(fid, '\n\t%d,\tDL%d,\t%d,\t%.3f,\t%d,\t%.3f,\t%.3f,\t%.3f,\t%.3f,\t%d', ...
            i, i, DL(i).BusID, DL(i).P, DL(i).Pmin, DL(i).Pmax, ...
            DL(i).Q, DL(i).Qmin, DL(i).Qmax, DL(i).Blocks);
    end
    fclose(fid);

    % ---- busmap (if renumbered) ----
    if S.needRenum
        fid = fopen(fullfile(outDir, [prefix '_busmap.txt']), 'w');
        fprintf(fid, '%% MATPOWER -> GRIM bus ID mapping\n');
        fprintf(fid, '%% OrigBusID, NewBusID\n');
        for i = 1:S.nBus
            fprintf(fid, '%d, %d\n', S.origBusID(i), i);
        end
        fclose(fid);
    end

    setStatus(sprintf('Generated 7 files in GridData/%s/ (%d gen, %d CL, %d DL)', ...
        sysName, length(G), length(CL), length(DL)));

    % Print usage hint to console
    fprintf('\n  Files generated in: %s\n', outDir);
    fprintf('  >> GRIM_Run(''%s'', ''backtrack'')\n', sysName);
end


%% ===============================================================
%%  UTILITIES
%% ===============================================================
function setStatus(msg, isErr)
    if nargin < 2; isErr = false; end
    if isErr
        set(hStatusLbl, 'String', msg, 'ForegroundColor', clr.warn);
    else
        set(hStatusLbl, 'String', msg, 'ForegroundColor', clr.blue);
    end
end

function assignG(newG)
    G = newG;
end

function pos = computeLayout(nBus, edgeI, edgeJ)
    A = zeros(nBus);
    edges = [];
    for k = 1:numel(edgeI)
        i = edgeI(k); j = edgeJ(k);
        if i>=1 && i<=nBus && j>=1 && j<=nBus
            A(i,j)=1; A(j,i)=1; edges=[edges;i j]; %#ok
        end
    end
    if nBus <= 3
        pos = zeros(nBus,2);
        for i=1:nBus; ang=2*pi*(i-1)/nBus-pi/2; pos(i,:)=[cos(ang) sin(ang)]; end
        return;
    end
    D = diag(sum(A,2)); L = D - A;
    [V,Dv] = eig(L); [~,idx] = sort(diag(Dv)); pos = V(:,idx(2:3));
    for d=1:2; mn=min(pos(:,d)); mx=max(pos(:,d));
        if mx-mn>1e-10; pos(:,d)=(pos(:,d)-mn)/(mx-mn); end; end
    k_rep=0.04; k_att=0.6;
    nIter = 80;
    if nBus > 80; nIter = 40; end
    for iter=1:nIter
        temp=0.1*(1-iter/nIter); forces=zeros(nBus,2);
        for i=1:nBus; for j=i+1:nBus
            dv=pos(i,:)-pos(j,:); dist=max(norm(dv),0.01);
            f=k_rep/dist^2; forces(i,:)=forces(i,:)+f*dv/dist;
            forces(j,:)=forces(j,:)-f*dv/dist;
        end; end
        for e=1:size(edges,1); i=edges(e,1); j=edges(e,2);
            dv=pos(j,:)-pos(i,:); dist=max(norm(dv),0.01);
            f=k_att*dist; forces(i,:)=forces(i,:)+f*dv/dist;
            forces(j,:)=forces(j,:)-f*dv/dist;
        end
        for i=1:nBus; fn=norm(forces(i,:));
            if fn>0; pos(i,:)=pos(i,:)+min(fn,temp)*forces(i,:)/fn; end; end
    end
    for d=1:2; mn=min(pos(:,d)); mx=max(pos(:,d));
        if mx-mn>1e-10; pos(:,d)=(pos(:,d)-mn)/(mx-mn); end; end
end

end % GRIM_DataGen


%% ===============================================================
%%  STANDALONE HELPERS
%% ===============================================================
function p = findGrimRoot()
    scriptDir = fileparts(mfilename('fullpath'));
    if isempty(scriptDir); scriptDir = pwd; end
    if exist(fullfile(scriptDir, 'GRIM_Run.m'), 'file')
        p = scriptDir;
    elseif exist(fullfile(pwd, 'GRIM_Run.m'), 'file')
        p = pwd;
    else
        p = scriptDir;
    end
end

function caseList = scanMatpowerCases(grimRoot)
%SCANMATPOWERCASES  Scan <grimRoot>/MatpowerCase/ for case*.m files
    caseDir = fullfile(grimRoot, 'MatpowerCase');
    if ~exist(caseDir, 'dir')
        mkdir(caseDir);
    end
    files = dir(fullfile(caseDir, 'case*.m'));
    caseList = cell(1, numel(files));
    for i = 1:numel(files)
        [~, caseList{i}] = fileparts(files(i).name);
    end
    caseList = sort(caseList);
    if isempty(caseList)
        caseList = {'(empty - add case*.m files to MatpowerCase/)'};
    end
end
