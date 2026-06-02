% T10 proper RMS: S-scaled profile fit across 63 morphology-compatible models
% RMS in grid is at D=1 — not meaningful for comparing models with different S/D
% Proper approach: D = S_obs / S_model, then compute RMS on scaled profile

out_root = 'C:\venus\venus_agent_claude_code\outputs';
addpath('C:\venus\coulomb3402\okada_source_conversion');

% Load grid
T = readtable(fullfile(out_root, 'tables', 'T10_taper_diagnostics.csv'));
n_theta = 89; n_z = 95;
theta_sweep = (8:0.5:52)';
z_center_sweep = (8:0.5:55)';
z_bottom_sweep = z_center_sweep + 7.5;

S_over_D = reshape(T.S_over_D_km, n_theta, n_z);
R_g_val  = reshape(T.R_g, n_theta, n_z);
FWHM_val = reshape(T.FWHM_km, n_theta, n_z);
Y_peak_val = reshape(T.Y_peak_km, n_theta, n_z);

% Observed
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;
S_obs = S.S_mean;
Rg_obs = 1.8108;
FWHM_obs = 20.71;
Yp_obs = 5.85;

% Parameters
alpha = 1 / (2 * (1 - 0.25));
N_patches = 5;
patch_idx = (1:N_patches)';
s_norm = (patch_idx - 0.5) / N_patches;
taper_w = sqrt(1 - (2*s_norm - 1).^2);
L_half = 100;

% Computation grid
x_comp = (-200:0.5:200)';
n_comp = length(x_comp);
X_ok = zeros(n_comp, 1);
Y_ok = x_comp;
Z_ok = zeros(n_comp, 1);

% ---- Select models to test ----
% 1. Global RMS-minimum at D=1 (from grid)
% 2. Morphology-cost-minimum
% 3. Best S-scaled RMS among 63 compatible models
% 4. Best S-scaled RMS from a coarse scan of the full grid

% First, find key indices
mask_Rg = abs(R_g_val - Rg_obs) ./ Rg_obs < 0.10;
mask_FWHM = abs(FWHM_val - FWHM_obs) ./ FWHM_obs < 0.10;
mask_Yp = abs(Y_peak_val - Yp_obs) ./ max(abs(Yp_obs), 1) < 0.15;
mask_all = mask_Rg & mask_FWHM & mask_Yp;
n_comp_models = sum(mask_all(:));

% Find RMS-minimum at D=1
RMS_D1 = reshape(T.RMS_km, n_theta, n_z);
[~, idx_rms] = min(RMS_D1(:));
[i_rms, j_rms] = ind2sub(size(RMS_D1), idx_rms);

% Find morphology-cost-minimum
cost_morph = ((R_g_val - Rg_obs) / Rg_obs).^2 + ...
             ((FWHM_val - FWHM_obs) / FWHM_obs).^2 + ...
             ((Y_peak_val - Yp_obs) / max(abs(Yp_obs), 1)).^2;
cost_morph(isnan(cost_morph)) = Inf;
[~, idx_morph] = min(cost_morph(:));
[i_morph, j_morph] = ind2sub(size(cost_morph), idx_morph);

fprintf('Testing models:\n');
fprintf('  M1: D=1-RMS-min:     theta=%4.1f, z_bottom=%4.1f\n', theta_sweep(i_rms), z_bottom_sweep(j_rms));
fprintf('  M2: Morph-cost-min:  theta=%4.1f, z_bottom=%4.1f\n', theta_sweep(i_morph), z_bottom_sweep(j_morph));

% Build test list: two special models + sample of 63 compatible ones
test_models = [];
test_models = [test_models; i_rms, j_rms];     % D=1 RMS-min
test_models = [test_models; i_morph, j_morph];  % Morph-cost-min

% Add all 63 compatible models (mask is [n_theta, n_z], find returns (theta_idx, z_idx))
[i_t_all, i_z_all] = find(mask_all);
for k = 1:length(i_t_all)
    test_models = [test_models; i_t_all(k), i_z_all(k)];
end

% De-duplicate
[~, ia] = unique(test_models(:,1)*1000 + test_models(:,2));
test_models = test_models(ia, :);
n_test = size(test_models, 1);
fprintf('Total models to test: %d (2 special + %d compatible)\n', n_test, n_comp_models);

% ---- Compute S-scaled RMS for each test model ----
SS_RMS = zeros(n_test, 1);
D_inf = zeros(n_test, 1);
Uz_store = cell(n_test, 1);

fprintf('\nComputing S-scaled RMS for %d models...\n', n_test);
tic;

for k = 1:n_test
    i_t = test_models(k, 1);
    i_z = test_models(k, 2);

    theta = theta_sweep(i_t);
    z_center = z_center_sweep(i_z);
    z_bottom = z_bottom_sweep(i_z);
    z_top = z_bottom - 15;

    D_inferred = S_obs / S_over_D(i_t, i_z);
    D_inf(k) = D_inferred;

    % Build taper model profile
    dip_rad = theta * pi / 180;
    dV = 15 / N_patches;
    w_patch = dV / sin(dip_rad);
    AW = w_patch / 2;

    Uz = zeros(n_comp, 1);
    for ip = 1:N_patches
        z_i = z_top + (ip - 0.5) * dV;
        D_i = D_inferred * taper_w(ip);
        [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
            z_i, theta, L_half, L_half, AW, AW, 0, D_i, 0);
        Uz = Uz + UZ_i(:);
    end
    Uz_store{k} = Uz;

    % S-scaled RMS
    Uz_at_obs = interp1(x_comp, Uz, Y_obs, 'linear', 0);
    SS_RMS(k) = sqrt(mean((Uz_at_obs - Uz_obs).^2));

    if mod(k, 10) == 0 || k == n_test
        fprintf('  %d/%d (%.0fs)\n', k, n_test, toc);
    end
end

elapsed = toc;
fprintf('Done in %.0f s.\n', elapsed);

% ---- Find best S-scaled RMS ----
[best_ss_rms, idx_best] = min(SS_RMS);
i_best = test_models(idx_best, 1);
j_best = test_models(idx_best, 2);

fprintf('\n========================================\n');
fprintf('RESULTS: S-scaled RMS comparison\n');
fprintf('========================================\n\n');

% Model M1: D=1-RMS-min
k1 = find(test_models(:,1)==i_rms & test_models(:,2)==j_rms, 1);
fprintf('M1: D=1-RMS-min (theta=%.1f, z_bottom=%.1f)\n', theta_sweep(i_rms), z_bottom_sweep(j_rms));
fprintf('    D=1 RMS (grid) = %.4f km\n', RMS_D1(i_rms, j_rms));
fprintf('    D_inferred = %.3f km\n', D_inf(k1));
fprintf('    S-scaled RMS = %.4f km\n', SS_RMS(k1));
fprintf('    R_g=%.3f, FWHM=%.1f, Y_peak=%.1f\n\n', R_g_val(i_rms,j_rms), FWHM_val(i_rms,j_rms), Y_peak_val(i_rms,j_rms));

% Model M2: Morph-cost-min
k2 = find(test_models(:,1)==i_morph & test_models(:,2)==j_morph, 1);
fprintf('M2: Morph-cost-min (theta=%.1f, z_bottom=%.1f)\n', theta_sweep(i_morph), z_bottom_sweep(j_morph));
fprintf('    D=1 RMS (grid) = %.4f km\n', RMS_D1(i_morph, j_morph));
fprintf('    D_inferred = %.3f km\n', D_inf(k2));
fprintf('    S-scaled RMS = %.4f km\n', SS_RMS(k2));
fprintf('    R_g=%.3f, FWHM=%.1f, Y_peak=%.1f\n\n', R_g_val(i_morph,j_morph), FWHM_val(i_morph,j_morph), Y_peak_val(i_morph,j_morph));

% Best overall
fprintf('M3: BEST S-scaled RMS (theta=%.1f, z_bottom=%.1f)\n', theta_sweep(i_best), z_bottom_sweep(j_best));
fprintf('    D=1 RMS (grid) = %.4f km\n', RMS_D1(i_best, j_best));
fprintf('    D_inferred = %.3f km\n', D_inf(idx_best));
fprintf('    S-scaled RMS = %.4f km\n', best_ss_rms);
fprintf('    R_g=%.3f, FWHM=%.1f, Y_peak=%.1f\n\n', R_g_val(i_best,j_best), FWHM_val(i_best,j_best), Y_peak_val(i_best,j_best));

% Statistics of S-scaled RMS across all tested models
fprintf('S-scaled RMS across %d tested models:\n', n_test);
fprintf('  Range: [%.4f, %.4f] km\n', min(SS_RMS), max(SS_RMS));
fprintf('  Median: %.4f km\n', median(SS_RMS));
fprintf('  Std: %.4f km\n\n', std(SS_RMS));

% How different are the best models?
fprintf('Key insight: D=1 grid RMS is dominated by Uz_max/D amplitude,\n');
fprintf('not by shape fit. S-scaled RMS corrects this.\n');
fprintf('  M1 (D=1-RMS-min):   Uz_max/D=%.4f (highest amplitude per D)\n', max(Uz_store{k1})/D_inf(k1));
fprintf('  M2 (Morph-cost-min): Uz_max/D=%.4f (best shape match)\n', max(Uz_store{k2})/D_inf(k2));

% ---- Generate comparison figure with 3 models ----
figure('Position', [50, 50, 1200, 650], 'Visible', 'off');

plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.5, 'DisplayName', 'Observed (Magellan DEM)');
hold on;
plot(x_comp, Uz_store{k1}, '-', 'LineWidth', 2, 'Color', [0 0.2 0.8], ...
    'DisplayName', sprintf('M1: D=1-RMS-min  | \\theta=%d\\circ, z_b=%d km, D_{avg}=%.2f km, RMS_{SS}=%.4f km', ...
    theta_sweep(i_rms), z_bottom_sweep(j_rms), D_inf(k1)*0.8066, SS_RMS(k1)));
plot(x_comp, Uz_store{k2}, '-', 'LineWidth', 2, 'Color', [0.8 0.1 0.1], ...
    'DisplayName', sprintf('M2: Morph-cost-min | \\theta=%d\\circ, z_b=%d km, D_{avg}=%.2f km, RMS_{SS}=%.4f km', ...
    theta_sweep(i_morph), z_bottom_sweep(j_morph), D_inf(k2)*0.8066, SS_RMS(k2)));
plot(x_comp, Uz_store{idx_best}, '-', 'LineWidth', 2, 'Color', [0.1 0.6 0.1], ...
    'DisplayName', sprintf('M3: Best S-scaled RMS | \\theta=%d\\circ, z_b=%d km, D_{avg}=%.2f km, RMS_{SS}=%.4f km', ...
    theta_sweep(i_best), z_bottom_sweep(j_best), D_inf(idx_best)*0.8066, best_ss_rms));

xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Uplift (km)', 'FontSize', 13);
title({'T10 Taper: Corrected Profile Fit Comparison (S-scaled RMS)', ...
    'Grid RMS at D=1 is misleading — amplitude confound makes it a poor shape metric'}, 'FontSize', 13);
legend('Location', 'northeast', 'FontSize', 8);
grid on;
xlim([-40, 40]);

fname = fullfile(out_root, 'figures', 'T10_S_scaled_RMS_comparison.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

% ---- Residuals ----
figure('Position', [50, 50, 1200, 400], 'Visible', 'off');
Uz1_obs = interp1(x_comp, Uz_store{k1}, Y_obs, 'linear', 0);
Uz2_obs = interp1(x_comp, Uz_store{k2}, Y_obs, 'linear', 0);
Uz3_obs = interp1(x_comp, Uz_store{idx_best}, Y_obs, 'linear', 0);

plot(Y_obs, Uz_obs - Uz1_obs, '-', 'LineWidth', 1.5, 'Color', [0 0.2 0.8], ...
    'DisplayName', sprintf('M1 residual (std=%.4f)', std(Uz_obs-Uz1_obs)));
hold on;
plot(Y_obs, Uz_obs - Uz2_obs, '-', 'LineWidth', 1.5, 'Color', [0.8 0.1 0.1], ...
    'DisplayName', sprintf('M2 residual (std=%.4f)', std(Uz_obs-Uz2_obs)));
plot(Y_obs, Uz_obs - Uz3_obs, '-', 'LineWidth', 1.5, 'Color', [0.1 0.6 0.1], ...
    'DisplayName', sprintf('M3 residual (std=%.4f)', std(Uz_obs-Uz3_obs)));
yline(0, 'k--', 'LineWidth', 1);
xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Residual (obs - model) (km)', 'FontSize', 13);
title('T10 Taper: S-Scaled Fit Residuals', 'FontSize', 14);
legend('Location', 'best', 'FontSize', 10);
grid on;
xlim([-30, 30]);

fname = fullfile(out_root, 'figures', 'T10_S_scaled_RMS_residuals.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

quit;
