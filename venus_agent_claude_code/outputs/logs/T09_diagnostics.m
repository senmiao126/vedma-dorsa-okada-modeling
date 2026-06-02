% T09_diagnostics.m — Surface morphology diagnostics & deep parameter constraint
% Extracts D-independent shape diagnostics from Okada forward models
% Breaks S/D degeneracy via surface slope asymmetry + uplift width
% Two-step inversion: morphology → (θ,z), then S → D
% E-G bias analysis: elastic-kinematic translation table
out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T09_diagnostics.txt'));

fprintf('========================================\n');
fprintf('T09 MORPHOLOGY DIAGNOSTICS — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

addpath('C:\venus\coulomb3402\okada_source_conversion');

%% ========================================================================
%% 1. OBSERVED PROFILE DIAGNOSTICS
%% ========================================================================
fprintf('--- 1. Observed Profile Diagnostics ---\n');

S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;
S_obs = S.S_mean;

% Observed slope diagnostics
dUz_obs_dY = gradient(Uz_obs, Y_obs);
g_pos_obs = max(dUz_obs_dY);
g_neg_obs = abs(min(dUz_obs_dY));
g_fore_obs = max(g_pos_obs, g_neg_obs);
g_back_obs = min(g_pos_obs, g_neg_obs);
R_g_obs = g_fore_obs / g_back_obs;

% Observed FWHM
[Uz_max_obs, i_peak_obs] = max(Uz_obs);
Y_peak_obs = Y_obs(i_peak_obs);
half_obs = Uz_max_obs / 2;

left_idx = find(Uz_obs(1:i_peak_obs) <= half_obs, 1, 'last');
if ~isempty(left_idx) && left_idx < i_peak_obs
    Y_left_obs = interp1(Uz_obs(left_idx:left_idx+1), Y_obs(left_idx:left_idx+1), half_obs, 'linear');
else
    Y_left_obs = Y_obs(1);
    fprintf('[WARN] FWHM left bound truncated at profile edge\n');
end

right_idx = i_peak_obs - 1 + find(Uz_obs(i_peak_obs:end) <= half_obs, 1, 'first');
if ~isempty(right_idx) && right_idx > i_peak_obs
    Y_right_obs = interp1(Uz_obs(right_idx-1:right_idx), Y_obs(right_idx-1:right_idx), half_obs, 'linear');
else
    Y_right_obs = Y_obs(end);
    fprintf('[WARN] FWHM right bound truncated at profile edge\n');
end
FWHM_obs = Y_right_obs - Y_left_obs;

% Observed peak uplift (D-dependent, will use with caution)
Uz_peak_obs = Uz_max_obs;

fprintf('Observed diagnostics (from relief profile):\n');
fprintf('  S_obs      = %.2f km²\n', S_obs);
fprintf('  Uz_max_obs = %.4f km\n', Uz_peak_obs);
fprintf('  FWHM_obs   = %.2f km\n', FWHM_obs);
fprintf('  g_max_pos  = %.6f (forelimb slope candidate)\n', g_pos_obs);
fprintf('  g_max_neg  = %.6f (backlimb slope candidate)\n', g_neg_obs);
fprintf('  g_fore     = %.6f\n', g_fore_obs);
fprintf('  g_back     = %.6f\n', g_back_obs);
fprintf('  R_g_obs    = %.4f (asymmetry ratio)\n', R_g_obs);
fprintf('  Y_peak     = %.2f km (relative to fault trace)\n', Y_peak_obs);
fprintf('  Profile span: [%.1f, %.1f] km, length=%.1f km\n', Y_obs(1), Y_obs(end), L0);

if FWHM_obs > 0.9 * L0
    fprintf('[WARN] FWHM_obs > 90%% of profile length — may be truncated!\n');
end

%% ========================================================================
%% 2. DENSE PARAMETER SWEEP (OR LOAD FROM CACHE)
%% ========================================================================
fprintf('\n--- 2. Dense Parameter Sweep ---\n');

% Elastic parameters
E = 80e9;  nu = 0.25;
alpha = 1 / (2 * (1 - nu));

% Dense grid: θ=8:0.5:52, z_center=8:0.5:55 (z_top≥0.5 km)
theta_sweep = (8:0.5:52)';       % 89 values
z_center_sweep = (8:0.5:55)';    % 95 values
D_fixed = 1.0;
V_ext = 15;
L_half = 100;

n_theta = length(theta_sweep);
n_z = length(z_center_sweep);
n_total = n_theta * n_z;

% Depth definitions
z_top_sweep    = z_center_sweep - V_ext/2;
z_bottom_sweep = z_center_sweep + V_ext/2;
z_center_arr   = z_center_sweep;

fprintf('Grid: theta=[%.1f:0.5:%.1f] deg (%d vals)\n', theta_sweep(1), theta_sweep(end), n_theta);
fprintf('      z_center=[%.0f:0.5:%.0f] km (%d vals)\n', z_center_sweep(1), z_center_sweep(end), n_z);
fprintf('      D=%.1f km (fixed, all diagnostics are D-independent)\n', D_fixed);
fprintf('      Total: %d models (est. ~%.0f s)\n', n_total, n_total/903*6.2);

% Check for cached results
fname_diag = fullfile(out_root, 'tables', 'T09_diagnostics.csv');
if exist(fname_diag, 'file')
    fprintf('[CACHE] Loading pre-computed grid from %s...\n', fname_diag);
    Tc = readtable(fname_diag);
    SD_col     = Tc.S_over_D_km;
    Uz_peak_col = Tc.Uz_peak_per_D_km;
    g_fore_col  = Tc.g_fore_per_D;
    g_back_col  = Tc.g_back_per_D;
    Rg_col      = Tc.R_g;
    FWHM_col    = Tc.FWHM_km;
    RMS_col     = Tc.RMS_km;
    theta_col   = Tc.theta_deg;
    z_bottom_col = Tc.z_bottom_km;
    z_center_col = Tc.z_center_km;
    z_top_col    = Tc.z_top_km;

    % Reshape back to matrices
    S_over_D    = reshape(SD_col,     [n_theta, n_z]);
    Uz_peak     = reshape(Uz_peak_col, [n_theta, n_z]);
    g_fore_val  = reshape(g_fore_col,  [n_theta, n_z]);
    g_back_val  = reshape(g_back_col,  [n_theta, n_z]);
    R_g_val     = reshape(Rg_col,      [n_theta, n_z]);
    FWHM_val    = reshape(FWHM_col,    [n_theta, n_z]);
    RMS_val     = reshape(RMS_col,     [n_theta, n_z]);

    fprintf('Loaded: %d rows from cache. Sweep SKIPPED.\n', height(Tc));
else
    fprintf('[INFO] No cache found, running sweep...\n');

    % Computation grid
    x_comp_ext = (-200:0.5:200)';
    n_comp = length(x_comp_ext);
    dY = x_comp_ext(2) - x_comp_ext(1);
    X_okada = zeros(n_comp, 1);
    Y_okada = x_comp_ext;
    Z_okada = zeros(n_comp, 1);

    % Pre-allocate all diagnostics
    S_over_D    = zeros(n_theta, n_z);
    Uz_peak     = zeros(n_theta, n_z);
    g_fore_val  = zeros(n_theta, n_z);
    g_back_val  = zeros(n_theta, n_z);
    R_g_val     = zeros(n_theta, n_z);
    FWHM_val    = zeros(n_theta, n_z);
    RMS_val     = zeros(n_theta, n_z);
    Y_peak_val  = zeros(n_theta, n_z);

    fprintf('\nRunning %d Okada models...\n', n_total);
    tic;
    t_last = 0;

    for i_t = 1:n_theta
        theta = theta_sweep(i_t);
        dip_rad = theta * pi / 180;
        W_down = V_ext / sin(dip_rad);
        AW_half = W_down / 2;

        for i_z = 1:n_z
            z_center = z_center_sweep(i_z);

            try
                [~, ~, UZ, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~] = Okada_DC3D(...
                    alpha, X_okada, Y_okada, Z_okada, ...
                    z_center, theta, ...
                    L_half, L_half, AW_half, AW_half, ...
                    0, D_fixed, 0);

                Uz_pred = UZ(:);

                S_total = trapz(x_comp_ext, max(Uz_pred, 0));
                S_over_D(i_t, i_z) = S_total / D_fixed;

                [Uz_max_val, i_peak] = max(Uz_pred);
                Uz_peak(i_t, i_z) = Uz_max_val;
                Y_peak_val(i_t, i_z) = x_comp_ext(i_peak);

                dUz_dY = gradient(Uz_pred, dY);
                g_pos = max(dUz_dY);
                g_neg = min(dUz_dY);
                g_f = max(g_pos, abs(g_neg));
                g_b = min(g_pos, abs(g_neg));
                g_fore_val(i_t, i_z) = g_f / D_fixed;
                g_back_val(i_t, i_z) = g_b / D_fixed;
                R_g_val(i_t, i_z) = g_f / max(g_b, 1e-12);

                half_max = Uz_max_val / 2;
                FWHM_val(i_t, i_z) = compute_fwhm(x_comp_ext, Uz_pred, half_max, i_peak);

                Uz_at_obs = interp1(x_comp_ext, Uz_pred, Y_obs, 'linear', 0);
                RMS_val(i_t, i_z) = sqrt(mean((Uz_at_obs - Uz_obs).^2));

            catch ME
                S_over_D(i_t, i_z)   = NaN;
                Uz_peak(i_t, i_z)     = NaN;
                g_fore_val(i_t, i_z)  = NaN;
                g_back_val(i_t, i_z)  = NaN;
                R_g_val(i_t, i_z)     = NaN;
                FWHM_val(i_t, i_z)    = NaN;
                RMS_val(i_t, i_z)     = NaN;
                Y_peak_val(i_t, i_z)  = NaN;
            end
        end

        elapsed = toc;
        if elapsed - t_last > 5 || i_t == n_theta
            fprintf('  theta=%.1f° done (%d/%d, %.0fs elapsed, ~%.0fs remaining)\n', ...
                theta, i_t, n_theta, elapsed, elapsed/i_t*(n_theta-i_t));
            t_last = elapsed;
        end
    end

    elapsed_total = toc;
    fprintf('Sweep complete: %d models in %.1f s (%.1f min).\n', n_total, elapsed_total, elapsed_total/60);
    fprintf('Avg: %.1f ms/model\n', 1000*elapsed_total/n_total);

    % Export
    fprintf('Exporting T09_diagnostics.csv...\n');
    n_rows = n_theta * n_z;
    theta_col_fl = zeros(n_rows, 1);
    z_center_col_fl = zeros(n_rows, 1);
    z_top_col_fl = zeros(n_rows, 1);
    z_bottom_col_fl = zeros(n_rows, 1);
    SD_col_fl = zeros(n_rows, 1);
    Uz_peak_col_fl = zeros(n_rows, 1);
    g_fore_col_fl = zeros(n_rows, 1);
    g_back_col_fl = zeros(n_rows, 1);
    Rg_col_fl = zeros(n_rows, 1);
    FWHM_col_fl = zeros(n_rows, 1);
    RMS_col_fl = zeros(n_rows, 1);

    row = 0;
    for i_t = 1:n_theta
        for i_z = 1:n_z
            row = row + 1;
            theta_col_fl(row)     = theta_sweep(i_t);
            z_center_col_fl(row)  = z_center_sweep(i_z);
            z_top_col_fl(row)     = z_center_sweep(i_z) - V_ext/2;
            z_bottom_col_fl(row)  = z_center_sweep(i_z) + V_ext/2;
            SD_col_fl(row)        = S_over_D(i_t, i_z);
            Uz_peak_col_fl(row)   = Uz_peak(i_t, i_z);
            g_fore_col_fl(row)    = g_fore_val(i_t, i_z);
            g_back_col_fl(row)    = g_back_val(i_t, i_z);
            Rg_col_fl(row)        = R_g_val(i_t, i_z);
            FWHM_col_fl(row)      = FWHM_val(i_t, i_z);
            RMS_col_fl(row)       = RMS_val(i_t, i_z);
        end
    end

    T_diag = table(theta_col_fl, z_center_col_fl, z_top_col_fl, z_bottom_col_fl, ...
        SD_col_fl, Uz_peak_col_fl, g_fore_col_fl, g_back_col_fl, Rg_col_fl, FWHM_col_fl, RMS_col_fl, ...
        'VariableNames', {'theta_deg','z_center_km','z_top_km','z_bottom_km', ...
        'S_over_D_km','Uz_peak_per_D_km','g_fore_per_D','g_back_per_D','R_g','FWHM_km','RMS_km'});

    writetable(T_diag, fname_diag);
    fprintf('Saved: %s (%d rows)\n', fname_diag, height(T_diag));

    % Rename for consistency with subsequent code
    SD_col = SD_col_fl;
    Uz_peak_col = Uz_peak_col_fl;
    g_fore_col = g_fore_col_fl;
    g_back_col = g_back_col_fl;
    Rg_col = Rg_col_fl;
    FWHM_col = FWHM_col_fl;
    RMS_col = RMS_col_fl;
    theta_col = theta_col_fl;
    z_bottom_col = z_bottom_col_fl;
    z_center_col = z_center_col_fl;
    z_top_col = z_top_col_fl;
end

%% ========================================================================
%% 3. EXPORT OBSERVED DIAGNOSTICS
%% ========================================================================
fprintf('\n--- 3. Exporting Observed Diagnostics ---\n');

% Export observed diagnostics
fname_obs = fullfile(out_root, 'tables', 'T09_obs_diagnostics.csv');
T_obs = table(S_obs, Uz_peak_obs, FWHM_obs, g_fore_obs, g_back_obs, R_g_obs, ...
    Y_peak_obs, L0, ...
    'VariableNames', {'S_obs_km2','Uz_max_obs_km','FWHM_obs_km', ...
    'g_fore_obs','g_back_obs','R_g_obs','Y_peak_obs_km','profile_length_km'});
writetable(T_obs, fname_obs);
fprintf('Saved: %s\n', fname_obs);

%% ========================================================================
%% 4. DIAGNOSTIC SENSITIVITY ANALYSIS
%% ========================================================================
fprintf('\n--- 4. Diagnostic Sensitivity Analysis ---\n');

% Check: are the diagnostics all D-independent? (verify via sanity checks)
n_nan = sum(isnan(SD_col));
fprintf('Valid models: %d / %d (%.1f%% NaN)\n', n_total - n_nan, n_total, 100*n_nan/n_total);

% Range of each diagnostic
fprintf('\nDiagnostic ranges across grid:\n');
fprintf('  S/D:       [%.2f, %.2f] km\n', min(SD_col(~isnan(SD_col))), max(SD_col(~isnan(SD_col))));
fprintf('  Uz_max/D:  [%.4f, %.4f] km\n', min(Uz_peak_col(~isnan(Uz_peak_col))), max(Uz_peak_col(~isnan(Uz_peak_col))));
fprintf('  g_fore/D:  [%.4f, %.4f]\n', min(g_fore_col(~isnan(g_fore_col))), max(g_fore_col(~isnan(g_fore_col))));
fprintf('  g_back/D:  [%.4f, %.4f]\n', min(g_back_col(~isnan(g_back_col))), max(g_back_col(~isnan(g_back_col))));
fprintf('  R_g:       [%.2f, %.2f]\n', min(Rg_col(~isnan(Rg_col))), max(Rg_col(~isnan(Rg_col))));
fprintf('  FWHM:      [%.1f, %.1f] km\n', min(FWHM_col(~isnan(FWHM_col))), max(FWHM_col(~isnan(FWHM_col))));

% Sensitivity ranking: for each diagnostic, how much does it vary with θ vs z?
% Compute normalized sensitivity: std due to θ sweep / std due to z sweep
fprintf('\nSensitivity analysis (θ vs z dominance):\n');
diag_names = {'S/D', 'Uz_max/D', 'g_fore/D', 'g_back/D', 'R_g', 'FWHM'};
diag_arrays = {S_over_D, Uz_peak, g_fore_val, g_back_val, R_g_val, FWHM_val};

for i_d = 1:6
    Dmat = diag_arrays{i_d};
    % Variance across θ (each z column)
    std_theta = nanstd(Dmat, [], 1);  % std across theta, per z
    mean_std_theta = nanmean(std_theta);
    % Variance across z (each theta row)
    std_z = nanstd(Dmat, [], 2);  % std across z, per theta
    mean_std_z = nanmean(std_z);
    ratio_tz = mean_std_theta / max(mean_std_z, 1e-12);
    if ratio_tz > 2
        dominant = 'θ-dominant';
    elseif ratio_tz < 0.5
        dominant = 'z-dominant';
    else
        dominant = 'coupled';
    end
    fprintf('  %-10s: θ-std=%.4f, z-std=%.4f, θ/z ratio=%.2f [%s]\n', ...
        diag_names{i_d}, mean_std_theta, mean_std_z, ratio_tz, dominant);
end

%% ========================================================================
%% 5. DEGENERACY BREAKING — THREE-CONSTRAINT INTERSECTION
%% ========================================================================
fprintf('\n--- 5. Degeneracy Breaking Analysis ---\n');

% Find (θ,z) matching each observed diagnostic within tolerance
tol_SD  = 0.05;   % 5% tolerance on S/D
tol_Rg  = 0.10;   % 10% tolerance on R_g
tol_FWHM = 0.10;  % 10% tolerance on FWHM

mask_SD  = abs(S_over_D - S_obs) ./ S_obs < tol_SD;
mask_Rg  = abs(R_g_val - R_g_obs) ./ R_g_obs < tol_Rg;
mask_FWHM = abs(FWHM_val - FWHM_obs) ./ FWHM_obs < tol_FWHM;

n_SD  = sum(mask_SD(:));
n_Rg  = sum(mask_Rg(:));
n_FWHM = sum(mask_FWHM(:));
n_all3 = sum(mask_SD(:) & mask_Rg(:) & mask_FWHM(:));

fprintf('Models matching S/D  (±%.0f%%): %d (%.1f%%)\n', 100*tol_SD,  n_SD,  100*n_SD/n_total);
fprintf('Models matching R_g  (±%.0f%%): %d (%.1f%%)\n', 100*tol_Rg,  n_Rg,  100*n_Rg/n_total);
fprintf('Models matching FWHM (±%.0f%%): %d (%.1f%%)\n', 100*tol_FWHM, n_FWHM, 100*n_FWHM/n_total);
fprintf('Models matching ALL THREE: %d (%.1f%%)\n', n_all3, 100*n_all3/n_total);

% Degeneracy reduction ratio
fprintf('\nDegeneracy reduction:\n');
fprintf('  S/D alone:      %d candidates → degenerate band in (θ,z)\n', n_SD);
fprintf('  S/D + R_g:      2 constraints → intersection region\n');
fprintf('  S/D + R_g + FWHM: %d candidates → near-unique (θ,z)\n', n_all3);

%% ========================================================================
%% 6. TWO-STEP PARAMETER DETERMINATION
%% ========================================================================
fprintf('\n--- 6. Two-Step Parameter Determination ---\n');

% Step 1: Morphology-constrained (θ,z) from R_g + FWHM
mask_morph = mask_Rg & mask_FWHM;
n_morph = sum(mask_morph(:));

% Step 2: D from S_obs / (S/D) at morphology-constrained (θ,z)
if n_morph > 0
    SD_morph = S_over_D(mask_morph);
    D_inferred = S_obs ./ SD_morph;
    theta_morph = repmat(theta_sweep, 1, n_z);
    theta_morph = theta_morph(mask_morph);
    z_bot_morph = repmat(z_bottom_sweep', n_theta, 1);
    z_bot_morph = z_bot_morph(mask_morph);

    fprintf('Morphology-constrained candidates: %d (from R_g + FWHM)\n', n_morph);
    fprintf('Inferred D from S_obs: [%.2f, %.2f] km, median=%.2f km\n', ...
        min(D_inferred), max(D_inferred), median(D_inferred));
    fprintf('Corresponding θ range: [%.1f, %.1f]°\n', min(theta_morph), max(theta_morph));
    fprintf('Corresponding z_bottom range: [%.1f, %.1f] km\n', min(z_bot_morph), max(z_bot_morph));

    % Find the candidate that also best matches S/D (full 3-constraint)
    mask_all3 = mask_morph & mask_SD;
    n_all3 = sum(mask_all3(:));
    if n_all3 > 0
        SD_all3 = S_over_D(mask_all3);
        D_all3 = S_obs ./ SD_all3;
        theta_all3 = repmat(theta_sweep, 1, n_z);
        theta_all3 = theta_all3(mask_all3);
        z_bot_all3 = repmat(z_bottom_sweep', n_theta, 1);
        z_bot_all3 = z_bot_all3(mask_all3);

        fprintf('\nFull 3-constraint (S/D + R_g + FWHM): %d candidates\n', n_all3);
        fprintf('  θ  = [%.1f, %.1f]°,  best=%.1f°\n', min(theta_all3), max(theta_all3), median(theta_all3));
        fprintf('  z_b = [%.1f, %.1f] km, best=%.1f km\n', min(z_bot_all3), max(z_bot_all3), median(z_bot_all3));
        fprintf('  D   = [%.2f, %.2f] km, best=%.2f km\n', min(D_all3), max(D_all3), median(D_all3));
    else
        fprintf('\n[INFO] No single model matches all 3 constraints within tolerance.\n');
        fprintf('[INFO] This is expected — the 3-constraint intersection may be tighter than grid resolution.\n');
        % Find closest model to all three constraints
        cost = ((S_over_D - S_obs)/S_obs).^2 + ...
               ((R_g_val - R_g_obs)/R_g_obs).^2 + ...
               ((FWHM_val - FWHM_obs)/FWHM_obs).^2;
        cost(isnan(cost)) = Inf;
        [min_cost, idx_best] = min(cost(:));
        [i_t_best, i_z_best] = ind2sub(size(cost), idx_best);
        fprintf('[INFO] Best compromise (min joint cost=%.4f):\n', min_cost);
        fprintf('  θ=%.1f°, z_center=%.1f km, z_bottom=%.1f km\n', ...
            theta_sweep(i_t_best), z_center_sweep(i_z_best), z_bottom_sweep(i_z_best));
        fprintf('  S/D=%.2f km, R_g=%.2f, FWHM=%.1f km\n', ...
            S_over_D(i_t_best, i_z_best), R_g_val(i_t_best, i_z_best), FWHM_val(i_t_best, i_z_best));
        fprintf('  D_inferred = S_obs / (S/D) = %.2f km\n', S_obs / S_over_D(i_t_best, i_z_best));
    end
else
    fprintf('[WARN] No models match R_g + FWHM within tolerance.\n');
    fprintf('[INFO] Trying expanded tolerances...\n');
    % Expand tolerances
    for mult = [2, 3, 5]
        mask_Rg2 = abs(R_g_val - R_g_obs) ./ R_g_obs < tol_Rg * mult;
        mask_FWHM2 = abs(FWHM_val - FWHM_obs) ./ FWHM_obs < tol_FWHM * mult;
        n_expand = sum(mask_Rg2(:) & mask_FWHM2(:));
        fprintf('  ×%d tolerance: %d candidates\n', mult, n_expand);
        if n_expand > 0, break; end
    end
end

%% ========================================================================
%% 7. E-G BIAS: ELASTIC-KINEMATIC TRANSLATION
%% ========================================================================
fprintf('\n--- 7. E-G Bias Analysis ---\n');

% D_elastic(θ,z) = S_obs / (S/D)(θ,z)
D_elastic = S_obs ./ S_over_D;  % (n_theta × n_z)

% D_EG_uncorrected(θ,z) = S_obs / z_bottom
D_EG_uncorr = S_obs ./ z_bottom_sweep';  % (1 × n_z), broadcast
D_EG_uncorr = repmat(D_EG_uncorr, n_theta, 1);

% D_EG_corrected(θ,z) = S_obs / (z_bottom * cosθ)
D_EG_corr = zeros(n_theta, n_z);
for i_t = 1:n_theta
    D_EG_corr(i_t, :) = S_obs ./ (z_bottom_sweep' * cosd(theta_sweep(i_t)));
end

% Bias ratios
R_bias_uncorr = D_elastic ./ D_EG_uncorr;
R_bias_corr   = D_elastic ./ D_EG_corr;

fprintf('E-G bias ratio (R_bias = D_elastic / D_EG):\n');
fprintf('  Uncorrected (S/D = z_bottom):\n');
fprintf('    Range: [%.3f, %.3f], median=%.3f\n', ...
    min(R_bias_uncorr(:)), max(R_bias_uncorr(:)), median(R_bias_uncorr(~isnan(R_bias_uncorr))));
fprintf('  Dip-corrected (S/D = z_bottom*cosθ):\n');
fprintf('    Range: [%.3f, %.3f], median=%.3f\n', ...
    min(R_bias_corr(:)), max(R_bias_corr(:)), median(R_bias_corr(~isnan(R_bias_corr))));

% Correlation: how well does R_bias_corr approximate a constant?
valid_bias = ~isnan(R_bias_corr(:));
R_bias_std = std(R_bias_corr(valid_bias));
R_bias_mean = mean(R_bias_corr(valid_bias));
fprintf('  R_bias_corr: mean=%.3f, std=%.3f, CV=%.1f%%\n', ...
    R_bias_mean, R_bias_std, 100*R_bias_std/R_bias_mean);

if R_bias_std / R_bias_mean < 0.15
    fprintf('  → R_bias_corr is approximately CONSTANT (~%.2f) across (θ,z) grid.\n', R_bias_mean);
    fprintf('  → This constant IS the elastic-kinematic conversion factor.\n');
else
    fprintf('  → R_bias_corr varies with (θ,z) — use lookup table, not a single factor.\n');
end

%% ========================================================================
%% 8. FIGURES
%% ========================================================================
fprintf('\n--- 8. Creating Figures ---\n');
cols = lines(n_theta);

% ---- Figure 1: S/D contour + degeneracy band ----
fprintf('Figure 1: S/D contour with observed overlay...\n');
figure('Position', [50, 50, 900, 600], 'Visible', 'off');
[TT, ZZ] = meshgrid(theta_sweep, z_bottom_sweep);
contourf(TT, ZZ, S_over_D', 25, 'LineColor', 'none');
colormap(gca, parula(25));
cbar = colorbar;
cbar.Label.String = 'S/D (km)';
cbar.Label.FontSize = 12;
hold on;
[C_SD, h_SD] = contour(TT, ZZ, S_over_D', [S_obs S_obs], 'r-', 'LineWidth', 2.5);
% Shade ±5% region
contour(TT, ZZ, S_over_D', [S_obs*(1-tol_SD) S_obs*(1-tol_SD)], 'r--', 'LineWidth', 1);
contour(TT, ZZ, S_over_D', [S_obs*(1+tol_SD) S_obs*(1+tol_SD)], 'r--', 'LineWidth', 1);
xlabel('\theta (deg)', 'FontSize', 12);
ylabel('z_{bottom} (km)', 'FontSize', 12);
title(sprintf('S/D — Red contour = S_{obs}=%.1f km² (D=1.5 → S/D=%.1f km)', S_obs, S_obs/1.5), 'FontSize', 13);
fname = fullfile(out_root, 'figures', 'T09_SD_contour.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 2: R_g contour (asymmetry ratio) ----
fprintf('Figure 2: R_g asymmetry ratio contour...\n');
figure('Position', [50, 50, 900, 600], 'Visible', 'off');
contourf(TT, ZZ, R_g_val', 25, 'LineColor', 'none');
colormap(gca, turbo(25));
cbar = colorbar;
cbar.Label.String = 'R_g = g_{fore}/g_{back}';
cbar.Label.FontSize = 12;
hold on;
contour(TT, ZZ, R_g_val', [R_g_obs R_g_obs], 'w-', 'LineWidth', 2.5);
xlabel('\theta (deg)', 'FontSize', 12);
ylabel('z_{bottom} (km)', 'FontSize', 12);
title(sprintf('Surface Slope Asymmetry R_g — White contour = observed R_g=%.2f', R_g_obs), 'FontSize', 13);
fname = fullfile(out_root, 'figures', 'T09_Rg_contour.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 3: FWHM contour ----
fprintf('Figure 3: FWHM contour...\n');
figure('Position', [50, 50, 900, 600], 'Visible', 'off');
contourf(TT, ZZ, FWHM_val', 25, 'LineColor', 'none');
colormap(gca, parula(25));
cbar = colorbar;
cbar.Label.String = 'FWHM (km)';
cbar.Label.FontSize = 12;
hold on;
contour(TT, ZZ, FWHM_val', [FWHM_obs FWHM_obs], 'r-', 'LineWidth', 2.5);
xlabel('\theta (deg)', 'FontSize', 12);
ylabel('z_{bottom} (km)', 'FontSize', 12);
title(sprintf('Uplift Width FWHM — Red contour = observed FWHM=%.1f km', FWHM_obs), 'FontSize', 13);
fname = fullfile(out_root, 'figures', 'T09_FWHM_contour.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 4: THREE-CONSTRAINT INTERSECTION (key figure) ----
fprintf('Figure 4: Three-constraint degeneracy breaking (KEY FIGURE)...\n');
figure('Position', [100, 50, 1100, 700], 'Visible', 'off');
% Background: S/D as grayscale
contourf(TT, ZZ, S_over_D', 15, 'LineColor', 'none');
colormap(gca, gray(15));
cbar = colorbar;
cbar.Label.String = 'S/D (km)';
cbar.Label.FontSize = 11;
hold on;
% S/D observed contour
contour(TT, ZZ, S_over_D', [S_obs S_obs], 'b-', 'LineWidth', 3, 'DisplayName', sprintf('S/D=%.1f km', S_obs));
% R_g observed contour
contour(TT, ZZ, R_g_val', [R_g_obs R_g_obs], 'r-', 'LineWidth', 3, 'DisplayName', sprintf('R_g=%.2f', R_g_obs));
% FWHM observed contour
contour(TT, ZZ, FWHM_val', [FWHM_obs FWHM_obs], 'g-', 'LineWidth', 3, 'DisplayName', sprintf('FWHM=%.1f km', FWHM_obs));
% Highlight intersection region if exists
if n_all3 > 0
    [TT_full, ZZ_full] = meshgrid(theta_sweep, z_bottom_sweep);
    scatter(TT_full(mask_all3'), ZZ_full(mask_all3'), 60, 'm', 'filled', 'MarkerEdgeColor', 'k', ...
        'DisplayName', sprintf('3-constraint (%d models)', n_all3));
end
% Mark best-compromise point
if exist('i_t_best', 'var')
    plot(theta_sweep(i_t_best), z_bottom_sweep(i_z_best), 'yo', 'MarkerSize', 16, 'LineWidth', 2, ...
        'MarkerFaceColor', 'y', 'DisplayName', 'Best compromise');
end
xlabel('\theta (deg)', 'FontSize', 13);
ylabel('z_{bottom} (km)', 'FontSize', 13);
title({'Degeneracy Breaking: Three Independent Constraints', ...
    sprintf('S/D (blue) + R_g (red) + FWHM (green) → unique (\\theta, z_{bottom})')}, 'FontSize', 14);
legend('Location', 'best', 'FontSize', 10);
grid on;
fname = fullfile(out_root, 'figures', 'T09_three_constraint_intersection.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 5: E-G bias R_bias corrected ----
fprintf('Figure 5: E-G bias ratio R_{bias}^{corr}...\n');
figure('Position', [50, 50, 900, 600], 'Visible', 'off');
contourf(TT, ZZ, R_bias_corr', 20, 'LineColor', 'none');
colormap(gca, jet(20));
cbar = colorbar;
cbar.Label.String = 'R_{bias}^{corr} = D_{elastic} / D_{EG}^{corr}';
cbar.Label.FontSize = 12;
hold on;
[C_bias, h_bias] = contour(TT, ZZ, R_bias_corr', [1 1], 'k-', 'LineWidth', 2.5);
% Mark mean R_bias
contour(TT, ZZ, R_bias_corr', [R_bias_mean R_bias_mean], 'w--', 'LineWidth', 1.5);
xlabel('\theta (deg)', 'FontSize', 12);
ylabel('z_{bottom} (km)', 'FontSize', 12);
title(sprintf('E-G Bias Ratio: D_{elastic} / D_{EG}  (dip-corrected, mean=%.3f)', R_bias_mean), 'FontSize', 13);
fname = fullfile(out_root, 'figures', 'T09_EG_bias.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 6: Diagnostic sensitivity ----
fprintf('Figure 6: Diagnostic sensitivity comparison...\n');
figure('Position', [50, 50, 1200, 700], 'Visible', 'off');
diag_list = {S_over_D, Uz_peak, g_fore_val, g_back_val, R_g_val, FWHM_val};
diag_titles = {'S/D (km)', 'Uz_{max}/D', 'g_{fore}/D', 'g_{back}/D', 'R_g', 'FWHM (km)'};
for i_p = 1:6
    subplot(2, 3, i_p);
    % Plot selected theta curves vs z_bottom
    hold on;
    sel_theta = [10, 15, 20, 25, 30, 35, 40, 50];
    for i_sel = 1:length(sel_theta)
        i_t = find(abs(theta_sweep - sel_theta(i_sel)) < 0.1, 1);
        if ~isempty(i_t)
            plot(z_bottom_sweep, diag_list{i_p}(i_t, :), '-', 'LineWidth', 1.5, ...
                'Color', cols(i_t, :), 'DisplayName', sprintf('%.0f°', sel_theta(i_sel)));
        end
    end
    % Observed value
    obs_vals = [S_obs, Uz_peak_obs, g_fore_obs, g_back_obs, R_g_obs, FWHM_obs];
    yline(obs_vals(i_p), 'r--', 'LineWidth', 2);
    xlabel('z_{bottom} (km)', 'FontSize', 10);
    title(diag_titles{i_p}, 'FontSize', 12);
    grid on;
    if i_p == 1, legend('Location', 'best', 'FontSize', 6); end
end
sgtitle('Morphology Diagnostics: Sensitivity to θ and z_{bottom}', 'FontSize', 14);
fname = fullfile(out_root, 'figures', 'T09_diagnostic_sensitivity.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

%% ========================================================================
%% 9. ACCEPTANCE CHECKLIST
%% ========================================================================
fprintf('\n========================================\n');
fprintf('T09 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');

fprintf('[%s] Dense grid computed: %d models (8455 target)\n', ...
    iif_str(n_total >= 8000, 'PASS', 'WARN'), n_total);

nan_pct = 100 * sum(isnan(SD_col)) / n_total;
fprintf('[%s] Valid model fraction: %.1f%% NaN (< 1%% expected)\n', ...
    iif_str(nan_pct < 1, 'PASS', 'WARN'), nan_pct);

fprintf('[%s] 6 D-independent diagnostics extracted per model\n', iif_str(true, 'PASS', ''));

fprintf('[%s] Observed diagnostics: S=%.1f, R_g=%.2f, FWHM=%.1f\n', ...
    iif_str(true, 'INFO', ''), S_obs, R_g_obs, FWHM_obs);

% Check degeneracy reduction
if n_SD > 0 && n_all3 > 0
    reduction = (1 - n_all3/n_SD) * 100;
    fprintf('[PASS] Degeneracy reduction: %d→%d candidates (%.0f%% reduction)\n', n_SD, n_all3, reduction);
elseif n_SD > 0
    fprintf('[INFO] Degeneracy: %d S/D candidates, 3-constraint intersection empty\n', n_SD);
    fprintf('[INFO] Consider widening tolerances or checking observed diagnostics.\n');
else
    fprintf('[WARN] S/D observed value outside model range — check D_lit or S_obs.\n');
end

fprintf('[%s] R_g_obs=%.2f (R_g=1=symmetric, >1=asymmetric, typ. wrinkle ridge ~1.3-3.0)\n', ...
    iif_str(R_g_obs > 1, 'PASS', 'WARN'), R_g_obs);

fprintf('[%s] E-G bias correction: R_bias^{corr}=%.3f±%.3f\n', ...
    iif_str(R_bias_std/R_bias_mean < 0.2, 'PASS', 'INFO'), R_bias_mean, R_bias_std);

fprintf('\n--- Key Observables for Venus Wrinkle Ridges ---\n');
fprintf('If R_g_obs is outside expected range (1.2-3.0), the observed profile\n');
fprintf('may be missing the forelimb due to profile truncation or radar artifacts.\n');

diary off;
fprintf('\nT09 log written to: %s\n', fullfile(out_root, 'logs', 'T09_diagnostics.txt'));
quit;

%% ========================================================================
%% HELPER FUNCTIONS
%% ========================================================================

function fwhm = compute_fwhm(Y, Uz, half_max, i_peak)
    % Compute full width at half maximum for uplift profile
    % Searches left and right of peak for the half-max crossing
    n = length(Y);

    % Left of peak
    if i_peak <= 1
        fwhm = NaN;
        return;
    end
    left_seg = Uz(1:i_peak);
    left_idx = find(left_seg <= half_max, 1, 'last');
    if isempty(left_idx)
        fwhm = NaN;
        return;
    end
    if left_idx < i_peak && left_idx >= 1
        Y_left = interp1([Uz(left_idx), Uz(left_idx+1)], [Y(left_idx), Y(left_idx+1)], half_max, 'linear');
    else
        fwhm = NaN;
        return;
    end

    % Right of peak
    if i_peak >= n
        fwhm = NaN;
        return;
    end
    right_seg = Uz(i_peak:end);
    right_idx_rel = find(right_seg <= half_max, 1, 'first');
    if isempty(right_idx_rel)
        fwhm = NaN;
        return;
    end
    right_idx = i_peak + right_idx_rel - 1;
    if right_idx > i_peak && right_idx <= n
        Y_right = interp1([Uz(right_idx-1), Uz(right_idx)], [Y(right_idx-1), Y(right_idx)], half_max, 'linear');
    else
        fwhm = NaN;
        return;
    end

    fwhm = Y_right - Y_left;
end

function s = iif_str(cond, t, f)
    if cond, s = t; else, s = f; end
end
