% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function [vector] = load_qmtl_cvector(filename);

% k = textread(filename);
k = textread(filename,'', 'delimiter', '(  , ) ', 'emptyvalue', 0);
% [a,e ,b,f, c] = textread(filename, '%u %s %f %s %f',5);
nrow =  k(1,1);

[nnz_real, tmp] =  size(k);
nnz_real = nnz_real -1;

vector = sparse(nrow, 1);

for(i=1:nnz_real)
    vector( k(i+1, 1), 1 ) = k(i+1, 2)+j*k(i+1, 3);
    
end


