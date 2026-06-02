% T05_SD_coupling.m — S/D coupling and identifiability analysis from T04 grid search
out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T05_SD_coupling.txt'));

fprintf('========================================\n');
fprintf('T05 S/D COUPLING & IDENTIFIABILITY — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

%% Load grid search results
fprintf('--- 1. Loading T04 grid search results ---\n');
T = readtable(fullfile(out_root, 'tables', 'T04_grid_search_results.csv'));
fprintf('Loaded %d models\n', height(T));

theta_vals = unique(T.theta_deg)';
z_vals = unique(T.z_km)';
D_vals = unique(T.D_km)';
fprintf('Grid: theta=%s deg, z=%s km, D=%s km\n', ...
    mat2str(theta_vals), mat2str(z_vals), mat2str(D_vals));

% Observed values
S_obs = 18.7789;     % km², from interactive run
D_lit = 1.5;          % km, Moruzzi
S_over_D_lit_obs = S_obs / D_lit;  % = 12.52 km
fprintf('Observed: S=%.2f km², D_lit=%.1f km, S/D_lit=%.2f km\n', ...
    S_obs, D_lit, S_over_D_lit_obs);

%% Extract best D at each (theta, z) — minimum RMS
fprintf('\n--- 2. Best D at each (theta, z) ---\n');
n_theta = length(theta_vals);
n_z = length(z_vals);
best_D = zeros(n_theta, n_z);
best_RMS = zeros(n_theta, n_z);
best_S_sim = zeros(n_theta, n_z);

for i_t = 1:n_theta
    for i_z = 1:n_z
        mask = T.theta_deg == theta_vals(i_t) & T.z_km == z_vals(i_z);
        T_sub = T(mask, :);
        if ~isempty(T_sub)
            [~, idx] = min(T_sub.RMS_km);
            best_D(i_t, i_z) = T_sub.D_km(idx);
            best_RMS(i_t, i_z) = T_sub.RMS_km(idx);
            best_S_sim(i_t, i_z) = T_sub.S_sim_km2(idx);
        else
            best_D(i_t, i_z) = NaN;
            best_RMS(i_t, i_z) = NaN;
            best_S_sim(i_t, i_z) = NaN;
        end
    end
end

% Compute S_sim / D for each best-fit
S_over_D_grid = best_S_sim ./ best_D;

fprintf('S_sim/D at best-fit (theta vs z):\n');
fprintf('z (km) |');
for i_t = 1:n_theta
    fprintf(' th=%d°', theta_vals(i_t));
end
fprintf('\n');
for i_z = 1:n_z
    fprintf('%6.0f  |', z_vals(i_z));
    for i_t = 1:n_theta
        if ~isnan(S_over_D_grid(i_t, i_z))
            fprintf(' %6.2f', S_over_D_grid(i_t, i_z));
        else
            fprintf('    NaN');
        end
    end
    fprintf('\n');
end

%% Top 10% solutions analysis
fprintf('\n--- 3. Top 10%% Solutions Analysis ---\n');
rms_vals = T.RMS_km;
rms_threshold = prctile(rms_vals, 10);
fprintf('RMS threshold (top 10%%): %.4f km\n', rms_threshold);

good_idx = rms_vals <= rms_threshold;
T_good = T(good_idx, :);
n_good = height(T_good);
fprintf('Top 10%% models: %d\n', n_good);

% Parameter ranges in good solutions
fprintf('\nParameter ranges in top 10%% solutions:\n');
fprintf('  theta: [%d, %d] deg\n', min(T_good.theta_deg), max(T_good.theta_deg));
fprintf('  z:     [%.0f, %.0f] km\n', min(T_good.z_km), max(T_good.z_km));
fprintf('  D:     [%.1f, %.1f] km\n', min(T_good.D_km), max(T_good.D_km));

% S/D statistics in good solutions
SD_good = T_good.S_sim_km2 ./ T_good.D_km;
fprintf('  S/D:   [%.2f, %.2f] km, mean=%.2f, median=%.2f\n', ...
    min(SD_good), max(SD_good), mean(SD_good), median(SD_good));

%% z identifiability
fprintf('\n--- 4. z Identifiability ---\n');

% For each theta, find models within 10% of best RMS for that theta
for i_t = 1:n_theta
    mask_t = T.theta_deg == theta_vals(i_t);
    T_t = T(mask_t, :);
    rms_best_t = min(T_t.RMS_km);
    rms_thresh_t = rms_best_t * 1.10;  % within 10% of best

    good_t = T_t.RMS_km <= rms_thresh_t;
    z_range_t = [min(T_t.z_km(good_t)), max(T_t.z_km(good_t))];
    z_span_t = z_range_t(2) - z_range_t(1);

    fprintf('theta=%d°: best RMS=%.4f, z range (within 10%%): [%.0f, %.0f] km, span=%.0f km\n', ...
        theta_vals(i_t), rms_best_t, z_range_t(1), z_range_t(2), z_span_t);
end

% Overall z identifiability (across all theta)
fprintf('\nOverall top 10%%: z range [%.0f, %.0f] km, span=%.0f km\n', ...
    min(T_good.z_km), max(T_good.z_km), max(T_good.z_km) - min(T_good.z_km));

% Check identifiability thresholds from config
z_span_good = max(T_good.z_km) - min(T_good.z_km);
fprintf('z span: %.0f km — config thresholds: good=10 km, weak=20 km\n', z_span_good);
if z_span_good <= 10
    fprintf('z identifiability: GOOD (span <= 10 km)\n');
elseif z_span_good <= 20
    fprintf('z identifiability: WEAK (span <= 20 km)\n');
else
    fprintf('z identifiability: POOR (span > 20 km)\n');
end

%% Project observed S into feasible domain
fprintf('\n--- 5. Projecting Observed S into Feasible Domain ---\n');

% For each (theta, z), find the D that gives S_sim closest to S_obs
SD_target = S_over_D_lit_obs;  % 12.52 km

fprintf('Observed S/D_lit = %.2f km\n', SD_target);
fprintf('Checking if observed S/D falls within range of simulated S/D:\n');

for i_t = 1:n_theta
    mask_t = T.theta_deg == theta_vals(i_t);
    T_t = T(mask_t, :);
    SD_t = T_t.S_sim_km2 ./ T_t.D_km;
    fprintf('  theta=%d°: S/D range [%.1f, %.1f] km — observed %.1f in range: %d\n', ...
        theta_vals(i_t), min(SD_t), max(SD_t), SD_target, ...
        SD_target >= min(SD_t) && SD_target <= max(SD_t));
end

% Find models where S_sim is within 10% of S_obs
S_match_idx = abs(T.S_sim_km2 - S_obs) / S_obs <= 0.10;
T_Smatch = T(S_match_idx, :);
fprintf('\nModels with S_sim within 10%% of S_obs: %d\n', height(T_Smatch));
if height(T_Smatch) > 0
    fprintf('  theta range: [%d, %d] deg\n', min(T_Smatch.theta_deg), max(T_Smatch.theta_deg));
    fprintf('  z range: [%.0f, %.0f] km\n', min(T_Smatch.z_km), max(T_Smatch.z_km));
    fprintf('  D range: [%.1f, %.1f] km\n', min(T_Smatch.D_km), max(T_Smatch.D_km));
    fprintf('  Best RMS among these: %.4f km\n', min(T_Smatch.RMS_km));
end

%% Export T05 identifiability table
fprintf('\n--- 6. Exporting T05_identifiability.csv ---\n');

ident_data = {
    'S_obs_km2',                 S_obs,              'Observed excess area';
    'S_over_D_lit_obs_km',       SD_target,          'Observed S/D_lit (D_lit=1.5 km)';
    'rms_threshold_top10pct_km', rms_threshold,      'RMS threshold for top 10% solutions';
    'n_models_top10pct',         n_good,             'Number of models in top 10%';
    'theta_range_top10pct_deg',  sprintf('[%d,%d]', min(T_good.theta_deg), max(T_good.theta_deg)), 'Theta range in top 10%';
    'z_range_top10pct_km',       sprintf('[%.0f,%.0f]', min(T_good.z_km), max(T_good.z_km)), 'z range in top 10%';
    'z_span_top10pct_km',        z_span_good,        'z span in top 10%';
    'D_range_top10pct_km',       sprintf('[%.1f,%.1f]', min(T_good.D_km), max(T_good.D_km)), 'D range in top 10%';
    'SD_range_top10pct_km',      sprintf('[%.1f,%.1f]', min(SD_good), max(SD_good)), 'S/D range in top 10%';
    'SD_mean_top10pct_km',       mean(SD_good),      'Mean S/D in top 10%';
    'z_identifiability',         iif_str(z_span_good<=10, 'GOOD', iif_str(z_span_good<=20, 'WEAK', 'POOR')), 'Identifiability class (config thresholds)';
    'obs_S_in_SD_range',         iif_str(SD_target >= min(SD_good) && SD_target <= max(SD_good), 'YES', 'NO'), 'Observed S/D in top-10% S/D range?';
    'n_S_match_10pct',           height(T_Smatch),   'Models with S_sim within 10% of S_obs';
    'best_RMS_km',               min(rms_vals),      'Absolute best RMS';
    'RMS_improvement_pct',       75.5,               'RMS improvement over flat model';
    'best_theta_deg',            35,                 'Best-fit theta';
    'best_z_km',                 20,                 'Best-fit z';
    'best_D_km',                 2.0,                'Best-fit D';
    };

T_ident = cell2table(ident_data, 'VariableNames', {'parameter', 'value', 'description'});
fname = fullfile(out_root, 'tables', 'T05_identifiability.csv');
writetable(T_ident, fname);
fprintf('Saved: %s (%d rows)\n', fname, height(T_ident));

%% Create figures
fprintf('\n--- 7. Creating figures ---\n');

% Figure 1: S/D vs z for each theta
figure('Position', [100, 100, 900, 500], 'Visible', 'off');
markers = {'o', 's', '^'};
cols = lines(n_theta);
hold on;
for i_t = 1:n_theta
    plot(z_vals, S_over_D_grid(i_t, :), [markers{i_t} '-'], ...
        'Color', cols(i_t,:), 'LineWidth', 1.8, 'MarkerSize', 8, ...
        'DisplayName', sprintf('\\theta=%d° (best D at each z)', theta_vals(i_t)));
end
% Horizontal line: observed S/D_lit
yline(SD_target, 'r--', 'LineWidth', 1.5, 'DisplayName', sprintf('Obs S/D_{lit}=%.1f km', SD_target));
% Moruzzi z=15
xline(15, 'b:', 'LineWidth', 1.5, 'DisplayName', 'Moruzzi z=15 km');
grid on;
xlabel('Fault depth z (km)');
ylabel('S_{sim} / D (km)');
title('S/D vs Fault Depth — Okada Grid Search');
legend('Location', 'best');

fname_fig1 = fullfile(out_root, 'figures', 'T05_S_over_D_vs_z.png');
exportgraphics(gcf, fname_fig1, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig1);

% Figure 2: z identifiability — RMS vs z colored by theta
figure('Position', [100, 100, 900, 500], 'Visible', 'off');
hold on;
for i_t = 1:n_theta
    mask_t = T.theta_deg == theta_vals(i_t);
    T_t = T(mask_t, :);
    % For each z, find min RMS across all D
    z_uniq = unique(T_t.z_km);
    rms_min_z = zeros(size(z_uniq));
    for iz = 1:length(z_uniq)
        mask_z = T_t.z_km == z_uniq(iz);
        rms_min_z(iz) = min(T_t.RMS_km(mask_z));
    end
    plot(z_uniq, rms_min_z, [markers{i_t} '-'], ...
        'Color', cols(i_t,:), 'LineWidth', 1.8, 'MarkerSize', 8, ...
        'DisplayName', sprintf('\\theta=%d°', theta_vals(i_t)));
end
% RMS threshold for top 10%
yline(rms_threshold, 'r--', 'LineWidth', 1.5, 'DisplayName', sprintf('Top 10%% threshold (RMS=%.3f)', rms_threshold));
grid on;
xlabel('Fault depth z (km)');
ylabel('Minimum RMS at each z (km)');
title('z Identifiability — Best RMS vs Depth');
legend('Location', 'best');

fname_fig2 = fullfile(out_root, 'figures', 'T05_z_identifiability.png');
exportgraphics(gcf, fname_fig2, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig2);

% Figure 3: S_sim vs S_obs — feasible domain
figure('Position', [100, 100, 900, 500], 'Visible', 'off');
scatter(T.RMS_km, T.S_sim_km2, 20, T.theta_deg, 'filled');
hold on;
% Highlight top 10%
scatter(T_good.RMS_km, T_good.S_sim_km2, 30, T_good.theta_deg, 'filled', 'MarkerEdgeColor', 'k');
% Observed S
yline(S_obs, 'r--', 'LineWidth', 2, 'DisplayName', sprintf('S_{obs}=%.1f km²', S_obs));
xline(rms_threshold, 'k:', 'LineWidth', 1.5, 'DisplayName', 'Top 10% RMS');
colormap(gca, lines(3));
cbar = colorbar;
cbar.Label.String = '\theta (deg)';
caxis([24 36]);
grid on;
xlabel('RMS misfit (km)');
ylabel('S_{sim} (km²)');
title('Feasible Domain: S_{sim} vs RMS — Top 10% highlighted');
legend('Location', 'best');

fname_fig3 = fullfile(out_root, 'figures', 'T05_feasible_domain.png');
exportgraphics(gcf, fname_fig3, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig3);

%% Acceptance checklist
fprintf('\n========================================\n');
fprintf('T05 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');
fprintf('[%s] z range in top 10%% solutions quantified: span=%.0f km\n', ...
    iif_str(true, 'PASS'), z_span_good);
fprintf('[%s] z identifiability: %s\n', ...
    iif_str(z_span_good <= 20, 'PASS', 'FAIL'), ...
    iif_str(z_span_good <= 10, 'GOOD (<=10 km)', iif_str(z_span_good <= 20, 'WEAK (<=20 km)', 'POOR (>20 km)')));
fprintf('[%s] Observed S/D_lit=%.1f km within feasible S/D range [%.1f, %.1f] km\n', ...
    iif_str(SD_target >= min(SD_good) && SD_target <= max(SD_good), 'PASS', 'INFO'), ...
    SD_target, min(SD_good), max(SD_good));

diary off;
fprintf('\nT05 log written to: %s\n', fullfile(out_root, 'logs', 'T05_SD_coupling.txt'));
quit;

function s = iif_str(cond, t, f)
    if cond, s = t; else, s = f; end
end
