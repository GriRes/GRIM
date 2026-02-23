% GRIM(TM) — Generic Restoration Intelligent Milestone v3.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function GenData = GRMs_GetData_Generator(GeneratorFileName)
fid = fopen(GeneratorFileName);
Data = textscan(fid, '%d%s%d%f%d%f%f%f%f%f%f%d%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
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
GenData.IsOn.Step_0      = zeros(size(Data{1}));
GenData.P_Out.Step_0     = zeros(size(Data{1}));
GenData.StartTime        = zeros(size(Data{1}));
