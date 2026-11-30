clearvars

addpath('C:/Users/rashm/Documents/spm/')
spm('defaults','EEG')
addpath(fullfile(spm('dir'), 'toolbox', 'MEEGtools'))

pid       = '001';
rootDir   = 'C:/Users/rashm/Documents/opm_pi';
pDir      = fullfile(rootDir, ['participant_' pid]);
neuralFmt = 'P_%s_%s_neural_array1.lvm';
openEyes  = 'T7';
exclude   = {'T3'};   % T3 = Master Sync: if it pulses continuously it would always be "next" after Open Eyes and mask the nav channel. Check with numel(on{strcmp(lbl(trig),'T3')}): hundreds+ = keep excluded; one/few = set exclude = {};
minLag    = 0.005;
followWin = 10;
flatTol   = 0.01;

mf = dir(fullfile(pDir, '**', '*_MasterData.mat'));
bn = arrayfun(@(f) str2double(regexp(f.name, '^P\d+_(\d+)_', 'tokens', 'once')), mf);
[bn, o] = sort(bn);
mf = mf(o);

blk = '';
for i = 1:numel(mf)
    S = load(fullfile(mf(i).folder, mf(i).name));
    if any(contains(string({S.MasterData.Status}), 'reject', 'IgnoreCase', true))
        blk = sprintf('%03d', bn(i));
        break
    end
end
if isempty(blk)
    fprintf('No rejected trials present.\n');
    blk = '001';
end

nf = dir(fullfile(pDir, '**', sprintf(neuralFmt, pid, blk)));
assert(~isempty(nf), 'Neural file not found: %s', sprintf(neuralFmt, pid, blk))
D = spm_opm_create(struct('data', fullfile(nf(1).folder, nf(1).name)));

t    = D.time;
lbl  = D.chanlabels;
lbl  = lbl(:)';
trig = union(find(~cellfun(@isempty, regexp(lbl, '^[TS]\d+$', 'once'))), indchantype(D, 'TRIG'));
trig = trig(:)';

on = cell(size(trig));
for k = 1:numel(trig)
    x = D(trig(k), :, 1);
    d = abs(x - median(x));
    if max(d) < flatTol, continue, end
    h = d > max(5 * 1.4826 * median(d), 0.1 * max(d));
    on{k} = t(diff([false h]) == 1);
end

oe   = on{strcmp(lbl(trig), openEyes)};
cand = find(~ismember(lbl(trig), [{openEyes}, exclude]));
cnt  = zeros(size(trig));
for j = 1:numel(oe)
    best = inf; bk = 0;
    for k = cand
        e = on{k}(find(on{k} > oe(j) + minLag & on{k} <= oe(j) + followWin, 1));
        if ~isempty(e) && e < best, best = e; bk = k; end
    end
    if bk, cnt(bk) = cnt(bk) + 1; end
end

[~, o] = sort(cnt, 'descend');
nav = lbl(trig(o(cnt(o) > 0)));
fprintf('nav_channels = [%s]\n', strjoin(strcat('(', nav, ')'), ', '));
