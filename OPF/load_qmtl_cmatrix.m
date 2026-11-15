% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [matrix] = load_qmtl_cmatrix(filename);

k = textread(filename);

row = k(1,1);
col = k(1,2);
nnz = k(1,3);

[nnz_real, tmp] =  size(k);
nnz_real = nnz_real -1;

ii = k(2:nnz_real+1, 1);
jj = k(2:nnz_real+1, 2);
xx = k(2:nnz_real+1, 3);
yy = k(2:nnz_real+1, 4);

matrix = sparse(ii, jj, xx+j*yy, row, col);
