% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


grimRoot = fileparts(mfilename('fullpath'));
addpath(fullfile(grimRoot, 'OPF'));
addpath(fullfile(grimRoot, 'Initialization'));
addpath(fullfile(grimRoot, 'StepValue'));
addpath(fullfile(grimRoot, 'GridData'));
addpath(fullfile(grimRoot, 'GRM1'));
addpath(fullfile(grimRoot, 'Monitoring'));
addpath(fullfile(grimRoot, 'Config'));
addpath(fullfile(grimRoot, 'Constraints'));
%%
% Add MATPOWER to path (must be installed separately)
if ~exist('runopf','file')
    mp_candidates = {'matpower7.1', 'matpower', '../matpower7.1', '../matpower'};
    mp_found = false;
    for k = 1:length(mp_candidates)
        mp_dir = fullfile(grimRoot, mp_candidates{k});
        if exist(mp_dir, 'dir')
            addpath(genpath(mp_dir));
            mp_found = true;
            fprintf('[GRIM] Added MATPOWER from: %s\n', mp_dir);
            break;
        end
    end
    if ~mp_found
        warning('MATPOWER not found on path. Please install MATPOWER and add it to the MATLAB path.');
    end
end
%%
% Add all case data directories under GridData/
P = dir(fullfile(grimRoot, 'GridData'));
for i = 1:length(P)
    if P(i).isdir && ~strcmp(P(i).name, '.') && ~strcmp(P(i).name, '..')
        addpath(fullfile(grimRoot, 'GridData', P(i).name));
    end
end
