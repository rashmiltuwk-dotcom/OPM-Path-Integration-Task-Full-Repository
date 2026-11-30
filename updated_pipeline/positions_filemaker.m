clearvars; close all

%% =============================== CONFIG ===============================
%% --- participant ---
participant = 'P001';        % 'P000' | 'P001' | 'P002'

%% --- paths ---
paths.spm  = 'C:\Users\rashm\Documents\spm';
paths.root = 'C:\Users\rashm\Documents\opm_pi';

switch participant
    case 'P000'
        cfg.halo_lvm = fullfile(paths.root, 'human_pilot', 'human_pilot_neural_data', ...
            'Halo_14-08-2026_09-53-37', 'Halo_14-08-2026_09-53-37_array1.lvm');
        cfg.cad_tsv  = fullfile(paths.root, 'human_pilot', 'temporary', 'P000_positions_renumbered.tsv');
        cfg.out_dir  = fullfile(paths.root, 'human_pilot', 'temporary', 'halo_spm');
    case 'P001'
        cfg.halo_lvm = fullfile(paths.root, 'participant_001', 'Neural_Data_001_001', ...
            'Halo_21-10-2026_10-08-54', 'Halo_21-10-2026_10-08-54_array1.lvm');
        cfg.cad_tsv  = fullfile(paths.root, 'participant_001', 'Neural_Data_001_001', ...
            'scannercast', 'P001_positions.tsv');
        cfg.out_dir  = fullfile(paths.root, 'participant_001', 'temporary', 'halo_spm');
    case 'P002'
        cfg.halo_lvm = fullfile(paths.root, 'participant_002', ...
            'Halo_17-11-2026_17-08-44', 'Halo_17-11-2026_17-08-44_array1.lvm');
        cfg.cad_tsv  = fullfile(paths.root, 'participant_002', 'temporary', 'P002_positions.tsv');
        cfg.out_dir  = fullfile(paths.root, 'participant_002', 'temporary', 'halo_spm');
    otherwise
        error('Unknown participant ''%s''. Add a case for it in the paths block.', participant);
end

%% --- spm_opm_calibrate_from_coils (values shown = SPM defaults) ---
cal.freq             = 10;                    % coil drive frequency (Hz)
cal.amplitude_range  = [0.1 1000] * 1e3;      % usable signal window (fT) = 0.1-1000 pT
cal.chan_name_format = '^(X|Y|Z)(.*?)$';      % channel = axis letter + sensor number
cal.highpass         = 5;                     % Hz; [] = no filter
cal.channels         = {};                    % {} = all MEG channels
cal.t_delay          = 'auto';                % ms, or 'auto'
cal.phase_tol        = 'auto';                % rad, or 'auto'
cal.use_similarity   = true;                  % starting values from similar sensors
cal.fast             = true;                  % skip global search when a good start exists
cal.prescale         = false;                 % initial gain from 60-80 Hz noise floor
cal.balance          = false;                 % keep false: the true branch errors in this SPM version
cal.plot_output      = false;                 % SPM fit view, redraws per sensor (slow)

cal.coil_trigger.event_channel  = 'A8';       % trigger marking each coil pulse
cal.coil_trigger.signal_channel = 'A16';      % voltage sent to the coils
cal.coil_trigger.event_design   = repmat(1:16, [1 4]);  % coil order: 16 coils x 4 strengths
cal.coil_trigger.event_duration = 1;          % s per pulse
cal.coil_trigger.event_trim     = [0.1 0.1];  % s cut from [start end] of each pulse (default = 1/freq)

cal.estimation.permutations = 6;              % global-search repeats on random subsets
cal.estimation.min_ops      = 8;              % min good pulses to fit an axis
cal.estimation.sub_sel_num  = 5;              % pulses per random subset
cal.estimation.pos_bounds   = [-0.15 0.15; -0.15 0.15; -0.30 -0.05];  % search box (m), rows x,y,z
cal.estimation.gain_bounds  = [0.75 1.5];     % printed by SPM only; not used in the fit
cal.estimation.parallel     = false;
cal.estimation.bootstrap    = 0;              % e.g. 100 adds std_pos/std_ori/std_gain (slow)
% cal.coil_properties is not set -> SPM's built-in HALO geometry (16 coils)

%% --- step 4: align HALO fit to MRI space ---
align.on              = true;
align.method          = 'rigidreg';           % 'rigidreg' = spm_eeg_inv_rigidreg + iterative outlier rule
                                              % 'spm'      = SPM's align_positions (copy at bottom). On P001
                                              %   its outlier rule keeps 8 sensors that end 25-50 mm from CAD
align.drop_out_of_box = true;                 % ignore fits outside cal.estimation.pos_bounds
                                              % (decided once; alignment and plot both use it)
align.max_residual_mm = 25;                   % outlier limit (mm). 'spm': SPM's diff_tol (mean mismatch of a
                                              % channel's distances to all others). 'rigidreg': distance
                                              % from its CAD position after the fit
align.min_sensors     = 10;                   % 'rigidreg' only: stop if fewer sensors remain
                                              % ('spm' has its own fixed limit of 10 channels)
% direction checks - NOT SPM (SPM prints gain_bounds but never uses it); false = pure SPM
align.gain_check      = true;                 % fitted gain outside cal.estimation.gain_bounds
                                              % -> CAD direction, no gain correction for that channel
align.sensor_check    = true;                 % the 3 axes of a sensor are rigid, so per sensor:
align.reversed_deg    = 135;                  %  - a good X/Y axis > this from CAD = sensor turned 180 deg
                                              %    in its slot -> its badly fitted X/Y get CAD flipped
align.max_axis_deg    = 30;                   %  - a good axis > this from CAD (ignoring sign), a reversed Z,
                                              %    or X and Y disagreeing = failed sensor -> all CAD

%% --- output: which positions file to make ---
out.mode    = 'HALO';                         % 'HALO' = halo_positions.tsv in out_dir: every CAD channel,
                                              %          HALO where it passed (CAD file untouched)
                                              % 'CAD'  = CAD correction: flip X/Y directions of the turned
                                              %          sensors in cfg.cad_tsv and REPLACE that file
                                              %          (needs align.on and align.sensor_check = true)
                                              % 'none' = diagnostic files only
out.confirm = true;                           % 'CAD' only: ask in the Command Window before replacing

%% --- optional: apply to experiment blocks (spm_opm_apply_calibration) ---
apply.on        = false;                      % true = run step 5 (applies gains only)
apply.lvm_files = {};                         % full paths of the block .lvm files, e.g.
                                              % {fullfile(paths.root,'participant_001',...,'block01.lvm')}
apply.prefix    = 'cal_';                     % SPM's prefix for the calibrated copy

%% --- step 6: plot of sensor directions (plain MATLAB) ---
plt.directions = true;                        % false = no plot
plt.frame      = 'mri';                       % 'mri' = aligned, with CAD for comparison
                                              % 'halo' = raw fit, HALO-board frame
plt.arrow_mm   = 15;                          % arrow length (mm)
%% ============================= END CONFIG =============================


%% 0. Setup
if exist('spm', 'file') ~= 2, addpath(paths.spm); end
spm('defaults', 'eeg');                       % adds toolbox\MEEGtools
if ~isfolder(cfg.out_dir), mkdir(cfg.out_dir); end
fprintf('\n=== %s | %s ===\n', participant, spm('version'));
assert(any(strcmp(out.mode, {'HALO','CAD','none'})), 'out.mode must be ''HALO'', ''CAD'' or ''none''.');

% Initial check for the CAD correction, before the slow fit (NOT SPM)
if strcmp(out.mode, 'CAD')
    assert(align.on && align.sensor_check, ...
        'out.mode = ''CAD'' needs align.on = true and align.sensor_check = true (they find the turned sensors).');
    assert(isfile(cfg.cad_tsv), 'CAD file not found: %s', cfg.cad_tsv);
    fid = fopen(cfg.cad_tsv, 'a');                % append mode: tests write access, changes nothing
    assert(fid ~= -1, 'CAD file cannot be written (open in another program or read-only): %s', cfg.cad_tsv);
    fclose(fid);
    P0 = struct2table(spm_load(cfg.cad_tsv));
    assert(all(ismember({'name','Px','Py','Pz','Ox','Oy','Oz'}, P0.Properties.VariableNames)), ...
        'CAD file needs columns name, Px, Py, Pz, Ox, Oy, Oz: %s', cfg.cad_tsv);
    assert(numel(unique(cellstr(P0.name))) == height(P0), 'CAD file has repeated channel names: %s', cfg.cad_tsv);
    [~, cadBase] = fileparts(cfg.cad_tsv);
    prev = dir(fullfile(cfg.out_dir, [cadBase '_before_cad_correction_*.tsv']));
    if ~isempty(prev)
        warning('positions_filemaker:corrected', ['%s was already corrected (%d backup(s) in %s, latest %s).\n' ...
            'Sensors already flipped now match HALO, so they will NOT be flipped again;\n' ...
            'only sensors still found turned are changed.'], cfg.cad_tsv, numel(prev), cfg.out_dir, prev(end).name);
    end
    fprintf('CAD correction: %s will be REPLACED after the check (backup goes to out_dir).\n', cfg.cad_tsv);
end

%% 1. Load HALO recording (Neuro-1 .lvm: channels and sampling rate read from its header)
S = [];
S.data = cfg.halo_lvm;
S.path = cfg.out_dir;
D_halo = spm_opm_create(S);

%% 2. Fit
S = cal;
S.D = D_halo;
% S.output_filename left unset: SPM writes it with writetable, which is blocked on this PC
[cal_D_halo, positions] = spm_opm_calibrate_from_coils(S);

%% 3. Save the fitted table (HALO-board coordinates, mm; gain = factor to multiply data by)
spm_save(fullfile(cfg.out_dir, 'halo_raw_positions.tsv'), table2struct(positions, 'ToScalar', true));

%% 4. Align HALO fit -> MRI space
% The HALO fit gives positions/directions relative to the HALO board. The CAD file
% gives them in MRI space. Both describe the same channels, so we find the one
% rigid move (rotation + shift, no stretching) that puts the HALO channels on top of
% their CAD positions, and apply it to every HALO channel.

geom = {'name','Px','Py','Pz','Ox','Oy','Oz'};    % the columns spm_opm_create needs

% CAD positions (MRI space). spm_load is used because readtable is blocked on this PC.
P = struct2table(spm_load(cfg.cad_tsv));
P.name = cellstr(P.name);                         % names as cell arrays of text, so that
                                                  % ismember compares like with like
% HALO fit from step 2 (HALO-board frame, mm). Columns: name, Px..Pz, Ox..Oz, gain,
% cal_error (+ std_* if bootstrap is on).
T = positions;
T.name = cellstr(T.name);

% Sensor number of every HALO channel: drop the axis letter ('X12' -> "12").
% Used to treat the X, Y, Z channels of one sensor together.
sensH = extractAfter(string(T.name), 1);

% ---- which HALO fits are usable -------------------------------------------------
% Decided once here; the alignment (step 4) and the plot (step 6) both use 'use'.
% SPM searches for each sensor inside pos_bounds and widens the box when a fit hits
% its edge, so some fits end up metres away (P001: sensors 20, 22). They are removed
% before aligning because one far-away point would drag a least-squares fit.
use = true(height(T), 1);                         % default: every channel usable
if align.drop_out_of_box
    bx  = cal.estimation.pos_bounds * 1000;       % SPM's box is in metres -> mm
                                                  % rows = x, y, z; columns = min, max
    use = T.Px >= bx(1,1) & T.Px <= bx(1,2) & ...
          T.Py >= bx(2,1) & T.Py <= bx(2,2) & ...
          T.Pz >= bx(3,1) & T.Pz <= bx(3,2);      % true = inside the box on all 3 axes
    fprintf('Out of search box: sensors %s\n', strjoin(unique(sensH(~use))', ', '));
end

if align.on
  switch align.method

  % ---- method 'spm': SPM's own align_positions (copy at the bottom of this file) ----
  % Pairs channels by name, drops channels whose distances to all other channels
  % disagree with CAD by > max_residual_mm on average, aligns with SVD + optimiser.
  % Returns only the channels it kept, already in MRI space.
  case 'spm'
    A = align_positions(T(use, :), P(:, geom), align.max_residual_mm, false);

  % ---- method 'rigidreg': SPM's rigid registration + iterative outlier rule --------
  case 'rigidreg'
    % Pair each usable HALO channel with the CAD channel of the same name.
    rows     = find(use);                         % row numbers of usable channels in T
    [ok, iP] = ismember(T.name(rows), P.name);    % ok: name found in CAD; iP: its row in P
    iH = rows(ok);  iP = iP(ok);                  % keep only channels present in both
    % Row n of XH and row n of XP are now the same channel in the two frames.
    XH = [T.Px(iH) T.Py(iH) T.Pz(iH)];            % HALO frame,  N x 3 (mm)
    XP = [P.Px(iP) P.Py(iP) P.Pz(iP)];            % MRI space,   N x 3 (mm)

    % Fit, measure, drop, refit - until the set of kept channels stops changing.
    keep = true(numel(iH), 1);                    % start with every paired channel
    for it = 1:50                                 % 50 = safety limit; P001 settles in a few passes
        % Stop if too few sensors are left to trust a fit (count sensors, not channels).
        assert(numel(unique(sensH(iH(keep)))) >= align.min_sensors, ...
            'Only %d sensors left after outlier removal: cannot align.', numel(unique(sensH(iH(keep)))));

        % Best rotation + shift taking HALO (2nd input) onto CAD (1st input), from the
        % kept channels only. Both inputs must be 3 x N, hence the transposes.
        % M is 4x4: M(1:3,1:3) = rotation R, M(1:3,4) = shift t.
        M    = spm_eeg_inv_rigidreg(XP(keep,:)', XH(keep,:)');

        % Move ALL paired channels (kept or not) with M: new = R*p + t ...
        % ... and measure how far each one lands from its CAD position (mm).
        % Measuring all of them lets a channel dropped in an earlier pass come back.
        res  = vecnorm(spm_eeg_inv_transform_points(M, XH) - XP, 2, 2);

        next = res <= align.max_residual_mm;      % channels close enough to their CAD position
        if isequal(next, keep), break, end        % same set as the last pass -> finished
        keep = next;                              % otherwise refit with the new set
    end

    % Take every column (gain, cal_error, ...) of the kept channels from the raw fit,
    % then move them into MRI space with the final M.
    A = T(iH(keep), :);
    % Positions are points: rotate AND shift.
    A{:, {'Px','Py','Pz'}} = spm_eeg_inv_transform_points(M, A{:, {'Px','Py','Pz'}});
    % Directions are arrows: rotate only (shifting an arrow does not change where it
    % points). Each direction is a row, so R*o is written o*R'.
    A{:, {'Ox','Oy','Oz'}} = A{:, {'Ox','Oy','Oz'}} * M(1:3,1:3)';

  otherwise
    error('align.method must be ''spm'' or ''rigidreg''.');
  end

    % ---- alignment summary (printing only; nothing is changed) -----------------------
    [~, kk] = ismember(A.name, P.name);           % CAD row of every aligned channel
    resA = vecnorm(A{:, {'Px','Py','Pz'}} - P{kk, {'Px','Py','Pz'}}, 2, 2);   % mm from CAD
    % Work out the rotation that was applied by fitting raw -> aligned positions.
    % Done this way so the printout is right for either method.
    [~, ir] = ismember(A.name, T.name);
    Mr = spm_eeg_inv_rigidreg(A{:, {'Px','Py','Pz'}}', T{ir, {'Px','Py','Pz'}}');
    R  = Mr(1:3,1:3);
    % Total rotation angle from a rotation matrix: acos((trace(R) - 1) / 2).
    % Board tilt: angle between the board's z axis after rotation and MRI up.
    fprintf('\nAlignment (%s): rotation %.1f deg, board tilt %.1f deg\n', ...
        align.method, acosd((trace(R) - 1) / 2), acosd(abs(R(3,3))));
    fprintf('Channels used    : %d of %d, from %d sensors  (mean distance from CAD %.1f mm)\n', ...
        height(A), sum(use), numel(unique(extractAfter(string(A.name), 1))), mean(resA));
    fprintf('Channels rejected: %s\n', strjoin(reshape(setdiff(T.name(use), A.name), 1, []), ' '));

    % ---- direction checks (NOT SPM; switch off with align.gain_check / sensor_check) --
    % HALO's direction for a channel is only trusted if its fit looks like a working
    % magnetometer (gain check) and agrees with the other axes of the same sensor
    % (sensor check: the 3 axes are fixed inside one sensor, so they move together).

    [inP, k] = ismember(A.name, P.name);          % CAD row of each aligned channel
    assert(all(inP), 'HALO channels missing from the CAD file: %s', strjoin(A.name(~inP)', ' '));
    Dc   = P{k, {'Ox','Oy','Oz'}};                % CAD direction of each channel (N x 3)

    % Angle between HALO and CAD direction, 0-180 deg. Directions are unit length, so
    % the dot product is cos(angle); clamped to [-1, 1] against rounding before acosd.
    ang  = acosd(max(min(sum(A{:, {'Ox','Oy','Oz'}} .* Dc, 2), 1), -1));
    % Same angle ignoring sign (0-90): how far off the axis LINE is, whichever way it points.
    % Used for "is the fit wrong?" separately from "is it reversed?".
    dev  = min(ang, 180 - ang);
    axL  = cellfun(@(n) n(1), A.name);            % axis letter of each channel: 'X' | 'Y' | 'Z'
    sA   = extractAfter(string(A.name), 1);       % sensor number of each channel
    fitted_gain = 1 ./ A.gain;                    % SPM stores 1/fitted gain (the data multiplier);
                                                  % fitted gain = recorded / predicted signal, ~1 if OK

    % Gain check: a channel is 'good' if its fitted gain is inside gain_bounds.
    good = true(height(A), 1);                    % default (check off): every channel good
    if align.gain_check
        gb   = cal.estimation.gain_bounds;        % [0.75 1.5] by default
        good = fitted_gain >= gb(1) & fitted_gain <= gb(2);
    end

    flipCAD    = false(height(A), 1);             % channels that will get -CAD direction
    failedSens = strings(0, 1);                   % sensors judged failed (all-CAD)
    revSens    = strings(0, 1);                   % sensors judged turned 180 deg in their slot
    if align.sensor_check
        for s = unique(sA, 'stable')'             % one sensor at a time
            r = find(sA == s);                    % rows of this sensor's channels in A
            g = r(good(r));                       % ... its well-fitted axes (passed the gain check)
            t = g(axL(g) ~= 'Z');                 % ... of those, the X and Y (tangential) ones
            isRev = ang(t) > align.reversed_deg;  % is each good X/Y pointing backwards?

            % FAILED if any of:
            %  - a well-fitted axis is > max_axis_deg off CAD even ignoring sign
            %    (the fit is wrong, not just reversed)
            %  - a well-fitted Z is reversed (turning a sensor in its slot cannot flip Z)
            %  - one good X/Y is reversed and another is not (a turn flips both together)
            if any(dev(g) > align.max_axis_deg) || ...
               any(axL(g) == 'Z' & ang(g) > align.reversed_deg) || ...
               (any(isRev) && any(~isRev))
                failedSens(end+1, 1) = s; %#ok<AGROW>

            % TURNED if its good X/Y are reversed (and it did not fail above). Its X/Y that
            % failed the gain check must then be reversed too, so they get -CAD.
            elseif any(isRev)
                revSens(end+1, 1) = s; %#ok<AGROW>
                flipCAD(r(~good(r) & axL(r) ~= 'Z')) = true;
            end
            % Neither: normal sensor; channels that failed the gain check get CAD below.
        end
    end

    % Apply the decisions to the directions and gains.
    useCAD = ~good & ~flipCAD;                    % failed gain check, not a turned sensor's X/Y
    A{useCAD,  {'Ox','Oy','Oz'}} =  Dc(useCAD, :);    % -> CAD direction
    A{flipCAD, {'Ox','Oy','Oz'}} = -Dc(flipCAD, :);   % -> reversed CAD direction
    A.gain(~good) = 1;                            % unreliable fit -> no gain correction (x1)
    % Record where each direction came from (written to halo_aligned_positions.tsv).
    A.direction = repmat({'HALO'}, height(A), 1);
    A.direction(useCAD)  = {'CAD'};
    A.direction(flipCAD) = {'CAD flipped'};
    % NOTE: these counts include channels of failed sensors, which are removed next.
    fprintf('\nDirection checks : %d channels CAD (bad gain), %d channels CAD flipped (turned sensor)\n', ...
        sum(useCAD), sum(flipCAD));
    fprintf('Turned sensors   : %d  %s\n', numel(revSens), strjoin(revSens', ', '));
    fprintf('Failed sensors   : %d  %s  (CAD position and directions)\n', numel(failedSens), ...
        strjoin(failedSens', ', '));
    % Failed sensors are dropped from the HALO table, so in the full file below they
    % keep their CAD position and directions.
    A = A(~ismember(sA, failedSens), :);

    % HALO channels that passed everything, in MRI space, with the 'direction' column.
    spm_save(fullfile(cfg.out_dir, 'halo_aligned_positions.tsv'), table2struct(A, 'ToScalar', true));

    % ---- final summary (printing only) -----------------------------------------------
    % Channels whose final direction points more than 90 deg away from CAD
    % (for P001: the X and Y of the 15 turned sensors = 30 channels).
    [inP, k] = ismember(A.name, P.name);
    cosang = nan(height(A), 1);
    cosang(inP) = sum(A{inP, {'Ox','Oy','Oz'}} .* P{k(inP), {'Ox','Oy','Oz'}}, 2);
    fprintf('Opposite to CAD  : %d channels (> 90 deg)  %s\n', sum(cosang < 0), ...
        strjoin(A.name(cosang < 0)', ' '));

    % ---- full positions file for spm_opm_create (NOT SPM) -----------------------------
    % Start from the CAD file (all channels, CAD order) and overwrite position and
    % direction for every channel that is in the checked HALO table. Matching is by
    % channel NAME (ismember), not by row order.
    if strcmp(out.mode, 'HALO')
        C = P(:, geom);
        [isA, j] = ismember(C.name, A.name);      % isA: channel has a HALO row; j: which row
        C{isA, {'Px','Py','Pz','Ox','Oy','Oz'}} = A{j(isA), {'Px','Py','Pz','Ox','Oy','Oz'}};
        spm_save(fullfile(cfg.out_dir, 'halo_positions.tsv'), table2struct(C, 'ToScalar', true));
        fprintf('halo_positions   : %d channels (%d HALO, %d CAD)\n', height(C), sum(isA), sum(~isA));
    end

    % ---- CAD correction: flip turned sensors in the CAD file and replace it (NOT SPM) --
    % A sensor turned 180 deg in its slot has X and Y pointing the other way; Z and the
    % position do not change. So the correction is: Ox, Oy, Oz -> minus themselves for the
    % X and Y channels of every sensor in revSens. Nothing else in the file changes.
    if strcmp(out.mode, 'CAD')
        sP     = extractAfter(string(P.name), 1); % sensor number of each CAD channel
        axP    = cellfun(@(n) n(1), P.name);      % axis letter of each CAD channel
        flipP  = ismember(sP, revSens) & axP ~= 'Z';   % rows of P to flip
        fNames = P.name(flipP);

        % Check: what was found, and is the result physically consistent?
        fprintf('\n--- CAD correction check ---\n');
        fprintf('Turned sensors (HALO) : %d  %s\n', numel(revSens), strjoin(revSens', ', '));
        fprintf('Channels to flip      : %d  %s\n', numel(fNames), strjoin(fNames', ' '));
        if ~isempty(failedSens)
            fprintf('Not checked (failed)  : %s  -> left as they are in the CAD file\n', strjoin(failedSens', ', '));
        end
        nXY = arrayfun(@(s) sum(sP == s & axP ~= 'Z'), revSens);   % X/Y channels per turned sensor
        if any(nXY ~= 2)
            warning('positions_filemaker:missingXY', ...
                'Turned sensors without both X and Y in the CAD file: %s (only the ones present are flipped).', ...
                strjoin(revSens(nXY ~= 2)', ', '));
        end

        if isempty(revSens)
            fprintf('No turned sensors found: %s left unchanged.\n', cfg.cad_tsv);
        else
            warning('positions_filemaker:replace', ...
                'Replacing %s: %d channels (X/Y of %d sensors) get their direction reversed.', ...
                cfg.cad_tsv, numel(fNames), numel(revSens));
            go = true;
            if out.confirm
                go = strcmpi(strtrim(input('Replace the CAD file? [y/N]: ', 's')), 'y');
            end
            if ~go
                fprintf('Cancelled: %s left unchanged.\n', cfg.cad_tsv);
            else
                % 1. Backup of the original (timestamped, never overwritten)
                stamp  = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
                backup = fullfile(cfg.out_dir, [cadBase '_before_cad_correction_' stamp '.tsv']);
                [okCopy, msg] = copyfile(cfg.cad_tsv, backup);
                assert(okCopy, 'Backup failed, CAD file NOT replaced: %s', msg);

                % 2. Replace: same channels, same order, same columns; only these directions flipped
                Pc = P;
                Pc{flipP, {'Ox','Oy','Oz'}} = -P{flipP, {'Ox','Oy','Oz'}};
                spm_save(cfg.cad_tsv, table2struct(Pc, 'ToScalar', true));

                % 3. Read back and verify; on any mismatch put the original back
                R1 = struct2table(spm_load(cfg.cad_tsv));
                R1.name = cellstr(R1.name);
                tol = 1e-9;
                okW = isequal(R1.name, P.name) && ...
                      max(abs(R1{:, {'Px','Py','Pz'}} - P{:, {'Px','Py','Pz'}}), [], 'all') < tol && ...
                      max(abs(R1{flipP,  {'Ox','Oy','Oz'}} + P{flipP,  {'Ox','Oy','Oz'}}), [], 'all') < tol && ...
                      max(abs(R1{~flipP, {'Ox','Oy','Oz'}} - P{~flipP, {'Ox','Oy','Oz'}}), [], 'all') < tol;
                if ~okW
                    copyfile(backup, cfg.cad_tsv);
                    error('Read-back check failed: original CAD file restored from %s', backup);
                end
                spm_save(fullfile(cfg.out_dir, ['cad_correction_flipped_' stamp '.tsv']), ...
                    struct('name', {fNames}));
                fprintf('CAD file replaced and verified: %s\n', cfg.cad_tsv);
                fprintf('Backup  : %s\n', backup);
                fprintf('Flipped : cad_correction_flipped_%s.tsv in out_dir\n', stamp);
            end
        end
    end
end

%% 5. Optional: apply to experiment blocks
% Loads each experiment recording with the positions file (geometry), then lets SPM
% multiply each channel by its checked HALO gain (gain = 1 for unreliable fits).
% Off by default. Before using: SPM takes gains in table order but finds the data
% channels with match_str; check they come out in the same order.
if apply.on
    assert(align.on, 'apply.on needs align.on = true (it uses the checked gains).');
    blockPositions = cfg.cad_tsv;                 % fall back to CAD geometry ...
    if strcmp(out.mode, 'HALO')
        blockPositions = fullfile(cfg.out_dir, 'halo_positions.tsv');   % ... else HALO geometry
    end
    for i = 1:numel(apply.lvm_files)
        S = [];
        S.data      = apply.lvm_files{i};
        S.positions = blockPositions;
        S.path      = cfg.out_dir;
        D = spm_opm_create(S);                    % recording + geometry

        S = [];
        S.D         = D;
        S.positions = A;                          % checked HALO table. It is a table, so SPM
                                                  % skips its own (broken) alignment and only
                                                  % applies the gains.
        S.prefix    = apply.prefix;
        spm_opm_apply_calibration(S);             % writes cal_<name> in out_dir
    end
end

%% 6. Plot sensor directions (display only: draws the tables, changes nothing)
if plt.directions
    % Choose what to draw.
    if strcmp(plt.frame, 'mri')
        assert(align.on, 'plt.frame = ''mri'' needs align.on = true.');
        Q = A;  frameTxt = 'MRI space (aligned)';            % final checked channels
    else
        Q = T(use, :);  frameTxt = 'HALO-board frame (raw fit)';   % raw fit, same channels
    end                                                        % the alignment started from
    ax  = cellfun(@(n) n(1), Q.name);             % axis letter per channel, to colour by axis
    % Axis colours = SPM's fit plot colours (RGB/255).
    col = struct('X', [0.99 0.55 0.38], 'Y', [0.40 0.76 0.65], 'Z', [0.55 0.63 0.80]);
    L   = plt.arrow_mm;                           % arrow length in mm

    figure('Color', 'w', 'Name', [participant ' HALO sensor directions']); hold on
    leg = {};                                     % legend entries, added as layers are drawn
    if strcmp(plt.frame, 'mri')
        % CAD arrows in grey underneath, for comparison (all channels).
        % quiver3(x, y, z, u, v, w, 'off'): arrow from (x,y,z) along (u,v,w);
        % 'off' = no automatic rescaling, so arrows are exactly L mm long.
        quiver3(P.Px, P.Py, P.Pz, P.Ox*L, P.Oy*L, P.Oz*L, 'off', ...
            'Color', [0.75 0.75 0.75], 'LineWidth', 0.8);
        leg{end+1} = 'CAD (all channels)';
    end
    for a = 'XYZ'                                 % one layer per axis, in its colour
        k = ax == a;
        quiver3(Q.Px(k), Q.Py(k), Q.Pz(k), Q.Ox(k)*L, Q.Oy(k)*L, Q.Oz(k)*L, 'off', ...
            'Color', col.(a), 'LineWidth', 1.4);
        leg{end+1} = ['HALO ' a ' axis']; %#ok<AGROW>
    end
    plot3(Q.Px, Q.Py, Q.Pz, 'k.', 'MarkerSize', 8);  leg{end+1} = 'HALO sensor';   % sensor dots
    axis equal; grid on; box on                   % equal scaling, so angles look true
    xlabel('x (mm)'); ylabel('y (mm)'); zlabel('z (mm)')
    legend(leg, 'Location', 'northeastoutside')
    title(sprintf('%s HALO sensor directions, %d channels - %s', participant, height(Q), frameTxt))
    view(3); rotate3d on                          % 3-D view, drag to rotate
end

fprintf('\nDone. Outputs in %s\n', cfg.out_dir);


%% ##########################################################################
%% ### COPIED SPM CODE: align_positions + error_from_transform            ###
%% ### Source: spm\toolbox\MEEGtools\spm_opm_apply_calibration.m          ###
%% ### (local functions, so they cannot be called from outside that file) ###
%% ### Verbatim except the lines marked CHANGED.                          ###
%% ##########################################################################

function [positions_aligned, positions_fixed_matched,positions_to_align] = align_positions(positions_to_align, positions_fixed, outlier_dist_threshold, varargin)
% Method to align position information from two different positions files
% by aligning matched pairs of channels. Positions which deviate from the
% general properties of either array are ignored, to improve overall fit.
% 
% Author: Nicholas Alexander (n.alexander@ucl.ac.uk)
% Copyright: Department of Imaging Neuroscience, UCL (2026)

if isempty(varargin)
    plot_output = false;
else
    plot_output = varargin{1};
end

positions_aligned = positions_to_align;
positions_fixed_matched = positions_fixed;

% Match index
[~,b] = ismember(positions_aligned.name,positions_fixed_matched.name);

% Depends on whether slot2sens has been recorded and applied
if ~isempty(b)
    positions_fixed_matched = positions_fixed_matched(b(b ~= 0),:);
    positions_aligned = positions_aligned(b ~= 0, :);
else 
    % This can work when there are minimal unmatched points
    % Get relative distances between channels
    pfm_pos = [positions_fixed_matched.Px, positions_fixed_matched.Py, positions_fixed_matched.Pz];
    pa_pos = [positions_aligned.Px, positions_aligned.Py, positions_aligned.Pz];
    pfm_dists = pdist(pfm_pos);
    pa_dists = pdist(pa_pos);
    
    % Sort the distances and find closest matches
    [~, idx_pfm] = sort(pfm_dists);
    [~, idx_pa] = sort(pa_dists);
    max_matches = min(length(idx_pfm), length(idx_pa));
    matched_idx_pfm = idx_pfm(1:max_matches);
    matched_idx_pta = idx_pa(1:max_matches);
    
    % Identify pairs
    [row_pfm, col_pfm] = ind2sub(size(pfm_pos, 1), matched_idx_pfm);
    [row_pa, col_pa] = ind2sub(size(pa_pos, 1), matched_idx_pta);
    points_pfm = unique([row_pfm; col_pfm]);
    points_pa = unique([row_pa; col_pa]);
    
    % Update table
    num_matches = min(length(points_pfm), length(points_pa));
    positions_fixed_matched = positions_fixed_matched(points_pfm(1:num_matches), :);
    positions_aligned = positions_aligned(points_pa(1:num_matches), :);
end

% Get relative distances between channels
pfm_pos = [positions_fixed_matched.Px, positions_fixed_matched.Py, positions_fixed_matched.Pz];
pa_pos = [positions_aligned.Px, positions_aligned.Py, positions_aligned.Pz];
pfm_dists = squareform(pdist(pfm_pos));
pa_dists = squareform(pdist(pa_pos));

% Identify shared and outlier positions
diff_dists = abs(pfm_dists - pa_dists);
shared_pos = diff_dists == 0;
num_shared_pos = sum(shared_pos,1);
summed_diff = sum(diff_dists,1) ./ (length(diff_dists) - num_shared_pos);
bad_idx_pa = summed_diff > outlier_dist_threshold;
positions_aligned = positions_aligned(~bad_idx_pa,:);

% Match index (again)
[~,b] = ismember(positions_aligned.name,positions_fixed_matched.name);

if ~isempty(b)
    positions_fixed_matched = positions_fixed_matched(b,:);
else
    % Get relative distances between channels
    pfm_pos = [positions_fixed_matched.Px, positions_fixed_matched.Py, positions_fixed_matched.Pz];
    pa_pos = [positions_aligned.Px, positions_aligned.Py, positions_aligned.Pz];
    pfm_dists = pdist(pfm_pos);
    pa_dists = pdist(pa_pos);
    
    % Sort the distances and find closest matches
    [~, idx_pfm] = sort(pfm_dists);
    [~, idx_pa] = sort(pa_dists);
    max_matches = min(length(idx_pfm), length(idx_pa));
    matched_idx_pfm = idx_pfm(1:max_matches);
    matched_idx_pta = idx_pa(1:max_matches);
    
    % Identify pairs
    [row_pfm, col_pfm] = ind2sub(size(pfm_pos, 1), matched_idx_pfm);
    [row_pa, col_pa] = ind2sub(size(pa_pos, 1), matched_idx_pta);
    points_pfm = unique([row_pfm; col_pfm]);
    points_pa = unique([row_pa; col_pa]);
    
    % Update table
    num_matches = min(length(points_pfm), length(points_pa));
    positions_fixed_matched = positions_fixed_matched(points_pfm(1:num_matches), :);
    positions_aligned = positions_aligned(points_pa(1:num_matches), :);
end

if height(positions_aligned) < 10
    % CHANGED: SPM returns the positions UNALIGNED here, without warning:  return
    error('Fewer than 10 channels left after outlier removal: cannot align.');
end

% Subtract centroids
pta_cent(1) = mean(positions_aligned.Px);
pta_cent(2) = mean(positions_aligned.Py);
pta_cent(3) = mean(positions_aligned.Pz);
positions_aligned.Px = positions_aligned.Px - pta_cent(1);
positions_aligned.Py = positions_aligned.Py - pta_cent(2);
positions_aligned.Pz = positions_aligned.Pz - pta_cent(3);

pfm_cent(1) = mean(positions_fixed_matched.Px);
pfm_cent(2) = mean(positions_fixed_matched.Py);
pfm_cent(3) = mean(positions_fixed_matched.Pz);
positions_fixed_matched.Px = positions_fixed_matched.Px - pfm_cent(1);
positions_fixed_matched.Py = positions_fixed_matched.Py - pfm_cent(2);
positions_fixed_matched.Pz = positions_fixed_matched.Pz - pfm_cent(3);

% Also update original
positions_to_align.Px = positions_to_align.Px - pta_cent(1);
positions_to_align.Py = positions_to_align.Py - pta_cent(2);
positions_to_align.Pz = positions_to_align.Pz - pta_cent(3);
pta_pos = [positions_to_align.Px, positions_to_align.Py, positions_to_align.Pz];

% Kabsch
pfm_pos = [positions_fixed_matched.Px, positions_fixed_matched.Py, positions_fixed_matched.Pz];
pa_pos = [positions_aligned.Px, positions_aligned.Py, positions_aligned.Pz];

C = pfm_pos' * pa_pos;
[U, ~, V] = svd(C);
R = V * U';
if det(R) < 0
    V(:,3) = -V(:,3);
    R = V * U';
end
R_kabsch = R;   % CHANGED: keep the main rotation so the directions get it too

pa_pos = pa_pos * R;
pta_pos = pta_pos * R;

% Optimise transform to minimise error
initial_transform_params = [0, 0, 0, 0, 0, 0];
objective_fun = @(translation_params) error_from_transform(translation_params, pa_pos, pfm_pos);
options = optimoptions('fminunc', 'Algorithm', 'quasi-newton', 'Display', 'off');
optimal_transform_params = fminunc(objective_fun, initial_transform_params, options);

% Translate
x_translate = optimal_transform_params(1);
y_translate = optimal_transform_params(2);
z_translate = optimal_transform_params(3);

pa_pos(:,1) = pa_pos(:,1) + x_translate;
pa_pos(:,2) = pa_pos(:,2) + y_translate;
pa_pos(:,3) = pa_pos(:,3) + z_translate;

pta_pos(:,1) = pta_pos(:,1) + x_translate;
pta_pos(:,2) = pta_pos(:,2) + y_translate;
pta_pos(:,3) = pta_pos(:,3) + z_translate;

% Rotate
theta_x = optimal_transform_params(4);
theta_y = optimal_transform_params(5);
theta_z = optimal_transform_params(6);
R_x = [1, 0, 0; 0, cos(theta_x), -sin(theta_x); 0, sin(theta_x), cos(theta_x)];
R_y = [cos(theta_y), 0, sin(theta_y); 0, 1, 0; -sin(theta_y), 0, cos(theta_y)];
R_z = [cos(theta_z), -sin(theta_z), 0; sin(theta_z), cos(theta_z), 0; 0, 0, 1];
R = R_x * R_y * R_z;
pa_pos = pa_pos * R;
pta_pos = pta_pos * R;

% Report error
distances = sqrt(sum((pa_pos - pfm_pos).^2, 2));
dist_error = mean(distances);
disp(['Mean position error: ', num2str(dist_error)]);

% Update aligned positions
positions_aligned.Px = pa_pos(:,1) + pfm_cent(1);
positions_aligned.Py = pa_pos(:,2) + pfm_cent(2);
positions_aligned.Pz = pa_pos(:,3) + pfm_cent(3);
C = [positions_aligned.Ox, positions_aligned.Oy, positions_aligned.Oz];
C = C * (R_kabsch * R);   % CHANGED: was  C = C * R;  (refinement rotation only)
positions_aligned.Ox = C(:,1);
positions_aligned.Oy = C(:,2);
positions_aligned.Oz = C(:,3);

% And original
positions_to_align.Px = pta_pos(:,1) + pfm_cent(1);
positions_to_align.Py = pta_pos(:,2) + pfm_cent(2);
positions_to_align.Pz = pta_pos(:,3) + pfm_cent(3);
C = [positions_to_align.Ox, positions_to_align.Oy, positions_to_align.Oz];
C = C * (R_kabsch * R);   % CHANGED: was  C = C * R;  (refinement rotation only)
positions_to_align.Ox = C(:,1);
positions_to_align.Oy = C(:,2);
positions_to_align.Oz = C(:,3);

% Reapply offset to fixed positions
positions_fixed_matched.Px = pfm_pos(:,1) + pfm_cent(1);
positions_fixed_matched.Py = pfm_pos(:,2) + pfm_cent(2);
positions_fixed_matched.Pz = pfm_pos(:,3) + pfm_cent(3);

% Measure orientation error
U = [positions_fixed_matched.Ox, positions_fixed_matched.Oy, positions_fixed_matched.Oz];
V = [positions_aligned.Ox, positions_aligned.Oy, positions_aligned.Oz];

dot_products = sum(U .* V, 2); 
normU = sqrt(sum(U.^2, 2));
normV = sqrt(sum(V.^2, 2));

cos_theta = dot_products ./ (normU .* normV);
cos_theta = max(min(cos_theta, 1), -1);

angle_radians = acos(cos_theta);
angles = rad2deg(angle_radians);
idxX = startsWith(positions_aligned.name, 'X');
idxY = startsWith(positions_aligned.name, 'Y');
idxZ = startsWith(positions_aligned.name, 'Z');

angle_error(1) = mean(angles(idxX));
angle_error(2) = mean(angles(idxY));
angle_error(3) = mean(angles(idxZ));
disp(['Mean  orientation error: x, ', num2str(angle_error(1)),...
        '; y, ', num2str(angle_error(2)), '; z, ', num2str(angle_error(3))]);

% Visualise
if plot_output
    figure
    hold on
    scale = 10;
    quiver3(positions_fixed.Px, positions_fixed.Py, positions_fixed.Pz,...
        positions_fixed.Ox*scale, positions_fixed.Oy*scale , positions_fixed.Oz*scale,...
        'off','Color',[166,206,227]./255);
    quiver3(positions_fixed_matched.Px, positions_fixed_matched.Py, positions_fixed_matched.Pz,...
        positions_fixed_matched.Ox*scale, positions_fixed_matched.Oy*scale , positions_fixed_matched.Oz*scale,...
        'off','Color',[31,120,180]./255);
    quiver3(positions_to_align.Px, positions_to_align.Py, positions_to_align.Pz,...
        positions_to_align.Ox*scale, positions_to_align.Oy*scale, positions_to_align.Oz*scale,...
        'off','Color',[178,223,138]./255);
    quiver3(positions_aligned.Px, positions_aligned.Py, positions_aligned.Pz,...
        positions_aligned.Ox*scale, positions_aligned.Oy*scale, positions_aligned.Oz*scale,...
        'off','Color',[51,160,44]./255);
    legend({'Unmatched Fixed','Fixed','Bad aligned','Good aligned'})
    axis equal

    pf_pos = [positions_fixed.Px, positions_fixed.Py, positions_fixed.Pz];
    limits = (max(abs(pf_pos)).*1.1);
    xlim([-limits(1) limits(1)])
    ylim([-limits(2) limits(2)])
    zlim([-limits(3) limits(3)])
    hold off
    rotate3d
end
end

%==========================================================================
% - E R R O R   F R O M   T R A N S F O R M
%==========================================================================
function error = error_from_transform(transform_params, pos_1, pos_2)
    % Translate
    xTran = transform_params(1);
    yTran = transform_params(2);
    zTran = transform_params(3);

    pos_1(:,1) = pos_1(:,1) + xTran;
    pos_1(:,2) = pos_1(:,2) + yTran;
    pos_1(:,3) = pos_1(:,3) + zTran;

    % Rotate
    thetaX = transform_params(4);
    thetaY = transform_params(5);
    thetaZ = transform_params(6);
    Rx = [1, 0, 0; 0, cos(thetaX), -sin(thetaX); 0, sin(thetaX), cos(thetaX)];
    Ry = [cos(thetaY), 0, sin(thetaY); 0, 1, 0; -sin(thetaY), 0, cos(thetaY)];
    Rz = [cos(thetaZ), -sin(thetaZ), 0; sin(thetaZ), cos(thetaZ), 0; 0, 0, 1];
    Ropt = Rx * Ry * Rz;
    transformed_pos_1 = pos_1 * Ropt;

    % Compute error
    distances = sqrt(sum((transformed_pos_1 - pos_2).^2, 2));
    error = mean(distances);
end
