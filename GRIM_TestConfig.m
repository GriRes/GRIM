% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


clear; clc;
GRMs_PathAdd;

%% =================== Setup ===================
results = struct('id',{}, 'group',{}, 'name',{}, 'status',{}, 'detail',{});
tStart = tic;

    function results = addResult(results, id, group, name, pass, detail)
        r.id     = id;
        r.group  = group;
        r.name   = name;
        r.status = pass;   % true/false
        r.detail = detail;
        results(end+1) = r;
        if pass
            fprintf('  [PASS]  %s: %s\n', id, name);
        else
            fprintf('  [FAIL]  %s: %s  --  %s\n', id, name, detail);
        end
    end

fprintf('================================================================\n');
fprintf('  GRIM Config System -- Comprehensive Test Suite\n');
fprintf('  %s\n', datestr(now));
fprintf('================================================================\n\n');

%% =================================================================
%%  GROUP A: Config struct integrity
%% =================================================================
fprintf('---------- Group A: Config Struct Integrity ----------\n');

cfg = GRIM_Config();

% A1: All required fields exist
requiredFields = {
    'TimeStep','InitDepth','MaxSteps','MaxBacktrack',...
    'Vmax','Vmin','UsePerBusVlimit',...
    'GenQModel','GenQPratioUpper','GenQPratioLower',...
    'LinearQmaxRatio','LinearQminAtPmax',...
    'CrankQPratio','DLcostCoeff','GenCostType','UsePriority',...
    'ReportMaxBusForInput','ReportShowInput',...
    'PlotShowGen','PlotShowCL','PlotShowDL',...
    'PlotShowTotalGen','PlotShowTotalLoad','PlotMilestone'};
missing = {};
for i = 1:length(requiredFields)
    if ~isfield(cfg, requiredFields{i})
        missing{end+1} = requiredFields{i}; %#ok<AGROW>
    end
end
results = addResult(results, 'A1', 'Config', ...
    sprintf('All %d config fields present', length(requiredFields)), ...
    isempty(missing), strjoin(missing, ', '));

% A2: Default values match original hardcoded behavior
checks = {
    'TimeStep',         10;
    'InitDepth',        1;
    'MaxSteps',         200;
    'MaxBacktrack',     2;
    'Vmax',             1.10;
    'Vmin',             0.90;
    'UsePerBusVlimit',  true;
    'GenQModel',        1;
    'GenQPratioUpper',  0.75;
    'GenQPratioLower',  0.75;
    'CrankQPratio',     0.75;
    'DLcostCoeff',      -100;
    'UsePriority',      false;
    'PlotMilestone',    1;
    'PlotShowGen',      true;
    'PlotShowCL',       true;
    'PlotShowDL',       true;
    'PlotShowTotalGen', true;
    'PlotShowTotalLoad',true;
    'ReportMaxBusForInput', 30;
};
badDefaults = {};
for i = 1:size(checks,1)
    if ~isequal(cfg.(checks{i,1}), checks{i,2})
        badDefaults{end+1} = sprintf('%s=%s', checks{i,1}, mat2str(cfg.(checks{i,1}))); %#ok<AGROW>
    end
end
results = addResult(results, 'A2', 'Config', ...
    'All defaults match original hardcoded values', ...
    isempty(badDefaults), strjoin(badDefaults, ', '));

% A3: GRIM_Run accepts 4 arguments
narg = nargin('GRIM_Run');
results = addResult(results, 'A3', 'Config', ...
    sprintf('GRIM_Run accepts 4 args (nargin=%d)', narg), ...
    narg == 4 || narg < 0, '');

%% =================================================================
%%  GROUP B: GRIM_GenQLimit unit tests
%% =================================================================
fprintf('\n---------- Group B: GRIM_GenQLimit Unit Tests ----------\n');

% Shared minimal Grid struct
G.Config.GenQModel       = 1;
G.Config.GenQPratioUpper = 0.75;
G.Config.GenQPratioLower = 0.75;
G.Config.LinearQmaxRatio = 0.75;
G.Config.LinearQminAtPmax= 0.20;
G.Generator.Pmax         = [1.0; 0.5; 0.2];

% ---- B1: Model 1 ratio, symmetric ----
[Qx, Qn] = GRIM_GenQLimit(1, G, 0.5);
results = addResult(results, 'B1a', 'GenQLimit', ...
    sprintf('Model 1 symmetric gen1: Qmax=%.4f Qmin=%.4f', Qx, Qn), ...
    abs(Qx-0.75)<1e-10 && abs(Qn-(-0.75))<1e-10, ...
    sprintf('exp ±0.75'));

[Qx, Qn] = GRIM_GenQLimit(3, G, 0.1);
results = addResult(results, 'B1b', 'GenQLimit', ...
    sprintf('Model 1 symmetric gen3 (Pmax=0.2): Qmax=%.4f', Qx), ...
    abs(Qx-0.15)<1e-10 && abs(Qn-(-0.15))<1e-10, ...
    'exp ±0.15');

% ---- B2: Model 1 ratio, asymmetric ----
Ga = G;
Ga.Config.GenQPratioUpper = 0.80;
Ga.Config.GenQPratioLower = 0.50;
[Qx, Qn] = GRIM_GenQLimit(1, Ga, 0.5);
results = addResult(results, 'B2', 'GenQLimit', ...
    sprintf('Model 1 asymmetric (0.80/0.50): Qmax=%.4f Qmin=%.4f', Qx, Qn), ...
    abs(Qx-0.80)<1e-10 && abs(Qn-(-0.50))<1e-10, ...
    'exp +0.80/-0.50');

% ---- B3: Model 2 circle ----
G2 = G;
G2.Config.GenQModel = 2;
G2.Generator.Srated = [1.2; 0.6; 0.25];

P_op = 0.8; S = 1.2;
expQ = sqrt(S^2 - P_op^2);
[Qx, Qn] = GRIM_GenQLimit(1, G2, P_op);
results = addResult(results, 'B3a', 'GenQLimit', ...
    sprintf('Model 2 circle @ P=%.1f: Qmax=%.4f', P_op, Qx), ...
    abs(Qx-expQ)<1e-6, sprintf('exp %.4f', expQ));

% Circle at high P: safety floor check
[Qx, ~] = GRIM_GenQLimit(1, G2, 1.19);
Qfloor = 0.05 * G2.Generator.Pmax(1);
results = addResult(results, 'B3b', 'GenQLimit', ...
    sprintf('Model 2 safety floor at high P: Qmax=%.4f >= %.4f', Qx, Qfloor), ...
    Qx >= Qfloor, '');

% Circle without Srated: fallback to Pmax/0.85
G2b = G;
G2b.Config.GenQModel = 2;
P_fb = 0.5;
S_fb = 1.0 / 0.85;
expQ_fb = sqrt(S_fb^2 - P_fb^2);
[Qx, ~] = GRIM_GenQLimit(1, G2b, P_fb);
results = addResult(results, 'B3c', 'GenQLimit', ...
    sprintf('Model 2 no Srated fallback: Qmax=%.4f', Qx), ...
    abs(Qx-expQ_fb)<1e-6, sprintf('exp %.4f', expQ_fb));

% ---- B4: Model 0 fixed ----
G0 = G;
G0.Config.GenQModel = 0;

% Without data: fallback to ratio
[Qx, Qn] = GRIM_GenQLimit(1, G0, 0.5);
results = addResult(results, 'B4a', 'GenQLimit', ...
    sprintf('Model 0 no data -> ratio fallback: Qmax=%.4f', Qx), ...
    abs(Qx-0.75)<1e-10, 'exp 0.75');

% With data
G0.Generator.Qmax = [0.6; 0.3; 0.1];
G0.Generator.Qmin = [-0.4; -0.2; -0.08];
[Qx, Qn] = GRIM_GenQLimit(2, G0, 0.3);
results = addResult(results, 'B4b', 'GenQLimit', ...
    sprintf('Model 0 with data gen2: Qmax=%.4f Qmin=%.4f', Qx, Qn), ...
    abs(Qx-0.3)<1e-10 && abs(Qn-(-0.2))<1e-10, 'exp 0.3/-0.2');

% ---- B5: Model 3 linear ----
G3 = G;
G3.Config.GenQModel = 3;
% Qr=0.75, Qmp=0.20 (from Config defaults)
% Qmax(P) = 0.75*(1-P/1.0) + 0.20

% P=0: Qmax = 0.75 + 0.20 = 0.95
[Qx, ~] = GRIM_GenQLimit(1, G3, 0.0);
results = addResult(results, 'B5a', 'GenQLimit', ...
    sprintf('Model 3 linear @ P=0: Qmax=%.4f', Qx), ...
    abs(Qx-0.95)<1e-6, 'exp 0.95');

% P=Pmax=1.0: Qmax = 0 + 0.20 = 0.20
[Qx, ~] = GRIM_GenQLimit(1, G3, 1.0);
results = addResult(results, 'B5b', 'GenQLimit', ...
    sprintf('Model 3 linear @ P=Pmax: Qmax=%.4f', Qx), ...
    abs(Qx-0.20)<1e-6, 'exp 0.20');

% P=0.5: Qmax = 0.75*0.5 + 0.20 = 0.575
[Qx, Qn] = GRIM_GenQLimit(1, G3, 0.5);
results = addResult(results, 'B5c', 'GenQLimit', ...
    sprintf('Model 3 linear @ P=0.5: Qmax=%.4f Qmin=%.4f', Qx, Qn), ...
    abs(Qx-0.575)<1e-6 && abs(Qn-(-0.575))<1e-6, 'exp ±0.575');

% P=0.8: Qmax = 0.75*0.2 + 0.20 = 0.35
[Qx, ~] = GRIM_GenQLimit(1, G3, 0.8);
results = addResult(results, 'B5d', 'GenQLimit', ...
    sprintf('Model 3 linear @ P=0.8: Qmax=%.4f', Qx), ...
    abs(Qx-0.35)<1e-6, 'exp 0.35');

%% =================================================================
%%  GROUP C: Bus Vmax/Vmin data reader
%% =================================================================
fprintf('\n---------- Group C: Bus Data Reader ----------\n');

tmpDir = tempname;
mkdir(tmpDir);

% C1: Old format (5 columns) -> empty Vmax/Vmin
f5 = fullfile(tmpDir, 'old_bus.txt');
fid = fopen(f5, 'w');
fprintf(fid, '%%\tID,\tName,\tArea,\tV,\tDelta\n');
fprintf(fid, '\t1,\tBus1,\t1,\t1.00,\t0.0\n');
fprintf(fid, '\t2,\tBus2,\t1,\t1.00,\t0.0\n');
fclose(fid);
B5 = GRMs_GetData_Bus(f5);
results = addResult(results, 'C1', 'BusReader', ...
    'Old format (5-col): Vmax/Vmin = empty', ...
    isempty(B5.Vmax) && isempty(B5.Vmin), '');

% C2: New format (7 columns) -> per-bus values
f7 = fullfile(tmpDir, 'new_bus.txt');
fid = fopen(f7, 'w');
fprintf(fid, '%%\tID,\tName,\tArea,\tV,\tDelta,\tVmax,\tVmin\n');
fprintf(fid, '\t1,\tBus1,\t1,\t1.00,\t0.0,\t1.05,\t0.95\n');
fprintf(fid, '\t2,\tBus2,\t1,\t1.00,\t0.0,\t1.08,\t0.92\n');
fclose(fid);
B7 = GRMs_GetData_Bus(f7);
c2ok = ~isempty(B7.Vmax) && abs(B7.Vmax(1)-1.05)<1e-6 && abs(B7.Vmax(2)-1.08)<1e-6 ...
    && abs(B7.Vmin(1)-0.95)<1e-6 && abs(B7.Vmin(2)-0.92)<1e-6;
results = addResult(results, 'C2', 'BusReader', ...
    sprintf('New format (7-col): Vmax=[%.2f,%.2f] Vmin=[%.2f,%.2f]', ...
    B7.Vmax(1),B7.Vmax(2),B7.Vmin(1),B7.Vmin(2)), ...
    c2ok, '');

% C3: Other fields intact after 7-col read
c3ok = numel(B7.ID)==2 && isequal(B7.Name, {'Bus1';'Bus2'}) && numel(B7.V)==2;
results = addResult(results, 'C3', 'BusReader', ...
    'Other fields (ID/Name/V) intact with 7-col format', c3ok, '');

rmdir(tmpDir, 's');

%% =================================================================
%%  GROUP D: Integration -- default config
%% =================================================================
fprintf('\n---------- Group D: Integration (Defaults) ----------\n');

% D1: Mini3 default run
fprintf('  Running Mini3 with all defaults ...\n');
try
    GRIM_Run('Mini3', 'backtrack', true);
    results = addResult(results, 'D1', 'Integration', ...
        'Mini3 backtrack, all defaults', true, '');
catch me
    results = addResult(results, 'D1', 'Integration', ...
        'Mini3 backtrack, all defaults', false, me.message);
end

%% =================================================================
%%  GROUP E: Integration -- config overrides
%% =================================================================
fprintf('\n---------- Group E: Integration (Overrides) ----------\n');

% E1: TimeStep=5, MaxBacktrack=3
fprintf('  Running Mini3: TimeStep=5, MaxBacktrack=3 ...\n');
try
    ovr.TimeStep = 5; ovr.MaxBacktrack = 3;
    GRIM_Run('Mini3', 'backtrack', true, ovr);
    results = addResult(results, 'E1', 'Override', ...
        'TimeStep=5, MaxBacktrack=3', true, '');
catch me
    results = addResult(results, 'E1', 'Override', ...
        'TimeStep=5, MaxBacktrack=3', false, me.message);
end

% E2: PlotMilestone=3 (extend to M3)
fprintf('  Running Mini3: PlotMilestone=3 ...\n');
try
    ovr2.PlotMilestone = 3;
    GRIM_Run('Mini3', 'backtrack', true, ovr2);
    results = addResult(results, 'E2', 'Override', ...
        'PlotMilestone=3 (extend to M3)', true, '');
catch me
    results = addResult(results, 'E2', 'Override', ...
        'PlotMilestone=3 (extend to M3)', false, me.message);
end

% E3: UsePriority=true
fprintf('  Running Mini3: UsePriority=true ...\n');
try
    ovr3.UsePriority = true;
    GRIM_Run('Mini3', 'backtrack', true, ovr3);
    results = addResult(results, 'E3', 'Override', ...
        'UsePriority=true', true, '');
catch me
    results = addResult(results, 'E3', 'Override', ...
        'UsePriority=true', false, me.message);
end

% E4: GenQModel=2 (circle)
fprintf('  Running Mini3: GenQModel=2 (circle) ...\n');
try
    ovr4.GenQModel = 2;
    GRIM_Run('Mini3', 'backtrack', true, ovr4);
    results = addResult(results, 'E4', 'Override', ...
        'GenQModel=2 (circle)', true, '');
catch me
    results = addResult(results, 'E4', 'Override', ...
        'GenQModel=2 (circle)', false, me.message);
end

% E5: GenQModel=3 (linear)
fprintf('  Running Mini3: GenQModel=3 (linear) ...\n');
try
    ovr5.GenQModel = 3;
    GRIM_Run('Mini3', 'backtrack', true, ovr5);
    results = addResult(results, 'E5', 'Override', ...
        'GenQModel=3 (linear)', true, '');
catch me
    results = addResult(results, 'E5', 'Override', ...
        'GenQModel=3 (linear)', false, me.message);
end

% E6: Asymmetric QPratio (0.80 / 0.50)
fprintf('  Running Mini3: GenQPratioUpper=0.80, Lower=0.50 ...\n');
try
    ovr6.GenQPratioUpper = 0.80;
    ovr6.GenQPratioLower = 0.50;
    ovr6.CrankQPratio    = 0.50;
    GRIM_Run('Mini3', 'backtrack', true, ovr6);
    results = addResult(results, 'E6', 'Override', ...
        'Asymmetric QPratio (0.80/0.50)', true, '');
catch me
    results = addResult(results, 'E6', 'Override', ...
        'Asymmetric QPratio (0.80/0.50)', false, me.message);
end

% E7: ReportShowInput forced off
fprintf('  Running Mini3: ReportShowInput=false ...\n');
try
    ovr7.ReportShowInput = false;
    GRIM_Run('Mini3', 'backtrack', true, ovr7);
    results = addResult(results, 'E7', 'Override', ...
        'ReportShowInput=false', true, '');
catch me
    results = addResult(results, 'E7', 'Override', ...
        'ReportShowInput=false', false, me.message);
end

% E8: Plot selective: only TotalGen + TotalLoad, hide individuals
fprintf('  Running Mini3: only totals, no individual curves ...\n');
try
    ovr8.PlotShowGen  = false;
    ovr8.PlotShowCL   = false;
    ovr8.PlotShowDL   = false;
    ovr8.PlotShowTotalGen  = true;
    ovr8.PlotShowTotalLoad = true;
    GRIM_Run('Mini3', 'backtrack', true, ovr8);
    results = addResult(results, 'E8', 'Override', ...
        'Plot totals only (no individual curves)', true, '');
catch me
    results = addResult(results, 'E8', 'Override', ...
        'Plot totals only (no individual curves)', false, me.message);
end

% E9: Greedy solver with config
fprintf('  Running Mini3: greedy solver + TimeStep=5 ...\n');
try
    ovr9.TimeStep = 5;
    GRIM_Run('Mini3', 'greedy', true, ovr9);
    results = addResult(results, 'E9', 'Override', ...
        'Greedy solver + TimeStep=5', true, '');
catch me
    results = addResult(results, 'E9', 'Override', ...
        'Greedy solver + TimeStep=5', false, me.message);
end

%% =================================================================
%%  SUMMARY
%% =================================================================
tElapsed = toc(tStart);
nPass = sum([results.status]);
nFail = sum(~[results.status]);
nTotal = numel(results);

fprintf('\n================================================================\n');
fprintf('  TEST SUMMARY\n');
fprintf('================================================================\n');
fprintf('  Total:  %d tests\n', nTotal);
fprintf('  Passed: %d\n', nPass);
fprintf('  Failed: %d\n', nFail);
fprintf('  Time:   %.1f seconds\n', tElapsed);
fprintf('================================================================\n');
if nFail == 0
    fprintf('  >>> ALL TESTS PASSED <<<\n');
else
    fprintf('  >>> %d FAILURE(S) -- see report <<<\n', nFail);
end
fprintf('================================================================\n\n');

%% =================================================================
%%  GENERATE MARKDOWN REPORT
%% =================================================================
grimRoot = fileparts(which('GRIM_Run'));
if isempty(grimRoot); grimRoot = pwd; end
monDir = fullfile(grimRoot, 'Monitoring');
if ~exist(monDir, 'dir'); mkdir(monDir); end
reportFile = fullfile(monDir, 'GRIM_TestReport.md');
fid = fopen(reportFile, 'w');

fprintf(fid, '# GRIM Config System Test Report\n\n');
fprintf(fid, '**Date:** %s  \n', datestr(now));
fprintf(fid, '**GRIM Version:** Version 4.0.0  \n');
fprintf(fid, '**MATLAB:** %s  \n', version);
fprintf(fid, '**Elapsed:** %.1f seconds  \n\n', tElapsed);

fprintf(fid, '## Summary\n\n');
fprintf(fid, '| Metric | Count |\n');
fprintf(fid, '|--------|-------|\n');
fprintf(fid, '| Total  | %d    |\n', nTotal);
fprintf(fid, '| Passed | %d    |\n', nPass);
fprintf(fid, '| Failed | %d    |\n\n', nFail);

if nFail == 0
    fprintf(fid, '**Result: ALL TESTS PASSED**\n\n');
else
    fprintf(fid, '**Result: %d FAILURE(S)**\n\n', nFail);
end

% Group results by group name
groups = unique({results.group}, 'stable');

fprintf(fid, '## Detailed Results\n\n');
fprintf(fid, '| ID | Group | Test | Status | Detail |\n');
fprintf(fid, '|----|-------|------|--------|--------|\n');
for i = 1:numel(results)
    r = results(i);
    if r.status
        st = '✅ PASS';
    else
        st = '❌ FAIL';
    end
    det = r.detail;
    if isempty(det); det = '—'; end
    % Escape pipes in detail
    det = strrep(det, '|', '/');
    fprintf(fid, '| %s | %s | %s | %s | %s |\n', ...
        r.id, r.group, r.name, st, det);
end

fprintf(fid, '\n## Config Parameters Tested\n\n');
fprintf(fid, '| Parameter | Default | Tested Values |\n');
fprintf(fid, '|-----------|---------|---------------|\n');
fprintf(fid, '| TimeStep | 10 | 5 (E1, E9) |\n');
fprintf(fid, '| MaxBacktrack | 2 | 3 (E1) |\n');
fprintf(fid, '| PlotMilestone | 1 | 3 (E2) |\n');
fprintf(fid, '| UsePriority | false | true (E3) |\n');
fprintf(fid, '| GenQModel | 1 | 2 (E4), 3 (E5) |\n');
fprintf(fid, '| GenQPratioUpper | 0.75 | 0.80 (B2, E6) |\n');
fprintf(fid, '| GenQPratioLower | 0.75 | 0.50 (B2, E6) |\n');
fprintf(fid, '| CrankQPratio | 0.75 | 0.50 (E6) |\n');
fprintf(fid, '| ReportShowInput | [] (auto) | false (E7) |\n');
fprintf(fid, '| PlotShowGen/CL/DL | true | false (E8) |\n');
fprintf(fid, '| LinearQmaxRatio | 0.75 | default (B5) |\n');
fprintf(fid, '| LinearQminAtPmax | 0.20 | default (B5) |\n');
fprintf(fid, '| Vmax/Vmin | 1.10/0.90 | per-bus (C2) |\n');

fprintf(fid, '\n## GenQLimit Models Tested\n\n');
fprintf(fid, '| Model | Name | P-dependent | Unit Tests | Integration |\n');
fprintf(fid, '|-------|------|-------------|------------|-------------|\n');
fprintf(fid, '| 0 | Fixed | No | B4a, B4b | — |\n');
fprintf(fid, '| 1 | Ratio (asymmetric) | No | B1a, B1b, B2 | D1, E6 |\n');
fprintf(fid, '| 2 | Circle | Yes | B3a, B3b, B3c | E4 |\n');
fprintf(fid, '| 3 | Linear | Yes | B5a, B5b, B5c, B5d | E5 |\n');

% Failed tests detail
if nFail > 0
    fprintf(fid, '\n## Failed Tests Detail\n\n');
    for i = 1:numel(results)
        if ~results(i).status
            fprintf(fid, '### %s: %s\n\n', results(i).id, results(i).name);
            fprintf(fid, '- **Group:** %s\n', results(i).group);
            fprintf(fid, '- **Detail:** %s\n\n', results(i).detail);
        end
    end
end

fprintf(fid, '\n---\n*Generated by GRIM_TestConfig.m*\n');
fclose(fid);

fprintf('  Report saved: %s\n\n', reportFile);
