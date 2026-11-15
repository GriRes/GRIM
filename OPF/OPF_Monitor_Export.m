% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function OPF_Monitor_Export(Grid, filename)
%OPF_Monitor_Export  Export and summarize OPF monitoring data
%
%
%  After running HITS, call this to:
%    1. Save Grid.OPF_Monitor to .mat file (reloadable for plotting)
%    2. Print per-call summary table
%    3. Export a CSV time-series for voltage/generation/loss tracking
%
%  Plotting examples after loading:
%    load('opf_monitor.mat');
%    figure; plot([mon.time], [mon.Vmin], 'o-'); ylabel('V_{min}');
%    figure; plot([mon.time], [mon.total_Pgen], 's-'); ylabel('P_{gen}');

if nargin < 2; filename = 'opf_monitor'; end

if ~isfield(Grid, 'OPF_Monitor') || isempty(Grid.OPF_Monitor)
    fprintf('[Monitor] No OPF_Monitor data found in Grid.\n');
    return;
end

mon = Grid.OPF_Monitor;
N = length(mon);

%% =============== SAVE .MAT ===============
matfile = [filename '_monitor.mat'];
save(matfile, 'mon');
fprintf('[Monitor] Saved %d records to %s\n', N, matfile);

%% =============== SUMMARY TABLE ===============
fprintf('\n');
fprintf('=================================================================================================================================\n');
fprintf('  OPF Monitor Summary: %d calls\n', N);
fprintf('=================================================================================================================================\n');
fprintf('%-4s %-5s %-6s %-6s %-5s %-5s %-5s %-7s %-7s %-7s %-8s %-8s %-8s %-8s\n', ...
    '#', 'Step', 'Time', 'TgtG', 'OK?', 'nAct', 'nCrk', 'Vmin', 'Vmax', 'Pgen', 'Pload', 'Ploss', 'ObjVal', 'SfMax');
fprintf('%s\n', repmat('-', 1, 110));

for k = 1:N
    r = mon(k);
    if r.success
        fprintf('%-4d %-5d %-6.1f %-6d %-5d %-5d %-5d %-7.4f %-7.4f %-7.4f %-8.4f %-8.6f %-8.4f', ...
            k, r.step, r.time, r.targetGenID, r.success, r.nActive, r.nCrank, ...
            r.Vmin, r.Vmax, r.total_Pgen, r.total_Pload, r.total_Ploss, r.obj_value);
        if isfield(r, 'Sf_max') && ~isempty(r.Sf_max)
            fprintf(' %-8.4f', r.Sf_max);
        end
        fprintf('\n');
    else
        fprintf('%-4d %-5d %-6.1f %-6d %-5d %-5d %-5d %-7s %-7s %-7s %-8s %-8s %-8s\n', ...
            k, r.step, r.time, r.targetGenID, r.success, r.nActive, r.nCrank, ...
            '---', '---', '---', '---', '---', '---');
    end
end
fprintf('%s\n', repmat('-', 1, 110));

% Success rate
nOK = sum([mon.success] == 1);
fprintf('  Success rate: %d / %d (%.0f%%)\n', nOK, N, 100*nOK/N);

% Voltage range across all successful calls
succIdx = find([mon.success] == 1);
if ~isempty(succIdx)
    allVmin = [mon(succIdx).Vmin];
    allVmax = [mon(succIdx).Vmax];
    fprintf('  Voltage envelope: [%.4f, %.4f] pu\n', min(allVmin), max(allVmax));
    
    % Worst voltage case
    [worstVmin, wIdx] = min(allVmin);
    wCall = succIdx(wIdx);
    fprintf('  Worst Vmin = %.4f at call #%d (step %d, bus %d)\n', ...
        worstVmin, wCall, mon(wCall).step, mon(wCall).Vmin_bus);
    
    % Max loss
    allLoss = [mon(succIdx).total_Ploss];
    [maxLoss, lIdx] = max(allLoss);
    lCall = succIdx(lIdx);
    fprintf('  Max loss = %.6f pu at call #%d (step %d)\n', maxLoss, lCall, mon(lCall).step);
end

%% =============== EXPORT CSV ===============
csvfile = [filename '_timeseries.csv'];
fid = fopen(csvfile, 'w');
fprintf(fid, 'call,step,time,targetGen,success,nActive,nCrank,nLoad,Vmin,Vmax,Pgen,Pload,Ploss,ObjVal\n');
for k = 1:N
    r = mon(k);
    fprintf(fid, '%d,%d,%.2f,%d,%d,%d,%d,%d,%.6f,%.6f,%.6f,%.6f,%.8f,%.6f\n', ...
        k, r.step, r.time, r.targetGenID, r.success, r.nActive, r.nCrank, r.nLoad, ...
        r.Vmin, r.Vmax, r.total_Pgen, r.total_Pload, r.total_Ploss, r.obj_value);
end
fclose(fid);
fprintf('[Monitor] Time-series CSV saved to %s\n', csvfile);

%% =============== VOLTAGE PROFILE PER STEP (successful calls only) ===============
% Save per-bus voltage data for heatmap-style analysis
if ~isempty(succIdx) && isfield(mon(succIdx(1)), 'bus_Vm')
    vpfile = [filename '_voltage_profiles.csv'];
    fid = fopen(vpfile, 'w');
    % Header: call, step, time, bus1_Vm, bus2_Vm, ...
    busIDs = mon(succIdx(1)).bus_id;
    fprintf(fid, 'call,step,time');
    for b = 1:length(busIDs)
        fprintf(fid, ',bus%d_Vm', busIDs(b));
    end
    fprintf(fid, '\n');
    for ki = 1:length(succIdx)
        k = succIdx(ki);
        r = mon(k);
        fprintf(fid, '%d,%d,%.2f', k, r.step, r.time);
        for b = 1:length(r.bus_Vm)
            fprintf(fid, ',%.6f', r.bus_Vm(b));
        end
        fprintf(fid, '\n');
    end
    fclose(fid);
    fprintf('[Monitor] Voltage profiles saved to %s\n', vpfile);
end

fprintf('\n');
end
