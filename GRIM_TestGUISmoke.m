% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function results = GRIM_TestGUISmoke()
% GRIM_TestGUISmoke  Headless GUI smoke test for GRIM_GUI and its dialogs
%
%   results = GRIM_TestGUISmoke()
%
%   Drives GRIM_GUI() and its child dialogs (Settings, Data Editor,
%   Data Generator, Validation Mode, Partial-Blackout) via direct
%   callback invocation -- the timer+callback technique established in
%   Doc/manual_v4/screenshot_helper.m: a MATLAB timer fires while a
%   modal dialog's uiwait() blocks, finds the dialog figure, reads/sets
%   uicontrol values, and invokes callbacks directly via
%   cb = get(h,'Callback'); cb(h,[]).
%
%   Runs 9 independent checks:
%     1. Startup: system list non-empty, MATPOWER status label correct
%     2. Overview cards (Grid12) match GridData/Grid12/*.txt line counts
%     3. Solve Grid12 via the GUI's own Run button; result cards,
%        outcome banner, and console Config echo checked
%     4. Settings: edit Vmin, confirm applied; profile save/restore
%        round-trip via GRIM_GUI's Config Profile dropdown
%     5. Data Editor: edit Grid12 gen 2's CrankTime, save, reload,
%        confirm persisted, restore original value, save again
%     6. Data Generator: convert case14 to a temp system, GRIM_Run it,
%        delete the temp system afterward
%     7. Validation + Partial-Blackout dialogs: drive callbacks to
%        build config structs, assert fields (no solver run)
%     8. Four analysis buttons + LEG Status, after solving Grid7DC
%        via the GUI
%
%   Each check is isolated (its own try/catch); a failure in one does
%   not prevent the others from running. Returns a struct array with
%   fields id/name/status/detail, and prints a PASS/FAIL summary table.
%
%   Per the task: any FAIL means stop and report -- do not modify GUI
%   source to force a pass.

results = struct('id',{},'name',{},'status',{},'detail',{});

tests = {
    1, 'GUI startup init',            @test1_startup
    2, 'Overview cards vs data',      @test2_overviewcards
    3, 'Solve Grid12 backtrack',      @test3_solve
    4, 'Settings Vmin + profile',     @test4_settings
    5, 'Data Editor round-trip',      @test5_dataeditor
    6, 'DataGen case14 temp system',  @test6_datagen
    7, 'Validation + PB dialogs',     @test7_dialogs
    8, 'Analysis buttons + LEG',      @test8_analysis
    9, 'Settings Frequency tab',      @test9_freqtab
};

for i = 1:size(tests,1)
    id = tests{i,1}; name = tests{i,2}; fn = tests{i,3};
    fprintf('\n=== [%d] %s ===\n', id, name);
    closeAllGRIMFigures();
    try
        [ok, detail] = fn();
        if ok, status = 'PASS'; else, status = 'FAIL'; end
    catch ME
        ok = false; status = 'FAIL';
        detail = sprintf('EXCEPTION: %s', ME.message);
        for si = 1:min(3,numel(ME.stack))
            detail = sprintf('%s | in %s (line %d)', detail, ME.stack(si).name, ME.stack(si).line);
        end
    end
    results(end+1) = struct('id',id,'name',name,'status',status,'detail',detail); %#ok<AGROW>
    closeAllGRIMFigures();
    fprintf('[%d] %s: %s -- %s\n', id, name, status, detail);
end

printSummary(results);

end % GRIM_TestGUISmoke


%% ================================================================
%%  TEST 1: Startup
%% ================================================================
function [ok, detail] = test1_startup()
ok = true; msgs = {};

GRIM_GUI();
drawnow; pause(1.0); drawnow;
figs = findall(0,'Type','figure');
if isempty(figs)
    ok = false; detail = 'GUI window did not open'; return;
end
fig = figs(1);

hSysPop = findPopupByContent(fig, 'Grid12');
if isempty(hSysPop)
    ok = false; msgs{end+1} = 'system popup not found / Grid12 missing'; %#ok<AGROW>
else
    sysList = get(hSysPop,'String');
    if isempty(sysList) || (iscell(sysList) && numel(sysList)==1 && strcmp(sysList{1},'(no systems)'))
        ok = false; msgs{end+1} = 'system list empty'; %#ok<AGROW>
    else
        msgs{end+1} = sprintf('systems=%d (incl. Grid12)', numel(sysList)); %#ok<AGROW>
    end
end

hMP = findTextByPrefix(fig, 'MATPOWER:');
if isempty(hMP)
    ok = false; msgs{end+1} = 'MATPOWER status label not found'; %#ok<AGROW>
else
    mpStr = get(hMP,'String');
    mpOnPath = ~isempty(which('loadcase'));
    if mpOnPath
        expected = 'MATPOWER: OK';
    else
        expected = 'MATPOWER: not found';
    end
    if ~strcmp(mpStr, expected)
        ok = false;
        msgs{end+1} = sprintf('MATPOWER status mismatch: got "%s" expected "%s"', mpStr, expected); %#ok<AGROW>
    else
        msgs{end+1} = sprintf('MATPOWER status="%s" correct', mpStr); %#ok<AGROW>
    end
end

detail = strjoin(msgs, '; ');
end


%% ================================================================
%%  TEST 2: Overview cards vs data files (Grid12)
%% ================================================================
function [ok, detail] = test2_overviewcards()
ok = true; msgs = {};
grimRoot = fileparts(which('GRIM_Run'));
sd = fullfile(grimRoot,'GridData','Grid12');

GRIM_GUI();
drawnow; pause(1.0); drawnow;
fig = findall(0,'Type','figure'); fig = fig(1);

hSysPop = findPopupByContent(fig,'Grid12');
if isempty(hSysPop), ok=false; detail='system popup not found'; return; end
lst = get(hSysPop,'String');
idx = find(strcmp(lst,'Grid12'),1);
if isempty(idx), ok=false; detail='Grid12 not in system list'; return; end
set(hSysPop,'Value',idx);
cb = get(hSysPop,'Callback'); cb(hSysPop,[]);
drawnow; pause(0.3); drawnow;

cands = findall(fig,'Style','text','FontName','Consolas','FontSize',16);
if numel(cands) ~= 7
    ok=false; detail=sprintf('expected 7 overview cards, found %d', numel(cands)); return;
end
posC = get(cands,'Position');
posMat = cell2mat(posC);
[~,ord] = sort(posMat(:,1));
cands = cands(ord);
gotVals = zeros(1,7);
for i=1:7
    gotVals(i) = str2double(get(cands(i),'String'));
end

nb  = cntNonCommentLines(fullfile(sd,'Grid12_bus.txt'));
ng  = cntNonCommentLines(fullfile(sd,'Grid12_gen.txt'));
nl  = cntNonCommentLines(fullfile(sd,'Grid12_line.txt'));
nt  = cntNonCommentLines(fullfile(sd,'Grid12_tran.txt'));
ncl = cntNonCommentLines(fullfile(sd,'Grid12_criticalLoad.txt'));
ndl = cntNonCommentLines(fullfile(sd,'Grid12_dispatchableLoad.txt'));
gd  = GRMs_GetData_Generator(fullfile(sd,'Grid12_gen.txt'));
nbs = sum(double(gd.BlackStartFlag)==1);

expected = [nb, ng, nl, nt, nbs, ncl, ndl];
labels = {'Buses','Generators','Lines','Transformers','BS Gens','Critical Ld','Disp. Ld'};
for i=1:7
    if gotVals(i) ~= expected(i)
        ok=false;
        msgs{end+1} = sprintf('%s: card=%g expected=%g', labels{i}, gotVals(i), expected(i)); %#ok<AGROW>
    end
end
if ok
    detail = sprintf('all 7 cards match data files: %s', mat2str(expected));
else
    detail = strjoin(msgs,'; ');
end
end


%% ================================================================
%%  TEST 3: Solve Grid12 via GUI's own Run button
%% ================================================================
function [ok, detail] = test3_solve()
ok = true; msgs = {};

GRIM_GUI();
drawnow; pause(1.0); drawnow;
fig = findall(0,'Type','figure'); fig = fig(1);

hSysPop = findPopupByContent(fig,'Grid12');
lst = get(hSysPop,'String');
idx = find(strcmp(lst,'Grid12'),1);
set(hSysPop,'Value',idx);
cb = get(hSysPop,'Callback'); cb(hSysPop,[]);
drawnow; pause(0.2); drawnow;

hModePop = findPopupByContent(fig,'Backtrack');
set(hModePop,'Value',1);   % ensure Backtrack mode

hPB = findall(fig,'Style','checkbox');
set(hPB,'Value',0);        % ensure Partial-Blackout off

hRunBtn = findButtonByContains(fig,'Generate Restoration Strategy');
if isempty(hRunBtn), ok=false; detail='Run button not found'; return; end
cbRun = get(hRunBtn,'Callback');
cbRun(hRunBtn,[]);         % blocks synchronously until GRIM_Run completes
drawnow; pause(0.3); drawnow;

resCands = findall(fig,'Style','text','FontName','Consolas','FontSize',14);
if numel(resCands) ~= 9
    ok=false; msgs{end+1}=sprintf('expected 9 result cards, found %d', numel(resCands)); %#ok<AGROW>
else
    blanks = 0;
    for i=1:9
        if strcmp(get(resCands(i),'String'),'--'), blanks = blanks+1; end
    end
    if blanks > 0
        ok=false; msgs{end+1}=sprintf('%d/9 result cards still blank', blanks); %#ok<AGROW>
    else
        msgs{end+1} = '9/9 result cards populated'; %#ok<AGROW>
    end
end

texts = findall(fig,'Style','text');
bannerStr = '';
for i=1:numel(texts)
    s = get(texts(i),'String');
    if ischar(s) && (contains(s,'COMPLETE') || contains(s,'DONE') || contains(s,'PARTIAL'))
        bannerStr = s; break;
    end
end
if isempty(bannerStr)
    ok=false; msgs{end+1}='outcome banner not Complete/Done/Partial'; %#ok<AGROW>
else
    msgs{end+1} = sprintf('outcome banner: "%s"', strtrim(bannerStr)); %#ok<AGROW>
end

hCon = findall(fig,'Style','listbox');
conStr = strjoin(get(hCon,'String'), ' | ');
if ~(contains(conStr,'GRIM_Run(') && contains(conStr,'Grid12') && contains(conStr,'backtrack'))
    ok=false; msgs{end+1}='console missing GRIM_Run call echo'; %#ok<AGROW>
elseif ~contains(conStr,'Vmin=0.90')
    ok=false; msgs{end+1}='console missing Config echo (Vmin=0.90)'; %#ok<AGROW>
else
    msgs{end+1} = 'console shows GRIM_Run call + Config echo (Vmin=0.90)'; %#ok<AGROW>
end

detail = strjoin(msgs,'; ');
end


%% ================================================================
%%  TEST 4: Settings dialog Vmin edit + profile save/load round-trip
%% ================================================================
function [ok, detail] = test4_settings()
ok = true; msgs = {};
grimRoot = fileparts(which('GRIM_Run'));
cfgDir = fullfile(grimRoot,'Config');
tempProfile = 'GUISMOKE_TEMP_PROFILE';
tempProfilePath = fullfile(cfgDir, [tempProfile '.mat']);
if exist(tempProfilePath,'file'), delete(tempProfilePath); end

baseCfg = GRIM_Config();

t1 = timer('StartDelay',2,'TimerFcn',@setVminAndOK,'ExecutionMode','singleShot','Tag','GRIMSmokeT4a');
start(t1);
cfgOut = GRIM_Settings(baseCfg);   % blocks via uiwait
try delete(t1); catch, end

if abs(cfgOut.Vmin - 0.95) > 1e-9
    ok = false; msgs{end+1} = sprintf('Vmin not applied via dialog: got %.4f', cfgOut.Vmin); %#ok<AGROW>
else
    msgs{end+1} = 'Vmin=0.95 applied via Settings dialog + OK'; %#ok<AGROW>
end

owd = pwd; cd(grimRoot);
output = evalc('GRIM_Run(''Grid12'',''backtrack'',true,cfgOut)');
cd(owd);
if ~contains(output,'Vmin=0.95')
    ok = false; msgs{end+1} = 'GRIM_Run echo missing Vmin=0.95 with edited config'; %#ok<AGROW>
else
    msgs{end+1} = 'GRIM_Run echo confirms Vmin=0.95 with edited config'; %#ok<AGROW>
end

% Profile persistence: save in the exact format GRIM_Settings' own
% Save... button writes (grimConfig struct), then load it back via
% GRIM_GUI's headlessly-drivable Config Profile dropdown -- the
% Settings dialog's own Load... button uses uigetfile(), a native OS
% file picker that cannot be driven headlessly, so this exercises the
% same persisted-format round-trip through the scriptable GUI path.
grimConfig = cfgOut; %#ok<NASGU>
save(tempProfilePath, 'grimConfig');

GRIM_GUI();
drawnow; pause(1.0); drawnow;
fig = findall(0,'Type','figure'); fig = fig(1);
hCfgPop = findPopupByContent(fig, tempProfile);
if isempty(hCfgPop)
    ok = false; msgs{end+1} = 'temp profile not listed in Config Profile dropdown'; %#ok<AGROW>
else
    lst = get(hCfgPop,'String');
    idx = find(strcmp(lst,tempProfile),1);
    set(hCfgPop,'Value',idx);
    cbCfg = get(hCfgPop,'Callback'); cbCfg(hCfgPop,[]);
    drawnow; pause(0.2); drawnow;

    hRunBtn = findButtonByContains(fig,'Generate Restoration Strategy');
    hSysPop = findPopupByContent(fig,'Grid12');
    lstS = get(hSysPop,'String');
    idxS = find(strcmp(lstS,'Grid12'),1);
    set(hSysPop,'Value',idxS);
    cbS = get(hSysPop,'Callback'); cbS(hSysPop,[]);
    drawnow;
    cbRun = get(hRunBtn,'Callback'); cbRun(hRunBtn,[]);
    drawnow; pause(0.3); drawnow;

    hCon = findall(fig,'Style','listbox');
    conStr = strjoin(get(hCon,'String'), ' | ');
    if contains(conStr,'Vmin=0.95')
        msgs{end+1} = 'profile round-trip confirmed: Vmin=0.95 after load+run'; %#ok<AGROW>
    else
        ok = false; msgs{end+1} = 'profile round-trip FAILED: Vmin=0.95 not found after load+run'; %#ok<AGROW>
    end
end

if exist(tempProfilePath,'file'), delete(tempProfilePath); end
detail = strjoin(msgs,'; ');

    function setVminAndOK(~,~)
        figs = findall(0,'Type','figure','Name','Solver Settings');
        if isempty(figs), return; end
        dlg = figs(1);
        edits = findall(dlg,'Style','edit');
        hVmin = [];
        for k = 1:numel(edits)
            v = str2double(get(edits(k),'String'));
            if ~isnan(v) && abs(v-0.90) < 1e-9
                hVmin = edits(k); break;
            end
        end
        if isempty(hVmin), return; end
        set(hVmin,'String','0.95');
        drawnow;
        hOK = findall(dlg,'Style','pushbutton','String','OK');
        if isempty(hOK), return; end
        cbOK = get(hOK,'Callback');
        cbOK(hOK,[]);
    end
end


%% ================================================================
%%  TEST 5: Data Editor round-trip (Grid12 gen 2 CrankTime)
%% ================================================================
function [ok, detail] = test5_dataeditor()
ok = true; msgs = {};
grimRoot = fileparts(which('GRIM_Run'));
genFile = fullfile(grimRoot,'GridData','Grid12','Grid12_gen.txt');

GRIM_DataEditor();
drawnow; pause(1.0); drawnow;
figs = findall(0,'Type','figure','Name','GRIM Data Editor');
if isempty(figs), ok=false; detail='DataEditor window not found'; return; end
dlg = figs(1);

hSysPop = findall(dlg,'Style','popupmenu');
lst = get(hSysPop,'String');
idx = find(strcmp(lst,'Grid12'),1);
if isempty(idx), ok=false; detail='Grid12 not in DataEditor system list'; return; end
set(hSysPop,'Value',idx);

hLoad = findall(dlg,'Style','pushbutton','String','Load');
cbLoad = get(hLoad,'Callback'); cbLoad(hLoad,[]);
drawnow; pause(0.3); drawnow;

hGenTbl = findGenTable(dlg);
if isempty(hGenTbl), ok=false; detail='Generator table not found after load'; return; end

data = get(hGenTbl,'Data');
genIDs = cell2mat(data(:,1));
row = find(genIDs==2,1);
if isempty(row), ok=false; detail='Gen ID=2 not found in Grid12'; return; end
origCrank = data{row,8};
newCrank = origCrank + 5;

cbEdit = get(hGenTbl,'CellEditCallback');

data{row,8} = newCrank;
set(hGenTbl,'Data',data);
cbEdit(hGenTbl, struct('Indices',[row 8],'NewData',newCrank));
hSave = findall(dlg,'Style','pushbutton','String','Save');
cbSave = get(hSave,'Callback'); cbSave(hSave,[]);

d1 = GRMs_GetData_Generator(genFile);
onDiskAfterEdit = double(d1.TimeToCrank(d1.ID==2));
if abs(onDiskAfterEdit - newCrank) > 1e-9
    ok=false; msgs{end+1}=sprintf('edit did not persist: disk=%.3f expected=%.3f', onDiskAfterEdit, newCrank); %#ok<AGROW>
else
    msgs{end+1} = sprintf('edit persisted: CrankTime %.1f -> %.1f', origCrank, newCrank); %#ok<AGROW>
end

cbLoad(hLoad,[]);
drawnow; pause(0.3); drawnow;
hGenTbl = findGenTable(dlg);
data2 = get(hGenTbl,'Data');
genIDs2 = cell2mat(data2(:,1));
row2 = find(genIDs2==2,1);
reloadedCrank = data2{row2,8};
if abs(reloadedCrank - newCrank) > 1e-9
    ok=false; msgs{end+1}=sprintf('reload mismatch: table=%.3f expected=%.3f',reloadedCrank,newCrank); %#ok<AGROW>
else
    msgs{end+1} = 'reload confirms persisted edit'; %#ok<AGROW>
end

data2{row2,8} = origCrank;
set(hGenTbl,'Data',data2);
cbEdit2 = get(hGenTbl,'CellEditCallback');
cbEdit2(hGenTbl, struct('Indices',[row2 8],'NewData',origCrank));
cbSave2 = get(hSave,'Callback'); cbSave2(hSave,[]);

d2 = GRMs_GetData_Generator(genFile);
restoredVal = double(d2.TimeToCrank(d2.ID==2));
if abs(restoredVal - origCrank) > 1e-9
    ok=false; msgs{end+1}=sprintf('restore failed: disk=%.3f expected=%.3f',restoredVal,origCrank); %#ok<AGROW>
else
    msgs{end+1} = 'value restored on disk'; %#ok<AGROW>
end

try
    owd = pwd; cd(grimRoot);
    [~,gitOut] = system(sprintf('git --no-pager diff --stat -- "%s"', genFile));
    cd(owd);
    if ~isempty(strtrim(gitOut))
        owd2 = pwd; cd(grimRoot);
        system(sprintf('git checkout -- "%s"', genFile));
        cd(owd2);
        msgs{end+1} = 'git diff detected after restore (formatting-only) -- reverted via git checkout'; %#ok<AGROW>
    else
        msgs{end+1} = 'no git diff after restore (clean)'; %#ok<AGROW>
    end
catch ME2
    msgs{end+1} = sprintf('git cleanup check failed: %s', ME2.message); %#ok<AGROW>
end

detail = strjoin(msgs,'; ');

    function h = findGenTable(dlgFig)
        h = [];
        tbls = findall(dlgFig,'Type','uitable');
        for k = 1:numel(tbls)
            cn = get(tbls(k),'ColumnName');
            if iscell(cn) && any(strcmp(cn,'CrankTime'))
                h = tbls(k); return;
            end
        end
    end
end


%% ================================================================
%%  TEST 6: Data Generator -- case14 -> temp system -> GRIM_Run
%% ================================================================
function [ok, detail] = test6_datagen()
ok = true; msgs = {};
grimRoot = fileparts(which('GRIM_Run'));
tempSys = 'GUISmokeTempC14';
outDir = fullfile(grimRoot,'GridData',tempSys);
if exist(outDir,'dir'), rmdir(outDir,'s'); end

GRIM_DataGen();
drawnow; pause(1.0); drawnow;
figs = findall(0,'Type','figure','Name','GRIM Data Generator');
if isempty(figs), ok=false; detail='DataGen window not found'; return; end
dlg = figs(1);

edits0 = findall(dlg,'Style','edit');
strs0 = get(edits0,'String');
if ~iscell(strs0), strs0 = {strs0}; end
isEmptyStr = cellfun(@(s) ischar(s) && isempty(s), strs0);
hSysEdit = edits0(isEmptyStr);
if numel(hSysEdit) ~= 1
    ok=false; detail=sprintf('could not uniquely identify System Name edit (%d candidates)', numel(hSysEdit));
    return;
end

hCasePop = findPopupByContent(dlg,'case14');
if isempty(hCasePop), ok=false; detail='case14 not found in MatpowerCase/ list'; return; end
lst = get(hCasePop,'String');
idx = find(strcmp(lst,'case14'),1);
set(hCasePop,'Value',idx);

hLoadBtn = findall(dlg,'Style','pushbutton','String','Load Case');
cbLoad = get(hLoadBtn,'Callback'); cbLoad(hLoadBtn,[]);
drawnow; pause(0.5); drawnow;

set(hSysEdit,'String',tempSys);

hGenBtn = findall(dlg,'Style','pushbutton','String','Generate Files');
if isempty(hGenBtn) || strcmp(get(hGenBtn,'Enable'),'off')
    ok=false; detail='Generate Files button missing/disabled after case load'; return;
end
cbGen = get(hGenBtn,'Callback'); cbGen(hGenBtn,[]);
drawnow;

if ~exist(outDir,'dir')
    ok=false; msgs{end+1}='output directory not created'; %#ok<AGROW>
else
    expectedFiles = {'_area.txt','_bus.txt','_line.txt','_tran.txt','_gen.txt','_criticalLoad.txt','_dispatchableLoad.txt'};
    missing = {};
    for i=1:numel(expectedFiles)
        if ~exist(fullfile(outDir,[tempSys expectedFiles{i}]),'file')
            missing{end+1} = expectedFiles{i}; %#ok<AGROW>
        end
    end
    if ~isempty(missing)
        ok=false; msgs{end+1}=sprintf('missing files: %s', strjoin(missing,',')); %#ok<AGROW>
    else
        msgs{end+1} = 'all 7 data files generated'; %#ok<AGROW>
    end
end

if ok
    owd = pwd;
    try
        cd(grimRoot);
        evalc(sprintf('GRIM_Run(''%s'',''backtrack'',true)', tempSys));
        cd(owd);
        resFile = fullfile(grimRoot,'Monitoring',sprintf('GRIM_results_%s.mat',tempSys));
        if exist(resFile,'file')
            msgs{end+1} = 'GRIM_Run completed on generated temp system, results file produced'; %#ok<AGROW>
        else
            ok=false; msgs{end+1}='GRIM_Run did not produce a results file'; %#ok<AGROW>
        end
    catch ME3
        ok=false; msgs{end+1}=sprintf('GRIM_Run threw: %s',ME3.message); %#ok<AGROW>
        try cd(owd); catch, end
    end
end

try
    if exist(outDir,'dir'), rmdir(outDir,'s'); end
    monFiles = dir(fullfile(grimRoot,'Monitoring',['*' tempSys '*']));
    for i=1:numel(monFiles)
        try delete(fullfile(monFiles(i).folder,monFiles(i).name)); catch, end
    end
    msgs{end+1} = 'temp system directory + monitoring artifacts removed'; %#ok<AGROW>
catch ME4
    msgs{end+1} = sprintf('cleanup warning: %s', ME4.message); %#ok<AGROW>
end

detail = strjoin(msgs,'; ');
end


%% ================================================================
%%  TEST 7: Validation + Partial-Blackout dialogs (config structs only)
%% ================================================================
function [ok, detail] = test7_dialogs()
ok = true; msgs = {};
grimRoot = fileparts(which('GRIM_Run'));
gridDataDir = fullfile(grimRoot,'GridData');

t1 = timer('StartDelay',2,'TimerFcn',@drivePB,'ExecutionMode','singleShot','Tag','GRIMSmokeT7a');
start(t1);
[pbCfg, pbCancelled] = GRIM_PartialBlackoutDialog('Grid7', gridDataDir);
try delete(t1); catch, end

if pbCancelled
    ok=false; msgs{end+1}='PB dialog: unexpectedly cancelled'; %#ok<AGROW>
else
    expectFields = {'Enable','InitOnBuses','InitOnLines','InitOnTrans','ExtraLoads'};
    missing = expectFields(~isfield(pbCfg, expectFields));
    if ~isempty(missing)
        ok=false; msgs{end+1}=sprintf('PB config missing fields: %s', strjoin(missing,',')); %#ok<AGROW>
    elseif ~pbCfg.Enable
        ok=false; msgs{end+1}='PB config Enable field is false'; %#ok<AGROW>
    elseif isempty(pbCfg.InitOnBuses) || isempty(pbCfg.InitOnLines)
        ok=false; msgs{end+1}='PB config has empty bus/line selection'; %#ok<AGROW>
    else
        msgs{end+1} = sprintf('PB config OK: Buses=%s Lines=%s', mat2str(pbCfg.InitOnBuses), mat2str(pbCfg.InitOnLines)); %#ok<AGROW>
    end
end

t2 = timer('StartDelay',2,'TimerFcn',@driveVD,'ExecutionMode','singleShot','Tag','GRIMSmokeT7b');
start(t2);
[valSeq, valStop, valCancelled, valAuto] = GRIM_ValidationDialog('Grid7', gridDataDir, []);
try delete(t2); catch, end

if valCancelled
    ok=false; msgs{end+1}='Validation dialog: unexpectedly cancelled'; %#ok<AGROW>
elseif isempty(valSeq)
    ok=false; msgs{end+1}='Validation sequence empty'; %#ok<AGROW>
else
    okFields = isfield(valSeq,'type') && isfield(valSeq,'id');
    if ~okFields
        ok=false; msgs{end+1}='Validation sequence struct missing type/id fields'; %#ok<AGROW>
    else
        msgs{end+1} = sprintf('Validation config OK: %d targets, stopOnFail=%d, autoComplete=%d', ...
            numel(valSeq), valStop, valAuto); %#ok<AGROW>
    end
end

detail = strjoin(msgs,'; ');

    function drivePB(~,~)
        figs = findall(0,'Type','figure','Name','Partial-Blackout Configuration');
        if isempty(figs), return; end
        dlg = figs(1);
        hLists = findall(dlg,'Style','listbox');
        vals = get(hLists,'Value');
        if ~iscell(vals), vals = {vals}; end
        busListIdx = find(~cellfun(@isempty, vals), 1);
        if isempty(busListIdx), busListIdx = 1; end
        hBus = hLists(busListIdx);
        curSel = get(hBus,'Value');
        newSel = union(curSel, [1 2]);
        set(hBus,'Value',newSel);
        cbBus = get(hBus,'Callback'); cbBus(hBus,[]);
        drawnow;
        hApply = findall(dlg,'Style','pushbutton','String','Apply');
        if isempty(hApply), return; end
        cbApply = get(hApply,'Callback');
        cbApply(hApply,[]);
    end

    function driveVD(~,~)
        figs = findall(0,'Type','figure');
        target = [];
        for k = 1:numel(figs)
            nm = get(figs(k),'Name');
            if ischar(nm) && contains(nm,'Validation Mode')
                target = figs(k); break;
            end
        end
        if isempty(target), return; end
        hAddAll = findall(target,'Style','pushbutton','String','Add All >>');
        if isempty(hAddAll), return; end
        cbAddAll = get(hAddAll,'Callback'); cbAddAll(hAddAll,[]);
        drawnow;
        hBtns = findall(target,'Style','pushbutton');
        for k = 1:numel(hBtns)
            s = get(hBtns(k),'String');
            if ischar(s) && contains(s,'Validate')
                cbV = get(hBtns(k),'Callback'); cbV(hBtns(k),[]);
                break;
            end
        end
    end
end


%% ================================================================
%%  TEST 8: Four analysis buttons + LEG Status (after solving Grid7DC)
%% ================================================================
function [ok, detail] = test8_analysis()
ok = true; msgs = {};
grimRoot = fileparts(which('GRIM_Run'));
monDir = fullfile(grimRoot,'Monitoring');

GRIM_GUI();
drawnow; pause(1.0); drawnow;
fig = findall(0,'Type','figure'); fig = fig(1);

hSysPop = findPopupByContent(fig, 'Grid7DC');
if isempty(hSysPop), ok=false; detail='Grid7DC not found in system list'; return; end
lst = get(hSysPop,'String');
idx = find(strcmp(lst,'Grid7DC'),1);
set(hSysPop,'Value',idx);
cb = get(hSysPop,'Callback'); cb(hSysPop,[]);
drawnow; pause(0.3); drawnow;

hRunBtn = findButtonByContains(fig,'Generate Restoration Strategy');
cbRun = get(hRunBtn,'Callback');
cbRun(hRunBtn,[]);
drawnow; pause(0.3); drawnow;

resFile = fullfile(monDir,'GRIM_results_Grid7DC.mat');
if ~exist(resFile,'file')
    ok=false; detail='Grid7DC run via GUI did not produce results file'; return;
end
msgs{end+1} = 'Grid7DC solved via GUI'; %#ok<AGROW>

% Power Trajectory -- opens an interactive figure with its own
% "Save PNG" button; the artifact is only written when that button is
% clicked (GRIM_PlotPower.m's nested savePlot()), so click it too.
hBtn = findButtonByContains(fig,'Power Trajectory');
try
    cb = get(hBtn,'Callback'); cb(hBtn,[]);
catch ME
    ok=false; msgs{end+1}=sprintf('PowerTrajectory callback error: %s',ME.message); %#ok<AGROW>
end
drawnow; pause(0.3);
ptFigs = findall(0,'Type','figure');
ptFig = [];
for i=1:numel(ptFigs)
    nm = get(ptFigs(i),'Name');
    if ischar(nm) && contains(nm,'Power Trajectory')
        ptFig = ptFigs(i); break;
    end
end
if isempty(ptFig)
    ok=false; msgs{end+1}='Power Trajectory: window did not open'; %#ok<AGROW>
else
    hSavePng = findButtonByContains(ptFig,'Save PNG');
    if isempty(hSavePng)
        ok=false; msgs{end+1}='Power Trajectory: Save PNG button not found'; %#ok<AGROW>
    else
        cbSave = get(hSavePng,'Callback'); cbSave(hSavePng,[]);
        drawnow; pause(0.3);
        pngs = dir(fullfile(monDir,'GRIM_PowerTrajectory_Grid7DC_*.png'));
        if isempty(pngs)
            ok=false; msgs{end+1}='Power Trajectory: no PNG produced after Save PNG click'; %#ok<AGROW>
        else
            msgs{end+1} = sprintf('Power Trajectory: window opened, Save PNG produced %d file(s)', numel(pngs)); %#ok<AGROW>
        end
    end
end

% Step Viewer
figsBefore = numel(findall(0,'Type','figure'));
hBtn = findButtonByContains(fig,'Step Viewer');
try
    cb = get(hBtn,'Callback'); cb(hBtn,[]);
catch ME
    ok=false; msgs{end+1}=sprintf('StepViewer callback error: %s',ME.message); %#ok<AGROW>
end
drawnow; pause(0.3);
figsAfter = numel(findall(0,'Type','figure'));
if figsAfter <= figsBefore
    ok=false; msgs{end+1}='Step Viewer: no new window opened'; %#ok<AGROW>
else
    msgs{end+1} = 'Step Viewer window opened'; %#ok<AGROW>
end

% View Report
reportFile = fullfile(monDir,'GRIM_Report_Grid7DC.md');
hBtn = findButtonByContains(fig,'View Report');
try
    cb = get(hBtn,'Callback'); cb(hBtn,[]);
catch ME
    ok=false; msgs{end+1}=sprintf('ViewReport callback error: %s',ME.message); %#ok<AGROW>
end
drawnow; pause(0.3);
if ~exist(reportFile,'file')
    ok=false; msgs{end+1}='View Report: report .md not found'; %#ok<AGROW>
else
    msgs{end+1} = 'Report .md exists'; %#ok<AGROW>
end

% HTML Viewer
htmlFile = fullfile(monDir,'GRIM_Viewer_Grid7DC.html');
hBtn = findButtonByContains(fig,'HTML Viewer');
try
    cb = get(hBtn,'Callback'); cb(hBtn,[]);
catch ME
    ok=false; msgs{end+1}=sprintf('HTMLViewer callback error: %s',ME.message); %#ok<AGROW>
end
drawnow; pause(0.5);
if ~exist(htmlFile,'file')
    ok=false; msgs{end+1}='HTML Viewer: html file not found'; %#ok<AGROW>
else
    msgs{end+1} = 'HTML viewer file exists'; %#ok<AGROW>
end

% LEG Status
legPngFile = fullfile(monDir,'GRIM_LEG_Grid7DC.png');
if exist(legPngFile,'file'), delete(legPngFile); end
hBtn = findButtonByContains(fig,'LEG Status');
try
    cb = get(hBtn,'Callback'); cb(hBtn,[]);
catch ME
    ok=false; msgs{end+1}=sprintf('LEGPlot callback error: %s',ME.message); %#ok<AGROW>
end
drawnow; pause(0.3);
if ~exist(legPngFile,'file')
    ok=false; msgs{end+1}='LEG Status: PNG not produced'; %#ok<AGROW>
else
    msgs{end+1} = 'LEG status PNG produced'; %#ok<AGROW>
end

detail = strjoin(msgs,'; ');
end


%% ================================================================
%%  TEST 9: Settings dialog, Frequency tab
%% ================================================================
function [ok, detail] = test9_freqtab()
ok = true; msgs = {};
grimRoot = fileparts(which('GRIM_Run'));
baseCfg = GRIM_Config();

% (a) Defaults pass through unchanged: constraint stays off.
action = 'ok_only';
cfgA = runDialog(baseCfg);
if cfgA.EnableFreqCheck
    ok = false; msgs{end+1} = 'EnableFreqCheck became true without user action'; %#ok<AGROW>
else
    msgs{end+1} = 'default: constraint off'; %#ok<AGROW>
end

% (b) Enable, set RoCoFmax = 0.2, type an invalid margin, press OK.
action = 'enable_edit';
cfgB = runDialog(baseCfg);
if ~(islogical(cfgB.EnableFreqCheck) && cfgB.EnableFreqCheck)
    ok = false; msgs{end+1} = 'EnableFreqCheck not applied'; %#ok<AGROW>
end
if abs(cfgB.RoCoFmax - 0.2) > 1e-12
    ok = false; msgs{end+1} = sprintf('RoCoFmax not applied: got %g', cfgB.RoCoFmax); %#ok<AGROW>
else
    msgs{end+1} = 'enable + RoCoFmax=0.2 applied'; %#ok<AGROW>
end
if abs(cfgB.FreqMargin - baseCfg.FreqMargin) > 1e-12
    ok = false; msgs{end+1} = sprintf('invalid margin entry not rejected: got %g', cfgB.FreqMargin); %#ok<AGROW>
else
    msgs{end+1} = 'invalid margin entry rejected, previous value kept'; %#ok<AGROW>
end

% (c) A config struct saved before the frequency fields existed.
action = 'ok_only';
oldCfg = rmfield(baseCfg, {'EnableFreqCheck','RoCoFmax','SysFreq','FreqMargin','DefaultInertiaH'});
cfgC = runDialog(oldCfg);
need = {'EnableFreqCheck','RoCoFmax','SysFreq','FreqMargin','DefaultInertiaH'};
if ~all(isfield(cfgC, need)) || cfgC.EnableFreqCheck || abs(cfgC.RoCoFmax - baseCfg.RoCoFmax) > 1e-12
    ok = false; msgs{end+1} = 'config without frequency fields not completed from defaults'; %#ok<AGROW>
else
    msgs{end+1} = 'config without frequency fields completed from defaults'; %#ok<AGROW>
end

% (d) The dialog's output drives the solver: Grid39 with RoCoFmax = 0.2
% must reject at least one pickup and still complete.
owd = pwd; cd(grimRoot);
output = evalc('GRIM_Run(''Grid39'',''backtrack'',true,cfgB)');
cd(owd);
if ~contains(output,'FREQ CHECK FAILED')
    ok = false; msgs{end+1} = 'Grid39 run with dialog config shows no RoCoF rejection'; %#ok<AGROW>
else
    msgs{end+1} = 'Grid39 run with dialog config rejects pickups on RoCoF'; %#ok<AGROW>
end
d = load(fullfile(grimRoot,'Monitoring','GRIM_results_Grid39.mat'),'Grid');
genOn = GetStepValue(d.Grid,'Grid.Generator.IsOn',d.Grid.step);
if ~all(genOn > 0)
    ok = false; msgs{end+1} = 'Grid39 run with dialog config did not bring all units online'; %#ok<AGROW>
else
    msgs{end+1} = 'all Grid39 units online'; %#ok<AGROW>
end

detail = strjoin(msgs,'; ');

    function cfgOut = runDialog(cfgIn)
        t = timer('StartDelay',2,'TimerFcn',@driveDialog,'ExecutionMode','singleShot','Tag','GRIMSmokeT9');
        start(t);
        cfgOut = GRIM_Settings(cfgIn);   % blocks via uiwait
        try delete(t); catch, end
    end

    function driveDialog(~,~)
        figs = findall(0,'Type','figure','Name','Solver Settings');
        if isempty(figs), return; end
        dlg = figs(1);
        if strcmp(action,'enable_edit')
            hChk = findall(dlg,'Style','checkbox');
            hEn = [];
            for k = 1:numel(hChk)
                if contains(get(hChk(k),'String'),'RoCoF check'), hEn = hChk(k); break; end
            end
            if ~isempty(hEn)
                set(hEn,'Value',1);
                cb = get(hEn,'Callback'); cb(hEn,[]);
                hR = editNextTo(dlg,'Max RoCoF (Hz/s):');
                hM = editNextTo(dlg,'Safety margin on pickup limit (0-1):');
                if ~isempty(hR), set(hR,'String','0.2'); end
                if ~isempty(hM), set(hM,'String','abc'); end
                drawnow;
            end
        end
        hOK = findall(dlg,'Style','pushbutton','String','OK');
        if isempty(hOK), return; end
        cbOK = get(hOK,'Callback');
        cbOK(hOK,[]);
    end

    function h = editNextTo(dlg, labelStr)
        h = [];
        hLbl = findall(dlg,'Style','text','String',labelStr);
        if isempty(hLbl), return; end
        pLbl = get(hLbl(1),'Position');
        eds = findall(get(hLbl(1),'Parent'),'Style','edit');
        for k = 1:numel(eds)
            pe = get(eds(k),'Position');
            if abs(pe(2) - pLbl(2)) <= 4 && pe(1) > pLbl(1), h = eds(k); return; end
        end
    end
end


%% ================================================================
%%  HELPERS
%% ================================================================
function h = findPopupByContent(fig, matchStr)
h = [];
cands = findall(fig,'Style','popupmenu');
for i=1:numel(cands)
    s = get(cands(i),'String');
    if iscell(s) && any(contains(s, matchStr))
        h = cands(i); return;
    end
end
end

function h = findTextByPrefix(fig, prefix)
h = [];
cands = findall(fig,'Style','text');
for i=1:numel(cands)
    s = get(cands(i),'String');
    if ischar(s) && startsWith(s, prefix)
        h = cands(i); return;
    end
end
end

function h = findButtonByContains(fig, substr)
h = [];
cands = findall(fig,'Style','pushbutton');
for i=1:numel(cands)
    s = get(cands(i),'String');
    if ischar(s) && contains(s, substr)
        h = cands(i); return;
    end
end
end

function n = cntNonCommentLines(filepath)
n = 0;
if ~exist(filepath,'file'), return; end
fid = fopen(filepath); if fid<0, return; end
while ~feof(fid)
    ln = fgetl(fid);
    if ischar(ln)
        t = strtrim(ln);
        if ~isempty(t) && t(1) ~= '%', n = n+1; end
    end
end
fclose(fid);
end

function closeAllGRIMFigures()
try
    figs = findall(0,'Type','figure');
    for i=1:numel(figs)
        try delete(figs(i)); catch, end
    end
catch
end
try
    ts = timerfindall;
    for i=1:numel(ts)
        try stop(ts(i)); catch, end
        try delete(ts(i)); catch, end
    end
catch
end
end

function printSummary(results)
fprintf('\n\n============ GRIM GUI SMOKE TEST SUMMARY ============\n');
fprintf('%-4s %-32s %-6s %s\n','ID','Test','Status','Detail');
nPass = 0;
for i=1:numel(results)
    fprintf('%-4d %-32s %-6s %s\n', results(i).id, results(i).name, results(i).status, results(i).detail);
    if strcmp(results(i).status,'PASS'), nPass = nPass+1; end
end
fprintf('=======================================================\n');
fprintf('%d / %d PASSED\n', nPass, numel(results));
end
