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

results = struct('id',{}, 'system',{}, 'config',{}, 'status',{}, ...
                 'milestones',{}, 'steps',{}, 'time_sec',{}, 'detail',{});
tStart = tic;

    function results = addR(results, id, sys, cfgName, pass, ms, steps, tsec, detail)
        r.id = id; r.system = sys; r.config = cfgName;
        r.status = pass; r.milestones = ms; r.steps = steps;
        r.time_sec = tsec; r.detail = detail;
        results(end+1) = r;
        if pass
            fprintf('  [PASS]  %-4s  %-8s  %-25s  steps=%d  %.1fs\n', id, sys, cfgName, steps, tsec);
        else
            fprintf('  [FAIL]  %-4s  %-8s  %-25s  %s\n', id, sys, cfgName, detail);
        end
    end

%% =================== Systems to test ===================
% Each row: {system name, solver mode}
testSystems = {
    'Mini3',   'backtrack'
    'Grid7',   'backtrack'
    'Grid12',  'backtrack'
    'Grid14',  'backtrack'
    'Grid18',  'backtrack'
    'IEEE14',  'backtrack'
    'IEEE30',  'backtrack'
    'Grid39',  'backtrack'
    'RTS24',   'backtrack'
};

%% =================== Config variants ===================
% Each row: {config name, override struct}
configs = {
    'Default',              struct()
    'TimeStep=5',           struct('TimeStep', 5)
    'GenQModel=2 circle',   struct('GenQModel', 2)
    'GenQModel=3 linear',   struct('GenQModel', 3)
    'QPratio 0.80/0.50',    struct('GenQPratioUpper', 0.80, 'GenQPratioLower', 0.50, 'CrankQPratio', 0.50)
    'UsePriority=true',     struct('UsePriority', true)
};

fprintf('================================================================\n');
fprintf('  GRIM Multi-System Stress Test\n');
fprintf('  %s\n', datestr(now));
fprintf('  Systems: %d    Config variants: %d\n', size(testSystems,1), size(configs,1));
fprintf('================================================================\n\n');

%% =================== Run all combinations ===================
tid = 0;
for si = 1:size(testSystems, 1)
    sysName = testSystems{si, 1};
    solver  = testSystems{si, 2};

    fprintf('--- %s (%s) ---\n', sysName, solver);

    for ci = 1:size(configs, 1)
        cfgName = configs{ci, 1};
        ovr     = configs{ci, 2};
        tid = tid + 1;
        idStr = sprintf('T%d', tid);

        ts = tic;
        try
            GRIM_Run(sysName, solver, true, ovr);

            % Extract milestones from workspace if possible
            elapsed = toc(ts);
            msStr = '';
            nSteps = 0;

            % Try to read saved results
            matFile = fullfile('Monitoring', sprintf('GRIM_results_%s.mat', sysName));
            if exist(matFile, 'file')
                d = load(matFile, 'Grid');
                if isfield(d, 'Grid')
                    nSteps = d.Grid.step;
                    % Extract milestone times
                    genST = d.Grid.Generator.StartTime;
                    genCrank = double(d.Grid.Generator.TimeToCrank);
                    tM1 = max(genST(genST > 0));
                    if isempty(tM1); tM1 = 0; end
                    tM2 = max(genST + genCrank);
                    msStr = sprintf('M1=%.1f M2=%.1f', tM1, tM2);
                end
            end

            results = addR(results, idStr, sysName, cfgName, true, ...
                msStr, nSteps, elapsed, '');

        catch me
            elapsed = toc(ts);
            errMsg = me.message;
            % Truncate long error messages
            if length(errMsg) > 120; errMsg = [errMsg(1:117) '...']; end
            results = addR(results, idStr, sysName, cfgName, false, ...
                '', 0, elapsed, errMsg);
        end
    end
    fprintf('\n');
end

%% =================== Summary ===================
tElapsed = toc(tStart);
nPass = sum([results.status]);
nFail = sum(~[results.status]);
nTotal = numel(results);

fprintf('================================================================\n');
fprintf('  STRESS TEST SUMMARY\n');
fprintf('================================================================\n');
fprintf('  Total:  %d tests (%d systems x %d configs)\n', nTotal, size(testSystems,1), size(configs,1));
fprintf('  Passed: %d\n', nPass);
fprintf('  Failed: %d\n', nFail);
fprintf('  Time:   %.1f seconds\n', tElapsed);
fprintf('================================================================\n');
if nFail == 0
    fprintf('  >>> ALL TESTS PASSED <<<\n');
else
    fprintf('  >>> %d FAILURE(S) <<<\n', nFail);
end
fprintf('================================================================\n\n');

%% =================== Generate Markdown Report ===================
grimRoot = fileparts(which('GRIM_Run'));
if isempty(grimRoot); grimRoot = pwd; end
monDir = fullfile(grimRoot, 'Monitoring');
if ~exist(monDir, 'dir'); mkdir(monDir); end
reportFile = fullfile(monDir, 'GRIM_StressReport.md');
fid = fopen(reportFile, 'w');

fprintf(fid, '# GRIM Multi-System Stress Test Report\n\n');
fprintf(fid, '**Date:** %s  \n', datestr(now));
fprintf(fid, '**GRIM Version:** Version 4.0.0  \n');
fprintf(fid, '**MATLAB:** %s  \n', version);
fprintf(fid, '**Total time:** %.1f seconds  \n\n', tElapsed);

fprintf(fid, '## Summary\n\n');
fprintf(fid, '- **Systems tested:** %d  \n', size(testSystems,1));
fprintf(fid, '- **Config variants:** %d  \n', size(configs,1));
fprintf(fid, '- **Total runs:** %d  \n', nTotal);
fprintf(fid, '- **Passed:** %d  \n', nPass);
fprintf(fid, '- **Failed:** %d  \n\n', nFail);

if nFail == 0
    fprintf(fid, '**Result: ALL TESTS PASSED**\n\n');
else
    fprintf(fid, '**Result: %d FAILURE(S)**\n\n', nFail);
end

% Results matrix: systems x configs
fprintf(fid, '## Results Matrix\n\n');
fprintf(fid, '| System |');
for ci = 1:size(configs,1)
    fprintf(fid, ' %s |', configs{ci,1});
end
fprintf(fid, '\n|--------|');
for ci = 1:size(configs,1)
    fprintf(fid, '---------|');
end
fprintf(fid, '\n');

for si = 1:size(testSystems,1)
    sysName = testSystems{si,1};
    fprintf(fid, '| **%s** |', sysName);
    for ci = 1:size(configs,1)
        % Find matching result
        idx = find(strcmp({results.system}, sysName) & strcmp({results.config}, configs{ci,1}));
        if ~isempty(idx)
            r = results(idx(1));
            if r.status
                fprintf(fid, ' ✅ %ds %dst |', round(r.time_sec), r.steps);
            else
                fprintf(fid, ' ❌ |');
            end
        else
            fprintf(fid, ' — |');
        end
    end
    fprintf(fid, '\n');
end

% Detailed results table
fprintf(fid, '\n## Detailed Results\n\n');
fprintf(fid, '| ID | System | Config | Status | Steps | Time(s) | Milestones | Detail |\n');
fprintf(fid, '|----|--------|--------|--------|-------|---------|------------|--------|\n');
for i = 1:numel(results)
    r = results(i);
    if r.status; st = '✅'; else; st = '❌'; end
    ms = r.milestones; if isempty(ms); ms = '—'; end
    det = r.detail; if isempty(det); det = '—'; end
    det = strrep(det, '|', '/');
    fprintf(fid, '| %s | %s | %s | %s | %d | %.1f | %s | %s |\n', ...
        r.id, r.system, r.config, st, r.steps, r.time_sec, ms, det);
end

% Failed tests
if nFail > 0
    fprintf(fid, '\n## Failed Tests\n\n');
    for i = 1:numel(results)
        if ~results(i).status
            fprintf(fid, '### %s: %s / %s\n\n', results(i).id, results(i).system, results(i).config);
            fprintf(fid, '```\n%s\n```\n\n', results(i).detail);
        end
    end
end

% Config variants explanation
fprintf(fid, '\n## Config Variants\n\n');
fprintf(fid, '| # | Name | Override |\n');
fprintf(fid, '|---|------|----------|\n');
cfgFields = {'TimeStep','GenQModel','GenQPratioUpper','GenQPratioLower','CrankQPratio','UsePriority'};
for ci = 1:size(configs,1)
    ovr = configs{ci,2};
    if isempty(fieldnames(ovr))
        ovrStr = '(none)';
    else
        fns = fieldnames(ovr);
        parts = {};
        for fi = 1:length(fns)
            v = ovr.(fns{fi});
            if islogical(v)
                parts{end+1} = sprintf('%s=%s', fns{fi}, mat2str(v)); %#ok<AGROW>
            else
                parts{end+1} = sprintf('%s=%g', fns{fi}, v); %#ok<AGROW>
            end
        end
        ovrStr = strjoin(parts, ', ');
    end
    fprintf(fid, '| %d | %s | %s |\n', ci, configs{ci,1}, ovrStr);
end

fprintf(fid, '\n---\n*Generated by GRIM_TestStress.m*\n');
fclose(fid);

fprintf('  Report saved: %s\n\n', reportFile);
