% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function GenData = GRMs_GetData_Generator(GeneratorFileName)
% GRMs_GetData_Generator  Load generator data, including optional inertia
%   constant H (column 13, seconds). H is backward compatible: files
%   without the column, or with an invalid value for a given unit, fall
%   back to a default H per GRIM_TestFreqCheck.
%   DEFAULT_H below must be kept in sync with GRIM_Config.m's
%   cfg.DefaultInertiaH (Section J) -- this loader runs before Grid.Config
%   is assembled, so it cannot read the live config value.

DEFAULT_H = 4.0;

nCols = local_CountDataColumns(GeneratorFileName);

fid = fopen(GeneratorFileName);
if nCols >= 13
    Data = textscan(fid, '%d%s%d%f%d%f%f%f%f%f%f%d%f%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
else
    Data = textscan(fid, '%d%s%d%f%d%f%f%f%f%f%f%d%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
end
fclose(fid);
GenData.ID               = Data{1};
GenData.Name             = Data{2};
GenData.BusID            = Data{3};
GenData.Capacity         = Data{4};
GenData.BlackStartFlag   = Data{5};
GenData.RampingRate      = Data{6};
GenData.StartRequirement = Data{7};
GenData.TimeToCrank      = Data{8};
GenData.Pmin             = Data{9};
GenData.Pmax             = Data{10};
GenData.MinOutputRate    = Data{11};
GenData.Priority         = Data{12};

if nCols >= 13
    H = Data{13};
    badIdx = isnan(H) | H <= 0;
    if any(badIdx)
        badIDs = GenData.ID(badIdx);
        for bi = 1:length(badIDs)
            warning('GRIM:GenDataH', 'gen %d: invalid H value, using default H=%.1f s', ...
                badIDs(bi), DEFAULT_H);
        end
        H(badIdx) = DEFAULT_H;
    end
    GenData.H = H;
else
    warning('GRIM:GenDataH', 'gen file has no H column, using default H=%.1f s', DEFAULT_H);
    GenData.H = DEFAULT_H * ones(size(Data{1}));
end

GenData.IsOn.Step_0      = zeros(size(Data{1}));
GenData.P_Out.Step_0     = zeros(size(Data{1}));
GenData.StartTime        = zeros(size(Data{1}));

end

function nCols = local_CountDataColumns(fname)
% Count comma-delimited fields on the first non-comment, non-blank line,
% to decide the textscan format up front (avoids textscan bleeding a
% short row into the next line when the optional H column is absent).
fid = fopen(fname);
nCols = 0;
while true
    ln = fgetl(fid);
    if ~ischar(ln); break; end
    lnTrim = strtrim(ln);
    if isempty(lnTrim) || lnTrim(1) == '%'; continue; end
    nCols = numel(strsplit(ln, ','));
    break;
end
fclose(fid);
end
