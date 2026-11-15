% GRIM(TM) — Generic Restoration Intelligent Milestone Version 4.0.0
% A tool of the GriRes(TM) Suite (Grid Resilience Suite)
%
% Copyright (c) 2017-2026 Francis Yunhe Hou
% SPDX-License-Identifier: GPL-3.0-or-later
%
% This is free software under the GPL-3.0. A commercial license
% is also available. See LICENSE and NOTICE for details.
%
% AI-ASSISTED DEVELOPMENT NOTICE:
% Portions of this software were developed with the assistance of
% AI-based programming tools. All AI-generated code has been reviewed,
% tested, and validated by the author.


function results = GRIM_TestRobustness(groups)
% GRIM_TestRobustness  Full-function sweep and robustness tests for GRIM
%
%   results = GRIM_TestRobustness()           runs every group
%   results = GRIM_TestRobustness({'F','C'})  runs the listed groups only
%
%   Groups:
%     F  Function sweep: every bundled system with the backtrack solver,
%        the greedy solver, and backtrack with the RoCoF check enabled.
%     C  Configuration variants (reactive-power models, time step,
%        priority and voltage-limit switches, 50 Hz) and repeatability.
%     M  Validation mode and Partial-Blackout mode.
%     I  Invalid arguments and invalid configuration values.
%     D  Faulty or unusual data files (on a temporary copy of Grid7).
%     L  Faulty or unusual AIDC (LEG) data (on a temporary copy of Grid7DC).
%
%   Each case states what is expected of it:
%     run     the call must finish without an error and must pass
%             GRIM_PhysicsAsserts.
%     same    as "run", and the result must equal the unmodified system.
%     reject  the input is wrong. Acceptable outcomes are an error raised
%             by GRIM itself, or a run that ends without restoring the
%             system. Two outcomes are reported as findings: an internal
%             MATLAB error (index, field or type error), marked UNGUARDED,
%             and a run that completes as if the input were valid,
%             marked SILENT.
%
%   The report is appended case by case to
%   Monitoring/robustness_report.md, so a case that never returns is
%   identified by the last line written.
%
%   No tracked file is modified: data faults are injected into temporary
%   systems GridData/ZZRobust and GridData/ZZRobustDC, removed at the end.

if nargin < 1 || isempty(groups), groups = {'F','C','M','I','D','L'}; end
if ischar(groups), groups = {groups}; end

grimRoot = fileparts(which('GRIM_Run'));
if isempty(grimRoot), grimRoot = fileparts(mfilename('fullpath')); end
owd = pwd; cd(grimRoot);
restoreDir = onCleanup(@() cd(owd)); %#ok<NASGU>
local_pathadd();
monDir  = fullfile(grimRoot, 'Monitoring');
dataDir = fullfile(grimRoot, 'GridData');
if ~exist(monDir, 'dir'), mkdir(monDir); end
repFile = fullfile(monDir, 'robustness_report.md');
fid = fopen(repFile, 'w');
fprintf(fid, '# GRIM robustness report\n\nDate: %s\n\n', datestr(now)); %#ok<TNOW1,DATST>
fprintf(fid, '| Case | Expect | Verdict | Outcome | Steps | T (min) | Units on | physOK | Detail |\n');
fprintf(fid, '|---|---|---|---|---|---|---|---|---|\n');
fclose(fid);

tmpA = 'ZZRobust'; tmpB = 'ZZRobustDC';
cleanTmp = onCleanup(@() local_rmtmp(dataDir, {tmpA, tmpB})); %#ok<NASGU>
results = struct('id',{},'expect',{},'verdict',{},'outcome',{}, ...
    'nSteps',{},'T',{},'gensOn',{},'physOK',{},'detail',{});

    function add(id, expect, sysName, solver, cfg, baseline)
        if nargin < 6, baseline = []; end
        r = local_run(id, expect, sysName, solver, cfg, monDir, baseline);
        results(end+1) = r;
        f = fopen(repFile, 'a');
        fprintf(f, '| %s | %s | %s | %s | %d | %.4f | %s | %d | %s |\n', ...
            r.id, r.expect, r.verdict, r.outcome, r.nSteps, r.T, r.gensOn, ...
            r.physOK, strrep(r.detail, '|', '/'));
        fclose(f);
        fprintf('  [%s] %-7s %-10s %s\n', r.id, r.expect, r.verdict, r.detail);
    end

%% ---------------- F: function sweep ----------------
if any(strcmp(groups, 'F'))
    d = dir(dataDir); systems = {};
    for k = 1:numel(d)
        nm = d(k).name;
        if d(k).isdir && nm(1) ~= '.' && ~strncmp(nm, 'ZZRobust', 8) && ...
                exist(fullfile(dataDir, nm, [nm '_gen.txt']), 'file')
            systems{end+1} = nm; %#ok<AGROW>
        end
    end
    for k = 1:numel(systems)
        s = systems{k};
        add(['F-' s '-bt'],   'run', s, 'backtrack', struct());
        add(['F-' s '-gr'],   'run', s, 'greedy',    struct());
        add(['F-' s '-freq'], 'run', s, 'backtrack', struct('EnableFreqCheck', true));
    end
end

%% ---------------- C: configuration variants ----------------
if any(strcmp(groups, 'C'))
    for sc = {'Grid12', 'IEEE30', 'IEEE30DC'}
        s = sc{1};
        for qm = 0:3
            add(sprintf('C-%s-Q%d', s, qm), 'run', s, 'backtrack', struct('GenQModel', qm));
        end
        add(['C-' s '-nopri'],  'run', s, 'backtrack', struct('UsePriority', false));
        add(['C-' s '-busV'],   'run', s, 'backtrack', struct('UsePerBusVlimit', true));
        add(['C-' s '-dt5'],    'run', s, 'backtrack', struct('TimeStep', 5));
        add(['C-' s '-dt20'],   'run', s, 'backtrack', struct('TimeStep', 20));
        add(['C-' s '-bt0'],    'run', s, 'backtrack', struct('MaxBacktrack', 0));
        add(['C-' s '-50Hz'],   'run', s, 'backtrack', struct('EnableFreqCheck', true, 'SysFreq', 50));
        add(['C-' s '-tightV'], 'run', s, 'backtrack', struct('Vmin', 0.95, 'Vmax', 1.05));
    end
    for sc = {'Grid39', 'IEEE30DC'}
        s = sc{1};
        b = local_run(['C-' s '-base'], 'run', s, 'backtrack', struct(), monDir, []);
        add(['C-' s '-repeat'], 'same', s, 'backtrack', struct(), b);
    end
end

%% ---------------- M: validation and partial blackout ----------------
if any(strcmp(groups, 'M'))
    seq = struct('type', {'gen','gen','cl'}, 'id', {2, 3, 1});
    add('M-val-ok',   'run', 'Grid7', 'validate', struct('UserSequence', seq, 'StopOnFail', false));
    add('M-val-stop', 'run', 'Grid7', 'validate', struct('UserSequence', seq, 'StopOnFail', true));
    seqAll = struct('type', {'gen','gen','gen','cl','cl'}, 'id', {2, 3, 4, 1, 2});
    add('M-val-full', 'run', 'Grid7', 'validate', struct('UserSequence', seqAll, 'StopOnFail', false));
    pb = struct('Enable', true, 'InitOnBuses', [1 2], 'InitOnLines', 1, 'InitOnTrans', []);
    add('M-pb-ok',     'run', 'Grid7', 'backtrack', struct('PartialBlackout', pb));
    add('M-pb-greedy', 'run', 'Grid7', 'greedy',    struct('PartialBlackout', pb));
    add('M-pb-freq',   'run', 'Grid7', 'backtrack', struct('PartialBlackout', pb, 'EnableFreqCheck', true));
    pb1 = struct('Enable', true, 'InitOnBuses', 1, 'InitOnLines', [], 'InitOnTrans', []);
    add('I-pb-noload', 'reject', 'Grid7', 'backtrack', struct('PartialBlackout', pb1));
    add('M-pb-leg',    'run', 'Grid7DC', 'backtrack', struct('PartialBlackout', pb));
end

%% ---------------- I: invalid arguments and configuration ----------------
if any(strcmp(groups, 'I'))
    add('I-system',     'reject', 'NoSuchSystem', 'backtrack', struct());
    add('I-solver',     'reject', 'Grid7', 'nosuchsolver', struct());
    add('I-VminNaN',    'reject', 'Grid7', 'backtrack', struct('Vmin', NaN));
    add('I-VminGtVmax', 'reject', 'Grid7', 'backtrack', struct('Vmin', 1.20, 'Vmax', 1.10));
    add('I-dt0',        'reject', 'Grid7', 'backtrack', struct('TimeStep', 0));
    add('I-dtNeg',      'reject', 'Grid7', 'backtrack', struct('TimeStep', -5));
    add('I-MaxSteps0',  'reject', 'Grid7', 'backtrack', struct('MaxSteps', 0));
    add('I-QModel7',    'reject', 'Grid7', 'backtrack', struct('GenQModel', 7));
    add('I-RoCoF0',     'reject', 'Grid7', 'backtrack', struct('EnableFreqCheck', true, 'RoCoFmax', 0));
    add('I-RoCoFneg',   'reject', 'Grid7', 'backtrack', struct('EnableFreqCheck', true, 'RoCoFmax', -1));
    add('I-Margin0',    'reject', 'Grid7', 'backtrack', struct('EnableFreqCheck', true, 'FreqMargin', 0));
    add('I-Freq0',      'reject', 'Grid7', 'backtrack', struct('EnableFreqCheck', true, 'SysFreq', 0));
    add('I-H0',         'reject', 'Grid7DC', 'backtrack', struct('EnableFreqCheck', true, 'DefaultInertiaH', 0));
    add('I-cfgString',  'reject', 'Grid7', 'backtrack', struct('TimeStep', 'ten'));
    e = struct('type', {}, 'id', {});
    add('I-val-empty',  'reject', 'Grid7', 'validate', struct('UserSequence', e, 'StopOnFail', true));
    add('I-val-noseq',  'reject', 'Grid7', 'validate', struct());
    add('I-val-badid',  'reject', 'Grid7', 'validate', struct('UserSequence', struct('type', {'gen'}, 'id', {99}), 'StopOnFail', true));
    add('I-val-dup',    'reject', 'Grid7', 'validate', struct('UserSequence', struct('type', {'gen','gen'}, 'id', {2, 2}), 'StopOnFail', true));
    add('I-val-type',   'reject', 'Grid7', 'validate', struct('UserSequence', struct('type', {'xyz'}, 'id', {1}), 'StopOnFail', true));
    add('I-val-bsgen',  'reject', 'Grid7', 'validate', struct('UserSequence', struct('type', {'gen'}, 'id', {1}), 'StopOnFail', true));
    mk = @(b, l, t) struct('PartialBlackout', struct('Enable', true, 'InitOnBuses', b, 'InitOnLines', l, 'InitOnTrans', t));
    add('I-pb-nobus',   'reject', 'Grid7', 'backtrack', mk([], [], []));
    add('I-pb-bus999',  'reject', 'Grid7', 'backtrack', mk([1 999], 1, []));
    add('I-pb-line999', 'reject', 'Grid7', 'backtrack', mk([1 2], 999, []));
    add('I-pb-split',   'reject', 'Grid7', 'backtrack', mk([1 7], [], []));
    add('I-pb-nogen',   'reject', 'Grid7', 'backtrack', mk(2, [], []));
    add('I-pb-neg',     'reject', 'Grid7', 'backtrack', mk([1 2], -1, []));
end

%% ---------------- D: data-file faults (copy of Grid7) ----------------
if any(strcmp(groups, 'D'))
    base7 = local_run('D-base', 'run', 'Grid7', 'backtrack', struct(), monDir, []);
    P = @(suffix) fullfile(dataDir, tmpA, [tmpA '_' suffix '.txt']);
    fresh = @() local_mktmp(dataDir, 'Grid7', tmpA);

    fresh();
    add('D-copy',        'same',   tmpA, 'backtrack', struct(), base7);
    fresh(); local_crlf(fullfile(dataDir, tmpA));
    add('D-crlf',        'same',   tmpA, 'backtrack', struct(), base7);
    fresh(); local_pad(fullfile(dataDir, tmpA));
    add('D-blanklines',  'same',   tmpA, 'backtrack', struct(), base7);
    fresh(); local_setcol(P('gen'), [], 13, '5.0', 'H');
    add('D-Hcolumn',     'same',   tmpA, 'backtrack', struct(), base7);
    fresh(); local_setcol(P('gen'), [], 13, '-2', 'H');
    add('D-Hnegative',   'run',    tmpA, 'backtrack', struct('EnableFreqCheck', true));
    fresh(); local_setcol(P('gen'), [], 13, 'NaN', 'H');
    add('D-HNaN',        'run',    tmpA, 'backtrack', struct('EnableFreqCheck', true));
    fresh(); local_keephdr(P('criticalLoad'));
    add('D-noCL',        'run',    tmpA, 'backtrack', struct());
    fresh(); local_keephdr(P('dispatchableLoad'));
    add('D-noDL',        'run',    tmpA, 'backtrack', struct());
    fresh(); local_keephdr(P('tran'));
    add('D-noTran',      'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 1, 5, '0');
    add('D-noBS',        'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 2, 5, '1');
    add('D-twoBS',       'run',    tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 3, 3, '99');
    add('D-genBus99',    'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('line'), 1, 5, '99');
    add('D-lineBus99',   'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('criticalLoad'), 1, 3, '99');
    add('D-clBus99',     'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 2, 7, '5.0');
    add('D-bigCrank',    'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 2, 4, '0'); local_setcol(P('gen'), 2, 10, '0');
    add('D-zeroCap',     'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 2, 6, '0');
    add('D-zeroRamp',    'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 2, 8, '-5');
    add('D-negCrankT',   'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 2, 4, 'abc');
    add('D-textInNum',   'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('gen'), 3, 1, '2');
    add('D-dupGenID',    'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('bus'), 3, 1, '2');
    add('D-dupBusID',    'reject', tmpA, 'backtrack', struct());
    fresh(); local_droprow(P('gen'), 4, 6);
    add('D-shortRow',    'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('line'), 1, 6, '0'); local_setcol(P('line'), 1, 7, '0');
    add('D-lineZ0',      'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('criticalLoad'), 1, 4, '-0.02');
    add('D-negLoad',     'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('criticalLoad'), 1, 4, '50');
    add('D-hugeLoad',    'reject', tmpA, 'backtrack', struct());
    fresh(); local_setcol(P('line'), [], 3, '0');
    add('D-allLinesOff', 'reject', tmpA, 'backtrack', struct());
    fresh(); delete(P('line'));
    add('D-noLineFile',  'reject', tmpA, 'backtrack', struct());
    fresh(); delete(P('bus'));
    add('D-noBusFile',   'reject', tmpA, 'backtrack', struct());
    fresh(); local_keephdr(P('gen'));
    add('D-emptyGen',    'reject', tmpA, 'backtrack', struct());
end

%% ---------------- L: AIDC (LEG) data faults (copy of Grid7DC) ----------------
if any(strcmp(groups, 'L'))
    baseDC = local_run('L-base', 'run', 'Grid7DC', 'backtrack', struct(), monDir, []);
    P = @(suffix) fullfile(dataDir, tmpB, [tmpB '_' suffix '.txt']);
    fresh = @() local_mktmp(dataDir, 'Grid7DC', tmpB);

    fresh();
    add('L-copy',       'same',   tmpB, 'backtrack', struct(), baseDC);
    fresh(); local_setcol(P('leg'), [], 7, '0');
    add('L-fuel0',      'run',    tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 7, '0');
    add('L-fuel0-freq', 'run',    tmpB, 'backtrack', struct('EnableFreqCheck', true));
    fresh(); local_setcol(P('leg'), [], 7, '0.2');
    add('L-fuelShort',  'run',    tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 6, '0');
    add('L-priority0',  'run',    tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 8, '0');
    add('L-delta0',     'run',    tmpB, 'backtrack', struct());
    fresh(); local_keephdr(P('leg'));
    add('L-emptyLEG',   'run',    tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 4, '0');
    add('L-Pnom0',      'reject', tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 9, '0');
    add('L-Rmax0',      'reject', tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 9, '-0.01');
    add('L-RmaxNeg',    'reject', tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 3, '99');
    add('L-bus99',      'reject', tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 4, '50');
    add('L-PnomHuge',   'reject', tmpB, 'backtrack', struct());
    fresh(); local_setcol(P('leg'), [], 4, 'abc');
    add('L-textInNum',  'reject', tmpB, 'backtrack', struct());
end

%% ---------------- Summary ----------------
v = {results.verdict};
nPass = sum(strcmp(v, 'PASS'));
kinds = unique(v);
f = fopen(repFile, 'a');
fprintf(f, '\n## Summary\n\n%d cases, %d PASS.\n\n', numel(results), nPass);
for k = 1:numel(kinds)
    fprintf(f, '- %s: %d\n', kinds{k}, sum(strcmp(v, kinds{k})));
end
fclose(f);
fprintf('\n============ GRIM ROBUSTNESS SUMMARY ============\n');
for k = 1:numel(kinds)
    fprintf('  %-10s %d\n', kinds{k}, sum(strcmp(v, kinds{k})));
end
fprintf('  %d / %d PASS\n  Report: %s\n', nPass, numel(results), repFile);
fprintf('=================================================\n');

end % GRIM_TestRobustness


%% ================================================================
function r = local_run(id, expect, sysName, solver, cfg, monDir, baseline)
r = struct('id', id, 'expect', expect, 'verdict', '', 'outcome', '', ...
    'nSteps', -1, 'T', -1, 'gensOn', '-', 'physOK', -1, 'detail', '');
matFile = fullfile(monDir, sprintf('GRIM_results_%s.mat', sysName));
if exist(matFile, 'file'), delete(matFile); end
errMsg = ''; errId = ''; errWhere = '';
try
    evalc('GRIM_Run(sysName, solver, true, cfg)');
catch ME
    errMsg = regexprep(ME.message, '\s+', ' ');
    errId  = ME.identifier;
    if ~isempty(ME.stack)
        errWhere = sprintf('%s:%d', ME.stack(1).name, ME.stack(1).line);
    end
end
try close all force; catch, end

complete = false; metrics = [];
if isempty(errMsg) && exist(matFile, 'file')
    try
        d = load(matFile, 'Grid'); G = d.Grid;
        sN = G.step; T = GetStepValue(G, 'Grid.Time', sN);
        if isempty(T), sN = sN - 1; T = GetStepValue(G, 'Grid.Time', sN); end
        if isempty(T), T = 0; sN = max(sN, 0); end
        genOn = GetStepValue(G, 'Grid.Generator.IsOn', sN);
        gp    = GetStepValue(G, 'Grid.Generator.P_Out', sN);
        clOn  = GetStepValue(G, 'Grid.Load.CriticalLoad.IsOn', sN);
        legOK = true;
        if isfield(G.Load, 'LEG') && ~isempty(G.Load.LEG.ID)
            pg = GetStepValue(G, 'Grid.Load.LEG.p_grid', sN);
            legOK = all(pg >= G.Load.LEG.P_nom - 1e-8);
        end
        [pOK, pFail] = GRIM_PhysicsAsserts(G);
        r.nSteps = sN; r.T = T; r.physOK = double(pOK);
        r.gensOn = sprintf('%d/%d', sum(genOn > 0), numel(genOn));
        complete = all(genOn > 0) && all(clOn > 0) && legOK;
        metrics = [sN, T, sum(gp), sum(clOn > 0)];
        if ~all(isfinite(metrics)), r.detail = 'non-finite result values; '; complete = false; end
        if ~pOK, r.detail = [r.detail 'physics: ' strjoin(pFail(:)', '; ') '; ']; end
    catch ME2
        errMsg = ['post-processing: ' regexprep(ME2.message, '\s+', ' ')];
        errId  = ME2.identifier;
    end
elseif isempty(errMsg)
    r.detail = 'returned without a results file; ';
end

if ~isempty(errMsg)
    % An error with a GRIM: identifier, or one raised by error('text')
    % without identifier, is GRIM's own. Everything else is internal.
    isGrimErr = strncmp(errId, 'GRIM:', 5) || isempty(errId);
    if isGrimErr, r.outcome = 'error-GRIM'; else, r.outcome = 'error-internal'; end
    r.detail = sprintf('%s%s [%s] at %s', r.detail, errMsg, errId, errWhere);
elseif complete
    r.outcome = 'complete';
else
    r.outcome = 'incomplete';
end
if numel(r.detail) > 220, r.detail = [r.detail(1:217) '...']; end

switch expect
    case 'run'
        if isempty(errMsg) && r.physOK == 1 && ~isempty(metrics), r.verdict = 'PASS';
        else, r.verdict = 'FAIL'; end
    case 'same'
        ok = isempty(errMsg) && r.physOK == 1 && ~isempty(metrics) && ~isempty(baseline) && ...
            baseline.nSteps == r.nSteps && abs(baseline.T - r.T) < 1e-6 && ...
            strcmp(baseline.gensOn, r.gensOn);
        if ok, r.verdict = 'PASS'; else, r.verdict = 'FAIL'; end
    case 'reject'
        switch r.outcome
            case 'error-GRIM',     r.verdict = 'PASS';
            case 'incomplete',     r.verdict = 'PASS';
            case 'error-internal', r.verdict = 'UNGUARDED';
            otherwise,             r.verdict = 'SILENT';
        end
end
end

%% ================================================================
function local_pathadd()
% GRMs_PathAdd is a script that creates variables, so it cannot run in the
% static workspace of a function that contains nested functions.
GRMs_PathAdd;
end

function local_mktmp(dataDir, src, dst)
dstDir = fullfile(dataDir, dst);
if exist(dstDir, 'dir'), rmdir(dstDir, 's'); end
mkdir(dstDir);
f = dir(fullfile(dataDir, src, [src '_*.txt']));
for k = 1:numel(f)
    copyfile(fullfile(dataDir, src, f(k).name), ...
        fullfile(dstDir, [dst f(k).name(numel(src)+1:end)]));
end
end

function local_rmtmp(dataDir, names)
for k = 1:numel(names)
    p = fullfile(dataDir, names{k});
    if exist(p, 'dir'), try rmdir(p, 's'); catch, end, end
end
end

function L = local_lines(file)
txt = fileread(file);
L = regexp(txt, '\r?\n', 'split');
while ~isempty(L) && isempty(strtrim(L{end})), L(end) = []; end
end

function local_write(file, L)
f = fopen(file, 'w'); fprintf(f, '%s\n', L{:}); fclose(f);
end

function local_setcol(file, rowID, col, val, hdrName)
% Set column COL of the data row whose first field equals ROWID (all data
% rows when ROWID is empty). A column beyond the row's width is appended;
% HDRNAME, if given, is then appended to the header line as well.
L = local_lines(file);
for k = 1:numel(L)
    t = strtrim(L{k});
    if isempty(t), continue; end
    if t(1) == '%'
        if nargin >= 5 && numel(strfind(t, ',')) + 1 < col
            L{k} = [L{k} sprintf(',\t%s', hdrName)];
        end
        continue;
    end
    parts = regexp(L{k}, ',', 'split');
    if ~isempty(rowID) && str2double(strtrim(parts{1})) ~= rowID, continue; end
    while numel(parts) < col, parts{end+1} = ''; end %#ok<AGROW>
    parts{col} = sprintf('\t%s', val);
    L{k} = strjoin(parts, ',');
end
local_write(file, L);
end

function local_droprow(file, rowID, keepCols)
L = local_lines(file);
for k = 1:numel(L)
    t = strtrim(L{k});
    if isempty(t) || t(1) == '%', continue; end
    parts = regexp(L{k}, ',', 'split');
    if str2double(strtrim(parts{1})) == rowID, L{k} = strjoin(parts(1:keepCols), ','); end
end
local_write(file, L);
end

function local_keephdr(file)
L = local_lines(file);
keep = cellfun(@(s) ~isempty(strtrim(s)) && s(find(~isspace(s), 1)) == '%', L);
local_write(file, L(keep));
end

function local_crlf(folder)
f = dir(fullfile(folder, '*.txt'));
for k = 1:numel(f)
    p = fullfile(folder, f(k).name);
    L = local_lines(p);
    h = fopen(p, 'w'); fprintf(h, '%s\r\n', L{:}); fclose(h);
end
end

function local_pad(folder)
f = dir(fullfile(folder, '*.txt'));
for k = 1:numel(f)
    p = fullfile(folder, f(k).name);
    L = local_lines(p);
    if numel(L) < 2, continue; end
    L = [L(1), {'% an extra comment line'}, L(2:end), {'', '   ', ''}];
    h = fopen(p, 'w'); fprintf(h, '%s\n', L{:}); fclose(h);
end
end
