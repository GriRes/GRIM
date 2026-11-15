% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function Grid = GRIM_ExtendToMilestone(Grid, milestoneEnd)
%GRIM_ExtendToMilestone  Extrapolate beyond solver endpoint to M2 or M3
%
%   Grid = GRIM_ExtendToMilestone(Grid, milestoneEnd)
%
%   Pure physical extrapolation (no OPF):
%     - Cranking gens: hold -SR until CrankDone, then ramp up
%     - Ramping gens:  ramp at RampRate, capped at Pmax
%     - CL: hold constant
%     - DL: hold last dispatched value
%     - Topology: unchanged
%
%   milestoneEnd:
%     1 = M1 (no extension)
%     2 = M2 (all NBS finished crank)
%     3 = M3 (all NBS at min output)

if nargin < 2 || isempty(milestoneEnd) || milestoneEnd <= 1
    return;
end

%% =================== Compute milestone target time ===================
nGen = length(Grid.Generator.ID);

if isfield(Grid.Generator, 'BlackStartFlag')
    genIsBS = (Grid.Generator.BlackStartFlag(:) == 1);
else
    genIsBS = (Grid.Generator.StartRequirement(:) == 0) & ...
              (Grid.Generator.TimeToCrank(:) == 0);
end

maxCrankDone  = 0;
maxMinOutTime = 0;

for gi = 1:nGen
    if genIsBS(gi); continue; end
    st = Grid.Generator.StartTime(gi);
    if st <= 0; continue; end

    crankDone  = st + Grid.Generator.TimeToCrank(gi);
    cap        = Grid.Generator.Capacity(gi);
    rp         = Grid.Generator.RampingRate(gi);
    amin       = Grid.Generator.MinOutputRate(gi);
    sr         = Grid.Generator.StartRequirement(gi);
    pMinOut    = cap * amin;
    rampTime   = (pMinOut + sr) / (rp / 60);
    minOutTime = crankDone + rampTime;

    maxCrankDone  = max(maxCrankDone, crankDone);
    maxMinOutTime = max(maxMinOutTime, minOutTime);
end

switch milestoneEnd
    case 2, tTarget = maxCrankDone;  msLabel = 'M2';
    case 3, tTarget = maxMinOutTime; msLabel = 'M3';
    otherwise, return;
end

%% =================== Check if extension needed ===================
tNow = GetStepValue(Grid, 'Grid.Time', Grid.step);
if tNow >= tTarget - 1e-6
    return;
end

dt = Grid.Parameters.TimeStep;   % planning time step (min)
nDL = length(Grid.Load.DispatchableLoad.ID);

fprintf('\n');
fprintf('  [EXTEND] Extrapolating from %.1f to %s (%.1f min)\n', tNow, msLabel, tTarget);

maxExtSteps = 200;

%% =================== Extension loop ===================
for ext = 1:maxExtSteps
    tNow = GetStepValue(Grid, 'Grid.Time', Grid.step);
    if tNow >= tTarget - 1e-6
        break;
    end

    %% ---- Increment step ----
    Grid.step = Grid.step + 1;
    s = Grid.step;
    tNew = min(tNow + dt, tTarget);

    %% ---- Copy topology from previous step (unchanged) ----
    Grid = UpdateStepValue(Grid, 'Grid.Bus.IsOn',        s, GetStepValue(Grid, 'Grid.Bus.IsOn', s-1));
    Grid = UpdateStepValue(Grid, 'Grid.Bus.TimeOn',      s, GetStepValue(Grid, 'Grid.Bus.TimeOn', s-1));
    Grid = UpdateStepValue(Grid, 'Grid.Line.IsOn',       s, GetStepValue(Grid, 'Grid.Line.IsOn', s-1));
    Grid = UpdateStepValue(Grid, 'Grid.Transformer.IsOn', s, GetStepValue(Grid, 'Grid.Transformer.IsOn', s-1));
    Grid = UpdateStepValue(Grid, 'Grid.Generator.IsOn',  s, GetStepValue(Grid, 'Grid.Generator.IsOn', s-1));
    Grid = UpdateStepValue(Grid, 'Grid.Parameters.D',    s, GetStepValue(Grid, 'Grid.Parameters.D', s-1));

    %% ---- Copy load states ----
    Grid = UpdateStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn',      s, ...
           GetStepValue(Grid, 'Grid.Load.CriticalLoad.IsOn', s-1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn',  s, ...
           GetStepValue(Grid, 'Grid.Load.DispatchableLoad.IsOn', s-1));

    %% ---- DL: hold last value ----
    Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', s, ...
           GetStepValue(Grid, 'Grid.Load.DispatchableLoad.P_Out', s-1));
    Grid = UpdateStepValue(Grid, 'Grid.Load.DispatchableLoad.Q_Out', s, ...
           GetStepValue(Grid, 'Grid.Load.DispatchableLoad.Q_Out', s-1));

    %% ---- Generator P_Out: physical model ----
    prevP = GetStepValue(Grid, 'Grid.Generator.P_Out', s-1);
    newP  = prevP;

    for gi = 1:nGen
        if genIsBS(gi)
            % BS gen: ramp from current value
            rp   = Grid.Generator.RampingRate(gi);
            pmax = Grid.Generator.Pmax(gi);
            newP(gi) = min(prevP(gi) + rp/60 * (tNew - tNow), pmax);
        else
            st = Grid.Generator.StartTime(gi);
            if st <= 0; continue; end   % not started

            sr       = Grid.Generator.StartRequirement(gi);
            ckEnd    = st + Grid.Generator.TimeToCrank(gi);
            rp       = Grid.Generator.RampingRate(gi);
            pmax     = Grid.Generator.Pmax(gi);

            if tNew <= ckEnd + 1e-9
                % Still cranking
                newP(gi) = -sr;
            else
                % Post-crank: ramp from trajectory
                % Physical trajectory: P = rp/60 * (t - ckEnd) - sr
                % But also must not exceed previous OPF value's ramp
                if prevP(gi) <= -sr + 1e-9
                    % Was cranking in previous step, just finished
                    % Ramp from -SR
                    tRamp = tNew - ckEnd;
                    newP(gi) = min(rp/60 * tRamp - sr, pmax);
                else
                    % Normal ramping: continue from previous value
                    newP(gi) = min(prevP(gi) + rp/60 * (tNew - tNow), pmax);
                end
            end
        end
    end

    Grid = UpdateStepValue(Grid, 'Grid.Generator.P_Out', s, newP);

    %% ---- Time ----
    Grid = UpdateStepValue(Grid, 'Grid.Time', s, tNew);
end

tFinal = GetStepValue(Grid, 'Grid.Time', Grid.step);
fprintf('  [EXTEND] Done: %d steps, final time %.1f min\n', ext, tFinal);

end
