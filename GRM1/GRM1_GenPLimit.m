% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [Pmax, Pmin] = GRM1_GenPLimit(genID, genPNow, genCap, genRP, genSR, genCrank, genAmin, genPmax, allTime, genStTime, dt)
% GRM1_GenPLimit  Time-aware generator output limits with ramping constraints
%
%   Returns [Pmax, Pmin] for generator genID at time allTime.
%   dt: time step in minutes (default = 10).
%
%   Three operating phases are handled:
%     1. Cranking phase: P fixed at -SR (start requirement as load)
%     2. Transition: cranking just ended, generator begins ramping up
%     3. Producing: generator above cranking, subject to ramp limits

if nargin < 11; dt = 10; end

t  = allTime;
t0 = genStTime(genID);
t1 = t0 + genCrank(genID);         % cranking end time

R = genSR(genID);
k = genRP(genID) / 60;             % pu/min

% Cap Pmax at rated capacity
effectivePmax = min(genPmax(genID), genCap(genID));
C = effectivePmax + R;              % max gross output

Pmax = -R;
Pmin = -R;

if (t + dt - t0) >= 0
    ut = 1.0;
else
    ut = 0.0;
end

genPNext = min(k * max(t + dt - t1, 0), C) - R * ut;

% ---- Cranking hard clamp ----
% If the generator is within the cranking period (current time before
% CrankDone, with margin for transition), lock output at -SR.  This
% prevents drift: if OPF previously dispatched slightly away from -SR,
% genPNow != -R would incorrectly trigger Case 3 (producing).
% Margin 0.5 min: within the last 0.5 min before CrankDone, let the
% Case 1/2 transition logic handle the boundary.
if t0 > 0 && t < t1 - 0.5
    Pmax = -R;
    Pmin = -R;
    return;
end

if genPNow(genID) == -R && genPNext == -R
    % Case 1: Still in cranking phase
    Pmax = -R;
    Pmin = -R;
    return;
elseif genPNow(genID) == -R && genPNext > -R
    % Case 2: Transitioning from cranking to producing
    % For NBS gens past crank-done, trajectory gives true minimum position
    if t > t1 && R > 1e-10
        P_traj_now = min(k * (t - t1), C) - R;
        Pmin = max(-R, P_traj_now);
    else
        Pmin = -R;
    end
    Pmax = genPNext;
    Pmax = max(Pmax, Pmin);
    return;
elseif genPNow(genID) > -R
    % Case 3: Generator already producing
    stepRamp = dt / 60 * genRP(genID);
    minTechOutput = genCap(genID) * genAmin(genID);

    % Ramping trajectory: minimum output if ramping since crank completion
    if t > t1 && genStTime(genID) > 0
        P_traj = min(k * (t - t1), C) - R;
    else
        P_traj = -R;
    end

    % Effective current position: at least the trajectory value
    % (between steps, NBS generators ramp along their trajectory;
    %  BS generators (R=0) can freely adjust, so use actual position)
    if R > 1e-10
        P_eff = max(genPNow(genID), P_traj);
    else
        P_eff = genPNow(genID);  % BS gen: no trajectory constraint
    end

    if P_eff >= minTechOutput
        % Above minimum technical output: allow ramp up and down
        Pmin = max(P_eff - stepRamp, minTechOutput);
    else
        if genStTime(genID) > 0 && P_eff > -R + 1e-6
            % Actively ramping up: enforce trajectory minimum
            Pmin = P_eff;
        else
            Pmin = max(P_eff - stepRamp, -R);
        end
    end

    Pmax = min(P_eff + stepRamp, effectivePmax);
    Pmax = max(Pmax, Pmin);  % ensure Pmax >= Pmin
end
