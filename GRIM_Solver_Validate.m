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
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.
%
% AI-ASSISTED DEVELOPMENT NOTICE:
% Portions of this software were developed with the assistance of
% AI-based programming tools. All AI-generated code has been reviewed,
% tested, and validated by the author.
% ************************************************************


function [Grid, valResults] = GRIM_Solver_Validate(Grid, userSequence, stopOnFail, autoComplete)
% GRIM_Solver_Validate  Validate a user-specified restoration sequence
%
%   The user provides an ordered list of gen/CL targets.  For each target
%   in order, the solver automatically finds the crank path (EnergizePath),
%   runs OPF, and reports success/failure.  No priority-list search or
%   backtracking is performed — the user's sequence is taken as-is.
%
%   After the user sequence, if autoComplete is true, remaining targets
%   are automatically completed using the backtrack solver logic.
%
%   Inputs:
%     Grid         - initialized Grid structure (after Initialization)
%     userSequence - struct array, each element has:
%                      .type  = 'gen' or 'cl'
%                      .id    = generator / critical-load ID (integer)
%     stopOnFail   - true  = abort on first failure
%                    false = skip failed steps and continue
%     autoComplete - true  = auto-complete remaining targets after user seq
%                    false = stop after user sequence (default)
%
%   Outputs:
%     Grid       - updated Grid structure (committed steps only)
%     valResults - struct array with per-step validation outcome:
%                    .step, .type, .id, .bus, .success, .reason, .time

if nargin < 4, autoComplete = false; end

%% =================== Initialize ===================
GRM1_LoopInit;
HITS_Logger(Grid, 'init');

nTargets   = length(userSequence);
valResults = struct('step',{},'type',{},'id',{},'bus',{}, ...
                    'success',{},'reason',{},'time',{});

fprintf('[GRIM] Validation solver active. %d targets in user sequence.\n', nTargets);
fprintf('[GRIM] Stop on failure: %s\n', mat2str(stopOnFail));
fprintf('[GRIM] Auto-complete remaining: %s\n\n', mat2str(autoComplete));

% Print user sequence
fprintf('  User-defined sequence:\n');
for k = 1:nTargets
    t = userSequence(k);
    tBus = getTargetBus(Grid, t);
    fprintf('    %2d. %s_%d  (Bus %d)\n', k, t.type, t.id, tBus);
end
fprintf('\n');

nFailed  = 0;
nSkipped = 0;
userAborted = false;

%% =================== Main loop ===================
for k = 1:nTargets
    target  = userSequence(k);
    tBus    = getTargetBus(Grid, target);
    tKey    = sprintf('%s_%d', target.type, target.id);

    %% ---- Check: target already online? ----
    if strcmp(target.type, 'gen')
        prevOn = GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step);
        if ~isempty(prevOn) && prevOn(target.id) > 0
            fprintf('  [VALIDATE] #%d: %s (Bus %d) already online. Skipping.\n', ...
                k, tKey, tBus);
            valResults(end+1) = makeResult(Grid.step, target, tBus, 1, 'already_online', 0); %#ok<AGROW>
            continue;
        end
    else
        prevOn = GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step);
        if ~isempty(prevOn) && prevOn(target.id) > 0
            fprintf('  [VALIDATE] #%d: %s (Bus %d) already online. Skipping.\n', ...
                k, tKey, tBus);
            valResults(end+1) = makeResult(Grid.step, target, tBus, 1, 'already_online', 0); %#ok<AGROW>
            continue;
        end
    end

    %% ---- Prepare step ----
    pre_step_Grid = Grid;
    Grid.step     = Grid.step + 1;
    step_num      = Grid.step;

    fprintf('\n~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~\n');
    fprintf('Step=%d  [VALIDATE #%d: %s  Bus %d]\n', step_num, k, tKey, tBus);

    Grid.Bus.BusSet = [];
    Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', step_num, ...
                           Grid.Parameters.Depth - 1);

    %% ---- Set target directly (bypass BuildPriorityList) ----
    Grid.CurrentTarget.type = target.type;
    Grid.CurrentTarget.id   = double(target.id);
    Grid.CurrentTarget.bus  = double(tBus);
    Grid.CurrentTarget_Key  = tKey;

    if strcmp(target.type, 'gen')
        Grid.GeneratorsWaitForStart = target.id;
        Grid.NextGeneratorReference = 1;
    else
        Grid.GeneratorsWaitForStart = [];
        Grid.NextGeneratorReference = 0;
    end

    %% ---- Depth loop: expand BD until target bus is reachable ----
    maxDepth  = max(Grid.Bus.ID);
    pathFound = false;
    prev_nBus = 0;

    for D = 1:maxDepth
        Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', step_num, D);
        Grid = GRM1_FormTM(Grid);
        Grid = GRM1_DepthBusSet(Grid);

        curr_nBus = length(Grid.Bus.BusSet);

        if ismember(tBus, Grid.Bus.BusSet)
            pathFound = true;
            if D == 1
                fprintf('~~~~~~~~~~~~~~~~~~~~~~~~~\nD=%d\n', D);
            else
                fprintf('Increase depth. D=%d\n', D);
            end
            break;
        end

        if D > 1 && curr_nBus == prev_nBus
            break;  % no new buses, target unreachable
        end
        prev_nBus = curr_nBus;
    end

    if ~pathFound
        fprintf('  [VALIDATE] %s (Bus %d): UNREACHABLE at any depth.\n', tKey, tBus);
        nFailed = nFailed + 1;
        valResults(end+1) = makeResult(step_num, target, tBus, 0, 'unreachable', 0); %#ok<AGROW>
        Grid = pre_step_Grid;  % roll back
        if stopOnFail
            fprintf('  [VALIDATE] Stopping on failure (step %d).\n', step_num);
            userAborted = true;
            break;
        else
            nSkipped = nSkipped + 1;
            fprintf('  [VALIDATE] Skipping, continuing with next target.\n');
            continue;
        end
    end

    %% ---- Save clean Grid for rollback on OPF failure ----
    Grid_clean = Grid;

    %% ---- EnergizePath ----
    Grid = GRM1_EnergizePath(Grid);

    if isfield(Grid, 'Success') && Grid.Success == 0 && Grid.BranchTime == 0
        fprintf('  [VALIDATE] %s (Bus %d): no path found. FAIL.\n', tKey, tBus);
        nFailed = nFailed + 1;
        valResults(end+1) = makeResult(step_num, target, tBus, 0, 'no_path', 0); %#ok<AGROW>
        Grid = pre_step_Grid;
        if stopOnFail
            fprintf('  [VALIDATE] Stopping on failure (step %d).\n', step_num);
            userAborted = true;
            break;
        else
            nSkipped = nSkipped + 1;
            continue;
        end
    end

    %% ---- OPF ----
    Grid = GRM1_OPF(Grid);
    HITS_Logger(Grid, 'opf_attempt', target.id, Grid.Success);

    if Grid.Success == 1
        %% ---- Commit step ----
        Grid = GRM1_CalculateTime(Grid);
        Grid = GRM1_UpdateGrid(Grid);
        t_now = GetStepValue(Grid, 'Grid.Time', step_num);

        fprintf('  [VALIDATE] %s (Bus %d): OPF OK.  t=%.1f min\n', tKey, tBus, t_now);
        HITS_Logger(Grid, 'step_end');
        valResults(end+1) = makeResult(step_num, target, tBus, 1, 'ok', t_now); %#ok<AGROW>
    else
        fprintf('  [VALIDATE] %s (Bus %d): OPF FAILED.\n', tKey, tBus);
        nFailed = nFailed + 1;
        valResults(end+1) = makeResult(step_num, target, tBus, 0, 'opf_failed', 0); %#ok<AGROW>
        Grid = pre_step_Grid;
        if stopOnFail
            fprintf('  [VALIDATE] Stopping on failure (step %d).\n', step_num);
            userAborted = true;
            break;
        else
            nSkipped = nSkipped + 1;
            continue;
        end
    end
end

%% =================== Auto-complete remaining targets ===================
nAutoOK   = 0;
nAutoFail = 0;

if autoComplete && ~userAborted
    % Check if any gen or CL or LEG still off
    genStillOff = any(GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step) == 0);
    clStillOff  = any(GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step) == 0);
    legStillOff = LEG_AnyPending(Grid);

    if genStillOff || clStillOff || legStillOff
        fprintf('\n');
        fprintf('  ============================================================\n');
        fprintf('  AUTO-COMPLETE: solving remaining targets with backtrack\n');
        fprintf('  ============================================================\n\n');

        %% ---- Backtrack state (mirrors GRIM_Solver_Backtrack) ----
        bt_snapshots = {};
        bt_chosen    = {};
        bt_skip      = {};
        bt_maxBT     = Grid.Config.MaxBacktrack;
        bt_maxSteps  = Grid.Config.MaxSteps;

        % Extend step budget for LEG ramp steps
        if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
            nLEG_vc = length(Grid.Load.LEG.ID);
            legExtra_vc = 0;
            for li = 1:nLEG_vc
                rampSteps = ceil(Grid.Load.LEG.P_nom(li) / ...
                    (Grid.Load.LEG.R_max(li) * Grid.Parameters.TimeStep));
                legExtra_vc = legExtra_vc + rampSteps;
            end
            bt_maxSteps = bt_maxSteps + legExtra_vc;
        end

        while any(GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step) == 0) || ...
              any(GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step) == 0) || ...
              LEG_AnyPending(Grid)

            pre_step_Grid = Grid;
            Grid.step     = Grid.step + 1;
            next_step     = Grid.step;

            if next_step > bt_maxSteps
                fprintf('[AUTO] Safety limit (%d steps) reached.\n', bt_maxSteps);
                nAutoFail = nAutoFail + 1;
                break;
            end

            bt_snapshots{next_step} = pre_step_Grid;
            if length(bt_skip) < next_step || ~iscell(bt_skip{next_step})
                bt_skip{next_step} = {};
            end

            Grid.Bus.BusSet = [];
            Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', Grid.step, ...
                                   Grid.Parameters.Depth - 1);

            [step_ok, Grid, chosen_key] = GRIM_ExecuteBDStep(Grid, bt_skip{next_step});

            if step_ok
                bt_chosen{Grid.step} = chosen_key;
                nAutoOK = nAutoOK + 1;

                % Record in valResults
                if ~strcmp(chosen_key, 'idle')
                    parts = regexp(chosen_key, '^(\w+)_(\d+)$', 'tokens');
                    if ~isempty(parts)
                        aTarget.type = parts{1}{1};
                        aTarget.id   = str2double(parts{1}{2});
                        aBus = getTargetBus(Grid, aTarget);
                        t_now = GetStepValue(Grid, 'Grid.Time', Grid.step);
                        valResults(end+1) = makeResult(Grid.step, aTarget, aBus, ...
                            1, 'auto', t_now); %#ok<AGROW>
                    end
                end
                continue;
            end

            %% ---- Backtrack (same logic as GRIM_Solver_Backtrack) ----
            %  If only LEGs pending, don't backtrack — stop gracefully
            allGenDoneV = all(GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step - 1) > 0);
            allCLDoneV  = all(GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', Grid.step - 1) > 0);
            legPendingV = false;
            if isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID)
                legOnV = GetStepValue(Grid, 'Grid.Load.LEG.IsOn', Grid.step - 1);
                legPendingV = any(legOnV == 0);
            end
            if allGenDoneV && allCLDoneV && legPendingV
                fprintf('\n  [AUTO-BT] Step %d FAILED (LEG-only phase). Greedy fallback — stop.\n', Grid.step);
                Grid = pre_step_Grid;
                break;
            end

            fprintf('\n  [AUTO-BT] Step %d FAILED.\n', Grid.step);
            backtrack_ok = false;

            for layer = 1:bt_maxBT
                rollback_to = Grid.step - 1;
                if rollback_to < 1, break; end
                if rollback_to > length(bt_chosen) || isempty(bt_chosen{rollback_to})
                    break;
                end

                old_key = bt_chosen{rollback_to};
                % An idle (waiting) step has no alternative; undoing it
                % would repeat the same sequence without end.
                if strcmp(old_key, 'idle')
                    break;
                end
                bt_skip{rollback_to}{end+1} = old_key;

                for ss = (rollback_to+1):length(bt_skip)
                    bt_skip{ss} = {};
                end

                if rollback_to <= length(bt_snapshots) && ~isempty(bt_snapshots{rollback_to})
                    Grid = bt_snapshots{rollback_to};
                else
                    break;
                end

                Grid.step = Grid.step + 1;
                Grid.Bus.BusSet = [];
                Grid = UpdateStepValue(Grid, 'Grid.Parameters.D', Grid.step, ...
                                       Grid.Parameters.Depth - 1);

                [step_ok, Grid, chosen_key] = GRIM_ExecuteBDStep(Grid, bt_skip{rollback_to});

                if step_ok
                    bt_chosen{Grid.step} = chosen_key;
                    nAutoOK = nAutoOK + 1;
                    backtrack_ok = true;

                    if ~strcmp(chosen_key, 'idle')
                        parts = regexp(chosen_key, '^(\w+)_(\d+)$', 'tokens');
                        if ~isempty(parts)
                            aTarget.type = parts{1}{1};
                            aTarget.id   = str2double(parts{1}{2});
                            aBus = getTargetBus(Grid, aTarget);
                            t_now = GetStepValue(Grid, 'Grid.Time', Grid.step);
                            valResults(end+1) = makeResult(Grid.step, aTarget, aBus, ...
                                1, 'auto', t_now); %#ok<AGROW>
                        end
                    end
                    break;
                end
            end

            if ~backtrack_ok
                fprintf('  [AUTO-BT] Exhausted alternatives. Restoration INCOMPLETE.\n');
                nAutoFail = nAutoFail + 1;
                break;
            end
        end
    end
end

%% =================== Summary ===================
nOK      = sum([valResults.success] == 1 & ~strcmp({valResults.reason},'already_online') ...
               & ~strcmp({valResults.reason},'auto'));
nAlready = sum(strcmp({valResults.reason},'already_online'));
nAuto    = sum(strcmp({valResults.reason},'auto'));

fprintf('\n');
fprintf('  ============================================================\n');
fprintf('  VALIDATION SUMMARY\n');
fprintf('  ============================================================\n');
fprintf('    User targets:     %d\n', nTargets);
fprintf('    Succeeded:        %d\n', nOK);
fprintf('    Already online:   %d\n', nAlready);
fprintf('    Failed:           %d\n', nFailed);
fprintf('    Skipped:          %d\n', nSkipped);
if autoComplete
    fprintf('    Auto-completed:   %d\n', nAuto);
    if nAutoFail > 0
        fprintf('    Auto-fail:        %d\n', nAutoFail);
    end
end
fprintf('  ============================================================\n');

% Print detailed table
fprintf('\n  %-5s  %-10s  %-5s  %-8s  %-14s  %-8s\n', ...
    'Step', 'Target', 'Bus', 'Result', 'Reason', 'Time');
fprintf('  %-5s  %-10s  %-5s  %-8s  %-14s  %-8s\n', ...
    '----', '----------', '-----', '--------', '--------------', '--------');
for r = 1:length(valResults)
    vr = valResults(r);
    if vr.success
        resStr = 'OK';
    else
        resStr = 'FAIL';
    end
    if vr.time > 0
        tStr = sprintf('%.1f', vr.time);
    else
        tStr = '--';
    end
    fprintf('  %-5d  %-10s  %-5d  %-8s  %-14s  %-8s\n', ...
        vr.step, sprintf('%s_%d',vr.type,vr.id), vr.bus, resStr, vr.reason, tStr);
end
fprintf('\n');

if nFailed == 0 && nAutoFail == 0
    if nAuto > 0
        fprintf('  *** VALIDATION PASSED + AUTO-COMPLETE — all targets feasible. ***\n\n');
    else
        fprintf('  *** VALIDATION PASSED — all targets feasible. ***\n\n');
    end
else
    fprintf('  *** VALIDATION FAILED — %d target(s) infeasible. ***\n\n', nFailed + nAutoFail);
end

% Store results in Grid for report export
Grid.ValidationResults  = valResults;
Grid.ValidationSequence = userSequence;
Grid.AutoComplete       = autoComplete;

end


%% =================== Helper functions ===================

function bus = getTargetBus(Grid, target)
% Return the bus ID for a given target
    if strcmp(target.type, 'gen')
        bus = double(Grid.Generator.BusID(target.id));
    elseif strcmp(target.type, 'cl')
        bus = double(Grid.Load.CriticalLoad.BusID(target.id));
    else
        bus = 0;
    end
end


function r = makeResult(step, target, bus, success, reason, time)
% Create a validation result struct
    r.step    = step;
    r.type    = target.type;
    r.id      = double(target.id);
    r.bus     = double(bus);
    r.success = success;
    r.reason  = reason;
    r.time    = time;
end
