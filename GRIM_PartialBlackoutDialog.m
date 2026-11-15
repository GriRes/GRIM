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
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.
%
% AI-ASSISTED DEVELOPMENT NOTICE:
% Portions of this software were developed with the assistance of
% AI-based programming tools. All AI-generated code has been reviewed,
% tested, and validated by the author.
% ************************************************************


function [pbConfig, cancelled] = GRIM_PartialBlackoutDialog(systemName, gridDataDir)
% GRIM_PartialBlackoutDialog  Interactive dialog for partial-blackout setup
%
%   Three-panel dialog:
%     A. Select energized buses (BS buses pre-selected and locked)
%     B. Closed branches (auto-suggested from bus selection, user can adjust)
%     C. Extra bus loads (optional P/Q for loads beyond CL/DL)
%
%   Outputs:
%     pbConfig  - struct with fields:
%                   .Enable, .InitOnBuses, .InitOnLines, .InitOnTrans,
%                   .ExtraLoads (struct with .BusID, .P, .Q)
%     cancelled - true if user pressed Cancel or closed the dialog

pbConfig  = struct('Enable',false,'InitOnBuses',[],'InitOnLines',[], ...
                   'InitOnTrans',[],'ExtraLoads',struct('BusID',[],'P',[],'Q',[]));
cancelled = true;

%% ===== Load system data =====
sd  = fullfile(gridDataDir, systemName);
pre = systemName;

try
    busData  = GRMs_GetData_Bus(fullfile(sd, [pre '_bus.txt']));
    genData  = GRMs_GetData_Generator(fullfile(sd, [pre '_gen.txt']));
    lineData = GRMs_GetData_Line(fullfile(sd, [pre '_line.txt']));
    tranData = GRMs_GetData_Transformer(fullfile(sd, [pre '_tran.txt']));
    clData_  = GRMs_GetData_CriticalLoad(fullfile(sd, [pre '_criticalLoad.txt']));
    dlData_  = GRMs_GetData_DispatchableLoad(fullfile(sd, [pre '_dispatchableLoad.txt']));
catch ME
    errordlg(sprintf('Cannot load system data: %s', ME.message), 'GRIM');
    return;
end

nBus = length(busData.ID);

% Identify BS generator buses (always on, locked in UI)
bsFlag  = genData.BlackStartFlag;
bsBuses = unique(double(genData.BusID(bsFlag == 1)));

% Usable lines (post-filter)
useLines = find(lineData.OriginalUseableFlag == 1);
nLines   = length(useLines);
lineI_pp = zeros(1, nLines);  lineJ_pp = zeros(1, nLines);
for i = 1:nLines
    oi = useLines(i);
    lineI_pp(i) = double(lineData.OriginalI(oi));
    lineJ_pp(i) = double(lineData.OriginalJ(oi));
end

% Usable transformers
if ~isempty(tranData.OriginalID)
    useTrans = find(tranData.OriginalUseableFlag == 1);
else
    useTrans = [];
end
nTrans = length(useTrans);
tranI_pp = zeros(1, nTrans);  tranJ_pp = zeros(1, nTrans);
for i = 1:nTrans
    oi = useTrans(i);
    tranI_pp(i) = double(tranData.OriginalI(oi));
    tranJ_pp(i) = double(tranData.OriginalJ(oi));
end

%% ===== Build display strings =====
busStrings = cell(nBus, 1);
for i = 1:nBus
    bi = double(busData.ID(i));
    tags = {};
    if ismember(bi, bsBuses), tags{end+1} = 'BS'; end
    % Generators on this bus
    for gi = 1:length(genData.ID)
        if double(genData.BusID(gi)) == bi
            if genData.BlackStartFlag(gi) == 0
                tags{end+1} = sprintf('G%d', genData.ID(gi)); %#ok<AGROW>
            end
        end
    end
    % Critical loads on this bus
    for ci = 1:length(clData_.ID)
        if double(clData_.BusID(ci)) == bi
            tags{end+1} = sprintf('CL%d', clData_.ID(ci)); %#ok<AGROW>
        end
    end
    % Dispatchable loads on this bus
    for di = 1:length(dlData_.ID)
        if double(dlData_.BusID(di)) == bi
            tags{end+1} = sprintf('DL%d', dlData_.ID(di)); %#ok<AGROW>
        end
    end
    if isempty(tags)
        busStrings{i} = sprintf('Bus %d  "%s"', bi, busData.Name{i});
    else
        busStrings{i} = sprintf('Bus %d  "%s"  [%s]', bi, busData.Name{i}, strjoin(tags, ', '));
    end
end

lineStrings = cell(nLines, 1);
for i = 1:nLines
    oi = useLines(i);
    lineStrings{i} = sprintf('Line %d  "%s"  (%d — %d)', ...
        i, lineData.OriginalName{oi}, lineI_pp(i), lineJ_pp(i));
end
tranStrings = cell(nTrans, 1);
for i = 1:nTrans
    oi = useTrans(i);
    tranStrings{i} = sprintf('Trans %d  "%s"  (%d — %d)', ...
        i, tranData.OriginalName{oi}, tranI_pp(i), tranJ_pp(i));
end
branchStrings = [lineStrings; tranStrings];
nBranch = length(branchStrings);

%% ===== Colour palette (matches GRIM_GUI) =====
C.bg     = [0.086 0.098 0.133];
C.panel  = [0.106 0.118 0.157];
C.input  = [0.114 0.129 0.169];
C.accent = [0.000 0.545 0.647];
C.txt    = [0.843 0.867 0.910];
C.dim    = [0.431 0.471 0.537];
C.btnOK  = [0.235 0.537 0.635];
C.btnCan = [0.557 0.247 0.271];
fontName = 'Segoe UI';

%% ===== Layout =====
DW = 740;  DH = 680;
scr = get(0, 'ScreenSize');
dlg = figure('Name', 'Partial-Blackout Configuration', ...
    'NumberTitle','off','MenuBar','none','ToolBar','none', ...
    'Color', C.bg, 'Resize','off', ...
    'Position', [(scr(3)-DW)/2 (scr(4)-DH)/2 DW DH], ...
    'WindowStyle','modal','CloseRequestFcn',@onCancel);

yy = DH - 10;
LM = 20;  RW = DW - 40;

%% ----- Title -----
yy = yy - 24;
uicontrol(dlg,'Style','text','String', ...
    sprintf('Partial-Blackout Setup — %s', systemName), ...
    'Position',[LM yy RW 22],'FontSize',12,'FontWeight','bold', ...
    'FontName',fontName,'ForegroundColor',C.accent,'BackgroundColor',C.bg, ...
    'HorizontalAlignment','left');

%% ----- A. Energized Buses -----
yy = yy - 22;
uicontrol(dlg,'Style','text','String', ...
    'A.  Energized buses  (BS buses locked on):', ...
    'Position',[LM yy RW 16],'FontSize',10,'FontWeight','bold', ...
    'FontName',fontName,'ForegroundColor',C.txt,'BackgroundColor',C.bg, ...
    'HorizontalAlignment','left');

busListH = min(160, nBus * 18 + 10);
yy = yy - busListH;

% Pre-select BS buses
bsSelIdx = [];
for i = 1:nBus
    if ismember(double(busData.ID(i)), bsBuses)
        bsSelIdx(end+1) = i; %#ok<AGROW>
    end
end

hBusList = uicontrol(dlg,'Style','listbox','String',busStrings, ...
    'Position',[LM yy RW busListH],'Max',nBus,'Min',0,'Value',bsSelIdx, ...
    'FontSize',9,'FontName','Consolas', ...
    'BackgroundColor',C.input,'ForegroundColor',C.txt, ...
    'Callback',@onBusSelChange);

%% ----- B. Closed Branches -----
yy = yy - 24;
uicontrol(dlg,'Style','text','String', ...
    'B.  Closed branches  (auto-suggested; adjust if needed):', ...
    'Position',[LM yy RW 16],'FontSize',10,'FontWeight','bold', ...
    'FontName',fontName,'ForegroundColor',C.txt,'BackgroundColor',C.bg, ...
    'HorizontalAlignment','left');

branchListH = min(160, nBranch * 18 + 10);
yy = yy - branchListH;
hBranchList = uicontrol(dlg,'Style','listbox','String',branchStrings, ...
    'Position',[LM yy RW branchListH],'Max',nBranch,'Min',0,'Value',[], ...
    'FontSize',9,'FontName','Consolas', ...
    'BackgroundColor',C.input,'ForegroundColor',C.txt);

%% ----- C. Extra Bus Loads -----
yy = yy - 24;
uicontrol(dlg,'Style','text','String', ...
    'C.  Extra bus loads  (optional P/Q beyond CL and DL):', ...
    'Position',[LM yy RW 16],'FontSize',10,'FontWeight','bold', ...
    'FontName',fontName,'ForegroundColor',C.txt,'BackgroundColor',C.bg, ...
    'HorizontalAlignment','left');
yy = yy - 14;
uicontrol(dlg,'Style','text','String', ...
    'CL auto-included from data.  DL starts at 0 (OPF dispatches).  Enter any other loads here.', ...
    'Position',[LM yy RW 14],'FontSize',8,'FontName',fontName, ...
    'ForegroundColor',C.dim,'BackgroundColor',C.bg,'HorizontalAlignment','left');

loadTableH = max(80, min(120, 18 * 6));
yy = yy - loadTableH;
hLoadTable = uitable(dlg, 'Data', cell(0,4), ...
    'ColumnName', {'Bus ID','Bus Name','Extra P (MW)','Extra Q (MVAr)'}, ...
    'ColumnEditable', [false false true true], ...
    'ColumnWidth', {60, 200, 110, 110}, ...
    'Position', [LM yy RW loadTableH], ...
    'FontSize', 9, 'FontName', fontName, ...
    'BackgroundColor', [C.input; C.panel], ...
    'ForegroundColor', C.txt);

%% ----- Auto-derived summary -----
yy = yy - 40;
hAutoInfo = uicontrol(dlg,'Style','text','String','', ...
    'Position',[LM yy RW 36],'FontSize',9,'FontName',fontName, ...
    'ForegroundColor',C.accent,'BackgroundColor',C.bg, ...
    'HorizontalAlignment','left');

%% ----- OK / Cancel -----
btnW = 120;  btnH = 32;  btnY = 14;
uicontrol(dlg,'Style','pushbutton','String','Apply', ...
    'Position',[DW-2*btnW-30, btnY, btnW, btnH], ...
    'FontSize',10,'FontWeight','bold','FontName',fontName, ...
    'BackgroundColor',C.btnOK,'ForegroundColor',[1 1 1], ...
    'Callback',@onApply);
uicontrol(dlg,'Style','pushbutton','String','Cancel', ...
    'Position',[DW-btnW-15, btnY, btnW, btnH], ...
    'FontSize',10,'FontName',fontName, ...
    'BackgroundColor',C.btnCan,'ForegroundColor',[0.9 0.7 0.7], ...
    'Callback',@onCancel);

% Initial auto-suggest
onBusSelChange([],[]);

%% ===== Wait =====
uiwait(dlg);


%% ================================================================
%  CALLBACKS
%% ================================================================

    function onBusSelChange(~,~)
    % Update branch auto-suggestion and extra-loads table when bus
    % selection changes.
        selIdx = get(hBusList, 'Value');

        % Enforce BS buses always selected
        for bsi = 1:length(bsSelIdx)
            if ~ismember(bsSelIdx(bsi), selIdx)
                selIdx = sort(unique([selIdx, bsSelIdx(bsi)]));
            end
        end
        set(hBusList, 'Value', selIdx);
        selBuses = double(busData.ID(selIdx));

        % Auto-suggest: all branches whose BOTH endpoints are in selBuses
        autoSel = [];
        for li = 1:nLines
            if ismember(lineI_pp(li), selBuses) && ismember(lineJ_pp(li), selBuses)
                autoSel(end+1) = li; %#ok<AGROW>
            end
        end
        for ti = 1:nTrans
            if ismember(tranI_pp(ti), selBuses) && ismember(tranJ_pp(ti), selBuses)
                autoSel(end+1) = nLines + ti; %#ok<AGROW>
            end
        end
        set(hBranchList, 'Value', autoSel);

        % Rebuild extra-loads table, preserving user edits
        oldData = get(hLoadTable, 'Data');
        oldMap  = containers.Map('KeyType','int32','ValueType','any');
        if ~isempty(oldData)
            for ri = 1:size(oldData, 1)
                if ~isempty(oldData{ri,1})
                    oldMap(int32(oldData{ri,1})) = {oldData{ri,3}, oldData{ri,4}};
                end
            end
        end
        newData = cell(0, 4);
        for bi = 1:length(selBuses)
            b    = selBuses(bi);
            bIdx = find(busData.ID == b, 1);
            bNm  = busData.Name{bIdx};
            if oldMap.isKey(int32(b))
                v = oldMap(int32(b));
                newData(end+1,:) = {b, bNm, v{1}, v{2}}; %#ok<AGROW>
            else
                newData(end+1,:) = {b, bNm, 0, 0}; %#ok<AGROW>
            end
        end
        set(hLoadTable, 'Data', newData);

        % Update auto-derived summary: show which gens, CLs, DLs activate
        autoGens = [];  autoCLs = [];  autoDLs = [];
        for gi = 1:length(genData.ID)
            gbus = double(genData.BusID(gi));
            if ismember(gbus, selBuses)
                autoGens(end+1) = genData.ID(gi); %#ok<AGROW>
            end
        end
        for ci = 1:length(clData_.ID)
            cbus = double(clData_.BusID(ci));
            if ismember(cbus, selBuses)
                autoCLs(end+1) = clData_.ID(ci); %#ok<AGROW>
            end
        end
        for di = 1:length(dlData_.ID)
            dbus = double(dlData_.BusID(di));
            if ismember(dbus, selBuses)
                autoDLs(end+1) = dlData_.ID(di); %#ok<AGROW>
            end
        end
        infoStr = sprintf('Auto-derived:  Gens %s  |  CLs %s  |  DLs %s', ...
            mat2str(autoGens), mat2str(autoCLs), mat2str(autoDLs));
        set(hAutoInfo, 'String', infoStr);
    end


    function onApply(~,~)
        selIdx   = get(hBusList, 'Value');
        selBuses = double(busData.ID(selIdx));

        if length(selBuses) < 2
            errordlg('Select at least two buses (including BS bus).', 'GRIM');
            return;
        end

        branchSel = get(hBranchList, 'Value');
        if isempty(branchSel)
            errordlg('Select at least one branch.', 'GRIM');
            return;
        end

        % Split line / transformer IDs
        selLineIDs  = [];
        selTransIDs = [];
        for bi = 1:length(branchSel)
            si = branchSel(bi);
            if si <= nLines
                selLineIDs(end+1) = si; %#ok<AGROW>
            else
                selTransIDs(end+1) = si - nLines; %#ok<AGROW>
            end
        end

        %% ---- Connectivity check ----
        adj = containers.Map('KeyType','int32','ValueType','any');
        for li = 1:length(selLineIDs)
            bI = int32(lineI_pp(selLineIDs(li)));
            bJ = int32(lineJ_pp(selLineIDs(li)));
            if ~adj.isKey(bI), adj(bI) = []; end
            if ~adj.isKey(bJ), adj(bJ) = []; end
            adj(bI) = [adj(bI), bJ];
            adj(bJ) = [adj(bJ), bI];
        end
        for ti = 1:length(selTransIDs)
            bI = int32(tranI_pp(selTransIDs(ti)));
            bJ = int32(tranJ_pp(selTransIDs(ti)));
            if ~adj.isKey(bI), adj(bI) = []; end
            if ~adj.isKey(bJ), adj(bJ) = []; end
            adj(bI) = [adj(bI), bJ];
            adj(bJ) = [adj(bJ), bI];
        end

        vis = containers.Map('KeyType','int32','ValueType','logical');
        sB  = int32(selBuses(1));
        vis(sB) = true;
        q = sB;  h = 1;
        while h <= length(q)
            c = q(h); h = h + 1;
            if adj.isKey(c)
                nb = adj(c);
                for ni = 1:length(nb)
                    if ~vis.isKey(nb(ni))
                        vis(nb(ni)) = true;
                        q(end+1) = nb(ni); %#ok<AGROW>
                    end
                end
            end
        end

        unreached = [];
        for bi = 1:length(selBuses)
            if ~vis.isKey(int32(selBuses(bi)))
                unreached(end+1) = selBuses(bi); %#ok<AGROW>
            end
        end
        if ~isempty(unreached)
            errordlg(sprintf(['NOT fully connected.\n' ...
                'Bus(es) %s unreachable from bus %d.\n\n' ...
                'Add branches or remove isolated buses.'], ...
                mat2str(unreached), selBuses(1)), ...
                'GRIM — Connectivity Error');
            return;
        end

        %% ---- Extract extra loads ----
        tData   = get(hLoadTable, 'Data');
        elBusID = [];  elP = [];  elQ = [];
        if ~isempty(tData)
            for ri = 1:size(tData, 1)
                pv = tData{ri,3};
                qv = tData{ri,4};
                if ischar(pv), pv = str2double(pv); end
                if ischar(qv), qv = str2double(qv); end
                if isnan(pv), pv = 0; end
                if isnan(qv), qv = 0; end
                if abs(pv) > 1e-10 || abs(qv) > 1e-10
                    elBusID(end+1) = tData{ri,1}; %#ok<AGROW>
                    elP(end+1)     = pv;           %#ok<AGROW>
                    elQ(end+1)     = qv;           %#ok<AGROW>
                end
            end
        end

        %% ---- Output ----
        pbConfig.Enable      = true;
        pbConfig.InitOnBuses = selBuses(:)';
        pbConfig.InitOnLines = selLineIDs(:)';
        pbConfig.InitOnTrans = selTransIDs(:)';
        pbConfig.ExtraLoads  = struct('BusID',elBusID,'P',elP,'Q',elQ);
        cancelled = false;

        if ishandle(dlg), delete(dlg); end
    end

    function onCancel(~,~)
        cancelled = true;
        if ishandle(dlg), delete(dlg); end
    end

end
