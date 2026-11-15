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


function GRIM_PlotPower(Grid, systemName, showGen, showCL, showDL, showTotalGen, showTotalLoad, milestoneEnd)
%GRIM_PlotPower  Interactive power trajectory plot with control panel
%
%   GRIM_PlotPower(Grid, systemName)
%   GRIM_PlotPower(Grid, systemName, showGen, showCL, showDL,
%                  showTotalGen, showTotalLoad, milestoneEnd)
%
%   Opens an interactive figure with checkboxes (Gen, CL, DL, ΣGen, ΣLoad)
%   and milestone radio buttons (M1, M2, M3).  Click [Refresh] to update.
%   Click [Save PNG] to export current view.
%
%   Sign convention:  generation positive,  load negative.

if nargin < 2, systemName = 'System'; end

% Read defaults from Grid.Config (if available), then override with params
hasConfig = isfield(Grid, 'Config');
if nargin < 3 || isempty(showGen)
    if hasConfig; showGen = Grid.Config.PlotShowGen; else; showGen = true; end
end
if nargin < 4 || isempty(showCL)
    if hasConfig; showCL = Grid.Config.PlotShowCL; else; showCL = true; end
end
if nargin < 5 || isempty(showDL)
    if hasConfig; showDL = Grid.Config.PlotShowDL; else; showDL = true; end
end
if nargin < 6 || isempty(showTotalGen)
    if hasConfig; showTotalGen = Grid.Config.PlotShowTotalGen; else; showTotalGen = true; end
end
if nargin < 7 || isempty(showTotalLoad)
    if hasConfig; showTotalLoad = Grid.Config.PlotShowTotalLoad; else; showTotalLoad = true; end
end
if nargin < 8 || isempty(milestoneEnd)
    if hasConfig; milestoneEnd = Grid.Config.PlotMilestone; else; milestoneEnd = 1; end
end

%% =================== 0. Pre-extend Grid to M3 ===================
% Save original Grid's last step time before extension
origLastStep = Grid.step;
fnOrig = sprintf('Step_%d', origLastStep);
if isfield(Grid.Time, fnOrig)
    tOrigEnd = Grid.Time.(fnOrig);
else
    tOrigEnd = 0;
end

% Extend once so all milestone data is available for any view.
GridM3 = Grid;
if exist('GRIM_ExtendToMilestone', 'file')
    try GridM3 = GRIM_ExtendToMilestone(Grid, 3); catch; end
end

%% =================== 1. Extract step times ===================
S = GridM3.step;
stepTime = zeros(1, S+1);
for s = 0:S
    fn = sprintf('Step_%d', s);
    if isfield(GridM3.Time, fn)
        stepTime(s+1) = GridM3.Time.(fn);
    elseif s > 0
        stepTime(s+1) = stepTime(s);
    end
end

%% =================== 2. Extract per-step raw data ===================
nGen = length(GridM3.Generator.ID);
nCL  = length(GridM3.Load.CriticalLoad.ID);
nDL  = length(GridM3.Load.DispatchableLoad.ID);

genP  = zeros(nGen, S+1);
genOn = zeros(nGen, S+1);
clOn  = zeros(nCL,  S+1);
dlP   = zeros(nDL,  S+1);
dlOn  = zeros(nDL,  S+1);

for s = 0:S
    v = GetStepValue(GridM3, 'Grid.Generator.P_Out', s);
    if ~isempty(v); genP(:, s+1) = v(:); end
    v = GetStepValue(GridM3, 'Grid.Generator.IsOn', s);
    if ~isempty(v); genOn(:, s+1) = v(:); end
    v = GetStepValue(GridM3, 'Grid.Load.CriticalLoad.IsOn', s);
    if ~isempty(v); clOn(:, s+1) = v(:); end
    v = GetStepValue(GridM3, 'Grid.Load.DispatchableLoad.P_Out', s);
    if ~isempty(v); dlP(:, s+1) = v(:); end
    v = GetStepValue(GridM3, 'Grid.Load.DispatchableLoad.IsOn', s);
    if ~isempty(v); dlOn(:, s+1) = v(:); end
end

%% =================== 3. Generator parameters ===================
genSR    = double(GridM3.Generator.StartRequirement(:));
genStT   = double(GridM3.Generator.StartTime(:));
genCkT   = double(GridM3.Generator.TimeToCrank(:));
genCkEnd = genStT + genCkT;

if isfield(GridM3.Generator, 'BlackStartFlag')
    genIsBS = (GridM3.Generator.BlackStartFlag(:) == 1);
else
    genIsBS = (genSR == 0) & (genCkT == 0);
end

genEverOn = any(genOn > 0, 2);

%% =================== 4. Compute milestone times ===================
maxStartTime  = 0;
maxCrankDone  = 0;
maxMinOutTime = 0;

for gi = 1:nGen
    if genIsBS(gi); continue; end
    st = genStT(gi);
    if st <= 0; continue; end
    crankDone = genCkEnd(gi);
    cap       = GridM3.Generator.Capacity(gi);
    rp        = GridM3.Generator.RampingRate(gi);
    amin      = GridM3.Generator.MinOutputRate(gi);
    sr        = genSR(gi);
    pMinOut   = cap * amin;
    rampTime  = (pMinOut + sr) / (rp / 60);
    minOutTime = crankDone + rampTime;

    maxStartTime  = max(maxStartTime, st);
    maxCrankDone  = max(maxCrankDone, crankDone);
    maxMinOutTime = max(maxMinOutTime, minOutTime);
end

tM1 = maxStartTime;
% M1 also requires all CLs connected — find last CL connection time
for ci = 1:nCL
    for s = 1:S
        if clOn(ci, s+1)
            tM1 = max(tM1, stepTime(s+1));
            break;  % first step this CL is on
        end
    end
end
tM2 = maxCrankDone;
tM3 = maxMinOutTime;

% Check milestone monotonicity; fall back to M1 if not satisfied
msMonotonic = (tM1 < tM2 - 1e-9) && (tM2 < tM3 - 1e-9);
if milestoneEnd > 1 && ~msMonotonic
    fprintf('[PlotPower] M1=%.1f M2=%.1f M3=%.1f — not monotonic. Forcing M1 view.\n', tM1, tM2, tM3);
    milestoneEnd = 1;
end

%% =================== 5. Build timelines ===================
% --- Individual gen timelines ---
genTimelines = cell(nGen, 1);
for gi = 1:nGen
    if ~genEverOn(gi)
        genTimelines{gi} = zeros(0, 2);
        continue;
    end
    tl = zeros(0, 2);
    if genIsBS(gi)
        for s = 0:S
            if genOn(gi, s+1)
                tl(end+1, :) = [stepTime(s+1), genP(gi, s+1)]; %#ok<AGROW>
            end
        end
    else
        st = genStT(gi);
        ckEnd = genCkEnd(gi);
        sr = genSR(gi);
        for s = 0:S
            if ~genOn(gi, s+1); continue; end
            t = stepTime(s+1);
            p = genP(gi, s+1);
            if t <= ckEnd + 1e-9
                tl(end+1, :) = [t, -sr]; %#ok<AGROW>
            else
                if isempty(tl) || tl(end, 1) < ckEnd - 1e-9
                    if ckEnd > st + 1e-9
                        tl(end+1, :) = [ckEnd, -sr]; %#ok<AGROW>
                    end
                end
                tl(end+1, :) = [t, p]; %#ok<AGROW>
            end
        end
    end
    if size(tl, 1) > 1
        [~, si] = sort(tl(:,1));
        tl = tl(si, :);
    end
    genTimelines{gi} = tl;
end

% --- Individual CL timelines ---
clTimelines = cell(nCL, 1);
for ci = 1:nCL
    tl = zeros(0, 2);
    p = GridM3.Load.CriticalLoad.P(ci);
    for s = 0:S
        if clOn(ci, s+1)
            tl(end+1, :) = [stepTime(s+1), -p]; %#ok<AGROW>
        end
    end
    clTimelines{ci} = tl;
end

% --- Individual DL timelines ---
dlTimelines = cell(nDL, 1);
for di = 1:nDL
    tl = zeros(0, 2);
    for s = 0:S
        if dlOn(di, s+1)
            tl(end+1, :) = [stepTime(s+1), -dlP(di, s+1)]; %#ok<AGROW>
        end
    end
    dlTimelines{di} = tl;
end

% --- Total Gen curve with jump at cranking steps ---
%   At a cranking step (new gen joins), two points:
%     t_s: sum of existing gens only (before new gen joins)
%     t_s: sum including new cranking gen (drops by SR)
%   At other steps: one point with sum of all online gens.
tgT = [];  tgP = [];
for s = 0:S
    t = stepTime(s+1);
    % Identify newly joining gens at this step
    newGenSR = 0;
    if s > 0
        for gi = 1:nGen
            if genOn(gi, s+1) && ~genOn(gi, s) && genP(gi, s+1) < -1e-9
                newGenSR = newGenSR + genP(gi, s+1);  % negative value
            end
        end
    end
    % Total of ALL online gens at this step
    totalAll = 0;
    for gi = 1:nGen
        if genOn(gi, s+1)
            totalAll = totalAll + genP(gi, s+1);
        end
    end
    if abs(newGenSR) > 1e-9
        % Cranking step: insert before-point (without new gens) then after-point
        totalBefore = totalAll - newGenSR;  % subtract negative = add SR
        tgT(end+1) = t;  tgP(end+1) = totalBefore;  %#ok<AGROW>
        tgT(end+1) = t;  tgP(end+1) = totalAll;      %#ok<AGROW>
    else
        tgT(end+1) = t;  tgP(end+1) = totalAll;      %#ok<AGROW>
    end
end

% --- Total Load curve with jump at CL/DL connection steps ---
%   At a connection step (new CL or DL joins), two points:
%     t_s: load sum before new CL/DL (existing loads only)
%     t_s: load sum after new CL/DL joins
%   At other steps: one point.
tlT = [];  tlP = [];
for s = 0:S
    t = stepTime(s+1);
    % Compute load sum at this step
    loadSum = 0;
    for ci = 1:nCL
        if clOn(ci, s+1)
            loadSum = loadSum + GridM3.Load.CriticalLoad.P(ci);
        end
    end
    for di = 1:nDL
        if dlOn(di, s+1)
            loadSum = loadSum + dlP(di, s+1);
        end
    end
    % Identify newly joining CLs/DLs
    newLoad = 0;
    if s > 0
        for ci = 1:nCL
            if clOn(ci, s+1) && ~clOn(ci, s)
                newLoad = newLoad + GridM3.Load.CriticalLoad.P(ci);
            end
        end
        for di = 1:nDL
            if dlOn(di, s+1) && ~dlOn(di, s)
                newLoad = newLoad + dlP(di, s+1);
            end
        end
    end
    if abs(newLoad) > 1e-9
        % Connection step: before-point (without new loads) then after-point
        loadBefore = loadSum - newLoad;
        tlT(end+1) = t;  tlP(end+1) = -loadBefore;  %#ok<AGROW>
        tlT(end+1) = t;  tlP(end+1) = -loadSum;      %#ok<AGROW>
    else
        tlT(end+1) = t;  tlP(end+1) = -loadSum;      %#ok<AGROW>
    end
end

%% =================== 6. Colours ===================
nPlotGen = sum(genEverOn);
nPlotCL  = sum(any(clOn > 0, 2));
nPlotDL  = sum(any(dlOn > 0, 2));
nTotal   = nPlotGen + nPlotCL + nPlotDL;

if nTotal <= 16
    baseColors = [
        0.00  0.45  0.74;  0.47  0.67  0.19;  0.93  0.69  0.13
        0.49  0.18  0.56;  0.30  0.75  0.93;  0.64  0.08  0.18
        0.85  0.33  0.10;  0.00  0.60  0.60;  0.80  0.40  0.70
        0.40  0.40  0.40;  0.20  0.60  0.20;  0.60  0.60  0.00
        0.10  0.30  0.70;  0.70  0.20  0.50;  0.50  0.70  0.30
        0.30  0.30  0.60 ];
    nBase = size(baseColors, 1);
    allColors = baseColors(mod((0:nTotal-1), nBase) + 1, :);
else
    allColors = hsv(nTotal) * 0.85;
end

%% =================== 7. Pack data for reuse ===================
D.systemName  = systemName;
D.S           = S;
D.stepTime    = stepTime;
D.nGen        = nGen;
D.nCL         = nCL;
D.nDL         = nDL;
D.genOn       = genOn;
D.clOn        = clOn;
D.dlOn        = dlOn;
D.genEverOn   = genEverOn;
D.genIsBS     = genIsBS;
D.genTimelines = genTimelines;
D.clTimelines  = clTimelines;
D.dlTimelines  = dlTimelines;
D.tgT = tgT; D.tgP = tgP;
D.tlT = tlT; D.tlP = tlP;
D.tM1 = tM1; D.tM2 = tM2; D.tM3 = tM3;
D.msMonotonic = msMonotonic;
D.tOrigEnd = tOrigEnd;
D.nPlotGen = nPlotGen;
D.nPlotCL  = nPlotCL;
D.nPlotDL  = nPlotDL;
D.allColors = allColors;
D.Grid      = GridM3;

%% =================== 8. Create figure with control panel ===================
fig = figure('Name', ['GRIM Power Trajectory - ' systemName], ...
             'NumberTitle', 'off', ...
             'Position', [80, 80, 1150, 720], ...
             'Color', 'w');

panelH = 40;  % control panel height

% --- Control panel (uipanel at top) ---
pnl = uipanel(fig, 'Units', 'pixels', 'Position', [0, 680, 1150, panelH], ...
    'BackgroundColor', [0.94 0.94 0.96], 'BorderType', 'line', ...
    'HighlightColor', [0.7 0.7 0.7]);

% Checkboxes
cbStyle = {'Style','checkbox','Parent',pnl,'BackgroundColor',[0.94 0.94 0.96],...
           'FontSize',10,'FontWeight','bold'};
ui.cbGen  = uicontrol(cbStyle{:}, 'String','Gen',   'Value',showGen,       'Position',[10  8 60 22]);
ui.cbCL   = uicontrol(cbStyle{:}, 'String','CL',    'Value',showCL,        'Position',[75  8 50 22]);
ui.cbDL   = uicontrol(cbStyle{:}, 'String','DL',    'Value',showDL,        'Position',[130 8 50 22]);
ui.cbTGen = uicontrol(cbStyle{:}, 'String',char([931 ' Gen']),'Value',showTotalGen, 'Position',[190 8 70 22]);
ui.cbTLd  = uicontrol(cbStyle{:}, 'String',char([931 ' Load']),'Value',showTotalLoad,'Position',[265 8 75 22]);

% Separator
uicontrol('Style','text','Parent',pnl,'String','|','FontSize',12,...
    'Position',[348 6 10 24],'BackgroundColor',[0.94 0.94 0.96],...
    'ForegroundColor',[0.7 0.7 0.7]);

% Milestone radio buttons (using togglebutton group)
uicontrol('Style','text','Parent',pnl,'String','End:','FontSize',10,...
    'FontWeight','bold','Position',[365 8 32 20],'BackgroundColor',[0.94 0.94 0.96]);

rbStyle = {'Style','radiobutton','Parent',pnl,'BackgroundColor',[0.94 0.94 0.96],...
           'FontSize',10,'FontWeight','bold'};
ui.rbM1 = uicontrol(rbStyle{:}, 'String','M1', 'Value',(milestoneEnd==1), 'Position',[400 8 42 22], ...
    'Callback', @(~,~) setRadio(1));
ui.rbM2 = uicontrol(rbStyle{:}, 'String','M2', 'Value',(milestoneEnd==2), 'Position',[445 8 42 22], ...
    'Callback', @(~,~) setRadio(2));
ui.rbM3 = uicontrol(rbStyle{:}, 'String','M3', 'Value',(milestoneEnd==3), 'Position',[490 8 42 22], ...
    'Callback', @(~,~) setRadio(3));

% Gray out M2/M3 if milestones are not monotonic
if ~msMonotonic
    set(ui.rbM2, 'ForegroundColor', [0.6 0.6 0.6]);
    set(ui.rbM3, 'ForegroundColor', [0.6 0.6 0.6]);
end

% Separator
uicontrol('Style','text','Parent',pnl,'String','|','FontSize',12,...
    'Position',[538 6 10 24],'BackgroundColor',[0.94 0.94 0.96],...
    'ForegroundColor',[0.7 0.7 0.7]);

% Refresh button
uicontrol('Style','pushbutton','Parent',pnl,...
    'String','Refresh','FontSize',10,'FontWeight','bold',...
    'Position',[555 6 75 26],...
    'BackgroundColor',[0.30 0.60 0.90],'ForegroundColor','w',...
    'Callback', @(~,~) drawPlot());

% Save button
uicontrol('Style','pushbutton','Parent',pnl,...
    'String','Save PNG','FontSize',10,'FontWeight','bold',...
    'Position',[640 6 75 26],...
    'BackgroundColor',[0.45 0.45 0.50],'ForegroundColor','w',...
    'Callback', @(~,~) savePlot());

% --- Axes (below panel) ---
ax = axes(fig, 'Units', 'normalized', 'Position', [0.08, 0.09, 0.87, 0.80]);

% Make panel resize-aware
set(fig, 'SizeChangedFcn', @(~,~) resizeUI());

%% =================== 9. Initial draw ===================
drawPlot();

%% =================== Nested functions ===================

    function setRadio(sel)
        if sel > 1 && ~(D.tM1 < D.tM2 - 1e-9 && D.tM2 < D.tM3 - 1e-9)
            msg = {sprintf('M1 = %.1f min  (All gen cranking & CL connected)', D.tM1), ...
                   sprintf('M2 = %.1f min  (All gen finished cranking)', D.tM2), ...
                   sprintf('M3 = %.1f min  (All gen at minimum output)', D.tM3), ...
                   '', ...
                   'Condition M1 < M2 < M3 is not satisfied.', ...
                   'Only M1 view is available.'};
            msgbox(msg, 'Milestone Info', 'warn');
            sel = 1;
        end
        set(ui.rbM1, 'Value', sel==1);
        set(ui.rbM2, 'Value', sel==2);
        set(ui.rbM3, 'Value', sel==3);
    end

    function resizeUI()
        fp = get(fig, 'Position');
        set(pnl, 'Position', [0, fp(4)-panelH, fp(3), panelH]);
        % Don't force axes position here — let legend auto-adjust
    end

    function drawPlot()
        % Read current UI state
        sGen   = get(ui.cbGen,  'Value');
        sCL    = get(ui.cbCL,   'Value');
        sDL    = get(ui.cbDL,   'Value');
        sTGen  = get(ui.cbTGen, 'Value');
        sTLd   = get(ui.cbTLd,  'Value');
        if     get(ui.rbM3, 'Value'); msEnd = 3;
        elseif get(ui.rbM2, 'Value'); msEnd = 2;
        else;                         msEnd = 1;
        end

        % Determine x-axis end
        switch msEnd
            case 1,  tEnd = D.tM1;
            case 2,  tEnd = D.tM2;
            case 3,  tEnd = D.tM3;
        end
        % Ensure at least covers the original (non-extended) steps
        tEnd = max(tEnd, D.tOrigEnd);
        if tEnd < 1; tEnd = 1; end

        % Clear and draw
        % Clear axes thoroughly (removes all children + resets color state)
        cla(ax, 'reset');
        hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
        set(ax, 'Color', 'w');
        legendH = [];  legendL = {};
        colorIdx = 0;

        % Step boundary legend entry
        hStep = plot(ax, NaN, NaN, ':', 'Color', [0.82 0.82 0.82], 'LineWidth', 0.5);
        legendH(end+1) = hStep; legendL{end+1} = 'Step boundary';

        % --- Individual generators ---
        if sGen
            for gi = 1:D.nGen
                if ~D.genEverOn(gi); continue; end
                colorIdx = colorIdx + 1;
                tl = D.genTimelines{gi};
                if isempty(tl); continue; end
                mask = tl(:,1) <= tEnd + 1e-9;
                tl = tl(mask, :);
                if isempty(tl); continue; end
                c = D.allColors(colorIdx, :);
                h = plot(ax, tl(:,1), tl(:,2), '-o', 'Color', c, ...
                         'LineWidth', 1.3, 'MarkerSize', 4, 'MarkerFaceColor', c);
                legendH(end+1) = h; %#ok<AGROW>
                gname = strtrim(D.Grid.Generator.Name{gi});
                legendL{end+1} = sprintf('%s @Bus %d', gname, ...
                    double(D.Grid.Generator.BusID(gi))); %#ok<AGROW>
            end
        else
            colorIdx = colorIdx + D.nPlotGen;
        end

        % --- Individual critical loads ---
        if sCL
            for ci = 1:D.nCL
                if ~any(D.clOn(ci,:)); continue; end
                colorIdx = colorIdx + 1;
                tl = D.clTimelines{ci};
                if isempty(tl); continue; end
                mask = tl(:,1) <= tEnd + 1e-9;
                tl = tl(mask, :);
                if isempty(tl); continue; end
                c = D.allColors(colorIdx, :);
                h = plot(ax, tl(:,1), tl(:,2), '--^', 'Color', c, ...
                         'LineWidth', 1.3, 'MarkerSize', 4, 'MarkerFaceColor', c);
                legendH(end+1) = h; %#ok<AGROW>
                clname = strtrim(D.Grid.Load.CriticalLoad.Name{ci});
                legendL{end+1} = sprintf('%s @Bus %d', clname, ...
                    double(D.Grid.Load.CriticalLoad.BusID(ci))); %#ok<AGROW>
            end
        else
            colorIdx = colorIdx + D.nPlotCL;
        end

        % --- Individual dispatchable loads ---
        if sDL
            for di = 1:D.nDL
                if ~any(D.dlOn(di,:)); continue; end
                colorIdx = colorIdx + 1;
                tl = D.dlTimelines{di};
                if isempty(tl); continue; end
                mask = tl(:,1) <= tEnd + 1e-9;
                tl = tl(mask, :);
                if isempty(tl); continue; end
                c = D.allColors(colorIdx, :);
                h = plot(ax, tl(:,1), tl(:,2), '-.s', 'Color', c, ...
                         'LineWidth', 1.3, 'MarkerSize', 4, 'MarkerFaceColor', c);
                legendH(end+1) = h; %#ok<AGROW>
                dlname = strtrim(D.Grid.Load.DispatchableLoad.Name{di});
                legendL{end+1} = sprintf('%s @Bus %d', dlname, ...
                    double(D.Grid.Load.DispatchableLoad.BusID(di))); %#ok<AGROW>
            end
        end

        % --- Total Generation curve ---
        if sTGen && ~isempty(D.tgT)
            mask = D.tgT <= tEnd + 1e-9;
            tgTv = D.tgT(mask);  tgPv = D.tgP(mask);
            hTG = plot(ax, tgTv, tgPv, '-', 'Color', [0.90 0.00 0.00], 'LineWidth', 2.5);
            [uT, ~, ic] = unique(tgTv);
            uP = zeros(size(uT));
            for k = 1:length(uT)
                idx = find(ic == k);
                uP(k) = tgPv(idx(end));
            end
            plot(ax, uT, uP, 's', 'Color', [0.90 0.00 0.00], 'MarkerSize', 5, ...
                 'MarkerFaceColor', [0.90 0.00 0.00], 'HandleVisibility', 'off');
            legendH(end+1) = hTG; legendL{end+1} = 'Total Gen';
        end

        % --- Total Load curve ---
        if sTLd && ~isempty(D.tlT)
            mask = D.tlT <= tEnd + 1e-9;
            tlTv = D.tlT(mask);  tlPv = D.tlP(mask);
            hTL = plot(ax, tlTv, tlPv, '-', 'Color', [0.00 0.00 0.80], 'LineWidth', 2.5);
            [uT, ~, ic] = unique(tlTv);
            uP = zeros(size(uT));
            for k = 1:length(uT)
                idx = find(ic == k);
                uP(k) = tlPv(idx(end));
            end
            plot(ax, uT, uP, 'v', 'Color', [0.00 0.00 0.80], 'MarkerSize', 5, ...
                 'MarkerFaceColor', [0.00 0.00 0.80], 'HandleVisibility', 'off');
            legendH(end+1) = hTL; legendL{end+1} = 'Total Load';
        end

        % --- Zero line ---
        xlims = [0, tEnd * 1.02];
        plot(ax, xlims, [0 0], '-', 'Color', [0.4 0.4 0.4], 'LineWidth', 0.6, ...
             'HandleVisibility', 'off');
        set(ax, 'XLim', xlims);

        % --- Step boundary vertical lines ---
        ylims = get(ax, 'YLim');
        for s = 0:D.S
            if D.stepTime(s+1) > tEnd * 1.02; continue; end
            plot(ax, [D.stepTime(s+1) D.stepTime(s+1)], ylims, ':', ...
                 'Color', [0.82 0.82 0.82], 'LineWidth', 0.5, ...
                 'HandleVisibility', 'off');
        end
        for s = 0:D.S
            if D.stepTime(s+1) > tEnd * 1.02; continue; end
            text(ax, D.stepTime(s+1), ylims(2) - 0.03*(ylims(2)-ylims(1)), ...
                 sprintf('S%d', s), 'HorizontalAlignment', 'center', ...
                 'FontSize', 7, 'Color', [0.55 0.55 0.55]);
        end

        % --- Milestone vertical lines (only if M2 or M3 selected) ---
        if msEnd > 1
            msGrey   = [0.45 0.45 0.45];
            msNames  = {'M1', 'M2', 'M3'};
            msLong   = {'All Started', 'All Cranked', 'Min Output'};
            msTimes  = [D.tM1, D.tM2, D.tM3];
            for m = 1:3
                tm = msTimes(m);
                if tm < 1e-6 || tm > tEnd * 1.02; continue; end
                hM = plot(ax, [tm tm], ylims, '--', 'Color', msGrey, 'LineWidth', 1.2);
                legendH(end+1) = hM; %#ok<AGROW>
                legendL{end+1} = sprintf('%s: %s (%.1f)', msNames{m}, msLong{m}, tm); %#ok<AGROW>
                text(ax, tm, ylims(1) + 0.05*(ylims(2)-ylims(1)), ...
                     msNames{m}, 'HorizontalAlignment', 'center', ...
                     'FontSize', 9, 'Color', msGrey, 'FontWeight', 'bold');
            end
        end

        % --- Extrapolation annotation text ---
        if msEnd > 1 && D.tM1 > 1e-6
            yL = get(ax, 'YLim');
            hShade = fill(ax, [D.tM1 tEnd*1.02 tEnd*1.02 D.tM1], ...
                         [yL(1) yL(1) yL(2) yL(2)], ...
                         [0.95 0.95 0.90], 'FaceAlpha', 0.3, ...
                         'EdgeColor', 'none', 'HandleVisibility', 'off');
            uistack(hShade, 'bottom');
            tMid = (D.tM1 + tEnd) / 2;
            text(ax, tMid, yL(2) - 0.08*(yL(2)-yL(1)), ...
                 'Dispatch-only OPF (no new targets)', ...
                 'HorizontalAlignment', 'center', 'FontSize', 8, ...
                 'Color', [0.5 0.4 0.1], 'FontAngle', 'italic');
        end

        hold(ax, 'off');

        % --- Labels, legend, title ---
        xlabel(ax, 'Time (min)', 'FontSize', 13, 'FontWeight', 'bold');
        ylabel(ax, 'Active Power (pu)', 'FontSize', 13, 'FontWeight', 'bold');

        msTag = sprintf('M%d', msEnd);
        title(ax, sprintf('GRIM Power Trajectory  -  %s  [to %s]', D.systemName, msTag), ...
              'FontSize', 14, 'FontWeight', 'bold');

        nLeg = length(legendH);
        if nLeg > 0
            fs = 9;
            if nLeg > 12; fs = 7; elseif nLeg > 8; fs = 8; end
            legend(ax, legendH, legendL, 'Location', 'best', ...
                   'FontSize', fs, 'Box', 'on');
        end

        set(ax, 'FontSize', 11, 'XMinorTick', 'on', 'YMinorTick', 'on', ...
                'Layer', 'top');
    end

    function savePlot()
        if     get(ui.rbM3, 'Value'); msEnd = 3;
        elseif get(ui.rbM2, 'Value'); msEnd = 2;
        else;                         msEnd = 1;
        end
        msTag = sprintf('M%d', msEnd);

        grimRoot = fileparts(which('GRIM_Run'));
        if isempty(grimRoot); grimRoot = pwd; end
        outDir = fullfile(grimRoot, 'Monitoring');
        if ~exist(outDir, 'dir'); mkdir(outDir); end

        pngFile = fullfile(outDir, sprintf('GRIM_PowerTrajectory_%s_%s.png', D.systemName, msTag));
        figFile = fullfile(outDir, sprintf('GRIM_PowerTrajectory_%s_%s.fig', D.systemName, msTag));

        saved = {};
        % PNG: try exportgraphics (R2020a+), fall back to print
        try
            exportgraphics(ax, pngFile, 'Resolution', 200);
            saved{end+1} = pngFile;
        catch
            try
                print(fig, pngFile, '-dpng', '-r200');
                saved{end+1} = pngFile;
            catch e2
                fprintf('[SavePNG] Failed: %s\n', e2.message);
            end
        end
        try
            savefig(fig, figFile);
            saved{end+1} = figFile;
        catch; end

        if ~isempty(saved)
            msg = ['Files saved to Monitoring/:' newline newline];
            for k = 1:length(saved)
                [~, fn, ext] = fileparts(saved{k});
                msg = [msg '  ' fn ext newline]; %#ok<AGROW>
            end
            msgbox(msg, 'Save Complete', 'help');
        else
            msgbox('Failed to save files.', 'Save Error', 'error');
        end
    end

end  % end of GRIM_PlotPower
