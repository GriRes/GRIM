% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRM1_UpdateGrid(Grid)
% GRM1_UpdateGrid  Commit the current step results to the Grid structure
%
%   v3b3: supports both generator and critical-load targets via
%   Grid.CurrentTarget.  When target is CL, no generator StartTime is
%   written and GeneratorTimePresent = 0 (set by caller).
%
%   Writes generator outputs, load dispatches, system time, bus/line/
%   transformer states, and generator start times.  Also applies the
%   ramping trajectory correction (Fix B).

%% ---- Determine target type ----
if isfield(Grid, 'CurrentTarget') && isstruct(Grid.CurrentTarget)
    isGenTarget = strcmp(Grid.CurrentTarget.type, 'gen');
    targetGenID = Grid.CurrentTarget.id;
else
    % Backward compat: old-style gen-only target
    isGenTarget = true;
    targetGenID = Grid.GeneratorsWaitForStart(Grid.NextGeneratorReference);
end

%% ---- Compute present time ----
% Each step lasts at least MinOperationTime (crew action time)
if isfield(Grid, 'Config') && isfield(Grid.Config, 'MinOperationTime')
    minOpTime = Grid.Config.MinOperationTime;
else
    minOpTime = 1;  % default 1 min
end
stepDuration = max(Grid.BranchTime + Grid.GeneratorTimePresent, minOpTime);
t_present = GetStepValue(Grid, 'Grid.Time', Grid.step - 1) + stepDuration;

%% ---- Fix B: Correct P_Out to ramping trajectory for post-cranking gens ----
genPOut = Grid.Generator.P_OutPresent;
genOn   = Grid.Generator.GenOnTemp;
genOnId = find(genOn > 0);

grimRoot = fileparts(which('GRIM_Run'));
diagPath = fullfile(grimRoot, 'Monitoring', 'opf_diag.txt');
fid_b = fopen(diagPath, 'a');
if fid_b > 0
    if isGenTarget
        fprintf(fid_b, '[FixB] Step %d | target gen=%d | t_present=%.3f | genOnId=%s\n', ...
            Grid.step, targetGenID, t_present, mat2str(genOnId'));
    else
        fprintf(fid_b, '[FixB] Step %d | target %s=%d | t_present=%.3f | genOnId=%s\n', ...
            Grid.step, Grid.CurrentTarget.type, Grid.CurrentTarget.id, t_present, mat2str(genOnId'));
    end
end

for ii = 1:length(genOnId)
    gi = genOnId(ii);
    % Skip target gen (its StartTime not written yet)
    if isGenTarget && gi == targetGenID
        if fid_b > 0; fprintf(fid_b, '  gen %d: SKIP (target)\n', gi); end
        continue;
    end
    sr = Grid.Generator.StartRequirement(gi);
    if sr < 1e-10
        if fid_b > 0; fprintf(fid_b, '  gen %d: SKIP (BS, sr=0)\n', gi); end
        continue;
    end
    % Skip generators that OPF dispatched as Active (OPF already used P_eff bounds)
    if isfield(Grid.Generator, 'OPF_ActiveIDs') && any(Grid.Generator.OPF_ActiveIDs == gi)
        if fid_b > 0; fprintf(fid_b, '  gen %d: SKIP (OPF-Active)\n', gi); end
        continue;
    end
    t1 = Grid.Generator.StartTime(gi) + Grid.Generator.TimeToCrank(gi);
    if t_present > t1
        k_ramp  = Grid.Generator.RampingRate(gi) / 60;
        C_gross = Grid.Generator.Capacity(gi) + sr;
        gross   = min(k_ramp * (t_present - t1), C_gross);
        P_traj  = gross - sr;
        P_old   = genPOut(gi);
        genPOut(gi) = max(genPOut(gi), P_traj);
        if fid_b > 0
            modTag = '';
            if genPOut(gi) ~= P_old; modTag = ' [MODIFIED]'; end
            fprintf(fid_b, '  gen %d: P_traj=%.4f, P_old=%.4f -> P_new=%.4f%s\n', ...
                gi, P_traj, P_old, genPOut(gi), modTag);
        end
    end
end
if fid_b > 0
    fprintf(fid_b, '  P_OutPresent after FixB: %s\n', mat2str(genPOut', 5));
    fclose(fid_b);
end
Grid.Generator.P_OutPresent = genPOut;

%% ---- Commit step values ----
Grid = UpdateStepValue(Grid, 'Grid.Generator.P_Out',              Grid.step, Grid.Generator.P_OutPresent);
Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out',  Grid.step, Grid.Load.DispatchableLoad.P_OutPresent);
Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.Q_Out',  Grid.step, Grid.Load.DispatchableLoad.Q_OutPresent);
Grid = UpdateStepValue(Grid, 'Grid.Time',                         Grid.step, t_present);
Grid = UpdateStepValue(Grid, 'Grid.Bus.IsOn',                     Grid.step, Grid.Bus.BusOnTemp);
Grid = UpdateStepValue(Grid, 'Grid.Bus.TimeOn',                   Grid.step, Grid.Bus.TimeOnTemp);
Grid = UpdateStepValue(Grid, 'Grid.Transformer.IsOn',             Grid.step, Grid.Transformer.TranOnTemp);
Grid = UpdateStepValue(Grid, 'Grid.Line.IsOn',                    Grid.step, Grid.Line.LineOnTemp);
Grid = UpdateStepValue(Grid, 'Grid.Generator.IsOn',               Grid.step, Grid.Generator.GenOnTemp);

%% ---- Generator-specific commit: set StartTime ----
if isGenTarget
    Grid.Generator.StartTime(targetGenID) = t_present - Grid.GeneratorTimePresent;
end

Grid.Parameters.KLast = Grid.Parameters.KPresent;

%% ---- LEG: Propagate state and log PSCAD parameters ----
if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
    % Propagate LEG state from previous step (LEG_CommitStep will
    % overwrite for LEG targets after UpdateGrid returns)
    Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.IsOn',     Grid.step, GetStepValue(Grid, 'Grid.Load.LEG.IsOn', Grid.step - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.p_grid',   Grid.step, GetStepValue(Grid, 'Grid.Load.LEG.p_grid', Grid.step - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.T_remain', Grid.step, GetStepValue(Grid, 'Grid.Load.LEG.T_remain', Grid.step - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.rho',      Grid.step, GetStepValue(Grid, 'Grid.Load.LEG.rho', Grid.step - 1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.LEG.U',        Grid.step, GetStepValue(Grid, 'Grid.Load.LEG.U', Grid.step - 1));
    Grid = LEG_LogPSCAD(Grid);
end

end
