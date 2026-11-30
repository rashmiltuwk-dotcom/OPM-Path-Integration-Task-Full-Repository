%% step1_import_badchannels.m
% Finds this participant's block .lvm (searching data_dir and its subfolders),
% imports it with spm_opm_create and plots the PSD before any cleaning.
% Run through run_preprocessing.m, which sets subj and blockNum.

spm('defaults', 'eeg')
addpath(fullfile(spm('dir'), 'toolbox', 'MEEGtools'))
addpath(fullfile(spm('dir'), 'toolbox', 'DAiSS'))
addpath(fullfile(spm('dir'), 'external', 'fieldtrip'))
ft_defaults

%% Participant and block come from run_preprocessing.m (nothing to edit here)
if ~exist('subj', 'var') || ~exist('blockNum', 'var')
    error('step1:notSet', 'subj and blockNum are not set. Run this through run_preprocessing.m.');
end
cfg = config(upper(subj));   % settings for THIS participant ('p002' -> config('P002'))

%% Search cfg.root RECURSIVELY for the .lvm file matching this subject + block
allLvmFiles = dir(fullfile(cfg.root, '**', '*.lvm'));
if isempty(allLvmFiles)
    error('step1:noLvmFiles', 'No .lvm files found anywhere under cfg.root: %s', cfg.root);
end

matchIdx = [];
parseErrors = {};
for f = 1:numel(allLvmFiles)
    candidate = fullfile(allLvmFiles(f).folder, allLvmFiles(f).name);
    try
        [thisSubj, thisBlock] = parse_subject_block(candidate);
        if strcmpi(thisSubj, subj) && thisBlock == blockNum
            matchIdx(end+1) = f; %#ok<AGROW>
        end
    catch ME
        parseErrors{end+1} = sprintf('%s (%s)', allLvmFiles(f).name, ME.message); %#ok<AGROW>
    end
end
if ~isempty(parseErrors)
    fprintf('Skipped %d file(s) that did not match the expected filename convention:\n', numel(parseErrors));
    for e = 1:numel(parseErrors)
        fprintf('  - %s\n', parseErrors{e});
    end
end

if isempty(matchIdx)
    error('step1:noMatch', ...
        'No .lvm file found for subject ''%s'', block %d anywhere under %s.', ...
        subj, blockNum, cfg.root);
elseif numel(matchIdx) > 1
    error('step1:ambiguousMatch', ...
        'Multiple .lvm files found for subject ''%s'', block %d — check for duplicates.', ...
        subj, blockNum);
end

lvmFile = fullfile(allLvmFiles(matchIdx).folder, allLvmFiles(matchIdx).name);

if ~isfile(lvmFile)
    error('step1:missingLVM', '.lvm file not found: %s', lvmFile);
end

%% Positions file: set by run_preprocessing.m from the geometry chosen there (CAD / HALO)
if ~exist('positionsFile', 'var') || ~isfile(positionsFile)
    error('step1:noPositions', 'positionsFile is not set or does not exist. Run this through run_preprocessing.m.');
end

fprintf('Using LVM file:       %s\n', lvmFile);
fprintf('Using positions file: %s\n', positionsFile);

S = [];
S.data      = lvmFile;
S.positions = positionsFile;
% no head model at import (SPM's mesh-check window crashes here); done later
S.lead      = 0;
if exist('outDir', 'var') && ~isempty(outDir)   % set by run_preprocessing -> write to a temp folder
    S.path = outDir;
end
D = spm_opm_create(S);

fprintf('Import complete. %d total channels.\n', D.nchannels);

%% Section 2: PSD BEFORE any cleaning
S = [];
S.D = D;
S.triallength = 3000;
S.plot = 1;
S.channels = 'MEG';
spm_opm_psd(S);
title(sprintf('%s — block %d (before cleaning)', subj, blockNum), 'Interpreter', 'none');
% Look for: flat channels -> dropped_channels; noisy but alive -> bad_channels
% (both set per participant in config.m)
