% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function cfg = GRIM_Config()
%GRIM_Config  Return the default GRIM configuration struct
%
%   cfg = GRIM_Config()
%
%   All fields have safe defaults that reproduce the original v3b2/b3
%   behavior.  Override individual fields after calling this function
%   or pass a partial struct to GRIM_Run as configOverride.

%% ---- A. Time ----
cfg.TimeStep          = 10;       % Planning time step (min)
cfg.MinOperationTime  = 1;        % Minimum time per operation (min)
                                  %   Each step lasts at least this long,
                                  %   representing the crew's minimum action time

%% ---- B. Search / backtracking ----
cfg.InitDepth         = 1;        % Starting BD search depth
cfg.MaxSteps          = 200;      % Safety limit: max restoration steps
cfg.MaxBacktrack      = 2;        % Max backtrack layers

%% ---- C. OPF electrical ----
% Bus voltage limits
cfg.Vmax              = 1.10;     % Global default bus voltage upper limit (pu)
cfg.Vmin              = 0.90;     % Global default bus voltage lower limit (pu)
cfg.UsePerBusVlimit   = true;     % true = use per-bus Vmax/Vmin from data if available
                                  % false = always use global Vmax/Vmin above

% Generator Q limits
cfg.GenQModel         = 1;        % Default Q-limit model for all generators
                                  %   0 = fixed (read Qmax/Qmin from data)
                                  %   1 = ratio: Qmax = +r_upper*Pmax, Qmin = -r_lower*Pmax
                                  %   2 = circle: capability curve sqrt(S^2 - P^2)
                                  %   3 = linear: Qmax(P) = Qr*(1 - P/Pmax) + Qmp
cfg.GenQPratioUpper   = 0.75;     % Model 1: Qmax = +r_upper * Pmax
cfg.GenQPratioLower   = 0.75;     % Model 1: Qmin = -r_lower * Pmax (independent)

% Model 3 (linear) fallback parameters (used when per-gen data absent)
cfg.LinearQmaxRatio   = 0.75;     % Qmax_rated  = ratio * Pmax  (Q range above Qmp at P=0)
cfg.LinearQminAtPmax  = 0.20;     % Qmin_at_Pmax = ratio * Pmax (Q remaining at P=Pmax)

% Cranking load Q
cfg.CrankQPratio      = 0.75;     % Cranking load reactive power ratio: Q = r * SR

%% ---- D. OPF cost function ----
cfg.DLcostCoeff       = -100;     % Dispatchable load linear cost coefficient
                                  %   Negative = OPF rewards picking up load
cfg.GenCostType       = 'mindev'; % Generator cost: 'mindev' = (P - P0)^2

%% ---- E. Priority ----
cfg.UsePriority       = false;    % false = original logic (CL by P asc, Gen by R/SR desc)
                                  % true  = sort by Priority field first, then original rule
                                  %   CL:  Priority asc, then P asc
                                  %   Gen: Priority asc, then R/SR desc

%% ---- F. Report ----
cfg.ReportMaxBusForInput = 30;    % Show raw input data in report when nBus <= this value
cfg.ReportShowInput   = [];       % [] = auto (use threshold above)
                                  % true = always show; false = never show

%% ---- G. Plot ----
cfg.PlotShowGen       = true;     % Show individual generator curves
cfg.PlotShowCL        = true;     % Show individual CL curves
cfg.PlotShowDL        = true;     % Show individual DL curves
cfg.PlotShowTotalGen  = true;     % Show total generation curve
cfg.PlotShowTotalLoad = true;     % Show total load curve
cfg.PlotMilestone     = 1;        % X-axis endpoint: 1=M1, 2=M2, 3=M3

%% ---- H. Data Generation defaults ----
cfg.LineTimeMin       = 10;       % Default line switching time lower bound (min)
cfg.LineTimeMax       = 15;       % Default line switching time upper bound (min)
cfg.TranTimeMin       = 15;       % Default transformer switching time lower bound (min)
cfg.TranTimeMax       = 25;       % Default transformer switching time upper bound (min)

%% ---- I. Validation mode ----
cfg.ValidateStopOnFail = true;    % true  = abort on first infeasible step
                                  % false = skip failed steps and continue

%% ---- J. Frequency / RoCoF constraint ----
cfg.EnableFreqCheck  = false;     % MASTER SWITCH - default OFF (golden intact)
cfg.RoCoFmax         = 0.5;       % Max RoCoF (Hz/s); NERC-typical planning value
cfg.SysFreq          = 60;        % Nominal frequency (Hz); set 50 for 50-Hz grids
cfg.FreqMargin       = 0.8;       % Safety factor on dP_max
cfg.DefaultInertiaH  = 4.0;       % Fallback H when gen file lacks the column (s)

end
