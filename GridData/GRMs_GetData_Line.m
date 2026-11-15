% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function LineData = GRMs_GetData_Line(LineFileName)
fid = fopen(LineFileName);
Data = textscan(fid, '%d%s%d%d%d%f%f%f%f%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
fclose(fid);
LineData.OriginalID          = Data{1};
LineData.OriginalName        = Data{2};
LineData.OriginalUseableFlag = Data{3};
LineData.OriginalI           = Data{4};
LineData.OriginalJ           = Data{5};
LineData.OriginalR           = Data{6};
LineData.OriginalX           = Data{7};
LineData.OriginalB           = Data{8};
LineData.OriginalTime        = Data{9};
