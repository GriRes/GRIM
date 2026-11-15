% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later

function GRIM_ReportLEG(Grid, systemName, reportFile)
% GRIM_ReportLEG  Generate a comprehensive AIDC (LEG) restoration report

if ~isfield(Grid.Load, 'LEG') || isempty(Grid.Load.LEG.ID)
    fprintf('  No LEG data — AIDC report skipped.\n');
    return;
end

nLEG   = length(Grid.Load.LEG.ID);
nSteps = Grid.step;
dt     = Grid.Parameters.TimeStep;

fid = fopen(reportFile, 'w');
if fid < 0
    warning('Cannot open %s for writing.', reportFile);
    return;
end

%% ===== Collect per-LEG timeline =====
for i = 1:nLEG
    li(i).name     = Grid.Load.LEG.Name{i}; %#ok<*AGROW>
    li(i).bus      = double(Grid.Load.LEG.BusID(i));
    li(i).P_nom    = Grid.Load.LEG.P_nom(i);
    li(i).Q_nom    = Grid.Load.LEG.Q_nom(i);
    li(i).pri      = double(Grid.Load.LEG.Priority(i));
    li(i).Tfuel_h  = Grid.Load.LEG.T_fuel_h(i);
    li(i).R_max    = Grid.Load.LEG.R_max(i);
    li(i).Delta    = Grid.Load.LEG.Delta_min(i);
    li(i).firstS   = -1;  li(i).doneS = -1;  li(i).coldS = -1;
    li(i).hotN     = 0;   li(i).coldN = 0;
    li(i).maxU     = 0;   li(i).maxUs = 0;
    li(i).rocof    = false;
    li(i).events   = {};

    prevP = 0; prevR = 0;
    for s = 0:nSteps
        pg = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', s);
        lo = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', s);
        rh = GetStepValue(Grid, 'Grid.Load.LEG.rho', s);
        ur = GetStepValue(Grid, 'Grid.Load.LEG.U', s);
        if isempty(pg); continue; end
        if pg(i) > 1e-8 && li(i).firstS < 0;         li(i).firstS = s; end
        if ~isempty(lo) && lo(i) > 0 && li(i).doneS < 0; li(i).doneS = s; end
        if ~isempty(rh) && rh(i) > 0 && prevR == 0 && li(i).coldS < 0; li(i).coldS = s; end
        if pg(i) > prevP + 1e-8
            if ~isempty(rh) && rh(i) > 0; li(i).coldN = li(i).coldN + 1;
            else;                          li(i).hotN  = li(i).hotN  + 1; end
        end
        if ~isempty(ur) && ur(i) > li(i).maxU && ur(i) < 1e5
            li(i).maxU = ur(i); li(i).maxUs = s;
        end
        prevP = pg(i);
        if ~isempty(rh); prevR = rh(i); end
    end
    fp = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', nSteps);
    fr = GetStepValue(Grid, 'Grid.Load.LEG.rho', nSteps);
    li(i).finalP = fp(i);  li(i).finalR = fr(i);
    li(i).ok = (li(i).doneS >= 0);

    % Detect RoCoF-constrained cold-start steps
    for s = 1:nSteps
        pp = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', s-1);
        pc = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', s);
        rp = GetStepValue(Grid, 'Grid.Load.LEG.rho', s-1);
        if isempty(pp)||isempty(pc)||isempty(rp); continue; end
        dp = pc(i) - pp(i);
        if dp < 1e-8 || rp(i) == 0; continue; end
        gOn = GetStepValue(Grid, 'Grid.Generator.IsOn', s-1);
        Ss  = sum(Grid.Generator.Capacity(gOn > 0));
        dPm = 1.0 * 2 * 4.0 * Ss / 60;
        Rdt = li(i).R_max * dt;
        rem = li(i).P_nom - pp(i);
        if dPm <= Rdt && dPm <= rem; li(i).rocof = true; end
        ev.s = s; ev.Ss = Ss; ev.dPm = dPm; ev.Rdt = Rdt; ev.rem = rem; ev.dp = dp;
        if dPm <= Rdt && dPm <= rem;     ev.bind = 'RoCoF';
        elseif Rdt <= dPm && Rdt <= rem;  ev.bind = 'R_max';
        else;                             ev.bind = 'remaining'; end
        li(i).events{end+1} = ev;
    end
end

%% ========== WRITE REPORT ==========

%% Header
W(fid, '# AIDC Reconnection Analysis Report — %s\n\n', systemName);
W(fid, '**System:** %s | **GRIM** Version 4.0.0 | **Date:** %s\n\n', systemName, datestr(now,0)); %#ok
W(fid, '**Duration:** %d steps, %.1f min | **AIDCs:** %d/%d complete\n\n', ...
    nSteps, GetStepValue(Grid,'Grid.Time',nSteps), sum([li.ok]), nLEG);
W(fid, '---\n\n');

%% Embedded plot
W(fid, '## Reconnection Overview\n\n');
W(fid, '![AIDC Reconnection Status](GRIM_LEG_%s.png)\n\n', systemName);
W(fid, 'Four panels (top to bottom):\n');
W(fid, '- **p_grid** — active power transferred from grid to AIDC (solid = actual, dashed = target P_nom)\n');
W(fid, '- **T_remain** — remaining backup fuel/battery time in hours\n');
W(fid, '- **Urgency U** — dynamic priority index: U = (1/Priority) / T_remain (log scale; higher = more critical)\n');
W(fid, '- **rho** — cold-start flag: Hot = backup generation running; Cold = fuel exhausted, load on grid only\n\n');
W(fid, '---\n\n');

%% Configuration
W(fid, '## 1. AIDC Configuration\n\n');
W(fid, '| ID | Name | Bus | P_nom | Q_nom | Priority | Backup Duration | Ramp R_max | Backup Gen |\n');
W(fid, '|----|------|-----|-------|-------|----------|----------------|-----------|------------|\n');
for i = 1:nLEG
    W(fid, '| %d | %s | %d | %.2f pu | %.2f pu | %d | %s | %.4f pu/min | %.2f pu |\n', ...
        Grid.Load.LEG.ID(i), li(i).name, li(i).bus, li(i).P_nom, li(i).Q_nom, ...
        li(i).pri, fuelStr(li(i).Tfuel_h), li(i).R_max, Grid.Load.LEG.P_gen(i));
end
W(fid, '\n');

%% Summary
W(fid, '## 2. Reconnection Summary\n\n');
W(fid, '| AIDC | Status | Mode | Hot Steps | Cold Steps | Time | Final p_grid | RoCoF Active? |\n');
W(fid, '|------|--------|------|-----------|------------|------|-------------|---------------|\n');
for i = 1:nLEG
    if li(i).ok; st='COMPLETE'; tt=sprintf('%.1f min',GetStepValue(Grid,'Grid.Time',li(i).doneS));
    else;        st='**INCOMPLETE**'; tt='--'; end
    if li(i).coldN>0 && li(i).hotN>0; md='Hot then Cold';
    elseif li(i).coldN>0;             md='Cold only';
    else;                              md='Hot switch'; end
    rc = 'No'; if li(i).rocof; rc = '**Yes**'; end
    W(fid, '| %s | %s | %s | %d | %d | %s | %.4f pu | %s |\n', ...
        li(i).name, st, md, li(i).hotN, li(i).coldN, tt, li(i).finalP, rc);
end
W(fid, '\n---\n\n');

%% Per-LEG narrative
W(fid, '## 3. Detailed Reconnection Narrative\n\n');
for i = 1:nLEG
    W(fid, '### 3.%d  %s (Bus %d)\n\n', i, li(i).name, li(i).bus);

    % Outcome
    if li(i).ok
        W(fid, '**Result:** Successfully reconnected at Step %d (t = %.1f min).\n\n', ...
            li(i).doneS, GetStepValue(Grid,'Grid.Time',li(i).doneS));
    else
        W(fid, '**Result:** Incomplete — stalled at %.4f / %.4f pu (%.0f%%).\n\n', ...
            li(i).finalP, li(i).P_nom, 100*li(i).finalP/max(li(i).P_nom,1e-6));
    end

    % Waiting phase
    waitEnd = max(li(i).firstS - 1, 0);
    W(fid, '**Waiting Phase (Steps 0–%d):** ', waitEnd);
    W(fid, 'The facility ran on backup power (%s reserve). ', fuelStr(li(i).Tfuel_h));
    if li(i).coldS > 0 && (li(i).firstS < 0 || li(i).coldS <= li(i).firstS)
        W(fid, 'Fuel exhausted at Step %d **before** the grid reached Bus %d — cold-start required.\n\n', ...
            li(i).coldS, li(i).bus);
    elseif li(i).coldS > 0
        W(fid, 'Grid arrived in time for hot-switch to begin, but fuel ran out during ramp (Step %d).\n\n', ...
            li(i).coldS);
    else
        W(fid, 'Fuel reserve was sufficient throughout — full hot-switch.\n\n');
    end

    % Hot phase
    if li(i).hotN > 0
        hd = li(i).R_max * dt;
        W(fid, '**Hot-Switch Phase (%d step%s):** ', li(i).hotN, plu(li(i).hotN));
        W(fid, 'Load transferred at R_max = %.4f pu/min (%.4f pu per %d-min step). ', ...
            li(i).R_max, hd, dt);
        if li(i).coldN > 0
            W(fid, 'After %d hot step%s the backup fuel was exhausted — switched to cold-start protocol.\n\n', ...
                li(i).hotN, plu(li(i).hotN));
        else
            W(fid, 'Completed entirely via hot-switch.\n\n');
        end
    end

    % Cold phase
    if li(i).coldN > 0
        W(fid, '**Cold-Start Phase (%d step%s):** ', li(i).coldN, plu(li(i).coldN));
        W(fid, 'Backup offline. Each load step limited by three constraints:\n\n');
        W(fid, '> ΔP = min( RoCoF_max × 2H × S_sys / f₀ ,  R_max × Δt ,  P_nom − p_grid )\n\n');
        if ~isempty(li(i).events)
            W(fid, '| Step | S_sys (pu) | RoCoF Limit | Ramp Limit | Remaining | **Actual ΔP** | **Binding** |\n');
            W(fid, '|------|-----------|------------|-----------|-----------|------------|----------|\n');
            for k = 1:length(li(i).events)
                ev = li(i).events{k};
                bd = ev.bind;
                if strcmp(ev.bind,'RoCoF'); bd = '**RoCoF**'; end
                W(fid, '| %d | %.3f | %.4f | %.4f | %.4f | **%.4f** | %s |\n', ...
                    ev.s, ev.Ss, ev.dPm, ev.Rdt, ev.rem, ev.dp, bd);
            end
            W(fid, '\n');
        end
        if li(i).rocof
            W(fid, '> The RoCoF constraint was **binding**: the limited online generation ');
            W(fid, '(S_sys) restricted the load step to prevent frequency excursions > 1.0 Hz/s.\n\n');
        else
            W(fid, '> RoCoF was not binding — R_max or remaining demand was the tighter limit.\n\n');
        end
    end
end
W(fid, '---\n\n');

%% Step table
W(fid, '## 4. Step-by-Step Data\n\n');
W(fid, '| Step | Time |');
for i = 1:nLEG; W(fid, ' %s p_grid | T_rem | rho | U |', li(i).name); end
W(fid, '\n|------|------|');
for i = 1:nLEG; W(fid, '-------|-------|-----|------|'); end
W(fid, '\n');

for s = 0:nSteps
    t = GetStepValue(Grid,'Grid.Time',s);
    pg = GetStepValue(Grid,'Grid.Load.LEG.p_grid',s);
    tr = GetStepValue(Grid,'Grid.Load.LEG.T_remain',s);
    ur = GetStepValue(Grid,'Grid.Load.LEG.U',s);
    rh = GetStepValue(Grid,'Grid.Load.LEG.rho',s);
    W(fid, '| %d | %.1f |', s, t);
    for i = 1:nLEG
        pv=0;tv=0;uv=0;rv=0;
        if ~isempty(pg); pv=pg(i); end
        if ~isempty(tr); tv=tr(i); end
        if ~isempty(ur); uv=ur(i); end
        if ~isempty(rh); rv=rh(i); end
        rs='Hot'; if rv>0; rs='**Cold**'; end
        W(fid, ' %.4f | %s | %s | %.4f |', pv, fuelStr2(tv), rs, uv);
    end
    W(fid, '\n');
end
W(fid, '\n');

%% Urgency
W(fid, '## 5. Urgency Prioritization\n\n');
W(fid, 'The urgency index U = (1/Priority) / T_remain dynamically reorders the restoration queue. ');
W(fid, 'When T_remain falls below 2 × Δ_min (= %d min), the AIDC enters the **urgent** queue ', ...
    2 * Grid.Load.LEG.Delta_min(1));
W(fid, 'and preempts generator cranking and critical load restoration.\n\n');
for i = 1:nLEG
    if li(i).maxU > 0
        W(fid, '- **%s** (Priority=%d): peak U = %.4f at Step %d (t=%.1f min)\n', ...
            li(i).name, li(i).pri, li(i).maxU, li(i).maxUs, ...
            GetStepValue(Grid,'Grid.Time',li(i).maxUs));
    end
end
W(fid, '\n');

%% RoCoF
W(fid, '## 6. RoCoF Constraint Summary\n\n');
anyRocof = any([li.rocof]);
if anyRocof
    W(fid, 'The RoCoF (Rate of Change of Frequency) constraint was **active** in this scenario:\n\n');
    W(fid, '> ΔP_max = RoCoF_max × 2H × S_sys / f₀ = 1.0 × 2 × 4.0 × S_sys / 60\n\n');
    W(fid, 'This constraint prevents load steps that would cause frequency to drop faster than 1.0 Hz/s. ');
    W(fid, 'It becomes binding when the AIDC demand step (R_max × Δt) exceeds the system''s ');
    W(fid, 'frequency stability margin, which depends on total online inertia (H × S_sys).\n\n');
else
    W(fid, 'The RoCoF constraint was **not binding** in any step. ');
    W(fid, 'The online generation capacity was sufficient to absorb all load steps without ');
    W(fid, 'exceeding the 1.0 Hz/s RoCoF limit.\n\n');
end

%% PSCAD
W(fid, '## 7. PSCAD Integration\n\n');
W(fid, 'Thevenin equivalent parameters are in `Monitoring/PSCAD_log.csv` (Ssc, Rth, Xth per step per AIDC bus).\n\n');
W(fid, 'For EMT simulation: use AC Source (1.0 pu, 60 Hz) + Series RL (Rth, Xth from CSV) ');
W(fid, 'as grid equivalent, connect AIDC model (e.g., PNNL DML), apply ramp profile from Section 4.\n\n');

W(fid, '---\n\n');
W(fid, '*Report generated by GRIM Version 4.0.0 — %s*\n', datestr(now,0)); %#ok
fclose(fid);
fprintf('  AIDC report written to: %s\n', reportFile);
end

%% ===== Helpers =====
function W(fid, varargin)
    fprintf(fid, varargin{:});
end

function s = fuelStr(h)
    if h >= 1; s = sprintf('%.1f h', h);
    else;      s = sprintf('%.0f min', h*60); end
end

function s = fuelStr2(mins)
    if mins >= 60; s = sprintf('%.1fh', mins/60);
    else;          s = sprintf('%.0fm', mins); end
end

function s = plu(n)
    if n == 1; s = ''; else; s = 's'; end
end
