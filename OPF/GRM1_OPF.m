% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_OPF(Grid)
%GRM1_OPF  MATPOWER-based OPF for GRIM black-start restoration
%
%  v3b3: supports both generator and critical-load targets.
%    Grid.CurrentTarget.type = 'gen' → cranking load model (same as v3b1)
%    Grid.CurrentTarget.type = 'cl'  → feasibility check with new CL load
%
%  Cranking generators are modeled as fixed bus loads (not OPF variables).

%% ====================== DETERMINE TARGET TYPE ======================
if isfield(Grid, 'CurrentTarget') && isstruct(Grid.CurrentTarget)
    targetType = Grid.CurrentTarget.type;  % 'gen', 'cl', or 'init_check'
else
    targetType = 'gen';  % backward compatibility
end

isGenTarget   = strcmp(targetType, 'gen');
isInitCheck   = strcmp(targetType, 'init_check');

if isGenTarget
    toNBSGenID  = Grid.CurrentTarget.id;
    toNBSGenBus = double(Grid.CurrentTarget.bus);
else
    toNBSGenID  = 0;   % no target gen
    toNBSGenBus = 0;
end

%% ====================== READ INPUTS ======================
lineI       = double(Grid.Line.I);
lineJ       = double(Grid.Line.J);
lineR       = Grid.Line.R;
lineX       = Grid.Line.X;
lineB       = Grid.Line.B;
lineOn      = Grid.Line.LineOnTemp;

tranI       = double(Grid.Transformer.I);
tranJ       = double(Grid.Transformer.J);
tranR       = Grid.Transformer.R;
tranX       = Grid.Transformer.X;
tranK       = Grid.Transformer.K;
tranOn      = Grid.Transformer.TranOnTemp;

NGi         = double(Grid.Generator.BusID);
genCap      = Grid.Generator.Capacity;
genSR       = Grid.Generator.StartRequirement;
genOn       = Grid.Generator.GenOnTemp;
genPNow     = GetStepValue(Grid, 'Grid.Generator.P_Out', Grid.step-1);
genPmax     = Grid.Generator.Pmax;
genRP       = Grid.Generator.RampingRate;
genAmin     = Grid.Generator.MinOutputRate;
genCrank    = Grid.Generator.TimeToCrank;

disLoadOn   = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', Grid.step);
NdispLi     = double(Grid.Load.DispatchableLoad.BusID);
dispLoadP   = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', Grid.step-1);
dispLPmax   = Grid.Load.DispatchableLoad.Pmax;
dispLoadQ   = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.Q_Out', Grid.step-1);
dispLQmax   = Grid.Load.DispatchableLoad.Qmax;
dispLBlks   = double(Grid.Load.DispatchableLoad.Blocks);

criLoadOn   = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step);
NcriLi      = double(Grid.Load.CriticalLoad.BusID);
criLoadP    = Grid.Load.CriticalLoad.P;
criLoadQ    = Grid.Load.CriticalLoad.Q;

% LEG loads: current p_grid as fixed load (already committed from prior steps)
hasLEG     = isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID);
leg_pgrid  = [];
leg_busID  = [];
leg_Qnom   = [];
leg_Pnom   = [];
if hasLEG
    leg_pgrid = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', Grid.step - 1);
    leg_busID = double(Grid.Load.LEG.BusID);
    leg_Qnom  = Grid.Load.LEG.Q_nom;
    leg_Pnom  = Grid.Load.LEG.P_nom;
end

busOnId     = find(Grid.Bus.BusOnTemp ~= 0);
nBusOn      = length(busOnId);
allTime     = GetStepValue(Grid, 'Grid.Time', Grid.step-1) + Grid.BranchTime;
genStTime   = Grid.Generator.StartTime;
dt          = Grid.Parameters.TimeStep;

lineOnId    = find(lineOn > 0);    nLine = length(lineOnId);
tranOnId    = find(tranOn > 0);    nTran = length(tranOnId);
genOnId     = find(genOn > 0);     nGenAll = length(genOnId);
disLoadOnId = find(disLoadOn > 0); nLoad = length(disLoadOnId);
criLoadOnId = find(criLoadOn > 0);

%% ============ STEP 1: CLASSIFY GENERATORS ============
EPS_TIGHT   = 0.02;
activeIdx   = [];
crankIdx    = [];
activePmin  = [];
activePmax  = [];

for i = 1:nGenAll
    gi = genOnId(i);
    if gi == toNBSGenID
        continue;      % skip the target gen (it's a load, not controllable)
    end

    if isInitCheck
        % init_check: steady-state initial condition, no ramping constraint.
        % Allow generators to go as low as possible (near zero) so the OPF
        % can balance generation with whatever load is present.
        effectivePmax_i = min(genPmax(gi), genCap(gi));
        Pmin_i = 0;
        Pmax_i = effectivePmax_i;
    else
        [Pmax_i, Pmin_i] = GRM1_GenPLimit(gi, genPNow, genCap, genRP, genSR, ...
                                           genCrank, genAmin, genPmax, allTime, genStTime, dt);
    end

    if (Pmax_i - Pmin_i) < EPS_TIGHT
        crankIdx = [crankIdx, i]; %#ok<AGROW>
    else
        activeIdx  = [activeIdx, i];  %#ok<AGROW>
        activePmin = [activePmin, Pmin_i]; %#ok<AGROW>
        activePmax = [activePmax, Pmax_i]; %#ok<AGROW>
    end
end

nActive = length(activeIdx);
nCrank  = length(crankIdx);

% Fallback: ensure at least one active generator for slack bus
if nActive == 0
    capTemp = genCap(genOnId);
    if isGenTarget
        capTemp(genOnId == toNBSGenID) = 0;
    end
    [~, bestI] = max(capTemp);
    gi = genOnId(bestI);
    [Pmax_i, Pmin_i] = GRM1_GenPLimit(gi, genPNow, genCap, genRP, genSR, ...
                                       genCrank, genAmin, genPmax, allTime, genStTime, dt);
    Pmid = (Pmax_i + Pmin_i) / 2;
    Pmin_i = Pmid - 0.05;
    Pmax_i = Pmid + 0.05;
    activeIdx  = bestI;
    activePmin = Pmin_i;
    activePmax = Pmax_i;
    crankIdx(crankIdx == bestI) = [];
    nActive = 1;
    nCrank  = nCrank - 1;
end

activeGenIDs = genOnId(activeIdx);
crankGenIDs  = genOnId(crankIdx);

% Reference bus: largest capacity active generator
capActive = genCap(activeGenIDs);
[~, refLocalIdx] = max(capActive);
refGenID  = activeGenIDs(refLocalIdx);
refBus    = NGi(refGenID);

%% ============ STEP 2: BUILD mpc.bus ============
busData = zeros(nBusOn, 13);
for i = 1:nBusOn
    bi = busOnId(i);
    Pd_i = 0;  Qd_i = 0;

    % Critical loads on this bus (those marked on for this step)
    for ci = 1:length(criLoadOnId)
        c = criLoadOnId(ci);
        if NcriLi(c) == bi
            Pd_i = Pd_i + criLoadP(c);
            Qd_i = Qd_i + criLoadQ(c);
        end
    end

    % Target generator SR as positive load demand (gen target only)
    if isGenTarget && bi == toNBSGenBus
        Pd_i = Pd_i + genSR(toNBSGenID);
        Qd_i = Qd_i + Grid.Config.CrankQPratio * genSR(toNBSGenID);
    end

    % Cranking generators as positive load demand
    for ci = 1:nCrank
        gc = crankGenIDs(ci);
        if NGi(gc) == bi
            Pd_i = Pd_i + (-genPNow(gc));
            Qd_i = Qd_i + (-Grid.Config.CrankQPratio * genPNow(gc));
        end
    end

    % Extra loads from partial-blackout initial state (init_check only)
    if isInitCheck && isfield(Grid, 'PartialBlackout') && ...
       isfield(Grid.PartialBlackout, 'ExtraLoads')
        el = Grid.PartialBlackout.ExtraLoads;
        if ~isempty(el.BusID)
            for ei = 1:length(el.BusID)
                if el.BusID(ei) == bi
                    Pd_i = Pd_i + el.P(ei);
                    Qd_i = Qd_i + el.Q(ei);
                end
            end
        end
    end

    % LEG loads: add already-committed p_grid as fixed bus demand
    if hasLEG
        for li = 1:length(leg_busID)
            if leg_busID(li) == bi && leg_pgrid(li) > 1e-8
                Pd_i = Pd_i + leg_pgrid(li);
                Qd_i = Qd_i + leg_pgrid(li) * ...
                    (leg_Qnom(li) / max(leg_Pnom(li), 1e-6));
            end
        end
        % If current target is LEG, add the ramp increment too
        if isfield(Grid, 'CurrentLEGStep') && ~isempty(Grid.CurrentLEGStep)
            ls = Grid.CurrentLEGStep;
            if ls.bus == bi
                Pd_i = Pd_i + ls.delta_p;
                Qd_i = Qd_i + ls.delta_q;
            end
        end
    end

    % Determine bus type
    if bi == refBus
        btype = 3;
    elseif any(NGi(activeGenIDs) == bi)
        btype = 2;
    else
        btype = 1;
    end

    % Bus voltage limits
    if Grid.Config.UsePerBusVlimit && ~isempty(Grid.Bus.Vmax)
        vmax_i = Grid.Bus.Vmax(bi);
        vmin_i = Grid.Bus.Vmin(bi);
    else
        vmax_i = Grid.Config.Vmax;
        vmin_i = Grid.Config.Vmin;
    end

    busData(i, :) = [bi, btype, Pd_i, Qd_i, 0, 0, 1, 1.0, 0, 1, 1, vmax_i, vmin_i];
end

%% ============ STEP 3: BUILD mpc.branch ============
nBranch = nLine + nTran;
branchData = zeros(nBranch, 13);
row = 0;
for i = 1:nLine
    li = lineOnId(i);
    row = row + 1;
    branchData(row, :) = [lineI(li), lineJ(li), lineR(li), lineX(li), lineB(li), ...
                          0, 0, 0, 0, 0, 1, -360, 360];
end
for i = 1:nTran
    ti = tranOnId(i);
    row = row + 1;
    branchData(row, :) = [tranI(ti), tranJ(ti), tranR(ti), tranX(ti), 0, ...
                          0, 0, 0, tranK(ti), 0, 1, -360, 360];
end

%% ============ STEP 4: BUILD mpc.gen ============
nGenRows = nActive + nLoad;
genData = zeros(nGenRows, 21);
row = 0;

for i = 1:nActive
    gi = activeGenIDs(i);
    row = row + 1;
    Pmn  = activePmin(i);
    Pmx  = activePmax(i);
    if abs(Pmn) < 1e-10; Pmn = 0; end
    Pmax_rated = genPmax(gi);
    Pg_expect  = (Pmn + Pmx) / 2;
    [Qmx, Qmn] = GRIM_GenQLimit(gi, Grid, Pg_expect);
    Pg0  = Pg_expect;
    Qg0  = (Qmn + Qmx) / 2;

    genData(row, 1)  = NGi(gi);
    genData(row, 2)  = Pg0;
    genData(row, 3)  = Qg0;
    genData(row, 4)  = Qmx;
    genData(row, 5)  = Qmn;
    genData(row, 6)  = 1.0;
    genData(row, 7)  = 1;
    genData(row, 8)  = 1;
    genData(row, 9)  = Pmx;
    genData(row, 10) = Pmn;
end
Nactive_rows = row;

for i = 1:nLoad
    li = disLoadOnId(i);
    row = row + 1;
    Pnow_l = dispLoadP(li);
    Qnow_l = dispLoadQ(li);
    dPblk  = dispLPmax(li) / dispLBlks(li);
    dQblk  = dispLQmax(li) / dispLBlks(li);

    if isInitCheck
        % init_check: allow full DL range (initial steady-state)
        Popf_max = 0;
        Popf_min = -dispLPmax(li);
        Qopf_max = 0;
        Qopf_min = -dispLQmax(li);
    else
        Popf_max = -Pnow_l;
        Popf_min = max(-Pnow_l - dPblk, -dispLPmax(li));
        Qopf_max = -Qnow_l;
        Qopf_min = max(-Qnow_l - dQblk, -dispLQmax(li));
    end

    if abs(Popf_max - Popf_min) < 1e-10; Popf_min = Popf_min - 1e-4; end
    if abs(Qopf_max - Qopf_min) < 1e-10; Qopf_min = Qopf_min - 1e-4; end

    Pg_init = (Popf_min + Popf_max) / 2;
    Qg_init = (Qopf_min + Qopf_max) / 2;

    genData(row, 1)  = NdispLi(li);
    genData(row, 2)  = Pg_init;
    genData(row, 3)  = Qg_init;
    genData(row, 4)  = Qopf_max;
    genData(row, 5)  = Qopf_min;
    genData(row, 6)  = 1.0;
    genData(row, 7)  = 1;
    genData(row, 8)  = 1;
    genData(row, 9)  = Popf_max;
    genData(row, 10) = Popf_min;
end

%% ============ STEP 5: BUILD mpc.gencost ============
gencostData = zeros(nGenRows, 7);
row = 0;
for i = 1:nActive
    gi = activeGenIDs(i);
    row = row + 1;
    Pg0 = genPNow(gi);
    gencostData(row, :) = [2, 0, 0, 3, 1, -2*Pg0, Pg0^2];
end
for i = 1:nLoad
    row = row + 1;
    gencostData(row, :) = [2, 0, 0, 2, Grid.Config.DLcostCoeff, 0, 0];
end

%% ============ STEP 6: SOLVE OPF ============
mpc.version  = '2';
mpc.baseMVA  = 1;
mpc.bus      = busData;
mpc.branch   = branchData;
mpc.gen      = genData;
mpc.gencost  = gencostData;

mpopt = mpoption;
mpopt = mpoption(mpopt, 'verbose', 0);
mpopt = mpoption(mpopt, 'out.all', 0);
mpopt = mpoption(mpopt, 'opf.ac.solver', 'MIPS');
mpopt = mpoption(mpopt, 'opf.violation', 1e-3);

% Diagnostic output
if isGenTarget
    diagMsg = sprintf('[OPF] Step %d | target gen %d (bus %d) | %d active, %d cranking, %d loads', ...
        Grid.step, toNBSGenID, toNBSGenBus, nActive, nCrank, nLoad);
elseif isInitCheck
    diagMsg = sprintf('[OPF] Step %d | INIT CHECK (steady-state) | %d active, %d cranking, %d loads', ...
        Grid.step, nActive, nCrank, nLoad);
else
    diagMsg = sprintf('[OPF] Step %d | target %s %d (bus %d) | %d active, %d cranking, %d loads', ...
        Grid.step, targetType, Grid.CurrentTarget.id, Grid.CurrentTarget.bus, nActive, nCrank, nLoad);
end
fprintf('%s\n', diagMsg);

grimRoot = fileparts(which('GRIM_Run'));
fid = fopen(fullfile(grimRoot, 'Monitoring', 'opf_diag.txt'), 'a');
if fid > 0
    fprintf(fid, '%s\n', diagMsg);
    for i = 1:nActive
        gi = activeGenIDs(i);
        fprintf(fid, '  Active gen %d: bus=%d Pmin=%.4f Pmax=%.4f Pnow=%.4f Qmin=%.4f Qmax=%.4f\n', ...
            gi, NGi(gi), genData(i,10), genData(i,9), genPNow(gi), genData(i,5), genData(i,4));
    end
    for i = 1:nCrank
        gc = crankGenIDs(i);
        fprintf(fid, '  Crank  gen %d: bus=%d Pnow=%.4f (fixed load)\n', ...
            gc, NGi(gc), genPNow(gc));
    end
    if isGenTarget
        fprintf(fid, '  Target gen %d: bus=%d SR=%.4f\n', toNBSGenID, toNBSGenBus, genSR(toNBSGenID));
    elseif isInitCheck
        fprintf(fid, '  INIT CHECK: no target, steady-state feasibility\n');
    elseif strcmp(targetType, 'leg')
        fprintf(fid, '  Target LEG %d: bus=%d\n', ...
            Grid.CurrentTarget.id, Grid.CurrentTarget.bus);
    else
        fprintf(fid, '  Target CL %d: bus=%d P=%.4f Q=%.4f\n', ...
            Grid.CurrentTarget.id, Grid.CurrentTarget.bus, ...
            criLoadP(Grid.CurrentTarget.id), criLoadQ(Grid.CurrentTarget.id));
    end
    fprintf(fid, '  Buses: %s\n', mat2str(busData(:,1)'));
    fprintf(fid, '  Bus Pd: %s\n', mat2str(busData(:,3)', 4));
    fprintf(fid, '  Bus Qd: %s\n', mat2str(busData(:,4)', 4));
end

try
    save(fullfile(grimRoot, 'Monitoring', 'opf_mpc_dump.mat'), 'mpc');
catch; end

try
    results = runopf(mpc, mpopt);
    success = results.success;
catch ME
    success = 0;
    fprintf('[OPF] MATPOWER exception: %s\n', ME.message);
    if fid > 0; fprintf(fid, '[OPF] MATPOWER exception: %s\n', ME.message); end
end

resMsg = sprintf('[OPF] success = %d', success);
fprintf('%s\n', resMsg);
if fid > 0; fprintf(fid, '%s\n', resMsg); end

%% ============ STEP 6b: MONITORING SNAPSHOT ============
rec = struct();
rec.step        = Grid.step;
rec.time        = allTime;
rec.targetType  = targetType;
if isGenTarget
    rec.targetGenID = toNBSGenID;
    rec.targetBus   = toNBSGenBus;
    rec.targetCLID  = 0;
elseif isInitCheck
    rec.targetGenID = 0;
    rec.targetBus   = 0;
    rec.targetCLID  = 0;
else
    rec.targetGenID = 0;
    rec.targetBus   = Grid.CurrentTarget.bus;
    rec.targetCLID  = Grid.CurrentTarget.id;
end
rec.success     = success;
rec.nBusOn      = nBusOn;
rec.nActive     = nActive;
rec.nCrank      = nCrank;
rec.nLoad       = nLoad;
rec.activeGenIDs = activeGenIDs;
rec.crankGenIDs  = crankGenIDs;
rec.activePmin   = activePmin;
rec.activePmax   = activePmax;

if success == 1 && exist('results', 'var')
    rec.bus_id      = results.bus(:, 1);
    rec.bus_Vm      = results.bus(:, 8);
    rec.bus_Va      = results.bus(:, 9);
    rec.bus_Pd      = results.bus(:, 3);
    rec.bus_Qd      = results.bus(:, 4);
    rec.Vmin        = min(results.bus(:, 8));
    rec.Vmax        = max(results.bus(:, 8));
    rec.Vmin_bus    = results.bus(results.bus(:,8) == rec.Vmin, 1);
    rec.Vmax_bus    = results.bus(results.bus(:,8) == rec.Vmax, 1);
    if numel(rec.Vmin_bus) > 1; rec.Vmin_bus = rec.Vmin_bus(1); end
    if numel(rec.Vmax_bus) > 1; rec.Vmax_bus = rec.Vmax_bus(1); end

    rec.gen_bus     = results.gen(:, 1);
    rec.gen_Pg      = results.gen(:, 2);
    rec.gen_Qg      = results.gen(:, 3);
    rec.gen_Pmax    = results.gen(:, 9);
    rec.gen_Pmin    = results.gen(:, 10);

    rec.branch_from = [];  rec.branch_to = [];
    rec.branch_Pf = [];  rec.branch_Qf = [];  rec.branch_Sf = [];
    rec.Sf_max = NaN;  rec.max_flow_branch = NaN;
    if isfield(results, 'branch') && size(results.branch, 2) >= 16
        Pf = results.branch(:, 14);
        Qf = results.branch(:, 15);
        Sf = sqrt(Pf.^2 + Qf.^2);
        rec.branch_from  = results.branch(:, 1);
        rec.branch_to    = results.branch(:, 2);
        rec.branch_Pf    = Pf;
        rec.branch_Qf    = Qf;
        rec.branch_Sf    = Sf;
        rec.Sf_max       = max(Sf);
        rec.max_flow_branch = find(Sf == rec.Sf_max, 1);
    end

    rec.total_Pgen  = sum(results.gen(1:Nactive_rows, 2));
    rec.total_Qgen  = sum(results.gen(1:Nactive_rows, 3));
    rec.total_Pload = sum(results.bus(:, 3));
    rec.total_Qload = sum(results.bus(:, 4));
    rec.total_Ploss = rec.total_Pgen + sum(results.gen(Nactive_rows+1:end, 2)) - rec.total_Pload;
    rec.obj_value   = results.f;

    if fid > 0
        fprintf(fid, '  Vmin=%.4f (bus %d)  Vmax=%.4f (bus %d)\n', ...
            rec.Vmin, rec.Vmin_bus, rec.Vmax, rec.Vmax_bus);
        fprintf(fid, '  Total: Pgen=%.4f Pload=%.4f Ploss=%.6f obj=%.6f\n', ...
            rec.total_Pgen, rec.total_Pload, rec.total_Ploss, rec.obj_value);
    end
else
    rec.bus_id = [];  rec.bus_Vm = [];  rec.bus_Va = [];
    rec.bus_Pd = [];  rec.bus_Qd = [];
    rec.Vmin = NaN;  rec.Vmax = NaN;
    rec.Vmin_bus = NaN;  rec.Vmax_bus = NaN;
    rec.gen_bus = [];  rec.gen_Pg = [];  rec.gen_Qg = [];
    rec.gen_Pmax = [];  rec.gen_Pmin = [];
    rec.branch_from = [];  rec.branch_to = [];
    rec.branch_Pf = [];  rec.branch_Qf = [];  rec.branch_Sf = [];
    rec.Sf_max = NaN;  rec.max_flow_branch = NaN;
    rec.total_Pgen = NaN;  rec.total_Qgen = NaN;
    rec.total_Pload = NaN;  rec.total_Qload = NaN;
    rec.total_Ploss = NaN;
    rec.obj_value = NaN;
end

if fid > 0; fclose(fid); end

if ~isfield(Grid, 'OPF_Monitor') || isempty(Grid.OPF_Monitor)
    Grid.OPF_Monitor = rec;
else
    Grid.OPF_Monitor(end+1) = rec;
end

%% ============ STEP 7: EXTRACT RESULTS ============
if success == 1
    % --- Target generator: fixed at -SR (gen target only) ---
    if isGenTarget
        genPNow(toNBSGenID) = -genSR(toNBSGenID);
    end

    % --- Active generators: read from results.gen ---
    for i = 1:nActive
        gi = activeGenIDs(i);
        genPNow(gi) = results.gen(i, 2);
    end

    % --- Dispatchable loads: block-step logic ---
    for i = 1:nLoad
        li = disLoadOnId(i);
        Popf_li = results.gen(Nactive_rows + i, 2);
        Qopf_li = results.gen(Nactive_rows + i, 3);
        if isInitCheck
            % init_check: use raw OPF dispatch (no block stepping)
            dispLoadP(li) = -Popf_li;
            dispLoadQ(li) = -Qopf_li;
        else
            dPblk = dispLPmax(li) / dispLBlks(li);
            dQblk = dispLQmax(li) / dispLBlks(li);
            if (-Popf_li) - dispLoadP(li) > 0.9 * dPblk || ...
               (-Qopf_li) - dispLoadQ(li) > 0.9 * dQblk
                dispLoadP(li) = dispLoadP(li) + dPblk;
                dispLoadQ(li) = dispLoadQ(li) + dQblk;
            end
        end
    end
end

%% ============ STEP 8: WRITE BACK TO GRID ============
Grid.Success = success;
Grid.Generator.P_OutPresent = genPNow;
Grid.Generator.OPF_ActiveIDs = activeGenIDs;   % pass to FixB
Grid.Load.DispatchableLoad.P_OutPresent = dispLoadP;
Grid.Load.DispatchableLoad.Q_OutPresent = dispLoadQ;

% Backward compat: Grid.AllBus
AllBus = zeros(nBusOn, 7);
AllBus(:, 1) = (1:nBusOn)';
if success == 1
    AllBus(:, 2) = results.bus(:, 8);
    AllBus(:, 3) = results.bus(:, 9) * pi / 180;
    for i = 1:size(results.gen, 1)
        gbus = results.gen(i, 1);
        bIdx = find(busOnId == gbus, 1);
        if ~isempty(bIdx)
            AllBus(bIdx, 4) = AllBus(bIdx, 4) + results.gen(i, 2);
            AllBus(bIdx, 5) = AllBus(bIdx, 5) + results.gen(i, 3);
        end
    end
    AllBus(:, 6) = results.bus(:, 3);
    AllBus(:, 7) = results.bus(:, 4);
else
    AllBus(:, 2) = 1.0;
end
Grid.AllBus = AllBus;

end
