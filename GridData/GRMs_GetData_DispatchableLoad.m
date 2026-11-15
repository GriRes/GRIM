% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function DisData = GRMs_GetData_DispatchableLoad(DisLoadFileName)
fid = fopen(DisLoadFileName);
Data = textscan(fid, '%d%s%d%f%f%f%f%f%f%f%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
fclose(fid);
DisData.ID     = Data{1};
DisData.Name   = Data{2};
DisData.BusID  = Data{3};
DisData.P      = Data{4};
DisData.Pmin   = Data{5};
DisData.Pmax   = Data{6};
DisData.Q      = Data{7};
DisData.Qmin   = Data{8};
DisData.Qmax   = Data{9};
DisData.Blocks = Data{10};
DisData.P_Out.Step_0 = zeros(size(Data{1}));
DisData.Q_Out.Step_0 = zeros(size(Data{1}));
DisData.IsOn.Step_0  = zeros(size(Data{1}));
