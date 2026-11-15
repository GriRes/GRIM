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


function GRIM_GenViewer(Grid)
% GRIM_GenViewer  Generate interactive HTML restoration viewer
%
%   GRIM_GenViewer(Grid)       Generate from Grid workspace variable
%   GRIM_GenViewer('Grid12')   Load from Monitoring/GRIM_results_Grid12.mat
%   GRIM_GenViewer             Auto-detect most recent results file
%
%   Output: GRIM_Viewer_{SystemName}.html (open in any browser)
%
%   Typical workflow:
%     >> GRIM_Run('Grid12','backtrack');
%     >> GRIM_GenViewer(Grid);           % HTML generated, done!
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later

%% ===== Input handling =====
sysName = 'Unknown';
if nargin == 0
    candidates = [dir('Monitoring/GRIM_results_*.mat'); dir('GRIM_results_*.mat')];
    if isempty(candidates)
        error('No GRIM results file found. Run GRIM_Run first, or provide Grid struct.');
    end
    [~, idx] = max([candidates.datenum]);
    fpath = fullfile(candidates(idx).folder, candidates(idx).name);
    fprintf('Loading: %s\n', fpath);
    tmp = load(fpath); Grid = tmp.Grid;
    sysName = extractSysName(candidates(idx).name);
elseif ischar(Grid) || isstring(Grid)
    sysName = char(Grid);
    fpath = fullfile('Monitoring', ['GRIM_results_' sysName '.mat']);
    if ~exist(fpath, 'file'); fpath = ['GRIM_results_' sysName '.mat']; end
    if ~exist(fpath, 'file'); error('Cannot find: %s', fpath); end
    fprintf('Loading: %s\n', fpath);
    tmp = load(fpath); Grid = tmp.Grid;
else
    % Grid struct passed directly - try to detect name
    try
        candidates = [dir('Monitoring/GRIM_results_*.mat'); dir('GRIM_results_*.mat')];
        if ~isempty(candidates)
            [~, idx] = max([candidates.datenum]);
            sysName = extractSysName(candidates(idx).name);
        end
    catch
    end
end

%% ===== Extract dimensions =====
nSteps = Grid.step;
nBus   = numel(Grid.Bus.ID);
nLine  = numel(Grid.Line.ID);
nTran  = numel(Grid.Transformer.ID);
nGen   = numel(Grid.Generator.ID);
nCL    = numel(Grid.Load.CriticalLoad.ID);
nDL    = numel(Grid.Load.DispatchableLoad.ID);

fprintf('System: %s (%d buses, %d lines, %d trans, %d gens, %d steps)\n', ...
    sysName, nBus, nLine, nTran, nGen, nSteps);

%% ===== Auto-layout =====
pos = computeLayout(nBus, Grid.Line.I, Grid.Line.J, ...
    Grid.Transformer.I, Grid.Transformer.J);

%% ===== Build JSON data =====
json = '{';

% --- Dimensions ---
json = [json sprintf('"nBus":%d,"nLine":%d,"nTran":%d,"nGen":%d,"nCL":%d,"nDL":%d,"nSteps":%d,', ...
    nBus, nLine, nTran, nGen, nCL, nDL, nSteps)];

% --- Buses ---
json = [json '"buses":['];
for i = 1:nBus
    json = [json sprintf('{"id":%d,"x":%.1f,"y":%.1f}', i, pos(i,1), pos(i,2))];
    if i < nBus; json = [json ',']; end
end
json = [json '],'];

% --- Lines ---
lineNames = ensureCell(Grid.Line.Name);
json = [json '"lines":['];
for i = 1:nLine
    json = [json sprintf('{"id":%d,"name":"%s","from":%d,"to":%d,"B":%.6f,"time":%d}', ...
        i, lineNames{i}, Grid.Line.I(i), Grid.Line.J(i), Grid.Line.B(i), Grid.Line.Time(i))];
    if i < nLine; json = [json ',']; end
end
json = [json '],'];

% --- Transformers ---
tranNames = ensureCell(Grid.Transformer.Name);
json = [json '"transformers":['];
for i = 1:nTran
    json = [json sprintf('{"id":%d,"name":"%s","from":%d,"to":%d,"time":%d}', ...
        i, tranNames{i}, Grid.Transformer.I(i), Grid.Transformer.J(i), Grid.Transformer.Time(i))];
    if i < nTran; json = [json ',']; end
end
json = [json '],'];

% --- Generators ---
genNames = ensureCell(Grid.Generator.Name);
json = [json '"generators":['];
for i = 1:nGen
    json = [json sprintf('{"id":%d,"name":"%s","bus":%d,"cap":%.4f,"bs":%s,"ramp":%.4f,"sr":%.4f,"crank":%.1f,"minOut":%.4f,"startTime":%.2f}', ...
        i, genNames{i}, Grid.Generator.BusID(i), Grid.Generator.Capacity(i), ...
        boolStr(Grid.Generator.BlackStartFlag(i)), Grid.Generator.RampingRate(i), ...
        Grid.Generator.StartRequirement(i), double(Grid.Generator.TimeToCrank(i)), ...
        Grid.Generator.MinOutputRate(i), Grid.Generator.StartTime(i))];
    if i < nGen; json = [json ',']; end
end
json = [json '],'];

% --- Critical loads ---
clNames = ensureCell(Grid.Load.CriticalLoad.Name);
json = [json '"critLoads":['];
for i = 1:nCL
    json = [json sprintf('{"id":%d,"name":"%s","bus":%d,"P":%.6f,"Q":%.6f}', ...
        i, clNames{i}, Grid.Load.CriticalLoad.BusID(i), ...
        Grid.Load.CriticalLoad.P(i), Grid.Load.CriticalLoad.Q(i))];
    if i < nCL; json = [json ',']; end
end
json = [json '],'];

% --- Dispatchable loads ---
dlNames = ensureCell(Grid.Load.DispatchableLoad.Name);
json = [json '"dispLoads":['];
for i = 1:nDL
    json = [json sprintf('{"id":%d,"name":"%s","bus":%d,"P":%.6f}', ...
        i, dlNames{i}, Grid.Load.DispatchableLoad.BusID(i), ...
        Grid.Load.DispatchableLoad.P(i))];
    if i < nDL; json = [json ',']; end
end
json = [json '],'];

% --- LEG loads ---
hasLEG_v = isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID);
nLEG_v = 0;
if hasLEG_v; nLEG_v = length(Grid.Load.LEG.ID); end
json = [json '"legLoads":['];
if hasLEG_v
    legNames_v = ensureCell(Grid.Load.LEG.Name);
    for i = 1:nLEG_v
        json = [json sprintf('{"id":%d,"name":"%s","bus":%d,"P_nom":%.6f,"T_fuel_h":%.1f,"Priority":%d}', ...
            i, legNames_v{i}, Grid.Load.LEG.BusID(i), ...
            Grid.Load.LEG.P_nom(i), Grid.Load.LEG.T_fuel_h(i), Grid.Load.LEG.Priority(i))];
        if i < nLEG_v; json = [json ',']; end
    end
end
json = [json sprintf('],"nLEG":%d,', nLEG_v)];

% --- OPF Monitor lookup ---
hasMonitor = isfield(Grid, 'OPF_Monitor') && ~isempty(Grid.OPF_Monitor);
opfByStep = containers.Map('KeyType', 'int32', 'ValueType', 'int32');
if hasMonitor
    nMon = numel(Grid.OPF_Monitor);
    for mi = 1:nMon
        opfByStep(int32(Grid.OPF_Monitor(mi).step)) = int32(mi);
    end
end

% --- Steps ---
json = [json '"steps":['];
for s = 0:nSteps
    fn = sprintf('Step_%d', s);
    t = double(Grid.Time.(fn));

    busOnArr  = double(Grid.Bus.IsOn.(fn));
    lineOnArr = double(Grid.Line.IsOn.(fn));
    genOnArr  = double(Grid.Generator.IsOn.(fn));
    genPArr   = double(Grid.Generator.P_Out.(fn));
    clOnArr   = double(Grid.Load.CriticalLoad.IsOn.(fn));
    dlOnArr   = double(Grid.Load.DispatchableLoad.IsOn.(fn));
    tranOnArr = [];
    if nTran > 0; tranOnArr = double(Grid.Transformer.IsOn.(fn)); end

    try dlPArr = double(Grid.Load.DispatchableLoad.P_Out.(fn));
    catch; dlPArr = zeros(1, nDL); end

    busOn   = find(busOnArr(:)');
    linesOn = find(lineOnArr(:)');
    transOn = find(tranOnArr(:)');
    genOn   = find(genOnArr(:)');
    clOnIds = find(clOnArr(:)');
    dlOnIds = find(dlOnArr(:)');

    % New components
    if s > 0
        prevFn = sprintf('Step_%d', s-1);
        prevBus  = double(Grid.Bus.IsOn.(prevFn));
        prevLine = double(Grid.Line.IsOn.(prevFn));
        prevGen  = double(Grid.Generator.IsOn.(prevFn));
        prevCL   = double(Grid.Load.CriticalLoad.IsOn.(prevFn));
        prevDL   = double(Grid.Load.DispatchableLoad.IsOn.(prevFn));
        prevTran = [];
        if nTran > 0; prevTran = double(Grid.Transformer.IsOn.(prevFn)); end

        newBuses = find((busOnArr(:) & ~prevBus(:))');
        newLines = find((lineOnArr(:) & ~prevLine(:))');
        genStarted = find((genOnArr(:) & ~prevGen(:))');
        newCL = find((clOnArr(:) & ~prevCL(:))');
        newDL = find((dlOnArr(:) & ~prevDL(:))');
        newTrans = [];
        if nTran > 0; newTrans = find((tranOnArr(:) & ~prevTran(:))'); end
    else
        newBuses = busOn; newLines = linesOn; newTrans = transOn;
        genStarted = genOn; newCL = clOnIds; newDL = dlOnIds;
    end

    % Target
    target = 'null';
    if ~isempty(genStarted)
        gid = genStarted(1);
        target = sprintf('"%s@Bus%d"', genNames{gid}, Grid.Generator.BusID(gid));
    end

    % Depth
    depth = 'null';
    if s > 0
        try depth = sprintf('%d', Grid.Parameters.D.(fn)); catch; end
    end

    % Gen status
    genStatus = cell(1, nGen);
    for gi = 1:nGen
        if ~genOnArr(gi)
            genStatus{gi} = 'Offline';
        elseif Grid.Generator.BlackStartFlag(gi)
            genStatus{gi} = 'Online (BS)';
        elseif genPArr(gi) < -1e-6
            crankDone = Grid.Generator.StartTime(gi) + double(Grid.Generator.TimeToCrank(gi));
            genStatus{gi} = sprintf('Cranking (done@%.1f)', crankDone);
        elseif ismember(gi, genStarted) && abs(genPArr(gi)) < 1e-5
            crankDone = Grid.Generator.StartTime(gi) + double(Grid.Generator.TimeToCrank(gi));
            genStatus{gi} = sprintf('Cranking (done@%.1f)', crankDone);
        else
            genStatus{gi} = 'Ramping';
        end
    end

    % Build step JSON
    sj = sprintf('{"step":%d,"time":%.2f,"target":%s,"depth":%s,', s, t, target, depth);
    sj = [sj '"busOn":' arrJson(busOn) ','];
    sj = [sj '"linesOn":' arrJson(linesOn) ','];
    sj = [sj '"transOn":' arrJson(transOn) ','];
    sj = [sj '"newBuses":' arrJson(newBuses) ','];
    sj = [sj '"newLines":' arrJson(newLines) ','];
    sj = [sj '"newTrans":' arrJson(newTrans) ','];
    sj = [sj '"genOn":' arrJson(genOn) ','];
    sj = [sj '"genStarted":' arrJson(genStarted) ','];
    sj = [sj '"newCL":' arrJson(newCL) ','];
    sj = [sj '"newDL":' arrJson(newDL) ','];
    sj = [sj '"critLoadsOn":' arrJson(clOnIds) ','];
    sj = [sj '"dispLoadsOn":' arrJson(dlOnIds) ','];

    % genP dict
    sj = [sj '"genP":{'];
    for gi = 1:nGen
        sj = [sj sprintf('"%d":%.6f', gi, safeNum(genPArr(gi)))];
        if gi < nGen; sj = [sj ',']; end
    end
    sj = [sj '},'];

    % genStatus dict
    sj = [sj '"genStatus":{'];
    for gi = 1:nGen
        sj = [sj sprintf('"%d":"%s"', gi, genStatus{gi})];
        if gi < nGen; sj = [sj ',']; end
    end
    sj = [sj '},'];

    % busV dict
    sj = [sj '"busV":{'];
    vEntries = {};
    if hasMonitor && s > 0 && opfByStep.isKey(int32(s))
        mi = opfByStep(int32(s));
        mon = Grid.OPF_Monitor(mi);
        busIds = double(mon.bus_id);
        busVm  = double(mon.bus_Vm);
        for vi = 1:numel(busIds)
            vEntries{end+1} = sprintf('"%d":%.6f', busIds(vi), safeNum(busVm(vi)));
        end
    elseif s == 0
        for bi = busOn
            vEntries{end+1} = sprintf('"%d":1.0', bi);
        end
    end
    sj = [sj strjoin(vEntries, ',') '},'];

    % branchFlow array
    sj = [sj '"branchFlow":['];
    bfEntries = {};
    if hasMonitor && s > 0 && opfByStep.isKey(int32(s))
        mi = opfByStep(int32(s));
        mon = Grid.OPF_Monitor(mi);
        for bf = 1:numel(mon.branch_from)
            bfEntries{end+1} = sprintf('{"from":%d,"to":%d,"Pf":%.6f,"Sf":%.6f}', ...
                mon.branch_from(bf), mon.branch_to(bf), ...
                safeNum(abs(mon.branch_Pf(bf))), safeNum(mon.branch_Sf(bf)));
        end
    end
    sj = [sj strjoin(bfEntries, ',') '],'];

    % dlP dict
    sj = [sj '"dlP":{'];
    dlEntries = {};
    for di = dlOnIds(:)'
        dlEntries{end+1} = sprintf('"%d":%.6f', di, safeNum(dlPArr(di)));
    end
    sj = [sj strjoin(dlEntries, ',') '},'];

    % legP dict and legOn array
    sj = [sj '"legP":{'];
    legPEntries = {};
    if hasLEG_v
        for li = 1:nLEG_v
            lpg = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', s);
            if ~isempty(lpg)
                legPEntries{end+1} = sprintf('"%d":%.6f', li, safeNum(lpg(li)));
            end
        end
    end
    sj = [sj strjoin(legPEntries, ',') '},'];
    sj = [sj '"legOn":['];
    legOnIds = {};
    if hasLEG_v
        llo = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', s);
        lpg2 = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', s);
        if ~isempty(llo)
            for li = 1:nLEG_v
                if llo(li) > 0 || (~isempty(lpg2) && lpg2(li) > 1e-8)
                    legOnIds{end+1} = sprintf('%d', li);
                end
            end
        end
    end
    sj = [sj strjoin(legOnIds, ',') '],'];

    % Totals
    totalGen  = sum(genPArr(genPArr > 0));
    totalCrank = sum(genPArr(genPArr < 0));
    clPon = sum(Grid.Load.CriticalLoad.P(clOnArr > 0));
    dlPon = sum(dlPArr(dlOnArr > 0));
    legPon = 0;
    if hasLEG_v
        lpg3 = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', s);
        if ~isempty(lpg3); legPon = sum(lpg3(lpg3 > 0)); end
    end
    totalLoad = clPon + dlPon + legPon;
    totalLoss = 0;
    if hasMonitor && s > 0 && opfByStep.isKey(int32(s))
        totalLoss = double(Grid.OPF_Monitor(opfByStep(int32(s))).total_Ploss);
    end

    sj = [sj sprintf('"totalGen":%.6f,"totalLoad":%.6f,"totalLoss":%.8f}', safeNum(totalGen), safeNum(totalLoad), safeNum(totalLoss))];

    json = [json sj];
    if s < nSteps; json = [json ',']; end
end
json = [json '],'];

% --- Milestones ---
nbsIdx = find(~Grid.Generator.BlackStartFlag);
if ~isempty(nbsIdx)
    M1 = max(Grid.Generator.StartTime(nbsIdx));
    M2 = max(Grid.Generator.StartTime(nbsIdx) + double(Grid.Generator.TimeToCrank(nbsIdx)));
    M3 = 0;
    for gi = nbsIdx(:)'
        sr = Grid.Generator.StartRequirement(gi);
        Pmt = Grid.Generator.Capacity(gi) * Grid.Generator.MinOutputRate(gi);
        crankEnd = Grid.Generator.StartTime(gi) + double(Grid.Generator.TimeToCrank(gi));
        rampMin = Grid.Generator.RampingRate(gi) / 60;
        if rampMin > 0
            M3 = max(M3, crankEnd + (Pmt + sr) / rampMin);
        end
    end
    % M1 also requires all CLs connected
    nCL_v = length(Grid.Load.CriticalLoad.ID);
    for ci = 1:nCL_v
        for s = 1:Grid.step
            clOn_s = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', s);
            if ~isempty(clOn_s) && clOn_s(ci)
                fn = sprintf('Step_%d', s);
                if isfield(Grid.Time, fn)
                    M1 = max(M1, Grid.Time.(fn));
                end
                break;
            end
        end
    end
else
    M1 = 0; M2 = 0; M3 = 0;
end
json = [json sprintf('"milestones":{"M1":%.2f,"M2":%.2f,"M3":%.2f}', safeNum(M1), safeNum(M2), safeNum(M3))];
json = [json '}'];

%% ===== Compute SVG viewBox =====
xs = pos(:,1); ys = pos(:,2);
vbx = min(xs)-80; vby = min(ys)-80;
vbw = max(xs)-min(xs)+180; vbh = max(ys)-min(ys)+180;
viewBox = sprintf('%.0f %.0f %.0f %.0f', vbx, vby, vbw, vbh);

%% ===== Write HTML =====
grimRoot = fileparts(which('GRIM_Run'));
if isempty(grimRoot); grimRoot = pwd; end
outDir = fullfile(grimRoot, 'Monitoring');
if ~exist(outDir, 'dir'); mkdir(outDir); end
outFile = fullfile(outDir, sprintf('GRIM_Viewer_%s.html', sysName));
fid = fopen(outFile, 'w', 'n', 'UTF-8');

% HTML header
fprintf(fid, '<!DOCTYPE html>\n<html lang="zh-CN">\n<head>\n');
fprintf(fid, '<meta charset="UTF-8">\n');
fprintf(fid, '<meta name="viewport" content="width=device-width, initial-scale=1.0">\n');
fprintf(fid, '<title>GRIM %s Viewer</title>\n', sysName);
fprintf(fid, '<style>*{margin:0;padding:0;box-sizing:border-box}body{background:#0f1729;color:#e8edf5;font-family:''SF Mono'',''Fira Code'',''Cascadia Code'',''Consolas'',monospace}#root{min-height:100vh}.grim-err{padding:40px;color:#ff6644;font-size:14px;white-space:pre-wrap}</style>\n');
fprintf(fid, '<script>\n');
fprintf(fid, 'window.onerror=function(msg,src,line,col,err){\n');
fprintf(fid, '  var el=document.getElementById("root");\n');
fprintf(fid, '  if(el){el.innerHTML="<div class=grim-err><h2>GRIM Viewer Error</h2><p>"+msg+"</p><p>Source: "+src+" line "+line+"</p>"+(err?"<pre>"+err.stack+"</pre>":"")+"</div>";}\n');
fprintf(fid, '  return true;\n');
fprintf(fid, '};\n');
fprintf(fid, '</script>\n');
fprintf(fid, '<script src="https://cdnjs.cloudflare.com/ajax/libs/react/18.2.0/umd/react.production.min.js"></script>\n');
fprintf(fid, '<script src="https://cdnjs.cloudflare.com/ajax/libs/react-dom/18.2.0/umd/react-dom.production.min.js"></script>\n');
fprintf(fid, '<script src="https://cdnjs.cloudflare.com/ajax/libs/babel-standalone/7.23.9/babel.min.js"></script>\n');
fprintf(fid, '</head>\n<body>\n<div id="root"><div class="grim-err">Loading...</div></div>\n');

% Embed data
fprintf(fid, '<script>\ntry {\n  window.GRIM_DATA = %s;\n', json);
fprintf(fid, '  window.GRIM_SYS = "%s";\n', sysName);
fprintf(fid, '  window.GRIM_VB = "%s";\n', viewBox);
fprintf(fid, '  if(!window.GRIM_DATA || !window.GRIM_DATA.steps) throw new Error("GRIM_DATA invalid or missing steps");\n');
fprintf(fid, '} catch(e) {\n');
fprintf(fid, '  document.getElementById("root").innerHTML = "<div class=grim-err><h2>Data Error</h2><pre>"+e.message+"\\n"+e.stack+"</pre></div>";\n');
fprintf(fid, '}\n</script>\n');

% React code (Babel-compiled — don't wrap in try-catch, it breaks transpilation)
fprintf(fid, '<script type="text/babel">\n');
writeReactCode(fid);
fprintf(fid, '\n</script>\n');

% Fallback: plain JS timeout check (cancelled once React renders)
fprintf(fid, '<script>\n');
fprintf(fid, 'window.__grimTimeout=setTimeout(function(){\n');
fprintf(fid, '  var el=document.getElementById("root");\n');
fprintf(fid, '  if(!el) return;\n');
fprintf(fid, '  var inner=el.innerHTML.trim();\n');
fprintf(fid, '  if(inner==="" || inner.indexOf("Loading")>=0){\n');
fprintf(fid, '    var D=window.GRIM_DATA;\n');
fprintf(fid, '    var info="<div class=grim-err><h2>GRIM Viewer: Render Timeout</h2>";\n');
fprintf(fid, '    info+="<p>React did not render within 15 seconds.</p>";\n');
fprintf(fid, '    info+="<p>GRIM_DATA exists: "+(!!D)+"</p>";\n');
fprintf(fid, '    if(D){info+="<p>steps: "+(D.steps?D.steps.length:"MISSING")+"</p>";}\n');
fprintf(fid, '    info+="<p>React loaded: "+(typeof React!=="undefined")+"</p>";\n');
fprintf(fid, '    info+="<p>Babel loaded: "+(typeof Babel!=="undefined")+"</p>";\n');
fprintf(fid, '    info+="<p>Please open this file in Chrome and check Console (F12) for errors.</p>";\n');
fprintf(fid, '    info+="</div>";\n');
fprintf(fid, '    el.innerHTML=info;\n');
fprintf(fid, '  }\n');
fprintf(fid, '}, 15000);\n');
fprintf(fid, '</script>\n');

fprintf(fid, '</body>\n</html>\n');

fclose(fid);
fprintf('Generated: %s\n', outFile);
fprintf('Milestones: M1=%.1f, M2=%.1f, M3=%.1f\n', M1, M2, M3);
fprintf('Open %s in any browser.\n', outFile);

% Dump JSON data for diagnostics
diagJsonFile = fullfile(outDir, sprintf('GRIM_Viewer_%s_data.json', sysName));
fid_diag = fopen(diagJsonFile, 'w', 'n', 'UTF-8');
if fid_diag > 0
    fprintf(fid_diag, '%s', json);
    fclose(fid_diag);
end

end % main function


%% ===============================================================
%  HELPER FUNCTIONS
%  ===============================================================

function name = extractSysName(filename)
    name = strrep(filename, 'GRIM_results_', '');
    name = strrep(name, '.mat', '');
end

function s = boolStr(v)
    if v; s = 'true'; else; s = 'false'; end
end

function s = arrJson(arr)
    if isempty(arr); s = '[]'; return; end
    s = ['[' strjoin(arrayfun(@(x) sprintf('%d',x), arr(:)', 'Uni', 0), ',') ']'];
end

function v = safeNum(x)
% Replace NaN/Inf with 0 to prevent invalid JSON/JS output
    if isnan(x) || isinf(x); v = 0; else; v = x; end
end

function c = ensureCell(x)
    if iscell(x); c = x;
    elseif isstring(x); c = cellstr(x);
    else; c = cellstr(x); end
end


%% ===============================================================
%  AUTO-LAYOUT: spectral + force-directed
%  ===============================================================

function pos = computeLayout(nBus, lineI, lineJ, tranI, tranJ)

    A = zeros(nBus);
    edges = [];
    for k = 1:numel(lineI)
        A(lineI(k),lineJ(k)) = 1; A(lineJ(k),lineI(k)) = 1;
        edges = [edges; lineI(k), lineJ(k)];
    end
    for k = 1:numel(tranI)
        A(tranI(k),tranJ(k)) = 1; A(tranJ(k),tranI(k)) = 1;
        edges = [edges; tranI(k), tranJ(k)];
    end

    if nBus <= 3
        pos = zeros(nBus, 2);
        for i = 1:nBus
            ang = 2*pi*(i-1)/nBus - pi/2;
            pos(i,:) = [cos(ang)*200+300, sin(ang)*150+200];
        end
        return;
    end

    D = diag(sum(A, 2));
    L = D - A;
    [V, Dv] = eig(L);
    [~, idx] = sort(diag(Dv));
    pos = V(:, idx(2:3));

    for d = 1:2
        mn = min(pos(:,d)); mx = max(pos(:,d));
        if mx - mn > 1e-10; pos(:,d) = (pos(:,d)-mn)/(mx-mn); end
    end

    % Force-directed refinement
    k_rep = 0.04; k_att = 0.6;
    for iter = 1:100
        temp = 0.1*(1-iter/100);
        forces = zeros(nBus, 2);
        for i = 1:nBus
            for j = i+1:nBus
                dv = pos(i,:)-pos(j,:);
                dist = max(norm(dv), 0.01);
                f = k_rep / dist^2;
                forces(i,:) = forces(i,:) + f*dv/dist;
                forces(j,:) = forces(j,:) - f*dv/dist;
            end
        end
        for e = 1:size(edges,1)
            i = edges(e,1); j = edges(e,2);
            dv = pos(j,:)-pos(i,:);
            dist = max(norm(dv), 0.01);
            f = k_att * dist;
            forces(i,:) = forces(i,:) + f*dv/dist;
            forces(j,:) = forces(j,:) - f*dv/dist;
        end
        for i = 1:nBus
            fn = norm(forces(i,:));
            if fn > 0; pos(i,:) = pos(i,:) + min(fn,temp)*forces(i,:)/fn; end
        end
    end

    for d = 1:2
        mn = min(pos(:,d)); mx = max(pos(:,d));
        if mx - mn > 1e-10; pos(:,d) = (pos(:,d)-mn)/(mx-mn); end
    end
    pos(:,1) = pos(:,1)*900 + 80;
    pos(:,2) = pos(:,2)*240 + 80;
end


%% ===============================================================
%  REACT CODE (written to file)
%  ===============================================================

function writeReactCode(fid)
% Write the complete React application code

code = {
'const {useState,useMemo,useEffect,useCallback} = React;'
'const D = window.GRIM_DATA;'
'const SYS = window.GRIM_SYS;'
'const VB = window.GRIM_VB;'
''
'// Error boundary: show JS errors instead of black screen'
'class ErrorBoundary extends React.Component {'
'  constructor(props){super(props);this.state={error:null};}'
'  static getDerivedStateFromError(e){return {error:e};}'
'  render(){'
'    if(this.state.error) return React.createElement("div",{style:{padding:40,color:"#ff6644",background:"#0f1729",fontFamily:"monospace"}},'
'      React.createElement("h2",null,"GRIM Viewer Error"),'
'      React.createElement("pre",{style:{whiteSpace:"pre-wrap",color:"#e8edf5"}},String(this.state.error)),'
'      React.createElement("pre",{style:{whiteSpace:"pre-wrap",color:"#8899bb",marginTop:10}},this.state.error&&this.state.error.stack||"")'
'    );'
'    return this.props.children;'
'  }'
'}'
''
'const C={bg:"#0f1729",panel:"#162038",pb:"#1e3055",tp:"#e8edf5",ts:"#8899bb",tm:"#556688",'
'  busOff:"#354058",busOffS:"#4a5a78",busPrev:"#1a6baa",busPrevS:"#3399dd",'
'  busNew:"#00cc88",busNewS:"#33ffaa",busBS:"#e8a820",busBSS:"#ffcc44",'
'  lineOff:"#3a4a60",linePrev:"#2277bb",lineNew:"#00dd88",'
'  tranPrev:"#8866cc",tranNew:"#cc44ff",'
'  genCrank:"#ff6644",genRamp:"#33bbff",genBS:"#ffbb22",'
'  loadOn:"#ff4488",accent:"#00cc88",warn:"#ff6644",mile:"#ffbb22"};'
''
'const bsBuses = new Set(D.generators.filter(g=>g.bs).map(g=>g.bus));'
'const bp = id => D.buses.find(b=>b.id===id);'
'const sf = (v,d) => (typeof v==="number"&&isFinite(v))?v.toFixed(d):"--";'
''
'// Compute generator offsets'
'const genOffsets = {};'
'(function(){'
'  const cx = D.buses.reduce((s,b)=>s+b.x,0)/D.buses.length;'
'  const cy = D.buses.reduce((s,b)=>s+b.y,0)/D.buses.length;'
'  const cnt = {};'
'  D.generators.forEach(g => {'
'    if(!cnt[g.bus]) cnt[g.bus] = 0;'
'    const bus = bp(g.bus);'
'    let dx = bus.x-cx, dy = bus.y-cy;'
'    const ang = Math.atan2(dy,dx) + cnt[g.bus]*0.5;'
'    cnt[g.bus]++;'
'    genOffsets[g.id] = {x:bus.x+Math.cos(ang)*55, y:bus.y+Math.sin(ang)*55};'
'  });'
'})();'
''
'const loadOffsets = {};'
'(function(){'
'  const cx = D.buses.reduce((s,b)=>s+b.x,0)/D.buses.length;'
'  const cy = D.buses.reduce((s,b)=>s+b.y,0)/D.buses.length;'
'  const cnt = {};'
'  [...D.critLoads, ...D.dispLoads].forEach(ld => {'
'    if(!cnt[ld.bus]) cnt[ld.bus] = 0;'
'    const bus = bp(ld.bus);'
'    const baseAng = Math.atan2(bus.y-cy,bus.x-cx) + Math.PI*0.6;'
'    const ang = baseAng + cnt[ld.bus]*0.45;'
'    cnt[ld.bus]++;'
'    loadOffsets[ld.name] = {x:bus.x+Math.cos(ang)*45, y:bus.y+Math.sin(ang)*45};'
'  });'
'})();'
''
'const legOffsets = {};'
'(function(){'
'  const cx = D.buses.reduce((s,b)=>s+b.x,0)/D.buses.length;'
'  const cy = D.buses.reduce((s,b)=>s+b.y,0)/D.buses.length;'
'  const cnt = {};'
'  D.legLoads.forEach(lg => {'
'    if(!cnt[lg.bus]) cnt[lg.bus] = 0;'
'    const bus = bp(lg.bus);'
'    if(!bus) return;'
'    const baseAng = Math.atan2(bus.y-cy,bus.x-cx) - Math.PI*0.4;'
'    const ang = baseAng + cnt[lg.bus]*0.5;'
'    cnt[lg.bus]++;'
'    legOffsets[lg.id] = {x:bus.x+Math.cos(ang)*55, y:bus.y+Math.sin(ang)*55};'
'  });'
'})();'
''
'function TopoLine({line, status, flow}) {'
'  const f=bp(line.from), t=bp(line.to);'
'  if(!f||!t) return null;'
'  const col=status==="new"?C.lineNew:status==="on"?C.linePrev:C.lineOff;'
'  const w=status==="off"?1.5:status==="new"?3.5:2.5;'
'  const op=status==="off"?0.45:1;'
'  const mx=(f.x+t.x)/2, my=(f.y+t.y)/2;'
'  return <g>'
'    {status==="new"&&<line x1={f.x} y1={f.y} x2={t.x} y2={t.y} stroke={C.lineNew} strokeWidth={8} opacity={0.2}/>}'
'    <line x1={f.x} y1={f.y} x2={t.x} y2={t.y} stroke={col} strokeWidth={w} opacity={op} strokeDasharray={status==="off"?"6,4":"none"}/>'
'    <text x={mx} y={my-8} textAnchor="middle" fill={col} fontSize={10} fontWeight={600} opacity={status==="off"?0.5:0.85}>{line.name}</text>'
'    {flow&&status!=="off"&&<text x={mx} y={my+12} textAnchor="middle" fill={C.ts} fontSize={8} fontFamily="monospace">{flow.Pf.toFixed(3)}</text>}'
'  </g>;'
'}'
''
'function TopoTrans({trans, status, flow}) {'
'  const f=bp(trans.from), t=bp(trans.to);'
'  if(!f||!t) return null;'
'  const col=status==="new"?C.tranNew:status==="on"?C.tranPrev:C.lineOff;'
'  const w=status==="off"?1.5:status==="new"?3.5:2.5;'
'  const op=status==="off"?0.45:1;'
'  const dx=t.x-f.x, dy=t.y-f.y, len=Math.max(Math.sqrt(dx*dx+dy*dy),1);'
'  const nx=-dy/len*25, ny=dx/len*25;'
'  const mx=(f.x+t.x)/2+nx, my=(f.y+t.y)/2+ny;'
'  return <g>'
'    {status==="new"&&<path d={`M${f.x} ${f.y} Q${mx} ${my} ${t.x} ${t.y}`} fill="none" stroke={C.tranNew} strokeWidth={10} opacity={0.15}/>}'
'    <path d={`M${f.x} ${f.y} Q${mx} ${my} ${t.x} ${t.y}`} fill="none" stroke={col} strokeWidth={w} opacity={op} strokeDasharray={status==="off"?"4,3":"none"}/>'
'    <circle cx={mx-5} cy={my} r={5} fill="none" stroke={col} strokeWidth={1.3} opacity={op}/>'
'    <circle cx={mx+5} cy={my} r={5} fill="none" stroke={col} strokeWidth={1.3} opacity={op}/>'
'    <text x={mx} y={my-12} textAnchor="middle" fill={col} fontSize={10} fontWeight={600} opacity={status==="off"?0.5:0.85}>{trans.name}</text>'
'    {flow&&status!=="off"&&<text x={mx} y={my+18} textAnchor="middle" fill={C.ts} fontSize={8} fontFamily="monospace">{flow.Pf.toFixed(3)}</text>}'
'  </g>;'
'}'
''
'function TopoBus({bus, status, voltage}) {'
'  const r=18;'
'  let fill,stroke,tc;'
'  if(status==="bs"){fill=C.busBS;stroke=C.busBSS;tc="#000";}'
'  else if(status==="new"){fill=C.busNew;stroke=C.busNewS;tc="#000";}'
'  else if(status==="on"){fill=C.busPrev;stroke=C.busPrevS;tc="#fff";}'
'  else{fill=C.busOff;stroke=C.busOffS;tc=C.tm;}'
'  return <g>'
'    {status==="new"&&<circle cx={bus.x} cy={bus.y} r={r+6} fill={C.busNew} opacity={0.15}/>}'
'    {status==="bs"&&<circle cx={bus.x} cy={bus.y} r={r+5} fill={C.busBS} opacity={0.12}/>}'
'    <circle cx={bus.x} cy={bus.y} r={r} fill={fill} stroke={stroke} strokeWidth={status==="off"?1:2} opacity={status==="off"?0.65:1}/>'
'    <text x={bus.x} y={bus.y+1} textAnchor="middle" dominantBaseline="middle" fill={tc} fontSize={12} fontWeight={700}>{bus.id}</text>'
'    {voltage!==undefined&&<text x={bus.x} y={bus.y+r+13} textAnchor="middle" fill={C.ts} fontSize={8} fontFamily="monospace">{voltage.toFixed(4)}</text>}'
'  </g>;'
'}'
''
'function TopoGen({gen, data}) {'
'  const bus=bp(gen.bus);'
'  if(!bus) return null;'
'  const isOn=data.genOn.includes(gen.id), isNew=data.genStarted.includes(gen.id);'
'  const p=data.genP[gen.id]||0, isCrank=p<-1e-7;'
'  const gp = genOffsets[gen.id] || {x:bus.x, y:bus.y-50};'
'  let fill,stroke;'
'  if(!isOn){fill="#3a3a50";stroke="#555";}'
'  else if(gen.bs){fill=C.genBS;stroke="#ffdd55";}'
'  else if(isCrank){fill=C.genCrank;stroke="#ff8866";}'
'  else{fill=C.genRamp;stroke="#66ccff";}'
'  return <g>'
'    {isNew&&<rect x={gp.x-22} y={gp.y-11} width={44} height={22} rx={5} fill={C.accent} opacity={0.15}/>}'
'    <line x1={bus.x} y1={bus.y} x2={gp.x} y2={gp.y} stroke={isOn?stroke:"#556"} strokeWidth={1.2} opacity={isOn?0.5:0.25} strokeDasharray={isOn?"none":"3,2"}/>'
'    <rect x={gp.x-18} y={gp.y-9} width={36} height={18} rx={4} fill={fill} stroke={stroke} strokeWidth={isOn?1.5:0.8} opacity={isOn?1:0.55}/>'
'    <text x={gp.x} y={gp.y+1} textAnchor="middle" dominantBaseline="middle" fill={isOn?(gen.bs?"#000":"#fff"):C.tm} fontSize={9} fontWeight={700}>{gen.name}{gen.bs?"*":""}</text>'
'    {isOn&&Math.abs(p)>1e-7&&<text x={gp.x} y={gp.y+18} textAnchor="middle" fill={isCrank?C.warn:C.accent} fontSize={8} fontWeight={600} fontFamily="monospace">{p>0?"+":""}{p.toFixed(4)}</text>}'
'  </g>;'
'}'
''
'function TopoLoad({load, data, isCrit}) {'
'  const bus=bp(load.bus);'
'  if(!bus) return null;'
'  const isOn = isCrit ? data.critLoadsOn.includes(load.id) : data.dispLoadsOn.includes(load.id);'
'  const isNew = isCrit ? (data.newCL||[]).includes(load.id) : (data.newDL||[]).includes(load.id);'
'  const lp = loadOffsets[load.name] || {x:bus.x-30, y:bus.y};'
'  const col = isOn ? (isCrit ? C.loadOn : "#ff8844") : "#504050";'
'  return <g opacity={isOn?1:0.25}>'
'    <line x1={bus.x} y1={bus.y} x2={lp.x} y2={lp.y} stroke={col} strokeWidth={0.8} opacity={0.4}/>'
'    <polygon points={`${lp.x},${lp.y-6} ${lp.x-6},${lp.y+5} ${lp.x+6},${lp.y+5}`} fill={isOn?col:"none"} stroke={col} strokeWidth={1}/>'
'    <text x={lp.x} y={lp.y+15} textAnchor="middle" fill={isOn?col:C.tm} fontSize={7} fontWeight={600}>{load.name}</text>'
'    {isNew&&<text x={lp.x+12} y={lp.y-2} fill={C.accent} fontSize={6} fontWeight={700}>NEW</text>}'
'  </g>;'
'}'
''
'function TopoLEG({leg, data}) {'
'  const bus=bp(leg.bus);'
'  if(!bus) return null;'
'  const pOut=(data.legP&&data.legP[leg.id])||0;'
'  const isOn=(data.legOn||[]).includes(leg.id);'
'  const isRamp=pOut>1e-6&&!isOn;'
'  const pct=leg.P_nom>0?Math.min(pOut/leg.P_nom,1):0;'
'  const lp=legOffsets[leg.id]||{x:bus.x+50,y:bus.y-50};'
'  const col=isOn?"#00ddff":isRamp?"#00aacc":"#405060";'
'  const w=28,h=20;'
'  return <g opacity={isOn||isRamp?1:0.35}>'
'    <line x1={bus.x} y1={bus.y} x2={lp.x} y2={lp.y} stroke={col} strokeWidth={1} opacity={0.4}/>'
'    {isRamp&&<rect x={lp.x-w/2-2} y={lp.y-h/2-2} width={w+4} height={h+4} rx={5} fill={col} opacity={0.12}/>}'
'    <rect x={lp.x-w/2} y={lp.y-h/2} width={w} height={h} rx={4} fill={isOn||isRamp?"#0a1a2a":"#1a1a28"} stroke={col} strokeWidth={isOn?2:isRamp?1.5:0.8}/>'
'    <text x={lp.x} y={lp.y-1} textAnchor="middle" dominantBaseline="middle" fill={col} fontSize={7} fontWeight={800}>DC</text>'
'    <text x={lp.x} y={lp.y+8} textAnchor="middle" fill={col} fontSize={5} fontWeight={600}>{leg.name}</text>'
'    {(isOn||isRamp)&&<><rect x={lp.x-w/2+2} y={lp.y+h/2+3} width={w-4} height={3} rx={1} fill="#111" opacity={0.8}/>'
'    <rect x={lp.x-w/2+2} y={lp.y+h/2+3} width={(w-4)*pct} height={3} rx={1} fill={isOn?"#00ddff":"#00aacc"}/></>}'
'    {isRamp&&<text x={lp.x} y={lp.y+h/2+12} textAnchor="middle" fill={col} fontSize={6} fontFamily="monospace">{(pct*100).toFixed(0)}%</text>}'
'    {isOn&&<text x={lp.x} y={lp.y+h/2+12} textAnchor="middle" fill="#00ddff" fontSize={6} fontWeight={700}>DONE</text>}'
'  </g>;'
'}'
''
'function VoltBar({busId, voltage}) {'
'  const dev=(voltage-1.0)*1000;'
'  const w=Math.min(Math.abs(dev)*12,80);'
'  const col=Math.abs(dev)<3?C.accent:C.warn;'
'  return <div style={{display:"flex",alignItems:"center",gap:6,marginBottom:2}}>'
'    <span style={{width:32,fontSize:10,color:C.tm,textAlign:"right"}}>B{busId}</span>'
'    <div style={{flex:1,height:10,background:"#111",borderRadius:2,position:"relative",overflow:"hidden"}}>'
'      <div style={{position:"absolute",left:dev>=0?"50%":`calc(50% - ${w}px)`,width:w,height:"100%",background:col,opacity:0.7,borderRadius:2}}/>'
'      <div style={{position:"absolute",left:"50%",top:0,width:1,height:"100%",background:C.tm,opacity:0.3}}/>'
'    </div>'
'    <span style={{width:56,fontSize:10,fontFamily:"monospace",textAlign:"right",color:col}}>{voltage.toFixed(4)}</span>'
'  </div>;'
'}'
''
'function App() {'
'  const [step, setStep] = useState(0);'
'  const data = D.steps[step];'
'  const isLast = step === D.nSteps;'
'  const handleKey = useCallback(e=>{'
'    if(e.key==="ArrowRight") setStep(s=>Math.min(D.nSteps,s+1));'
'    if(e.key==="ArrowLeft") setStep(s=>Math.max(0,s-1));'
'  },[]);'
'  useEffect(()=>{window.addEventListener("keydown",handleKey);return()=>window.removeEventListener("keydown",handleKey);},[handleKey]);'
'  useEffect(()=>{if(window.__grimTimeout){clearTimeout(window.__grimTimeout);window.__grimTimeout=null;}},[]);'
''
'  const busStatus=useMemo(()=>{const m={};D.buses.forEach(b=>{if(data.newBuses.includes(b.id))m[b.id]="new";else if(bsBuses.has(b.id)&&data.busOn.includes(b.id))m[b.id]="bs";else if(data.busOn.includes(b.id))m[b.id]="on";else m[b.id]="off";});return m;},[step]);'
'  const lineStatus=useMemo(()=>{const m={};D.lines.forEach(l=>{m[l.id]=data.newLines.includes(l.id)?"new":data.linesOn.includes(l.id)?"on":"off";});return m;},[step]);'
'  const transStatus=useMemo(()=>{const m={};D.transformers.forEach(t=>{m[t.id]=data.newTrans.includes(t.id)?"new":data.transOn.includes(t.id)?"on":"off";});return m;},[step]);'
'  const getFlow=(f,t)=>data.branchFlow.find(bf=>bf.from===f&&bf.to===t);'
'  const ss={th:{padding:"6px 8px",textAlign:"left",color:C.ts,fontWeight:600,borderBottom:`1px solid ${C.pb}`,whiteSpace:"nowrap",fontSize:11},td:c=>({padding:"5px 8px",fontSize:11,color:c||C.ts})};'
''
'  return <div style={{background:C.bg,minHeight:"100vh",color:C.tp,fontFamily:"''SF Mono'',''Fira Code'',''Cascadia Code'',''Consolas'',monospace"}}>'
''
'    <div style={{background:"linear-gradient(135deg,#162038,#1a2848)",borderBottom:`1px solid ${C.pb}`,padding:"14px 20px",display:"flex",alignItems:"center",justifyContent:"space-between",flexWrap:"wrap",gap:10}}>'
'      <div style={{display:"flex",alignItems:"center",gap:12}}>'
'        <div style={{background:C.accent,color:"#000",fontWeight:800,padding:"4px 10px",borderRadius:4,fontSize:14,letterSpacing:1}}>GRIM</div>'
'        <span style={{color:C.ts,fontSize:13}}>{SYS} Restoration Viewer | {D.nBus} Buses | {D.nGen} Gens | {D.nSteps} Steps</span>'
'      </div>'
'      <div style={{color:C.mile,fontWeight:700,fontSize:14}}>t = {data.time.toFixed(1)} min</div>'
'    </div>'
''
'    <div style={{display:"flex",alignItems:"center",gap:6,padding:"10px 20px",background:C.panel,borderBottom:`1px solid ${C.pb}`,flexWrap:"wrap"}}>'
'      <button onClick={()=>setStep(Math.max(0,step-1))} disabled={step===0} style={{background:step===0?"#222":C.busPrev,color:step===0?"#666":"#fff",border:"none",borderRadius:4,padding:"6px 14px",cursor:step===0?"default":"pointer",fontWeight:700,fontSize:12,fontFamily:"inherit"}}>{"< Prev"}</button>'
'      <div style={{display:"flex",gap:3,flexWrap:"wrap"}}>{D.steps.map((s,i)=><button key={i} onClick={()=>setStep(i)} style={{minWidth:34,height:28,borderRadius:4,border:i===step?`2px solid ${C.accent}`:`1px solid ${C.pb}`,background:i===step?C.accent:i<step?C.busPrev:"#222",color:i===step?"#000":i<step?"#ccc":"#666",fontWeight:700,fontSize:11,cursor:"pointer",fontFamily:"inherit",padding:"0 4px"}}>S{i}</button>)}</div>'
'      <button onClick={()=>setStep(Math.min(D.nSteps,step+1))} disabled={isLast} style={{background:isLast?"#222":C.accent,color:isLast?"#666":"#000",border:"none",borderRadius:4,padding:"6px 14px",cursor:isLast?"default":"pointer",fontWeight:700,fontSize:12,fontFamily:"inherit"}}>{"Next >"}</button>'
'      {data.target&&<div style={{marginLeft:10,background:"#1a3a2a",border:`1px solid ${C.accent}`,borderRadius:4,padding:"4px 12px",fontSize:12}}>Target: <span style={{color:C.accent,fontWeight:700}}>{data.target}</span>{data.depth!=null&&<span style={{color:C.ts}}> (D={data.depth})</span>}</div>}'
'      <div style={{marginLeft:"auto",fontSize:11,color:C.tm}}>Arrow keys to navigate</div>'
'    </div>'
''
'    <div style={{padding:"6px 12px",background:"linear-gradient(180deg,#0d1422,#111b2e)"}}>'
'      <svg viewBox={VB} style={{width:"100%",maxHeight:440}}>'
'        {D.lines.map(l=><TopoLine key={"l"+l.id} line={l} status={lineStatus[l.id]} flow={getFlow(l.from,l.to)}/>)}'
'        {D.transformers.map(t=><TopoTrans key={"t"+t.id} trans={t} status={transStatus[t.id]} flow={getFlow(t.from,t.to)}/>)}'
'        {D.critLoads.map(cl=><TopoLoad key={"cl"+cl.id} load={cl} data={data} isCrit={true}/>)}'
'        {D.dispLoads.map(dl=><TopoLoad key={"dl"+dl.id} load={dl} data={data} isCrit={false}/>)}'
'        {D.buses.map(b=><TopoBus key={"b"+b.id} bus={b} status={busStatus[b.id]} voltage={data.busV[b.id]}/>)}'
'        {D.generators.map(g=><TopoGen key={"g"+g.id} gen={g} data={data}/>)}'
'        {D.legLoads.map(lg=><TopoLEG key={"lg"+lg.id} leg={lg} data={data}/>)}'
'      </svg>'
'    </div>'
''
'    <div style={{display:"flex",flexWrap:"wrap",gap:14,padding:"7px 20px",background:C.panel,borderTop:`1px solid ${C.pb}`,borderBottom:`1px solid ${C.pb}`,fontSize:11}}>'
'      {[{c:C.busBS,l:"Black-start"},{c:C.busNew,l:"New this step"},{c:C.busPrev,l:"Energized"},{c:C.busOff,l:"De-energized",o:.5},{c:C.genCrank,l:"Cranking (-SR)"},{c:C.genRamp,l:"Ramping (+P)"},{c:C.tranPrev,l:"Transformer"},{c:C.loadOn,l:"Critical Load"},{c:"#ff8844",l:"Disp. Load"},{c:"#00ddff",l:"AIDC (LEG)"}].map(({c,l,o})=><div key={l} style={{display:"flex",alignItems:"center",gap:5,opacity:o||1}}><div style={{width:12,height:12,borderRadius:3,background:c}}/><span style={{color:C.ts}}>{l}</span></div>)}'
'    </div>'
''
'    <div style={{display:"grid",gridTemplateColumns:"1fr 1fr",gap:12,padding:"12px 16px"}}>'
'      <div style={{background:C.panel,border:`1px solid ${C.pb}`,borderRadius:6,overflow:"hidden"}}>'
'        <div style={{padding:"8px 12px",background:"#1a2a44",borderBottom:`1px solid ${C.pb}`,fontWeight:700,fontSize:12,color:C.accent}}>Generator Status</div>'
'        <div style={{overflowX:"auto"}}><table style={{width:"100%",borderCollapse:"collapse"}}><thead><tr style={{background:"#1a2040"}}>'
'          {["Gen","Bus","Cap","SR","P (pu)","Status"].map(h=><th key={h} style={ss.th}>{h}</th>)}'
'        </tr></thead><tbody>{D.generators.map(g=>{'
'          const p=data.genP[g.id]||0, st=data.genStatus[g.id]||"", isOn=data.genOn.includes(g.id), isNew=data.genStarted.includes(g.id);'
'          return <tr key={g.id} style={{background:isNew?"rgba(0,204,136,0.08)":"transparent",borderBottom:`1px solid ${C.pb}`}}>'
'            <td style={ss.td(isOn?C.tp:C.tm)}><b>{g.name}{g.bs?" *":""}</b></td>'
'            <td style={ss.td()}>{g.bus}</td><td style={ss.td()}>{g.cap.toFixed(2)}</td><td style={ss.td()}>{g.sr.toFixed(3)}</td>'
'            <td style={{...ss.td(!isOn?C.tm:p<-1e-7?C.warn:p>1e-7?C.accent:C.ts),fontFamily:"monospace",fontWeight:600}}>{isOn?(p>=0?"+":"")+p.toFixed(4):"--"}</td>'
'            <td style={{...ss.td(st.includes("Cranking")?C.warn:st.includes("Offline")?C.tm:C.genRamp),fontSize:10}}>{st}</td></tr>;'
'        })}</tbody></table></div></div>'
''
'      <div style={{background:C.panel,border:`1px solid ${C.pb}`,borderRadius:6,overflow:"hidden"}}>'
'        <div style={{padding:"8px 12px",background:"#1a2a44",borderBottom:`1px solid ${C.pb}`,fontWeight:700,fontSize:12,color:C.mile}}>System Summary</div>'
'        <div style={{padding:"8px 12px"}}>'
'          <div style={{display:"grid",gridTemplateColumns:"1fr 1fr 1fr",gap:6,marginBottom:10}}>'
'            {[{l:"Total Gen",v:data.totalGen.toFixed(4),u:"pu",c:C.accent},{l:"Total Load",v:data.totalLoad.toFixed(4),u:"pu",c:C.loadOn},{l:"Losses",v:data.totalLoss.toFixed(6),u:"pu",c:C.ts},{l:"Buses On",v:`${data.busOn.length}/${D.nBus}`,c:C.busPrevS},{l:"Lines On",v:`${data.linesOn.length}/${D.nLine}`,c:C.linePrev},{l:"Trans On",v:`${data.transOn.length}/${D.nTran}`,c:C.tranPrev}].map(({l,v,u,c})=><div key={l} style={{background:"#111b2e",borderRadius:4,padding:"5px 7px",border:`1px solid ${C.pb}`}}><div style={{fontSize:8,color:C.tm,marginBottom:1}}>{l}</div><div style={{fontSize:13,fontWeight:700,color:c}}>{v} <span style={{fontSize:8,color:C.tm}}>{u||""}</span></div></div>)}'
'          </div>'
'          {Object.keys(data.busV).length>0 && <>'
'            <div style={{fontSize:10,color:C.ts,marginBottom:4,fontWeight:600}}>Bus Voltage (pu)</div>'
'            {data.busOn.map(bid=>data.busV[bid]!==undefined?<VoltBar key={bid} busId={bid} voltage={data.busV[bid]}/>:null)}'
'          </>}'
'        </div></div>'
'    </div>'
''
'    {data.branchFlow.length>0 && <div style={{margin:"0 16px 12px",background:C.panel,border:`1px solid ${C.pb}`,borderRadius:6,overflow:"hidden"}}>'
'      <div style={{padding:"8px 12px",background:"#1a2a44",borderBottom:`1px solid ${C.pb}`,fontWeight:700,fontSize:12,color:C.busPrevS}}>Branch Power Flow</div>'
'      <div style={{overflowX:"auto"}}><table style={{width:"100%",borderCollapse:"collapse"}}><thead><tr style={{background:"#1a2040"}}>'
'        {["Branch","From -> To","P (pu)","S (pu)","Loading"].map(h=><th key={h} style={ss.th}>{h}</th>)}'
'      </tr></thead><tbody>{data.branchFlow.map((bf,i)=>{'
'        const isTr=D.transformers.find(t=>t.from===bf.from&&t.to===bf.to);'
'        const ln=D.lines.find(l=>l.from===bf.from&&l.to===bf.to);'
'        const brName=isTr?isTr.name:(ln?ln.name:`${bf.from}-${bf.to}`);'
'        const isNew=data.newLines.includes(ln?.id)||data.newTrans.includes(isTr?.id);'
'        const pct=Math.min(bf.Sf/0.1*100,200);'
'        return <tr key={i} style={{background:isNew?"rgba(0,204,136,0.06)":"transparent",borderBottom:`1px solid ${C.pb}`}}>'
'          <td style={ss.td(isTr?C.tranPrev:C.tp)}><b>{brName}</b></td>'
'          <td style={ss.td()}>{bf.from} -> {bf.to}</td>'
'          <td style={{...ss.td(C.tp),fontFamily:"monospace"}}>{bf.Pf.toFixed(4)}</td>'
'          <td style={{...ss.td(C.tp),fontFamily:"monospace"}}>{bf.Sf.toFixed(4)}</td>'
'          <td style={ss.td()}><div style={{display:"inline-block",width:80,height:8,background:"#111",borderRadius:4,overflow:"hidden",verticalAlign:"middle"}}><div style={{width:`${Math.min(pct,100)}%`,height:"100%",background:pct>80?C.warn:C.accent,borderRadius:4}}/></div><span style={{marginLeft:6,fontSize:10,color:C.tm}}>{pct.toFixed(0)}%</span></td></tr>;'
'      })}</tbody></table></div></div>}'
''
'    {isLast && <div style={{margin:"0 16px 12px",background:"linear-gradient(135deg,#2a1a00,#1a2a10)",border:`1px solid ${C.mile}`,borderRadius:6,padding:"12px 16px"}}>'
'      <div style={{fontWeight:700,fontSize:13,color:C.mile,marginBottom:10}}>Restoration Milestones</div>'
'      <div style={{display:"flex",gap:24,flexWrap:"wrap"}}>'
'        {[{m:"M1",d:"All generators started",t:D.milestones.M1},{m:"M2",d:"All cranking complete",t:D.milestones.M2},{m:"M3",d:"All at min output",t:D.milestones.M3}].map(({m,d,t})=><div key={m} style={{display:"flex",alignItems:"center",gap:8}}><div style={{background:C.mile,color:"#000",fontWeight:800,padding:"2px 8px",borderRadius:3,fontSize:12}}>{m}</div><div><div style={{fontSize:11,color:C.tp}}>{d}</div><div style={{fontSize:14,fontWeight:700,color:C.mile}}>{t.toFixed(1)} min</div></div></div>)}'
'      </div></div>}'
''
'    <div style={{margin:"0 16px 12px",display:"grid",gridTemplateColumns:"1fr 1fr",gap:12}}>'
'      <div style={{background:C.panel,border:`1px solid ${C.pb}`,borderRadius:6,overflow:"hidden"}}>'
'        <div style={{padding:"8px 12px",background:"#2a1a30",borderBottom:`1px solid ${C.pb}`,fontWeight:700,fontSize:12,color:C.loadOn}}>Load Status</div>'
'        <table style={{width:"100%",borderCollapse:"collapse"}}><thead><tr style={{background:"#1a1a28"}}>'
'          {["Load","Bus","P (pu)","Type","Status"].map(h=><th key={h} style={ss.th}>{h}</th>)}'
'        </tr></thead><tbody>'
'          {D.critLoads.map(cl=>{const isOn=data.critLoadsOn.includes(cl.id),isNew=(data.newCL||[]).includes(cl.id);return <tr key={"c"+cl.id} style={{background:isNew?"rgba(255,68,136,0.08)":"transparent",borderBottom:`1px solid ${C.pb}`}}><td style={ss.td(isOn?C.loadOn:C.tm)}><b>{cl.name}</b></td><td style={ss.td()}>{cl.bus}</td><td style={{...ss.td(isOn?C.tp:C.tm),fontFamily:"monospace"}}>{isOn?cl.P.toFixed(3):"--"}</td><td style={{...ss.td(C.loadOn),fontSize:9}}>Critical</td><td style={{...ss.td(isNew?C.accent:isOn?C.loadOn:C.tm),fontSize:10}}>{isNew?"* NEW":isOn?"ON Served":"-- Waiting"}</td></tr>;})}'
'          {D.dispLoads.map(dl=>{const isOn=data.dispLoadsOn.includes(dl.id),isNew=(data.newDL||[]).includes(dl.id),pOut=(data.dlP&&data.dlP[dl.id])||0;return <tr key={"d"+dl.id} style={{background:isNew?"rgba(255,136,68,0.08)":"transparent",borderBottom:`1px solid ${C.pb}`}}><td style={ss.td(isOn?"#ff8844":C.tm)}><b>{dl.name}</b></td><td style={ss.td()}>{dl.bus}</td><td style={{...ss.td(isOn?C.tp:C.tm),fontFamily:"monospace"}}>{isOn?pOut.toFixed(3):"--"}</td><td style={{...ss.td("#ff8844"),fontSize:9}}>Disp.</td><td style={{...ss.td(isNew?C.accent:isOn?"#ff8844":C.tm),fontSize:10}}>{isNew?"* NEW":isOn?"ON Active":"-- Waiting"}</td></tr>;})}'
'          {D.legLoads.map(lg=>{const isOn=(data.legOn||[]).includes(lg.id),pOut=(data.legP&&data.legP[lg.id])||0,pct=lg.P_nom>0?(pOut/lg.P_nom*100):0;return <tr key={"lg"+lg.id} style={{borderBottom:`1px solid ${C.pb}`}}><td style={ss.td(isOn?"#00ddff":pOut>0?"#00aacc":C.tm)}><b>{lg.name}</b></td><td style={ss.td()}>{lg.bus}</td><td style={{...ss.td(isOn?C.tp:pOut>0?"#00ddff":C.tm),fontFamily:"monospace"}}>{pOut>0?pOut.toFixed(4):"--"}/{lg.P_nom.toFixed(3)}</td><td style={{...ss.td("#00ddff"),fontSize:9}}>LEG/AIDC</td><td style={{...ss.td(isOn?C.accent:pOut>0?"#00ddff":C.tm),fontSize:10}}>{isOn?"DONE "+pct.toFixed(0)+"%":pOut>0?"RAMP "+pct.toFixed(0)+"%":"-- Waiting"}</td></tr>;})}'
'        </tbody></table></div>'
''
'      <div style={{background:C.panel,border:`1px solid ${C.pb}`,borderRadius:6,overflow:"hidden"}}>'
'        <div style={{padding:"8px 12px",background:"#1a2a33",borderBottom:`1px solid ${C.pb}`,fontWeight:700,fontSize:12,color:C.busPrevS}}>Energized Components</div>'
'        <div style={{padding:"10px 12px",fontSize:11,lineHeight:2.2}}>'
'          <div><span style={{color:C.tm}}>Buses: </span>{D.buses.map(b=>{const isOn=data.busOn.includes(b.id),isNew=data.newBuses.includes(b.id);return <span key={b.id} style={{display:"inline-block",background:isNew?C.busNew:isOn?C.busPrev:"#222",color:isNew?"#000":isOn?"#fff":"#555",padding:"1px 5px",borderRadius:3,margin:"1px 2px",fontWeight:600,fontSize:10}}>{b.id}</span>;})}</div>'
'          <div><span style={{color:C.tm}}>Lines: </span>{D.lines.map(l=>{const isOn=data.linesOn.includes(l.id),isNew=data.newLines.includes(l.id);return <span key={l.id} style={{display:"inline-block",background:isNew?C.lineNew:isOn?C.linePrev:"#222",color:isNew?"#000":isOn?"#fff":"#555",padding:"1px 5px",borderRadius:3,margin:"1px 2px",fontWeight:600,fontSize:10}}>{l.name}</span>;})}</div>'
'          {D.nTran>0&&<div><span style={{color:C.tm}}>Trans: </span>{D.transformers.map(t=>{const isOn=data.transOn.includes(t.id),isNew=data.newTrans.includes(t.id);return <span key={t.id} style={{display:"inline-block",background:isNew?C.tranNew:isOn?C.tranPrev:"#222",color:isNew?"#000":isOn?"#fff":"#555",padding:"1px 5px",borderRadius:3,margin:"1px 2px",fontWeight:600,fontSize:10}}>{t.name}</span>;})}</div>}'
'          <div style={{marginTop:4}}><span style={{color:C.tm}}>Offline: </span>{D.buses.filter(b=>!data.busOn.includes(b.id)).map(b=><span key={b.id} style={{display:"inline-block",background:"#1a1a22",color:"#555",padding:"1px 5px",borderRadius:3,margin:"1px 2px",fontWeight:600,fontSize:10}}>{b.id}</span>)}{data.busOn.length===D.nBus&&<span style={{color:C.accent,fontSize:10}}>All energized</span>}</div>'
'        </div></div>'
'    </div>'
''
'    <div style={{padding:"8px 20px 16px",textAlign:"center",fontSize:10,color:C.tm}}>GRIM v3.0 | {SYS} | Generated by GRIM_GenViewer</div>'
'  </div>;'
'}'
''
'ReactDOM.render(<ErrorBoundary><App/></ErrorBoundary>, document.getElementById("root"));'
};

for i = 1:numel(code)
    fprintf(fid, '%s\n', code{i});
end

end % writeReactCode
