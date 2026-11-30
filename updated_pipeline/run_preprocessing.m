clearvars; close all

%% ===================== SETTINGS =====================
RUN.participants = {'P001'};     % e.g. {'P001','P002'}, or 'all'
RUN.blocks       = [];           % [] = every block of each participant (n_blocks in config.m)
RUN.geometry     = 'HALO';       % 'CAD' (p.cad_tsv) | 'HALO' (p.halo_tsv)

RUN.overwrite    = false;        % false = skip blocks whose final prep file already exists
RUN.saveFinal    = true;         % true = save ONLY the final preprocessed file; false = save nothing
RUN.pause        = false;        % true = wait for Enter after each step (to look at the PSDs)
RUN.keepFigures  = false;        % false = close each step's figures once the block is done

%% ===================== SET-UP =====================
addpath('C:/Users/rashm/Documents/spm/')
addpath('C:/Users/rashm/Documents/neural_analysis')
spm('defaults', 'eeg')

% safety: make sure step1 can write to the temp folder BEFORE anything runs,
% otherwise it would overwrite the conversion next to your .lvm
assert(contains(fileread(which('step1_import_badchannels')), 'outDir'), ...
    ['step1_import_badchannels.m does not use outDir yet - add the 3 outDir lines ' ...
     'right after "S.lead = 0;" first, so nothing is written next to your data.']);

RUN.cfgAll = config();
if ischar(RUN.participants) && strcmpi(RUN.participants, 'all')
    RUN.participants = fieldnames(RUN.cfgAll.participants)';
end
assert(ismember(RUN.geometry, {'CAD', 'HALO'}), 'RUN.geometry must be CAD or HALO.');

%% ===================== CHECKS (before anything runs) =====================
% every file each selected participant needs, so nothing stops half-way
RUN.problems = {};
for ip = 1:numel(RUN.participants)
    pid = RUN.participants{ip};
    assert(isfield(RUN.cfgAll.participants, pid), 'Unknown participant %s (not in config.m).', pid);
    ps  = RUN.cfgAll.participants.(pid);
    need = {};                                                  % {label, path, isFolder}
    need(end+1, :) = {'data_dir',  ps.data_dir,  true};
    need(end+1, :) = {'behav_dir', ps.behav_dir, true};
    if strcmp(RUN.geometry, 'CAD')
        need(end+1, :) = {'cad_tsv',  ps.cad_tsv,  false};
    else
        need(end+1, :) = {'halo_tsv', ps.halo_tsv, false};
    end
    b = RUN.blocks;  if isempty(b), b = 1:ps.n_blocks; end
    if any(b > ps.n_blocks)
        RUN.problems{end+1} = sprintf('%s: block(s) %s above n_blocks = %d', pid, mat2str(b(b > ps.n_blocks)), ps.n_blocks);
    end
    if isempty(ps.dropped_channels)
        warning('%s: dropped_channels is empty in config.m - no channels will be dropped.', pid);
    end
    for k = 1:size(need, 1)
        if isempty(need{k, 2})
            RUN.problems{end+1} = sprintf('%s: %s is not set in config.m', pid, need{k, 1});
        elseif need{k, 3} && ~isfolder(need{k, 2})
            RUN.problems{end+1} = sprintf('%s: %s folder not found: %s', pid, need{k, 1}, need{k, 2});
        elseif ~need{k, 3} && ~isfile(need{k, 2})
            RUN.problems{end+1} = sprintf('%s: %s file not found: %s', pid, need{k, 1}, need{k, 2});
        end
    end
end
if ~isempty(RUN.problems)
    error('Nothing was run. Fix these in config.m first:\n  %s', strjoin(RUN.problems, '\n  '));
end
clear pid ps need b k

%% ===================== RUN =====================
prep = [];
for ip = 1:numel(RUN.participants)
    RUN.pid = RUN.participants{ip};
    RUN.cfg = config(RUN.pid);
    RUN.ps  = RUN.cfg.participant;
    fprintf('\n#################### %s ####################\n', RUN.pid);
    if ~isfolder(RUN.ps.out_dir), mkdir(RUN.ps.out_dir); end

    %% ---------- preprocessing (steps 1-4 per block) ----------
    if strcmp(RUN.geometry, 'CAD'), RUN.positions = RUN.ps.cad_tsv; else, RUN.positions = RUN.ps.halo_tsv; end
    RUN.tag      = lower(RUN.geometry);
    RUN.finalDir = fullfile(RUN.ps.out_dir, RUN.geometry, 'preprocessed');   % CAD and HALO kept apart
    if ~isfolder(RUN.finalDir), mkdir(RUN.finalDir); end
    RUN.blockList = RUN.blocks;  if isempty(RUN.blockList), RUN.blockList = 1:RUN.ps.n_blocks; end
    fprintf('Geometry %s: %s\n', RUN.geometry, RUN.positions);

    for ib = 1:numel(RUN.blockList)
        % the variables steps 1-4 read
        subj          = RUN.ps.subj;
        blockNum      = RUN.blockList(ib);
        positionsFile = RUN.positions;

        finalFile = fullfile(RUN.finalDir, sprintf('prep_%s_%s_block%02d.mat', RUN.tag, subj, blockNum));
        if RUN.saveFinal && isfile(finalFile) && ~RUN.overwrite
            fprintf('\n%s block %d: already done, skipped (%s)\n', RUN.pid, blockNum, finalFile);
            continue
        end
        fprintf('\n==================== %s  block %d ====================\n', RUN.pid, blockNum);

        outDir = fullfile(tempdir, sprintf('opm_prep_%s_b%02d_%s', subj, blockNum, datestr(now, 'yyyymmdd_HHMMSS')));
        mkdir(outDir);

        fprintf('\n---------- STEP 1: import + PSD before cleaning ----------\n');
        step1_import_badchannels
        assert(strcmpi(normPath(D.path), normPath(outDir)), ...
            'step1 wrote to %s instead of the temp folder - stopping.', D.path);
        pauseStep(RUN.pause, 'STEP 2 (drop bad channels)');

        fprintf('\n---------- STEP 2: drop bad channels ----------\n');
        step2_psdcheck
        cleanTemp(outDir, {D});
        pauseStep(RUN.pause, 'STEP 3 (trial structure + filtering)');

        fprintf('\n---------- STEP 3: trial structure + notch + bandpass ----------\n');
        step3_filter_psd
        cleanTemp(outDir, {fD});
        pauseStep(RUN.pause, 'STEP 4 (AMM)');

        fprintf('\n---------- STEP 4: AMM ----------\n');
        step4_amm_psd
        cleanTemp(outDir, {fD});

        % keep the results
        res = struct();
        res.participant       = RUN.pid;
        res.subj              = subj;
        res.block             = blockNum;
        res.geometry          = RUN.geometry;
        res.lvmFile           = lvmFile;
        res.positionsFile     = positionsFile;
        res.droppedChans      = droppedChans;
        res.badChans          = badChans;
        res.nMEG              = numel(indchantype(fD, 'MEG'));
        res.fsample           = fD.fsample;
        res.trl               = trl;
        res.conditionlabels   = conditionlabels;
        res.trial_status      = trial_status;
        res.trial_meta        = trial_meta;
        res.timeRelSec        = timeRelSec;
        res.t_zero            = t_zero;
        res.trial_end_samples = trial_end_samples;
        res.audio_events      = audio_events;
        res.navigation_events = navigation_events;

        % save ONLY the final file; the temp folder is always deleted
        if RUN.saveFinal
            Dfinal = copy(fD, finalFile);                       % writes .mat + .dat to finalDir
            res.finalFile = fullfile(Dfinal.path, Dfinal.fname);
            fprintf('\nFinal preprocessed file saved: %s\n', res.finalFile);
            clear Dfinal
        else
            res.finalFile = '';
        end
        clear D fD
        rmdir(outDir, 's');                                     % temp folder ALWAYS deleted
        fprintf('Temporary files deleted.\n');
        if ~RUN.keepFigures, close all, end

        if isempty(prep), prep = res; else, prep(end+1) = res; end %#ok<SAGROW>

        if ib < numel(RUN.blockList)
            pauseStep(RUN.pause, sprintf('the NEXT BLOCK (%d)', RUN.blockList(ib + 1)));
        end
    end
end

%% ===================== SUMMARY =====================
fprintf('\n===================== SUMMARY =====================\n');
for k = 1:numel(prep)
    fprintf('%s block %d (%s): %d MEG channels (dropped %d, bad %d) | %d phase events | %d audio | %d navigation\n', ...
        prep(k).participant, prep(k).block, prep(k).geometry, prep(k).nMEG, numel(prep(k).droppedChans), ...
        numel(prep(k).badChans), size(prep(k).trl, 1), numel(prep(k).audio_events), numel(prep(k).navigation_events));
    if ~isempty(prep(k).finalFile), fprintf('         saved: %s\n', prep(k).finalFile); end
end
fprintf('\nResults are in the variable "prep" (NOT saved). To keep them:\n  save(''prep_results.mat'', ''prep'')\n');


%% ===================== LOCAL FUNCTIONS =====================
function pauseStep(doPause, nextWhat)
if doPause
    input(sprintf('\n>>> Check the plot. Press Enter to continue to %s (Ctrl+C to stop) ', nextWhat), 's');
end
end

function cleanTemp(outDir, keepObjs)
% delete every SPM dataset in the temp folder except the ones still needed
keepNames = cellfun(@(o) o.fname, keepObjs, 'UniformOutput', false);
m = dir(fullfile(outDir, '*.mat'));
for k = 1:numel(m)
    if ~any(strcmpi(m(k).name, keepNames))
        [~, n] = fileparts(m(k).name);
        delete(fullfile(outDir, m(k).name));
        if isfile(fullfile(outDir, [n '.dat'])), delete(fullfile(outDir, [n '.dat'])); end
    end
end
end

function p = normPath(p)
% compare folders regardless of slash direction / trailing slash
p = lower(strrep(char(p), '/', '\'));
if endsWith(p, '\'), p = p(1:end-1); end
end
