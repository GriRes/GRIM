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
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.
%
% AI-ASSISTED DEVELOPMENT NOTICE:
% Portions of this software were developed with the assistance of
% AI-based programming tools. All AI-generated code has been reviewed,
% tested, and validated by the author.
% ************************************************************


function [userSequence, stopOnFail, cancelled, autoComplete] = GRIM_ValidationDialog(systemName, gridDataDir, pbInitBuses)
% GRIM_ValidationDialog  Interactive dialog for defining restoration order
%
%   Opens a modal dialog with two listboxes: Available targets (left) and
%   Restoration Sequence (right).  The user moves targets to the right side
%   and arranges them in the desired order.  Partial selection is allowed.
%
%   Inputs:
%     systemName   - name of the grid system (e.g. 'Grid7')
%     gridDataDir  - path to GridData directory
%     pbInitBuses  - (optional) vector of bus IDs already energized in
%                    partial-blackout mode; gens/CLs on these buses are
%                    excluded from the target list

userSequence = [];
stopOnFail   = true;
cancelled    = true;
autoComplete = false;

if nargin < 3, pbInitBuses = []; end

%% ===== Load system data to enumerate targets =====
sd  = fullfile(gridDataDir, systemName);
pre = systemName;

% Read generators
genData = readGenData(fullfile(sd, [pre '_gen.txt']));
if isempty(genData)
    errordlg('Cannot read generator data.', 'GRIM Validation');
    return;
end

% Read critical loads
clData = readCLData(fullfile(sd, [pre '_criticalLoad.txt']));
if isempty(clData)
    errordlg('Cannot read critical load data.', 'GRIM Validation');
    return;
end

%% ===== Build target item list (NBS gens + all CLs) =====
% Exclude gens and CLs on buses already energized in partial-blackout mode
items = {};  % cell array of structs: .label, .type, .id
for i = 1:length(genData.ID)
    if genData.BS(i) == 0  % NBS only
        if ~isempty(pbInitBuses) && ismember(double(genData.BusID(i)), pbInitBuses)
            continue;  % gen on an already-energized bus
        end
        lbl = sprintf('gen_%d  (Bus %d, Cap=%.2f)', ...
            genData.ID(i), genData.BusID(i), genData.Cap(i));
        items{end+1} = struct('label',lbl, 'type','gen', ...
            'id',genData.ID(i), 'bus',genData.BusID(i)); %#ok<AGROW>
    end
end
for i = 1:length(clData.ID)
    if ~isempty(pbInitBuses) && ismember(double(clData.BusID(i)), pbInitBuses)
        continue;  % CL on an already-energized bus
    end
    lbl = sprintf('cl_%d  (Bus %d, P=%.3f)', ...
        clData.ID(i), clData.BusID(i), clData.P(i));
    items{end+1} = struct('label',lbl, 'type','cl', ...
        'id',clData.ID(i), 'bus',clData.BusID(i)); %#ok<AGROW>
end

nTotal = length(items);
if nTotal == 0
    errordlg('No NBS generators or critical loads found.', 'GRIM Validation');
    return;
end

%% ===== Colour palette (matching GRIM_GUI) =====
C.bg     = [0.067 0.075 0.102];
C.panel  = [0.106 0.118 0.157];
C.card   = [0.133 0.149 0.192];
C.input  = [0.114 0.129 0.169];
C.accent = [0.000 0.545 0.647];
C.green  = [0.118 0.573 0.345];
C.red    = [0.745 0.235 0.188];
C.txt    = [0.843 0.867 0.910];
C.dim    = [0.431 0.471 0.537];
C.w      = [1 1 1];
C.btnGray  = [0.141 0.173 0.220];
C.btnTxt   = [0.902 0.929 0.965];
C.btnMain  = [0.235 0.537 0.635];

%% ===== Dialog figure =====
dW = 720;  dH = 520;
scr = get(0, 'ScreenSize');
dlg = figure( ...
    'Name', sprintf('GRIM — Validation Mode: %s', systemName), ...
    'NumberTitle','off', 'MenuBar','none', 'ToolBar','none', ...
    'Color', C.bg, 'Resize','off', ...
    'Position', [round((scr(3)-dW)/2) round((scr(4)-dH)/2) dW dH], ...
    'WindowStyle', 'modal', ...
    'CloseRequestFcn', @onCancel);

%% ===== Title =====
uicontrol(dlg, 'Style','text', ...
    'String', sprintf('Define Restoration Sequence — %s', systemName), ...
    'Position', [20 dH-40 dW-40 28], ...
    'FontSize', 13, 'FontWeight','bold', 'FontName','Segoe UI', ...
    'ForegroundColor', C.accent, 'BackgroundColor', C.bg, ...
    'HorizontalAlignment','center');

uicontrol(dlg, 'Style','text', ...
    'String', 'Move targets to the right and arrange in desired order.  Partial selection is allowed.', ...
    'Position', [20 dH-68 dW-40 22], ...
    'FontSize', 9, 'FontName','Segoe UI', ...
    'ForegroundColor', C.dim, 'BackgroundColor', C.bg, ...
    'HorizontalAlignment','center');

%% ===== Left panel: Available =====
LX = 20;  LW = 260;  LY = 80;  LH = dH-160;

uicontrol(dlg, 'Style','text', 'String','Available Targets', ...
    'Position', [LX LY+LH LW 20], ...
    'FontSize', 10, 'FontWeight','bold', 'FontName','Segoe UI', ...
    'ForegroundColor', C.txt, 'BackgroundColor', C.bg, ...
    'HorizontalAlignment','left');

hAvail = uicontrol(dlg, 'Style','listbox', ...
    'Position', [LX LY LW LH], ...
    'String', cellfun(@(x) x.label, items, 'UniformOutput',false), ...
    'Max', 2, 'Min', 0, ...  % multi-select
    'FontSize', 9, 'FontName','Consolas', ...
    'BackgroundColor', C.input, 'ForegroundColor', C.txt);

%% ===== Right panel: Sequence =====
RX = 440;  RW = 260;

uicontrol(dlg, 'Style','text', 'String','Restoration Sequence', ...
    'Position', [RX LY+LH RW 20], ...
    'FontSize', 10, 'FontWeight','bold', 'FontName','Segoe UI', ...
    'ForegroundColor', C.txt, 'BackgroundColor', C.bg, ...
    'HorizontalAlignment','left');

hSeq = uicontrol(dlg, 'Style','listbox', ...
    'Position', [RX LY RW LH], ...
    'String', {}, ...
    'Max', 2, 'Min', 0, ...
    'FontSize', 9, 'FontName','Consolas', ...
    'BackgroundColor', C.input, 'ForegroundColor', C.txt);

%% ===== Middle buttons =====
MX = LX+LW+10;  MW = 90;
bH = 32;  bGap = 6;
by = LY + LH/2 + 2*bH;

uicontrol(dlg, 'Style','pushbutton', 'String','Add >>', ...
    'Position', [MX by MW bH], ...
    'FontSize', 9, 'FontWeight','bold', 'FontName','Segoe UI', ...
    'BackgroundColor', C.btnMain, 'ForegroundColor', C.w, ...
    'Callback', @onAdd);
by = by - bH - bGap;

uicontrol(dlg, 'Style','pushbutton', 'String','Add All >>', ...
    'Position', [MX by MW bH], ...
    'FontSize', 9, 'FontWeight','bold', 'FontName','Segoe UI', ...
    'BackgroundColor', C.btnMain, 'ForegroundColor', C.w, ...
    'Callback', @onAddAll);
by = by - bH - bGap*2;

uicontrol(dlg, 'Style','pushbutton', 'String','<< Remove', ...
    'Position', [MX by MW bH], ...
    'FontSize', 9, 'FontName','Segoe UI', ...
    'BackgroundColor', C.btnGray, 'ForegroundColor', C.btnTxt, ...
    'Callback', @onRemove);
by = by - bH - bGap;

uicontrol(dlg, 'Style','pushbutton', 'String','Clear All', ...
    'Position', [MX by MW bH], ...
    'FontSize', 9, 'FontName','Segoe UI', ...
    'BackgroundColor', C.btnGray, 'ForegroundColor', C.btnTxt, ...
    'Callback', @onClearAll);

%% ===== Right-side order buttons =====
obX = RX + RW + 8;
obW = 28;
oby = LY + LH/2 + bH;

uicontrol(dlg, 'Style','pushbutton', 'String', char(9650), ... % ▲
    'Position', [obX oby obW bH], ...
    'FontSize', 12, 'FontName','Segoe UI', ...
    'BackgroundColor', C.card, 'ForegroundColor', C.txt, ...
    'Callback', @onMoveUp, ...
    'TooltipString', 'Move selected item up');
oby = oby - bH - bGap;

uicontrol(dlg, 'Style','pushbutton', 'String', char(9660), ... % ▼
    'Position', [obX oby obW bH], ...
    'FontSize', 12, 'FontName','Segoe UI', ...
    'BackgroundColor', C.card, 'ForegroundColor', C.txt, ...
    'Callback', @onMoveDown, ...
    'TooltipString', 'Move selected item down');

%% ===== Options =====
hStopOnFail = uicontrol(dlg, 'Style','checkbox', ...
    'String','  Stop on first failure', ...
    'Value', 1, ...
    'Position', [20 46 220 22], ...
    'FontSize', 9, 'FontName','Segoe UI', ...
    'ForegroundColor', C.txt, 'BackgroundColor', C.bg);

%% ===== Status label =====
hStatus = uicontrol(dlg, 'Style','text', ...
    'String', sprintf('0 / %d targets selected', nTotal), ...
    'Position', [250 46 250 22], ...
    'FontSize', 9, 'FontName','Segoe UI', ...
    'ForegroundColor', C.dim, 'BackgroundColor', C.bg, ...
    'HorizontalAlignment','center');

%% ===== Bottom buttons =====
hBtnValidate = uicontrol(dlg, 'Style','pushbutton', ...
    'String', [char(9654) '  Validate'], ...
    'Position', [dW-260 10 120 32], ...
    'FontSize', 10, 'FontWeight','bold', 'FontName','Segoe UI', ...
    'BackgroundColor', C.green, 'ForegroundColor', C.w, ...
    'Enable', 'off', ...
    'Callback', @onValidate);

uicontrol(dlg, 'Style','pushbutton', ...
    'String', 'Cancel', ...
    'Position', [dW-130 10 110 32], ...
    'FontSize', 10, 'FontName','Segoe UI', ...
    'BackgroundColor', C.btnGray, 'ForegroundColor', C.btnTxt, ...
    'Callback', @onCancel);

%% ===== Internal state =====
% availIdx: indices into 'items' for left listbox
% seqIdx:   indices into 'items' for right listbox (ordered)
availIdx = 1:nTotal;
seqIdx   = [];
refreshLists();

%% ===== Wait for dialog to close =====
uiwait(dlg);

%% ================================================================
%%  CALLBACKS
%% ================================================================

    function onAdd(~,~)
        sel = get(hAvail, 'Value');
        if isempty(sel), return; end
        % Map selection to availIdx
        moving = availIdx(sel);
        seqIdx   = [seqIdx, moving];
        availIdx(sel) = [];
        set(hAvail, 'Value', []);
        refreshLists();
    end

    function onAddAll(~,~)
        seqIdx   = [seqIdx, availIdx];
        availIdx = [];
        refreshLists();
    end

    function onRemove(~,~)
        sel = get(hSeq, 'Value');
        if isempty(sel), return; end
        moving = seqIdx(sel);
        seqIdx(sel) = [];
        availIdx = [availIdx, moving];
        availIdx = sort(availIdx);  % keep left side sorted by original order
        set(hSeq, 'Value', []);
        refreshLists();
    end

    function onClearAll(~,~)
        availIdx = sort([availIdx, seqIdx]);
        seqIdx   = [];
        refreshLists();
    end

    function onMoveUp(~,~)
        sel = get(hSeq, 'Value');
        if isempty(sel) || length(sel) > 1, return; end  % single select for move
        if sel <= 1, return; end
        tmp = seqIdx(sel-1);
        seqIdx(sel-1) = seqIdx(sel);
        seqIdx(sel)   = tmp;
        set(hSeq, 'Value', sel-1);
        refreshLists();
    end

    function onMoveDown(~,~)
        sel = get(hSeq, 'Value');
        if isempty(sel) || length(sel) > 1, return; end
        if sel >= length(seqIdx), return; end
        tmp = seqIdx(sel+1);
        seqIdx(sel+1) = seqIdx(sel);
        seqIdx(sel)   = tmp;
        set(hSeq, 'Value', sel+1);
        refreshLists();
    end

    function onValidate(~,~)
        % Build output
        userSequence = struct('type',{},'id',{});
        for ii = 1:length(seqIdx)
            idx = seqIdx(ii);
            userSequence(ii).type = items{idx}.type;
            userSequence(ii).id   = items{idx}.id;
        end
        stopOnFail = logical(get(hStopOnFail, 'Value'));
        cancelled  = false;

        % Partial selection: ask about remaining targets
        nSel = length(seqIdx);
        if nSel < nTotal
            nRemain = nTotal - nSel;
            answer = questdlg( ...
                sprintf(['%d of %d targets selected.\n\n' ...
                          'Auto-complete the remaining %d target(s)\n' ...
                          'using the backtrack solver after your sequence?'], ...
                         nSel, nTotal, nRemain), ...
                'GRIM — Partial Sequence', ...
                'Auto-complete', 'Validate only my sequence', 'Cancel', ...
                'Auto-complete');
            switch answer
                case 'Auto-complete'
                    autoComplete = true;
                case 'Validate only my sequence'
                    autoComplete = false;
                otherwise   % Cancel or closed
                    cancelled = true;
                    return;
            end
        else
            autoComplete = false;   % all selected, nothing to auto-complete
        end

        if ishandle(dlg), delete(dlg); end
    end

    function onCancel(~,~)
        cancelled = true;
        if ishandle(dlg), delete(dlg); end
    end

    function refreshLists()
        % Update left listbox
        if isempty(availIdx)
            set(hAvail, 'String', {'(all targets added)'}, 'Value', []);
        else
            lbls = cell(1, length(availIdx));
            for ii = 1:length(availIdx)
                lbls{ii} = items{availIdx(ii)}.label;
            end
            curVal = get(hAvail, 'Value');
            maxVal = length(lbls);
            if ~isempty(curVal)
                curVal(curVal > maxVal) = [];
            end
            set(hAvail, 'String', lbls, 'Value', curVal);
        end

        % Update right listbox with numbered labels
        if isempty(seqIdx)
            set(hSeq, 'String', {'(drag targets here)'}, 'Value', []);
        else
            lbls = cell(1, length(seqIdx));
            for ii = 1:length(seqIdx)
                lbls{ii} = sprintf('%2d. %s', ii, items{seqIdx(ii)}.label);
            end
            curVal = get(hSeq, 'Value');
            maxVal = length(lbls);
            if ~isempty(curVal)
                curVal(curVal > maxVal) = [];
            end
            set(hSeq, 'String', lbls, 'Value', curVal);
        end

        % Update status and Validate button
        nSel  = length(seqIdx);
        amber = [0.850 0.650 0.130];   % amber/yellow for partial selection

        if nSel == nTotal
            % All targets selected — full validation
            set(hStatus, 'String', sprintf('All %d targets selected', nTotal));
            set(hStatus, 'ForegroundColor', C.green);
            set(hBtnValidate, 'Enable', 'on');
        elseif nSel >= 1
            % Partial selection — allowed but flagged
            set(hStatus, 'String', ...
                sprintf('%d / %d targets selected (partial)', nSel, nTotal));
            set(hStatus, 'ForegroundColor', amber);
            set(hBtnValidate, 'Enable', 'on');
        else
            % Nothing selected — cannot validate
            set(hStatus, 'String', sprintf('0 / %d targets selected', nTotal));
            set(hStatus, 'ForegroundColor', C.dim);
            set(hBtnValidate, 'Enable', 'off');
        end
    end

end


%% ================================================================
%%  DATA READERS
%% ================================================================

function genData = readGenData(filepath)
% Read generator data file
    genData = [];
    if ~exist(filepath, 'file'), return; end
    try
        fid = fopen(filepath);
        D = textscan(fid, '%d%s%d%f%d%f%f%f%f%f%f%d%*[^\n]', ...
            'Delimiter', ',', 'CommentStyle', '%');
        fclose(fid);
        if numel(D) >= 5
            genData.ID    = double(D{1});
            genData.BusID = double(D{3});
            genData.Cap   = D{4};
            genData.BS    = double(D{5});
        end
    catch
        genData = [];
    end
end

function clData = readCLData(filepath)
% Read critical load data file
    clData = [];
    if ~exist(filepath, 'file'), return; end
    try
        fid = fopen(filepath);
        D = textscan(fid, '%d%s%d%f%f%d%*[^\n]', ...
            'Delimiter', ',', 'CommentStyle', '%');
        fclose(fid);
        if numel(D) >= 4
            clData.ID    = double(D{1});
            clData.BusID = double(D{3});
            clData.P     = D{4};
        end
    catch
        clData = [];
    end
end
