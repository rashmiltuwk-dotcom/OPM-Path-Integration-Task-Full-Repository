function cfg = config(participant)


if nargin < 1 || isempty(participant), participant = 'P001'; end

%% ======================= PARTICIPANTS =======================
% One block per participant. To add one: copy a block, change id/subj and the paths.
%   id                  'P00X' - the name used in run_preprocessing.m and config('P00X')
%   subj                'p00X' - tag in file names (must match the recordings, e.g. P_00X_001_...)
%   data_dir            folder holding the block recordings (searched with subfolders)
%   behav_dir           folder holding the *_MasterData.mat files
%   n_blocks            number of blocks
%   cad_tsv             design positions file (from table_of_info)
%   halo_tsv            HALO-corrected positions, made separately with positions_filemaker.m
%   noise_lvm           the empty-room noise recording ('' if none)
%   mri                 structural MRI matching the scannercast ('' if not available)
%   sensors_prealigned  true if cad_tsv is already in the MRI's space
%   dropped_channels    dead/flat channels, removed in step 2 (pick them from the PSD)
%   bad_channels        noisy-but-alive channels, marked bad in step 2
%   nav_channels        analogue channels carrying the navigation pulse
%   artefact_marks_dir  folder with artefact_marks_<subj>_blockNN.mat ('' if none yet)
%   notes               anything worth knowing about this participant
%   out_dir             where the pipeline writes (CAD\ and HALO\ are made inside it)
% Leave anything unknown as '' or {}.
root = 'C:/Users/rashm/Documents/opm_pi/';

% ---------------- P000 (human pilot): COMMENTED OUT - remove the leading '% ' to use ----------------
% p = struct();
% p.id                 = 'P000';
% p.subj               = 'p000';
% p.data_dir           = [root 'human_pilot/human_pilot_neural_data/'];
% p.behav_dir          = [root 'human_pilot/behavioural_mat/'];
% p.n_blocks           = 8;
% p.cad_tsv            = [root 'human_pilot/temporary/P000_positions_renumbered.tsv'];
% p.halo_tsv           = [root 'human_pilot/temporary/halo_spm/halo_positions.tsv'];
% p.noise_lvm          = '';
% p.mri                = '';
% p.sensors_prealigned = true;
% p.dropped_channels   = {'X6','Y6','Z6','X9','Y9','Z9','X13','Y13','Z13','X16','Y16', ...
%                         'Z16','X17','Y17','Z17','Z18','X22','Y22','Z22','X25','Y25','Z25', ...
%                         'X30','Y30','Z30','X31','Y31','Z31','X49','Y49','Z49','X50','Y50', ...
%                         'Z50','X53','Y53','Z53','X54','Y54','Z54','X59','Y59','Z59','X61', ...
%                         'Y61','Z61','X62','X63','Y63','Z63'};
% p.bad_channels       = {};
% p.nav_channels       = {'A1','A2'};
% p.artefact_marks_dir = '';
% p.notes              = 'Pilot. Positions renumbered +1 from sensor 30. Behaviour from Log_Subj000 csv files.';
% p.out_dir            = [root 'human_pilot/temporary/pipeline/'];
% P.P000 = p;

% ---------------- P001 ----------------
p = struct();
p.id                 = 'P001';
p.subj               = 'p001';
p.data_dir           = [root 'participant_001/Neural_Data_001_001/'];
p.behav_dir          = [root 'participant_001/Behavioural_Data_001_01/Matlab/'];
p.n_blocks           = 9;
p.cad_tsv            = [root 'participant_001/Neural_Data_001_001/scannercast/P001_positions.tsv'];
p.halo_tsv           = [root 'participant_001/temporary/halo_spm/halo_positions.tsv'];
p.noise_lvm          = [root 'participant_001/Neural_Data_001_001/Noise_21-10-2026_10-02-05/Noise_21-10-2026_10-02-05_array1.lvm'];
p.mri                = [root 'participant_001/Neural_Data_001_001/scannercast/p001_mri.nii'];
p.sensors_prealigned = true;
p.dropped_channels   = {'X1','Y1','Z1','X6','Y6','Z6','X8','Z8','X9','Y9','Z9', ...
                        'X11','Y11','X13','Y13','Z13','X14','Y14','Z14','X16','Y16','Z16', ...
                        'X17','Y17','Z17','Z18','X19','Y19','Z19','Y20','Z20','X22','Y22','Z21', ...
                        'X25','Y25','Z25','X30','Y30','Z30','X31','Y31','Z31','Y32','X38', ...
                        'Y42','X45','Y45','Z45','X47','Y47','Z47','X49','Y49','Z49', ...
                        'X50','Y50','Z50','X52','Y52','Z52','X54','Y54','Z54','X57','Y57','Z57', ...
                        'X59','Y59','Z59','X61','Y61','Z61','X62','Y62','Z62','X63','Y63','Z63', ...
                        'X64','Y64','Z64'};
p.bad_channels       = {};
p.nav_channels       = {'A1','A2'};
p.artefact_marks_dir = [root 'participant_001/preprocessed/results_audio_ERF/'];
p.notes              = '15 sensors turned 180 deg in their slots (X/Y reversed).';
p.out_dir            = [root 'participant_001/temporary/pipeline/'];
P.P001 = p;

% ---------------- P002 ----------------
p = struct();
p.id                 = 'P002';
p.subj               = 'p002';
p.data_dir           = [root 'participant_002/p002/'];
p.behav_dir          = [root 'participant_002/p002/Behavioural_Data_002/MATLAB/'];
p.n_blocks           = 9;
p.cad_tsv            = [root 'participant_002/temporary/P002_positions.tsv'];
p.halo_tsv           = [root 'participant_002/temporary/halo_spm/halo_positions.tsv'];
p.noise_lvm          = [root 'participant_002/p002/Noise_17-11-2026_17-03-10/Noise_17-11-2026_17-03-10_array1.lvm'];
p.mri                = '';
p.sensors_prealigned = true;
p.dropped_channels   = {};
p.bad_channels       = {};
p.nav_channels       = {'A1','A2'};
p.artefact_marks_dir = '';
p.notes              = 'Cast 007 (confirm). mri.nii in p002/scannercast fits cast 003, not this cast.';
p.out_dir            = [root 'participant_002/temporary/pipeline/'];
P.P002 = p;

cfg.participants = P;

%% ======================= SHARED SETTINGS (all participants) =======================
%% ---- Paths ----
cfg.spm_path            = 'C:/Users/rashm/Documents/spm/';
cfg.master_data_pattern = '*_MasterData.mat';

%% ---- Trigger / sync definitions ----
cfg.sync_thresh = 0.05;
cfg.sync_trigger_channels = {'T5','T8','T6','T9','T2','T10','T7','T3'};
cfg.trigger_channels = {'T5','T8','T6','T9','T2','T10','T7'};
cfg.cond_labels = {'Close Eyes','Stationary','Physical Walk', ...
    'Encoding Rot','Response Rot','Imagine Walk','Open Eyes'};
cfg.simultaneous_tol = 10;

%% ---- Audio response (T2 + T10 (+ T3) together, no phase channel) ----
% Measured 21-10-2026: T2+T3+T10, 81-166 ms (mean ~111), 3 per trial:
% end of T6, end of T9, and just before Open Eyes. T3 fires with EVERY
% trigger, so it is ignored when deciding "nothing else fired".
cfg.audio_channels     = {'T2','T10'};
cfg.audio_pulse_ms     = 115;   % typical width
cfg.audio_pulse_tol_ms = 55;    % warn if outside 60-170 ms

%% ---- Navigation pulse (channels are set per participant: p.nav_channels) ----
% Measured (P001): one A1 (or A2) pulse ~2 s after Open Eyes, ~4.2 V.
cfg.nav_thresh     = 2;         % V
cfg.nav_pulse_pick = 'last';    % if >1 A1/A2 pulse in a gap: 'first' or 'last'

%% ---- Epoching ----
cfg.epoch_win = [-200 3000];    % no resampling: data stay at the acquisition rate

%% ---- Denoising: AMM (corrLim is set in step4_amm_psd.m) ----
cfg.amm_li      = 9;
cfg.amm_le      = 2;
cfg.amm_window  = 10;   % seconds

cfg.hfc_order = 1;

%% ---- Filters ----
cfg.notch_freqs = [49 51];
cfg.hp_freq     = 2;
cfg.lp_freq     = 40;

%% ---- Sensor positions (used by find_positions_file.m; the pipeline uses p.cad_tsv) ----
cfg.positions_pattern = '*positions.tsv';

%% ---- Beamforming ----
cfg.beamform_grid_res   = 5;
cfg.beamform_foi        = [4 7];
cfg.beamform_woi        = [-Inf Inf];
cfg.beamform_power_trim = 0.17;

%% ======================= SELECTED PARTICIPANT =======================
% Fills the fields existing scripts read (cfg.root, cfg.behav_root, ...) for the
% participant asked for. config() with no input = P001, exactly as before.
assert(isfield(P, participant), 'config: unknown participant ''%s''. Known: %s', ...
    participant, strjoin(fieldnames(P)', ', '));
s = P.(participant);
cfg.participant          = s;                  % everything about this participant
cfg.root                 = s.data_dir;
cfg.behav_root           = s.behav_dir;
cfg.expected_block_count = s.n_blocks;
cfg.nav_channels         = s.nav_channels;
cfg.subject_dropped_channels = struct(s.subj, {s.dropped_channels});
cfg.subject_bad_channels     = struct(s.subj, {s.bad_channels});
cfg.subject_sensors_prealigned.(s.subj) = s.sensors_prealigned;
cfg.template_mri = fullfile(cfg.root, [s.subj '_struc.nii']);   % kept for coregister_subject.m (as before)

end
