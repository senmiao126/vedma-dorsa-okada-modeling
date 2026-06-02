% T10 final best-fit profile: M3 (θ=30°, z_b=33 km, D_max=1.863 km) vs observed
out_root = 'C:\venus\venus_agent_claude_code\outputs';
addpath('C:\venus\coulomb3402\okada_source_conversion');

% Observed profile
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;
S_obs = S.S_mean;

% Best model parameters (M3)
theta_best = 30.0;
z_bottom_best = 33.0;
z_top_best = z_bottom_best - 15;
D_max_best = 1.863;
D_avg_best = D_max_best * 0.8066;

% Okada parameters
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

% Build taper model
dip_rad = theta_best * pi / 180;
dV = 15 / N_patches;
w_patch = dV / sin(dip_rad);
AW = w_patch / 2;

Uz_best = zeros(n_comp, 1);
Uz_patches = zeros(n_comp, N_patches);

for ip = 1:N_patches
    z_i = z_top_best + (ip - 0.5) * dV;
    D_i = D_max_best * taper_w(ip);
    [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
        z_i, theta_best, L_half, L_half, AW, AW, 0, D_i, 0);
    Uz_patches(:, ip) = UZ_i(:);
    Uz_best = Uz_best + UZ_i(:);
end

% Diagnostics
[Uz_peak, i_peak] = max(Uz_best);
Y_peak = x_comp(i_peak);

% FWHM
hm = Uz_peak / 2;
left_seg = Uz_best(1:i_peak);
li = find(left_seg <= hm, 1, 'last');
Y_left = interp1([Uz_best(li), Uz_best(li+1)], [x_comp(li), x_comp(li+1)], hm, 'linear');
right_seg = Uz_best(i_peak:end);
ri_rel = find(right_seg <= hm, 1, 'first');
ri = i_peak + ri_rel - 1;
Y_right = interp1([Uz_best(ri-1), Uz_best(ri)], [x_comp(ri-1), x_comp(ri)], hm, 'linear');
FWHM = Y_right - Y_left;

% Slopes
dUz = gradient(Uz_best, x_comp(2)-x_comp(1));
g_pos = max(dUz);
g_neg = abs(min(dUz));
g_fore = max(g_pos, g_neg);
g_back = min(g_pos, g_neg);
R_g = g_fore / g_back;

% RMS
Uz_at_obs = interp1(x_comp, Uz_best, Y_obs, 'linear', 0);
RMS_val = sqrt(mean((Uz_at_obs - Uz_obs).^2));
residuals = Uz_obs - Uz_at_obs;

% S from model
S_model = trapz(x_comp, max(Uz_best, 0));

fprintf('========================================\n');
fprintf('T10 BEST-FIT MODEL: Vedma Dorsa Site 1\n');
fprintf('========================================\n\n');
fprintf('FAULT GEOMETRY:\n');
fprintf('  Dip angle θ        = %.1f°\n', theta_best);
fprintf('  Top depth z_top    = %.1f km\n', z_top_best);
fprintf('  Center depth z_c   = %.1f km\n', z_bottom_best - 7.5);
fprintf('  Bottom depth z_b   = %.1f km\n', z_bottom_best);
fprintf('  Fault width (dip)  = %.1f km\n', 15/sin(dip_rad));
fprintf('  Fault type         = blind thrust (elliptical taper, N=%d)\n\n', N_patches);
fprintf('SLIP:\n');
fprintf('  D_max (center)     = %.3f km\n', D_max_best);
fprintf('  D_avg (mean)       = %.3f km\n', D_avg_best);
fprintf('  Taper function     = sqrt(1-(2s/W-1)²)\n');
fprintf('  Patch slips        = [%.3f, %.3f, %.3f, %.3f, %.3f] km\n\n', D_max_best*taper_w);
fprintf('SURFACE DIAGNOSTICS:\n');
fprintf('  Uz_peak            = %.4f km    (obs: %.4f km)\n', Uz_peak, max(Uz_obs));
fprintf('  Y_peak             = %+.1f km    (obs: %+.1f km)\n', Y_peak, 5.85);
fprintf('  FWHM               = %.1f km     (obs: %.1f km)\n', FWHM, 20.71);
fprintf('  R_g                = %.3f       (obs: %.3f)\n', R_g, 1.811);
fprintf('  g_fore             = %.4f      (obs: %.4f)\n', g_fore, 0.0783);
fprintf('  g_back             = %.4f      (obs: %.4f)\n', g_back, 0.0432);
fprintf('  S (excess area)    = %.2f km²   (obs: %.2f km²)\n', S_model, S_obs);
fprintf('  RMS (S-scaled)     = %.4f km\n\n', RMS_val);
fprintf('MODEL VALIDATION:\n');
fprintf('  D_avg / D_lit      = %.3f / 1.5 = %.2f\n', D_avg_best, D_avg_best/1.5);
fprintf('  FWHM Δ             = %+.1f%%\n', 100*(FWHM-20.71)/20.71);
fprintf('  R_g Δ              = %+.1f%%\n', 100*(R_g-1.811)/1.811);
fprintf('  Y_peak Δ           = %+.1f%%\n', 100*(Y_peak-5.85)/5.85);

% ---- FIGURE ----
figure('Position', [80, 80, 1300, 600], 'Visible', 'off');

% Left panel: full profile
subplot(1, 2, 1);
h_obs = plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.5);
hold on;
h_mod = plot(x_comp, Uz_best, '-', 'LineWidth', 2.5, 'Color', [0.8 0.15 0.15]);

% FWHM markers
plot([Y_left, Y_right], [hm, hm], 'b-', 'LineWidth', 2);
plot([Y_left, Y_left], [0, hm], 'b:', 'LineWidth', 1);
plot([Y_right, Y_right], [0, hm], 'b:', 'LineWidth', 1);
text((Y_left+Y_right)/2, hm + 0.02, sprintf('FWHM = %.1f km', FWHM), ...
    'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', 'b', 'FontWeight', 'bold');

% Peak marker
plot(Y_peak, Uz_peak, 'ro', 'MarkerSize', 10, 'MarkerFaceColor', 'r');
text(Y_peak + 1.5, Uz_peak + 0.01, sprintf('Y_{peak}=%+.1f km', Y_peak), ...
    'FontSize', 10, 'Color', 'r', 'FontWeight', 'bold');

% Fault trace
xline(0, 'k--', 'LineWidth', 1.5);
text(0.5, 0.05, 'Fault trace projection', 'FontSize', 9, 'Color', [0.3 0.3 0.3], 'Rotation', 90);

xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Uplift (km)', 'FontSize', 13);
title({'Vedma Dorsa Site 1: Best-Fit Taper Model vs Observation', ...
    sprintf('θ=%.0f°, z_{top}=%.0f km, z_{bottom}=%.0f km, D_{max}=%.3f km, D_{avg}=%.3f km', ...
    theta_best, z_top_best, z_bottom_best, D_max_best, D_avg_best)}, 'FontSize', 13);
legend([h_obs, h_mod], {'Magellan DEM observation', '5-patch elliptical taper model'}, ...
    'Location', 'northeast', 'FontSize', 11);
grid on;
xlim([-40, 40]);
ylim([0, max(Uz_obs)*1.15]);

% Right panel: residuals
subplot(1, 2, 2);
bar(Y_obs, residuals, 0.8, 'FaceColor', [0.5 0.5 0.5], 'EdgeColor', 'none');
hold on;
yline(0, 'k-', 'LineWidth', 1.5);
% ±1σ band
yline(std(residuals), 'r--', 'LineWidth', 1.5);
yline(-std(residuals), 'r--', 'LineWidth', 1.5);
xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Residual (obs - model) (km)', 'FontSize', 13);
title(sprintf('Fit Residuals | RMS = %.4f km (%.1f m) | σ = %.4f km (%.1f m)', ...
    RMS_val, RMS_val*1000, std(residuals), std(residuals)*1000), 'FontSize', 13);
grid on;
xlim([-30, 30]);

% Save
fname = fullfile(out_root, 'figures', 'T10_best_model_vs_observed.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('\nSaved: %s\n', fname);

% ---- Cross-section schematic ----
figure('Position', [80, 80, 900, 700], 'Visible', 'off');

% Subplot 1: Surface profile (top 40%)
subplot(4, 1, 1);
plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2);
hold on;
plot(x_comp, Uz_best, '-', 'LineWidth', 2, 'Color', [0.8 0.15 0.15]);
xlabel('Cross-strike distance (km)');
ylabel('Uplift (km)');
title('Surface uplift profile');
legend('Observed', 'Model', 'Location', 'best');
grid on;
xlim([-40, 40]);

% Subplot 2: Subsurface geometry (bottom 60%)
subplot(4, 1, 2:4);
z_center = (z_top_best + z_bottom_best) / 2;

% Fault plane (positive depth down for calculation, negative for plot)
fault_z = linspace(z_top_best, z_bottom_best, 200);
fault_x = (fault_z - z_center) / tand(theta_best);  % x offset from center

% Color patches by slip
cmap = autumn(256);
patch_slips = D_max_best * taper_w;

for ip = 1:N_patches
    z_start = z_top_best + (ip-1)*dV;
    z_end   = z_top_best + ip*dV;
    x_start = (z_start - z_center) / tand(theta_best);
    x_end   = (z_end - z_center) / tand(theta_best);
    x_mid = (x_start + x_end) / 2;

    c_idx = max(1, round((patch_slips(ip)/max(patch_slips)) * 255));
    plot([x_start, x_end], [-z_start, -z_end], '-', 'LineWidth', 8, ...
        'Color', cmap(c_idx, :));
    hold on;

    text(x_mid + 2, -(z_start+z_end)/2, sprintf('D=%.2f', patch_slips(ip)), ...
        'FontSize', 8, 'Color', 'r');
end

% Surface trace
yline(0, 'k-', 'LineWidth', 2);

% Depth reference lines
plot([0, fault_x(1)], [0, -z_top_best], 'k:', 'LineWidth', 1);
plot([0, fault_x(end)], [0, -z_bottom_best], 'k:', 'LineWidth', 1);

% Annotations
text(15, -z_top_best, sprintf('z_{top}=%.0f km', z_top_best), 'FontSize', 10, 'Color', 'b');
text(15, -z_bottom_best, sprintf('z_{bottom}=%.0f km', z_bottom_best), 'FontSize', 10, 'Color', 'b');
text(fault_x(1)-16, -(z_top_best+z_bottom_best)/2, sprintf('θ=%.0f°', theta_best), ...
    'FontSize', 12, 'Color', 'b', 'FontWeight', 'bold', 'Rotation', -theta_best);

xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Depth (km)', 'FontSize', 13);
title({'Subsurface Fault Geometry (elliptical taper, 5 patches)', ...
    sprintf('Vedma Dorsa Site 1 | θ=%.0f°, z_b=%.0f km, D_{avg}=%.3f km', ...
    theta_best, z_bottom_best, D_avg_best)}, 'FontSize', 13);
set(gca, 'YDir', 'reverse');
grid on;
axis equal;
xlim([-50, 50]);
ylim([-z_bottom_best-5, 5]);

fname = fullfile(out_root, 'figures', 'T10_cross_section_schematic.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

quit;
