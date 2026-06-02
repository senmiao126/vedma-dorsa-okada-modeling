% T10 definitive analysis — CORRECT reshape, verified reconstruction
out_root = 'C:\venus\venus_agent_claude_code\outputs';
addpath('C:\venus\coulomb3402\okada_source_conversion');

% ---- Load grid with CORRECT reshape ----
T = readtable(fullfile(out_root, 'tables', 'T10_taper_diagnostics.csv'));
n_theta = 89; n_z = 95;
theta_sweep = (8:0.5:52)';
z_center_sweep = (8:0.5:55)';
z_bottom_sweep = z_center_sweep + 7.5;

% CORRECT: CSV has z inner loop, reshape [n_z, n_theta] then transpose
S_over_D   = reshape(T.S_over_D_km,      [n_z, n_theta])';
Uz_peak_D1 = reshape(T.Uz_peak_per_D_km, [n_z, n_theta])';
g_fore_D1  = reshape(T.g_fore_per_D,     [n_z, n_theta])';
g_back_D1  = reshape(T.g_back_per_D,     [n_z, n_theta])';
R_g_val    = reshape(T.R_g,              [n_z, n_theta])';
FWHM_val   = reshape(T.FWHM_km,          [n_z, n_theta])';
Y_peak_val = reshape(T.Y_peak_km,        [n_z, n_theta])';
RMS_D1     = reshape(T.RMS_km,           [n_z, n_theta])';

% ---- Observed diagnostics ----
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;
S_obs = S.S_mean;
Rg_obs = 1.8108;
FWHM_obs = 20.71;
Yp_obs = 5.85;

% ---- Verify correct reshape ----
i_t45 = find(abs(theta_sweep - 30) < 0.1, 1);
i_z36 = find(abs(z_center_sweep - 25.5) < 0.1, 1);
fprintf('Verify reshape at (theta=30, z_center=25.5):\n');
fprintf('  S/D=%.4f (expect 8.3977 from direct CSV lookup)\n', S_over_D(i_t45, i_z36));
fprintf('  R_g=%.4f, FWHM=%.2f, Y_peak=%.2f\n\n', R_g_val(i_t45, i_z36), FWHM_val(i_t45, i_z36), Y_peak_val(i_t45, i_z36));

% ---- Morphology-constrained models ----
mask_Rg   = abs(R_g_val - Rg_obs) ./ Rg_obs < 0.10;
mask_FWHM = abs(FWHM_val - FWHM_obs) ./ FWHM_obs < 0.10;
mask_Yp   = abs(Y_peak_val - Yp_obs) ./ max(abs(Yp_obs), 1) < 0.15;
mask_all = mask_Rg & mask_FWHM & mask_Yp;
n_morph = sum(mask_all(:));
fprintf('Morphology-compatible models (correct reshape): %d\n', n_morph);

% ---- Cost functions ----
cost_morph = ((R_g_val - Rg_obs) / Rg_obs).^2 + ...
             ((FWHM_val - FWHM_obs) / FWHM_obs).^2 + ...
             ((Y_peak_val - Yp_obs) / max(abs(Yp_obs), 1)).^2;
cost_morph(isnan(cost_morph)) = Inf;

% ---- Find best models ----
% A: Morphology-cost minimum
[~, idxA] = min(cost_morph(:));
[iA, jA] = ind2sub(size(cost_morph), idxA);
theta_A = theta_sweep(iA);
zb_A = z_bottom_sweep(jA);
SD_A = S_over_D(iA, jA);
D_A = S_obs / SD_A;

fprintf('\nA: Morphology-cost minimum:\n');
fprintf('  θ=%.1f°, z_bottom=%.1f km, D_max=%.3f km\n', theta_A, zb_A, D_A);
fprintf('  R_g=%.3f, FWHM=%.1f, Y_peak=%.1f\n', R_g_val(iA,jA), FWHM_val(iA,jA), Y_peak_val(iA,jA));

% ---- Reconstruct best model profile ----
alpha = 1 / (2 * (1 - 0.25));
N_patches = 5;
taper_w = sqrt(1 - (2*((1:N_patches)' - 0.5)/N_patches - 1).^2);
L_half = 100;
x_comp = (-200:0.5:200)';
n_comp = length(x_comp);
X_ok = zeros(n_comp, 1);
Y_ok = x_comp;
Z_ok = zeros(n_comp, 1);

z_top_A = zb_A - 15;
dip_rad_A = theta_A * pi / 180;
dV_A = 15 / N_patches;
w_patch_A = dV_A / sin(dip_rad_A);
AW_A = w_patch_A / 2;

Uz_A = zeros(n_comp, 1);
for ip = 1:N_patches
    z_i = z_top_A + (ip - 0.5) * dV_A;
    D_i = D_A * taper_w(ip);
    [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
        z_i, theta_A, L_half, L_half, AW_A, AW_A, 0, D_i, 0);
    Uz_A = Uz_A + UZ_i(:);
end

% Diagnostics
[Uz_pk, i_pk] = max(Uz_A);
Y_pk = x_comp(i_pk);
hm = Uz_pk / 2;

li = find(Uz_A(1:i_pk) <= hm, 1, 'last');
Y_l = interp1([Uz_A(li), Uz_A(li+1)], [x_comp(li), x_comp(li+1)], hm, 'linear');
ri_rel = find(Uz_A(i_pk:end) <= hm, 1, 'first');
ri = i_pk + ri_rel - 1;
Y_r = interp1([Uz_A(ri-1), Uz_A(ri)], [x_comp(ri-1), x_comp(ri)], hm, 'linear');
FWHM_A = Y_r - Y_l;

dUz = gradient(Uz_A, 0.5);
gf = max(max(dUz), abs(min(dUz)));
gb = min(max(dUz), abs(min(dUz)));
Rg_A = gf / max(gb, 1e-12);

Uz_at_obs = interp1(x_comp, Uz_A, Y_obs, 'linear', 0);
RMS_A = sqrt(mean((Uz_at_obs - Uz_obs).^2));
S_A = trapz(x_comp, max(Uz_A, 0));
D_avg_A = D_A * mean(taper_w);

fprintf('\nReconstructed diagnostics:\n');
fprintf('  S=%.2f (obs=%.2f), RMS=%.4f km\n', S_A, S_obs, RMS_A);
fprintf('  R_g=%.3f (obs=%.3f), FWHM=%.1f (obs=%.1f), Y_peak=%.1f (obs=%.1f)\n', ...
    Rg_A, Rg_obs, FWHM_A, FWHM_obs, Y_pk, Yp_obs);
fprintf('  D_max=%.3f, D_avg=%.3f\n', D_A, D_avg_A);

% ---- Final Figure ----
figure('Position', [80, 80, 1300, 550], 'Visible', 'off');

h_obs = plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.5);
hold on;
h_mod = plot(x_comp, Uz_A, '-', 'LineWidth', 2.5, 'Color', [0.85 0.2 0.2]);

% FWHM
plot([Y_l, Y_r], [hm, hm], 'b-', 'LineWidth', 2.5);
plot([Y_l, Y_l], [0, hm], 'b:', 'LineWidth', 1);
plot([Y_r, Y_r], [0, hm], 'b:', 'LineWidth', 1);
text((Y_l+Y_r)/2, hm + 0.025, sprintf('FWHM = %.1f km', FWHM_A), ...
    'HorizontalAlignment', 'center', 'FontSize', 11, 'Color', 'b', 'FontWeight', 'bold');

% Peak
plot(Y_pk, Uz_pk, 'ro', 'MarkerSize', 12, 'MarkerFaceColor', 'r', 'LineWidth', 1.5);
text(Y_pk + 1.5, Uz_pk + 0.015, sprintf('Y_{peak}=%+.1f km', Y_pk), ...
    'FontSize', 11, 'Color', 'r', 'FontWeight', 'bold');

% Fault trace
xline(0, 'k--', 'LineWidth', 1.5);

% Slope annotations
text(Y_pk + 0.5, Uz_pk*0.65, 'FORELIMB', 'FontSize', 10, 'Color', [0.6 0.1 0.1], ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center');
text(Y_pk - 8, Uz_pk*0.65, 'BACKLIMB', 'FontSize', 10, 'Color', [0.1 0.1 0.6], ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center');

xlabel('Cross-strike distance (km)', 'FontSize', 14);
ylabel('Uplift (km)', 'FontSize', 14);
title({sprintf('Vedma Dorsa Site 1 — Elliptical Taper Model Best Fit'), ...
    sprintf('θ=%.0f°, z_{top}=%.0f, z_{bottom}=%.0f km | D_{max}=%.3f, D_{avg}=%.3f km | RMS=%.4f km (%.0f m)', ...
    theta_A, zb_A-15, zb_A, D_A, D_avg_A, RMS_A, RMS_A*1000)}, 'FontSize', 13);
legend([h_obs, h_mod], {'Magellan DEM observation', '5-patch elliptical taper model'}, ...
    'Location', 'northeast', 'FontSize', 11);
grid on;
xlim([-35, 35]);
ylim([0, max(Uz_obs)*1.2]);

fname = fullfile(out_root, 'figures', 'T10_definitive_profile.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('\nSaved: %s\n', fname);

% ---- Residuals ----
figure('Position', [80, 80, 1100, 380], 'Visible', 'off');
res = Uz_obs - Uz_at_obs;
bar(Y_obs, res, 0.8, 'FaceColor', [0.55 0.55 0.55], 'EdgeColor', 'none');
hold on;
yline(0, 'k-', 'LineWidth', 2);
yline(std(res), 'r--', 'LineWidth', 1.5);
yline(-std(res), 'r--', 'LineWidth', 1.5);
xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Residual (obs - model) (km)', 'FontSize', 13);
title(sprintf('Fit Residuals | RMS=%.4f km (%d m) | σ=%.4f km (%d m)', ...
    RMS_A, round(RMS_A*1000), std(res), round(std(res)*1000)), 'FontSize', 13);
grid on;
xlim([-30, 30]);

fname = fullfile(out_root, 'figures', 'T10_definitive_residuals.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

quit;
