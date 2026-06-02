% T11: Generate supplementary figures for PPT presentation
% Figures: θ-z degeneracy scatter, D validation comparison, complete work summary

out_root = 'C:\venus\venus_agent_claude_code\outputs';
fig_dir = fullfile(out_root, 'figures');

% ---- Load T10 grid data ----
T = readtable(fullfile(out_root, 'tables', 'T10_taper_diagnostics.csv'));
n_theta = 89; n_z = 95;
theta_sweep = (8:0.5:52)';
z_center_sweep = (8:0.5:55)';
z_bottom_sweep = z_center_sweep + 7.5;

% Correct reshape
S_over_D   = reshape(T.S_over_D_km,      [n_z, n_theta])';
R_g_val    = reshape(T.R_g,              [n_z, n_theta])';
FWHM_val   = reshape(T.FWHM_km,          [n_z, n_theta])';
Y_peak_val = reshape(T.Y_peak_km,        [n_z, n_theta])';
RMS_D1     = reshape(T.RMS_km,           [n_z, n_theta])';
Uz_peak_D1 = reshape(T.Uz_peak_per_D_km, [n_z, n_theta])';

% Observed
Rg_obs = 1.811;
FWHM_obs = 20.71;
Yp_obs = 5.85;
S_obs = 18.78;
D_lit = 1.5;

% ---- Morphology-constrained models ----
mask_Rg   = abs(R_g_val - Rg_obs) ./ Rg_obs < 0.10;
mask_FWHM = abs(FWHM_val - FWHM_obs) ./ FWHM_obs < 0.10;
mask_Yp   = abs(Y_peak_val - Yp_obs) ./ max(abs(Yp_obs), 1) < 0.15;
mask_all = mask_Rg & mask_FWHM & mask_Yp;

% ---- Cost functions ----
cost_morph = ((R_g_val - Rg_obs) / Rg_obs).^2 + ...
             ((FWHM_val - FWHM_obs) / FWHM_obs).^2 + ...
             ((Y_peak_val - Yp_obs) / max(abs(Yp_obs), 1)).^2;
cost_morph(isnan(cost_morph)) = Inf;

% ---- Find 63 compatible models and compute D ----
[i_t_all, i_z_all] = find(mask_all);
n_comp = length(i_t_all);

theta_comp = theta_sweep(i_t_all);
zb_comp = z_bottom_sweep(i_z_all);
SD_comp = zeros(n_comp, 1);
D_max_comp = zeros(n_comp, 1);
D_avg_comp = zeros(n_comp, 1);
cost_comp = zeros(n_comp, 1);

for k = 1:n_comp
    SD_comp(k) = S_over_D(i_t_all(k), i_z_all(k));
    D_max_comp(k) = S_obs / SD_comp(k);
    D_avg_comp(k) = D_max_comp(k) * 0.8066;
    cost_comp(k) = cost_morph(i_t_all(k), i_z_all(k));
end

% Best model
[~, idx_best] = min(cost_comp);
theta_best = theta_comp(idx_best);
zb_best = zb_comp(idx_best);
D_max_best = D_max_comp(idx_best);
D_avg_best = D_avg_comp(idx_best);

% ---- FIGURE 1: θ-z degeneracy scatter plot ----
figure('Position', [80, 80, 1000, 700], 'Color', 'w', 'Visible', 'off');

% Color by morphology cost
scatter(theta_comp, zb_comp, 60, log10(cost_comp), 'filled', 'MarkerEdgeColor', 'k', 'LineWidth', 0.5);
hold on;

% Regression line
p = polyfit(theta_comp, zb_comp, 1);
theta_fit = linspace(min(theta_comp), max(theta_comp), 100);
zb_fit = polyval(p, theta_fit);
plot(theta_fit, zb_fit, 'r-', 'LineWidth', 2.5);

% Correlation
r_val = corr(theta_comp, zb_comp);

% Best model
plot(theta_best, zb_best, 'rp', 'MarkerSize', 18, 'MarkerFaceColor', 'r', 'LineWidth', 2);

cb = colorbar;
cb.Label.String = 'log_{10}(Morphology cost)';
cb.Label.FontSize = 12;
colormap(flipud(hot));

% Annotations
text(theta_best + 1.5, zb_best, sprintf('Best fit: \\theta=%.1f\\circ, z_b=%.1f km', theta_best, zb_best), ...
    'FontSize', 11, 'Color', 'r', 'FontWeight', 'bold');
text(15, 34.5, sprintf('r = %.3f\nz_b = %.2f \\times \\theta + %.1f\nn = %d compatible models', ...
    r_val, p(1), p(2), n_comp), ...
    'FontSize', 11, 'Color', 'b', 'FontWeight', 'bold', 'BackgroundColor', 'w', 'EdgeColor', 'b');

xlabel('Dip angle \theta (deg)', 'FontSize', 14);
ylabel('Fault bottom depth z_{bottom} (km)', 'FontSize', 14);
title({'Vedma Dorsa Site 1 — \theta-z Degeneracy in Morphology-Compatible Models', ...
    'R_g, FWHM, Y_{peak} constraints narrow to a band, not a point — a 4th constraint is needed'}, ...
    'FontSize', 13);
grid on;
xlim([5, 55]);
ylim([28, 36]);

fname = fullfile(fig_dir, 'T11_theta_z_degeneracy.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

% ---- FIGURE 2: Cost function contours on (θ, z) grid ----
figure('Position', [80, 80, 1100, 750], 'Color', 'w', 'Visible', 'off');

[TH, ZB] = meshgrid(theta_sweep, z_bottom_sweep);
TH = TH'; ZB = ZB';
cost_plot = cost_morph;
cost_plot(cost_plot > prctile(cost_plot(:), 95)) = NaN;

% Subplot 1: Morphology cost
subplot(2, 2, 1);
pcolor(theta_sweep, z_bottom_sweep, log10(cost_plot'));
shading interp;
hold on;
contour(theta_sweep, z_bottom_sweep, log10(cost_plot'), 10, 'k-', 'LineWidth', 0.5);
plot(theta_comp, zb_comp, 'g.', 'MarkerSize', 8);
plot(theta_best, zb_best, 'rp', 'MarkerSize', 15, 'MarkerFaceColor', 'r');
xlabel('\theta (deg)'); ylabel('z_{bottom} (km)');
title('log_{10}(Morphology Cost)');
colorbar; colormap(flipud(hot)); grid on;

% Subplot 2: R_g contours
subplot(2, 2, 2);
pcolor(theta_sweep, z_bottom_sweep, R_g_val');
shading interp;
hold on;
contour(theta_sweep, z_bottom_sweep, R_g_val', [1.5 1.7 1.811 1.9 2.1 2.3], 'k-', 'LineWidth', 0.5);
plot(theta_comp, zb_comp, 'g.', 'MarkerSize', 8);
xlabel('\theta (deg)'); ylabel('z_{bottom} (km)');
title(sprintf('R_g (obs=%.3f)', Rg_obs));
colorbar; grid on;

% Subplot 3: FWHM contours
subplot(2, 2, 3);
pcolor(theta_sweep, z_bottom_sweep, FWHM_val');
shading interp;
hold on;
contour(theta_sweep, z_bottom_sweep, FWHM_val', [18 19 20.71 22 24 26], 'k-', 'LineWidth', 0.5);
plot(theta_comp, zb_comp, 'g.', 'MarkerSize', 8);
xlabel('\theta (deg)'); ylabel('z_{bottom} (km)');
title(sprintf('FWHM (obs=%.1f km)', FWHM_obs));
colorbar; grid on;

% Subplot 4: Y_peak contours
subplot(2, 2, 4);
pcolor(theta_sweep, z_bottom_sweep, Y_peak_val');
shading interp;
hold on;
contour(theta_sweep, z_bottom_sweep, Y_peak_val', [4 5 5.85 7 9], 'k-', 'LineWidth', 0.5);
plot(theta_comp, zb_comp, 'g.', 'MarkerSize', 8);
xlabel('\theta (deg)'); ylabel('z_{bottom} (km)');
title(sprintf('Y_{peak} (obs=%+.1f km)', Yp_obs));
colorbar; grid on;

sgtitle({'Vedma Dorsa Site 1 — Elliptical Taper Model Diagnostic Grid', ...
    'Green dots: 63 morphology-compatible models | Red star: best fit'}, 'FontSize', 14);

fname = fullfile(fig_dir, 'T11_diagnostic_grid_summary.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

% ---- FIGURE 3: D validation comparison ----
figure('Position', [80, 80, 700, 600], 'Color', 'w', 'Visible', 'off');

bar_data = [D_lit, D_avg_best];
bh = bar(bar_data, 0.5, 'FaceColor', 'flat');
bh.CData(1, :) = [0.3 0.3 0.7];  % blue for D_lit (literature)
bh.CData(2, :) = [0.85 0.2 0.2];  % red for D_avg (this study)

hold on;
% Error bars (±1σ for this study from compatible models)
D_avg_std = std(D_avg_comp);
errorbar(2, D_avg_best, D_avg_std, 'k', 'LineWidth', 2);
% D_lit doesn't have formal uncertainty in Moruzzi

% Show value on bars
text(1, D_lit + 0.05, sprintf('D_{lit} = %.3f km\n(Moruzzi 2023)\nqualitative fit', D_lit), ...
    'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold', 'Color', [0.2 0.2 0.5]);
text(2, D_avg_best + 0.05, sprintf('D_{avg} = %.3f km\n(This study)\nindependent inversion', D_avg_best), ...
    'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold', 'Color', [0.6 0.1 0.1]);

% Ratio annotation
yline(D_lit, 'b--', 'LineWidth', 1.5);
text(1.5, D_lit + 0.15, sprintf('Ratio = %.2f (%.1f%% difference)', D_avg_best/D_lit, abs(100*(D_avg_best/D_lit-1))), ...
    'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', 'k', 'FontWeight', 'bold', ...
    'BackgroundColor', 'w', 'EdgeColor', 'k');

set(gca, 'XTickLabel', {'D_{lit} (Moruzzi 2023)', 'D_{avg} (This study)'});
ylabel('Slip (km)', 'FontSize', 14);
title({'Independent Validation of Fault Slip', ...
    'D_{avg} inferred from S (not assumed) independently confirms D_{lit}'}, 'FontSize', 13);
ylim([0, 2.0]);
grid on;

fname = fullfile(fig_dir, 'T11_D_validation.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

% ---- FIGURE 4: Complete work summary infographic ----
figure('Position', [50, 50, 1400, 800], 'Color', 'w', 'Visible', 'off');

% --- Top section: Workflow diagram ---
subplot(2, 3, 1:3);
axis off;
hold on;
text(0.02, 0.95, 'Vedma Dorsa Site 1 — Elastic Dislocation Modeling Workflow', ...
    'FontSize', 16, 'FontWeight', 'bold', 'Units', 'normalized');

% Box positions
boxes = {
    [0.02, 0.60, 0.14, 0.25], 'Data', 'Magellan DEM\n+ SAR';
    [0.19, 0.60, 0.14, 0.25], 'Profiles', '5 parallel\navg profiles';
    [0.36, 0.60, 0.14, 0.25], 'Morphometry', 'S, FWHM\nR_g, Y_{peak}';
    [0.53, 0.60, 0.14, 0.25], 'Okada Grid', '8455 models\nθ×z_{center}';
    [0.70, 0.60, 0.14, 0.25], 'Constraints', '63 compatible\nmodels';
    [0.87, 0.60, 0.12, 0.25], 'Result', 'θ=23.5°\nz_b=28.5 km';
};

for i = 1:size(boxes, 1)
    pos = boxes{i, 1};
    rectangle('Position', [pos(1), pos(2), pos(3), pos(4)], ...
        'FaceColor', [0.9 0.95 1], 'EdgeColor', 'b', 'LineWidth', 2, 'Curvature', 0.1);
    text(pos(1)+pos(3)/2, pos(2)+pos(4)-0.03, boxes{i, 2}, ...
        'FontSize', 10, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
    text(pos(1)+pos(3)/2, pos(2)+pos(4)/2-0.02, boxes{i, 3}, ...
        'FontSize', 8, 'HorizontalAlignment', 'center');

    % Arrows between boxes
    if i < size(boxes, 1)
        next_pos = boxes{i+1, 1};
        arrow_x = pos(1) + pos(3);
        arrow_y = pos(2) + pos(4)/2;
        arrow_end_x = next_pos(1);
        annotation('arrow', [arrow_x+0.005, arrow_end_x-0.005], [arrow_y, arrow_y], ...
            'Color', 'b', 'LineWidth', 1.5);
    end
end

% --- Bottom section: Key metrics ---
% Subplot 2: Best-fit parameters summary
subplot(2, 3, 4);
axis off;
hold on;
text(0.5, 0.95, 'Best-Fit Fault Parameters', 'FontSize', 13, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center');

params_text = {
    sprintf('Dip \\theta = 23.5\\circ');
    sprintf('Top depth z_{top} = 13.5 km');
    sprintf('Bottom depth z_{bottom} = 28.5 km');
    sprintf('Fault width (dip) = 37.7 km');
    '';
    sprintf('D_{max} = 1.784 km');
    sprintf('D_{avg} = 1.439 km');
    sprintf('D_{avg}/D_{lit} = 0.96');
};

for i = 1:length(params_text)
    text(0.1, 0.85 - i*0.08, params_text{i}, 'FontSize', 10, 'FontName', 'FixedWidth');
end

% Subplot 3: Fit quality
subplot(2, 3, 5);
axis off;
hold on;
text(0.5, 0.95, 'Fit Quality vs Observation', 'FontSize', 13, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center');

fit_text = {
    sprintf('R_g:   1.869 vs 1.811  (+3.2%%)');
    sprintf('FWHM:  21.2  vs 20.7    (+2.3%%)');
    sprintf('Y_{peak}: +5.5 vs +5.9    (-5.9%%)');
    sprintf('S:     18.78 vs 18.78   (match)');
    sprintf('RMS:   0.208 km (208 m)');
};

for i = 1:length(fit_text)
    text(0.1, 0.85 - i*0.10, fit_text{i}, 'FontSize', 10, 'FontName', 'FixedWidth');
end

% Subplot 4: Key numbers
subplot(2, 3, 6);
axis off;
hold on;
text(0.5, 0.95, 'Study Statistics', 'FontSize', 13, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center');

stats_text = {
    sprintf('8455 forward models');
    sprintf('63 morphology-compatible');
    sprintf('3 diagnostic constraints');
    sprintf('5-patch elliptical taper');
    sprintf('Taper: D(s)=D_{max}\\surd(1-(2s/W-1)^2)');
    sprintf('');
    sprintf('RMS improvement: 75.5%% (T04)');
    sprintf('D independently validated');
};

for i = 1:length(stats_text)
    text(0.1, 0.85 - i*0.10, stats_text{i}, 'FontSize', 10, 'FontName', 'FixedWidth');
end

sgtitle('Vedma Dorsa Site 1 — Complete T10 Elliptical Taper Modeling Summary', ...
    'FontSize', 16, 'FontWeight', 'bold');

fname = fullfile(fig_dir, 'T11_workflow_summary.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

fprintf('\nAll PPT supplementary figures generated.\n');
quit;
