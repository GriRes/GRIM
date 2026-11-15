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


function GRIM_StepViewer(Grid)
% GRIM_StepViewer  Interactive step-by-step restoration visualization
%
%   GRIM_StepViewer(Grid)       Visualize from Grid workspace variable
%   GRIM_StepViewer('Grid12')   Load from Monitoring/GRIM_results_Grid12.mat
%   GRIM_StepViewer             Auto-detect most recent results file
%
%   Navigation:
%     [< Prev]  [Next >]  buttons, or Left/Right arrow keys
%
%   Displays at each step:
%     - Color-coded topology diagram (buses, lines, transformers, generators, loads)
%     - Generator status table (output, cranking/ramping status)
%     - Bus voltage bar chart
%     - System summary (total generation, load, loss, component counts)
%     - Branch power flow indicators on the topology
%
%   Color scheme:
%     Yellow  = Black-start bus/generator
%     Green   = Newly energized this step
%     Blue    = Previously energized
%     Gray    = De-energized / offline
%     Red/Orange = Cranking generator (absorbing power)
%     Cyan    = Ramping generator (producing power)
%     Magenta = Critical load
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later

%% ===== Input handling =====
if nargin == 0
    % Auto-detect: look for most recent GRIM_results_*.mat
    candidates = [dir('Monitoring/GRIM_results_*.mat'); ...
                  dir('GRIM_results_*.mat')];
    if isempty(candidates)
        error('No GRIM results file found. Run GRIM_Run first, or provide Grid struct.');
    end
    [~, idx] = max([candidates.datenum]);
    fpath = fullfile(candidates(idx).folder, candidates(idx).name);
    fprintf('Loading: %s\n', fpath);
    tmp = load(fpath);
    Grid = tmp.Grid;
elseif ischar(Grid) || isstring(Grid)
    sysName = char(Grid);
    fpath = fullfile('Monitoring', ['GRIM_results_' sysName '.mat']);
    if ~exist(fpath, 'file')
        fpath = ['GRIM_results_' sysName '.mat'];
    end
    if ~exist(fpath, 'file')
        error('Cannot find results file: %s', fpath);
    end
    fprintf('Loading: %s\n', fpath);
    tmp = load(fpath);
    Grid = tmp.Grid;
end

%% ===== Extract system data =====
nSteps   = Grid.step;
nBus     = numel(Grid.Bus.ID);
nLine    = numel(Grid.Line.ID);
nTran    = numel(Grid.Transformer.ID);
nGen     = numel(Grid.Generator.ID);
nCL      = numel(Grid.Load.CriticalLoad.ID);
nDL      = numel(Grid.Load.DispatchableLoad.ID);

% Extract step-indexed data into arrays
stepTime  = zeros(1, nSteps+1);
busOn     = zeros(nBus, nSteps+1);
lineOn    = zeros(nLine, nSteps+1);
tranOn    = zeros(nTran, nSteps+1);
genOn     = zeros(nGen, nSteps+1);
genP      = zeros(nGen, nSteps+1);
clOn      = zeros(nCL, nSteps+1);

for s = 0:nSteps
    fn = sprintf('Step_%d', s);
    stepTime(s+1) = Grid.Time.(fn);
    busOn(:,s+1)  = Grid.Bus.IsOn.(fn);
    lineOn(:,s+1) = Grid.Line.IsOn.(fn);
    genOn(:,s+1)  = Grid.Generator.IsOn.(fn);
    genP(:,s+1)   = Grid.Generator.P_Out.(fn);
    clOn(:,s+1)   = Grid.Load.CriticalLoad.IsOn.(fn);
    if nTran > 0
        tranOn(:,s+1) = Grid.Transformer.IsOn.(fn);
    end
end

% OPF monitor data (bus voltages per OPF call)
hasMonitor = isfield(Grid, 'OPF_Monitor') && ~isempty(Grid.OPF_Monitor);

% Generator info
genBus   = Grid.Generator.BusID;
genCap   = Grid.Generator.Capacity;
genBS    = Grid.Generator.BlackStartFlag;
genSR    = Grid.Generator.StartRequirement;
genCrank = double(Grid.Generator.TimeToCrank);
genStart = Grid.Generator.StartTime;
genName  = Grid.Generator.Name;

% Line info
lineI = Grid.Line.I;
lineJ = Grid.Line.J;

% Transformer info
tranI = Grid.Transformer.I;
tranJ = Grid.Transformer.J;

% Load info
clBus  = Grid.Load.CriticalLoad.BusID;
clP    = Grid.Load.CriticalLoad.P;
clName = Grid.Load.CriticalLoad.Name;
dlBus  = Grid.Load.DispatchableLoad.BusID;
dlP    = Grid.Load.DispatchableLoad.P;
dlName = Grid.Load.DispatchableLoad.Name;

% Ensure Name fields are cell arrays
if ~iscell(genName); genName = cellstr(genName); end
if ~iscell(clName);  clName  = cellstr(clName); end
if ~iscell(dlName);  dlName  = cellstr(dlName); end

% LEG data (backward compatible)
hasLEG_sv = isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID);
nLEG_sv = 0;
legBus_sv = []; legPnom_sv = []; legName_sv = {};
legPgrid = []; legIsOn_sv = [];
if hasLEG_sv
    nLEG_sv    = numel(Grid.Load.LEG.ID);
    legBus_sv  = double(Grid.Load.LEG.BusID);
    legPnom_sv = Grid.Load.LEG.P_nom;
    legName_sv = Grid.Load.LEG.Name;
    if ~iscell(legName_sv); legName_sv = cellstr(legName_sv); end
    legPgrid   = zeros(nLEG_sv, nSteps+1);
    legIsOn_sv = zeros(nLEG_sv, nSteps+1);
    for s2 = 0:nSteps
        fn2 = sprintf('Step_%d', s2);
        if isfield(Grid.Load.LEG.p_grid, fn2)
            legPgrid(:, s2+1) = Grid.Load.LEG.p_grid.(fn2);
        end
        if isfield(Grid.Load.LEG.IsOn, fn2)
            legIsOn_sv(:, s2+1) = Grid.Load.LEG.IsOn.(fn2);
        end
    end
end

% Pre-compute BS bus set
bsBuses = genBus(genBS == 1);
isBSbus = @(b) any(bsBuses == b);

%% ===== Auto-layout bus positions =====
pos = computeLayout(nBus, lineI, lineJ, tranI, tranJ);

%% ===== Create figure =====
fig = figure('Name', 'GRIM Step Viewer', ...
    'NumberTitle', 'off', ...
    'Color', [0.06 0.08 0.14], ...
    'Position', [50 50 1400 820], ...
    'KeyPressFcn', @keyPress);

% Store state in figure UserData
ud.step = 0;
ud.nSteps = nSteps;
fig.UserData = ud;

% Navigation buttons
uicontrol('Style', 'pushbutton', 'String', char(9664)+  " Prev", ...
    'Position', [20 775 90 32], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'BackgroundColor', [0.15 0.25 0.45], 'ForegroundColor', [1 1 1], ...
    'Callback', @(~,~) changeStep(fig, -1));
uicontrol('Style', 'pushbutton', 'String', "Next " + char(9654), ...
    'Position', [120 775 90 32], ...
    'FontSize', 11, 'FontWeight', 'bold', ...
    'BackgroundColor', [0.0 0.6 0.4], 'ForegroundColor', [1 1 1], ...
    'Callback', @(~,~) changeStep(fig, +1));

% Step indicator buttons
for si = 0:nSteps
    uicontrol('Style', 'pushbutton', ...
        'String', sprintf('S%d', si), ...
        'Position', [240 + si*50, 775, 42, 32], ...
        'FontSize', 10, 'FontWeight', 'bold', ...
        'BackgroundColor', [0.12 0.16 0.26], 'ForegroundColor', [0.6 0.7 0.8], ...
        'Tag', sprintf('stepbtn_%d', si), ...
        'Callback', @(src,~) gotoStep(fig, si));
end

% Title label
uicontrol('Style', 'text', 'String', '', ...
    'Position', [240 + (nSteps+1)*50 + 20, 778, 500, 26], ...
    'FontSize', 12, 'FontWeight', 'bold', ...
    'BackgroundColor', [0.06 0.08 0.14], 'ForegroundColor', [1 0.85 0.2], ...
    'HorizontalAlignment', 'left', ...
    'Tag', 'titleLabel');

% Create axes
axTopo = axes('Parent', fig, 'Position', [0.02 0.22 0.58 0.68], ...
    'Color', [0.08 0.10 0.18], 'XColor', 'none', 'YColor', 'none', ...
    'Tag', 'axTopo');
hold(axTopo, 'on'); axis(axTopo, 'equal'); axis(axTopo, 'off');

axVolt = axes('Parent', fig, 'Position', [0.63 0.52 0.35 0.38], ...
    'Color', [0.08 0.10 0.18], ...
    'XColor', [0.5 0.6 0.7], 'YColor', [0.5 0.6 0.7], ...
    'Tag', 'axVolt');

axGen = axes('Parent', fig, 'Position', [0.63 0.06 0.35 0.40], ...
    'Color', [0.08 0.10 0.18], ...
    'XColor', [0.5 0.6 0.7], 'YColor', [0.5 0.6 0.7], ...
    'Tag', 'axGen');

% Info text panel
uicontrol('Style', 'text', 'String', '', ...
    'Position', [20 10 820 130], ...
    'FontSize', 9, 'FontName', 'FixedWidth', ...
    'BackgroundColor', [0.08 0.10 0.18], 'ForegroundColor', [0.7 0.8 0.9], ...
    'HorizontalAlignment', 'left', ...
    'Tag', 'infoPanel');

% Draw initial step
drawStep(fig, 0);

%% ===== Nested drawing function =====
    function drawStep(fig, s)
        ud = fig.UserData;
        ud.step = s;
        fig.UserData = ud;

        si = s + 1;  % 1-indexed
        t = stepTime(si);

        % Update title
        h = findobj(fig, 'Tag', 'titleLabel');
        if s == 0
            ttl = sprintf('Step 0  |  t = %.1f min  |  Initial State', t);
        else
            % Find which generator was started this step
            newGens = find(genOn(:,si) & ~genOn(:,si-1));
            if ~isempty(newGens)
                gid = newGens(1);
                gname = genName{gid};
                ttl = sprintf('Step %d  |  t = %.1f min  |  Target: %s @ Bus %d', ...
                    s, t, gname, genBus(gid));
            else
                ttl = sprintf('Step %d  |  t = %.1f min', s, t);
            end
        end
        set(h, 'String', ttl);

        % Highlight active step button
        for bi = 0:nSteps
            hb = findobj(fig, 'Tag', sprintf('stepbtn_%d', bi));
            if bi == s
                set(hb, 'BackgroundColor', [0 0.7 0.45], 'ForegroundColor', [0 0 0]);
            elseif bi < s
                set(hb, 'BackgroundColor', [0.12 0.30 0.55], 'ForegroundColor', [1 1 1]);
            else
                set(hb, 'BackgroundColor', [0.12 0.16 0.26], 'ForegroundColor', [0.5 0.5 0.6]);
            end
        end

        %% --- Topology diagram ---
        axT = findobj(fig, 'Tag', 'axTopo');
        cla(axT);
        hold(axT, 'on');

        % Determine new vs old
        if s > 0
            prevBusOn  = busOn(:,si-1);
            prevLineOn = lineOn(:,si-1);
            prevTranOn = tranOn(:,si-1);
        else
            prevBusOn  = zeros(nBus,1);
            prevLineOn = zeros(nLine,1);
            prevTranOn = zeros(nTran,1);
        end

        newBuses = find(busOn(:,si) & ~prevBusOn);
        newLines = find(lineOn(:,si) & ~prevLineOn);
        newTrans = find(tranOn(:,si) & ~prevTranOn);

        % Draw lines
        for li = 1:nLine
            bi = lineI(li); bj = lineJ(li);
            x1 = pos(bi,1); y1 = pos(bi,2);
            x2 = pos(bj,1); y2 = pos(bj,2);

            if lineOn(li,si) == 0
                plot(axT, [x1 x2], [y1 y2], '--', 'Color', [0.25 0.28 0.35], 'LineWidth', 1);
                text(axT, (x1+x2)/2, (y1+y2)/2+0.06, sprintf('L%d',li), ...
                    'FontSize', 7, 'Color', [0.3 0.35 0.4], 'HorizontalAlignment', 'center');
            elseif ismember(li, newLines)
                % Glow effect
                plot(axT, [x1 x2], [y1 y2], '-', 'Color', [0 0.85 0.5 0.2], 'LineWidth', 8);
                plot(axT, [x1 x2], [y1 y2], '-', 'Color', [0 0.85 0.5], 'LineWidth', 3);
                text(axT, (x1+x2)/2, (y1+y2)/2+0.06, sprintf('L%d',li), ...
                    'FontSize', 8, 'Color', [0 1 0.6], 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
            else
                plot(axT, [x1 x2], [y1 y2], '-', 'Color', [0.15 0.45 0.75], 'LineWidth', 2);
                text(axT, (x1+x2)/2, (y1+y2)/2+0.06, sprintf('L%d',li), ...
                    'FontSize', 7, 'Color', [0.3 0.55 0.8], 'HorizontalAlignment', 'center');
            end

            % Show branch flow if available
            if hasMonitor && s > 0
                opfIdx = getOPFindex(s);
                if opfIdx > 0
                    mon = Grid.OPF_Monitor(opfIdx);
                    for bf = 1:numel(mon.branch_from)
                        if (mon.branch_from(bf)==bi && mon.branch_to(bf)==bj) || ...
                           (mon.branch_from(bf)==bj && mon.branch_to(bf)==bi)
                            if lineOn(li,si)
                                pf = abs(mon.branch_Pf(bf));
                                text(axT, (x1+x2)/2, (y1+y2)/2-0.06, ...
                                    sprintf('%.3f', pf), ...
                                    'FontSize', 7, 'Color', [0.6 0.65 0.7], ...
                                    'HorizontalAlignment', 'center', 'FontName', 'FixedWidth');
                            end
                            break;
                        end
                    end
                end
            end
        end

        % Draw transformers
        for ti = 1:nTran
            bi = tranI(ti); bj = tranJ(ti);
            x1 = pos(bi,1); y1 = pos(bi,2);
            x2 = pos(bj,1); y2 = pos(bj,2);
            mx = (x1+x2)/2; my = (y1+y2)/2;

            % Offset for curve
            dx = x2-x1; dy = y2-y1;
            len = sqrt(dx^2+dy^2);
            nx = -dy/len * 0.15; ny = dx/len * 0.15;
            cx = mx+nx; cy = my+ny;

            tt = linspace(0,1,30);
            xc = (1-tt).^2*x1 + 2*(1-tt).*tt*cx + tt.^2*x2;
            yc = (1-tt).^2*y1 + 2*(1-tt).*tt*cy + tt.^2*y2;

            if tranOn(ti,si) == 0
                plot(axT, xc, yc, '--', 'Color', [0.25 0.28 0.35], 'LineWidth', 1);
            elseif ismember(ti, newTrans)
                plot(axT, xc, yc, '-', 'Color', [0.7 0.3 1 0.2], 'LineWidth', 8);
                plot(axT, xc, yc, '-', 'Color', [0.7 0.3 1], 'LineWidth', 3);
            else
                plot(axT, xc, yc, '-', 'Color', [0.5 0.35 0.75], 'LineWidth', 2);
            end

            % Transformer circles
            tcol = [0.4 0.3 0.5];
            if tranOn(ti,si); tcol = [0.6 0.4 0.85]; end
            if ismember(ti, newTrans); tcol = [0.8 0.4 1]; end
            drawCircle(axT, cx-0.04, cy, 0.04, tcol);
            drawCircle(axT, cx+0.04, cy, 0.04, tcol);
            text(axT, cx, cy+0.08, sprintf('T%d',ti), ...
                'FontSize', 8, 'Color', tcol, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        end

        % Draw buses
        for bi = 1:nBus
            bx = pos(bi,1); by = pos(bi,2);
            r = 0.06;

            if busOn(bi,si) == 0
                drawFilledCircle(axT, bx, by, r, [0.18 0.20 0.28], [0.3 0.33 0.4], 1);
                text(axT, bx, by, sprintf('%d', bi), ...
                    'FontSize', 9, 'Color', [0.4 0.4 0.5], ...
                    'HorizontalAlignment', 'center', 'FontWeight', 'bold');
            elseif ismember(bi, newBuses)
                % Glow
                drawFilledCircle(axT, bx, by, r*1.4, [0 0.8 0.5 0.15*ones(1,0)], [0 0.85 0.5], 1);
                drawFilledCircle(axT, bx, by, r, [0 0.75 0.45], [0.2 1 0.7], 2);
                text(axT, bx, by, sprintf('%d', bi), ...
                    'FontSize', 10, 'Color', [0 0 0], ...
                    'HorizontalAlignment', 'center', 'FontWeight', 'bold');
            elseif isBSbus(bi)
                drawFilledCircle(axT, bx, by, r, [0.85 0.7 0.1], [1 0.85 0.2], 2);
                text(axT, bx, by, sprintf('%d', bi), ...
                    'FontSize', 10, 'Color', [0 0 0], ...
                    'HorizontalAlignment', 'center', 'FontWeight', 'bold');
            else
                drawFilledCircle(axT, bx, by, r, [0.1 0.35 0.6], [0.2 0.55 0.85], 1.5);
                text(axT, bx, by, sprintf('%d', bi), ...
                    'FontSize', 10, 'Color', [1 1 1], ...
                    'HorizontalAlignment', 'center', 'FontWeight', 'bold');
            end

            % Show voltage if available
            if hasMonitor && s > 0
                opfIdx = getOPFindex(s);
                if opfIdx > 0
                    mon = Grid.OPF_Monitor(opfIdx);
                    vidx = find(mon.bus_id == bi, 1);
                    if ~isempty(vidx)
                        text(axT, bx, by - r - 0.04, sprintf('%.4f', mon.bus_Vm(vidx)), ...
                            'FontSize', 7, 'Color', [0.5 0.6 0.7], ...
                            'HorizontalAlignment', 'center', 'FontName', 'FixedWidth');
                    end
                end
            end
        end

        % Draw generators
        for gi = 1:nGen
            bi = genBus(gi);
            bx = pos(bi,1); by = pos(bi,2);

            % Offset generator symbol away from center
            [gx, gy] = genOffset(bi, bx, by, pos, nBus);

            isOn  = genOn(gi,si);
            isNew = isOn && (s==0 || ~genOn(gi,si-1));
            p     = genP(gi,si);
            isCranking = isOn && (p < -1e-6);

            % Connector line
            if isOn
                plot(axT, [bx gx], [by gy], '-', 'Color', [0.4 0.5 0.6], 'LineWidth', 1);
            else
                plot(axT, [bx gx], [by gy], ':', 'Color', [0.2 0.22 0.28], 'LineWidth', 0.5);
            end

            % Generator box
            w = 0.12; h = 0.06;
            if ~isOn
                col = [0.2 0.22 0.3];
                tcol = [0.4 0.4 0.5];
            elseif genBS(gi)
                col = [0.85 0.7 0.1];
                tcol = [0 0 0];
            elseif isNew && isCranking
                col = [0.9 0.35 0.15];
                tcol = [1 1 1];
            elseif isCranking
                col = [0.75 0.3 0.1];
                tcol = [1 1 1];
            else
                col = [0.1 0.6 0.85];
                tcol = [1 1 1];
            end

            if isNew
                rectangle('Parent', axT, 'Position', [gx-w/2-0.01, gy-h/2-0.01, w+0.02, h+0.02], ...
                    'Curvature', 0.3, 'FaceColor', min(1, col + 0.30*(1-col)), 'EdgeColor', 'none');
            end
            rectangle('Parent', axT, 'Position', [gx-w/2, gy-h/2, w, h], ...
                'Curvature', 0.3, 'FaceColor', col, 'EdgeColor', min(1, col*1.3), 'LineWidth', 1);

            gn = genName{gi};
            if genBS(gi); gn = [gn char(9733)]; end
            text(axT, gx, gy, gn, ...
                'FontSize', 8, 'Color', tcol, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');

            % Power output label
            if isOn && abs(p) > 1e-8
                pcol = [0 0.85 0.5];
                if p < 0; pcol = [1 0.4 0.15]; end
                pstr = sprintf('%+.4f', p);
                text(axT, gx, gy - h/2 - 0.04, pstr, ...
                    'FontSize', 7, 'Color', pcol, 'FontWeight', 'bold', ...
                    'HorizontalAlignment', 'center', 'FontName', 'FixedWidth');
            end
        end

        % Draw critical loads
        for ci = 1:nCL
            bi = clBus(ci);
            bx = pos(bi,1); by = pos(bi,2);
            [lx, ly] = loadOffset(bi, bx, by, pos, nBus, ci, 'cl');
            isOn = clOn(ci,si);
            isNew = isOn && (s==0 || ~clOn(ci,si-1));

            if isOn
                lcol = [1 0.25 0.5];
            else
                lcol = [0.3 0.25 0.3];
            end

            plot(axT, [bx lx], [by ly], '-', 'Color', lcol*0.6, 'LineWidth', 0.8);
            % Triangle symbol
            ts = 0.035;
            patch(axT, [lx, lx-ts, lx+ts], [ly+ts, ly-ts, ly-ts], lcol, ...
                'EdgeColor', lcol, 'LineWidth', 1, 'FaceAlpha', isOn*0.8+0.1);

            lbl = clName{ci};
            text(axT, lx, ly-ts-0.03, lbl, ...
                'FontSize', 7, 'Color', lcol, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');
            if isNew
                text(axT, lx+0.06, ly, 'NEW', ...
                    'FontSize', 6, 'Color', [0 1 0.6], 'FontWeight', 'bold');
            end
        end

        % Draw LEG (AIDC) loads
        if hasLEG_sv
            for li = 1:nLEG_sv
                bi = legBus_sv(li);
                bx = pos(bi,1); by = pos(bi,2);
                % Offset similar to loads but opposite side
                cx = mean(pos(:,1)); cy = mean(pos(:,2));
                ang = atan2(by-cy, bx-cx) - 0.5 - (li-1)*0.4;
                lx = bx + 0.22*cos(ang);
                ly = by + 0.22*sin(ang);

                pg  = legPgrid(li, si);
                lon = legIsOn_sv(li, si);
                pct = 0;
                if legPnom_sv(li) > 0; pct = pg / legPnom_sv(li); end
                isRamp = pg > 1e-6 && lon == 0;
                isDone = lon > 0;

                if isDone
                    lcol = [0 0.85 1];     % bright cyan
                elseif isRamp
                    lcol = [0 0.65 0.8];   % medium cyan
                else
                    lcol = [0.25 0.30 0.38]; % dim
                end

                % Connection line
                plot(axT, [bx lx], [by ly], '-', 'Color', lcol*0.6, 'LineWidth', 0.8);

                % Rectangle with "DC" label
                w = 0.06; h = 0.04;
                patch(axT, [lx-w lx+w lx+w lx-w], [ly-h ly-h ly+h ly+h], ...
                    lcol*0.15, 'EdgeColor', lcol, 'LineWidth', isDone*2+isRamp*1.5+0.5);

                text(axT, lx, ly+0.005, 'DC', ...
                    'FontSize', 7, 'Color', lcol, 'FontWeight', 'bold', ...
                    'HorizontalAlignment', 'center');
                text(axT, lx, ly-h-0.025, legName_sv{li}, ...
                    'FontSize', 6, 'Color', lcol, 'FontWeight', 'bold', ...
                    'HorizontalAlignment', 'center');

                % Progress bar
                if isRamp || isDone
                    barW = 0.10; barH = 0.012;
                    barX = lx - barW/2; barY = ly + h + 0.01;
                    patch(axT, [barX barX+barW barX+barW barX], ...
                        [barY barY barY+barH barY+barH], [0.1 0.1 0.12], ...
                        'EdgeColor', 'none');
                    fillW = barW * min(pct, 1);
                    if fillW > 0
                        patch(axT, [barX barX+fillW barX+fillW barX], ...
                            [barY barY barY+barH barY+barH], lcol, ...
                            'EdgeColor', 'none');
                    end
                    % Percentage label
                    pctStr = sprintf('%.0f%%', pct*100);
                    if isDone; pctStr = 'DONE'; end
                    text(axT, lx, barY+barH+0.02, pctStr, ...
                        'FontSize', 6, 'Color', lcol, 'FontWeight', 'bold', ...
                        'HorizontalAlignment', 'center');
                end
            end
        end

        axis(axT, 'equal');
        xl = [min(pos(:,1))-0.3, max(pos(:,1))+0.3];
        yl = [min(pos(:,2))-0.3, max(pos(:,2))+0.3];
        xlim(axT, xl); ylim(axT, yl);
        axis(axT, 'off');

        %% --- Voltage bar chart ---
        axV = findobj(fig, 'Tag', 'axVolt');
        cla(axV); hold(axV, 'on');

        onBuses = find(busOn(:,si));
        if ~isempty(onBuses) && hasMonitor && s > 0
            opfIdx = getOPFindex(s);
            if opfIdx > 0
                mon = Grid.OPF_Monitor(opfIdx);
                vBus = []; vMag = [];
                for bb = 1:numel(onBuses)
                    vidx = find(mon.bus_id == onBuses(bb), 1);
                    if ~isempty(vidx)
                        vBus(end+1) = onBuses(bb);
                        vMag(end+1) = mon.bus_Vm(vidx);
                    end
                end
                if ~isempty(vBus)
                    dev = (vMag - 1.0) * 1000;  % milli-pu
                    colors = zeros(numel(dev), 3);
                    for vi = 1:numel(dev)
                        if abs(dev(vi)) < 2
                            colors(vi,:) = [0 0.75 0.45];
                        elseif abs(dev(vi)) < 5
                            colors(vi,:) = [0.2 0.5 0.8];
                        else
                            colors(vi,:) = [1 0.4 0.15];
                        end
                    end
                    for vi = 1:numel(dev)
                        barh(axV, vi, dev(vi), 'FaceColor', colors(vi,:), 'EdgeColor', 'none');
                    end
                    set(axV, 'YTick', 1:numel(vBus), 'YTickLabel', arrayfun(@(x) sprintf('B%d',x), vBus, 'Uni', 0));
                    xlabel(axV, 'Voltage Deviation (milli-pu)', 'Color', [0.6 0.7 0.8]);
                    title(axV, sprintf('Bus Voltages  [%.4f, %.4f] pu', min(vMag), max(vMag)), ...
                        'Color', [0.8 0.85 0.9], 'FontSize', 10);
                    xline(axV, 0, ':', 'Color', [0.4 0.45 0.55]);

                    % Add voltage values
                    for vi = 1:numel(vMag)
                        text(axV, max(dev)*1.1 + 0.5, vi, sprintf('%.4f', vMag(vi)), ...
                            'FontSize', 8, 'Color', [0.6 0.7 0.8], 'FontName', 'FixedWidth');
                    end
                end
            end
        else
            title(axV, 'Bus Voltages', 'Color', [0.5 0.55 0.65], 'FontSize', 10);
            text(axV, 0.5, 0.5, 'No OPF data', 'Units', 'normalized', ...
                'HorizontalAlignment', 'center', 'Color', [0.4 0.45 0.55], 'FontSize', 11);
        end
        set(axV, 'Color', [0.08 0.10 0.18], 'XColor', [0.4 0.5 0.6], 'YColor', [0.4 0.5 0.6]);
        set(axV, 'YDir', 'reverse');

        %% --- Generator bar chart ---
        axG = findobj(fig, 'Tag', 'axGen');
        cla(axG); hold(axG, 'on');

        pvals = genP(:,si);
        for gi = 1:nGen
            if genOn(gi,si)
                if pvals(gi) < -1e-6
                    bcol = [0.9 0.35 0.15];
                elseif pvals(gi) > 1e-6
                    bcol = [0.1 0.65 0.85];
                else
                    bcol = [0.4 0.4 0.5];
                end
            else
                bcol = [0.2 0.22 0.28];
            end
            barh(axG, gi, pvals(gi), 'FaceColor', bcol, 'EdgeColor', 'none');
        end
        xline(axG, 0, '-', 'Color', [0.4 0.45 0.55]);
        set(axG, 'YTick', 1:nGen, 'YTickLabel', genName);
        xlabel(axG, 'Active Power (pu)', 'Color', [0.6 0.7 0.8]);
        title(axG, 'Generator Output', 'Color', [0.8 0.85 0.9], 'FontSize', 10);
        set(axG, 'Color', [0.08 0.10 0.18], 'XColor', [0.4 0.5 0.6], 'YColor', [0.4 0.5 0.6]);
        set(axG, 'YDir', 'reverse');

        % Add status labels
        for gi = 1:nGen
            if ~genOn(gi,si)
                stxt = 'Offline';
                scol = [0.4 0.4 0.5];
            elseif genBS(gi)
                stxt = 'BS';
                scol = [0.85 0.7 0.1];
            elseif pvals(gi) < -1e-6
                crankDone = genStart(gi) + genCrank(gi);
                stxt = sprintf('Cranking (done@%.0f)', crankDone);
                scol = [1 0.4 0.15];
            else
                stxt = 'Ramping';
                scol = [0.2 0.7 0.9];
            end
            text(axG, max(abs(pvals))*0.5 + 0.02, gi, ...
                sprintf('%+.4f  %s', pvals(gi), stxt), ...
                'FontSize', 8, 'Color', scol, 'FontName', 'FixedWidth');
        end

        %% --- Info panel ---
        hInfo = findobj(fig, 'Tag', 'infoPanel');

        nBusOnNow  = sum(busOn(:,si));
        nLineOnNow = sum(lineOn(:,si));
        nTranOnNow = sum(tranOn(:,si));
        nGenOnNow  = sum(genOn(:,si));
        nCLonNow   = sum(clOn(:,si));

        totalGen  = sum(pvals(pvals > 0));
        totalCrank = sum(pvals(pvals < 0));
        clPon     = sum(clP(clOn(:,si) > 0));

        info = sprintf([ ...
            '  Time = %.1f min  |  Buses: %d/%d  |  Lines: %d/%d  |  Trans: %d/%d  |  Gens: %d/%d  |  Loads: %d/%d\n' ...
            '  P_gen(+) = %.4f pu    P_crank(-) = %.4f pu    P_crit_load = %.4f pu    Net = %.4f pu\n'], ...
            t, nBusOnNow, nBus, nLineOnNow, nLine, nTranOnNow, nTran, nGenOnNow, nGen, nCLonNow, nCL, ...
            totalGen, totalCrank, clPon, totalGen + totalCrank - clPon);

        % Add LEG status line
        if hasLEG_sv
            legInfoParts = {};
            for li = 1:nLEG_sv
                pg  = legPgrid(li, si);
                lon = legIsOn_sv(li, si);
                pct = 0;
                if legPnom_sv(li) > 0; pct = pg / legPnom_sv(li) * 100; end
                if lon > 0
                    legInfoParts{end+1} = sprintf('%s: DONE (%.3f pu)', legName_sv{li}, pg); %#ok<AGROW>
                elseif pg > 1e-6
                    legInfoParts{end+1} = sprintf('%s: RAMP %.0f%% (%.3f/%.3f)', legName_sv{li}, pct, pg, legPnom_sv(li)); %#ok<AGROW>
                else
                    legInfoParts{end+1} = sprintf('%s: Waiting', legName_sv{li}); %#ok<AGROW>
                end
            end
            info = [info sprintf('  AIDC(LEG): %s\n', strjoin(legInfoParts, '  |  '))];
        end

        if s == nSteps
            % Show milestones
            M1 = max(genStart(genBS==0));
            M2 = max(genStart(genBS==0) + genCrank(genBS==0));
            minOutTime = zeros(nGen,1);
            for gi = 1:nGen
                if genBS(gi); continue; end
                Pmt = genCap(gi) * Grid.Generator.MinOutputRate(gi);
                crankEnd = genStart(gi) + genCrank(gi);
                rampMin = Grid.Generator.RampingRate(gi) / 60;
                if rampMin > 0
                    minOutTime(gi) = crankEnd + Pmt / rampMin;
                end
            end
            M3 = max(minOutTime);
            info = [info sprintf('  === MILESTONES ===  M1 = %.1f min  |  M2 = %.1f min  |  M3 = %.1f min\n', M1, M2, M3)];
        end

        % List new components
        if ~isempty(newBuses) || ~isempty(newLines) || ~isempty(newTrans)
            parts = {};
            if ~isempty(newLines)
                parts{end+1} = ['Lines: ' strjoin(arrayfun(@(x) sprintf('L%d(%d-%d)', x, lineI(x), lineJ(x)), newLines', 'Uni', 0), ', ')];
            end
            if ~isempty(newTrans)
                parts{end+1} = ['Trans: ' strjoin(arrayfun(@(x) sprintf('T%d(%d-%d)', x, tranI(x), tranJ(x)), newTrans', 'Uni', 0), ', ')];
            end
            if ~isempty(newBuses)
                parts{end+1} = ['Buses: ' mat2str(newBuses')];
            end
            info = [info '  NEW this step >> ' strjoin(parts, '  |  ')];
        end

        set(hInfo, 'String', info);

        drawnow;
    end

%% ===== Helper: find OPF monitor index for a given step =====
    function idx = getOPFindex(s)
        idx = 0;
        if ~hasMonitor; return; end
        for ii = 1:numel(Grid.OPF_Monitor)
            if Grid.OPF_Monitor(ii).step == s
                idx = ii;
                return;
            end
        end
        % If not found by step, use the last one <= s
        for ii = numel(Grid.OPF_Monitor):-1:1
            if Grid.OPF_Monitor(ii).step <= s
                idx = ii;
                return;
            end
        end
    end

%% ===== Navigation callbacks =====
    function changeStep(fig, delta)
        ud = fig.UserData;
        newS = max(0, min(ud.nSteps, ud.step + delta));
        drawStep(fig, newS);
    end

    function gotoStep(fig, s)
        drawStep(fig, s);
    end

    function keyPress(fig, evt)
        switch evt.Key
            case 'rightarrow'
                changeStep(fig, +1);
            case 'leftarrow'
                changeStep(fig, -1);
        end
    end

end % main function

%% ===== Auto-layout using spectral/force method =====
function pos = computeLayout(nBus, lineI, lineJ, tranI, tranJ)
% Spectral layout based on graph Laplacian, then refine with force-directed

    % Build adjacency
    A = zeros(nBus);
    for k = 1:numel(lineI)
        A(lineI(k), lineJ(k)) = 1;
        A(lineJ(k), lineI(k)) = 1;
    end
    for k = 1:numel(tranI)
        A(tranI(k), tranJ(k)) = 1;
        A(tranJ(k), tranI(k)) = 1;
    end

    % Laplacian
    D = diag(sum(A, 2));
    L = D - A;

    if nBus <= 3
        % Simple placement
        pos = zeros(nBus, 2);
        for i = 1:nBus
            ang = 2*pi*(i-1)/nBus - pi/2;
            pos(i,:) = [cos(ang), sin(ang)];
        end
        return;
    end

    % Spectral embedding: use Fiedler vector and next eigenvector
    [V, Dv] = eig(L);
    [~, idx] = sort(diag(Dv));
    % Use 2nd and 3rd smallest eigenvectors
    pos = V(:, idx(2:3));

    % Normalize to [0, 1] range
    pos(:,1) = pos(:,1) - min(pos(:,1));
    pos(:,2) = pos(:,2) - min(pos(:,2));
    mx = max(pos(:));
    if mx > 1e-10
        pos = pos / mx;
    end

    % Scale to reasonable coordinate range
    pos = pos * 2;

    % Force-directed refinement (Fruchterman-Reingold, light)
    k_rep = 0.05;   % repulsion
    k_att = 0.8;    % attraction
    for iter = 1:80
        temp = 0.1 * (1 - iter/80);
        forces = zeros(nBus, 2);

        % Repulsion between all pairs
        for i = 1:nBus
            for j = i+1:nBus
                dv = pos(i,:) - pos(j,:);
                dist = max(norm(dv), 0.01);
                f = k_rep / dist^2;
                forces(i,:) = forces(i,:) + f * dv/dist;
                forces(j,:) = forces(j,:) - f * dv/dist;
            end
        end

        % Attraction along edges
        edges = [lineI(:), lineJ(:); tranI(:), tranJ(:)];
        for e = 1:size(edges,1)
            i = edges(e,1); j = edges(e,2);
            dv = pos(j,:) - pos(i,:);
            dist = max(norm(dv), 0.01);
            f = k_att * dist;
            forces(i,:) = forces(i,:) + f * dv/dist;
            forces(j,:) = forces(j,:) - f * dv/dist;
        end

        % Apply with temperature
        for i = 1:nBus
            fn = norm(forces(i,:));
            if fn > 0
                pos(i,:) = pos(i,:) + min(fn, temp) * forces(i,:)/fn;
            end
        end
    end

    % Final normalization
    pos(:,1) = pos(:,1) - min(pos(:,1));
    pos(:,2) = pos(:,2) - min(pos(:,2));
    mx = max(pos(:));
    if mx > 1e-10
        pos = pos / mx * 2;
    end
end

%% ===== Drawing helpers =====
function drawFilledCircle(ax, cx, cy, r, faceCol, edgeCol, lw)
    theta = linspace(0, 2*pi, 40);
    patch(ax, cx + r*cos(theta), cy + r*sin(theta), faceCol, ...
        'EdgeColor', edgeCol, 'LineWidth', lw);
end

function drawCircle(ax, cx, cy, r, col)
    theta = linspace(0, 2*pi, 30);
    plot(ax, cx + r*cos(theta), cy + r*sin(theta), '-', 'Color', col, 'LineWidth', 1.2);
end

function [gx, gy] = genOffset(bi, bx, by, pos, nBus)
    % Offset generator symbol away from graph center
    cx = mean(pos(:,1)); cy = mean(pos(:,2));
    dx = bx - cx; dy = by - cy;
    dist = max(sqrt(dx^2 + dy^2), 0.05);
    gx = bx + dx/dist * 0.22;
    gy = by + dy/dist * 0.22;
    % Clamp to prevent going too far
    gx = max(min(gx, max(pos(:,1))+0.4), min(pos(:,1))-0.4);
    gy = max(min(gy, max(pos(:,2))+0.4), min(pos(:,2))-0.4);
end

function [lx, ly] = loadOffset(bi, bx, by, pos, nBus, idx, type)
    cx = mean(pos(:,1)); cy = mean(pos(:,2));
    dx = bx - cx; dy = by - cy;
    dist = max(sqrt(dx^2 + dy^2), 0.01);
    % Rotate offset slightly for each load
    ang = atan2(dy, dx) + (idx-1)*0.4 + 0.3;
    lx = bx + 0.18 * cos(ang);
    ly = by + 0.18 * sin(ang);
end