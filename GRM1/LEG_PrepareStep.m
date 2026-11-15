% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later


function legStep = LEG_PrepareStep(Grid, legID)
% LEG_PrepareStep  Compute the load increment for this LEG reconnection step
%
%   Returns a struct with the increment to add in OPF.
%   Hot-switch: normal ramp at R_max.
%   Cold-start (rho=1): RoCoF-limited smaller step.

dt = Grid.Parameters.TimeStep;  % minutes
p_grid_now = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', Grid.step - 1);
rho_now    = GetStepValue(Grid, 'Grid.Load.LEG.rho', Grid.step - 1);

P_nom     = Grid.Load.LEG.P_nom(legID);
R_max     = Grid.Load.LEG.R_max(legID);
current   = p_grid_now(legID);
remaining = P_nom - current;

if rho_now(legID) == 0
    % Hot-switch: normal ramp
    delta_p = min(R_max * dt, remaining);
else
    % Cold-start: RoCoF-limited step
    genOn  = GetStepValue(Grid, 'Grid.Generator.IsOn', Grid.step - 1);
    genCap = Grid.Generator.Capacity;
    S_sys  = sum(genCap(genOn > 0));  % total online capacity (pu), for diagnostics

    if Grid.Config.EnableFreqCheck
        % Per-generator inertia via the shared RoCoF constraint
        % (GRIM_FreqCheck). dP_step is irrelevant to dP_max here,
        % so pass 'remaining' and discard pass/RoCoF_at_dP.
        [~, dP_max, ~] = GRIM_FreqCheck(Grid.Generator.H, genCap, ...
            genOn(:) > 0, remaining, Grid.Config);
    else
        % Pre-4.1 original hard-coded model (unchanged -- keeps golden intact
        % when EnableFreqCheck is off).
        genH      = 4.0;    % default inertia constant (s)
        f0        = 60;     % Hz
        RoCoF_max = 1.0;    % Hz/s
        H_sys     = genH;
        dP_max    = RoCoF_max * 2 * H_sys * S_sys / f0;
    end

    delta_p = min([dP_max, R_max * dt, remaining]);

    fprintf('  [LEG] Cold-start: S_sys=%.3f, RoCoF limit -> dP_max=%.4f, delta_p=%.4f\n', ...
        S_sys, dP_max, delta_p);
end

legStep.legID   = double(legID);
legStep.bus     = double(Grid.Load.LEG.BusID(legID));
legStep.delta_p = delta_p;
legStep.delta_q = delta_p * (Grid.Load.LEG.Q_nom(legID) / max(P_nom, 1e-6));
legStep.is_cold = rho_now(legID);

end
