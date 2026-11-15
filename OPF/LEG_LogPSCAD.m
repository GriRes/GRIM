% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later


function Grid = LEG_LogPSCAD(Grid)
% LEG_LogPSCAD  Log Thevenin equivalent parameters at LEG buses
%
%   Computes short-circuit capacity at each LEG bus using the current
%   network admittance matrix, and appends one row to PSCAD_log.csv.

step  = Grid.step;
nLEG  = length(Grid.Load.LEG.ID);
t_now = GetStepValue(Grid, 'Grid.Time', step);

% Build admittance matrix from current online branches
busIDs   = double(Grid.Bus.ID);
nBus     = length(busIDs);
lineOn   = GetStepValue(Grid, 'Grid.Line.IsOn', step);
tranOn   = GetStepValue(Grid, 'Grid.Transformer.IsOn', step);

Y = zeros(nBus, nBus);

% Lines
for li = 1:length(Grid.Line.ID)
    if lineOn(li) == 0; continue; end
    bi = find(busIDs == double(Grid.Line.I(li)));
    bj = find(busIDs == double(Grid.Line.J(li)));
    if isempty(bi) || isempty(bj); continue; end
    y_line = 1 / complex(Grid.Line.R(li), Grid.Line.X(li));
    Y(bi, bj) = Y(bi, bj) - y_line;
    Y(bj, bi) = Y(bj, bi) - y_line;
    Y(bi, bi) = Y(bi, bi) + y_line;
    Y(bj, bj) = Y(bj, bj) + y_line;
end

% Transformers
for ti = 1:length(Grid.Transformer.ID)
    if tranOn(ti) == 0; continue; end
    bi = find(busIDs == double(Grid.Transformer.I(ti)));
    bj = find(busIDs == double(Grid.Transformer.J(ti)));
    if isempty(bi) || isempty(bj); continue; end
    y_tran = 1 / complex(Grid.Transformer.R(ti), Grid.Transformer.X(ti));
    Y(bi, bj) = Y(bi, bj) - y_tran;
    Y(bj, bi) = Y(bj, bi) - y_tran;
    Y(bi, bi) = Y(bi, bi) + y_tran;
    Y(bj, bj) = Y(bj, bj) + y_tran;
end

% Generator subtransient impedance on diagonal
genOn = GetStepValue(Grid, 'Grid.Generator.IsOn', step);
for gi = 1:length(Grid.Generator.ID)
    if genOn(gi) == 0; continue; end
    gbus = find(busIDs == double(Grid.Generator.BusID(gi)));
    if isempty(gbus); continue; end
    Xd = 0.25;  % default Xd' approximation (pu on system base)
    y_gen = 1 / complex(0, Xd);
    Y(gbus, gbus) = Y(gbus, gbus) + y_gen;
end

% Compute Zth via Z = inv(Y)
if nBus <= 300
    Z = inv(Y + 1e-10 * eye(nBus));
else
    Z = full(sparse(Y + 1e-10 * speye(nBus)) \ eye(nBus));
end

% Write CSV
grimRoot = fileparts(which('GRIM_Run'));
logFile  = fullfile(grimRoot, 'Monitoring', 'PSCAD_log.csv');

% Header on first step
if step == 1 || ~exist(logFile, 'file')
    fid = fopen(logFile, 'w');
    hdr = 'Step,Time_min';
    for li = 1:nLEG
        hdr = [hdr, sprintf(',LEG%d_Ssc_pu,LEG%d_Rth_pu,LEG%d_Xth_pu,LEG%d_T_remain_min,LEG%d_rho,LEG%d_p_grid_pu,LEG%d_U', ...
            li, li, li, li, li, li, li)]; %#ok<AGROW>
    end
    fprintf(fid, '%s\n', hdr);
    fclose(fid);
end

% Data row
fid = fopen(logFile, 'a');
row = sprintf('%d,%.2f', step, t_now);

leg_Tremain = GetStepValue(Grid, 'Grid.Load.LEG.T_remain', step);
leg_rho     = GetStepValue(Grid, 'Grid.Load.LEG.rho', step);
leg_pgrid   = GetStepValue(Grid, 'Grid.Load.LEG.p_grid', step);
leg_U       = GetStepValue(Grid, 'Grid.Load.LEG.U', step);

for li = 1:nLEG
    legBusIdx = find(busIDs == double(Grid.Load.LEG.BusID(li)));
    if ~isempty(legBusIdx) && legBusIdx <= nBus
        Zth = Z(legBusIdx, legBusIdx);
        Ssc = 1 / abs(Zth);
        Rth = real(Zth);
        Xth = imag(Zth);
    else
        Ssc = 0; Rth = 0; Xth = 0;
    end
    row = [row, sprintf(',%.4f,%.6f,%.6f,%.2f,%d,%.4f,%.6f', ...
        Ssc, Rth, Xth, leg_Tremain(li), leg_rho(li), leg_pgrid(li), leg_U(li))]; %#ok<AGROW>
end
fprintf(fid, '%s\n', row);
fclose(fid);

end
