% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function AreaData = GRMs_GetData_Area(AreaFileName)
fid = fopen(AreaFileName);
Data = textscan(fid, '%d%s%d%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
fclose(fid);
AreaData.ID    = Data{1};
AreaData.Name  = Data{2};
AreaData.Buses = Data{3};
