% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [ok, failures] = GRIM_PhysicsAsserts(G)
% GRIM_PhysicsAsserts  Physical-invariant checks on a completed Grid result
%
%   [ok, failures] = GRIM_PhysicsAsserts(G)
%
%   Checks the committed step sequence 0..sN for physical sanity,
%   independent of any golden file -- expected values here are physical
%   invariants, not recorded metrics:
%     1. Grid.Time is non-decreasing
%     2. If EnableFreqCheck: at every step with a FreqCheck record,
%        RoCoF_at_dP <= RoCoFmax and dP_step <= dP_allowed (tol 1e-9)
%     3. Bus/Line/Generator IsOn never reverts 1 -> 0 across committed steps
%     4. LEG (if present): p_grid non-decreasing, T_remain non-increasing,
%        p_grid <= P_nom, rho never reverts 1 -> 0 UNLESS the LEG
%        simultaneously reaches full reconnection (p_grid >= P_nom) that
%        step -- LEG_UpdateState.m intentionally resets rho=0 there
%     5. Bus voltage bounds -- SKIPPED (Grid does not store step-level bus
%        voltage; printed as a notice, does not affect ok/failures)
%
%   Returns:
%     ok       - true iff no failures found
%     failures - cell array of strings, one per violation found

TOL = 1e-9;
failures = {};

sN = G.step;
if isempty(GetStepValue(G, 'Grid.Time', sN))
    % G.step points at a step that was attempted but never committed
    % (e.g. restoration deadlocked); check only the committed prefix.
    sN = sN - 1;
end

%% ---- 1. Time monotonicity ----
for k = 1:sN
    Tk   = GetStepValue(G, 'Grid.Time', k);
    Tkm1 = GetStepValue(G, 'Grid.Time', k - 1);
    if Tk < Tkm1 - TOL
        failures{end+1} = sprintf('Step %d: Time decreased (%.6f -> %.6f)', k, Tkm1, Tk); %#ok<AGROW>
    end
end

%% ---- 2. Frequency/RoCoF bound ----
if G.Config.EnableFreqCheck
    for k = 1:sN
        fc = GetStepValue(G, 'Grid.FreqCheck', k);
        if isempty(fc); continue; end
        if fc.RoCoF_at_dP > G.Config.RoCoFmax + TOL
            failures{end+1} = sprintf('Step %d: RoCoF_at_dP=%.6f exceeds RoCoFmax=%.6f', ...
                k, fc.RoCoF_at_dP, G.Config.RoCoFmax); %#ok<AGROW>
        end
        if fc.dP_step > fc.dP_allowed + TOL
            failures{end+1} = sprintf('Step %d: dP_step=%.6f exceeds dP_allowed=%.6f', ...
                k, fc.dP_step, fc.dP_allowed); %#ok<AGROW>
        end
    end
end

%% ---- 3. IsOn one-directional (Bus / Line / Generator) ----
components = {'Grid.Bus.IsOn', 'Bus'; 'Grid.Line.IsOn', 'Line'; 'Grid.Generator.IsOn', 'Generator'};
for ci = 1:size(components, 1)
    field = components{ci, 1};
    name  = components{ci, 2};
    for k = 1:sN
        prevOn = GetStepValue(G, field, k - 1);
        currOn = GetStepValue(G, field, k);
        if isempty(prevOn) || isempty(currOn); continue; end
        dropped = find(prevOn(:) > 0 & currOn(:) == 0);
        if ~isempty(dropped)
            failures{end+1} = sprintf('Step %d: %s IsOn reverted 1->0 for ID(s) %s', ...
                k, name, mat2str(dropped')); %#ok<AGROW>
        end
    end
end

%% ---- 4. LEG monotonicity ----
if isfield(G.Load, 'LEG') && ~isempty(G.Load.LEG.ID)
    P_nom = G.Load.LEG.P_nom;
    for k = 1:sN
        pgPrev  = GetStepValue(G, 'Grid.Load.LEG.p_grid', k - 1);
        pgCurr  = GetStepValue(G, 'Grid.Load.LEG.p_grid', k);
        trPrev  = GetStepValue(G, 'Grid.Load.LEG.T_remain', k - 1);
        trCurr  = GetStepValue(G, 'Grid.Load.LEG.T_remain', k);
        rhoPrev = GetStepValue(G, 'Grid.Load.LEG.rho', k - 1);
        rhoCurr = GetStepValue(G, 'Grid.Load.LEG.rho', k);
        if isempty(pgCurr); continue; end

        if any(pgCurr(:) < pgPrev(:) - TOL)
            failures{end+1} = sprintf('Step %d: LEG p_grid decreased', k); %#ok<AGROW>
        end
        if any(trCurr(:) > trPrev(:) + TOL)
            failures{end+1} = sprintf('Step %d: LEG T_remain increased', k); %#ok<AGROW>
        end
        if any(pgCurr(:) > P_nom(:) + TOL)
            failures{end+1} = sprintf('Step %d: LEG p_grid exceeds P_nom', k); %#ok<AGROW>
        end
        % rho is sticky EXCEPT when the LEG simultaneously reaches full
        % reconnection (p_grid >= P_nom) this step -- LEG_UpdateState.m
        % intentionally resets rho=0 there since "currently relying on
        % cold-start" no longer means anything once fully on-grid. Only a
        % reversion NOT accompanied by completion is a real violation.
        reverted = rhoPrev(:) == 1 & rhoCurr(:) == 0 & pgCurr(:) < P_nom(:) - TOL;
        if any(reverted)
            failures{end+1} = sprintf('Step %d: LEG rho reverted 1->0 for ID(s) %s (not fully reconnected)', ...
                k, mat2str(find(reverted)')); %#ok<AGROW>
        end
    end
end

%% ---- 5. Bus voltage bounds -- SKIPPED ----
fprintf('  [PhysicsAsserts] SKIPPED: step-level bus voltage is not stored in Grid.\n');

ok = isempty(failures);

end
