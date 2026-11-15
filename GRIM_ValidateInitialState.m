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


function Grid = GRIM_ValidateInitialState(Grid)
% GRIM_ValidateInitialState  Verify feasibility of the initial energized state
%
%   Runs OPF on the energized subnetwork at Step_0 (no cranking load).
%   If the OPF converges, sets Grid.Generator.P_Out.Step_0 from the
%   results.  If it fails, throws an error.
%
%   This function is called AFTER the partial-blackout initial state
%   has been applied to Grid.*.Step_0.
%
%   Uses GRM1_OPF with targetType = 'init_check' to skip cranking logic.

%% ---- Set up a synthetic step 1 context for OPF ----
% Grid.step may not exist yet (this runs before GRM1_LoopInit).
% Set step = 1 so OPF reads Step_0 as "previous step" and writes to step 1.
Grid.step  = 1;

% Provide the Temp fields that OPF expects (from EnergizePath output)
Grid.Bus.BusOnTemp          = GetStepValue(Grid, 'Grid.Bus.IsOn', 0);
Grid.Bus.TimeOnTemp         = GetStepValue(Grid, 'Grid.Bus.TimeOn', 0);
Grid.Line.LineOnTemp        = GetStepValue(Grid, 'Grid.Line.IsOn', 0);
Grid.Transformer.TranOnTemp = GetStepValue(Grid, 'Grid.Transformer.IsOn', 0);
Grid.Generator.GenOnTemp    = GetStepValue(Grid, 'Grid.Generator.IsOn', 0);
Grid.BranchTime             = 0;

% Copy DL state to step 1 so OPF can read it
dlOn = GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', 0);
Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', 1, dlOn);

% Copy CL state to step 1 so OPF can read it
clOn = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', 0);
Grid = UpdateStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', 1, clOn);

% Set CurrentTarget as init_check (no cranking load, pure feasibility)
Grid.CurrentTarget.type = 'init_check';
Grid.CurrentTarget.id   = 0;
Grid.CurrentTarget.bus  = 0;
Grid.CurrentTarget_Key  = 'init_check';

%% ---- Run OPF ----
fprintf('\n  ============================================================\n');
fprintf('  PARTIAL BLACKOUT: Validating initial state (OPF at Step 0)\n');
fprintf('  ============================================================\n');

% Write diagnostic dump to file (survives even if evalc loses output on error)
grimRoot_pb = fileparts(which('GRIM_Run'));
diagPath = fullfile(grimRoot_pb, 'Monitoring', 'pb_init_diag.txt');
dfid = fopen(diagPath, 'w');
if dfid > 0
    fprintf(dfid, 'PARTIAL-BLACKOUT INIT DIAGNOSTIC\n\n');
    fprintf(dfid, 'Grid.step = %d\n', Grid.step);
    fprintf(dfid, 'BusOnTemp   = %s\n', mat2str(Grid.Bus.BusOnTemp'));
    fprintf(dfid, 'LineOnTemp  = %s\n', mat2str(Grid.Line.LineOnTemp'));
    fprintf(dfid, 'TranOnTemp  = %s\n', mat2str(Grid.Transformer.TranOnTemp'));
    fprintf(dfid, 'GenOnTemp   = %s\n', mat2str(Grid.Generator.GenOnTemp'));
    fprintf(dfid, 'P_Out.Step_0 = %s\n', mat2str(GetStepValue(Grid,'Grid.Generator.P_Out',0)', 4));
    fprintf(dfid, 'GenCapacity  = %s\n', mat2str(Grid.Generator.Capacity'));
    fprintf(dfid, 'GenPmax      = %s\n', mat2str(Grid.Generator.Pmax'));
    fprintf(dfid, 'GenAmin      = %s\n', mat2str(Grid.Generator.MinOutputRate'));
    fprintf(dfid, 'CL.IsOn.Step_1 = %s\n', mat2str(GetStepValue(Grid,'Grid.Load.CriticalLoad.IsOn',1)'));
    fprintf(dfid, 'DL.IsOn.Step_1 = %s\n', mat2str(GetStepValue(Grid,'Grid.Load.DispatchableLoad.IsOn',1)'));
    fprintf(dfid, 'DL.P_Out.Step_0 = %s\n', mat2str(GetStepValue(Grid,'Grid.Load.DispatchableLoad.P_Out',0)'));
    fprintf(dfid, 'Time.Step_0 = %g\n', GetStepValue(Grid,'Grid.Time',0));
    fprintf(dfid, 'BranchTime  = %g\n', Grid.BranchTime);
    fprintf(dfid, 'StartTime   = %s\n', mat2str(Grid.Generator.StartTime));
    fprintf(dfid, 'isInitCheck target = %s\n', Grid.CurrentTarget.type);
    fprintf(dfid, '\nCalling GRM1_OPF...\n');
    fclose(dfid);
end

opfException = '';
try
    Grid = GRM1_OPF(Grid);
catch ME_opf
    opfException = sprintf('%s (in %s line %d)', ...
        ME_opf.message, ME_opf.stack(1).name, ME_opf.stack(1).line);
    Grid.Success = 0;
end

% Append OPF result to diagnostic file
dfid = fopen(diagPath, 'a');
if dfid > 0
    if ~isempty(opfException)
        fprintf(dfid, '\nOPF EXCEPTION: %s\n', opfException);
    else
        fprintf(dfid, '\nOPF returned. Success = %d\n', Grid.Success);
    end
    if isfield(Grid, 'OPF_Monitor') && ~isempty(Grid.OPF_Monitor)
        rec = Grid.OPF_Monitor(end);
        fprintf(dfid, 'nBusOn=%d nActive=%d nCrank=%d nLoad=%d\n', ...
            rec.nBusOn, rec.nActive, rec.nCrank, rec.nLoad);
        fprintf(dfid, 'ActiveGenIDs = %s\n', mat2str(rec.activeGenIDs));
        fprintf(dfid, 'ActivePmin   = %s\n', mat2str(rec.activePmin, 4));
        fprintf(dfid, 'ActivePmax   = %s\n', mat2str(rec.activePmax, 4));
        if ~isempty(rec.crankGenIDs)
            fprintf(dfid, 'CrankGenIDs  = %s\n', mat2str(rec.crankGenIDs));
        end
    end
    fclose(dfid);
end

if Grid.Success ~= 1
    % Build informative error message
    errDetail = 'Initial-state OPF FAILED.';
    if ~isempty(opfException)
        errDetail = sprintf('OPF EXCEPTION: %s', opfException);
    end
    errDetail = sprintf('%s\nDiagnostic file: Monitoring/pb_init_diag.txt', errDetail);
    errDetail = sprintf('%s\nOPF dump: Monitoring/opf_mpc_dump.mat', errDetail);
    errDetail = sprintf('%s\nOPF log:  Monitoring/opf_diag.txt', errDetail);

    Grid = rmfield(Grid, 'step');
    error('GRIM:PartialBlackout', '%s', errDetail);
end

%% ---- Extract P_Out and write to Step_0 ----
P_Out_init = Grid.Generator.P_OutPresent;

% For generators that are off, ensure P_Out = 0
genOn0 = GetStepValue(Grid, 'Grid.Generator.IsOn', 0);
for gi = 1:length(Grid.Generator.ID)
    if genOn0(gi) == 0
        P_Out_init(gi) = 0;
    end
end
Grid = UpdateStepValue(Grid, 'Grid.Generator.P_Out', 0, P_Out_init);

% Write DL P_Out and Q_Out to Step_0
Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', 0, ...
    Grid.Load.DispatchableLoad.P_OutPresent);
Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.Q_Out', 0, ...
    Grid.Load.DispatchableLoad.Q_OutPresent);

%% ---- Clean up synthetic step 1 fields ----
% Remove the temporary step-1 fields we created
if isfield(Grid.Load.DispatchableLoad.IsOn, 'Step_1')
    Grid.Load.DispatchableLoad.IsOn = rmfield(Grid.Load.DispatchableLoad.IsOn, 'Step_1');
end
if isfield(Grid.Load.CriticalLoad.IsOn, 'Step_1')
    Grid.Load.CriticalLoad.IsOn = rmfield(Grid.Load.CriticalLoad.IsOn, 'Step_1');
end

% Remove synthetic step field — GRM1_LoopInit will create Grid.step = 0
Grid = rmfield(Grid, 'step');

% Compute total load including extra loads
totalPload = sum(Grid.Load.CriticalLoad.P(clOn > 0)) + ...
    sum(Grid.Load.DispatchableLoad.P_OutPresent( ...
        Grid.Load.DispatchableLoad.P_OutPresent > 0));
if isfield(Grid, 'PartialBlackout') && isfield(Grid.PartialBlackout, 'ExtraLoads')
    el = Grid.PartialBlackout.ExtraLoads;
    if ~isempty(el.BusID)
        totalPload = totalPload + sum(el.P);
    end
end

fprintf('  Initial-state OPF: CONVERGED.  P_Out.Step_0 set.\n');
fprintf('  Total Pgen = %.2f MW   Total Pload = %.2f MW\n', ...
    sum(P_Out_init(P_Out_init > 0)), totalPload);
fprintf('  ============================================================\n\n');

end
