% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function GRIM_TestQModel(systemName, solverMode)

if nargin < 1 || isempty(systemName), systemName = 'IEEE30'; end
if nargin < 2 || isempty(solverMode), solverMode = 'greedy'; end

modelNames = {'0-Fixed', '1-Ratio', '2-Circle', '3-Linear'};
nModels = 4;

R = struct();

grimRoot = fileparts(which('GRIM_Run'));
monDir   = fullfile(grimRoot, 'Monitoring');
if ~exist(monDir, 'dir'); mkdir(monDir); end

% Open report file
reportFile = fullfile(monDir, sprintf('QModel_Test_%s_%s.txt', systemName, solverMode));
fid = fopen(reportFile, 'w');
if fid < 0
    warning('Cannot write report file. Console only.');
    fid = -1;
end

pf = @(varargin) dualPrint(fid, varargin{:});

pf('\n');
pf('================================================================\n');
pf('  GRIM GenQModel Batch Test\n');
pf('  System:  %s\n', systemName);
pf('  Mode:    %s\n', solverMode);
pf('  Date:    %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
pf('  Models:  0 (Fixed), 1 (Ratio), 2 (Circle), 3 (Linear)\n');
pf('================================================================\n\n');

%% =================== Run all 4 models ===================
for m = 0:3
    pf('------------------------------------------------------------\n');
    pf('  Running GenQModel = %d  (%s)\n', m, modelNames{m+1});
    pf('------------------------------------------------------------\n');

    cfgOvr = struct();
    cfgOvr.GenQModel = m;

    try
        GRIM_Run(systemName, solverMode, true, cfgOvr);
    catch ME
        pf('*** Model %d FAILED: %s\n\n', m, ME.message);
        R(m+1).failed = true;
        continue;
    end

    resFile = fullfile(monDir, sprintf('GRIM_results_%s.mat', systemName));
    if ~exist(resFile, 'file')
        pf('*** Model %d: results file not found\n\n', m);
        R(m+1).failed = true;
        continue;
    end
    d = load(resFile);
    G = d.Grid;

    R(m+1).failed = false;
    R(m+1).Grid   = G;

    % ---- Extract key metrics ----
    ns = findLastStep(G);
    R(m+1).nSteps = ns;

    nGen = numel(G.Generator.ID);
    R(m+1).nGen = nGen;
    R(m+1).startTimes = G.Generator.StartTime(:)';

    nBus = numel(G.Bus.ID);
    R(m+1).nBus = nBus;

    if ns > 0
        fn = sprintf('Step_%d', ns);
        if isfield(G.Generator.IsOn, fn)
            R(m+1).nGenOn = sum(G.Generator.IsOn.(fn));
        else
            R(m+1).nGenOn = 0;
        end
        if isfield(G.Bus.IsOn, fn)
            R(m+1).nBusOn = sum(G.Bus.IsOn.(fn));
        else
            R(m+1).nBusOn = 0;
        end
    else
        R(m+1).nGenOn = 0;
        R(m+1).nBusOn = 0;
    end

    if ns > 0 && isfield(G, 'Time') && isfield(G.Time, fn)
        R(m+1).totalTime = G.Time.(fn);
    else
        R(m+1).totalTime = NaN;
    end

    % OPF Monitor
    if isfield(G, 'OPF_Monitor') && ~isempty(G.OPF_Monitor)
        mon = G.OPF_Monitor;
        succIdx = find([mon.success] == 1);
        R(m+1).nOPFSuccess = numel(succIdx);

        allQg = [];
        for k = 1:numel(succIdx)
            rec = mon(succIdx(k));
            if ~isempty(rec.gen_Qg)
                allQg = [allQg; rec.gen_Qg(:)]; %#ok<AGROW>
            end
        end
        R(m+1).Qg_mean = mean(allQg);
        R(m+1).Qg_min  = min(allQg);
        R(m+1).Qg_max  = max(allQg);
        R(m+1).Qg_std  = std(allQg);

        Vmins = arrayfun(@(r) r.Vmin, mon(succIdx));
        Vmaxs = arrayfun(@(r) r.Vmax, mon(succIdx));
        R(m+1).V_min = min(Vmins);
        R(m+1).V_max = max(Vmaxs);

        lastSucc = mon(succIdx(end));
        R(m+1).final_Pgen  = lastSucc.total_Pgen;
        R(m+1).final_Ploss = lastSucc.total_Ploss;
    else
        R(m+1).nOPFSuccess = 0;
        R(m+1).Qg_mean = NaN; R(m+1).Qg_min = NaN;
        R(m+1).Qg_max  = NaN; R(m+1).Qg_std = NaN;
        R(m+1).V_min = NaN; R(m+1).V_max = NaN;
        R(m+1).final_Pgen = NaN; R(m+1).final_Ploss = NaN;
    end

    pf('  -> %d steps, %d/%d gens, %d/%d buses\n\n', ...
        ns, R(m+1).nGenOn, nGen, R(m+1).nBusOn, nBus);
end

%% =================== Comparison Report ===================
pf('\n');
pf('================================================================\n');
pf('  COMPARISON REPORT — %s (%s)\n', systemName, solverMode);
pf('================================================================\n\n');

% Table 1: Summary
pf('--- Summary ---\n');
hdr(pf, modelNames);
printRow(pf, 'Steps',        R, 'nSteps',    '%d');
printRow(pf, 'Gens Online',  R, 'nGenOn',    '%d');
printRow(pf, 'Buses Online', R, 'nBusOn',    '%d');
printRow(pf, 'Total Time',   R, 'totalTime', '%.1f');
printRow(pf, 'OPF Calls',    R, 'nOPFSuccess','%d');
printRow(pf, 'Final Pgen',   R, 'final_Pgen','%.2f');
printRow(pf, 'Final Ploss',  R, 'final_Ploss','%.4f');
pf('\n');

% Table 2: Reactive Power
pf('--- Reactive Power (Qg across all OPF calls) ---\n');
hdr(pf, modelNames);
printRow(pf, 'Qg Mean',  R, 'Qg_mean', '%.4f');
printRow(pf, 'Qg Min',   R, 'Qg_min',  '%.4f');
printRow(pf, 'Qg Max',   R, 'Qg_max',  '%.4f');
printRow(pf, 'Qg Std',   R, 'Qg_std',  '%.4f');
pf('\n');

% Table 3: Voltage
pf('--- Voltage Extremes ---\n');
hdr(pf, modelNames);
printRow(pf, 'V min (pu)', R, 'V_min', '%.4f');
printRow(pf, 'V max (pu)', R, 'V_max', '%.4f');
pf('\n');

% Table 4: Generator Start Times
pf('--- Generator Start Times ---\n');
nGen = R(1).nGen;
if nGen > 0
    pf('%-12s', 'Gen');
    for m = 0:3, pf('  %-14s', modelNames{m+1}); end
    pf('\n');
    pf('%s\n', repmat('-', 1, 12+4*16));

    for gi = 1:nGen
        gname = sprintf('G%d', R(1).Grid.Generator.ID(gi));
        if isfield(R(1).Grid.Generator, 'Name') && numel(R(1).Grid.Generator.Name) >= gi
            nm = strtrim(R(1).Grid.Generator.Name{gi});
            if ~isempty(nm), gname = nm; end
        end
        pf('%-12s', gname);
        for m = 0:3
            if R(m+1).failed
                pf('  %-14s', 'FAIL');
            else
                st = R(m+1).startTimes(gi);
                if st < 0 || isinf(st)
                    pf('  %-14s', 'not started');
                else
                    pf('  %-14.1f', st);
                end
            end
        end
        pf('\n');
    end
end
pf('\n');

%% =================== Verdict ===================
pf('================================================================\n');
pf('  VERDICT\n');
pf('================================================================\n');

allSame = true;
fields_check = {'nSteps','nGenOn','nBusOn','totalTime','final_Pgen','final_Ploss'};
for fi = 1:numel(fields_check)
    f = fields_check{fi};
    vals = zeros(1, nModels);
    for m = 1:nModels
        if R(m).failed, allSame = false; break; end
        vals(m) = R(m).(f);
    end
    if ~allSame, break; end
    if any(isnan(vals)), continue; end
    if max(abs(vals - vals(1))) > 1e-6
        allSame = false; break;
    end
end

stSame = true;
if ~any([R.failed])
    ref = R(1).startTimes;
    for m = 2:nModels
        if ~isequal(size(ref), size(R(m).startTimes)) || ...
                max(abs(ref - R(m).startTimes)) > 0.01
            stSame = false; break;
        end
    end
end

qSame = true;
if ~any([R.failed])
    for m = 2:nModels
        if abs(R(1).Qg_mean - R(m).Qg_mean) > 1e-4 || ...
           abs(R(1).Qg_max  - R(m).Qg_max)  > 1e-4
            qSame = false; break;
        end
    end
end

if allSame && stSame && qSame
    pf('\n  *** ALL MODELS PRODUCED IDENTICAL RESULTS ***\n');
    pf('  GenQModel has NO observable effect on this system.\n');
    pf('  Possible causes:\n');
    pf('    - Q limits never bind\n');
    pf('    - No Qmax/Qmin data (Model 0 falls back to Model 1)\n');
    pf('\n  RECOMMENDATION: Try a larger system.\n');
elseif allSame && stSame && ~qSame
    pf('\n  Q VALUES DIFFER but restoration sequence is IDENTICAL.\n');
    pf('  GenQModel affects OPF dispatch but not the restoration plan.\n');
elseif ~allSame || ~stSame
    pf('\n  *** RESULTS DIFFER ACROSS Q MODELS ***\n');
    pf('  GenQModel setting successfully affects restoration results!\n');
    if ~stSame, pf('  Generator start sequences differ.\n'); end
    if ~allSame, pf('  Step count / completion metrics differ.\n'); end
end
pf('\n================================================================\n\n');

% Close file and save .mat
if fid > 0
    fclose(fid);
    fprintf('  Report saved to: %s\n', reportFile);
end

matFile = fullfile(monDir, sprintf('QModel_Test_%s_%s.mat', systemName, solverMode));
save(matFile, 'R', 'modelNames', 'systemName', 'solverMode');
fprintf('  Data saved to:   %s\n\n', matFile);

end

%% =================== Helpers ===================
function ns = findLastStep(G)
    ns = 0;
    if ~isfield(G.Generator, 'IsOn'), return; end
    fns = fieldnames(G.Generator.IsOn);
    for k = 1:numel(fns)
        tok = regexp(fns{k}, 'Step_(\d+)', 'tokens');
        if ~isempty(tok)
            sn = str2double(tok{1}{1});
            if sn > ns, ns = sn; end
        end
    end
end

function hdr(pf, modelNames)
    pf('%-16s', 'Metric');
    for m = 0:3, pf('  %-14s', modelNames{m+1}); end
    pf('\n');
    pf('%s\n', repmat('-', 1, 16+4*16));
end

function printRow(pf, label, R, field, fmt)
    pf('%-16s', label);
    for m = 1:4
        if R(m).failed
            pf('  %-14s', 'FAIL');
        else
            val = R(m).(field);
            if isnan(val)
                pf('  %-14s', 'N/A');
            else
                pf('  %-14s', sprintf(fmt, val));
            end
        end
    end
    pf('\n');
end

function dualPrint(fid, varargin)
    fprintf(varargin{:});
    if fid > 0
        fprintf(fid, varargin{:});
    end
end
