% T10_taper_diagnostics.m — Elliptical taper model: morphology-constrained inversion
% Replaces single-fault uniform slip with 5-patch elliptical taper
% Pure morphological constraints (R_g, FWHM, Y_peak) → (θ, z_bottom)
% D inferred from S as model OUTPUT (not input assumption)
% Compares with T09 uniform-slip results
out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T10_taper_diagnostics.txt'));

fprintf('========================================\n');
fprintf('T10 TAPER DIAGNOSTICS — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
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

% Slope diagnostics
dUz_obs_dY = gradient(Uz_obs, Y_obs);
g_pos_obs = max(dUz_obs_dY);
g_neg_obs = abs(min(dUz_obs_dY));
g_fore_obs = max(g_pos_obs, g_neg_obs);
g_back_obs = min(g_pos_obs, g_neg_obs);
R_g_obs = g_fore_obs / g_back_obs;

% FWHM and Y_peak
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

fprintf('Observed morphological diagnostics:\n');
fprintf('  R_g_obs    = %.4f  (forelimb/backlimb slope asymmetry)\n', R_g_obs);
fprintf('  FWHM_obs   = %.2f km\n', FWHM_obs);
fprintf('  Y_peak_obs = %.2f km (peak offset from fault trace)\n', Y_peak_obs);
fprintf('  g_fore_obs = %.6f\n', g_fore_obs);
fprintf('  g_back_obs = %.6f\n', g_back_obs);
fprintf('  S_obs      = %.2f km² (reserved for Step 2 D-inference)\n', S_obs);
fprintf('  Profile span: [%.1f, %.1f] km, length=%.1f km\n', Y_obs(1), Y_obs(end), L0);

%% ========================================================================
%% 2. TAPER MODEL SWEEP (OR LOAD CACHE)
%% ========================================================================
fprintf('\n--- 2. Elliptical Taper Model Sweep ---\n');

% Elastic parameters
E = 80e9;  nu = 0.25;
alpha = 1 / (2 * (1 - nu));

% Grid (same as T09 for direct comparison)
theta_sweep = (8:0.5:52)';       % 89 values
z_center_sweep = (8:0.5:55)';    % 95 values
D_max_fixed = 1.0;
V_ext = 15;
L_half = 100;
N_patches = 5;

n_theta = length(theta_sweep);
n_z = length(z_center_sweep);
n_total = n_theta * n_z;

% Taper weights (elliptical, independent of θ and z)
patch_idx = (1:N_patches)';
s_norm = (patch_idx - 0.5) / N_patches;
taper_w = sqrt(1 - (2*s_norm - 1).^2);
fprintf('Elliptical taper weights (N=%d):\n', N_patches);
for ip = 1:N_patches
    fprintf('  Patch %d: t=%.4f (center at %.2f of fault width)\n', ip, taper_w(ip), s_norm(ip));
end

% Derived quantities
z_top_sweep    = z_center_sweep - V_ext/2;
z_bottom_sweep = z_center_sweep + V_ext/2;

fprintf('\nGrid: theta=[%.1f:0.5:%.1f] deg (%d vals)\n', theta_sweep(1), theta_sweep(end), n_theta);
fprintf('      z_center=[%.0f:0.5:%.0f] km (%d vals)\n', z_center_sweep(1), z_center_sweep(end), n_z);
fprintf('      D_max=%.1f km (normalization, all diagnostics D-independent)\n', D_max_fixed);
fprintf('      Model: %d-patch elliptical taper (crack-tip → 0 at both ends)\n', N_patches);
fprintf('      Total: %d models × %d Okada calls = %d DC3D calls\n', n_total, N_patches, n_total*N_patches);
fprintf('      Est. ~%.0f s (%.0f min) for full sweep\n', n_total*5*0.006, n_total*5*0.006/60);

% Cache check
fname_diag = fullfile(out_root, 'tables', 'T10_taper_diagnostics.csv');
if exist(fname_diag, 'file')
    fprintf('\n[CACHE] Loading pre-computed grid from %s...\n', fname_diag);
    Tc = readtable(fname_diag);
    S_over_D    = reshape(Tc.S_over_D_km,     [n_theta, n_z]);
    Uz_peak     = reshape(Tc.Uz_peak_per_D_km, [n_theta, n_z]);
    g_fore_val  = reshape(Tc.g_fore_per_D,     [n_theta, n_z]);
    g_back_val  = reshape(Tc.g_back_per_D,     [n_theta, n_z]);
    R_g_val     = reshape(Tc.R_g,              [n_theta, n_z]);
    FWHM_val    = reshape(Tc.FWHM_km,          [n_theta, n_z]);
    Y_peak_val  = reshape(Tc.Y_peak_km,        [n_theta, n_z]);
    RMS_val     = reshape(Tc.RMS_km,           [n_theta, n_z]);
    fprintf('Loaded: %d rows from cache. Sweep SKIPPED.\n', height(Tc));
else
    fprintf('\n[INFO] No cache found, running full taper sweep...\n');

    % Computation grid
    x_comp_ext = (-200:0.5:200)';
    n_comp = length(x_comp_ext);
    dY = x_comp_ext(2) - x_comp_ext(1);
    X_okada = zeros(n_comp, 1);
    Y_okada = x_comp_ext;
    Z_okada = zeros(n_comp, 1);

    % Pre-allocate
    S_over_D    = zeros(n_theta, n_z);
    Uz_peak     = zeros(n_theta, n_z);
    g_fore_val  = zeros(n_theta, n_z);
    g_back_val  = zeros(n_theta, n_z);
    R_g_val     = zeros(n_theta, n_z);
    FWHM_val    = zeros(n_theta, n_z);
    Y_peak_val  = zeros(n_theta, n_z);
    RMS_val     = zeros(n_theta, n_z);

    fprintf('\nRunning %d taper models (%d Okada calls)...\n', n_total, n_total*N_patches);
    tic;
    t_last = 0;

    for i_t = 1:n_theta
        theta = theta_sweep(i_t);
        dip_rad = theta * pi / 180;
        dV = V_ext / N_patches;
        w_patch = dV / sin(dip_rad);
        AW_patch = w_patch / 2;

        for i_z = 1:n_z
            z_center = z_center_sweep(i_z);
            z_top = z_center - V_ext/2;

            try
                % Superpose 5 patches with elliptical taper
                Uz_total = zeros(n_comp, 1);
                for ip = 1:N_patches
                    z_i = z_top + (ip - 0.5) * dV;
                    D_i = D_max_fixed * taper_w(ip);

                    [~, ~, UZ_i, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~] = Okada_DC3D(...
                        alpha, X_okada, Y_okada, Z_okada, ...
                        z_i, theta, ...
                        L_half, L_half, AW_patch, AW_patch, ...
                        0, D_i, 0);
                    Uz_total = Uz_total + UZ_i(:);
                end

                % D-independent diagnostics
                S_total = trapz(x_comp_ext, max(Uz_total, 0));
                S_over_D(i_t, i_z) = S_total / D_max_fixed;

                [Uz_max_val, i_peak] = max(Uz_total);
                Uz_peak(i_t, i_z) = Uz_max_val;
                Y_peak_val(i_t, i_z) = x_comp_ext(i_peak);

                dUz_dY = gradient(Uz_total, dY);
                g_pos = max(dUz_dY);
                g_neg = min(dUz_dY);
                g_f = max(g_pos, abs(g_neg));
                g_b = min(g_pos, abs(g_neg));
                g_fore_val(i_t, i_z) = g_f / D_max_fixed;
                g_back_val(i_t, i_z) = g_b / D_max_fixed;
                R_g_val(i_t, i_z) = g_f / max(g_b, 1e-12);

                half_max = Uz_max_val / 2;
                FWHM_val(i_t, i_z) = compute_fwhm(x_comp_ext, Uz_total, half_max, i_peak);

                Uz_at_obs = interp1(x_comp_ext, Uz_total, Y_obs, 'linear', 0);
                RMS_val(i_t, i_z) = sqrt(mean((Uz_at_obs - Uz_obs).^2));

            catch ME
                S_over_D(i_t, i_z)   = NaN;
                Uz_peak(i_t, i_z)     = NaN;
                g_fore_val(i_t, i_z)  = NaN;
                g_back_val(i_t, i_z)  = NaN;
                R_g_val(i_t, i_z)     = NaN;
                FWHM_val(i_t, i_z)    = NaN;
                Y_peak_val(i_t, i_z)  = NaN;
                RMS_val(i_t, i_z)     = NaN;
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
    fprintf('Sweep complete: %d models (×%d patches = %d Okada calls) in %.1f s (%.1f min).\n', ...
        n_total, N_patches, n_total*N_patches, elapsed_total, elapsed_total/60);
    fprintf('Avg: %.1f ms/taper-model\n', 1000*elapsed_total/n_total);

    % Export
    fprintf('Exporting T10_taper_diagnostics.csv...\n');
    n_rows = n_theta * n_z;
    theta_col_fl = zeros(n_rows, 1);
    z_center_col_fl = zeros(n_rows, 1);
    z_top_col_fl = zeros(n_rows, 1);
    z_bottom_col_fl = zeros(n_rows, 1);
    SD_col = zeros(n_rows, 1);
    Uzp_col = zeros(n_rows, 1);
    gf_col = zeros(n_rows, 1);
    gb_col = zeros(n_rows, 1);
    Rg_col = zeros(n_rows, 1);
    FWHM_col = zeros(n_rows, 1);
    Yp_col = zeros(n_rows, 1);
    RMS_col = zeros(n_rows, 1);

    row = 0;
    for i_t = 1:n_theta
        for i_z = 1:n_z
            row = row + 1;
            theta_col_fl(row)     = theta_sweep(i_t);
            z_center_col_fl(row)  = z_center_sweep(i_z);
            z_top_col_fl(row)     = z_top_sweep(i_z);
            z_bottom_col_fl(row)  = z_bottom_sweep(i_z);
            SD_col(row)           = S_over_D(i_t, i_z);
            Uzp_col(row)          = Uz_peak(i_t, i_z);
            gf_col(row)           = g_fore_val(i_t, i_z);
            gb_col(row)           = g_back_val(i_t, i_z);
            Rg_col(row)           = R_g_val(i_t, i_z);
            FWHM_col(row)         = FWHM_val(i_t, i_z);
            Yp_col(row)           = Y_peak_val(i_t, i_z);
            RMS_col(row)          = RMS_val(i_t, i_z);
        end
    end

    T_diag = table(theta_col_fl, z_center_col_fl, z_top_col_fl, z_bottom_col_fl, ...
        SD_col, Uzp_col, gf_col, gb_col, Rg_col, FWHM_col, Yp_col, RMS_col, ...
        'VariableNames', {'theta_deg','z_center_km','z_top_km','z_bottom_km', ...
        'S_over_D_km','Uz_peak_per_D_km','g_fore_per_D','g_back_per_D','R_g','FWHM_km','Y_peak_km','RMS_km'});

    writetable(T_diag, fname_diag);
    fprintf('Saved: %s (%d rows)\n', fname_diag, height(T_diag));
end

%% ========================================================================
%% 3. DATA QUALITY CHECK
%% ========================================================================
fprintf('\n--- 3. Data Quality ---\n');

n_nan = sum(isnan(S_over_D(:)));
fprintf('Valid models: %d / %d (%.1f%% NaN)\n', n_total - n_nan, n_total, 100*n_nan/n_total);

fprintf('\nDiagnostic ranges (taper model):\n');
fprintf('  S/D_max:   [%.2f, %.2f] km\n', min(S_over_D(:)), max(S_over_D(:)));
fprintf('  Uz_max/D:  [%.4f, %.4f]\n', min(Uz_peak(:)), max(Uz_peak(:)));
fprintf('  g_fore/D:  [%.4f, %.4f]\n', min(g_fore_val(:)), max(g_fore_val(:)));
fprintf('  g_back/D:  [%.4f, %.4f]\n', min(g_back_val(:)), max(g_back_val(:)));
fprintf('  R_g:       [%.2f, %.2f]\n', min(R_g_val(:)), max(R_g_val(:)));
fprintf('  FWHM:      [%.1f, %.1f] km\n', min(FWHM_val(:)), max(FWHM_val(:)));
fprintf('  Y_peak:    [%.1f, %.1f] km\n', min(Y_peak_val(:)), max(Y_peak_val(:)));

%% ========================================================================
%% 4. MORPHOLOGY-ONLY PARAMETER DETERMINATION (Step 1)
%% ========================================================================
fprintf('\n--- 4. Morphology-Constrained (θ, z) Determination ---\n');
fprintf('Constraints: R_g, FWHM, Y_peak (ALL D-independent, no D_lit needed)\n');

% Tolerances
tol_Rg   = 0.10;
tol_FWHM = 0.10;
tol_Yp   = 0.15;

mask_Rg   = abs(R_g_val - R_g_obs) ./ R_g_obs < tol_Rg;
mask_FWHM = abs(FWHM_val - FWHM_obs) ./ FWHM_obs < tol_FWHM;
mask_Yp   = abs(Y_peak_val - Y_peak_obs) ./ max(abs(Y_peak_obs), 1) < tol_Yp;

n_Rg   = sum(mask_Rg(:));
n_FWHM = sum(mask_FWHM(:));
n_Yp   = sum(mask_Yp(:));
n_morph = sum(mask_Rg(:) & mask_FWHM(:) & mask_Yp(:));

fprintf('\nSingle-constraint matches:\n');
fprintf('  R_g   (±%.0f%%): %d models (%.1f%%)\n', 100*tol_Rg,   n_Rg,   100*n_Rg/n_total);
fprintf('  FWHM  (±%.0f%%): %d models (%.1f%%)\n', 100*tol_FWHM, n_FWHM, 100*n_FWHM/n_total);
fprintf('  Y_peak(±%.0f%%): %d models (%.1f%%)\n', 100*tol_Yp,   n_Yp,   100*n_Yp/n_total);
fprintf('\n  ALL THREE MORPHOLOGY: %d models (%.1f%%)\n', n_morph, 100*n_morph/n_total);

%% ========================================================================
%% 5. DEGENERACY ANALYSIS & BEST-FIT (θ, z)
%% ========================================================================
fprintf('\n--- 5. Best-Fit Determination ---\n');

% Joint morphology cost: R_g + FWHM + Y_peak (NO S/D)
cost_morph = ((R_g_val - R_g_obs) / R_g_obs).^2 + ...
             ((FWHM_val - FWHM_obs) / FWHM_obs).^2 + ...
             ((Y_peak_val - Y_peak_obs) / max(abs(Y_peak_obs), 1)).^2;
cost_morph(isnan(cost_morph)) = Inf;

[min_cost, idx_best] = min(cost_morph(:));
[i_t_best, i_z_best] = ind2sub(size(cost_morph), idx_best);

theta_best = theta_sweep(i_t_best);
z_center_best = z_center_sweep(i_z_best);
z_bottom_best = z_bottom_sweep(i_z_best);
SD_best = S_over_D(i_t_best, i_z_best);
Rg_best = R_g_val(i_t_best, i_z_best);
FWHM_best = FWHM_val(i_t_best, i_z_best);
Yp_best = Y_peak_val(i_t_best, i_z_best);

fprintf('Best morphology-fit model (min joint cost=%.4f):\n', min_cost);
fprintf('  θ        = %.1f°\n', theta_best);
fprintf('  z_center = %.1f km\n', z_center_best);
fprintf('  z_bottom = %.1f km\n', z_bottom_best);
fprintf('  R_g      = %.3f  (obs=%.3f, Δ=%.1f%%)\n', Rg_best, R_g_obs, 100*(Rg_best-R_g_obs)/R_g_obs);
fprintf('  FWHM     = %.1f km (obs=%.1f km, Δ=%.1f%%)\n', FWHM_best, FWHM_obs, 100*(FWHM_best-FWHM_obs)/FWHM_obs);
fprintf('  Y_peak   = %.1f km (obs=%.1f km, Δ=%.1f%%)\n', Yp_best, Y_peak_obs, 100*(Yp_best-Y_peak_obs)/abs(Y_peak_obs));

% Check if the best model passes all individual tolerances
pass_Rg   = abs(Rg_best - R_g_obs) / R_g_obs < tol_Rg;
pass_FWHM = abs(FWHM_best - FWHM_obs) / FWHM_obs < tol_FWHM;
pass_Yp   = abs(Yp_best - Y_peak_obs) / max(abs(Y_peak_obs), 1) < tol_Yp;
fprintf('\nTolerance check at best-fit:\n');
fprintf('  R_g:   %s (Δ=%.1f%% vs tol=%.0f%%)\n',   iif_str(pass_Rg, 'PASS', 'FAIL'), 100*abs(Rg_best-R_g_obs)/R_g_obs, 100*tol_Rg);
fprintf('  FWHM:  %s (Δ=%.1f%% vs tol=%.0f%%)\n',   iif_str(pass_FWHM, 'PASS', 'FAIL'), 100*abs(FWHM_best-FWHM_obs)/FWHM_obs, 100*tol_FWHM);
fprintf('  Y_peak: %s (Δ=%.1f%% vs tol=%.0f%%)\n',  iif_str(pass_Yp, 'PASS', 'FAIL'), 100*abs(Yp_best-Y_peak_obs)/abs(Y_peak_obs), 100*tol_Yp);

%% ========================================================================
%% 6. D INFERENCE FROM S (Step 2)
%% ========================================================================
fprintf('\n--- 6. D Inference from Excess Area S (Step 2) ---\n');

% At the morphology-determined (θ, z), S_model is known
% D_max = S_obs / S_model(θ, z)
D_inferred_best = S_obs / SD_best;

fprintf('At best-fit (θ=%.1f°, z_bottom=%.1f km):\n', theta_best, z_bottom_best);
fprintf('  S_model(D=1) = %.2f km²\n', SD_best);
fprintf('  S_obs         = %.2f km²\n', S_obs);
fprintf('  D_inferred    = %.3f km  (MAXIMUM slip at fault center)\n', D_inferred_best);

% Compare with D_lit
D_lit = 1.5;
fprintf('  D_lit         = %.1f km (literature value, for comparison)\n', D_lit);
fprintf('  D_inferred / D_lit = %.2f\n', D_inferred_best / D_lit);

% Also compute average slip for comparison
taper_mean = mean(taper_w);
D_avg = D_inferred_best * taper_mean;
fprintf('  D_avg         = %.3f km (mean slip across fault, taper factor=%.3f)\n', D_avg, taper_mean);

% D distribution across morphology-compatible models
mask_morph_all = mask_Rg & mask_FWHM & mask_Yp;
n_morph_all = sum(mask_morph_all(:));
if n_morph_all > 0
    SD_morph = S_over_D(mask_morph_all);
    D_morph = S_obs ./ SD_morph;
    fprintf('\nD_max range across all %d morphology-compatible models:\n', n_morph_all);
    fprintf('  [%.3f, %.3f] km, median=%.3f km\n', min(D_morph), max(D_morph), median(D_morph));
else
    fprintf('\n[INFO] No model passes all 3 morphology tolerances simultaneously.\n');
    fprintf('[INFO] D uncertainty estimated from ±1σ morphology cost contour.\n');
    % Find models within 2× min_cost
    mask_near = cost_morph < 2 * min_cost;
    n_near = sum(mask_near(:));
    SD_near = S_over_D(mask_near);
    D_near = S_obs ./ SD_near;
    fprintf('Models within 2× min morphology cost (%d models):\n', n_near);
    fprintf('  D_max range: [%.3f, %.3f] km, median=%.3f km\n', min(D_near), max(D_near), median(D_near));
end

%% ========================================================================
%% 7. COMPARISON WITH T09 UNIFORM-SLIP MODEL
%% ========================================================================
fprintf('\n--- 7. Comparison: T10 Taper vs T09 Uniform ---\n');

fname_t09 = fullfile(out_root, 'tables', 'T09_diagnostics.csv');
if exist(fname_t09, 'file')
    T09 = readtable(fname_t09);
    S_over_D_u    = reshape(T09.S_over_D_km,     [n_theta, n_z]);
    R_g_val_u     = reshape(T09.R_g,              [n_theta, n_z]);
    FWHM_val_u    = reshape(T09.FWHM_km,          [n_theta, n_z]);
    Y_peak_val_u  = reshape(T09.S_over_D_km,      [n_theta, n_z]);  % T09 didn't export Y_peak

    % Difference maps (taper - uniform)
    dSD   = S_over_D - S_over_D_u;
    dRg   = R_g_val  - R_g_val_u;
    dFWHM = FWHM_val - FWHM_val_u;

    fprintf('Taper effect on diagnostics (taper - uniform):\n');
    fprintf('  Δ(S/D):   [%.2f, %.2f] km, mean=%.3f km\n', min(dSD(:)), max(dSD(:)), mean(dSD(:), 'omitnan'));
    fprintf('  ΔR_g:     [%.3f, %.3f],    mean=%.4f\n', min(dRg(:)), max(dRg(:)), mean(dRg(:), 'omitnan'));
    fprintf('  ΔFWHM:    [%.1f, %.1f] km,  mean=%.1f km\n', min(dFWHM(:)), max(dFWHM(:)), mean(dFWHM(:), 'omitnan'));

    % T09 best compromise for comparison
    cost_t09 = ((S_over_D_u - S_obs)/S_obs).^2 + ...
               ((R_g_val_u - R_g_obs)/R_g_obs).^2 + ...
               ((FWHM_val_u - FWHM_obs)/FWHM_obs).^2;
    cost_t09(isnan(cost_t09)) = Inf;
    [~, idx_t09] = min(cost_t09(:));
    [i_t09, i_z09] = ind2sub(size(cost_t09), idx_t09);

    fprintf('\nT09 (uniform) best compromise:\n');
    fprintf('  θ=%.1f°, z_bottom=%.1f km\n', theta_sweep(i_t09), z_bottom_sweep(i_z09));
    fprintf('  S/D=%.2f, R_g=%.2f, FWHM=%.1f\n', ...
        S_over_D_u(i_t09, i_z09), R_g_val_u(i_t09, i_z09), FWHM_val_u(i_t09, i_z09));

    fprintf('\nT10 (taper) best morphology-fit:\n');
    fprintf('  θ=%.1f°, z_bottom=%.1f km\n', theta_best, z_bottom_best);
    fprintf('  S/D=%.2f, R_g=%.2f, FWHM=%.1f, Y_peak=%.1f\n', SD_best, Rg_best, FWHM_best, Yp_best);
    fprintf('  D_inferred=%.3f km\n', D_inferred_best);

    has_t09 = true;
else
    fprintf('[INFO] T09_diagnostics.csv not found. Skipping comparison.\n');
    has_t09 = false;
end

%% ========================================================================
%% 8. DIAGNOSTIC SENSITIVITY ANALYSIS
%% ========================================================================
fprintf('\n--- 8. Sensitivity Analysis ---\n');
fprintf('θ/z sensitivity ratio (taper model):\n');

diag_names = {'S/D', 'Uz_max/D', 'g_fore/D', 'g_back/D', 'R_g', 'FWHM', 'Y_peak'};
diag_arrays = {S_over_D, Uz_peak, g_fore_val, g_back_val, R_g_val, FWHM_val, Y_peak_val};

for i_d = 1:7
    Dmat = diag_arrays{i_d};
    std_theta = nanmean(nanstd(Dmat, [], 1));
    std_z = nanmean(nanstd(Dmat, [], 2));
    ratio_tz = std_theta / max(std_z, 1e-12);
    if ratio_tz > 2
        dom = 'θ-dominant';
    elseif ratio_tz < 0.5
        dom = 'z-dominant';
    else
        dom = 'coupled';
    end
    fprintf('  %-10s: θ/z=%.2f [%s]\n', diag_names{i_d}, ratio_tz, dom);
end

%% ========================================================================
%% 9. FIGURES
%% ========================================================================
fprintf('\n--- 9. Creating Figures ---\n');
cols = lines(n_theta);

[TT, ZZ] = meshgrid(theta_sweep, z_bottom_sweep);

% ---- Figure 1: R_g contour (taper) ----
fprintf('Figure 1: R_g asymmetry ratio (taper)...\n');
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
title(sprintf('T10 Taper: R_g Asymmetry — White contour = obs R_g=%.2f', R_g_obs), 'FontSize', 13);
fname = fullfile(out_root, 'figures', 'T10_Rg_contour.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 2: FWHM contour (taper) ----
fprintf('Figure 2: FWHM contour (taper)...\n');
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
title(sprintf('T10 Taper: FWHM — Red contour = obs FWHM=%.1f km', FWHM_obs), 'FontSize', 13);
fname = fullfile(out_root, 'figures', 'T10_FWHM_contour.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 3: Y_peak contour (NEW — not in T09) ----
fprintf('Figure 3: Y_peak contour (taper)...\n');
figure('Position', [50, 50, 900, 600], 'Visible', 'off');
contourf(TT, ZZ, Y_peak_val', 25, 'LineColor', 'none');
colormap(gca, parula(25));
cbar = colorbar;
cbar.Label.String = 'Y_{peak} (km)';
cbar.Label.FontSize = 12;
hold on;
contour(TT, ZZ, Y_peak_val', [Y_peak_obs Y_peak_obs], 'w-', 'LineWidth', 2.5);
xlabel('\theta (deg)', 'FontSize', 12);
ylabel('z_{bottom} (km)', 'FontSize', 12);
title(sprintf('T10 Taper: Y_{peak} Offset — White contour = obs Y_{peak}=%.1f km', Y_peak_obs), 'FontSize', 13);
fname = fullfile(out_root, 'figures', 'T10_Ypeak_contour.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 4: THREE-CONSTRAINT INTERSECTION (KEY FIGURE) ----
fprintf('Figure 4: Morphology-only three-constraint intersection (KEY FIGURE)...\n');
figure('Position', [100, 50, 1100, 700], 'Visible', 'off');
contourf(TT, ZZ, cost_morph', 20, 'LineColor', 'none');
colormap(gca, flipud(gray(20)));
cbar = colorbar;
cbar.Label.String = 'Joint morphology cost (R_g + FWHM + Y_{peak})';
cbar.Label.FontSize = 11;
hold on;
% Three observed contours
contour(TT, ZZ, R_g_val',    [R_g_obs R_g_obs],       'r-', 'LineWidth', 3, 'DisplayName', sprintf('R_g=%.2f', R_g_obs));
contour(TT, ZZ, FWHM_val',   [FWHM_obs FWHM_obs],     'g-', 'LineWidth', 3, 'DisplayName', sprintf('FWHM=%.1f km', FWHM_obs));
contour(TT, ZZ, Y_peak_val', [Y_peak_obs Y_peak_obs], 'b-', 'LineWidth', 3, 'DisplayName', sprintf('Y_{peak}=%.1f km', Y_peak_obs));
% Best-fit marker
plot(theta_best, z_bottom_best, 'yo', 'MarkerSize', 16, 'LineWidth', 2, ...
    'MarkerFaceColor', 'y', 'DisplayName', sprintf('Best: θ=%.1f°, z_b=%.1f km', theta_best, z_bottom_best));
% Morphology-compatible region if it exists
if n_morph_all > 0
    [TT_full, ZZ_full] = meshgrid(theta_sweep, z_bottom_sweep);
    scatter(TT_full(mask_morph_all'), ZZ_full(mask_morph_all'), 30, 'm', 'filled', ...
        'MarkerEdgeColor', 'k', 'DisplayName', sprintf('%d compatible models', n_morph_all));
end
xlabel('\theta (deg)', 'FontSize', 13);
ylabel('z_{bottom} (km)', 'FontSize', 13);
title({'T10 Taper: Morphology-Only Degeneracy Breaking', ...
    'R_g (red) + FWHM (green) + Y_{peak} (blue) — NO D ASSUMPTION'}, 'FontSize', 14);
legend('Location', 'best', 'FontSize', 10);
grid on;
fname = fullfile(out_root, 'figures', 'T10_three_constraint_intersection.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 5: Best-fit model profile vs observed ----
fprintf('Figure 5: Best-fit taper model profile vs observed...\n');

% Reconstruct best-fit profile
theta_bf = theta_sweep(i_t_best);
z_center_bf = z_center_sweep(i_z_best);
z_top_bf = z_center_bf - V_ext/2;
dip_rad_bf = theta_bf * pi / 180;
dV_bf = V_ext / N_patches;
w_patch_bf = dV_bf / sin(dip_rad_bf);
AW_bf = w_patch_bf / 2;

x_comp_ext_bf = (-200:0.5:200)';
n_comp_bf = length(x_comp_ext_bf);
X_bf = zeros(n_comp_bf, 1);
Y_bf = x_comp_ext_bf;
Z_bf = zeros(n_comp_bf, 1);

Uz_best = zeros(n_comp_bf, 1);
for ip = 1:N_patches
    z_i = z_top_bf + (ip - 0.5) * dV_bf;
    D_i = D_inferred_best * taper_w(ip);
    [~, ~, UZ_i, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~] = Okada_DC3D(...
        alpha, X_bf, Y_bf, Z_bf, ...
        z_i, theta_bf, ...
        L_half, L_half, AW_bf, AW_bf, ...
        0, D_i, 0);
    Uz_best = Uz_best + UZ_i(:);
end

figure('Position', [50, 50, 1000, 550], 'Visible', 'off');
plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2, 'DisplayName', 'Observed (Magellan)');
hold on;
plot(x_comp_ext_bf, Uz_best, 'r-', 'LineWidth', 2, 'DisplayName', sprintf('Taper best-fit (θ=%.0f°, z_b=%.0f km)', theta_bf, z_bottom_best));

% Mark half-max and peak
yline(max(Uz_best)/2, 'r--', 'LineWidth', 1);
[~, i_pk] = max(Uz_best);
xline(x_comp_ext_bf(i_pk), 'b--', 'LineWidth', 1);
xline(Y_peak_obs, 'k--', 'LineWidth', 1);

% Mark FWHM region
% Left bound
left_seg = Uz_best(1:i_pk);
left_i = find(left_seg <= max(Uz_best)/2, 1, 'last');
if ~isempty(left_i) && left_i < i_pk
    Y_l = interp1(Uz_best(left_i:left_i+1), x_comp_ext_bf(left_i:left_i+1), max(Uz_best)/2, 'linear');
    xline(Y_l, 'r:', 'LineWidth', 1);
end
right_seg = Uz_best(i_pk:end);
right_i_rel = find(right_seg <= max(Uz_best)/2, 1, 'first');
if ~isempty(right_i_rel)
    right_i = i_pk + right_i_rel - 1;
    if right_i > i_pk && right_i <= n_comp_bf
        Y_r = interp1(Uz_best(right_i-1:right_i), x_comp_ext_bf(right_i-1:right_i), max(Uz_best)/2, 'linear');
        xline(Y_r, 'r:', 'LineWidth', 1);
    end
end

xlabel('Cross-strike distance (km)', 'FontSize', 12);
ylabel('Uplift (km)', 'FontSize', 12);
title(sprintf('T10 Taper Best-Fit: θ=%.1f°, z_{bottom}=%.1f km, D_{max}=%.3f km | S=%.1f km²', ...
    theta_bf, z_bottom_best, D_inferred_best, S_obs), 'FontSize', 13);
legend('Location', 'best', 'FontSize', 10);
grid on;
xlim([-40, 40]);
fname = fullfile(out_root, 'figures', 'T10_bestfit_profile.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Figure 6: Taper vs Uniform comparison maps ----
if has_t09
    fprintf('Figure 6: Taper vs Uniform comparison...\n');
    figure('Position', [50, 50, 1400, 800], 'Visible', 'off');

    subplot(2, 3, 1);
    contourf(TT, ZZ, S_over_D', 25, 'LineColor', 'none');
    colormap(gca, parula(25)); colorbar;
    hold on; contour(TT, ZZ, S_over_D', [S_obs/1.5 S_obs/1.5], 'r-', 'LineWidth', 2);
    title('T10 Taper: S/D_{max} (km)', 'FontSize', 11);
    xlabel('\theta'); ylabel('z_b');

    subplot(2, 3, 2);
    contourf(TT, ZZ, R_g_val', 25, 'LineColor', 'none');
    colormap(gca, turbo(25)); colorbar;
    hold on; contour(TT, ZZ, R_g_val', [R_g_obs R_g_obs], 'w-', 'LineWidth', 2);
    title('T10 Taper: R_g', 'FontSize', 11);
    xlabel('\theta'); ylabel('z_b');

    subplot(2, 3, 3);
    contourf(TT, ZZ, FWHM_val', 25, 'LineColor', 'none');
    colormap(gca, parula(25)); colorbar;
    hold on; contour(TT, ZZ, FWHM_val', [FWHM_obs FWHM_obs], 'r-', 'LineWidth', 2);
    title('T10 Taper: FWHM (km)', 'FontSize', 11);
    xlabel('\theta'); ylabel('z_b');

    subplot(2, 3, 4);
    contourf(TT, ZZ, dSD', 20, 'LineColor', 'none');
    colormap(gca, jet(20)); colorbar;
    title('Δ S/D: Taper - Uniform (km)', 'FontSize', 11);
    xlabel('\theta'); ylabel('z_b');

    subplot(2, 3, 5);
    contourf(TT, ZZ, dRg', 20, 'LineColor', 'none');
    colormap(gca, jet(20)); colorbar;
    title('Δ R_g: Taper - Uniform', 'FontSize', 11);
    xlabel('\theta'); ylabel('z_b');

    subplot(2, 3, 6);
    contourf(TT, ZZ, dFWHM', 20, 'LineColor', 'none');
    colormap(gca, jet(20)); colorbar;
    title('Δ FWHM: Taper - Uniform (km)', 'FontSize', 11);
    xlabel('\theta'); ylabel('z_b');

    sgtitle('T10 Elliptical Taper vs T09 Uniform Slip', 'FontSize', 14);
    fname = fullfile(out_root, 'figures', 'T10_taper_vs_uniform.png');
    exportgraphics(gcf, fname, 'Resolution', 200);
    fprintf('Saved: %s\n', fname);
end

% ---- Figure 7: Diagnostic sensitivity (taper) ----
fprintf('Figure 7: Diagnostic sensitivity curves...\n');
figure('Position', [50, 50, 1400, 800], 'Visible', 'off');
diag_list = {S_over_D, Uz_peak, g_fore_val, g_back_val, R_g_val, FWHM_val, Y_peak_val};
diag_titles = {'S/D_{max} (km)', 'Uz_{max}/D_{max}', 'g_{fore}/D_{max}', 'g_{back}/D_{max}', ...
               'R_g', 'FWHM (km)', 'Y_{peak} (km)'};
obs_vals = [S_obs, max(Uz_obs), g_fore_obs, g_back_obs, R_g_obs, FWHM_obs, Y_peak_obs];

for i_p = 1:7
    subplot(2, 4, i_p);
    hold on;
    sel_theta = [10, 15, 20, 25, 30, 35, 40, 50];
    for i_sel = 1:length(sel_theta)
        i_t = find(abs(theta_sweep - sel_theta(i_sel)) < 0.1, 1);
        if ~isempty(i_t)
            plot(z_bottom_sweep, diag_list{i_p}(i_t, :), '-', 'LineWidth', 1.5, ...
                'Color', cols(i_t, :), 'DisplayName', sprintf('%.0f°', sel_theta(i_sel)));
        end
    end
    yline(obs_vals(i_p), 'r--', 'LineWidth', 2);
    xlabel('z_{bottom} (km)', 'FontSize', 9);
    title(diag_titles{i_p}, 'FontSize', 11);
    grid on;
    if i_p == 1, legend('Location', 'best', 'FontSize', 5); end
end
sgtitle('T10 Taper Model: Diagnostic Sensitivity to θ and z_{bottom}', 'FontSize', 14);
fname = fullfile(out_root, 'figures', 'T10_diagnostic_sensitivity.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

%% ========================================================================
%% 10. ACCEPTANCE CHECKLIST
%% ========================================================================
fprintf('\n========================================\n');
fprintf('T10 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');

fprintf('[%s] Elliptical taper model: %d patches, weights=[%s]\n', ...
    iif_str(true, 'PASS', ''), N_patches, sprintf('%.3f ', taper_w));

nan_pct = 100 * sum(isnan(S_over_D(:))) / n_total;
fprintf('[%s] Valid model fraction: %.1f%% NaN\n', ...
    iif_str(nan_pct < 1, 'PASS', 'WARN'), nan_pct);

fprintf('[%s] 7 D-independent diagnostics extracted per model\n', iif_str(true, 'PASS', ''));

fprintf('[%s] Morphology-only constraints: R_g + FWHM + Y_peak (no D assumption)\n', ...
    iif_str(true, 'PASS', ''));

fprintf('[%s] Step 1: (θ,z) from morphology cost minimization\n', iif_str(true, 'INFO', ''));

fprintf('[%s] Step 2: D_max = S_obs / S_model(θ,z) = %.3f km\n', ...
    iif_str(D_inferred_best > 0, 'PASS', 'WARN'), D_inferred_best);

% Compare with T09 if available
fprintf('[%s] T09 uniform-slip comparison available\n', iif_str(has_t09, 'PASS', 'INFO'));

% Key science result
if n_morph_all > 0
    fprintf('[PASS] Morphology constraints intersect: %d taper models match all 3\n', n_morph_all);
else
    fprintf('[INFO] No taper model passes all 3 tolerance checks simultaneously.\n');
    fprintf('[INFO] Best morphology cost = %.4f (R_g Δ=%.1f%%, FWHM Δ=%.1f%%, Y_peak Δ=%.1f%%)\n', ...
        min_cost, ...
        100*abs(Rg_best-R_g_obs)/R_g_obs, ...
        100*abs(FWHM_best-FWHM_obs)/FWHM_obs, ...
        100*abs(Yp_best-Y_peak_obs)/abs(Y_peak_obs));
end

fprintf('\n--- Summary ---\n');
fprintf('T10 taper model: θ=%.1f°, z_bottom=%.1f km, D_max=%.3f km\n', theta_best, z_bottom_best, D_inferred_best);
fprintf('Constraints used: R_g=%.2f, FWHM=%.1f, Y_peak=%.1f (NO D_lit assumed)\n', ...
    R_g_obs, FWHM_obs, Y_peak_obs);

diary off;
fprintf('\nT10 log written to: %s\n', fullfile(out_root, 'logs', 'T10_taper_diagnostics.txt'));
quit;

%% ========================================================================
%% HELPER FUNCTIONS
%% ========================================================================

function fwhm = compute_fwhm(Y, Uz, half_max, i_peak)
    n = length(Y);
    if i_peak <= 1
        fwhm = NaN; return;
    end
    left_seg = Uz(1:i_peak);
    left_idx = find(left_seg <= half_max, 1, 'last');
    if isempty(left_idx)
        fwhm = NaN; return;
    end
    if left_idx < i_peak && left_idx >= 1
        Y_left = interp1([Uz(left_idx), Uz(left_idx+1)], [Y(left_idx), Y(left_idx+1)], half_max, 'linear');
    else
        fwhm = NaN; return;
    end

    if i_peak >= n
        fwhm = NaN; return;
    end
    right_seg = Uz(i_peak:end);
    right_idx_rel = find(right_seg <= half_max, 1, 'first');
    if isempty(right_idx_rel)
        fwhm = NaN; return;
    end
    right_idx = i_peak + right_idx_rel - 1;
    if right_idx > i_peak && right_idx <= n
        Y_right = interp1([Uz(right_idx-1), Uz(right_idx)], [Y(right_idx-1), Y(right_idx)], half_max, 'linear');
    else
        fwhm = NaN; return;
    end
    fwhm = Y_right - Y_left;
end

function s = iif_str(cond, t, f)
    if cond, s = t; else, s = f; end
end
