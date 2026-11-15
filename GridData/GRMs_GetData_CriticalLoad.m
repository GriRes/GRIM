% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function CriData = GRMs_GetData_CriticalLoad(CriLoadFileName)
fid = fopen(CriLoadFileName);
Data = textscan(fid, '%d%s%d%f%f%d%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
fclose(fid);
CriData.ID       = Data{1};
CriData.Name     = Data{2};
CriData.BusID    = Data{3};
CriData.P        = Data{4};
CriData.Q        = Data{5};
CriData.Priority = Data{6};
CriData.IsOn.Step_0 = zeros(size(Data{1}));
