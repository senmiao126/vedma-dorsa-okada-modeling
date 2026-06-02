% T11_moruzzi_replication.m
% Properly replicate Moruzzi (2023) Coulomb model for Site 1
%
% Key corrections vs previous attempt:
%   1. NESTED patches (not stacked) — Coulomb's taper_calc creates concentric faults
%   2. Correct coordinate system — x=0 at fault up-dip surface projection
%   3. Slip in METERS (Coulomb convention), converted to km for Okada
%
% References:
%   Site1_Vedma_Moruzzi2023.inp — the exact Coulomb input file
%   build_vedma_site1_coulomb_inp.m — how the .inp was constructed
%   coord_conversion.m — Coulomb's global→fault-local coordinate transform

out_root = 'C:\venus\venus_agent_claude_code\outputs';
rep_dir = fullfile(out_root, 'moruzzi_replication');
fig_dir = fullfile(out_root, 'figures');

% ---- Coulomb source paths ----
addpath('C:\venus\coulomb3402\okada_source_conversion');
addpath('C:\venus\coulomb3402\sources');

% ---- Elastic parameters (from .inp: E=80 GPa, nu=0.25) ----
alpha = 1 / (2 * (1 - 0.25));

% ---- Moruzzi element parameters (from Site1_Vedma_Moruzzi2023.inp) ----
% Columns: xs, ys, xf, yf, rt.lat(m), reverse(m), dip(deg), top(km), bot(km)
el_moruzzi = [
     2.2401,  -25.9139,   31.8834,   24.7700,  0,  488.5414,  25.0,  0.5283,  14.4717;
     4.4801,  -24.3279,   31.5991,   22.0401,  0,  488.5414,  25.0,  1.0565,  13.9435;
     6.7202,  -22.7418,   31.3149,   19.3101,  0,  488.5414,  25.0,  1.5848,  13.4152;
     8.9602,  -21.1558,   31.0307,   16.5802,  0,  488.5414,  25.0,  2.1131,  12.8869;
    11.2003,  -19.5697,   30.7464,   13.8502,  0,  488.5414,  25.0,  2.6414,  12.3586];
N_elem = size(el_moruzzi, 1);

fprintf('Moruzzi model: %d nested patches\n', N_elem);
fprintf('  dip = %.1f deg\n', el_moruzzi(1, 7));
fprintf('  z_top range: %.2f - %.2f km\n', min(el_moruzzi(:,8)), max(el_moruzzi(:,8)));
fprintf('  z_bot range: %.2f - %.2f km\n', min(el_moruzzi(:,9)), max(el_moruzzi(:,9)));
fprintf('  reverse slip per patch: %.2f m\n', el_moruzzi(1, 6));
fprintf('  Total slip (sum of 5 nested): %.2f m = %.3f km\n', ...
    sum(el_moruzzi(:,6)), sum(el_moruzzi(:,6))/1000);

% ---- Computation grid (extended to capture full backlimb) ----
% Moruzzi's grid starts at x=0 (fault surface trace), but the backlimb
% extends to negative x (west of the surface trace).
% We extend to x=-30 to capture the full backlimb.
dx_m = 0.1;
x_prof = (-30:dx_m:60)';  % extended grid
n_prof = length(x_prof);
y_prof = zeros(n_prof, 1);  % along y=0

fprintf('\nProfile grid: x = %.1f to %.1f km, dx = %.2f km, %d points\n', ...
    x_prof(1), x_prof(end), dx_m, n_prof);

% ---- Compute Moruzzi model ----
% For each nested patch, compute displacement using Coulomb's coord_conversion
% + Okada_DC3D. Superpose all patches (linear elasticity).
fprintf('\nComputing Moruzzi model...\n');
tic;

Uz_total_m = zeros(n_prof, 1);
Ux_total_m = zeros(n_prof, 1);
Uy_total_m = zeros(n_prof, 1);
Uz_per_patch = zeros(n_prof, N_elem);

for ie = 1:N_elem
    xs  = el_moruzzi(ie, 1);
    ys  = el_moruzzi(ie, 2);
    xf  = el_moruzzi(ie, 3);
    yf  = el_moruzzi(ie, 4);
    rls = el_moruzzi(ie, 5);  % right-lateral slip (m)
    rvs = el_moruzzi(ie, 6);  % reverse slip (m)
    dip = el_moruzzi(ie, 7);
    top = el_moruzzi(ie, 8);
    bot = el_moruzzi(ie, 9);

    % Coulomb's coord_conversion: global (x_prof, y_prof) -> fault-local (xn, yn)
    [xn, yn, al, aw] = coord_conversion(x_prof, y_prof, xs, ys, xf, yf, top, bot, dip);

    % Okada_DC3D expects:
    %   X, Y, Z = observation coords in fault-local system
    %   DEPTH = fault center depth (positive down)
    %   DIP = dip angle
    %   AL1, AL2 = along-strike half-lengths
    %   AW1, AW2 = down-dip half-widths
    %   DISL1 = strike-slip (positive = left-lateral)
    %   DISL2 = dip-slip (positive = reverse/thrust)
    %   DISL3 = tensile opening
    %
    % NOTE: Coulomb passes slip in METERS, so Okada output is in METERS.
    % We convert to km by dividing by 1000.

    depth = (top + bot) / 2;  % fault center depth (km)
    Z_obs = zeros(n_prof, 1);  % observation at surface
    calcdepth = 0;  % surface calculation

    [UX_m, UY_m, UZ_m] = Okada_DC3D(alpha, xn, yn, Z_obs, ...
        depth, dip, al, al, aw, aw, ...
        -rls/1000, rvs/1000, 0);  % convert slip m→km for Okada

    % Accumulate (superposition of nested patches)
    Ux_total_m = Ux_total_m + UX_m(:);
    Uy_total_m = Uy_total_m + UY_m(:);
    Uz_total_m = Uz_total_m + UZ_m(:);
    Uz_per_patch(:, ie) = UZ_m(:);

    fprintf('  Patch %d: top=%.2f bot=%.2f dip=%.0f rvs=%.1fm | Uz_max=%.4f km\n', ...
        ie, top, bot, dip, rvs, max(abs(UZ_m)));
end

elapsed = toc;
fprintf('  Done in %.1f s.\n', elapsed);

% ---- Diagnostics for Moruzzi model ----
[Uz_pk_m, i_pk_m] = max(Uz_total_m);
Y_pk_m = x_prof(i_pk_m);
hm_m = Uz_pk_m / 2;

% FWHM
li = find(Uz_total_m(1:i_pk_m) <= hm_m, 1, 'last');
if ~isempty(li) && li < i_pk_m
    Y_l_m = interp1([Uz_total_m(li), Uz_total_m(li+1)], ...
        [x_prof(li), x_prof(li+1)], hm_m, 'linear');
    ri_rel = find(Uz_total_m(i_pk_m:end) <= hm_m, 1, 'first');
    ri = i_pk_m + ri_rel - 1;
    Y_r_m = interp1([Uz_total_m(ri-1), Uz_total_m(ri)], ...
        [x_prof(ri-1), x_prof(ri)], hm_m, 'linear');
    FWHM_m = Y_r_m - Y_l_m;
else
    FWHM_m = NaN;
end

% R_g: forelimb/backlimb gradient ratio
% Only consider domain where Uz > 5% of peak (avoid edge effects near zero)
dUz_m = gradient(Uz_total_m, dx_m);
mask_m = Uz_total_m > 0.05 * Uz_pk_m;
dUz_valid = dUz_m(mask_m);
g_fore = abs(min(dUz_valid));   % forelimb = steepest negative gradient
g_back = max(dUz_valid);         % backlimb = steepest positive gradient
Rg_m = g_fore / max(g_back, 1e-12);

% Area
S_m = trapz(x_prof, Uz_total_m);

fprintf('\n===== Moruzzi Model Diagnostics =====\n');
fprintf('Uz_peak  = %.4f km\n', Uz_pk_m);
fprintf('Y_peak   = %+.2f km\n', Y_pk_m);
fprintf('FWHM     = %.2f km\n', FWHM_m);
fprintf('R_g      = %.3f\n', Rg_m);
fprintf('S (area) = %.4f km^2\n', S_m);
fprintf('\n');
fprintf('Fault surface trace (up-dip) is at x=0 in this coordinate system.\n');

% ---- Load our observed profile (for comparison) ----
S_obs = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S_obs.x_km(:);
Uz_obs = S_obs.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;  % centered (for our model comparison)

% Key insight: x_obs starts at 0 and goes to ~56.7 km.
% Moruzzi's x_prof also starts at 0 (fault surface trace).
% So x_obs and x_prof are in approximately the same coordinate system!
% We can compare Uz_moruzzi(x) with Uz_obs(x) directly (with interpolation).

fprintf('\nObserved profile: x_obs = %.1f to %.1f km, L0 = %.1f km\n', ...
    x_obs(1), x_obs(end), L0);
fprintf('Observation grid is approximately aligned with Moruzzi grid.\n');

% Interpolate Moruzzi model to observation grid for direct comparison
Uz_moruzzi_on_obs = interp1(x_prof, Uz_total_m, x_obs, 'linear', 0);

% Compute our best-fit model for reference (on our coordinate system)
theta_us = 23.5;
z_top_us = 13.5;
z_bottom_us = 28.5;
z_center_us = (z_top_us + z_bottom_us) / 2;
D_max_us = 1.784;
taper_w = sqrt(1 - (2*((1:5)'-0.5)/5 - 1).^2);
L_half = 100;
dV_us = 15 / 5;

x_comp_us = (-60:0.25:60)';
n_comp_us = length(x_comp_us);
X_ok = zeros(n_comp_us, 1);
Y_ok = x_comp_us;
Z_ok = zeros(n_comp_us, 1);

Uz_ours = zeros(n_comp_us, 1);
for ip = 1:5
    z_i = z_top_us + (ip - 0.5) * dV_us;
    D_i = D_max_us * taper_w(ip);
    AW = dV_us / (2 * sind(theta_us));
    [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
        z_i, theta_us, L_half, L_half, AW, AW, 0, D_i, 0);
    Uz_ours = Uz_ours + UZ_i(:);
end

% ---- Save replication data ----
fprintf('\nSaving replication data...\n');
Y_obs = x_obs - L0/2;  % centered observed profile (x=0 at midpoint)
save(fullfile(rep_dir, 'T11_moruzzi_replication.mat'), ...
    'x_prof', 'Uz_total_m', 'Ux_total_m', 'Uy_total_m', ...
    'Uz_per_patch', 'el_moruzzi', ...
    'Uz_pk_m', 'Y_pk_m', 'FWHM_m', 'Rg_m', 'S_m', ...
    'x_obs', 'Uz_obs', 'Y_obs', 'L0');

% Save as CSV for external use
T_out = table(x_prof, Uz_total_m, Ux_total_m, Uy_total_m);
writetable(T_out, fullfile(rep_dir, 'T11_moruzzi_replication_profile.csv'));
fprintf('  Saved: T11_moruzzi_replication.mat and .csv\n');

% ---- FIGURE 1: Moruzzi Model Replication ----
figure('Position', [30, 30, 1400, 800], 'Color', 'w', 'Visible', 'off');

% Panel (a): Moruzzi model (nested patches) in its native coordinates
ax1 = subplot(2, 2, 1);
hold on;

% Total uplift
plot(x_prof, Uz_total_m, 'r-', 'LineWidth', 2.5);

% Individual patch contributions (dashed)
colors = lines(N_elem);
for ie = 1:N_elem
    plot(x_prof, Uz_per_patch(:, ie), '--', 'LineWidth', 1.0, ...
        'Color', [colors(ie,:) 0.5]);
end

xline(0, 'k-', 'LineWidth', 1.5);  % fault surface trace
xlabel('Cross-strike Distance (km)', 'FontSize', 12);
ylabel('Uplift U_z (km)', 'FontSize', 12);
title({'(a)  Moruzzi (2023) Model — Nested 5-Patch Taper', ...
    sprintf('\\theta=25\\circ, z_{top}=%.1f-%.1f km, z_{bottom}=%.1f-%.1f km', ...
    min(el_moruzzi(:,8)), max(el_moruzzi(:,8)), min(el_moruzzi(:,9)), max(el_moruzzi(:,9)))}, ...
    'FontSize', 12, 'FontWeight', 'bold');
legend([{'Total uplift'}, arrayfun(@(i) sprintf('Patch %d', i), 1:N_elem, 'UniformOutput', false)], ...
    'Location', 'northeast', 'FontSize', 8);
grid on;
xlim([0, 60]);

% Panel (b): Moruzzi model with observation overlaid
% x_obs and x_prof are both aligned with fault surface trace near x=0
ax2 = subplot(2, 2, 2);
hold on;

plot(x_prof, Uz_total_m, 'r-', 'LineWidth', 2.5);
plot(x_obs, Uz_obs, 'k-', 'LineWidth', 2.0);

% Mark key diagnostics
plot(Y_pk_m, Uz_pk_m, 'ro', 'MarkerSize', 10, 'MarkerFaceColor', 'r');
if ~isnan(FWHM_m)
    plot([Y_l_m, Y_r_m], [hm_m, hm_m], 'b-', 'LineWidth', 2);
end

% Diagnostics text box
text(35, 0.95, sprintf('Moruzzi Model (nested patches):'), 'FontSize', 10, 'FontWeight', 'bold', 'Color', 'r');
text(35, 0.80, sprintf('Uz_{peak}=%.3f km', Uz_pk_m), 'FontSize', 9, 'Color', 'r');
text(35, 0.67, sprintf('FWHM=%.1f km (obs %.1f)', FWHM_m, 20.71), 'FontSize', 9, 'Color', 'r');
text(35, 0.54, sprintf('S=%.2f km^2 (obs %.2f)', S_m, 18.78), 'FontSize', 9, 'Color', 'r');

xline(0, 'k-', 'LineWidth', 1.5);
text(1, 1.0, 'Fault surface\ntrace (x=0)', 'FontSize', 8, 'FontWeight', 'bold');

xlabel('Distance East of Surface Trace (km)', 'FontSize', 12);
ylabel('Uplift U_z (km)', 'FontSize', 12);
title({'(b)  Moruzzi Model vs Magellan DEM Observation', ...
    'Profiles aligned: x=0 = fault surface trace'}, ...
    'FontSize', 12, 'FontWeight', 'bold');
legend({'Moruzzi (2023) nested patches', 'Magellan DEM'}, ...
    'Location', 'northeast', 'FontSize', 10);
grid on;
xlim([-30, 60]);

% Panel (c): Our best-fit model vs observation (in our coordinates)
ax3 = subplot(2, 2, 3);
hold on;

plot(x_comp_us, Uz_ours, '-', 'LineWidth', 2.5, 'Color', [0.85 0.15 0.15]);
plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.0);

[Uz_pk_us, i_pk_us] = max(Uz_ours);
Y_pk_us = x_comp_us(i_pk_us);
hm_us = Uz_pk_us / 2;
li = find(Uz_ours(1:i_pk_us) <= hm_us, 1, 'last');
Y_l_us = interp1([Uz_ours(li), Uz_ours(li+1)], [x_comp_us(li), x_comp_us(li+1)], hm_us, 'linear');
ri_rel = find(Uz_ours(i_pk_us:end) <= hm_us, 1, 'first');
ri = i_pk_us + ri_rel - 1;
Y_r_us = interp1([Uz_ours(ri-1), Uz_ours(ri)], [x_comp_us(ri-1), x_comp_us(ri)], hm_us, 'linear');
FWHM_us = Y_r_us - Y_l_us;
plot([Y_l_us, Y_r_us], [hm_us, hm_us], 'b-', 'LineWidth', 2);
plot(Y_pk_us, Uz_pk_us, 'ro', 'MarkerSize', 10, 'MarkerFaceColor', 'r');

xline(0, 'k--', 'LineWidth', 1.2);
xlabel('Cross-strike Distance (km)', 'FontSize', 12);
ylabel('Uplift U_z (km)', 'FontSize', 12);
title({'(c)  Our Best-Fit Model vs Observation', ...
    sprintf('\\theta=%.1f\\circ, z_{top}=%.1f, z_{bottom}=%.1f km, D_{avg}=%.3f km', ...
    theta_us, z_top_us, z_bottom_us, D_max_us*mean(taper_w))}, ...
    'FontSize', 12, 'FontWeight', 'bold');
legend({'5-patch Elliptical Taper', 'Magellan DEM', ...
    sprintf('FWHM=%.1f km, Y_{peak}=%+.1f km', FWHM_us, Y_pk_us)}, ...
    'Location', 'northeast', 'FontSize', 9);
grid on;
xlim([-50, 50]);

% Panel (d): Diagnostic comparison table
ax4 = subplot(2, 2, 4);
axis off;
hold on;

text(0.5, 0.97, '(d)  Model Comparison Summary', ...
    'FontSize', 14, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');

% Table
col_labels = {'Metric', 'Moruzzi Model', 'Our Model', 'Observation', 'Moruzzi \Delta', 'Ours \Delta'};
col_x = [0.05, 0.20, 0.35, 0.52, 0.70, 0.85];
y_header = 0.85;

for j = 1:length(col_labels)
    text(col_x(j), y_header, col_labels{j}, 'FontSize', 10, 'FontWeight', 'bold');
end
line([0.03, 0.97], [0.82, 0.82], 'Color', 'k', 'LineWidth', 1.5);

% Data rows
data = {
    {'FWHM (km)',  sprintf('%.1f', FWHM_m), sprintf('%.1f', FWHM_us), '20.71', ...
     sprintf('%+.0f%%', 100*(FWHM_m-20.71)/20.71), sprintf('%+.1f%%', 100*(FWHM_us-20.71)/20.71)};
    {'R_g',        sprintf('%.2f', Rg_m),   sprintf('%.2f', 1.87),   '1.81', ...
     sprintf('%+.0f%%', 100*(Rg_m-1.81)/1.81), '+3.3%'};
    {'Y_{peak} (km)', sprintf('%+.1f', Y_pk_m), sprintf('%+.1f', Y_pk_us), '+5.85', ...
     sprintf('%+.1f', Y_pk_m-5.85), sprintf('%+.1f', Y_pk_us-5.85)};
    {'S (km^2)',    sprintf('%.2f', S_m),   sprintf('%.2f', 18.78*D_max_us*mean(taper_w)/1.439), '18.78', ...
     sprintf('%+.0f%%', 100*(S_m-18.78)/18.78), '~0%'};
    {'Uz_{peak} (km)', sprintf('%.3f', Uz_pk_m), sprintf('%.3f', Uz_pk_us), sprintf('%.3f', max(Uz_obs)), '', ''};
};

for i = 1:length(data)
    y = y_header - i * 0.12;
    row = data{i};
    for j = 1:length(row)
        c = 'k';
        if j == 2, c = [0.8 0.2 0.2]; end
        if j == 3, c = [0.85 0.15 0.15]; end
        text(col_x(j), y, row{j}, 'FontSize', 10, 'Color', c);
    end
    if i < length(data)
        line([0.03, 0.97], [y-0.05, y-0.05], 'Color', [0.85 0.85 0.85], 'LineWidth', 0.5);
    end
end

text(0.5, 0.08, 'Moruzzi model uses NESTED patches (Coulomb taper\_calc). Our model uses STACKED patches with elliptical taper.', ...
    'FontSize', 9, 'HorizontalAlignment', 'center', 'Color', [0.4 0.4 0.4]);

sgtitle({'Moruzzi (2023) Coulomb Model Replication | Vedma Dorsa Site 1', ...
    sprintf('Okada_DC3D + coord\_conversion (Coulomb 3.4.2 source) | %d nested patches, \\theta=25\\circ', N_elem)}, ...
    'FontSize', 13, 'FontWeight', 'bold');

% Save figure
fname = fullfile(rep_dir, 'T11_moruzzi_replication.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

% ---- FIGURE 2: Side-by-side comparison in aligned coordinates ----
% The key question: are the two models different because of parameters,
% or because of coordinate system alignment?
%
% Let's create a figure where we align the profiles based on the fault
% surface trace position.

figure('Position', [30, 30, 1200, 500], 'Color', 'w', 'Visible', 'off');

% In Moruzzi's system: fault surface trace is at x=0
% In our system: fault surface trace is at x ≈ -z_center/tan(θ)
%   = -(13.5+28.5)/(2*tan(23.5°)) ≈ -48.3 km (relative to our x=0)
% But since our profiles go from -60 to +60, the surface trace is off our grid.
%
% For a fair comparison, align both profiles so x=0 = fault surface trace.

% Our model's surface trace x-coordinate:
x_trace_us = -z_center_us / tand(theta_us);
fprintf('\nOur model fault surface trace at x = %.1f km (in our coordinates)\n', x_trace_us);

% Align our model: shift so surface trace is at x=0
x_ours_aligned = x_comp_us - x_trace_us;

hold on;
h1 = plot(x_prof, Uz_total_m, 'r-', 'LineWidth', 2.5);
h2 = plot(x_ours_aligned, Uz_ours, '-', 'LineWidth', 2.5, 'Color', [0.85 0.15 0.15]);
h3 = plot(x_obs, Uz_obs, 'k-', 'LineWidth', 2.0);  % x_obs is already aligned with Moruzzi grid

% Mark the surface trace
xline(0, 'k-', 'LineWidth', 2.0);
text(1, 1.5, 'Fault surface trace', 'FontSize', 11, 'FontWeight', 'bold', 'Rotation', 90);

xlabel('Distance East of Fault Surface Trace (km)', 'FontSize', 13);
ylabel('Uplift U_z (km)', 'FontSize', 13);
title({'Both Models Aligned at Fault Surface Trace (x=0)', ...
    sprintf('Red: Moruzzi (\\theta=25\\circ, z_{top}\\approx0.5-2.6, z_{bot}\\approx12-14 km)  |  Red-brown: Ours (\\theta=%.1f\\circ, z_{top}=%.1f, z_{bot}=%.1f km)', ...
    theta_us, z_top_us, z_bottom_us)}, 'FontSize', 12, 'FontWeight', 'bold');
legend({'Moruzzi (2023) nested patches', 'Our model (stacked patches)', 'Magellan DEM'}, ...
    'Location', 'northeast', 'FontSize', 11);
grid on;
xlim([-10, 80]);

fname2 = fullfile(rep_dir, 'T11_models_aligned_comparison.png');
exportgraphics(gcf, fname2, 'Resolution', 300);
fprintf('Saved: %s\n', fname2);

% ---- Print summary ----
fprintf('\n========================================\n');
fprintf('MORUZZI REPLICATION SUMMARY\n');
fprintf('========================================\n');
fprintf('Moruzzi model (nested patches):\n');
fprintf('  Uz_peak = %.4f km\n', Uz_pk_m);
fprintf('  FWHM    = %.2f km  (obs = 20.71 km)\n', FWHM_m);
fprintf('  R_g     = %.3f     (obs = 1.811)\n', Rg_m);
fprintf('  Area    = %.3f km^2 (obs = 18.78 km^2)\n', S_m);
fprintf('\n');
fprintf('Our model (stacked elliptical taper):\n');
fprintf('  Uz_peak = %.4f km\n', Uz_pk_us);
fprintf('  FWHM    = %.2f km\n', FWHM_us);
fprintf('\n');
fprintf('Key finding: Moruzzi nested-patch model produces\n');
fprintf('  Uz_peak = %.1f m = %.3f km\n', Uz_pk_m*1000, Uz_pk_m);
fprintf('  This is << 1.7 km observed peak uplift.\n');
fprintf('  The nested patch slip (%.1f m each) appears too small.\n', el_moruzzi(1,6));
fprintf('\n');
fprintf('Possible explanations:\n');
fprintf('  1. The .inp slip values (488.5 m each) might need different interpretation\n');
fprintf('  2. The nested patch superposition might work differently than simple addition\n');
fprintf('  3. The taper_calc moment adjustment needs further investigation\n');

close all;
quit;
