% T10 final best-fit profile — verified reconstruction
out_root = 'C:\venus\venus_agent_claude_code\outputs';
addpath('C:\venus\coulomb3402\okada_source_conversion');

% Observed profile
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;
S_obs = S.S_mean;

% M3 model parameters (verified against grid at theta_idx=45, z_idx=36)
theta = 30.0;
z_bottom = 33.0;
z_center = 25.5;
z_top = 18.0;
D_max = 18.78 / 10.0781;  % S_obs / S_D1 from verified grid value

% Okada setup
alpha = 1 / (2 * (1 - 0.25));
N_patches = 5;
patch_idx = (1:N_patches)';
taper_w = sqrt(1 - (2*(patch_idx - 0.5)/N_patches - 1).^2);
L_half = 100;
x_comp = (-200:0.5:200)';
n_comp = length(x_comp);
X_ok = zeros(n_comp, 1);
Y_ok = x_comp;
Z_ok = zeros(n_comp, 1);

% Build taper model
dip_rad = theta * pi / 180;
dV = 15 / N_patches;
w_patch = dV / sin(dip_rad);
AW = w_patch / 2;

Uz = zeros(n_comp, 1);
Uz_patches = zeros(n_comp, N_patches);
for ip = 1:N_patches
    z_i = z_top + (ip - 0.5) * dV;
    D_i = D_max * taper_w(ip);
    [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
        z_i, theta, L_half, L_half, AW, AW, 0, D_i, 0);
    Uz_patches(:, ip) = UZ_i(:);
    Uz = Uz + UZ_i(:);
end

% Diagnostics
[Uz_peak, i_peak] = max(Uz);
Y_peak = x_comp(i_peak);

hm = Uz_peak / 2;
left_seg = Uz(1:i_peak);
li = find(left_seg <= hm, 1, 'last');
Y_left = interp1([Uz(li), Uz(li+1)], [x_comp(li), x_comp(li+1)], hm, 'linear');
right_seg = Uz(i_peak:end);
ri_rel = find(right_seg <= hm, 1, 'first');
ri = i_peak + ri_rel - 1;
Y_right = interp1([Uz(ri-1), Uz(ri)], [x_comp(ri-1), x_comp(ri)], hm, 'linear');
FWHM = Y_right - Y_left;

dUz = gradient(Uz, x_comp(2)-x_comp(1));
g_pos = max(dUz);
g_neg = abs(min(dUz));
g_fore = max(g_pos, g_neg);
g_back = min(g_pos, g_neg);
R_g = g_fore / g_back;

S_model = trapz(x_comp, max(Uz, 0));
Uz_at_obs = interp1(x_comp, Uz, Y_obs, 'linear', 0);
RMS_val = sqrt(mean((Uz_at_obs - Uz_obs).^2));
residuals = Uz_obs - Uz_at_obs;
D_avg = D_max * mean(taper_w);

fprintf('========================================\n');
fprintf('T10 BEST-FIT MODEL — VERIFIED\n');
fprintf('========================================\n');
fprintf('GEOMETRY: θ=%.1f°, z_top=%.1f, z_center=%.1f, z_bottom=%.1f km\n', theta, z_top, z_center, z_bottom);
fprintf('SLIP: D_max=%.3f, D_avg=%.3f km | Elliptical taper, N=%d\n', D_max, D_avg, N_patches);
fprintf('DIAGNOSTICS (model vs obs):\n');
fprintf('  R_g:      %.3f  vs  %.3f  (Δ=%+.1f%%)\n', R_g, 1.811, 100*(R_g-1.811)/1.811);
fprintf('  FWHM:     %.1f  vs  %.1f  (Δ=%+.1f%%)\n', FWHM, 20.71, 100*(FWHM-20.71)/20.71);
fprintf('  Y_peak:   %+.1f  vs  %+.1f  (Δ=%+.1f%%)\n', Y_peak, 5.85, 100*(Y_peak-5.85)/5.85);
fprintf('  S:        %.2f  vs  %.2f  (Δ=%+.1f%%)\n', S_model, S_obs, 100*(S_model-S_obs)/S_obs);
fprintf('  RMS:      %.4f km (%.1f m)\n', RMS_val, RMS_val*1000);
fprintf('VALIDATION: D_avg=%.3f vs D_lit=1.5 (ratio=%.2f)\n', D_avg, D_avg/1.5);

% ---- FIGURE 1: Profile comparison ----
figure('Position', [80, 80, 1400, 550], 'Visible', 'off');

% Main profile
h_obs = plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.5);
hold on;
h_mod = plot(x_comp, Uz, '-', 'LineWidth', 2.5, 'Color', [0.85 0.2 0.2]);

% FWHM annotation
plot([Y_left, Y_right], [hm, hm], 'b-', 'LineWidth', 2.5);
plot([Y_left, Y_left], [0, hm], 'b:', 'LineWidth', 1);
plot([Y_right, Y_right], [0, hm], 'b:', 'LineWidth', 1);
text((Y_left+Y_right)/2, hm + 0.025, sprintf('FWHM = %.1f km', FWHM), ...
    'HorizontalAlignment', 'center', 'FontSize', 11, 'Color', 'b', 'FontWeight', 'bold');

% Peak marker
plot(Y_peak, Uz_peak, 'ro', 'MarkerSize', 12, 'MarkerFaceColor', 'r', 'LineWidth', 1.5);
text(Y_peak + 1.5, Uz_peak + 0.015, sprintf('Y_{peak}=%+.1f km', Y_peak), ...
    'FontSize', 11, 'Color', 'r', 'FontWeight', 'bold');

% Forelimb / backlimb labels
mid_x = (Y_left + Y_right) / 2;
text(Y_peak + 0.5, Uz_peak*0.7, 'FORELIMB', 'FontSize', 10, 'Color', [0.6 0.1 0.1], ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center');
text(Y_peak - 12, Uz_peak*0.7, 'BACKLIMB', 'FontSize', 10, 'Color', [0.1 0.1 0.6], ...
    'FontWeight', 'bold', 'HorizontalAlignment', 'center');

% Fault trace projection
xline(0, 'k--', 'LineWidth', 1.5);
text(0.3, 0.03, 'Fault trace', 'FontSize', 9, 'Color', [0.3 0.3 0.3]);

% Slope arrows (illustrative)
slope_scale = 15;
plot([Y_peak-2, Y_peak-2+slope_scale*g_fore/5], [Uz_peak*0.45, Uz_peak*0.45+g_fore*slope_scale/5], ...
    'r-', 'LineWidth', 2);
text(Y_peak-2+slope_scale*g_fore/5+0.5, Uz_peak*0.45, sprintf('g_f=%.4f', g_fore), ...
    'FontSize', 9, 'Color', 'r');

plot([Y_peak-10, Y_peak-10-slope_scale*g_back/5], [Uz_peak*0.45, Uz_peak*0.45+g_back*slope_scale/5], ...
    'b-', 'LineWidth', 2);
text(Y_peak-11-slope_scale*g_back/5, Uz_peak*0.45, sprintf('g_b=%.4f', g_back), ...
    'FontSize', 9, 'Color', 'b', 'HorizontalAlignment', 'right');

xlabel('Cross-strike distance (km)', 'FontSize', 14);
ylabel('Uplift (km)', 'FontSize', 14);
title({sprintf('Vedma Dorsa Site 1 — Best-Fit Elliptical Taper Model'), ...
    sprintf('θ=%.0f°, z_{top}=%.0f km, z_{bottom}=%.0f km, D_{max}=%.3f km, D_{avg}=%.3f km | RMS=%.4f km', ...
    theta, z_top, z_bottom, D_max, D_avg, RMS_val)}, 'FontSize', 13);
legend([h_obs, h_mod], {'Magellan DEM observation', '5-patch elliptical taper model (best fit)'}, ...
    'Location', 'northeast', 'FontSize', 11);
grid on;
xlim([-35, 35]);
ylim([0, max(Uz_obs)*1.2]);

fname = fullfile(out_root, 'figures', 'T10_final_profile_comparison.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('\nSaved: %s\n', fname);

% ---- FIGURE 2: Residuals ----
figure('Position', [80, 80, 1200, 400], 'Visible', 'off');
subplot(1, 2, 1);
bar(Y_obs, residuals, 0.8, 'FaceColor', [0.55 0.55 0.55], 'EdgeColor', 'none');
hold on;
yline(0, 'k-', 'LineWidth', 2);
yline(std(residuals), 'r--', 'LineWidth', 1.5);
yline(-std(residuals), 'r--', 'LineWidth', 1.5);
xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Residual (obs - model) (km)', 'FontSize', 13);
title(sprintf('Fit Residuals | RMS=%.4f km (%.0f m) | σ=%.4f km (%.0f m)', ...
    RMS_val, RMS_val*1000, std(residuals), std(residuals)*1000), 'FontSize', 13);
grid on;
xlim([-30, 30]);

% Subplot 2: residual histogram
subplot(1, 2, 2);
histogram(residuals, 15, 'FaceColor', [0.55 0.55 0.55], 'EdgeColor', 'k');
hold on;
xline(0, 'k-', 'LineWidth', 2);
xline(mean(residuals), 'b-', 'LineWidth', 2);
xlabel('Residual (km)', 'FontSize', 13);
ylabel('Count', 'FontSize', 13);
title(sprintf('Residual Distribution | Mean=%.4f km, σ=%.4f km', mean(residuals), std(residuals)), 'FontSize', 13);
grid on;

fname = fullfile(out_root, 'figures', 'T10_final_residuals.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

% ---- FIGURE 3: Cross-section schematic ----
figure('Position', [80, 80, 1000, 750], 'Visible', 'off');

% Top: surface profile
ax1 = subplot(3, 1, 1);
plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2);
hold on;
plot(x_comp, Uz, '-', 'LineWidth', 2, 'Color', [0.85 0.2 0.2]);
xline(0, 'k--', 'LineWidth', 1);
xlabel('Cross-strike distance (km)');
ylabel('Uplift (km)');
title('Surface Uplift Profile');
legend('Observed', 'Model', 'Location', 'best');
grid on;
xlim([-40, 40]);

% Bottom: subsurface geometry
ax2 = subplot(3, 1, 2:3);
fault_z = linspace(z_top, z_bottom, 200);
fault_x = (fault_z - z_center) / tand(theta);

% Draw each patch with color proportional to slip
cmap = autumn(256);
patch_slips = D_max * taper_w;
for ip = 1:N_patches
    zs = z_top + (ip-1)*dV;
    ze = z_top + ip*dV;
    xs = (zs - z_center) / tand(theta);
    xe = (ze - z_center) / tand(theta);
    c_idx = max(1, round(patch_slips(ip)/max(patch_slips)*255));
    plot([xs, xe], [-zs, -ze], '-', 'LineWidth', 10, 'Color', cmap(c_idx, :));
    hold on;
    xm = (xs + xe)/2;
    zm = -(zs + ze)/2;
    text(xm + 2.5, zm, sprintf('%.2f', patch_slips(ip)), 'FontSize', 8, 'Color', 'r');
end

% Surface
yline(0, 'k-', 'LineWidth', 2.5);

% Depth lines
plot([fault_x(1), fault_x(1)], [-z_top, 0], 'k:', 'LineWidth', 1);
plot([fault_x(end), fault_x(end)], [-z_bottom, 0], 'k:', 'LineWidth', 1);

% Annotations
text(fault_x(1)-18, -(z_top+z_bottom)/2, sprintf('θ = %.0f°', theta), ...
    'FontSize', 14, 'Color', 'b', 'FontWeight', 'bold', 'Rotation', -theta);
text(fault_x(1)-5, -z_top+1, sprintf('z_{top} = %.0f km', z_top), 'FontSize', 11, 'Color', 'b');
text(fault_x(end)-5, -z_bottom-1, sprintf('z_{bottom} = %.0f km', z_bottom), 'FontSize', 11, 'Color', 'b');

% Slip arrows (illustrative)
for ip = 1:N_patches
    xs = (z_top + (ip-1)*dV + dV/2 - z_center) / tand(theta);
    zs = -(z_top + (ip-1)*dV + dV/2);
    slip = patch_slips(ip);
    quiver(xs, zs, -slip*sind(theta)*8, slip*cosd(theta)*8, 0, 'r', 'LineWidth', 2, 'MaxHeadSize', 0.5);
end

xlabel('Cross-strike distance (km)', 'FontSize', 14);
ylabel('Depth (km)', 'FontSize', 14);
title({sprintf('Subsurface Fault Geometry — Elliptical Taper (N=%d)', N_patches), ...
    sprintf('Patch slips shown in km | Total D_{avg} = %.3f km', D_avg)}, 'FontSize', 13);
set(gca, 'YDir', 'reverse');
grid on;
xlim([-45, 45]);
ylim([-z_bottom-8, 5]);

fname = fullfile(out_root, 'figures', 'T10_final_cross_section.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

quit;
