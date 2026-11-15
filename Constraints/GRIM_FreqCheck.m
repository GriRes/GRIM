% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [pass, dP_allowed, info] = GRIM_FreqCheck(genH, genS, genOnline, dP_step, cfg)
% GRIM_FreqCheck  RoCoF-based load-pickup limit check
%
%   Pure function: does not read Grid, has no side effects, prints nothing.
%
%   Model (aggregated swing equation, initial slope, governor not yet
%   acting):
%     RoCoF      = SysFreq * dP_step / (2 * sum(H_i * S_i))     [Hz/s]
%     dP_max     = 2 * RoCoFmax * sum(H_i * S_i) / SysFreq       [pu]
%     dP_allowed = FreqMargin * dP_max                           [pu]
%
%   Inputs:
%     genH      [nGen x 1]  inertia constants (s)
%     genS      [nGen x 1]  generator ratings (pu, system base)
%     genOnline [nGen x 1]  logical: contributes inertia this step
%     dP_step   scalar      load increment to be picked up (pu)
%     cfg       struct      fields: RoCoFmax, SysFreq, FreqMargin
%
%   Outputs:
%     pass       logical    dP_step <= dP_allowed
%     dP_allowed scalar     max permissible increment (pu)
%     info       struct     .H_sys_kinetic = sum(H_i*S_i) over online gens
%                            .RoCoF_at_dP   = implied RoCoF if dP_step is taken
%
%   Zero online inertia is handled without dividing by zero: dP_allowed = 0
%   and pass = (dP_step <= 0).

TOL = 1e-9;

genH      = genH(:);
genS      = genS(:);
genOnline = logical(genOnline(:));

H_sys_kinetic = sum(genH(genOnline) .* genS(genOnline));

if H_sys_kinetic <= 0
    dP_allowed = 0;
    pass = (dP_step <= TOL);
    if dP_step > 0
        RoCoF_at_dP = Inf;
    else
        RoCoF_at_dP = 0;
    end
else
    dP_max      = 2 * cfg.RoCoFmax * H_sys_kinetic / cfg.SysFreq;
    dP_allowed  = cfg.FreqMargin * dP_max;
    pass        = (dP_step <= dP_allowed + TOL);
    RoCoF_at_dP = cfg.SysFreq * dP_step / (2 * H_sys_kinetic);
end

info.H_sys_kinetic = H_sys_kinetic;
info.RoCoF_at_dP   = RoCoF_at_dP;

end
