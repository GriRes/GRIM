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


function cfgOut = GRIM_Settings(cfgIn)
%GRIM_Settings  Modal settings dialog with 4 tabs
%
%   cfgOut = GRIM_Settings(cfgIn)
%
%   Returns the (possibly modified) config struct.  If the user
%   cancels, cfgOut equals cfgIn (unchanged).

if nargin < 1 || isempty(cfgIn)
    cfgIn = GRIM_Config();
end

% Fill any field missing from cfgIn (e.g. a profile saved by an older
% release) from the defaults, so every control has a value to show.
defCfg = GRIM_Config();
defFns = fieldnames(defCfg);
for dfi = 1:numel(defFns)
    if ~isfield(cfgIn, defFns{dfi})
        cfgIn.(defFns{dfi}) = defCfg.(defFns{dfi});
    end
end

% Working copy (edits happen here; committed on OK/Save)
cfg = cfgIn;
saved = true;   % track whether current edits have been saved

% Paths
grimRoot  = fileparts(which('GRIM_Run'));
cfgDir    = fullfile(grimRoot, 'Config');
if ~exist(cfgDir, 'dir'); mkdir(cfgDir); end

% ====================== Colours ======================
BG   = [0.118 0.133 0.173];
BG2  = [0.145 0.161 0.208];
CARD = [0.165 0.184 0.235];
TXT  = [0.843 0.867 0.910];
DIM  = [0.55  0.57  0.63];
ACC  = [0.235 0.537 0.635];
WARN = [0.85  0.55  0.15];
RED  = [0.70  0.28  0.28];

% ====================== Dialog figure ======================
scr = get(0,'ScreenSize');
DW = 620;  DH = 560;
dlg = figure('Name','Solver Settings', ...
    'NumberTitle','off','MenuBar','none','ToolBar','none', ...
    'Color',BG,'Resize','off','WindowStyle','modal', ...
    'Position',[(scr(3)-DW)/2  (scr(4)-DH)/2  DW  DH], ...
    'CloseRequestFcn',@onClose);

% ====================== Tab buttons ======================
tabNames = {'Solver','OPF','Frequency','Data Generation'};
nTabs    = numel(tabNames);
tabW     = 140;  tabH = 32;
hTabBtn  = gobjects(1, nTabs);
hTabPnl  = gobjects(1, nTabs);

for ti = 1:nTabs
    tx = 20 + (ti-1)*(tabW+4);
    hTabBtn(ti) = uicontrol(dlg,'Style','pushbutton', ...
        'String',tabNames{ti}, ...
        'Position',[tx  DH-50  tabW  tabH], ...
        'FontSize',10,'FontName','Segoe UI','FontWeight','bold', ...
        'BackgroundColor',BG2,'ForegroundColor',DIM, ...
        'Callback',@(s,e)showTab(ti));
    try set(hTabBtn(ti),'BorderWidth',0); catch, end

    hTabPnl(ti) = uipanel(dlg,'Units','pixels', ...
        'Position',[16  80  DW-32  DH-140], ...
        'BackgroundColor',BG2,'BorderType','line', ...
        'HighlightColor',[0.22 0.24 0.30], ...
        'Visible','off');
end

% ====================== Bottom bar ======================
% Warning label
uicontrol(dlg,'Style','text','String', ...
    [char(9888) '  Modifying parameters may cause solver instability.  For advanced users only.'], ...
    'Position',[20 52 DW-40 18], ...
    'FontSize',9,'FontName','Segoe UI','FontAngle','italic', ...
    'ForegroundColor',WARN,'BackgroundColor',BG, ...
    'HorizontalAlignment','left');

% Buttons
btnW = 100;  btnH = 32;  btnY = 14;
bx = DW - 4*(btnW+8) - 12;

uicontrol(dlg,'Style','pushbutton','String','Reset Default', ...
    'Position',[bx btnY btnW btnH], ...
    'FontSize',10,'FontName','Segoe UI', ...
    'BackgroundColor',[0.40 0.25 0.25],'ForegroundColor',[0.95 0.75 0.75], ...
    'Callback',@onReset);
bx = bx + btnW + 8;

uicontrol(dlg,'Style','pushbutton','String','Load...', ...
    'Position',[bx btnY btnW btnH], ...
    'FontSize',10,'FontName','Segoe UI', ...
    'BackgroundColor',CARD,'ForegroundColor',TXT, ...
    'Callback',@onLoad);
bx = bx + btnW + 8;

uicontrol(dlg,'Style','pushbutton','String','Save...', ...
    'Position',[bx btnY btnW btnH], ...
    'FontSize',10,'FontName','Segoe UI', ...
    'BackgroundColor',CARD,'ForegroundColor',TXT, ...
    'Callback',@onSave);
bx = bx + btnW + 8;

uicontrol(dlg,'Style','pushbutton','String','OK', ...
    'Position',[bx btnY btnW btnH], ...
    'FontSize',10,'FontName','Segoe UI','FontWeight','bold', ...
    'BackgroundColor',ACC,'ForegroundColor',[1 1 1], ...
    'Callback',@onOK);

% ====================== TAB 1: Solver ======================
p = hTabPnl(1);
row = DH - 140 - 20;  % top of content area
LX = 20;  LW = 200;  EX = 230;  EW = 100;  RH = 30;

row = row - RH;
mkLabel(p, 'Planning Time Step (min):', LX, row, LW);
H.TimeStep = mkEdit(p, num2str(cfg.TimeStep), EX, row, EW);

row = row - RH - 4;
mkLabel(p, 'Min Operation Time (min):', LX, row, LW);
H.MinOperationTime = mkEdit(p, num2str(cfg.MinOperationTime), EX, row, EW);

row = row - RH - 4;
mkLabel(p, 'Max Backtrack Layers:', LX, row, LW);
H.MaxBacktrack = mkEdit(p, num2str(cfg.MaxBacktrack), EX, row, EW);

row = row - RH - 4;
mkLabel(p, 'Max Steps (safety limit):', LX, row, LW);
H.MaxSteps = mkEdit(p, num2str(cfg.MaxSteps), EX, row, EW);

row = row - RH - 8;
H.UsePriority = uicontrol(p,'Style','checkbox', ...
    'String','  Use Priority field for target ordering', ...
    'Value', cfg.UsePriority, ...
    'Position',[LX row 350 RH], ...
    'FontSize',10,'FontName','Segoe UI', ...
    'ForegroundColor',TXT,'BackgroundColor',BG2, ...
    'Callback',@(~,~)markDirty());

% ====================== TAB 2: OPF ======================
p = hTabPnl(2);
row = DH - 140 - 20;

% --- Voltage ---
row = row - 6;
mkSection(p, 'Bus Voltage Limits', LX, row);
row = row - RH - 2;
mkLabel(p, 'Vmin (pu):', LX+10, row, 100);
H.Vmin = mkEdit(p, num2str(cfg.Vmin), LX+120, row, 70);
mkLabel(p, 'Vmax (pu):', LX+210, row, 100);
H.Vmax = mkEdit(p, num2str(cfg.Vmax), LX+320, row, 70);

row = row - RH - 2;
H.UsePerBusVlimit = uicontrol(p,'Style','checkbox', ...
    'String','  Use per-bus Vmin/Vmax from data (if available)', ...
    'Value', cfg.UsePerBusVlimit, ...
    'Position',[LX+10 row 400 RH], ...
    'FontSize',10,'FontName','Segoe UI', ...
    'ForegroundColor',TXT,'BackgroundColor',BG2, ...
    'Callback',@(~,~)markDirty());

% --- Q Model ---
row = row - RH - 10;
mkSection(p, 'Generator Reactive Power Model', LX, row);
row = row - RH - 2;
mkLabel(p, 'GenQModel:', LX+10, row, 100);
qmItems = {'0 - Fixed (from data)','1 - Ratio (default)', ...
            '2 - Circle (capability curve)','3 - Linear (approximation)'};
H.GenQModel = uicontrol(p,'Style','popupmenu', ...
    'String', qmItems, 'Value', cfg.GenQModel + 1, ...
    'Position',[LX+120 row+2 250 RH-2], ...
    'FontSize',10,'FontName','Segoe UI', ...
    'Callback',@onQModelChange);

% Model 1 params
row = row - RH - 4;
H.lblQU = mkLabel(p, 'Q Upper Ratio:', LX+30, row, 120);
H.GenQPratioUpper = mkEdit(p, num2str(cfg.GenQPratioUpper), LX+160, row, 70);
H.lblQL = mkLabel(p, 'Q Lower Ratio:', LX+250, row, 120);
H.GenQPratioLower = mkEdit(p, num2str(cfg.GenQPratioLower), LX+380, row, 70);

% Note about sign convention
row = row - 18;
H.lblQnote = uicontrol(p,'Style','text','String', ...
    'Note: Enter positive values. Internally applied as Qmin = -ratio * Pmax (negative).', ...
    'Position',[LX+30 row 430 16], ...
    'FontSize',8,'FontName','Segoe UI','FontAngle','italic', ...
    'ForegroundColor',DIM,'BackgroundColor',BG2, ...
    'HorizontalAlignment','left');

% Model 3 params
row = row - RH - 4;
H.lblLQR = mkLabel(p, 'Linear Qmax Ratio:', LX+30, row, 150);
H.LinearQmaxRatio = mkEdit(p, num2str(cfg.LinearQmaxRatio), LX+190, row, 70);
H.lblLQP = mkLabel(p, 'Q@Pmax Ratio:', LX+280, row, 120);
H.LinearQminAtPmax = mkEdit(p, num2str(cfg.LinearQminAtPmax), LX+410, row, 70);

% --- Cranking / DL cost ---
row = row - RH - 10;
mkSection(p, 'Other OPF Parameters', LX, row);
row = row - RH - 2;
mkLabel(p, 'Cranking Q/P Ratio:', LX+10, row, 160);
H.CrankQPratio = mkEdit(p, num2str(cfg.CrankQPratio), LX+180, row, 70);

row = row - RH - 4;
mkLabel(p, 'DL Cost Coefficient:', LX+10, row, 160);
H.DLcostCoeff = mkEdit(p, num2str(cfg.DLcostCoeff), LX+180, row, 70);

% Set initial enable state
onQModelChange();

% ====================== TAB 3: Frequency ======================
p = hTabPnl(3);
row = DH - 140 - 20;

row = row - 6;
mkSection(p, 'Frequency / RoCoF Constraint', LX, row);

row = row - RH - 6;
H.EnableFreqCheck = uicontrol(p,'Style','checkbox', ...
    'String','  Enable RoCoF check on every load pickup (default: off)', ...
    'Value', logical(cfg.EnableFreqCheck), ...
    'Position',[LX+10 row 480 RH], ...
    'FontSize',10,'FontName','Segoe UI', ...
    'ForegroundColor',TXT,'BackgroundColor',BG2, ...
    'Callback',@onFreqToggle);

row = row - RH - 6;
H.lblRoCoF = mkLabel(p, 'Max RoCoF (Hz/s):', LX+10, row, 220);
H.RoCoFmax = mkEdit(p, num2str(cfg.RoCoFmax), LX+240, row, 80);

row = row - RH - 2;
H.lblSysFreq = mkLabel(p, 'Nominal frequency (Hz):', LX+10, row, 220);
H.SysFreq = mkEdit(p, num2str(cfg.SysFreq), LX+240, row, 80);

row = row - RH - 2;
H.lblFreqMargin = mkLabel(p, 'Safety margin on pickup limit (0-1):', LX+10, row, 220);
H.FreqMargin = mkEdit(p, num2str(cfg.FreqMargin), LX+240, row, 80);

row = row - RH - 2;
H.lblDefH = mkLabel(p, 'Default inertia constant H (s):', LX+10, row, 220);
H.DefaultInertiaH = mkEdit(p, num2str(cfg.DefaultInertiaH), LX+240, row, 80);

row = row - RH - 60;
uicontrol(p,'Style','text','String', ...
    ['When enabled, a candidate pickup dP is rejected if' ...
     '  dP > margin x 2 x RoCoFmax x sum(H_i x S_i) / f0,' ...
     '  summed over the online units.  The inertia constant H of each unit' ...
     ' is read from column 13 of the generator file; a unit without a' ...
     ' valid value uses the default H above.  The check also limits each' ...
     ' reconnection step of a cold-started AIDC (LEG) load.'], ...
    'Position',[LX+10 row 540 76], ...
    'FontSize',9,'FontName','Segoe UI','FontAngle','italic', ...
    'ForegroundColor',DIM,'BackgroundColor',BG2, ...
    'HorizontalAlignment','left');

onFreqToggle();

% ====================== TAB 4: Data Generation ======================
p = hTabPnl(4);
row = DH - 140 - 20;

row = row - 6;
mkSection(p, 'Default Branch Switching Times', LX, row);

row = row - RH - 6;
mkLabel(p, 'Line Time Range (min):', LX+10, row, 200);
mkLabel(p, 'Min:', LX+220, row, 40);
H.LineTimeMin = mkEdit(p, num2str(cfg.LineTimeMin), LX+260, row, 60);
mkLabel(p, 'Max:', LX+340, row, 40);
H.LineTimeMax = mkEdit(p, num2str(cfg.LineTimeMax), LX+380, row, 60);

row = row - RH - 6;
mkLabel(p, 'Transformer Time Range (min):', LX+10, row, 200);
mkLabel(p, 'Min:', LX+220, row, 40);
H.TranTimeMin = mkEdit(p, num2str(cfg.TranTimeMin), LX+260, row, 60);
mkLabel(p, 'Max:', LX+340, row, 40);
H.TranTimeMax = mkEdit(p, num2str(cfg.TranTimeMax), LX+380, row, 60);

row = row - RH - 16;
uicontrol(p,'Style','text','String', ...
    ['These defaults are used as initial values in the Data Generator.' ...
     '  Individual branch times can still be edited in the Data Generator and Data Editor.'], ...
    'Position',[LX+10 row 500 38], ...
    'FontSize',9,'FontName','Segoe UI','FontAngle','italic', ...
    'ForegroundColor',DIM,'BackgroundColor',BG2, ...
    'HorizontalAlignment','left');

% ====================== Show first tab ======================
showTab(1);

% ====================== Wait ======================
cfgOut = cfgIn;   % default: no change
uiwait(dlg);

% ================================================================
%                        NESTED FUNCTIONS
% ================================================================

function showTab(idx)
    for k = 1:nTabs
        set(hTabPnl(k), 'Visible','off');
        set(hTabBtn(k), 'BackgroundColor',BG2,'ForegroundColor',DIM, ...
            'FontWeight','normal');
    end
    set(hTabPnl(idx), 'Visible','on');
    set(hTabBtn(idx), 'BackgroundColor',CARD,'ForegroundColor',ACC, ...
        'FontWeight','bold');
end

function markDirty()
    saved = false;
end

function onQModelChange(~,~)
    markDirty();
    qm = get(H.GenQModel,'Value') - 1;
    % Model 1 fields
    m1on = (qm == 1);
    enStr = onoff(m1on);
    set(H.GenQPratioUpper, 'Enable',enStr);
    set(H.GenQPratioLower, 'Enable',enStr);
    setLabelDim(H.lblQU, m1on);
    setLabelDim(H.lblQL, m1on);
    % Model 3 fields
    m3on = (qm == 3);
    enStr3 = onoff(m3on);
    set(H.LinearQmaxRatio,  'Enable',enStr3);
    set(H.LinearQminAtPmax, 'Enable',enStr3);
    setLabelDim(H.lblLQR, m3on);
    setLabelDim(H.lblLQP, m3on);
end

function onFreqToggle(~,~)
    markDirty();
    fon = logical(get(H.EnableFreqCheck,'Value'));
    enF = onoff(fon);
    set(H.RoCoFmax,        'Enable',enF);
    set(H.SysFreq,         'Enable',enF);
    set(H.FreqMargin,      'Enable',enF);
    set(H.DefaultInertiaH, 'Enable',enF);
    setLabelDim(H.lblRoCoF,      fon);
    setLabelDim(H.lblSysFreq,    fon);
    setLabelDim(H.lblFreqMargin, fon);
    setLabelDim(H.lblDefH,       fon);
end

function v = readPositive(h, oldVal, upperBound)
    % Read a strictly positive number from an edit field. An entry that is
    % not a finite positive number (or exceeds upperBound) is discarded:
    % the previous value is kept and written back into the field.
    v = str2double(get(h,'String'));
    if ~isfinite(v) || v <= 0 || v > upperBound
        v = oldVal;
        set(h,'String',num2str(oldVal));
    end
end

function s = onoff(b)
    if b, s = 'on'; else, s = 'off'; end
end

function setLabelDim(h, active)
    if active, set(h,'ForegroundColor',TXT);
    else,      set(h,'ForegroundColor',[0.35 0.37 0.42]); end
end

function collectFromUI()
    cfg.TimeStep         = str2double(get(H.TimeStep,'String'));
    cfg.MinOperationTime = str2double(get(H.MinOperationTime,'String'));
    cfg.MaxBacktrack     = round(str2double(get(H.MaxBacktrack,'String')));
    cfg.MaxSteps         = round(str2double(get(H.MaxSteps,'String')));
    cfg.UsePriority      = logical(get(H.UsePriority,'Value'));

    cfg.Vmin             = str2double(get(H.Vmin,'String'));
    cfg.Vmax             = str2double(get(H.Vmax,'String'));
    cfg.UsePerBusVlimit  = logical(get(H.UsePerBusVlimit,'Value'));
    cfg.GenQModel        = get(H.GenQModel,'Value') - 1;
    cfg.GenQPratioUpper  = str2double(get(H.GenQPratioUpper,'String'));
    cfg.GenQPratioLower  = str2double(get(H.GenQPratioLower,'String'));
    cfg.LinearQmaxRatio  = str2double(get(H.LinearQmaxRatio,'String'));
    cfg.LinearQminAtPmax = str2double(get(H.LinearQminAtPmax,'String'));
    cfg.CrankQPratio     = str2double(get(H.CrankQPratio,'String'));
    cfg.DLcostCoeff      = str2double(get(H.DLcostCoeff,'String'));

    cfg.EnableFreqCheck  = logical(get(H.EnableFreqCheck,'Value'));
    cfg.RoCoFmax         = readPositive(H.RoCoFmax,        cfg.RoCoFmax,        Inf);
    cfg.SysFreq          = readPositive(H.SysFreq,         cfg.SysFreq,         Inf);
    cfg.FreqMargin       = readPositive(H.FreqMargin,      cfg.FreqMargin,      1);
    cfg.DefaultInertiaH  = readPositive(H.DefaultInertiaH, cfg.DefaultInertiaH, Inf);

    cfg.LineTimeMin      = str2double(get(H.LineTimeMin,'String'));
    cfg.LineTimeMax      = str2double(get(H.LineTimeMax,'String'));
    cfg.TranTimeMin      = str2double(get(H.TranTimeMin,'String'));
    cfg.TranTimeMax      = str2double(get(H.TranTimeMax,'String'));
end

function pushToUI(c)
    set(H.TimeStep,         'String', num2str(c.TimeStep));
    set(H.MinOperationTime, 'String', num2str(c.MinOperationTime));
    set(H.MaxBacktrack,     'String', num2str(c.MaxBacktrack));
    set(H.MaxSteps,         'String', num2str(c.MaxSteps));
    set(H.UsePriority,      'Value',  c.UsePriority);

    set(H.Vmin,             'String', num2str(c.Vmin));
    set(H.Vmax,             'String', num2str(c.Vmax));
    set(H.UsePerBusVlimit,  'Value',  c.UsePerBusVlimit);
    set(H.GenQModel,        'Value',  c.GenQModel + 1);
    set(H.GenQPratioUpper,  'String', num2str(c.GenQPratioUpper));
    set(H.GenQPratioLower,  'String', num2str(c.GenQPratioLower));
    set(H.LinearQmaxRatio,  'String', num2str(c.LinearQmaxRatio));
    set(H.LinearQminAtPmax, 'String', num2str(c.LinearQminAtPmax));
    set(H.CrankQPratio,     'String', num2str(c.CrankQPratio));
    set(H.DLcostCoeff,      'String', num2str(c.DLcostCoeff));

    set(H.EnableFreqCheck,  'Value',  logical(c.EnableFreqCheck));
    set(H.RoCoFmax,         'String', num2str(c.RoCoFmax));
    set(H.SysFreq,          'String', num2str(c.SysFreq));
    set(H.FreqMargin,       'String', num2str(c.FreqMargin));
    set(H.DefaultInertiaH,  'String', num2str(c.DefaultInertiaH));

    set(H.LineTimeMin,      'String', num2str(c.LineTimeMin));
    set(H.LineTimeMax,      'String', num2str(c.LineTimeMax));
    set(H.TranTimeMin,      'String', num2str(c.TranTimeMin));
    set(H.TranTimeMax,      'String', num2str(c.TranTimeMax));

    onQModelChange();
    onFreqToggle();
end

function onReset(~,~)
    cfg = GRIM_Config();
    pushToUI(cfg);
    saved = false;
end

function onLoad(~,~)
    [fn, fp] = uigetfile(fullfile(cfgDir, '*.mat'), 'Load Configuration');
    if isequal(fn, 0); return; end
    tmp = load(fullfile(fp, fn));
    if isfield(tmp, 'grimConfig')
        cfg = tmp.grimConfig;
        % Fill missing fields from default
        def = GRIM_Config();
        fns = fieldnames(def);
        for fi = 1:length(fns)
            if ~isfield(cfg, fns{fi})
                cfg.(fns{fi}) = def.(fns{fi});
            end
        end
        pushToUI(cfg);
        saved = true;
    else
        errordlg('Selected file does not contain a valid GRIM configuration.', ...
            'Invalid Config File');
    end
end

function onSave(~,~)
    collectFromUI();
    % Prompt for filename
    prompt = {'Enter configuration file name (without .mat):'};
    dlgTitle = 'Save Configuration';
    defName = {sprintf('config_%s', datestr(now,'yyyymmdd'))};
    answer = inputdlg(prompt, dlgTitle, [1 50], defName);
    if isempty(answer); return; end
    fname = strtrim(answer{1});
    if isempty(fname); return; end
    % Sanitise
    fname = regexprep(fname, '[^\w\-]', '_');
    savePath = fullfile(cfgDir, [fname '.mat']);
    % Check overwrite
    if exist(savePath, 'file')
        ch = questdlg(sprintf('File "%s.mat" already exists. Overwrite?', fname), ...
            'Confirm Overwrite', 'Overwrite', 'Cancel', 'Cancel');
        if ~strcmp(ch, 'Overwrite'); return; end
    end
    grimConfig = cfg; %#ok<NASGU>
    save(savePath, 'grimConfig');
    saved = true;
    msgbox(sprintf('Configuration saved to:\n%s', savePath), 'Saved');
end

function onOK(~,~)
    collectFromUI();
    cfgOut = cfg;
    if ishandle(dlg); delete(dlg); end
end

function onClose(~,~)
    collectFromUI();
    % Check if different from input
    changed = false;
    fns = fieldnames(cfg);
    for fi = 1:length(fns)
        v1 = cfgIn.(fns{fi});
        v2 = cfg.(fns{fi});
        if isnumeric(v1) && isnumeric(v2)
            if v1 ~= v2; changed = true; break; end
        elseif islogical(v1) && islogical(v2)
            if v1 ~= v2; changed = true; break; end
        elseif ischar(v1) && ischar(v2)
            if ~strcmp(v1, v2); changed = true; break; end
        end
    end
    if changed && ~saved
        ch = questdlg('Settings have been modified. Save before closing?', ...
            'Unsaved Changes', 'Save...', 'Discard', 'Cancel', 'Save...');
        switch ch
            case 'Save...'
                onSave();
                cfgOut = cfg;
                if ishandle(dlg); delete(dlg); end
            case 'Discard'
                cfgOut = cfg;   % still apply changes to session
                if ishandle(dlg); delete(dlg); end
            case 'Cancel'
                return;
            otherwise
                return;
        end
    else
        cfgOut = cfg;
        if ishandle(dlg); delete(dlg); end
    end
end

% ====================== UI helpers ======================
function h = mkLabel(parent, str, x, y, w)
    h = uicontrol(parent,'Style','text','String',str, ...
        'Position',[x y w 22], ...
        'FontSize',10,'FontName','Segoe UI', ...
        'ForegroundColor',TXT,'BackgroundColor',BG2, ...
        'HorizontalAlignment','left');
end

function h = mkEdit(parent, str, x, y, w)
    h = uicontrol(parent,'Style','edit','String',str, ...
        'Position',[x y+2 w 24], ...
        'FontSize',10,'FontName','Segoe UI', ...
        'Callback',@(~,~)markDirty());
end

function mkSection(parent, str, x, y)
    uicontrol(parent,'Style','text','String',str, ...
        'Position',[x y 400 20], ...
        'FontSize',11,'FontName','Segoe UI','FontWeight','bold', ...
        'ForegroundColor',ACC,'BackgroundColor',BG2, ...
        'HorizontalAlignment','left');
end

end % GRIM_Settings
