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


function GRIM_DataEditor()
% GRIM_DataEditor  Interactive data editor for GRIM power system files
%
%   GRIM_DataEditor      Launch the editor (auto-detect GridData folder)
%
%   Features:
%     - System selector: choose any system in GridData/
%     - Generator tab: editable table + real-time piecewise-linear plot
%     - Lines & Transformers tab: editable tables + connectivity check
%     - Loads tab: Critical + Dispatchable load tables
%     - Save: write modified data back to text files
%
%   Place in GRIM_V3/ directory alongside GRIM_Run.m
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later

%% ===== Locate GridData =====
gridDataPath = findGridDataPath();

%% ===== Color scheme (light) =====
clr.bg      = [0.95 0.96 0.97];
clr.panel   = [0.98 0.98 0.99];
clr.border  = [0.82 0.84 0.88];
clr.text    = [0.15 0.15 0.20];
clr.dim     = [0.45 0.48 0.55];
clr.accent  = [0.00 0.55 0.40];
clr.warn    = [0.85 0.25 0.15];
clr.gold    = [0.75 0.55 0.05];
clr.blue    = [0.15 0.45 0.78];
clr.purple  = [0.45 0.30 0.72];
clr.crank   = [0.88 0.35 0.12];
clr.ramp    = [0.10 0.50 0.85];
clr.axbg    = [1.00 1.00 1.00];
clr.grid    = [0.88 0.90 0.92];
clr.tblAlt  = [0.93 0.95 0.97];  % table alternating row

%% ===== Constants =====
DEFAULT_H = 4.0;  % must match GRMs_GetData_Generator.m / GRIM_Config.m DefaultInertiaH

%% ===== State =====
S.systems  = listSystems(gridDataPath);
S.sysIdx   = 1;
S.sysName  = '';
S.genData  = [];  S.lineData = [];  S.tranData = [];
S.clData   = [];  S.dlData   = [];  S.busData  = [];
S.selGen   = 1;
S.dirty    = false;

%% ===== Main figure =====
fig = figure('Name', 'GRIM Data Editor', ...
    'NumberTitle', 'off', 'MenuBar', 'none', 'ToolBar', 'none', ...
    'Color', clr.bg, 'Position', [60 60 1540 820], ...
    'Resize', 'on', 'CloseRequestFcn', @onClose);

%% ===== Top bar =====
uicontrol(fig, 'Style', 'text', 'String', 'GRIM', ...
    'Position', [16 778 55 30], 'FontSize', 14, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.accent, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
uicontrol(fig, 'Style', 'text', 'String', 'Data Editor', ...
    'Position', [72 778 110 30], 'FontSize', 12, ...
    'ForegroundColor', clr.dim, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');

uicontrol(fig, 'Style', 'text', 'String', 'System:', ...
    'Position', [220 783 55 22], 'FontSize', 10, ...
    'ForegroundColor', clr.text, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'right');
hSysPop = uicontrol(fig, 'Style', 'popupmenu', ...
    'String', S.systems, 'Value', 1, ...
    'Position', [280 784 140 24], 'FontSize', 10, ...
    'Callback', @onSystemChange);

hLoadBtn = uicontrol(fig, 'Style', 'pushbutton', 'String', 'Load', ...
    'Position', [430 783 65 26], 'FontSize', 10, 'FontWeight', 'bold', ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.15 0.40 0.70], ...
    'Callback', @onLoad);
hSaveBtn = uicontrol(fig, 'Style', 'pushbutton', 'String', 'Save', ...
    'Position', [500 783 65 26], 'FontSize', 10, 'FontWeight', 'bold', ...
    'ForegroundColor', [0 0 0], 'BackgroundColor', [0.00 0.75 0.50], ...
    'Callback', @onSave);

hStatusLbl = uicontrol(fig, 'Style', 'text', 'String', 'Select a system and press Load.', ...
    'Position', [580 783 500 22], 'FontSize', 10, ...
    'ForegroundColor', clr.blue, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');

hDirtyLbl = uicontrol(fig, 'Style', 'text', 'String', '', ...
    'Position', [1100 783 300 22], 'FontSize', 10, ...
    'ForegroundColor', clr.warn, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'right');

%% ===== Tab group =====
hTabGroup = uitabgroup(fig, 'Position', [0.01 0.01 0.98 0.94]);

% --- Tab 1: Generators ---
tabGen = uitab(hTabGroup, 'Title', ' Generators ', 'BackgroundColor', clr.bg);

% Generator table (left side)
hGenTable = uitable(tabGen, ...
    'Units', 'normalized', 'Position', [0.01 0.01 0.61 0.96], ... % <-- CHANGED 0.60->0.61
    'FontSize', 10, 'ColumnEditable', true, ...
    'CellSelectionCallback', @onGenSelect, ...
    'CellEditCallback', @onGenEdit, ...
    'BackgroundColor', [1 1 1; clr.tblAlt], ...
    'ForegroundColor', clr.text);

% Generator plot (right side)
hGenAx = axes(tabGen, 'Units', 'normalized', 'Position', [0.65 0.08 0.34 0.45], ... % <-- CHANGED
    'Color', clr.axbg, 'XColor', clr.dim, 'YColor', clr.dim, ...
    'GridColor', clr.grid, 'GridAlpha', 0.5, 'Box', 'on', ...
    'FontSize', 9);

% Gen info panel (right-top, taller now)
hGenInfo = uicontrol(tabGen, 'Style', 'text', 'String', '', ...
    'Units', 'normalized', 'Position', [0.62 0.56 0.37 0.38], ...
    'FontSize', 10, 'ForegroundColor', clr.text, ...
    'BackgroundColor', [0.94 0.95 0.97], 'HorizontalAlignment', 'left');

% Add / Delete gen buttons
uicontrol(tabGen, 'Style', 'pushbutton', 'String', '+ Add Gen', ...
    'Units', 'normalized', 'Position', [0.01 0.97 0.08 0.03], ...
    'FontSize', 9, 'Callback', @onAddGen, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.15 0.40 0.70]);
uicontrol(tabGen, 'Style', 'pushbutton', 'String', '- Delete', ...
    'Units', 'normalized', 'Position', [0.10 0.97 0.08 0.03], ...
    'FontSize', 9, 'Callback', @onDelGen, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.55 0.15 0.15]);

% --- Tab 2: Lines & Transformers ---
tabNet = uitab(hTabGroup, 'Title', ' Lines & Transformers ', 'BackgroundColor', clr.bg);

uicontrol(tabNet, 'Style', 'text', 'String', 'Lines', ...
    'Units', 'normalized', 'Position', [0.01 0.96 0.10 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.accent, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hLineTable = uitable(tabNet, ...
    'Units', 'normalized', 'Position', [0.01 0.38 0.64 0.58], ...
    'FontSize', 10, 'ColumnEditable', true, ...
    'CellEditCallback', @onLineEdit, ...
    'BackgroundColor', [1 1 1; clr.tblAlt], ...
    'ForegroundColor', clr.text);

uicontrol(tabNet, 'Style', 'text', 'String', 'Transformers', ...
    'Units', 'normalized', 'Position', [0.01 0.34 0.15 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', clr.purple, 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hTranTable = uitable(tabNet, ...
    'Units', 'normalized', 'Position', [0.01 0.01 0.64 0.33], ...
    'FontSize', 10, 'ColumnEditable', true, ...
    'CellEditCallback', @onTranEdit, ...
    'BackgroundColor', [1 1 1; clr.tblAlt], ...
    'ForegroundColor', clr.text);

% Connectivity panel (right side)
hConnAx = axes(tabNet, 'Units', 'normalized', 'Position', [0.68 0.35 0.31 0.60], ...
    'Color', clr.axbg, 'XColor', clr.dim, 'YColor', clr.dim, 'Box', 'on');
title(hConnAx, 'Topology', 'Color', clr.text, 'FontSize', 11);

hConnInfo = uicontrol(tabNet, 'Style', 'text', 'String', '', ...
    'Units', 'normalized', 'Position', [0.68 0.01 0.31 0.32], ...
    'FontSize', 10, 'ForegroundColor', clr.text, ...
    'BackgroundColor', [0.94 0.95 0.97], 'HorizontalAlignment', 'left');

uicontrol(tabNet, 'Style', 'pushbutton', 'String', 'Check Connectivity', ...
    'Units', 'normalized', 'Position', [0.68 0.95 0.15 0.04], ...
    'FontSize', 10, 'FontWeight', 'bold', ...
    'ForegroundColor', [0 0 0], 'BackgroundColor', clr.accent, ...
    'Callback', @onCheckConn);

% Add/Delete buttons for Lines
uicontrol(tabNet, 'Style', 'pushbutton', 'String', '+ Line', ...
    'Units', 'normalized', 'Position', [0.44 0.96 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onAddLine, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.15 0.40 0.70]);
uicontrol(tabNet, 'Style', 'pushbutton', 'String', '- Line', ...
    'Units', 'normalized', 'Position', [0.51 0.96 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onDelLine, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.55 0.15 0.15]);
uicontrol(tabNet, 'Style', 'pushbutton', 'String', '+ Trans', ...
    'Units', 'normalized', 'Position', [0.44 0.34 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onAddTran, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.15 0.40 0.70]);
uicontrol(tabNet, 'Style', 'pushbutton', 'String', '- Trans', ...
    'Units', 'normalized', 'Position', [0.51 0.34 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onDelTran, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.55 0.15 0.15]);

% --- Tab 3: Loads ---
tabLoad = uitab(hTabGroup, 'Title', ' Loads ', 'BackgroundColor', clr.bg);

uicontrol(tabLoad, 'Style', 'text', 'String', 'Critical Loads', ...
    'Units', 'normalized', 'Position', [0.01 0.96 0.15 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', [0.80 0.15 0.35], 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hCLTable = uitable(tabLoad, ...
    'Units', 'normalized', 'Position', [0.01 0.52 0.96 0.44], ...
    'FontSize', 10, 'ColumnEditable', true, ...
    'CellEditCallback', @onCLEdit, ...
    'BackgroundColor', [1 1 1; clr.tblAlt], ...
    'ForegroundColor', clr.text);

uicontrol(tabLoad, 'Style', 'text', 'String', 'Dispatchable Loads', ...
    'Units', 'normalized', 'Position', [0.01 0.48 0.20 0.03], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'ForegroundColor', [0.80 0.45 0.10], 'BackgroundColor', clr.bg, ...
    'HorizontalAlignment', 'left');
hDLTable = uitable(tabLoad, ...
    'Units', 'normalized', 'Position', [0.01 0.01 0.96 0.46], ...
    'FontSize', 10, 'ColumnEditable', true, ...
    'CellEditCallback', @onDLEdit, ...
    'BackgroundColor', [1 1 1; clr.tblAlt], ...
    'ForegroundColor', clr.text);

% Add/Delete buttons for loads
uicontrol(tabLoad, 'Style', 'pushbutton', 'String', '+ CL', ...
    'Units', 'normalized', 'Position', [0.70 0.96 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onAddCL, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.15 0.40 0.70]);
uicontrol(tabLoad, 'Style', 'pushbutton', 'String', '- CL', ...
    'Units', 'normalized', 'Position', [0.77 0.96 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onDelCL, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.55 0.15 0.15]);
uicontrol(tabLoad, 'Style', 'pushbutton', 'String', '+ DL', ...
    'Units', 'normalized', 'Position', [0.70 0.48 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onAddDL, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.15 0.40 0.70]);
uicontrol(tabLoad, 'Style', 'pushbutton', 'String', '- DL', ...
    'Units', 'normalized', 'Position', [0.77 0.48 0.06 0.03], ...
    'FontSize', 9, 'Callback', @onDelDL, ...
    'ForegroundColor', [1 1 1], 'BackgroundColor', [0.55 0.15 0.15]);


%% ===============================================================
%%  CALLBACKS
%% ===============================================================

function onSystemChange(~,~)
    S.sysIdx = get(hSysPop, 'Value');
end

function onLoad(~,~)
    S.sysName = S.systems{get(hSysPop, 'Value')};
    loadSystemData();
    populateAllTables();
    drawGenPlot();
    drawTopology();
    S.dirty = false;
    set(hDirtyLbl, 'String', '');
    setStatus(sprintf('Loaded: %s (%d buses, %d lines, %d trans, %d gens)', ...
        S.sysName, numel(S.busData.ID), numel(S.lineData.OriginalID), ...
        numel(S.tranData.OriginalID), numel(S.genData.ID)));
end

function onSave(~,~)
    if isempty(S.sysName); return; end
    saveSystemData();
    S.dirty = false;
    set(hDirtyLbl, 'String', '');
    setStatus(sprintf('Saved: %s', S.sysName));
end

function onClose(~,~)
    if S.dirty
        ans_ = questdlg('Unsaved changes. Save before closing?', ...
            'GRIM Data Editor', 'Save', 'Discard', 'Cancel', 'Save');
        if strcmp(ans_, 'Save'); onSave(); end
        if strcmp(ans_, 'Cancel'); return; end
    end
    delete(fig);
end

function markDirty()
    S.dirty = true;
    set(hDirtyLbl, 'String', '* Unsaved changes');
end

function setStatus(msg)
    set(hStatusLbl, 'String', msg);
end


%% ===============================================================
%%  LOAD / SAVE DATA
%% ===============================================================

function loadSystemData()
    sysDir = fullfile(gridDataPath, S.sysName);
    pre = S.sysName;

    % Generator
    f = fullfile(sysDir, [pre '_gen.txt']);
    S.genData = readGenFile(f);

    % Line
    f = fullfile(sysDir, [pre '_line.txt']);
    S.lineData = readLineFile(f);

    % Transformer
    f = fullfile(sysDir, [pre '_tran.txt']);
    S.tranData = readTranFile(f);

    % Critical Load
    f = fullfile(sysDir, [pre '_criticalLoad.txt']);
    S.clData = readCLFile(f);

    % Dispatchable Load
    f = fullfile(sysDir, [pre '_dispatchableLoad.txt']);
    S.dlData = readDLFile(f);

    % Bus
    f = fullfile(sysDir, [pre '_bus.txt']);
    S.busData = readBusFile(f);

    S.selGen = 1;
end

function saveSystemData()
    sysDir = fullfile(gridDataPath, S.sysName);
    pre = S.sysName;

    writeGenFile(fullfile(sysDir, [pre '_gen.txt']), S.genData);
    writeLineFile(fullfile(sysDir, [pre '_line.txt']), S.lineData);
    writeTranFile(fullfile(sysDir, [pre '_tran.txt']), S.tranData);
    writeCLFile(fullfile(sysDir, [pre '_criticalLoad.txt']), S.clData);
    writeDLFile(fullfile(sysDir, [pre '_dispatchableLoad.txt']), S.dlData);
end


%% ===============================================================
%%  POPULATE TABLES
%% ===============================================================

function populateAllTables()
    populateGenTable();
    populateLineTable();
    populateTranTable();
    populateCLTable();
    populateDLTable();
end

function populateGenTable()
    G = S.genData;
    n = numel(G.ID);
    names = cellstr(G.Name);
    data = cell(n, 13);
    for i = 1:n
        data{i,1}  = double(G.ID(i));
        data{i,2}  = names{i};
        data{i,3}  = double(G.BusID(i));
        data{i,4}  = G.Capacity(i);
        data{i,5}  = logical(G.BlackStartFlag(i));
        data{i,6}  = G.RampingRate(i);
        data{i,7}  = G.StartRequirement(i);
        data{i,8}  = double(G.TimeToCrank(i));
        data{i,9}  = G.Pmin(i);
        data{i,10} = G.Pmax(i);
        data{i,11} = G.MinOutputRate(i);
        data{i,12} = double(G.Priority(i));
        data{i,13} = G.H(i);
    end
    set(hGenTable, 'Data', data, ...
        'ColumnName', {'ID','Name','Bus','Capacity','BS','RampRate','SR','CrankTime','Pmin','Pmax','MinOutRate','Priority','H'}, ...
        'ColumnFormat', {'numeric','char','numeric','numeric','logical','numeric','numeric','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false true true true true true true true true true true true true], ...
        'ColumnWidth', {35 55 45 70 35 75 60 75 55 55 80 60 45});
end

function populateLineTable()
    L = S.lineData;
    n = numel(L.OriginalID);
    names = cellstr(L.OriginalName);
    data = cell(n, 9);
    for i = 1:n
        data{i,1} = double(L.OriginalID(i));
        data{i,2} = names{i};
        data{i,3} = logical(L.OriginalUseableFlag(i));
        data{i,4} = double(L.OriginalI(i));
        data{i,5} = double(L.OriginalJ(i));
        data{i,6} = L.OriginalR(i);
        data{i,7} = L.OriginalX(i);
        data{i,8} = L.OriginalB(i);
        data{i,9} = double(L.OriginalTime(i));
    end
    set(hLineTable, 'Data', data, ...
        'ColumnName', {'ID','Name','Useable','From','To','R','X','B','Time(min)'}, ...
        'ColumnFormat', {'numeric','char','logical','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false true true true true true true true true], ...
        'ColumnWidth', {40 60 60 50 50 75 75 75 70});
end

function populateTranTable()
    T = S.tranData;
    n = numel(T.OriginalID);
    names = cellstr(T.OriginalName);
    data = cell(n, 9);
    for i = 1:n
        data{i,1} = double(T.OriginalID(i));
        data{i,2} = names{i};
        data{i,3} = logical(T.OriginalUseableFlag(i));
        data{i,4} = double(T.OriginalI(i));
        data{i,5} = double(T.OriginalJ(i));
        data{i,6} = T.OriginalR(i);
        data{i,7} = T.OriginalX(i);
        data{i,8} = T.OriginalK(i);
        data{i,9} = double(T.OriginalTime(i));
    end
    set(hTranTable, 'Data', data, ...
        'ColumnName', {'ID','Name','Useable','From','To','R','X','K','Time(min)'}, ...
        'ColumnFormat', {'numeric','char','logical','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false true true true true true true true true], ...
        'ColumnWidth', {40 60 60 50 50 75 75 75 70});
end

function populateCLTable()
    C = S.clData;
    n = numel(C.ID);
    names = cellstr(C.Name);
    data = cell(n, 6);
    for i = 1:n
        data{i,1} = double(C.ID(i));
        data{i,2} = names{i};
        data{i,3} = double(C.BusID(i));
        data{i,4} = C.P(i);
        data{i,5} = C.Q(i);
        data{i,6} = double(C.Priority(i));
    end
    set(hCLTable, 'Data', data, ...
        'ColumnName', {'ID','Name','Bus','P (pu)','Q (pu)','Priority'}, ...
        'ColumnFormat', {'numeric','char','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false true true true true true], ...
        'ColumnWidth', {55 90 70 110 110 85});
end

function populateDLTable()
    D = S.dlData;
    n = numel(D.ID);
    names = cellstr(D.Name);
    data = cell(n, 10);
    for i = 1:n
        data{i,1}  = double(D.ID(i));
        data{i,2}  = names{i};
        data{i,3}  = double(D.BusID(i));
        data{i,4}  = D.P(i);
        data{i,5}  = D.Pmin(i);
        data{i,6}  = D.Pmax(i);
        data{i,7}  = D.Q(i);
        data{i,8}  = D.Qmin(i);
        data{i,9}  = D.Qmax(i);
        data{i,10} = D.Blocks(i);
    end
    set(hDLTable, 'Data', data, ...
        'ColumnName', {'ID','Name','Bus','P','Pmin','Pmax','Q','Qmin','Qmax','Blocks'}, ...
        'ColumnFormat', {'numeric','char','numeric','numeric','numeric','numeric','numeric','numeric','numeric','numeric'}, ...
        'ColumnEditable', [false true true true true true true true true true], ...
        'ColumnWidth', {45 70 50 80 70 70 80 70 70 55});
end


%% ===============================================================
%%  TABLE EDIT CALLBACKS  (sync table -> data struct)
%% ===============================================================

function onGenSelect(~, evt)
    if ~isempty(evt.Indices)
        S.selGen = evt.Indices(1,1);
        drawGenPlot();
    end
end

function onGenEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData;
    G = S.genData;
    switch c
        case 2;  G.Name{r} = v;
        case 3;  G.BusID(r) = int32(v);
        case 4;  G.Capacity(r) = v;  G.Pmax(r) = v;
                 % auto-sync Pmax = Capacity
                 tdata = get(hGenTable, 'Data');
                 tdata{r,10} = v; set(hGenTable, 'Data', tdata);
        case 5;  G.BlackStartFlag(r) = int32(v);
        case 6;  G.RampingRate(r) = v;
        case 7;  G.StartRequirement(r) = v;
        case 8;  G.TimeToCrank(r) = v;
        case 9;  G.Pmin(r) = v;
        case 10; G.Pmax(r) = v;  G.Capacity(r) = v;
                 tdata = get(hGenTable, 'Data');
                 tdata{r,4} = v; set(hGenTable, 'Data', tdata);
        case 11; G.MinOutputRate(r) = v;
        case 12; G.Priority(r) = int32(v);
        case 13; G.H(r) = v;
    end
    S.genData = G;
    markDirty();
    if r == S.selGen; drawGenPlot(); end
end

function onLineEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData; L = S.lineData;
    switch c
        case 2; L.OriginalName{r} = v;
        case 3; L.OriginalUseableFlag(r) = int32(v);
        case 4; L.OriginalI(r) = int32(v);
        case 5; L.OriginalJ(r) = int32(v);
        case 6; L.OriginalR(r) = v;
        case 7; L.OriginalX(r) = v;
        case 8; L.OriginalB(r) = v;
        case 9; L.OriginalTime(r) = v;
    end
    S.lineData = L; markDirty();
end

function onTranEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData; T = S.tranData;
    switch c
        case 2; T.OriginalName{r} = v;
        case 3; T.OriginalUseableFlag(r) = int32(v);
        case 4; T.OriginalI(r) = int32(v);
        case 5; T.OriginalJ(r) = int32(v);
        case 6; T.OriginalR(r) = v;
        case 7; T.OriginalX(r) = v;
        case 8; T.OriginalK(r) = v;
        case 9; T.OriginalTime(r) = v;
    end
    S.tranData = T; markDirty();
end

function onCLEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData; C = S.clData;
    switch c
        case 2; C.Name{r} = v;
        case 3; C.BusID(r) = int32(v);
        case 4; C.P(r) = v;
        case 5; C.Q(r) = v;
        case 6; C.Priority(r) = int32(v);
    end
    S.clData = C; markDirty();
end

function onDLEdit(~, evt)
    r = evt.Indices(1); c = evt.Indices(2);
    v = evt.NewData; D = S.dlData;
    switch c
        case 2; D.Name{r} = v;
        case 3; D.BusID(r) = int32(v);
        case 4; D.P(r) = v;
        case 5; D.Pmin(r) = v;
        case 6; D.Pmax(r) = v;
        case 7; D.Q(r) = v;
        case 8; D.Qmin(r) = v;
        case 9; D.Qmax(r) = v;
        case 10; D.Blocks(r) = v;
    end
    S.dlData = D; markDirty();
end


%% ===============================================================
%%  ADD / DELETE ROWS
%% ===============================================================

function onAddGen(~,~)
    if isempty(S.genData); return; end
    G = S.genData; n = numel(G.ID);
    G.ID(n+1)               = int32(n+1);
    G.Name{n+1}             = sprintf('G%d', n+1);
    G.BusID(n+1)            = int32(1);
    G.Capacity(n+1)         = 0.5;
    G.BlackStartFlag(n+1)   = int32(0);
    G.RampingRate(n+1)      = 0.3;
    G.StartRequirement(n+1) = 0.02;
    G.TimeToCrank(n+1)      = 5;
    G.Pmin(n+1)             = 0;
    G.Pmax(n+1)             = 0.5;
    G.MinOutputRate(n+1)    = 0.2;
    G.Priority(n+1)         = int32(1);
    G.H(n+1)                = DEFAULT_H;
    S.genData = G; populateGenTable(); markDirty();
end

function onDelGen(~,~)
    if isempty(S.genData) || numel(S.genData.ID) <= 1; return; end
    r = S.selGen; G = S.genData;
    flds = fieldnames(G);
    for fi = 1:numel(flds)
        f = flds{fi};
        val = G.(f);
        if isnumeric(val) && numel(val) == numel(G.ID)
            G.(f)(r) = [];
        elseif iscell(val) && numel(val) == numel(G.ID)
            G.(f)(r) = [];
        end
    end
    % Renumber IDs
    G.ID = int32((1:numel(G.ID))');
    S.genData = G; S.selGen = min(S.selGen, numel(G.ID));
    populateGenTable(); drawGenPlot(); markDirty();
end

function onAddLine(~,~)
    if isempty(S.lineData); return; end
    L = S.lineData; n = numel(L.OriginalID);
    L.OriginalID(n+1)          = int32(n+1);
    L.OriginalName{n+1}        = sprintf('L%d', n+1);
    L.OriginalUseableFlag(n+1) = int32(1);
    L.OriginalI(n+1)           = int32(1);
    L.OriginalJ(n+1)           = int32(2);
    L.OriginalR(n+1)           = 0.01;
    L.OriginalX(n+1)           = 0.05;
    L.OriginalB(n+1)           = 0.02;
    L.OriginalTime(n+1)        = 3;
    S.lineData = L; populateLineTable(); markDirty();
end

function onDelLine(~,~)
    if isempty(S.lineData) || numel(S.lineData.OriginalID) < 1; return; end
    L = S.lineData; n = numel(L.OriginalID);
    flds = fieldnames(L);
    for fi = 1:numel(flds)
        f = flds{fi};
        if numel(L.(f)) == n; L.(f)(n) = []; end
    end
    L.OriginalID = int32((1:numel(L.OriginalID))');
    S.lineData = L; populateLineTable(); markDirty();
end

function onAddTran(~,~)
    if isempty(S.tranData); return; end
    T = S.tranData; n = numel(T.OriginalID);
    T.OriginalID(n+1)          = int32(n+1);
    T.OriginalName{n+1}        = sprintf('T%d', n+1);
    T.OriginalUseableFlag(n+1) = int32(1);
    T.OriginalI(n+1)           = int32(1);
    T.OriginalJ(n+1)           = int32(2);
    T.OriginalR(n+1)           = 0.001;
    T.OriginalX(n+1)           = 0.04;
    T.OriginalK(n+1)           = 1.0;
    T.OriginalTime(n+1)        = 5;
    S.tranData = T; populateTranTable(); markDirty();
end

function onDelTran(~,~)
    if isempty(S.tranData) || numel(S.tranData.OriginalID) < 1; return; end
    T = S.tranData; n = numel(T.OriginalID);
    flds = fieldnames(T);
    for fi = 1:numel(flds)
        f = flds{fi};
        if numel(T.(f)) == n; T.(f)(n) = []; end
    end
    T.OriginalID = int32((1:numel(T.OriginalID))');
    S.tranData = T; populateTranTable(); markDirty();
end

function onAddCL(~,~)
    if isempty(S.clData); return; end
    C = S.clData; n = numel(C.ID);
    C.ID(n+1)       = int32(n+1);
    C.Name{n+1}     = sprintf('CL%d', n+1);
    C.BusID(n+1)    = int32(1);
    C.P(n+1)        = 0.01;
    C.Q(n+1)        = 0.005;
    C.Priority(n+1) = int32(1);
    S.clData = C; populateCLTable(); markDirty();
end

function onDelCL(~,~)
    if isempty(S.clData) || numel(S.clData.ID) < 1; return; end
    C = S.clData; n = numel(C.ID);
    flds = {'ID','Name','BusID','P','Q','Priority'};
    for fi = 1:numel(flds)
        C.(flds{fi})(n) = [];
    end
    C.ID = int32((1:numel(C.ID))');
    S.clData = C; populateCLTable(); markDirty();
end

function onAddDL(~,~)
    if isempty(S.dlData); return; end
    D = S.dlData; n = numel(D.ID);
    D.ID(n+1)     = int32(n+1);
    D.Name{n+1}   = sprintf('DL%d', n+1);
    D.BusID(n+1)  = int32(1);
    D.P(n+1)      = 0.05;
    D.Pmin(n+1)   = 0;
    D.Pmax(n+1)   = 0.05;
    D.Q(n+1)      = 0.02;
    D.Qmin(n+1)   = 0;
    D.Qmax(n+1)   = 0.02;
    D.Blocks(n+1) = 3;
    S.dlData = D; populateDLTable(); markDirty();
end

function onDelDL(~,~)
    if isempty(S.dlData) || numel(S.dlData.ID) < 1; return; end
    D = S.dlData; n = numel(D.ID);
    flds = {'ID','Name','BusID','P','Pmin','Pmax','Q','Qmin','Qmax','Blocks'};
    for fi = 1:numel(flds)
        D.(flds{fi})(n) = [];
    end
    D.ID = int32((1:numel(D.ID))');
    S.dlData = D; populateDLTable(); markDirty();
end


%% ===============================================================
%%  GENERATOR PLOT  (piecewise-linear cranking/ramping curve)
%% ===============================================================

function drawGenPlot()
    if isempty(S.genData); return; end
    G = S.genData;
    gi = S.selGen;
    if gi < 1 || gi > numel(G.ID); return; end

    % Parameters
    name    = G.Name{gi};
    busId   = G.BusID(gi);
    cap     = G.Capacity(gi);
    isBS    = G.BlackStartFlag(gi);
    rampH   = G.RampingRate(gi);         % pu/hr
    sr      = G.StartRequirement(gi);    % pu (cranking absorption)
    tCrank  = double(G.TimeToCrank(gi)); % min
    pmin_v  = G.Pmin(gi);
    pmax_v  = G.Pmax(gi);
    minORate = G.MinOutputRate(gi);
    pMinOut = cap * minORate;             % min output power
    rampM   = rampH / 60;                % pu/min

    % Compute timeline points
    if isBS
        % BS generator: no cranking, just ramp from 0
        t0 = 0;
        if rampM > 0
            tMinOut = pMinOut / rampM;
            tMax    = cap / rampM;
        else
            tMinOut = 0; tMax = 0;
        end
        tEnd = tMax * 1.25 + 5;

        tPts = [0,    tMinOut,  tMax,   tEnd];
        pPts = [0,    pMinOut,  cap,    cap];

        % Segments: ramp-to-Pmin, ramp-to-Pmax, hold
        segT = {[0 tMinOut],        [tMinOut tMax],      [tMax tEnd]};
        segP = {[0 pMinOut],        [pMinOut cap],       [cap cap]};
        segC = {clr.ramp,           clr.ramp,            clr.accent};
        segW = {2.5,                2.5,                 2.0};
        segS = {'-',                '-',                 '-'};
    else
        % NBS generator
        t0 = 0;
        tCE = tCrank;  % crank end
        if rampM > 0
            tMinOut = tCE + pMinOut / rampM;
            tMax    = tCE + cap / rampM;
        else
            tMinOut = tCE; tMax = tCE;
        end
        tEnd = tMax * 1.15 + 5;

        % Segments: cranking, transition 0, ramp-to-Pmin, ramp-to-Pmax, hold
        segT = {[0 tCE],           [tCE tCE],           [tCE tMinOut],      [tMinOut tMax],      [tMax tEnd]};
        segP = {[-sr -sr],         [-sr 0],             [0 pMinOut],        [pMinOut cap],       [cap cap]};
        segC = {clr.crank,         clr.dim,             clr.ramp,           clr.ramp,            clr.accent};
        segW = {2.5,               1.5,                 2.5,                2.5,                 2.0};
        segS = {'-',               ':',                 '-',                '-',                 '-'};
    end

    % Draw
    cla(hGenAx);
    hold(hGenAx, 'on');

    % Shade cranking region first (behind everything)
    if ~isBS && tCE > 0 && sr > 0
        fill(hGenAx, [0 tCE tCE 0], [0 0 -sr -sr], clr.crank, ...
            'FaceAlpha', 0.08, 'EdgeColor', 'none');
    end

    % Compute axis ranges (for label placement)               % <-- CHANGED begin
    if ~isBS && tCE > 0 && sr > 0
        bkGap_  = max(0.01, sr * 0.4);
        txtGap_ = max(0.008, sr * 0.25);
        ybot = -sr - bkGap_ - txtGap_ - 0.02;
    else
        ybot = -sr*1.6 - 0.02;
    end                                                        % <-- CHANGED end
    if ybot >= 0; ybot = -0.03; end
    ytop = cap * 1.22;
    if ytop <= 0; ytop = 0.1; end
    yR = ytop - ybot;

    % Reference lines
    line(hGenAx, [0 tEnd], [cap cap], 'Color', clr.accent, ...
        'LineStyle', '-', 'LineWidth', 1.0);
    if pMinOut > 0
        line(hGenAx, [0 tEnd], [pMinOut pMinOut], 'Color', clr.gold, ...
            'LineStyle', '--', 'LineWidth', 1.2);
    end
    line(hGenAx, [0 tEnd], [0 0], 'Color', clr.dim, 'LineWidth', 0.5);

    % Draw curve segments
    for si = 1:numel(segT)
        plot(hGenAx, segT{si}, segP{si}, ...
            'Color', segC{si}, 'LineWidth', segW{si}, 'LineStyle', segS{si});
    end

    % =========================================================
    %  RIGHT-COLUMN LABELS at fixed Y-slots (never overlap)
    %  Slot positions: percentage of yR from ybot
    %    Slot 1 = 95%  Pmax
    %    Slot 2 = 80%  Full / Ramp (BS)
    %    Slot 3 = 62%  Ramp / MinOut (BS)
    %    Slot 4 = 44%  MinOut / BS Start
    %    Slot 5 = 22%  SR
    % =========================================================
    lblX = tEnd * 0.97;
    slot = @(pct) ybot + yR * pct;

    if isBS
        % --- BS generator ---
        plot(hGenAx, 0, 0, 'o', 'MarkerSize', 9, ...
            'MarkerFaceColor', clr.gold, 'MarkerEdgeColor', 'none');
        if rampM > 0
            plot(hGenAx, tMinOut, pMinOut, 's', 'MarkerSize', 9, ...
                'MarkerFaceColor', clr.gold, 'MarkerEdgeColor', 'none');
            plot(hGenAx, tMax, cap, 'd', 'MarkerSize', 10, ...
                'MarkerFaceColor', clr.accent, 'MarkerEdgeColor', 'none');
        end

        % Right-column labels
        text(hGenAx, lblX, slot(0.95), sprintf('Pmax = %.3f pu', pmax_v), ...
            'Color', clr.accent, 'FontSize', 10, 'FontWeight', 'bold', ...
            'HorizontalAlignment', 'right');
        if rampM > 0
            text(hGenAx, lblX, slot(0.78), ...
                sprintf('Full @%.1f min', tMax), ...
                'Color', clr.accent, 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'right');
            text(hGenAx, lblX, slot(0.62), ...
                sprintf('Ramp = %.2f pu/hr', rampH), ...
                'Color', clr.ramp, 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'right');
        end
        if pMinOut > 0
            text(hGenAx, lblX, slot(0.46), ...
                sprintf('MinOut = %.3f pu (%.0f%%)', pMinOut, minORate*100), ...
                'Color', clr.gold, 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'right');
        end
        text(hGenAx, lblX, slot(0.25), 'BS Start (t=0)', ...
            'Color', clr.gold, 'FontSize', 10, 'FontWeight', 'bold', ...
            'HorizontalAlignment', 'right');

    else
        % --- NBS generator ---
        plot(hGenAx, 0, -sr, 'v', 'MarkerSize', 9, ...
            'MarkerFaceColor', clr.crank, 'MarkerEdgeColor', 'none');
        plot(hGenAx, tCE, 0, '^', 'MarkerSize', 9, ...
            'MarkerFaceColor', clr.ramp, 'MarkerEdgeColor', 'none');
        if rampM > 0 && pMinOut > 0
            plot(hGenAx, tMinOut, pMinOut, 's', 'MarkerSize', 9, ...
                'MarkerFaceColor', clr.gold, 'MarkerEdgeColor', 'none');
        end
        if rampM > 0
            plot(hGenAx, tMax, cap, 'd', 'MarkerSize', 10, ...
                'MarkerFaceColor', clr.accent, 'MarkerEdgeColor', 'none');
        end

        % Right-column labels
        text(hGenAx, lblX, slot(0.95), sprintf('Pmax = %.3f pu', pmax_v), ...
            'Color', clr.accent, 'FontSize', 10, 'FontWeight', 'bold', ...
            'HorizontalAlignment', 'right');
        if rampM > 0
            text(hGenAx, lblX, slot(0.80), ...
                sprintf('Full @%.1f min', tMax), ...
                'Color', clr.accent, 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'right');
            text(hGenAx, lblX, slot(0.65), ...
                sprintf('Ramp = %.2f pu/hr', rampH), ...
                'Color', clr.ramp, 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'right');
        end
        if pMinOut > 0
            text(hGenAx, lblX, slot(0.50), ...
                sprintf('MinOut = %.3f pu (%.0f%%)', pMinOut, minORate*100), ...
                'Color', clr.gold, 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'right');
        end
        text(hGenAx, lblX, slot(0.30), ...
            sprintf('SR = %.4f pu', sr), ...
            'Color', clr.crank, 'FontSize', 10, 'FontWeight', 'bold', ...
            'HorizontalAlignment', 'right');

        % CrankTime bracket below cranking region              % <-- CHANGED begin
        if tCE > 0
            bkGap  = max(0.01, sr * 0.4);
            txtGap = max(0.008, sr * 0.25);
            tickH  = max(0.003, sr * 0.1);
            yb = -sr - bkGap;
            line(hGenAx, [0 tCE], [yb yb], 'Color', clr.crank, 'LineWidth', 1);
            line(hGenAx, [0 0], [yb yb+tickH], 'Color', clr.crank, 'LineWidth', 1);
            line(hGenAx, [tCE tCE], [yb yb+tickH], 'Color', clr.crank, 'LineWidth', 1);
            text(hGenAx, tCE/2, yb - txtGap, ...
                sprintf('CrankTime = %g min', tCE), ...
                'Color', clr.crank, 'FontSize', 10, 'FontWeight', 'bold', ...
                'HorizontalAlignment', 'center');
        end                                                    % <-- CHANGED end
    end

    hold(hGenAx, 'off');

    set(hGenAx, 'Color', clr.axbg, 'XColor', clr.dim, 'YColor', clr.dim, ...
        'GridColor', clr.grid, 'GridAlpha', 0.4, 'FontSize', 9);
    grid(hGenAx, 'on');
    xlabel(hGenAx, 'Time (min)', 'Color', clr.text, 'FontSize', 10);
    ylabel(hGenAx, 'Power Output (pu)', 'Color', clr.text, 'FontSize', 10);
    title(hGenAx, sprintf('%s @ Bus %d  |  Cranking-Ramping Profile', name, busId), ...
        'Color', clr.text, 'FontSize', 11);

    xlim(hGenAx, [-1 tEnd]);
    ylim(hGenAx, [ybot ytop]);

    % Info panel text
    if isBS; bsTag = '[BLACK-START]'; else; bsTag = '[NBS]'; end
    fmt = '  Generator: %s    Bus: %d    %s\n';
    fmt = [fmt '  -----------------------------------------\n'];
    fmt = [fmt '  Capacity   = %.4f pu     Pmin  = %.4f pu\n'];
    fmt = [fmt '  Pmax       = %.4f pu     MinOutputRate = %.2f\n'];
    fmt = [fmt '  RampRate   = %.4f pu/hr  (%.5f pu/min)\n'];
    fmt = [fmt '  SR         = %.4f pu     CrankTime = %g min\n'];
    fmt = [fmt '  Priority   = %d\n'];
    fmt = [fmt '  -----------------------------------------\n'];
    fmt = [fmt '  MinOutput  = Cap x MinOutRate = %.4f pu\n'];
    infoStr = sprintf(fmt, name, busId, bsTag, ...
        cap, pmin_v, pmax_v, minORate, ...
        rampH, rampM, sr, tCrank, ...
        G.Priority(gi), pMinOut);

    if ~isBS && rampM > 0
        tRampMin = pMinOut / rampM;
        tRampFull = cap / rampM;
        fmt2 = '  Time to MinOut = CrankTime + MinOut/Ramp = %.1f min\n';
        fmt2 = [fmt2 '  Time to Full   = CrankTime + Cap/Ramp   = %.1f min\n'];
        infoStr = [infoStr sprintf(fmt2, tCrank+tRampMin, tCrank+tRampFull)];
    end
    set(hGenInfo, 'String', infoStr);
end


%% ===============================================================
%%  CONNECTIVITY CHECK
%% ===============================================================

function onCheckConn(~,~)
    if isempty(S.busData); return; end
    drawTopology();
    checkConnectivity();
end

function drawTopology()
    if isempty(S.busData); return; end
    nBus = numel(S.busData.ID);
    pos = computeLayout(nBus, ...
        double(S.lineData.OriginalI), double(S.lineData.OriginalJ), ...
        double(S.tranData.OriginalI), double(S.tranData.OriginalJ));

    cla(hConnAx); hold(hConnAx, 'on');

    % Draw lines
    nL = numel(S.lineData.OriginalID);
    for i = 1:nL
        fi = S.lineData.OriginalI(i); ti = S.lineData.OriginalJ(i);
        useable = S.lineData.OriginalUseableFlag(i);
        if fi < 1 || fi > nBus || ti < 1 || ti > nBus; continue; end
        col = iif(useable, clr.blue, [0.3 0.3 0.3]);
        sty = iif(useable, '-', '--');
        plot(hConnAx, [pos(fi,1) pos(ti,1)], [pos(fi,2) pos(ti,2)], ...
            sty, 'Color', col, 'LineWidth', 1.5);
        mx = (pos(fi,1)+pos(ti,1))/2; my = (pos(fi,2)+pos(ti,2))/2;
        text(hConnAx, mx, my, S.lineData.OriginalName{i}, ...
            'Color', col*0.8, 'FontSize', 7, 'HorizontalAlignment', 'center');
    end

    % Draw transformers
    nT = numel(S.tranData.OriginalID);
    for i = 1:nT
        fi = S.tranData.OriginalI(i); ti = S.tranData.OriginalJ(i);
        useable = S.tranData.OriginalUseableFlag(i);
        if fi < 1 || fi > nBus || ti < 1 || ti > nBus; continue; end
        col = iif(useable, clr.purple, [0.3 0.3 0.3]);
        plot(hConnAx, [pos(fi,1) pos(ti,1)], [pos(fi,2) pos(ti,2)], ...
            '-', 'Color', col, 'LineWidth', 2.5);
        mx = (pos(fi,1)+pos(ti,1))/2; my = (pos(fi,2)+pos(ti,2))/2;
        text(hConnAx, mx, my+0.05, S.tranData.OriginalName{i}, ...
            'Color', col, 'FontSize', 7, 'HorizontalAlignment', 'center', ...
            'FontWeight', 'bold');
    end

    % Draw buses
    genBuses = double(S.genData.BusID);
    bsBuses  = genBuses(logical(S.genData.BlackStartFlag));
    clBuses  = double(S.clData.BusID);
    for i = 1:nBus
        if ismember(i, bsBuses)
            fc = clr.gold;
        elseif ismember(i, genBuses)
            fc = clr.ramp;
        elseif ismember(i, clBuses)
            fc = [1.0 0.25 0.50];
        else
            fc = clr.dim;
        end
        plot(hConnAx, pos(i,1), pos(i,2), 'o', 'MarkerSize', 14, ...
            'MarkerFaceColor', fc, 'MarkerEdgeColor', fc*0.7, 'LineWidth', 1.5);
        text(hConnAx, pos(i,1), pos(i,2), sprintf('%d', i), ...
            'Color', [0 0 0], 'FontSize', 8, 'FontWeight', 'bold', ...
            'HorizontalAlignment', 'center');
    end

    hold(hConnAx, 'off');
    set(hConnAx, 'Color', clr.axbg, 'XColor', 'none', 'YColor', 'none');
    title(hConnAx, sprintf('%s Topology (%d buses)', S.sysName, nBus), ...
        'Color', clr.text, 'FontSize', 11);
    axis(hConnAx, 'equal'); axis(hConnAx, 'tight');
end

function checkConnectivity()
    nBus = numel(S.busData.ID);
    A = zeros(nBus);

    % Add useable lines
    nL = numel(S.lineData.OriginalID);
    for i = 1:nL
        if S.lineData.OriginalUseableFlag(i)
            fi = S.lineData.OriginalI(i); ti = S.lineData.OriginalJ(i);
            if fi >= 1 && fi <= nBus && ti >= 1 && ti <= nBus
                A(fi,ti) = 1; A(ti,fi) = 1;
            end
        end
    end

    % Add useable transformers
    nT = numel(S.tranData.OriginalID);
    for i = 1:nT
        if S.tranData.OriginalUseableFlag(i)
            fi = S.tranData.OriginalI(i); ti = S.tranData.OriginalJ(i);
            if fi >= 1 && fi <= nBus && ti >= 1 && ti <= nBus
                A(fi,ti) = 1; A(ti,fi) = 1;
            end
        end
    end

    % BFS from bus 1
    visited = false(1, nBus);
    queue = 1;
    visited(1) = true;
    while ~isempty(queue)
        node = queue(1); queue(1) = [];
        neighbors = find(A(node,:));
        for nb = neighbors
            if ~visited(nb)
                visited(nb) = true;
                queue(end+1) = nb; %#ok
            end
        end
    end

    nComp = sum(visited);
    isolated = find(~visited);

    % Check generator buses exist
    genBuses = double(S.genData.BusID);
    badGenBus = genBuses(genBuses > nBus | genBuses < 1);

    % Check load buses exist
    clBuses = double(S.clData.BusID);
    badCLBus = clBuses(clBuses > nBus | clBuses < 1);

    % Build info text
    info = sprintf('  CONNECTIVITY CHECK\n  ========================\n');
    info = [info sprintf('  Total buses: %d\n', nBus)];
    info = [info sprintf('  Useable lines: %d / %d\n', ...
        sum(S.lineData.OriginalUseableFlag), nL)];
    info = [info sprintf('  Useable trans: %d / %d\n', ...
        sum(S.tranData.OriginalUseableFlag), nT)];
    info = [info sprintf('  Reachable from Bus 1: %d / %d\n\n', nComp, nBus)];

    if nComp == nBus
        info = [info sprintf('  [PASS] Network is fully connected.\n')];
    else
        info = [info sprintf('  [FAIL] %d isolated buses: %s\n', ...
            numel(isolated), num2str(isolated))];
    end

    if ~isempty(badGenBus)
        info = [info sprintf('  [WARN] Gen buses out of range: %s\n', num2str(badGenBus'))];
    end
    if ~isempty(badCLBus)
        info = [info sprintf('  [WARN] CL buses out of range: %s\n', num2str(badCLBus'))];
    end

    % Check for duplicate lines
    pairs = [double(S.lineData.OriginalI(:)) double(S.lineData.OriginalJ(:))];
    pairs = sort(pairs, 2);
    [~, ia] = unique(pairs, 'rows');
    if numel(ia) < nL
        info = [info sprintf('  [WARN] Duplicate line pairs detected.\n')];
    end

    % BS generator reachability
    bsBuses = genBuses(logical(S.genData.BlackStartFlag));
    if isempty(bsBuses)
        info = [info sprintf('\n  [WARN] No black-start generator defined!\n')];
    else
        info = [info sprintf('\n  BS generators at buses: %s\n', num2str(bsBuses'))];
    end

    set(hConnInfo, 'String', info);
end


%% ===============================================================
%%  FILE I/O
%% ===============================================================

function G = readGenFile(f)
    nCols = countGenColumns(f);
    fid = fopen(f);
    if nCols >= 13
        Data = textscan(fid, '%d%s%d%f%d%f%f%f%f%f%f%d%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    else
        Data = textscan(fid, '%d%s%d%f%d%f%f%f%f%f%f%d%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    end
    fclose(fid);
    G.ID = Data{1}; G.Name = Data{2}; G.BusID = Data{3};
    G.Capacity = Data{4}; G.BlackStartFlag = Data{5};
    G.RampingRate = Data{6}; G.StartRequirement = Data{7};
    G.TimeToCrank = Data{8}; G.Pmin = Data{9}; G.Pmax = Data{10};
    G.MinOutputRate = Data{11}; G.Priority = Data{12};
    if nCols >= 13
        H = Data{13};
        H(isnan(H) | H <= 0) = DEFAULT_H;
        G.H = H;
    else
        G.H = DEFAULT_H * ones(size(Data{1}));
    end
end

function nCols = countGenColumns(fname)
% Count comma-delimited fields on the first non-comment, non-blank line,
% to decide whether the optional H column (13th) is present. Mirrors
% GRMs_GetData_Generator.m's local_CountDataColumns.
    fid = fopen(fname);
    nCols = 0;
    while true
        ln = fgetl(fid);
        if ~ischar(ln); break; end
        lnTrim = strtrim(ln);
        if isempty(lnTrim) || lnTrim(1) == '%'; continue; end
        nCols = numel(strsplit(ln, ','));
        break;
    end
    fclose(fid);
end

function L = readLineFile(f)
    fid = fopen(f);
    Data = textscan(fid, '%d%s%d%d%d%f%f%f%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    fclose(fid);
    L.OriginalID = Data{1}; L.OriginalName = Data{2};
    L.OriginalUseableFlag = Data{3};
    L.OriginalI = Data{4}; L.OriginalJ = Data{5};
    L.OriginalR = Data{6}; L.OriginalX = Data{7};
    L.OriginalB = Data{8}; L.OriginalTime = Data{9};
end

function T = readTranFile(f)
    fid = fopen(f);
    Data = textscan(fid, '%d%s%d%d%d%f%f%f%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    fclose(fid);
    T.OriginalID = Data{1}; T.OriginalName = Data{2};
    T.OriginalUseableFlag = Data{3};
    T.OriginalI = Data{4}; T.OriginalJ = Data{5};
    T.OriginalR = Data{6}; T.OriginalX = Data{7};
    T.OriginalK = Data{8}; T.OriginalTime = Data{9};
end

function C = readCLFile(f)
    fid = fopen(f);
    Data = textscan(fid, '%d%s%d%f%f%d%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    fclose(fid);
    C.ID = Data{1}; C.Name = Data{2}; C.BusID = Data{3};
    C.P = Data{4}; C.Q = Data{5}; C.Priority = Data{6};
end

function D = readDLFile(f)
    fid = fopen(f);
    Data = textscan(fid, '%d%s%d%f%f%f%f%f%f%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    fclose(fid);
    D.ID = Data{1}; D.Name = Data{2}; D.BusID = Data{3};
    D.P = Data{4}; D.Pmin = Data{5}; D.Pmax = Data{6};
    D.Q = Data{7}; D.Qmin = Data{8}; D.Qmax = Data{9};
    D.Blocks = Data{10};
end

function B = readBusFile(f)
    fid = fopen(f);
    Data = textscan(fid, '%d%s%d%f%f%*[^\n]', 'Delimiter', ',', 'CommentStyle', '%');
    fclose(fid);
    B.ID = Data{1}; B.Name = Data{2}; B.Area = Data{3};
    B.V = Data{4}; B.Deta = Data{5};
end

function writeGenFile(f, G)
    fid = fopen(f, 'w');
    fprintf(fid, '%%\tID,\tName,\tBusID,\tCapacity,\tBlackStartFlag,\tRampingRate,\tStartRequirement,\tTimeToCrank(min),\tPmin,\tPmax,\tMinOutputRate,\tPriority,\tH\n');
    for i = 1:numel(G.ID)
        fprintf(fid, '\t%d,\t%s,\t%d,\t%.2f,\t\t%d,\t\t%.2f,\t\t%.4g,\t\t\t%g,\t\t\t%g,\t%.2f,\t%.2f,\t\t%d,\t%.2f\n', ...
            G.ID(i), G.Name{i}, G.BusID(i), G.Capacity(i), ...
            G.BlackStartFlag(i), G.RampingRate(i), G.StartRequirement(i), ...
            double(G.TimeToCrank(i)), G.Pmin(i), G.Pmax(i), G.MinOutputRate(i), G.Priority(i), G.H(i));
    end
    fclose(fid);
end

function writeLineFile(f, L)
    fid = fopen(f, 'w');
    fprintf(fid, '%%\tID,\tName,\tUseableFlag,\tI,\tJ,\tR,\tX,\tB,\tTime\n');
    for i = 1:numel(L.OriginalID)
        fprintf(fid, '\t%d,\t%s,\t%d,\t%d,\t%d,\t%.3f,\t%.3f,\t%.3f,\t%g\n', ...
            L.OriginalID(i), L.OriginalName{i}, L.OriginalUseableFlag(i), ...
            L.OriginalI(i), L.OriginalJ(i), ...
            L.OriginalR(i), L.OriginalX(i), L.OriginalB(i), double(L.OriginalTime(i)));
    end
    fclose(fid);
end

function writeTranFile(f, T)
    fid = fopen(f, 'w');
    fprintf(fid, '%%\tID,\tName,\tUseableFlag,\tI,\tJ,\tR,\tX,\tK,\tTime\n');
    for i = 1:numel(T.OriginalID)
        fprintf(fid, '\t%d,\t%s,\t%d,\t%d,\t%d,\t%.3f,\t%.3f,\t%.1f,\t%g\n', ...
            T.OriginalID(i), T.OriginalName{i}, T.OriginalUseableFlag(i), ...
            T.OriginalI(i), T.OriginalJ(i), ...
            T.OriginalR(i), T.OriginalX(i), T.OriginalK(i), double(T.OriginalTime(i)));
    end
    fclose(fid);
end

function writeCLFile(f, C)
    fid = fopen(f, 'w');
    fprintf(fid, '%%\tID,\tName,\tBusID,\tP,\tQ,\tPriority\n');
    for i = 1:numel(C.ID)
        fprintf(fid, '\t%d,\t%s,\t%d,\t%.4g,\t%.4g,\t%d\n', ...
            C.ID(i), C.Name{i}, C.BusID(i), C.P(i), C.Q(i), C.Priority(i));
    end
    fclose(fid);
end

function writeDLFile(f, D)
    fid = fopen(f, 'w');
    fprintf(fid, '%%\tID,\tName,\tBusID,\tP,\tPmin,\tPmax,\tQ,\tQmin,\tQmax,\tBlocks\n');
    for i = 1:numel(D.ID)
        fprintf(fid, '\t%d,\t%s,\t%d,\t%.4g,\t%g,\t%.4g,\t%.4g,\t%g,\t%.4g,\t%g\n', ...
            D.ID(i), D.Name{i}, D.BusID(i), ...
            D.P(i), D.Pmin(i), D.Pmax(i), ...
            D.Q(i), D.Qmin(i), D.Qmax(i), D.Blocks(i));
    end
    fclose(fid);
end


%% ===============================================================
%%  UTILITIES
%% ===============================================================

function pos = computeLayout(nBus, lineI, lineJ, tranI, tranJ)
    A = zeros(nBus);
    edges = [];
    for k = 1:numel(lineI)
        i = lineI(k); j = lineJ(k);
        if i>=1 && i<=nBus && j>=1 && j<=nBus
            A(i,j)=1; A(j,i)=1; edges=[edges;i j]; %#ok
        end
    end
    for k = 1:numel(tranI)
        i = tranI(k); j = tranJ(k);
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
    for iter=1:80
        temp=0.1*(1-iter/80); forces=zeros(nBus,2);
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

function v = iif(cond, a, b)
    if cond; v = a; else; v = b; end
end

end % GRIM_DataEditor


%% ===============================================================
%%  STANDALONE HELPERS
%% ===============================================================

function p = findGridDataPath()
    candidates = {'GridData', 'GRIM_V3/GridData', '../GridData'};
    for i = 1:numel(candidates)
        if exist(candidates{i}, 'dir'); p = candidates{i}; return; end
    end
    p = uigetdir(pwd, 'Select GridData folder');
    if isequal(p, 0); error('GridData folder not found.'); end
end

function systems = listSystems(gridDataPath)
    d = dir(gridDataPath);
    systems = {};
    for i = 1:numel(d)
        if d(i).isdir && ~startsWith(d(i).name, '.')
            % Check if it contains data files
            if exist(fullfile(gridDataPath, d(i).name, [d(i).name '_gen.txt']), 'file')
                systems{end+1} = d(i).name; %#ok
            end
        end
    end
    if isempty(systems); systems = {'(none)'}; end
end