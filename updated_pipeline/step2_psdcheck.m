%% Section 3: mark dropped + bad channels
% lists are set per participant in config.m (p.dropped_channels, p.bad_channels)
droppedChans = cfg.subject_dropped_channels.(subj);   % dead/flat channels to drop
badChans     = cfg.subject_bad_channels.(subj);       % noisy-but-alive channels to mark bad
if ~isempty(droppedChans)
    keepChans = setdiff(D.chanlabels, droppedChans);
    S = []; S.D = D; S.channels = keepChans;
    D = spm_eeg_crop(S);
    fprintf('Excluded %d dropped channel(s): %s\n', numel(droppedChans), strjoin(droppedChans, ', '));
end

if ~isempty(badChans)
    D = badchannels(D, D.selectchannels(badChans), 1);
    D.save();
    fprintf('Marked %d bad channel(s): %s\n', numel(badChans), strjoin(badChans, ', '));
end

if isempty(droppedChans) && isempty(badChans)
    fprintf('No channels marked — both lists empty.\n');
end

%% Section 4: PSD AFTER marking, to confirm
S = [];
S.D = D;
S.triallength = 3000;
S.plot = 1;
S.channels = 'MEG';
spm_opm_psd(S);
% check the dropped/bad channels no longer dominate the plot

fprintf('\nChannel lists used (from config.m, participant %s):\n', upper(subj));
fprintf('  dropped (%d): %s\n', numel(droppedChans), strjoin(droppedChans, ', '));
fprintf('  bad     (%d): %s\n', numel(badChans), strjoin(badChans, ', '));
fprintf('To change them, edit p.dropped_channels / p.bad_channels for %s in config.m.\n', upper(subj));
