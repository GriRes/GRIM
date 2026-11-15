% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [Qmax, Qmin] = GRIM_GenQLimit(genID, Grid, P_operating)
%GRIM_GenQLimit  Compute generator reactive power limits
%
%   [Qmax, Qmin] = GRIM_GenQLimit(genID, Grid, P_operating)
%
%   Four models selected by Grid.Config.GenQModel:
%
%   Model 0  FIXED
%     Read Qmax/Qmin directly from Grid.Generator.Qmax / Qmin.
%     Fallback to Model 1 if data not present.
%     P_operating ignored.
%
%   Model 1  RATIO (default, asymmetric)
%     Qmax = +GenQPratioUpper * Pmax
%     Qmin = -GenQPratioLower * Pmax
%     Upper and lower ratios are independent (need not be equal).
%     P_operating ignored.
%
%   Model 2  CIRCLE (capability curve)
%     Qmax = +sqrt(Srated^2 - P^2)
%     Qmin = -sqrt(Srated^2 - P^2)
%     Srated from Grid.Generator.Srated, or default = Pmax / 0.85.
%     P-dependent: called every step.
%
%   Model 3  LINEAR (capability curve approximation)
%     Qmax(P) = Qmax_rated * (1 - P/Pmax) + Qmin_at_Pmax
%     Qmin(P) = -(Qmax_rated * (1 - P/Pmax) + Qmin_at_Pmax)
%     At P=0:    Qmax = Qmax_rated + Qmin_at_Pmax  (maximum)
%     At P=Pmax: Qmax = Qmin_at_Pmax               (minimum)
%     Qmax_rated, Qmin_at_Pmax from data or Config ratios * Pmax.
%     P-dependent: called every step.

model = Grid.Config.GenQModel;
Pmax_rated = Grid.Generator.Pmax(genID);

switch model
    case 0  % ---- FIXED: read from data ----
        if isfield(Grid.Generator, 'Qmax') && numel(Grid.Generator.Qmax) >= genID
            Qmax = Grid.Generator.Qmax(genID);
            Qmin = Grid.Generator.Qmin(genID);
        else
            % Fallback to ratio
            Qmax = +Grid.Config.GenQPratioUpper * Pmax_rated;
            Qmin = -Grid.Config.GenQPratioLower * Pmax_rated;
        end

    case 1  % ---- RATIO (asymmetric) ----
        Qmax = +Grid.Config.GenQPratioUpper * Pmax_rated;
        Qmin = -Grid.Config.GenQPratioLower * Pmax_rated;

    case 2  % ---- CIRCLE (capability curve) ----
        if isfield(Grid.Generator, 'Srated') && numel(Grid.Generator.Srated) >= genID
            S = Grid.Generator.Srated(genID);
        else
            S = Pmax_rated / 0.85;   % default: power factor = 0.85
        end
        P = min(abs(P_operating), S);  % clamp to avoid sqrt of negative
        Qmax = +sqrt(max(S^2 - P^2, 0));
        Qmin = -sqrt(max(S^2 - P^2, 0));

    case 3  % ---- LINEAR (capability curve approximation) ----
        %   Qmax(P) = Qmax_rated * (1 - P/Pmax) + Qmin_at_Pmax
        %
        %   Qmax_rated   = Q capability at P=0 above Qmin_at_Pmax
        %   Qmin_at_Pmax = Q capability remaining at P=Pmax
        %
        %   Per-gen data: Grid.Generator.Qmax_rated, Grid.Generator.Qmin_at_Pmax
        %   Fallback:     Config ratios * Pmax

        if isfield(Grid.Generator, 'Qmax_rated') && numel(Grid.Generator.Qmax_rated) >= genID
            Qr  = Grid.Generator.Qmax_rated(genID);
            Qmp = Grid.Generator.Qmin_at_Pmax(genID);
        else
            % Fallback: use Config ratios
            Qr  = Grid.Config.LinearQmaxRatio  * Pmax_rated;   % e.g. 0.75 * Pmax
            Qmp = Grid.Config.LinearQminAtPmax  * Pmax_rated;   % e.g. 0.20 * Pmax
        end

        P_norm = min(abs(P_operating) / max(Pmax_rated, 1e-10), 1.0);
        Qmax =  (Qr * (1 - P_norm) + Qmp);
        Qmin = -(Qr * (1 - P_norm) + Qmp);

    otherwise
        % Default to ratio
        Qmax = +Grid.Config.GenQPratioUpper * Pmax_rated;
        Qmin = -Grid.Config.GenQPratioLower * Pmax_rated;
end

%% Safety floor: never let Q range collapse to zero
Qfloor = 0.05 * Pmax_rated;
if Qmax < Qfloor;  Qmax = Qfloor;  end
if Qmin > -Qfloor; Qmin = -Qfloor; end

% Ensure Qmax >= Qmin
if Qmax < Qmin
    mid = (Qmax + Qmin) / 2;
    Qmax = mid + Qfloor;
    Qmin = mid - Qfloor;
end

end
