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


function GRIM_CheckInputs(stage, varargin)
% GRIM_CheckInputs  Validate the inputs of a GRIM run before solving
%
%   GRIM_CheckInputs('files',  systemName, grimRoot)
%       The system folder GridData/<systemName> and its seven required
%       data files exist. Called before any file is read.
%
%   GRIM_CheckInputs('data',   Grid)
%       The loaded data is complete and consistent: every row was read in
%       full, IDs are unique, every bus reference points to an existing
%       bus, and physical quantities have admissible values. Called after
%       the loaders and before GRMs_Preprocessing.
%
%   GRIM_CheckInputs('config', Grid, configOverride, solverMode)
%       Grid.Config (defaults plus overrides) holds admissible values, and
%       a Validation-mode sequence refers to existing targets. Called after
%       the configuration overrides are applied.
%
%   Every problem found is reported in one error with identifier
%   'GRIM:Input', one line per problem, so that all of them can be fixed
%   in a single pass. Valid inputs pass without any output and without
%   any change to the Grid structure.

msgs = {};
switch lower(stage)
    case 'files'
        [systemName, grimRoot] = varargin{1:2};
        msgs = local_files(systemName, grimRoot);
    case 'data'
        msgs = local_data(varargin{1});
    case 'config'
        Grid = varargin{1};
        ovr = struct(); mode = '';
        if numel(varargin) >= 2, ovr  = varargin{2}; end
        if numel(varargin) >= 3, mode = varargin{3}; end
        msgs = local_config(Grid, ovr, mode);
    otherwise
        error('GRIM:Input', 'GRIM_CheckInputs: unknown stage "%s".', stage);
end

if ~isempty(msgs)
    error('GRIM:Input', 'Invalid input (%d problem(s)):\n  - %s', ...
        numel(msgs), strjoin(msgs, sprintf('\n  - ')));
end
end


%% ================================================================
function msgs = local_files(systemName, grimRoot)
msgs = {};
if ~(ischar(systemName) || isstring(systemName)) || isempty(char(systemName))
    msgs{end+1} = 'the system name must be a non-empty text value';
    return;
end
systemName = char(systemName);
sysDir = fullfile(grimRoot, 'GridData', systemName);
if ~exist(sysDir, 'dir')
    msgs{end+1} = sprintf('system "%s" not found: folder %s does not exist', systemName, sysDir);
    return;
end
req = {'area','bus','criticalLoad','dispatchableLoad','gen','line','tran'};
for k = 1:numel(req)
    fn = sprintf('%s_%s.txt', systemName, req{k});
    if ~exist(fullfile(sysDir, fn), 'file')
        msgs{end+1} = sprintf('required data file %s is missing from %s', fn, sysDir); %#ok<AGROW>
    end
end
end


%% ================================================================
function msgs = local_data(Grid)
msgs = {};

% ---- every row read in full ----
msgs = local_rect(msgs, Grid.Bus, 'bus', {'ID','Name','Area','V','Deta'});
msgs = local_rect(msgs, Grid.Generator, 'gen', {'ID','Name','BusID','Capacity', ...
    'BlackStartFlag','RampingRate','StartRequirement','TimeToCrank','Pmin','Pmax', ...
    'MinOutputRate','Priority','H'});
msgs = local_rect(msgs, Grid.Line, 'line', {'OriginalID','OriginalName', ...
    'OriginalUseableFlag','OriginalI','OriginalJ','OriginalR','OriginalX', ...
    'OriginalB','OriginalTime'});
msgs = local_rect(msgs, Grid.Transformer, 'tran', {'OriginalID','OriginalName', ...
    'OriginalUseableFlag','OriginalI','OriginalJ','OriginalR','OriginalX', ...
    'OriginalK','OriginalTime'});
msgs = local_rect(msgs, Grid.Load.CriticalLoad, 'criticalLoad', ...
    {'ID','Name','BusID','P','Q','Priority'});
msgs = local_rect(msgs, Grid.Load.DispatchableLoad, 'dispatchableLoad', ...
    {'ID','Name','BusID','P','Pmin','Pmax','Q','Qmin','Qmax','Blocks'});
hasLEG = isfield(Grid.Load, 'LEG') && ~isempty(Grid.Load.LEG.ID);
if isfield(Grid.Load, 'LEG')
    msgs = local_rect(msgs, Grid.Load.LEG, 'leg', {'ID','Name','BusID','P_nom', ...
        'Q_nom','Priority','T_fuel_h','Delta_min','R_max','P_gen'});
end
if ~isempty(msgs), return; end   % the checks below need complete columns

% ---- buses ----
busID = double(Grid.Bus.ID(:));
if isempty(busID)
    msgs{end+1} = 'bus file: no bus defined';
    return;
end
msgs = local_unique(msgs, busID, 'bus file: bus ID');

% ---- generators ----
G = Grid.Generator;
if isempty(G.ID)
    msgs{end+1} = 'gen file: no generator defined';
else
    gid = double(G.ID(:));
    msgs = local_unique(msgs, gid, 'gen file: generator ID');
    msgs = local_refs(msgs, G.BusID, busID, gid, 'gen file: generator', 'bus');
    msgs = local_range(msgs, G.Capacity,         gid, 'gen file: Capacity of generator',         @(x) x > 0,  'must be > 0');
    msgs = local_range(msgs, G.Pmax,             gid, 'gen file: Pmax of generator',             @(x) x > 0,  'must be > 0');
    msgs = local_range(msgs, G.Pmin,             gid, 'gen file: Pmin of generator',             @(x) x >= 0, 'must be >= 0');
    msgs = local_range(msgs, G.RampingRate,      gid, 'gen file: RampingRate of generator',      @(x) x > 0,  'must be > 0');
    msgs = local_range(msgs, G.StartRequirement, gid, 'gen file: StartRequirement of generator', @(x) x >= 0, 'must be >= 0');
    msgs = local_range(msgs, G.TimeToCrank,      gid, 'gen file: TimeToCrank of generator',      @(x) x >= 0, 'must be >= 0');
    msgs = local_range(msgs, G.MinOutputRate,    gid, 'gen file: MinOutputRate of generator',    @(x) x >= 0 & x <= 1, 'must lie in [0, 1]');
    if ~any(double(G.BlackStartFlag(:)) == 1)
        msgs{end+1} = 'gen file: no black-start unit (BlackStartFlag = 1) defined';
    end
end

% ---- branches ----
[msgs, nLine] = local_branch(msgs, Grid.Line, busID, 'line');
[msgs, nTran] = local_branch(msgs, Grid.Transformer, busID, 'tran');
if nLine + nTran == 0 && numel(busID) > 1
    msgs{end+1} = 'line/tran files: no usable branch (UseableFlag = 1) defined';
end

% ---- loads ----
CL = Grid.Load.CriticalLoad;
if ~isempty(CL.ID)
    cid = double(CL.ID(:));
    msgs = local_unique(msgs, cid, 'criticalLoad file: load ID');
    msgs = local_refs(msgs, CL.BusID, busID, cid, 'criticalLoad file: load', 'bus');
    msgs = local_range(msgs, CL.P, cid, 'criticalLoad file: P of load', @(x) x >= 0, 'must be >= 0');
    msgs = local_range(msgs, CL.Q, cid, 'criticalLoad file: Q of load', @(x) true(size(x)), '');
end
DL = Grid.Load.DispatchableLoad;
if ~isempty(DL.ID)
    did = double(DL.ID(:));
    msgs = local_unique(msgs, did, 'dispatchableLoad file: load ID');
    msgs = local_refs(msgs, DL.BusID, busID, did, 'dispatchableLoad file: load', 'bus');
    msgs = local_range(msgs, DL.P,    did, 'dispatchableLoad file: P of load',    @(x) x >= 0, 'must be >= 0');
    msgs = local_range(msgs, DL.Pmax, did, 'dispatchableLoad file: Pmax of load', @(x) x >= 0, 'must be >= 0');
end

% ---- AIDC (LEG) loads ----
if hasLEG
    L = Grid.Load.LEG;
    lid = double(L.ID(:));
    msgs = local_unique(msgs, lid, 'leg file: LEG ID');
    msgs = local_refs(msgs, L.BusID, busID, lid, 'leg file: LEG', 'bus');
    msgs = local_range(msgs, L.P_nom,     lid, 'leg file: P_nom of LEG',     @(x) x > 0,  'must be > 0');
    msgs = local_range(msgs, L.Q_nom,     lid, 'leg file: Q_nom of LEG',     @(x) true(size(x)), '');
    msgs = local_range(msgs, L.R_max,     lid, 'leg file: R_max of LEG',     @(x) x > 0,  'must be > 0');
    msgs = local_range(msgs, L.T_fuel_h,  lid, 'leg file: T_fuel_h of LEG',  @(x) x >= 0, 'must be >= 0');
    msgs = local_range(msgs, L.Delta_min, lid, 'leg file: Delta_min of LEG', @(x) x >= 0, 'must be >= 0');
end
end


%% ================================================================
function msgs = local_config(Grid, ovr, mode)
msgs = {};
C = Grid.Config;

msgs = local_scalar(msgs, C, 'TimeStep',         @(x) x > 0,  'must be > 0');
msgs = local_scalar(msgs, C, 'MinOperationTime', @(x) x >= 0, 'must be >= 0');
msgs = local_scalar(msgs, C, 'MaxSteps',         @(x) x >= 1, 'must be >= 1');
msgs = local_scalar(msgs, C, 'MaxBacktrack',     @(x) x >= 0, 'must be >= 0');
msgs = local_scalar(msgs, C, 'InitDepth',        @(x) x >= 1, 'must be >= 1');
msgs = local_scalar(msgs, C, 'Vmin',             @(x) x > 0,  'must be > 0');
msgs = local_scalar(msgs, C, 'Vmax',             @(x) x > 0,  'must be > 0');
msgs = local_scalar(msgs, C, 'GenQModel',        @(x) any(x == [0 1 2 3]), 'must be 0, 1, 2 or 3');
msgs = local_scalar(msgs, C, 'CrankQPratio',     @(x) x >= 0, 'must be >= 0');
if isempty(msgs) && C.Vmin >= C.Vmax
    msgs{end+1} = sprintf('Config.Vmin (%g) must be smaller than Config.Vmax (%g)', C.Vmin, C.Vmax);
end
if isfield(C, 'EnableFreqCheck') && isscalar(C.EnableFreqCheck) && logical(C.EnableFreqCheck)
    msgs = local_scalar(msgs, C, 'RoCoFmax',        @(x) x > 0, 'must be > 0');
    msgs = local_scalar(msgs, C, 'SysFreq',         @(x) x > 0, 'must be > 0');
    msgs = local_scalar(msgs, C, 'FreqMargin',      @(x) x > 0 & x <= 1, 'must lie in (0, 1]');
    msgs = local_scalar(msgs, C, 'DefaultInertiaH', @(x) x > 0, 'must be > 0');
end

% ---- Validation-mode sequence ----
if strcmpi(mode, 'validate') && isfield(ovr, 'UserSequence') && ~isempty(ovr.UserSequence)
    seq = ovr.UserSequence;
    if ~isstruct(seq) || ~all(isfield(seq, {'type','id'}))
        msgs{end+1} = 'UserSequence must be a struct array with fields "type" and "id"';
        return;
    end
    nGen = numel(Grid.Generator.ID);
    nCL  = numel(Grid.Load.CriticalLoad.ID);
    nLEG = 0;
    if isfield(Grid.Load, 'LEG'), nLEG = numel(Grid.Load.LEG.ID); end
    for k = 1:numel(seq)
        t = seq(k).type; id = seq(k).id;
        okID = isnumeric(id) && isscalar(id) && isfinite(id) && id == round(id) && id >= 1;
        if ~ischar(t) || ~any(strcmp(t, {'gen','cl','leg'}))
            msgs{end+1} = sprintf('UserSequence(%d): type must be ''gen'', ''cl'' or ''leg''', k); %#ok<AGROW>
        elseif ~okID
            msgs{end+1} = sprintf('UserSequence(%d): id must be a positive integer', k); %#ok<AGROW>
        elseif strcmp(t, 'gen') && id > nGen
            msgs{end+1} = sprintf('UserSequence(%d): generator %d does not exist (%d generators)', k, id, nGen); %#ok<AGROW>
        elseif strcmp(t, 'cl') && id > nCL
            msgs{end+1} = sprintf('UserSequence(%d): critical load %d does not exist (%d critical loads)', k, id, nCL); %#ok<AGROW>
        elseif strcmp(t, 'leg') && id > nLEG
            msgs{end+1} = sprintf('UserSequence(%d): LEG %d does not exist (%d LEGs)', k, id, nLEG); %#ok<AGROW>
        end
    end
end
end


%% ======================= helpers =======================
function msgs = local_rect(msgs, S, fileTag, fields)
% All listed columns exist and hold the same number of rows. A row cut
% short, or a non-numeric entry in a numeric column, stops the reader
% early and leaves the columns with unequal lengths.
n = [];
for k = 1:numel(fields)
    if ~isfield(S, fields{k})
        if strcmp(fields{k}, 'H'), continue; end
        msgs{end+1} = sprintf('%s file: column "%s" could not be read', fileTag, fields{k}); %#ok<AGROW>
        return;
    end
    n(end+1) = numel(S.(fields{k})); %#ok<AGROW>
end
if ~isempty(n) && any(n ~= n(1))
    msgs{end+1} = sprintf(['%s file: rows are incomplete or contain a non-numeric entry ' ...
        '(columns were read with %d to %d rows)'], fileTag, min(n), max(n));
end
end

function msgs = local_unique(msgs, ids, what)
[u, ~, j] = unique(ids);
cnt = accumarray(j(:), 1);
dup = u(cnt > 1);
if ~isempty(dup)
    msgs{end+1} = sprintf('%s %s is used more than once', what, mat2str(dup(:)'));
end
if any(~isfinite(ids))
    msgs{end+1} = sprintf('%s contains a non-numeric entry', what);
end
end

function msgs = local_refs(msgs, ref, busID, ids, what, target)
ref = double(ref(:));
bad = ~ismember(ref, busID);
if any(bad)
    k = find(bad, 1);
    msgs{end+1} = sprintf('%s %d refers to %s %d, which does not exist (%d such reference(s))', ...
        what, ids(k), target, ref(k), nnz(bad));
end
end

function msgs = local_range(msgs, v, ids, what, okFcn, rule)
v = double(v(:));
bad = ~isfinite(v);
if any(bad)
    k = find(bad, 1);
    msgs{end+1} = sprintf('%s %d is not a number', what, ids(k));
    return;
end
bad = ~okFcn(v);
if any(bad)
    k = find(bad, 1);
    msgs{end+1} = sprintf('%s %d is %g; it %s', what, ids(k), v(k), rule);
end
end

function [msgs, nUsable] = local_branch(msgs, B, busID, fileTag)
nUsable = 0;
if isempty(B.OriginalID), return; end
ids = double(B.OriginalID(:));
msgs = local_unique(msgs, ids, sprintf('%s file: branch ID', fileTag));
msgs = local_refs(msgs, B.OriginalI, busID, ids, sprintf('%s file: branch', fileTag), 'bus');
msgs = local_refs(msgs, B.OriginalJ, busID, ids, sprintf('%s file: branch', fileTag), 'bus');
R = double(B.OriginalR(:)); X = double(B.OriginalX(:)); T = double(B.OriginalTime(:));
bad = ~isfinite(R) | ~isfinite(X);
if any(bad)
    msgs{end+1} = sprintf('%s file: R or X of branch %d is not a number', fileTag, ids(find(bad, 1)));
else
    bad = (R == 0) & (X == 0);
    if any(bad)
        msgs{end+1} = sprintf('%s file: branch %d has zero impedance (R = 0 and X = 0)', fileTag, ids(find(bad, 1)));
    end
end
bad = ~isfinite(T) | T < 0;
if any(bad)
    msgs{end+1} = sprintf('%s file: switching time of branch %d must be a number >= 0', fileTag, ids(find(bad, 1)));
end
bad = double(B.OriginalI(:)) == double(B.OriginalJ(:));
if any(bad)
    msgs{end+1} = sprintf('%s file: branch %d connects a bus to itself', fileTag, ids(find(bad, 1)));
end
nUsable = nnz(double(B.OriginalUseableFlag(:)) ~= 0);
end

function msgs = local_scalar(msgs, C, name, okFcn, rule)
if ~isfield(C, name), return; end
v = C.(name);
if ~((isnumeric(v) || islogical(v)) && isscalar(v)) || ~isfinite(double(v))
    msgs{end+1} = sprintf('Config.%s must be a finite numeric scalar', name);
elseif ~okFcn(double(v))
    msgs{end+1} = sprintf('Config.%s is %g; it %s', name, double(v), rule);
end
end
