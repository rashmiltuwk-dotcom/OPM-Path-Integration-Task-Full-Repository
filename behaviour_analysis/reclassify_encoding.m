% participant, MasterData folder, output file (reclassified_rotation)
participants = {
    'p001', 'C:\Users\rashm\Documents\opm_pi\participant_001\Behavioural_Data_001_01\Matlab',  'C:\Users\rashm\Documents\opm_pi\participant_001\Behavioural_Data_001_01\results\p001\reclassified_rotation_p001.csv'
    'p002', 'C:\Users\rashm\Documents\opm_pi\participant_002\p002\Behavioural_Data_002\MATLAB', 'C:\Users\rashm\Documents\opm_pi\participant_002\reclassified_rotation_p002.csv'
    'p003', 'C:\Users\rashm\Documents\opm_pi\participant_003\MATLAB',                          'C:\Users\rashm\Documents\opm_pi\participant_003\reclassified_rotation_p003.csv'
    'p004', 'C:\Users\rashm\Documents\opm_pi\participant_004\MATLAB',                          'C:\Users\rashm\Documents\opm_pi\participant_004\reclassified_rotation_p004.csv'
    };

%% Run
% Reclassifies each trial by the encoding turn the participant actually made
% (first encoding sample -> first response sample) and saves one table per
% participant: old (target) and new (actual) encoding, expected responses, scores.
clearvars -except participants; clc;

for p = 1:size(participants, 1)
    pid = participants{p, 1};
    fprintf('\n=== %s ===\n', pid);
    R = assess_participant(pid, participants{p, 2});
    if isempty(R), fprintf('  no MasterData files\n'); continue; end
    writetable(struct2table(R), participants{p, 3});
    review(R);
    fprintf('  saved %s\n', participants{p, 3});
end

function review(R)
C = R(strcmp({R.Action}, 'reclassify'));
fprintf('%d attempts | %d reclassified | %d with no encoding value\n', numel(R), numel(C), nnz(strcmp({R.Action}, 'no value')));
M = {R.ResponseMatches};
fprintf('responses match expected class: both %d, actual turn only %d, target only %d, neither %d\n', nnz(strcmp(M, 'both')), ...
    nnz(strcmp(M, 'actual')), nnz(strcmp(M, 'target')), nnz(strcmp(M, 'neither')));
for k = 1:numel(C)
    c = C(k);
    fprintf('  block %d trial %d att %d (%s): target %d, turned %.1f | %s\n', c.Block, c.TrialNum, c.Attempt, ...
        c.Method, c.TargetDeg, c.NewEncoding, c.Changed);
end
end

function R = assess_participant(pid, dataDir)
files = dir(fullfile(dataDir, '*_MasterData.mat'));
R = struct([]);
for f = 1:numel(files)
    tok = regexp(files(f).name, '^[Pp]\d+_(\d+)_', 'tokens', 'once');
    if isempty(tok), continue; end
    L = load(fullfile(dataDir, files(f).name), 'MasterData');
    for i = 1:numel(L.MasterData)
        m = L.MasterData(i);
        r = struct('Participant', pid, 'Block', str2double(tok{1}), 'TrialNum', double(m.TrialNum), 'Attempt', double(m.Attempt), ...
            'Status', getstr(m, 'Status'), 'TaskType', getstr(m, 'TaskType'), 'Direction', getstr(m, 'Direction'), ...
            'Quadrant', getstr(m, 'Q'), 'TargetDeg', double(m.TargetDeg));
        T = struct(); if isfield(m, 'Traces') && isstruct(m.Traces), T = m.Traces; end
        r.sg = 1; if ~strcmp(r.Direction, 'L'), r.sg = -1; end
        r.e = enc_to_response(T, r.sg);
        r.ResponseRaw_deg = response_turn(T);
        R = cat_struct(R, r);
    end
end
if isempty(R), return; end
[~, o] = sortrows([[R.Block]' [R.TrialNum]' [R.Attempt]']); R = R(o);

% head-torso offset per block (for the hybrid)
E = [R.e]; blocks = unique([R.Block]); offs = nan(size(blocks));
for b = 1:numel(blocks)
    v = [E([R.Block] == blocks(b)).off]; v = v(~isnan(v));
    if ~isempty(v), offs(b) = cmeand(v); end
end
Rn = struct([]);
for k = 1:numel(R)
    r = R(k); e = r.e; off = offs(blocks == r.Block);
    h = e.turn(1); t = e.turn(2);
    r.HeadTurn_deg = h; r.TorsoTurn_deg = t; r.HeadTracking_pct = e.pct(1); r.TorsoTracking_pct = e.pct(2);
    % torso if tracked >= 90% of the epoch (or no worse than the head), else head, else hybrid
    if isnan(e.dur), turn = NaN; meth = 'No encoding trace';
    elseif ~isnan(t) && (isnan(h) || e.pct(2) >= 90 || e.pct(2) >= e.pct(1)), turn = t; meth = 'Torso';
    elseif ~isnan(h), turn = h; meth = 'Head';
    elseif ~isnan(e.startH) && ~isnan(e.endT) && ~isnan(off)
        turn = r.sg * wrapd(e.endT - mod(e.startH - off, 360));
        if ~isnan(e.atLoss), turn = turn + 360 * round((e.atLoss - turn) / 360); end
        meth = 'Hybrid: head start + torso end';
    else, turn = NaN; meth = 'None';
    end
    Rn = cat_struct(Rn, classify(r, turn, meth));
end
R = rmfield(Rn, {'sg', 'e', 'TaskType'});
R = orderfields(R, {'Participant', 'Block', 'TrialNum', 'Attempt', 'Status', 'Direction', ...
    'Quadrant', 'TargetDeg', 'TypeByTarget', 'SizeByTarget', 'RespDirByTarget', 'ExpectedByTarget_deg', ...
    'NewEncoding', 'Method', 'HeadTurn_deg', 'TorsoTurn_deg', 'HeadTracking_pct', 'TorsoTracking_pct', ...
    'LandingQuadrant', 'TypeByActual', 'SizeByActual', 'RespDirByActual', 'NewResponse', ...
    'ResponseRaw_deg', 'ResponseQuadrant', 'ResponseSize', 'ResponseDir', 'ResponseFullTurns', 'ResponseMatches', ...
    'ResponseError_vsTarget_deg', 'ResponseError_deg', 'Action', 'Changed'});
end

function r = classify(r, turn, meth)
sg = r.sg;
r.NewEncoding = turn; r.Method = meth;
% old encoding: by target
r.ExpectedByTarget_deg = wrapd(180 - sg * r.TargetDeg);
r.TypeByTarget = pick(r.TargetDeg < 180, 'standard', 'reflex');
r.SizeByTarget = pick(abs(r.ExpectedByTarget_deg) > 90, 'major', 'minor');
r.RespDirByTarget = pick(sign(r.ExpectedByTarget_deg) == sg, 'continue', 'reverse');
% new encoding: by actual turn
r.LandingQuadrant = ''; r.TypeByActual = ''; r.SizeByActual = ''; r.RespDirByActual = ''; r.NewResponse = NaN;
% response actually made (physical trials), same quadrant system, measured in the encoding direction:
% Q1 minor continue, Q2 major continue, Q3 major reverse, Q4 minor reverse; full turns past 360 counted
r.ResponseQuadrant = ''; r.ResponseSize = ''; r.ResponseDir = ''; r.ResponseFullTurns = NaN; r.ResponseMatches = '';
isP = strcmp(r.TaskType, 'P') && ~isnan(r.ResponseRaw_deg);
if isP
    rs = sg * r.ResponseRaw_deg;
    r.ResponseQuadrant = quadrant_of(rs);
    r.ResponseSize = pick(any(strcmp(r.ResponseQuadrant, {'Q2', 'Q3'})), 'major', 'minor');
    r.ResponseDir = pick(any(strcmp(r.ResponseQuadrant, {'Q1', 'Q2'})), 'continue', 'reverse');
    r.ResponseFullTurns = floor(abs(rs) / 360);
    r.ResponseMatches = pick(strcmp(r.ResponseQuadrant, quadrant_of(sg * r.ExpectedByTarget_deg)), 'target', 'neither');
end
r.ResponseError_vsTarget_deg = NaN; r.ResponseError_deg = NaN; r.Action = 'no value'; r.Changed = '';
if isnan(turn), return; end
r.LandingQuadrant = quadrant_of(turn);
r.TypeByActual = pick(mod(turn, 360) < 180, 'standard', 'reflex');
r.NewResponse = wrapd(180 - sg * turn);
r.SizeByActual = pick(any(strcmp(r.LandingQuadrant, {'Q1', 'Q4'})), 'major', 'minor');
r.RespDirByActual = pick(sign(r.NewResponse) == sg, 'continue', 'reverse');
% response scores (physical trials): error against each expectation
if strcmp(r.TaskType, 'P') && ~isnan(r.ResponseRaw_deg)
    r.ResponseError_vsTarget_deg = wrapd(sg * r.TargetDeg + r.ResponseRaw_deg - 180) * sign(r.ExpectedByTarget_deg);
    r.ResponseError_deg = wrapd(sg * turn + r.ResponseRaw_deg - 180) * sign(r.NewResponse);
    okA = strcmp(r.ResponseQuadrant, quadrant_of(sg * r.NewResponse)); okT = strcmp(r.ResponseMatches, 'target');
    if okA && okT, r.ResponseMatches = 'both'; elseif okA, r.ResponseMatches = 'actual'; end
end
ch = {};
if ~strcmp(r.LandingQuadrant, r.Quadrant), ch{end + 1} = ['quadrant ' r.Quadrant '->' r.LandingQuadrant]; end
if ~strcmp(r.TypeByTarget, r.TypeByActual), ch{end + 1} = ['type ' r.TypeByTarget '->' r.TypeByActual]; end
if ~strcmp(r.SizeByTarget, r.SizeByActual), ch{end + 1} = ['size ' r.SizeByTarget '->' r.SizeByActual]; end
if ~strcmp(r.RespDirByTarget, r.RespDirByActual), ch{end + 1} = ['response ' r.RespDirByTarget '->' r.RespDirByActual]; end
r.Changed = strjoin(ch, '; ');
r.Action = pick(isempty(ch), 'keep', 'reclassify');
end

function e = enc_to_response(T, sg)
% per body (1 = head, 2 = torso): turn = yaw at first response sample - yaw at first encoding sample,
% % of that epoch tracked, and what the hybrid and head-torso offset need
FS = 50;
e = struct('turn', [NaN NaN], 'pct', [NaN NaN], 'dur', NaN, 'off', NaN, 'startH', NaN, 'endT', NaN, 'atLoss', NaN);
nm = {'Stationary%sTraceOne', 'EncodingRotate%sTrace', 'PassiveEncode%sTrace', 'Stationary%sTraceTwo', 'ResponseRotation%sTrace'};
S = {'Head', 'Torso'}; G = cell(1, 2);
for s = 1:2
    g = track(T, S{s}, nm);
    if isempty(g) || isempty(g.all{2}) || isempty(g.all{5}), continue; end
    G{s} = g;
    e0 = g.all{2}.t(1); r0 = g.all{5}.t(1);
    e.dur = g.all{2}.t(end) - e0;
    a = point_at(g, e0, true); b = point_at(g, r0, false);
    e.turn(s) = sg * (b - a);
    e.pct(s) = round(100 * mean(live_mask(g, (e0:1/FS:r0)')));
    if s == 1 && ~isnan(a)
        e.startH = mod(a, 360);
        v = g.y(live_mask(g, g.t) & g.t >= e0); if ~isempty(v), e.atLoss = sg * (v(end) - a); end
    end
    if s == 2 && ~isnan(b), e.endT = mod(b, 360); end
end
% head-torso offset: still period before encoding, else the passive period after it
if ~isempty(G{1}) && ~isempty(G{2})
    need = [25 0 13];
    for w = [1 3]
        P = G{1}.all{w}; if isempty(P), continue; end
        tu = (P.t(1):1/FS:P.t(end))'; tu = tu(live_mask(G{1}, tu) & live_mask(G{2}, tu));
        if numel(tu) >= need(w)
            e.off = cmeand(mod(wrapd(interp_hold(G{1}.t, G{1}.y, tu) - interp_hold(G{2}.t, G{2}.y, tu)), 360)); break
        end
    end
end
end

function v = point_at(G, t0, preferAfter)
% yaw at t0, or the nearest tracked sample within 0.5 s
v = NaN;
idx = find(live_mask(G, G.t) & abs(G.t - t0) <= 0.5);
if isempty(idx), return; end
d = G.t(idx) - t0;
[~, o] = sortrows([abs(d), (d < 0) == preferAfter]);
v = G.y(idx(o(1)));
end

function d = response_turn(T)
% raw yaw change: first response sample -> mean of the still period after it (torso, else head)
FS = 50; d = NaN;
nm = {'Stationary%sTraceTwo', 'ResponseRotation%sTrace', 'PausedResponseRotation%sTrace', 'PassiveProd%sTrace', 'Stationary%sTraceThree'};
for seg = {'Torso', 'Head'}
    G = track(T, seg{1}, nm);
    if isempty(G) || isempty(G.all{2}), continue; end
    a = point_at(G, G.all{2}.t(1), false);
    P = G.all{end}; tu = (P.t(1):1/FS:P.t(end))'; tu = tu(live_mask(G, tu));
    if ~isnan(a) && numel(tu) >= 25, d = mean(interp_hold(G.t, G.y, tu)) - a; return, end
end
end

function G = track(T, seg, nm)
% join traces, remove 180-deg flips, unwrap, find frozen stretches (x, z, yaw unchanged >= 0.25 s)
G = []; P = cell(1, numel(nm));
for k = 1:numel(nm)
    key = sprintf(nm{k}, seg);
    if isfield(T, key), P{k} = get_tr(T.(key)); end
end
have = ~cellfun(@isempty, P);
if ~have(1) || ~have(end) || ~any(have(2:end-1)), return; end
Q = P(have);
t = []; x = []; z = []; y = [];
for k = 1:numel(Q), t = [t; Q{k}.t]; x = [x; Q{k}.x]; z = [z; Q{k}.z]; y = [y; Q{k}.y]; end %#ok<AGROW>
[t, o] = sort(t); x = x(o); z = z(o); y = y(o);
[t, iu] = unique(t, 'first'); x = x(iu); z = z(iu); y = y(iu);
[tk, yu, keep] = clean_unwrap(t, y);
xk = x(keep); zk = z(keep); yk = y(keep);
same = [false; diff(xk) == 0 & diff(zk) == 0 & diff(yk) == 0];
dd = diff([0; same; 0]); st = find(dd == 1); en = find(dd == -1) - 1;
gaps = zeros(0, 2);
for k = 1:numel(st)
    if tk(en(k)) - tk(st(k) - 1) >= 0.25
        if en(k) < numel(tk), b = tk(en(k) + 1); else, b = Inf; end
        gaps(end + 1, :) = [tk(st(k) - 1) b]; %#ok<AGROW>
    end
end
G = struct('t', tk, 'y', yu, 'gaps', gaps); G.all = P;
end

function P = get_tr(tr)
P = [];
if isempty(tr) || ~isstruct(tr) || ~isfield(tr, 'time') || numel(tr.time) < 2, return; end
t = double(tr.time(:)); x = double(tr.x(:)); z = double(tr.z(:)); y = double(tr.yaw(:));
ok = ~isnan(t) & ~isnan(x) & ~isnan(z) & ~isnan(y);
[t, iu] = unique(t(ok), 'first'); x = x(ok); z = z(ok); y = y(ok);
if numel(t) < 2, return; end
P = struct('t', t, 'x', x(iu), 'z', z(iu), 'y', y(iu));
end

function [tk, yu, keep] = clean_unwrap(t, y)
n = numel(y); keep = true(n, 1); i = 1;
while i < n
    if abs(wrapd(y(i + 1) - y(i))) > 150
        j = i + 1;
        while j <= n && t(j) - t(i) <= 0.5 && abs(wrapd(y(j) - y(i))) >= 45, j = j + 1; end
        if j <= n && t(j) - t(i) <= 0.5, keep(i + 1:j - 1) = false; i = j; continue; end
    end
    i = i + 1;
end
tk = t(keep); yk = y(keep);
yu = yk(1) + [0; cumsum(wrapd(diff(yk)))];
end

function live = live_mask(G, tu)
g = false(size(tu));
for k = 1:size(G.gaps, 1), g = g | (tu > G.gaps(k, 1) & tu < G.gaps(k, 2)); end
live = ~g & tu >= G.t(1) & tu <= G.t(end);
end

function v = interp_hold(t, y, tu)
v = interp1(t, y, tu, 'linear');
v(tu < t(1)) = y(1); v(tu > t(end)) = y(end);
end

function q = quadrant_of(turn)
a = mod(turn, 360);
if a < 90, q = 'Q1'; elseif a < 180, q = 'Q2'; elseif a < 270, q = 'Q3'; else, q = 'Q4'; end
end

function s = pick(c, a, b)
if c, s = a; else, s = b; end
end

function m = cmeand(a), m = mod(atan2d(mean(sind(a)), mean(cosd(a))), 360); end
function w = wrapd(a), w = mod(a + 180, 360) - 180; end

function s = getstr(m, f)
s = '';
if isfield(m, f) && ~isempty(m.(f))
    if isnumeric(m.(f)), s = num2str(m.(f)); else, s = char(m.(f)); end
end
end

function A = cat_struct(A, b)
if isempty(A), A = b; return; end
fa = fieldnames(A); fb = fieldnames(b);
x = setdiff(fb, fa); for k = 1:numel(x), [A.(x{k})] = deal(NaN); end
x = setdiff(fa, fb); for k = 1:numel(x), b(1).(x{k}) = NaN; end
A = [A(:); orderfields(b(:), A)];
end
