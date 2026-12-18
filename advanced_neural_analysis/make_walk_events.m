function T = make_walk_events(pid, blocks)
% MAKE_WALK_EVENTS  Walks of one participant, in MEG samples. One script:
% Motive csv -> straight walks (new walk rules) -> A1-A9 position ->
% MEG samples through the Motive -> OPM hardware sync on T4.
%
%   make_walk_events('p001')          all blocks in the settings
%   make_walk_events('p003', 1:4)     only these blocks
%
% Walk detection and Motive gap filling are the functions of
% navigation_yaw_from_motive.m, copied unchanged to the bottom of this file
% (plus the new follow-up-walk rule). That script is not called.
%
% Timing: every walk is timed on the Motive clock and moved to the MEG clock
%     MEG sample = frame1 + round(Motive time (s) * fs)
% frame1 = sample where T4 goes up (Motive frame 1); if a block has no T4
% up-edge, frame1 = T4 down-edge - (Motive frames * fs / 120).
%
% Output columns, one row per walk (physical, navigation, imagined):
%   participant block trial attempt status class position
%   start_sample end_sample phase_on_sample phase_off_sample distance_m file
% position         A1-A9 where the participant stood at the end of navigation
%                  (= trial start position), or 'other'
% phase_on/off     trigger edges of the phase the walk belongs to:
%                  physical   = Physical Walk line (T6) up / down
%                  imagined   = Imagine Walk line up / down (T10, or T2 where
%                               the two lines are swapped - found per block)
%                  navigation = end of the A1/A2 pulse (else previous Open
%                               Eyes / sync / abort) -> next Close Eyes
% Samples are MATLAB/SPM sample numbers (first sample = 1).
%
% Reads only; writes one csv into cfg.out.

%% ===================== SETTINGS =====================
root = 'C:\Users\rashm\Documents\opm_pi';
work = fullfile(root,'participant_003','behavioural_rerun_20261211','all_participants','navigation_yaw_matlab');
cfg.phases = fullfile(work,'walk_phases_motive_clock.csv');   % phase times on the Motive clock
cfg.out    = fullfile(work,'meg_events');
P.p001 = struct('prep', fullfile(root,'participant_001','temporary','pipeline','HALO','preprocessed','prep_halo_p001_block%02d.mat'), ...
                'motive', fullfile(root,'participant_001','Behavioural_Data_001_01','Motive','excel sheet data'), 'blocks', 1:9);
P.p002 = struct('prep', fullfile(root,'participant_002','temporary','pipeline','HALO','preprocessed','prep_halo_p002_block%02d.mat'), ...
                'motive', fullfile(root,'participant_002','p002','Behavioural_Data_002','Motive','Motive CSV'), 'blocks', 1:9);
P.p003 = struct('prep', fullfile(root,'participant_003','temporary','pipeline','CAD','preprocessed','prep_cad_p003_block%02d.mat'), ...
                'motive', fullfile(root,'participant_003','MOTIVE','csv'), 'blocks', 1:9);
P.p004 = struct('prep', fullfile(root,'participant_004','temporary','pipeline','CAD','preprocessed','prep_cad_p004_block%02d.mat'), ...
                'motive', fullfile(root,'participant_004','MOTIVE','csv'), 'blocks', 1:9);
% Motive tracking and filling (as in navigation_yaw_from_motive)
cfg.useFilled = true;  cfg.minSource = 2;  cfg.minLen = 0.25;  cfg.fs = 120;
cfg.linkGap = 6;  cfg.spacingTol = 0.010;  cfg.maxBlind = 0.10;  cfg.maxTurnGap = 0.25;  cfg.maxSteep = 0.70;
% straight-walk rules (NEW: no time limit, 0.25 m, follow-up walks under 0.5 m -> 'extra')
cfg.speedMin = 0.10;  cfg.yawTol = 10;  cfg.minDur = 1/120;  cfg.speedWin = 0.5;  cfg.minDist = 0.25;  cfg.maxSide = 0.2;
cfg.keepDist = 0.5;
cfg.maxGap = 0.1;  cfg.maxGapShare = 0.25;  cfg.maxSpeed = 3;  cfg.maxYawRate = 1000;
% triggers and sync
cfg.trigThresh = 0.5;   % T lines are 0/1
cfg.navThresh  = 2;     % V, A1/A2 navigation pulse
cfg.tol        = 30;    % samples: lines rising this close together count as one event
cfg.standWin   = 0.5;   % s, end of navigation used for the standing position
%% ====================================================

pid = lower(pid);
if ~exist('ft_warning','file'), spm('defaults','eeg'); end   % SPM's FieldTrip parts, needed by spm_eeg_load
if nargin < 2 || isempty(blocks), blocks = P.(pid).blocks; end
Ph = read_phases(cfg.phases);
rows = {};
for b = blocks
    f = strrep(P.(pid).prep, '%02d', sprintf('%02d', b));   % (sprintf would read the \ in the path as escapes)
    if ~isfile(f), fprintf('%s block %d: no preprocessed file, skipped\n', pid, b); continue, end
    B   = load_block(motive_file(P.(pid).motive, b), cfg);           % Motive, filled
    ph  = Ph(strcmp({Ph.participant}, pid) & [Ph.block] == b);
    W   = block_walks(B, ph, pid, b, cfg);                            % walks, new rules
    pos = stand_positions(block_navigation(B, ph, pid, b, cfg), cfg); % A1-A9
    [X, fs] = meg_lines(f);
    [r, info] = block_rows(X, fs, B.n, to_cols(W), pos, cfg);
    [~, fn, ext] = fileparts(f);
    if ~isempty(r), r(:,end+1) = {[fn ext]}; end
    rows = [rows; r]; %#ok<AGROW>
    fprintf('%s block %d: %d walks | anchor %s, frame1 %d | Imagine Walk on %s | %d attempts\n', ...
        pid, b, size(r,1), info.anchor, info.frame1, info.imagLine, info.nAttempts);
end
names = {'participant','block','trial','attempt','status','class','position', ...
         'start_sample','end_sample','phase_on_sample','phase_off_sample','distance_m','file'};
if isempty(rows), warning('make_walk_events:none', 'No walks written for %s.', pid); T = []; return, end
T = cell2table(rows, 'VariableNames', names);
if ~exist(cfg.out,'dir'), mkdir(cfg.out); end
outFile = fullfile(cfg.out, sprintf('walk_events_meg_samples_%s.csv', pid));
writetable(T, outFile);
fprintf('Wrote %d walks to %s\n', height(T), outFile);
end

function [X, fs] = meg_lines(f)
% trigger and navigation lines of one preprocessed SPM file
D = spm_eeg_load(f);  fs = D.fsample;
nm = {'T2','T3','T4','T5','T6','T7','T8','T9','T10','A1','A2'};
for k = 1:numel(nm), X.(nm{k}) = D(D.indchannel(nm{k}), :, 1); end
end

function f = motive_file(folder, b)
d = dir(fullfile(folder, '*_neural.csv'));
for i = 1:numel(d)
    tok = regexp(d(i).name, '_0*(\d+)_neural', 'tokens', 'once');
    if ~isempty(tok) && str2double(tok{1}) == b, f = fullfile(folder, d(i).name); return, end
end
error('No Motive file for block %d in %s', b, folder);
end

function w = to_cols(W)
% walk struct array -> one column per field
w.participant = {W.participant}';  w.block = [W.block]';  w.class = {W.class}';
w.trial = [W.trial]';  w.attempt = [W.attempt]';  w.status = {W.status}';
w.start_s = [W.start_s]';  w.end_s = [W.end_s]';  w.distance_m = [W.distance_m]';
end

function pos = stand_positions(N, cfg)
% A1-A9 standing position at the end of each navigation period:
% median head x,z over the last cfg.standWin s of tracked frames, its angle
% around the room origin matched to the nearest of A1-A9 (15 deg apart);
% more than 7.5 deg beyond A1 or A9 = 'other'.
if isempty(N), pos = struct('participant',{{}},'block',[],'trial',[],'attempt',[],'position',{{}}); return, end
pos.participant = {N.participant}';  pos.block = [N.block]';
pos.trial = [N.trial]';  pos.attempt = [N.attempt]';  pos.position = cell(numel(N),1);
for i = 1:numel(N)
    t = N(i).time_s(:);  xyz = N(i).head_xyz;  src = N(i).head_source(:);
    ok = src >= cfg.minSource & ~isnan(xyz(:,1));
    pos.position{i} = 'other';
    if ~any(ok), continue, end
    tl  = max(t(ok));  sel = ok & t >= tl - cfg.standWin;
    x = median(xyz(sel,1));  z = median(xyz(sel,3));
    ang = mod(atan2(x, z)*180/pi, 360);
    k = 5 - (ang - 180)/15;
    if k >= 0.5 && k < 9.5, pos.position{i} = sprintf('A%d', round(k)); end
end
end

%% ------------------------------------------------------------------ one block
function [rows, info] = block_rows(X, fs, N, w, pos, cfg)
% T4 anchor: Motive frame 1
[r4, f4] = edges(X.T4 > cfg.trigThresh);
if ~isempty(r4), frame1 = r4(1); info.anchor = 'rise';
else,            frame1 = f4(end) - round(N*fs/cfg.fs); info.anchor = 'fall'; end
info.frame1 = frame1;
ev = trigger_events(X, cfg);
ce = ev.on(strcmp(ev.type,'T5'));                          % Close Eyes, one per attempt
% attempts in time order = (trial, attempt) sorted
ok = ~isnan(w.trial);
K  = unique([w.trial(ok) w.attempt(ok)], 'rows');
info.nAttempts = size(K,1);
if size(K,1) ~= numel(ce)
    warning('make_walk_events:attempts', '%d attempts in the walk table but %d Close Eyes triggers.', size(K,1), numel(ce));
end
% which line carries Imagine Walk here: the one that matches the Motive-clock imagined times
info.imagLine = imagine_line(ev, ce, K, w, frame1, fs);
rows = {};
use = find(ismember(w.class, {'navigation','physical','imagined'}));
for j = use(:)'
    i  = find(K(:,1) == w.trial(j) & K(:,2) == w.attempt(j));
    ss = frame1 + round(w.start_s(j)*fs);
    se = frame1 + round(w.end_s(j)*fs);
    lo = ce(i);  hi = inf;  if i < numel(ce), hi = ce(i+1); end
    switch w.class{j}
        case 'physical',  [on, off] = first_event(ev, 'T6', lo, hi);
        case 'imagined',  [on, off] = first_event(ev, info.imagLine, lo, hi);
        case 'navigation'
            k = find(ismember(ev.type, {'T7','sync','abort'}) & ev.on < ce(i), 1, 'last');
            on = 1;  if ~isempty(k), on = ev.off(k); end
            p = find(strcmp(ev.type,'nav') & ev.off > on & ev.off < ce(i), 1, 'first');
            if ~isempty(p), on = ev.off(p); end
            off = ce(i);
    end
    q = find(strcmp(pos.participant, w.participant{j}) & pos.block == w.block(j) & ...
             pos.trial == w.trial(j) & pos.attempt == w.attempt(j), 1);
    p = 'other';  if ~isempty(q), p = pos.position{q}; end
    rows(end+1,:) = {w.participant{j}, w.block(j), w.trial(j), w.attempt(j), w.status{j}, w.class{j}, p, ...
                     ss, se, on, off, w.distance_m(j)}; %#ok<AGROW>
end
if ~isempty(rows)
    [~, o] = sortrows(cell2mat(rows(:,8)));  rows = rows(o,:);
end
end

function L = imagine_line(ev, ce, K, w, frame1, fs)
% compare the Motive-clock imagined starts with T10-alone and T2-alone onsets
d = struct('T10', [], 'T2', []);
for j = find(strcmp(w.class,'imagined'))'
    i = find(K(:,1) == w.trial(j) & K(:,2) == w.attempt(j));
    if isempty(i) || i > numel(ce), continue, end
    lo = ce(i);  hi = inf;  if i < numel(ce), hi = ce(i+1); end
    s = frame1 + round(w.start_s(j)*fs);
    for c = {'T10','T2'}
        on = first_event(ev, c{1}, lo, hi);
        if ~isnan(on), d.(c{1})(end+1) = abs(s - on)/fs; end
    end
end
if isempty(d.T2) || (~isempty(d.T10) && median(d.T10) <= median(d.T2)), L = 'T10'; else, L = 'T2'; end
if median(d.(L)) > 1
    warning('make_walk_events:imagine', 'Imagined walks sit %.2f s from the nearest Imagine Walk trigger.', median(d.(L)));
end
end

function [on, off] = first_event(ev, type, lo, hi)
k = find(strcmp(ev.type, type) & ev.on >= lo & ev.on < hi, 1, 'first');
if isempty(k), on = NaN; off = NaN; else, on = ev.on(k); off = ev.off(k); end
end

%% ------------------------------------------------------------------ triggers
function ev = trigger_events(X, cfg)
% every trigger event: type (sync, abort, audio, T2..T10 alone, nav), on and off sample
L = {'T2','T3','T5','T6','T7','T8','T9','T10'};
R = zeros(0,3);                               % on, line index, off
for k = 1:numel(L)
    [r, f] = edges(X.(L{k}) > cfg.trigThresh);
    for i = 1:numel(r)
        e = f(find(f > r(i), 1));  if isempty(e), e = numel(X.(L{k})); end
        R(end+1,:) = [r(i) k e]; %#ok<AGROW>
    end
end
R = sortrows(R, 1);
ev.type = {};  ev.on = [];  ev.off = [];
i = 1;  haveSync = false;
while i <= size(R,1)
    j = i;  while j < size(R,1) && R(j+1,1) - R(i,1) <= cfg.tol, j = j + 1; end
    g  = R(i:j,:);  ks = setdiff(unique(L(g(:,2))), {'T3'});
    if numel(unique(g(:,2))) >= 5
        if haveSync, t = 'abort'; else, t = 'sync'; haveSync = true; end
        off = R(i,1);
    elseif numel(ks) == 2 && all(ismember({'T2','T10'}, ks))
        t = 'audio';  off = g(strcmp(L(g(:,2)),'T2'),3);  off = off(1);
    elseif numel(ks) == 1
        t = ks{1};  off = g(strcmp(L(g(:,2)),t),3);  off = off(1);
    else
        t = ['other:' strjoin(ks,'+')];  off = R(i,1);
    end
    ev.type{end+1,1} = t;  ev.on(end+1,1) = R(i,1);  ev.off(end+1,1) = off;
    i = j + 1;
end
[r1, f1] = edges(max(X.A1, X.A2) > cfg.navThresh);
for i = 1:numel(r1)
    e = f1(find(f1 > r1(i), 1));  if isempty(e), continue, end
    ev.type{end+1,1} = 'nav';  ev.on(end+1,1) = r1(i);  ev.off(end+1,1) = e;
end
[ev.on, o] = sort(ev.on);  ev.off = ev.off(o);  ev.type = ev.type(o);
end

function [r, f] = edges(x)
% up-edges = first high sample, down-edges = first low sample (1-based)
d = diff(double(x(:)'));
r = find(d == 1) + 1;  f = find(d == -1) + 1;
end


%% ==================================================================
%% Functions copied unchanged from navigation_yaw_from_motive.m
%% (Motive reading, marker gap filling, straight walks, navigation periods)
%% ==================================================================

function B = load_block(fn, cfg)
% positions, yaw and source of head (1) and torso (2) for every frame of one Motive file
[P, Q, L, U] = read_motive(fn); n = size(P,1);
X = L; if cfg.useFilled, X = name_points(L, U, cfg); end
B.n = n; B.pos = nan(n,3,2); B.yaw = nan(n,2); B.src = -ones(n,2); B.seen = false(n,8); B.label = false(n,8);
for b = 1:2
    ok = ~isnan(Q(:,1,b)); m = (b-1)*4+(1:4); p = P(:,:,b); q = Q(:,:,b); s = -ones(n,1); s(ok) = 4;
    if cfg.useFilled, [p, q, s] = rebuild(p, q, ok, layout(p, q, L(:,:,m)), X(:,:,m), cfg); end
    B.pos(:,:,b) = p; B.yaw(:,b) = yaw_of(q); B.src(:,b) = s;
end
for m = 1:8, B.seen(:,m) = ~isnan(X(:,1,m)); B.label(:,m) = ~isnan(L(:,1,m)); end
end

function W = block_walks(B, ph, p, k, cfg)
% straight walks (head or torso, overlaps merged) sorted by phase, plus the imagined epochs
n = B.n; on = false(n,1); fs = cfg.fs;
for b = 1:2
    use = B.src(:,b) >= cfg.minSource; x = B.pos(:,1,b); z = B.pos(:,3,b); y = B.yaw(:,b); x(~use) = NaN; z(~use) = NaN; y(~use) = NaN;
    R = straight_walks(x, z, y, cfg); for r = 1:size(R,1), on(R(r,1):R(r,2)) = true; end
end
[a, e] = runs(on); W = [];
mv = ph(~strcmp({ph.kind},'imagined'));
for r = 1:numel(a)
    t0 = (a(r)-1)/fs; t1 = e(r)/fs; share = max(0, min([mv.end_s],t1) - max([mv.start_s],t0)); [best, j] = max(share);
    if isempty(best) || best <= 0, q = blank_phase(); else, q = mv(j); end
    W = [W describe(B, a(r), e(r), q, p, k, cfg)]; %#ok<AGROW>
end
im = ph(strcmp({ph.kind},'imagined'));
for r = 1:numel(im)
    a1 = min(max(round(im(r).start_s*fs)+1,1),n); e1 = min(max(round(im(r).end_s*fs),a1),n);
    W = [W describe(B, a1, e1, im(r), p, k, cfg)]; %#ok<AGROW>
end
if ~isempty(W), [~,o] = sort([W.start_s]); W = W(o); end
% NEW RULE (added): in each trial/attempt the longest walk keeps its class;
% any other walk shorter than cfg.keepDist becomes 'extra'
for c = {'navigation','physical'}
    if isempty(W), break; end
    i = find(strcmp({W.class},c{1}));
    for j = i
        same = i([W(i).trial]==W(j).trial & [W(i).attempt]==W(j).attempt);
        [~,best] = max([W(same).distance_m]);
        if same(best) ~= j && ~(W(j).distance_m >= cfg.keepDist), W(j).class = 'extra'; end
    end
end
end

function w = describe(B, a, e, q, p, k, cfg)
fs = cfg.fs; w.participant = p; w.block = k; w.class = q.kind; w.trial = q.trial; w.attempt = q.attempt; w.status = q.status;
w.task_type = q.task_type; w.target_dist_m = q.target_dist_m; w.start_s = round((a-1)/fs*1000)/1000; w.end_s = round(e/fs*1000)/1000;
w.duration_s = round((e-a+1)/fs*1000)/1000; nm = {'head','torso'}; dirn = NaN; dist = NaN;
if ~strcmp(q.kind,'imagined')          % walking direction from whichever body was seen longer
    c = [sum(B.src(a:e,1)>=cfg.minSource) sum(B.src(a:e,2)>=cfg.minSource)]; [~,b] = max(c); f = a-1+find(B.src(a:e,b)>=cfg.minSource);
    if numel(f) > 1, d = B.pos(f(end),:,b)-B.pos(f(1),:,b); dist = hypot(d(1),d(3)); dirn = mod(atan2d(d(1),d(3)),360); end
end
w.distance_m = dist; w.walk_direction_deg = dirn;
for b = 1:2
    y = B.yaw(a:e,b); s = B.src(a:e,b); g = s >= cfg.minSource; v = y(g); m = cmean(v); d = wrap(v-m);
    w.([nm{b} '_yaw_mean_deg']) = m; w.([nm{b} '_yaw_start_deg']) = first(v); w.([nm{b} '_yaw_end_deg']) = last(v);
    if isempty(v), w.([nm{b} '_yaw_range_deg']) = NaN; w.([nm{b} '_yaw_sd_deg']) = NaN;
    else, w.([nm{b} '_yaw_range_deg']) = max(d)-min(d); w.([nm{b} '_yaw_sd_deg']) = std(d); end
    w.([nm{b} '_yaw_minus_walk_direction_deg']) = wrap(m-dirn);
    w.([nm{b} '_pct_motive']) = 100*mean(s==4); w.([nm{b} '_pct_filled']) = 100*mean(g & s<4); w.([nm{b} '_pct_missing']) = 100*mean(~g);
end
end

function N = block_navigation(B, ph, p, k, cfg)
% every navigation period with its tracks, for the viewer
q = ph(strcmp({ph.kind},'navigation')); N = []; if isempty(q), return; end
[~,o] = sort([q.start_s]); q = q(o);
for i = 1:numel(q)
    a = max(round(q(i).start_s*cfg.fs)+1,1); e = min(round(q(i).end_s*cfg.fs),B.n); f = a:e;
    r.participant = p; r.block = k; r.trial = q(i).trial; r.attempt = q(i).attempt; r.status = q(i).status; r.task_type = q(i).task_type;
    r.start_s = q(i).start_s; r.end_s = q(i).end_s; r.time_s = (f'-1)/cfg.fs;
    r.head_xyz = B.pos(f,:,1); r.torso_xyz = B.pos(f,:,2); r.head_yaw = B.yaw(f,1); r.torso_yaw = B.yaw(f,2);
    r.head_source = B.src(f,1); r.torso_source = B.src(f,2); r.marker_seen = B.seen(f,:); r.marker_labelled = B.label(f,:);
    N = [N r]; %#ok<AGROW>
end
end

%% ------------------------------------------------------------------ straight walks
function R = straight_walks(x, z, yaw, cfg)
% first and last frame of every straight walk of one body
R = zeros(0,2); fs = cfg.fs; nmin = round(cfg.minDur*fs); G = segments(x, z, yaw, cfg);
for i = 1:numel(G)
    f = G(i).f; sx = G(i).x; sz = G(i).z; u = G(i).u; real = G(i).real; n = numel(f); if n < nmin, continue; end
    h = round(cfg.speedWin*fs/2); k = (1:n)'; a = max(k-h,1); b = min(k+h,n); v = hypot(sx(b)-sx(a), sz(b)-sz(a))./((b-a)/fs);
    [s0, e0] = runs(v > cfg.speedMin);
    for j = 1:numel(s0)
        todo = [s0(j) e0(j)];
        while ~isempty(todo)            % longest steady stretch first, then what is left on either side
            a = todo(end,1); b = todo(end,2); todo(end,:) = []; if b-a+1 < nmin, continue; end
            [s, e] = longest_steady(u(a:b), cfg.yawTol); s = s+a-1; e = e+a-1; if e-s+1 < nmin, continue; end
            todo = [todo; a s-1; e+1 b]; %#ok<AGROW>
            if 1-mean(real(s:e)) > cfg.maxGapShare, continue; end
            dx = sx(e)-sx(s); dz = sz(e)-sz(s); D = hypot(dx,dz); if D < cfg.minDist, continue; end
            side = abs((x(f(s):f(e))-sx(s))*dz - (z(f(s):f(e))-sz(s))*dx)/D;
            if max(side) <= cfg.maxSide, R(end+1,:) = [f(s) f(e)]; end %#ok<AGROW>
        end
    end
end
end

function G = segments(x, z, yaw, cfg)
% continuous tracked stretches: short gaps filled, split at long gaps and at tracking jumps
fs = cfg.fs; mg = round(cfg.maxGap*fs); idx = find(~(isnan(x)|isnan(z)|isnan(yaw))); G = struct('f',{},'x',{},'z',{},'u',{},'real',{});
for pass = 1:4
    if numel(idx) < 2, return; end
    dt = diff(idx)/fs; step = hypot(diff(x(idx)),diff(z(idx)))./dt; trn = abs(wrap(diff(yaw(idx))))./dt;
    cut = find(diff(idx)-1 > mg | step > cfg.maxSpeed | trn > cfg.maxYawRate); s = [1; cut+1]; e = [cut; numel(idx)];
    keep = idx(e)-idx(s)+1 > mg;
    if all(keep) || pass == 4, break; end
    m = false(numel(idx),1); for j = find(keep)', m(s(j):e(j)) = true; end
    idx = idx(m);
end
for j = 1:numel(s)
    p = idx(s(j):e(j)); if numel(p) < 2, continue; end
    f = (p(1):p(end))'; g.f = f; g.x = interp1(p,x(p),f); g.z = interp1(p,z(p),f); g.u = interp1(p,unwrap(yaw(p)*pi/180)*180/pi,f);
    g.real = false(numel(f),1); g.real(p-p(1)+1) = true; G(end+1) = g; %#ok<AGROW>
end
end

function [s, e] = longest_steady(u, tol)
% longest window in which max - min <= 2*tol
n = numel(u); hi = zeros(n,1); lo = zeros(n,1); h1 = 1; h2 = 0; l1 = 1; l2 = 0; a = 1; s = 1; e = 0;
for k = 1:n
    while h2 >= h1 && u(hi(h2)) <= u(k), h2 = h2-1; end
    while l2 >= l1 && u(lo(l2)) >= u(k), l2 = l2-1; end
    h2 = h2+1; hi(h2) = k; l2 = l2+1; lo(l2) = k;
    while u(hi(h1))-u(lo(l1)) > 2*tol
        a = a+1; if hi(h1) < a, h1 = h1+1; end
        if lo(l1) < a, l1 = l1+1; end
    end
    if k-a+1 > e-s+1, s = a; e = k; end
end
end

%% ------------------------------------------------------------------ naming unlabelled markers
function X = name_points(L, U, cfg)
% X: frames x 3 x 8 (head 1-4, torso 1-4). U: frame, column, x, y, z of every unlabelled point
X = L; n = size(L,1); if isempty(U), return; end
U = sortrows(U,[2 1]); st = [true; diff(U(:,2))~=0 | diff(U(:,1))>1]; i0 = find(st); i1 = [i0(2:end)-1; size(U,1)];
f0 = U(i0,1); f1 = U(i1,1); nt = numel(i0); vis = squeeze(~isnan(L(:,1,:)));
fw = link(L, U, i0, i1, f0, f1, vis, cfg.linkGap, 1);
bw = link(L, U, i0, i1, f0, f1, vis, cfg.linkGap, -1);
[~,o] = sort(f0);
for i = o'                                    % both directions must agree, or only one has an answer
    a = fw(i); b = bw(i); if (a==0 && b==0) || (a>0 && b>0 && a~=b), continue; end
    m = max(a,b); f = U(i0(i):i1(i),1); g = isnan(X(f,1,m)); r = i0(i)-1+find(g); X(f(g),:,m) = U(r,3:5);
end
end

function id = link(L, U, i0, i1, f0, f1, vis, gap, way)
n = size(L,1); X = L; id = zeros(numel(i0),1);
if way > 0, [~,o] = sort(f0); else, [~,o] = sort(-f1); end
for i = o'
    r = i0(i):i1(i); f = U(r,1);
    if way > 0, a = f(1); x = U(r(1),3:5); else, a = f(end); x = U(r(end),3:5); end
    best = Inf; nv = sum(vis(f,:),1)/numel(f);
    for m = 1:8
        if nv(m) > .2, continue; end
        for d = 1:gap                         % last place this marker was seen, up to 50 ms back
            g = a-way*d; if g < 1 || g > n, break; end
            if ~isnan(X(g,1,m))
                t = sqrt(sum((X(g,:,m)-x).^2)); if t < .012+.012*d && t < best, best = t; id(i) = m; end
                break
            end
        end
    end
    if id(i) > 0, m = id(i); g = isnan(X(f,1,m)); X(f(g),:,m) = U(r(g),3:5); end
end
end

%% ------------------------------------------------------------------ rebuilding a body from its markers
function M = layout(p, q, L)
% marker positions (4 x 3) in the body's own frame, median over the frames Motive solved
ok = find(~isnan(q(:,1))); M = nan(4,3); if isempty(ok), return; end
R = quat2mat(q(ok,:));
for m = 1:4
    d = L(ok,:,m)-p(ok,:);
    for c = 1:3, v = d(:,1).*R(:,1,c)+d(:,2).*R(:,2,c)+d(:,3).*R(:,3,c); v = v(~isnan(v)); if ~isempty(v), M(m,c) = median(v); end, end
end
end

function [P, Q, src] = rebuild(P, Q, ok, M, X, cfg)
% P, Q: Motive's position and quaternion; M: layout; X: named markers (frames x 3 x 4)
n = numel(ok); src = -ones(n,1); src(ok) = 4; P0 = P; Q0 = Q; blind = cfg.maxBlind*cfg.fs; [a0, e0] = runs(~ok);
anyseen = any(~isnan(reshape(X(:,1,:),n,4)),2);
for r = 1:numel(a0)
    u = a0(r); w = e0(r); N = w-u+1; has0 = u > 1; has1 = w < n; if ~(has0 || has1), continue; end
    if ~any(anyseen(u:w)) && N > blind, continue; end
    use = cell(N,1); k = zeros(N,1); x = permute(X(u:w,:,:),[3 2 1]);
    for i = 1:N, if anyseen(u+i-1), use{i} = usable(M, x(:,:,i), cfg.spacingTol); k(i) = numel(use{i}); end, end
    if ~any(k) && N > blind, continue; end
    if has0, qa = sweep(M, x, use, k, quat2one(Q0(u-1,:)), 1:N, cfg.spacingTol); end
    if has1, qb = sweep(M, x, use, k, quat2one(Q0(w+1,:)), N:-1:1, cfg.spacingTol); end
    if has0 && has1, q = slerp(qa, qb, (1:N)'/(N+1)); elseif has0, q = qa; else, q = qb; end
    R = quat2mat(q); p = nan(N,3); steep = zeros(N,1);
    for i = find(k>0)'
        v = use{i}; Ri = reshape(R(i,:,:),3,3); p(i,:) = mean(x(v,:,i)-M(v,:)*Ri',1);
        if numel(v) == 2, d = x(v(2),:,i)-x(v(1),:,i); steep(i) = abs(d(2))/norm(d); end
    end
    s = -ones(N,1); s(k>=1) = 1; s(k==2 & steep<=cfg.maxSteep) = 2; s(k>=3) = 3;
    g = [has0; s>=2; has1];                   % one marker: rotation is bridged only over a short stretch
    [a, e] = runs(s<2); for j = 1:numel(a), if e(j)-a(j)+1 > cfg.maxTurnGap*cfg.fs || ~(g(a(j)) && g(e(j)+2)), s(a(j):e(j)) = -1; end, end
    full = [nan(1,3); p; nan(1,3)]; if has0, full(1,:) = P0(u-1,:); end, if has1, full(end,:) = P0(w+1,:); end
    [a, e] = runs(k==0);                      % no marker at all: short holes only, on a straight line
    for j = 1:numel(a)
        A = a(j); E = e(j); m = E-A+1; before = g(A) || (A>1 && s(A-1)>=1); after = g(E+2) || (E<N && s(E+1)>=1);
        if m <= blind && before && after && ~any(isnan([full(A,:) full(E+2,:)]))
            h = (1:m)'/(m+1); p(A:E,:) = (1-h)*full(A,:)+h*full(E+2,:); s(A:E) = 0;
        else, s(A:E) = -1;
        end
    end
    f = find(s>=0); P(u-1+f,:) = p(f,:); Q(u-1+f,:) = q(f,:); src(u:w) = s;
end
end

function v = usable(M, x, tol)
% markers that are seen and whose spacing fits the layout
v = find(~isnan(x(:,1)) & ~isnan(M(:,1)))'; if numel(v) < 2, return; end
good = []; bad = false;
for a = 1:numel(v)-1
    for b = a+1:numel(v)
        i = v(a); j = v(b);
        if abs(norm(x(i,:)-x(j,:))-norm(M(i,:)-M(j,:))) < tol, if isempty(good), good = [i j]; end, else, bad = true; end
    end
end
if bad, v = good; end
end

function q = sweep(M, x, use, k, R, order, tol)
% carries the rotation through the gap, correcting it with every pair or triple of markers
q = zeros(numel(k),4);
for i = order
    v = use{i};
    if k(i) >= 3
        A = M(v,:); Bm = x(v,:,i); A = A-ones(k(i),1)*mean(A,1); Bm = Bm-ones(k(i),1)*mean(Bm,1); [S1,~,V] = svd(A'*Bm);
        Rn = V*diag([1 1 sign(det(V*S1'))])*S1'; e = A*Rn'-Bm; if sqrt(mean(sum(e.^2,2))) < tol, R = Rn; end
    elseif k(i) == 2
        a = R*(M(v(2),:)-M(v(1),:))'; b = (x(v(2),:,i)-x(v(1),:,i))'; a = a/norm(a); b = b/norm(b); c = a'*b;
        if c > -.999
            w = [a(2)*b(3)-a(3)*b(2); a(3)*b(1)-a(1)*b(3); a(1)*b(2)-a(2)*b(1)];
            K = [0 -w(3) w(2); w(3) 0 -w(1); -w(2) w(1) 0]; R = (eye(3)+K+K*K/(1+c))*R;
        end
    end
    q(i,:) = mat2quat(R);
end
end

%% ------------------------------------------------------------------ rotations (quaternions are x y z w)
function R = quat2mat(q)
x = q(:,1); y = q(:,2); z = q(:,3); w = q(:,4); R = zeros(size(q,1),3,3);
R(:,1,1) = 1-2*(y.^2+z.^2); R(:,1,2) = 2*(x.*y-z.*w); R(:,1,3) = 2*(x.*z+y.*w);
R(:,2,1) = 2*(x.*y+z.*w); R(:,2,2) = 1-2*(x.^2+z.^2); R(:,2,3) = 2*(y.*z-x.*w);
R(:,3,1) = 2*(x.*z-y.*w); R(:,3,2) = 2*(y.*z+x.*w); R(:,3,3) = 1-2*(x.^2+y.^2);
end

function R = quat2one(q), R = reshape(quat2mat(q),3,3); end

function q = mat2quat(R)
t = [R(1,1)-R(2,2)-R(3,3), R(2,2)-R(1,1)-R(3,3), R(3,3)-R(1,1)-R(2,2), R(1,1)+R(2,2)+R(3,3)]; [m,i] = max(t); s = 2*sqrt(1+m);
if i == 4, q = [(R(3,2)-R(2,3))/s, (R(1,3)-R(3,1))/s, (R(2,1)-R(1,2))/s, s/4];
elseif i == 1, q = [s/4, (R(1,2)+R(2,1))/s, (R(1,3)+R(3,1))/s, (R(3,2)-R(2,3))/s];
elseif i == 2, q = [(R(1,2)+R(2,1))/s, s/4, (R(2,3)+R(3,2))/s, (R(1,3)-R(3,1))/s];
else, q = [(R(1,3)+R(3,1))/s, (R(2,3)+R(3,2))/s, s/4, (R(2,1)-R(1,2))/s];
end
q = q/norm(q);
end

function q = slerp(a, b, f)
c = sum(a.*b,2); s = sign(c); s(s==0) = 1; b = b.*[s s s s]; t = acos(min(max(abs(c),-1),1)); sn = sin(t); near = sn < 1e-6; sn(near) = 1;
wa = sin((1-f).*t)./sn; wb = sin(f.*t)./sn; wa(near) = 1-f(near); wb(near) = f(near);
q = a.*[wa wa wa wa]+b.*[wb wb wb wb]; m = sqrt(sum(q.^2,2)); q = q./[m m m m];
end

function y = yaw_of(q), y = mod(atan2(2*(q(:,4).*q(:,2)+q(:,1).*q(:,3)), 1-2*(q(:,1).^2+q(:,2).^2))*180/pi, 360); end
function d = wrap(d), d = mod(d+180,360)-180; end
function m = cmean(y), if isempty(y), m = NaN; else, m = mod(atan2(mean(sin(y*pi/180)),mean(cos(y*pi/180)))*180/pi,360); end, end
function v = first(x), if isempty(x), v = NaN; else, v = x(1); end, end
function v = last(x), if isempty(x), v = NaN; else, v = x(end); end, end
function [a, e] = runs(m), d = diff([0; double(m(:)); 0]); a = find(d==1); e = find(d==-1)-1; end

%% ------------------------------------------------------------------ files
function [P, Q, L, U] = read_motive(fn)
% Reads only the filled cells that are needed, in pieces: p001 files have about 3000 columns, nearly all empty.
fid = fopen(fn,'r'); if fid < 0, error('Cannot open %s', fn); end
H = cell(7,1); for i = 1:7, H{i} = strrep(fgetl(fid),'"',''); end
sp = @(s) regexp(strrep(s,char(13),''),',','split'); ty = sp(H{3}); nm = sp(H{4}); ms = sp(H{6}); ax = sp(H{7}); nc = numel(ty);
col = @(t,name,m,a) find(strcmp(ty,t) & strcmp(nm,name) & strcmp(ms,m) & strcmp(ax,a),1);
bd = {'head','torso'}; A = 'XYZW'; c = zeros(1,38);     % 1-6 positions, 7-14 quaternions, 15-38 markers
for b = 1:2
    for a = 1:3, c((b-1)*3+a) = col('Rigid Body',bd{b},'Position',A(a)); end
    for a = 1:4, c(6+(b-1)*4+a) = col('Rigid Body',bd{b},'Rotation',A(a)); end
    for m = 1:4, for a = 1:3, j = col('Marker',sprintf('%s:Marker%d',bd{b},m),'Position',A(a)); if ~isempty(j), c(14+(b-1)*12+(m-1)*3+a) = j; end, end, end
end
ux = find(strcmp(ty,'Marker') & strncmp(nm,'Unlabeled',9) & strcmp(ms,'Position') & strcmp(ax,'X'));
slot = zeros(nc,1); slot(c(c>0)) = find(c>0); ucol = zeros(nc,1); for a = 0:2, ucol(ux+a) = (1:numel(ux))*3-2+a; end
want = slot > 0 | ucol > 0; D = {}; V = {}; row = 0; rest = zeros(0,1,'uint8');
while true
    new = fread(fid,2^23,'*uint8'); t = [rest; new]; if isempty(t), break; end
    if numel(new) < 2^23 && t(end) ~= 10, t(end+1) = 10; end %#ok<AGROW>
    j = find(t==10,1,'last'); if isempty(j), rest = t; continue; end
    rest = t(j+1:end); t = t(1:j); t(t==13) = []; E = find(t==44 | t==10);
    if mod(numel(E),nc) ~= 0, fclose(fid); error('Unexpected number of columns in %s', fn); end
    nr = numel(E)/nc; S = [1; E(1:end-1)+1]; g = repmat(want,nr,1) & E > S; S = S(g); E = E(g);
    k = zeros(numel(t)+1,1,'int8'); k(S) = 1; k(E+1) = k(E+1)-1; t = t(cumsum(double(k(1:end-1)))>0); t(t==44 | t==10) = 32;
    v = sscanf(char(t'),'%f'); g = find(g); cc = mod(g-1,nc)+1; rr = (g-cc)/nc+1; if numel(v) ~= numel(g), fclose(fid); error('Cannot read %s', fn); end
    d = nan(nr,38); i = slot(cc) > 0; d(sub2ind(size(d),rr(i),slot(cc(i)))) = v(i); D{end+1,1} = d; %#ok<AGROW>
    i = ucol(cc) > 0; V{end+1,1} = [row+rr(i) ucol(cc(i)) v(i)]; row = row+nr; %#ok<AGROW>
end
fclose(fid); D = cell2mat(D); n = size(D,1);
P = permute(reshape(D(:,1:6),n,3,2),[1 2 3]); Q = reshape(D(:,7:14),n,4,2); L = reshape(D(:,15:38),n,3,8);
V = cell2mat(V); U = zeros(0,5);
if ~isempty(V), V = V(mod(V(:,2)-1,3)<3,:); u = V(mod(V(:,2)-1,3)==0,:); U = [u(:,1) (u(:,2)+2)/3 u(:,3) V(mod(V(:,2)-1,3)==1,3) V(mod(V(:,2)-1,3)==2,3)]; end
end

function Ph = read_phases(fn)
% participant,block,trial,attempt,status,task_type,target_dist_m,kind,start_s,end_s
fid = fopen(fn,'r'); if fid < 0, error('Cannot find %s. Check cfg.phases in the settings.', fn); end
fgetl(fid); C = textscan(fid,'%s %f %f %f %s %s %f %s %f %f','Delimiter',','); fclose(fid);
Ph = struct('participant',C{1},'block',num2cell(C{2}),'trial',num2cell(C{3}),'attempt',num2cell(C{4}),'status',C{5},'task_type',C{6}, ...
    'target_dist_m',num2cell(C{7}),'kind',C{8},'start_s',num2cell(C{9}),'end_s',num2cell(C{10}))';
end

function q = blank_phase()
q = struct('participant','','block',NaN,'trial',NaN,'attempt',NaN,'status','','task_type','','target_dist_m',NaN,'kind','other','start_s',NaN,'end_s',NaN);
end
