% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.


function ok = GRIM_TestFreqCheck()
% GRIM_TestFreqCheck  Unit tests for GRIM_FreqCheck (RoCoF load-pickup check)
%
%   GRIM_TestFreqCheck()  — runs all assertions, prints PASS/FAIL per
%       assertion, returns true iff all pass.
%
%   Coverage: single-machine hand calc, two-machine weighted inertia,
%   all-offline (zero-inertia, no divide-by-zero), dP_step == 0,
%   FreqMargin taking effect, RoCoF_at_dP round-trip consistency.

TOL = 1e-9;
nPass = 0; nFail = 0;

fprintf('\n================ GRIM_TestFreqCheck ================\n');

%% ---- Test 1: single machine, hand-calculated ----
cfg = struct('RoCoFmax', 1.0, 'SysFreq', 60, 'FreqMargin', 1.0);
[pass1, dP_allowed1, info1] = GRIM_FreqCheck(4.0, 1.0, true, 0.10, cfg);
expH1      = 4.0;
expAllowed1 = 2 * cfg.RoCoFmax * expH1 / cfg.SysFreq * cfg.FreqMargin;  % 0.13333...

[nPass, nFail] = local_check('T1 single-gen: H_sys_kinetic', ...
    info1.H_sys_kinetic, expH1, TOL, nPass, nFail);
[nPass, nFail] = local_check('T1 single-gen: dP_allowed', ...
    dP_allowed1, expAllowed1, TOL, nPass, nFail);
[nPass, nFail] = local_check('T1 single-gen: pass flag', ...
    double(pass1), 1, TOL, nPass, nFail);

%% ---- Test 2: two machines, weighted inertia ----
cfg2 = struct('RoCoFmax', 0.5, 'SysFreq', 60, 'FreqMargin', 0.8);
[pass2, dP_allowed2, info2] = GRIM_FreqCheck([4.0;2.0], [1.0;0.5], [true;true], 0.05, cfg2);
expH2       = 4.0*1.0 + 2.0*0.5;   % 5.0
expAllowed2 = 2 * cfg2.RoCoFmax * expH2 / cfg2.SysFreq * cfg2.FreqMargin;

[nPass, nFail] = local_check('T2 two-gen weighted: H_sys_kinetic', ...
    info2.H_sys_kinetic, expH2, TOL, nPass, nFail);
[nPass, nFail] = local_check('T2 two-gen weighted: dP_allowed', ...
    dP_allowed2, expAllowed2, TOL, nPass, nFail);
[nPass, nFail] = local_check('T2 two-gen weighted: pass flag', ...
    double(pass2), 1, TOL, nPass, nFail);

%% ---- Test 3: all offline (zero inertia, must not divide by zero) ----
[pass3a, dP_allowed3a, info3a] = GRIM_FreqCheck([4;3], [1;1], [false;false], 0, cfg);
[nPass, nFail] = local_check('T3a all-offline dP=0: H_sys_kinetic', ...
    info3a.H_sys_kinetic, 0, TOL, nPass, nFail);
[nPass, nFail] = local_check('T3a all-offline dP=0: dP_allowed', ...
    dP_allowed3a, 0, TOL, nPass, nFail);
[nPass, nFail] = local_check('T3a all-offline dP=0: pass flag', ...
    double(pass3a), 1, TOL, nPass, nFail);

[pass3b, dP_allowed3b, info3b] = GRIM_FreqCheck([4;3], [1;1], [false;false], 0.01, cfg);
[nPass, nFail] = local_check('T3b all-offline dP>0: pass flag', ...
    double(pass3b), 0, TOL, nPass, nFail);
[nPass, nFail] = local_check('T3b all-offline dP>0: dP_allowed', ...
    dP_allowed3b, 0, TOL, nPass, nFail);
if isinf(info3b.RoCoF_at_dP)
    nPass = nPass + 1;
    fprintf('  [PASS] T3b all-offline dP>0: RoCoF_at_dP is Inf\n');
else
    nFail = nFail + 1;
    fprintf(2, '  [FAIL] T3b all-offline dP>0: RoCoF_at_dP is Inf  (got %.6g)\n', ...
        info3b.RoCoF_at_dP);
end

%% ---- Test 4: dP_step == 0 with online generation ----
[pass4, ~, info4] = GRIM_FreqCheck(4.0, 1.0, true, 0, cfg);
[nPass, nFail] = local_check('T4 dP=0: RoCoF_at_dP', ...
    info4.RoCoF_at_dP, 0, TOL, nPass, nFail);
[nPass, nFail] = local_check('T4 dP=0: pass flag', ...
    double(pass4), 1, TOL, nPass, nFail);

%% ---- Test 5: FreqMargin takes effect ----
% Same dP_step, same generators; only FreqMargin differs.  dP_step sits
% between margin*dP_max at 0.5 (0.06667) and at 1.0 (0.13333).
dP_mid  = 0.10;
cfgFull = struct('RoCoFmax', 1.0, 'SysFreq', 60, 'FreqMargin', 1.0);
cfgHalf = struct('RoCoFmax', 1.0, 'SysFreq', 60, 'FreqMargin', 0.5);
[passFull, ~, ~] = GRIM_FreqCheck(4.0, 1.0, true, dP_mid, cfgFull);
[passHalf, ~, ~] = GRIM_FreqCheck(4.0, 1.0, true, dP_mid, cfgHalf);

[nPass, nFail] = local_check('T5 margin=1.0: passes', ...
    double(passFull), 1, TOL, nPass, nFail);
[nPass, nFail] = local_check('T5 margin=0.5: blocks', ...
    double(passHalf), 0, TOL, nPass, nFail);

%% ---- Test 6: RoCoF_at_dP round-trip consistency ----
% Feeding dP_step = dP_allowed back in must reproduce FreqMargin*RoCoFmax,
% since dP_allowed = FreqMargin * dP_max and RoCoF(dP_max) == RoCoFmax.
[~, dP_allowed6, ~] = GRIM_FreqCheck([4.0;2.0], [1.0;0.5], [true;true], 0, cfg2);
[~, ~, info6]        = GRIM_FreqCheck([4.0;2.0], [1.0;0.5], [true;true], dP_allowed6, cfg2);
expRoCoF6 = cfg2.FreqMargin * cfg2.RoCoFmax;

[nPass, nFail] = local_check('T6 round-trip: RoCoF_at_dP(dP_allowed) == FreqMargin*RoCoFmax', ...
    info6.RoCoF_at_dP, expRoCoF6, TOL, nPass, nFail);

%% ---- Summary ----
fprintf('======================================================\n');
fprintf('  %d passed, %d failed (tolerance %.0e)\n', nPass, nFail, TOL);
ok = (nFail == 0);

end

%% ================= helpers =================
function [nPass, nFail] = local_check(label, actual, expected, tol, nPass, nFail)
if abs(actual - expected) <= tol
    nPass = nPass + 1;
    fprintf('  [PASS] %s\n', label);
else
    nFail = nFail + 1;
    fprintf(2, '  [FAIL] %s  expected=%.6g got=%.6g\n', label, expected, actual);
end
end
