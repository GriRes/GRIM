% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function TranData = GRMs_GetData_Transformer(TransformerFileName)
fid = fopen(TransformerFileName);
Data = textscan(fid, '%d%s%d%d%d%f%f%f%f%*[^\n]', 'delimiter', ',', 'CommentStyle', '%');
fclose(fid);
TranData.OriginalID          = Data{1};
TranData.OriginalName        = Data{2};
TranData.OriginalUseableFlag = Data{3};
TranData.OriginalI           = Data{4};
TranData.OriginalJ           = Data{5};
TranData.OriginalR           = Data{6};
TranData.OriginalX           = Data{7};
TranData.OriginalK           = Data{8};
TranData.OriginalTime        = Data{9};
