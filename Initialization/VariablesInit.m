% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


GRMs = struct(...
    'Name',          'GRIM',...
    'FullName',      'Generic Restoration Intelligent Milestone',...
    'Version',       '4.0.0',...
    'Date',          'November 2026',...
    'Update',        'November 2026',...
    'CopyrightInfo', 'Copyright (c) 2017-2026 Francis Yunhe Hou. GPL-3.0-or-later. See LICENSE.',...
    'PaperName',     'Computation of Milestones for Decision Support During System Restoration',...
    'Author',        'Dr. Francis Yunhe Hou',...
    'EmailAddress',  'fyhou@vt.edu, yunhe.hou@gmail.com',...
    'Website',       'https://github.com/GriRes/GRIM',...
    'Profile',       'https://ece.vt.edu/people/profile/francis-hou.html',...
    'Homepage',      'https://francisyhou.github.io'...
    );

%%
% Load grid data from text files
Grid.Area                       = GRMs_GetData_Area(AreaFile);
Grid.Bus                        = GRMs_GetData_Bus(BusFile);
Grid.Load.CriticalLoad          = GRMs_GetData_CriticalLoad(CriticaLoadFile);
Grid.Load.DispatchableLoad      = GRMs_GetData_DispatchableLoad(DispatchableLoadFile);
Grid.Generator                  = GRMs_GetData_Generator(GeneratorFile);
Grid.Line                       = GRMs_GetData_Line(LineFile);
Grid.Transformer                = GRMs_GetData_Transformer(TransformerFile);
Grid.Load.LEG                   = GRMs_GetData_LEG(LEGFile);

Grid.BranchTime                 = [];
Grid.Config                     = GRIM_Config();          % Load default configuration
Grid.Parameters.TimeStep        = Grid.Config.TimeStep;   % Use Config value
Grid.Bus.BusOnTemp              = [];
Grid.Bus.TimeOnTemp             = [];
Grid.Transformer.TranOnTemp     = [];
Grid.Line.LineOnTemp            = [];
Grid.Generator.GenOnTemp        = [];
%%
% Default parameters
Grid.Parameters.Depth           = Grid.Config.InitDepth;  % Use Config value
Grid.Time.Step_0                = 0;     % Initial system time (min)
Grid.Parameters.KLast           = 0;
Grid.Parameters.KPresent        = 0;
%%
% Preprocessing: identify black-start units, build initial state
GRIM_CheckInputs('data', Grid);   % complete, consistent, admissible data
Grid                            = GRMs_Preprocessing(Grid);
