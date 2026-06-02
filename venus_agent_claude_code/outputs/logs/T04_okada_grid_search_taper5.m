% T04_okada_grid_search_taper5.m — 5-PATCH TAPER Okada grid search for Vedma Site 1
% v2: Exact Coulomb geometry + z defined as depth to fault BOTTOM (Moruzzi 2023 convention).
%
% Two critical fixes vs v1:
%   1. z = depth to fault BOTTOM (paper definition), NOT fault top.
%      Paper: "We define depth of faulting as the depth from the surface
%             to the bottom of the fault."
%   2. L_half + V_extent = EXACT Coulomb .inp values (3D finite fault),
%      NOT scaled from L_max=100 km (2D approximation).
%      Rationale: paper fits ridge PEAK only, not full profile width;
%      3D finite fault produces narrower uplift than 2D, allowing
%      shallower dip (25°) to match observed peak shape.
%
% Geometry from Site1_Vedma_Moruzzi2023.inp (5 nested patches, taper 10x5 km):
%   L_half:   [2.24, 4.48, 6.72, 8.96, 11.20] km
%   V_extent: [13.94,12.88,11.84,10.78, 9.72] km
%   All 5 patches share same center depth z_center.

out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T04_grid_search_taper5.txt'));

fprintf('========================================\n');
fprintf('T04 OKADA GRID SEARCH — 5-PATCH TAPER v2 (Coulomb-exact) — %s\n', ...
    datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

%% Add paths
addpath('C:\venus\full_map');
addpath('C:\venus\coulomb3402\okada_source_conversion');

%% Load observed profile
fprintf('--- 1. Loading observed profile ---\n');
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
fprintf('Observed profile: %d pts, x=[%.1f, %.1f] km, max_relief=%.4f km\n', ...
    length(x_obs), x_obs(1), x_obs(end), max(Uz_obs));

%% Elastic parameters
E = 80e9;
nu = 0.25;
alpha = 1 / (2 * (1 - nu));
fprintf('Elastic: E=%.0f GPa, nu=%.2f, alpha=%.4f\n', E/1e9, nu, alpha);

%% Grid search parameters
theta_vals = [20, 25, 30, 35];                    % dip, degrees
z_bottom_vals = [10, 12, 15, 18, 20, 25, 30, 35, 40, 45];  % depth to fault BOTTOM, km (paper convention)
D_vals = [0.6, 0.8, 1.0, 1.2, 1.4, 1.5, 1.6, 1.8, 2.0, 2.5, 3.0];  % slip, km

n_theta = length(theta_vals);
n_z = length(z_bottom_vals);
n_D = length(D_vals);
n_total = n_theta * n_z * n_D;

fprintf('\nGrid: theta=%s deg\n', mat2str(theta_vals));
fprintf('      z_bottom=%s km (paper convention: depth to fault BOTTOM)\n', mat2str(z_bottom_vals));
fprintf('      D=%s km\n', mat2str(D_vals));
fprintf('      Total: %d x %d x %d = %d models (x5 patches each)\n', ...
    n_theta, n_z, n_D, n_total);

%% 5-patch taper geometry — EXACT values from Coulomb .inp
% Site1_Vedma_Moruzzi2023.inp:
%   Patch | L_half(km) | top(km) | bot(km) | V_extent(km) | z_center(km)
%     1   |   2.2401   | 0.5283  | 14.4717 |    13.9434   |   7.5000
%     2   |   4.4801   | 1.0565  | 13.9435 |    12.8870   |   7.5000
%     3   |   6.7202   | 1.5848  | 13.4152 |    11.8304   |   7.5000
%     4   |   8.9602   | 2.1131  | 12.8869 |    10.7738   |   7.5000
%     5   |  11.2003   | 2.6414  | 12.3586 |     9.7172   |   7.5000
% Key: all 5 patches share same center depth (~7.5 km).
% z_bottom (paper) = deepest bottom = patch 1 bottom = 14.47 km.
% z_center = z_bottom - V_extent(1)/2 = z_bottom - 6.9717 km.

L_half = [2.2401, 4.4801, 6.7202, 8.9602, 11.2003];     % km, exact from .inp
V_extent = [13.9434, 12.8870, 11.8304, 10.7738, 9.7172]; % km, exact from .inp

fprintf('\nTaper geometry (EXACT Coulomb .inp values, 3D finite fault):\n');
fprintf('  Patch | L_half (km) | V_extent (km) | L/W_ratio\n');
for ip = 1:5
    fprintf('    %d   |    %6.2f   |     %6.2f    |  %5.2f\n', ...
        ip, L_half(ip), V_extent(ip), L_half(ip)/V_extent(ip));
end
fprintf('  Fault aspect ratio (L_5 / W_1) = %.2f (3D, NOT 2D)\n', ...
    L_half(5) / V_extent(1));
fprintf('  Slip per patch = D/5 (total slip at center = D)\n');
fprintf('  z_center = z_bottom - %.4f km (all patches share same center)\n', V_extent(1)/2);

%% Set up observation points along profile
L0 = x_obs(end) - x_obs(1);
n_pts = min(length(x_obs), 250);
idx_sample = round(linspace(1, length(x_obs), n_pts));
x_sample = x_obs(idx_sample);
Uz_sample = Uz_obs(idx_sample);

X_okada = zeros(n_pts, 1);
Y_okada = x_sample - L0/2;
Z_okada = zeros(n_pts, 1);

%% Grid search
fprintf('\n--- 2. Grid Search (5-patch taper, Coulomb-exact 3D geometry) ---\n');
fprintf('Running %d models x 5 patches = %d Okada calls...\n', n_total, n_total*5);

RMS_grid = zeros(n_theta, n_z, n_D);
S_sim_grid = zeros(n_theta, n_z, n_D);
Uz_best = zeros(n_pts, 1);
best_rms = inf;
best_params = struct();

tic;
count = 0;
for i_t = 1:n_theta
    theta = theta_vals(i_t);
    dip_rad = theta * pi / 180;
    sin_dip = sin(dip_rad);

    for i_z = 1:n_z
        z_bottom = z_bottom_vals(i_z);
        z_center = z_bottom - V_extent(1)/2;  % shared center, paper convention

        % Pre-compute patch geometry (same for all D at this theta, z_bottom)
        W_down = V_extent / sin_dip;  % [1x5] down-dip widths
        AW = W_down / 2;              % [1x5] half-widths (symmetric)

        % Equivalent z_top for reporting
        z_top_equiv = z_bottom - V_extent(1);  % top of innermost patch

        for i_D = 1:n_D
            D_slip = D_vals(i_D);
            D_per_patch = D_slip / 5;

            count = count + 1;

            % Sum UZ from 5 nested patches
            Uz_total = zeros(n_pts, 1);
            ok = true;
            for ip = 1:5
                try
                    [~, ~, UZ, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~] = Okada_DC3D(...
                        alpha, X_okada, Y_okada, Z_okada, ...
                        z_center, theta, ...
                        L_half(ip), L_half(ip), AW(ip), AW(ip), ...
                        0, D_per_patch, 0);
                    Uz_total = Uz_total + UZ;
                catch ME
                    ok = false;
                    break;
                end
            end

            if ok
                Uz_pred = Uz_total;
                rms_val = sqrt(mean((Uz_pred - Uz_sample).^2));
                S_sim = trapz(x_sample, max(Uz_pred, 0));

                RMS_grid(i_t, i_z, i_D) = rms_val;
                S_sim_grid(i_t, i_z, i_D) = S_sim;

                if rms_val < best_rms
                    best_rms = rms_val;
                    best_params.theta = theta;
                    best_params.z_bottom = z_bottom;
                    best_params.z_center = z_center;
                    best_params.z_top_equiv = z_top_equiv;
                    best_params.D = D_slip;
                    best_params.rms = rms_val;
                    best_params.S_sim = S_sim;
                    Uz_best = Uz_pred;
                end
            else
                RMS_grid(i_t, i_z, i_D) = NaN;
                S_sim_grid(i_t, i_z, i_D) = NaN;
            end

            if mod(count, 30) == 0
                elapsed = toc;
                fprintf('  %d/%d (%.1f%%) — elapsed %.0fs, best RMS=%.4f km\n', ...
                    count, n_total, 100*count/n_total, elapsed, best_rms);
            end
        end
    end
end

elapsed_total = toc;
fprintf('Grid search complete in %.1f seconds (%.1f min).\n', ...
    elapsed_total, elapsed_total/60);

%% Results summary
fprintf('\n========================================\n');
fprintf('--- 3. Best-Fit Results (Coulomb-exact 3D) ---\n');
fprintf('========================================\n');
fprintf('Best-fit (min RMS):\n');
fprintf('  theta      = %d°\n', best_params.theta);
fprintf('  z_bottom   = %.0f km  (paper convention: depth to fault BOTTOM)\n', best_params.z_bottom);
fprintf('  z_center   = %.1f km  (shared center of all 5 patches)\n', best_params.z_center);
fprintf('  z_top_eqv  = %.1f km  (top of innermost patch)\n', best_params.z_top_equiv);
fprintf('  D          = %.1f km\n', best_params.D);
fprintf('  RMS        = %.4f km\n', best_params.rms);
fprintf('  S_sim      = %.2f km²\n', best_params.S_sim);
fprintf('Observed: S_obs=%.2f km², max_relief=%.3f km\n', ...
    max(S.S_mean), max(Uz_obs));

%% S-Matching
fprintf('\n--- 4. S-Matching Results ---\n');
S_target = max(S.S_mean);
best_S_diff = inf;
best_S_params = struct();
for i_t = 1:n_theta
    for i_z = 1:n_z
        for i_D = 1:n_D
            if ~isnan(S_sim_grid(i_t, i_z, i_D))
                diff_S = abs(S_sim_grid(i_t, i_z, i_D) - S_target);
                if diff_S < best_S_diff
                    best_S_diff = diff_S;
                    best_S_params.theta = theta_vals(i_t);
                    best_S_params.z_bottom = z_bottom_vals(i_z);
                    best_S_params.D = D_vals(i_D);
                    best_S_params.S_sim = S_sim_grid(i_t, i_z, i_D);
                    best_S_params.rms = RMS_grid(i_t, i_z, i_D);
                end
            end
        end
    end
end
fprintf('Best S-match: theta=%d°, z_bottom=%.0f km, D=%.1f km, S_sim=%.2f km² (target=%.2f), RMS=%.4f\n', ...
    best_S_params.theta, best_S_params.z_bottom, best_S_params.D, ...
    best_S_params.S_sim, S_target, best_S_params.rms);

%% Moruzzi preferred model check
fprintf('\n--- 5. Moruzzi Preferred Model Check ---\n');
% Paper preferred: theta=25°, z_bottom=15 km, D=1.5 km
i_t_m = find(theta_vals == 25);
i_z_m = find(z_bottom_vals == 15);
i_D_m = find(D_vals == 1.5);
if ~isempty(i_t_m) && ~isempty(i_z_m) && ~isempty(i_D_m)
    rms_moruzzi = RMS_grid(i_t_m, i_z_m, i_D_m);
    s_moruzzi = S_sim_grid(i_t_m, i_z_m, i_D_m);
    fprintf('Moruzzi preferred (theta=25°, z_bottom=15 km, D=1.5 km):\n');
    fprintf('  RMS = %.4f km, S_sim = %.2f km²\n', rms_moruzzi, s_moruzzi);
    fprintf('  RMS improvement = %.1f%%\n', ...
        (sqrt(mean(Uz_sample.^2)) - rms_moruzzi) / sqrt(mean(Uz_sample.^2)) * 100);
else
    fprintf('(Moruzzi preferred not in grid — check z_bottom_vals)\n');
end

%% Export results table
fprintf('\n--- 6. Exporting results ---\n');
results_table = table();
for i_t = 1:n_theta
    for i_z = 1:n_z
        for i_D = 1:n_D
            rms_val = RMS_grid(i_t, i_z, i_D);
            s_val = S_sim_grid(i_t, i_z, i_D);
            if ~isnan(rms_val)
                z_b = z_bottom_vals(i_z);
                z_c = z_b - V_extent(1)/2;
                z_t_eq = z_b - V_extent(1);
                results_table = [results_table; ...
                    table(theta_vals(i_t), z_b, z_c, z_t_eq, D_vals(i_D), rms_val, s_val, ...
                    'VariableNames', ...
                    {'theta_deg','z_bottom_km','z_center_km','z_top_equiv_km','D_km','RMS_km','S_sim_km2'})];
            end
        end
    end
end

fname_csv = fullfile(out_root, 'tables', 'T04_grid_search_results_taper5.csv');
writetable(results_table, fname_csv);
fprintf('Saved: %s (%d rows)\n', fname_csv, height(results_table));

%% Quick stats
rms_vals = RMS_grid(~isnan(RMS_grid));
fprintf('\nRMS statistics: min=%.4f, median=%.4f, max=%.4f km\n', ...
    min(rms_vals), median(rms_vals), max(rms_vals));

rms_flat = sqrt(mean(Uz_sample.^2));
fprintf('RMS of flat (zero) model: %.4f km\n', rms_flat);
rms_improvement = (rms_flat - best_rms) / rms_flat * 100;
fprintf('RMS improvement over flat: %.1f%%\n', rms_improvement);

% Top 10%
rms_threshold = prctile(rms_vals, 10);
fprintf('RMS threshold for top 10%%: %.4f km\n', rms_threshold);
good_models = results_table.RMS_km <= rms_threshold;
fprintf('Top 10%% models (%d): theta in [%d,%d], z_bottom in [%.0f,%.0f], D in [%.1f,%.1f]\n', ...
    sum(good_models), ...
    min(results_table.theta_deg(good_models)), max(results_table.theta_deg(good_models)), ...
    min(results_table.z_bottom_km(good_models)), max(results_table.z_bottom_km(good_models)), ...
    min(results_table.D_km(good_models)), max(results_table.D_km(good_models)));

%% Compare with v1 (L=100 km, z=top) baseline
fprintf('\n--- 7. Comparison with v1 (2D-approx) baseline ---\n');
fname_v1 = fullfile(out_root, 'tables', 'T04_grid_search_results_taper5.csv');
% Back up v1 first
fname_v1_bak = strrep(fname_v1, '.csv', '_v1_2D.csv');
if exist(fname_v1_bak, 'file')
    % v1 already backed up, compare
    T_v1 = readtable(fname_v1_bak);
    if ismember('theta_deg', T_v1.Properties.VariableNames)
        rms_v1_best = min(T_v1.RMS_km);
        fprintf('V1 (2D, z=top) best RMS: %.4f km\n', rms_v1_best);
        fprintf('V2 (3D, z=bottom) best RMS: %.4f km\n', best_params.rms);
        fprintf('RMS delta (v2 - v1): %+.4f km\n', best_params.rms - rms_v1_best);
        rms_pct = (rms_v1_best - best_params.rms) / rms_v1_best * 100;
        if rms_pct > 0
            fprintf('V2 improves RMS by %.1f%% over v1\n', rms_pct);
        else
            fprintf('V2 RMS is %.1f%% worse than v1\n', -rms_pct);
        end
        % Compare theta
        [~, idx_v1] = min(T_v1.RMS_km);
        fprintf('V1 best theta: %d°  →  V2 best theta: %d°\n', ...
            T_v1.theta_deg(idx_v1), best_params.theta);
    end
else
    fprintf('(V1 baseline not found at %s)\n', fname_v1_bak);
end

%% Compare with original single-fault
fname_single = fullfile(out_root, 'tables', 'T04_grid_search_results.csv');
if exist(fname_single, 'file')
    T_s = readtable(fname_single);
    rms_single = min(T_s.RMS_km);
    [~, idx_s] = min(T_s.RMS_km);
    fprintf('\nSingle-fault best: theta=%d°, RMS=%.4f km\n', ...
        T_s.theta_deg(idx_s), rms_single);
    fprintf('Taper-5 v2   best: theta=%d°, RMS=%.4f km\n', ...
        best_params.theta, best_params.rms);
    fprintf('Theta shift: %d° → %d° (delta = %d°, target = 25°)\n', ...
        T_s.theta_deg(idx_s), best_params.theta, best_params.theta - T_s.theta_deg(idx_s));
end

%% Theta vs Moruzzi
fprintf('\n--- 8. Theta comparison ---\n');
fprintf('Moruzzi (2023) preferred theta = 25°\n');
fprintf('V2 (3D Coulomb-exact) best theta = %d°\n', best_params.theta);
fprintf('Original single-fault best theta = 35°\n');
theta_shift_total = 35 - best_params.theta;
theta_diff_moruzzi = abs(best_params.theta - 25);
fprintf('Total theta shift from single-fault: -%d°\n', theta_shift_total);
if theta_diff_moruzzi == 0
    fprintf('[MATCH] theta = Moruzzi preferred 25° — exact match!\n');
elseif theta_diff_moruzzi <= 5
    fprintf('[PASS] theta within 5° of Moruzzi (diff=%d°)\n', theta_diff_moruzzi);
else
    fprintf('[PARTIAL] theta differs by %d° from Moruzzi 25°\n', theta_diff_moruzzi);
end

%% Figures
fprintf('\n--- 9. Creating figures ---\n');

% Figure 1: Observed vs best-fit
figure('Position', [100, 100, 900, 450], 'Visible', 'off');
plot(x_sample, Uz_sample, 'k-', 'LineWidth', 2, 'DisplayName', 'Observed relief');
hold on;
plot(x_sample, Uz_best, 'r-', 'LineWidth', 2, 'DisplayName', ...
    sprintf('Taper-5 v2: \\theta=%d°, z_{bot}=%.0f, D=%.1f, RMS=%.3f', ...
    best_params.theta, best_params.z_bottom, best_params.D, best_params.rms));
plot(x_sample, zeros(size(x_sample)), 'k:', 'DisplayName', 'Flat (null)');
grid on;
xlabel('Distance along profile (km)');
ylabel('Vertical displacement (km)');
title(sprintf('5-Patch Taper (Coulomb-exact 3D) — RMS=%.4f km, S_{sim}=%.2f km²', ...
    best_params.rms, best_params.S_sim));
legend('Location', 'best');
fname_fig1 = fullfile(out_root, 'figures', 'T04_obs_vs_best_fit_taper5.png');
exportgraphics(gcf, fname_fig1, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig1);

% Figure 2: RMS contours
n_cols = min(n_theta, 4);
figure('Position', [100, 100, 350*n_cols, 400], 'Visible', 'off');
[D_grid, Z_grid] = meshgrid(D_vals, z_bottom_vals);
for i_t = 1:n_theta
    subplot(1, n_cols, i_t);
    rms_slice = squeeze(RMS_grid(i_t, :, :));
    contourf(D_grid, Z_grid, rms_slice, 20);
    colorbar;
    colormap(gca, flipud(hot));
    hold on;
    [~, idx_min] = min(rms_slice(:));
    [iz_min, iD_min] = ind2sub(size(rms_slice), idx_min);
    plot(D_vals(iD_min), z_bottom_vals(iz_min), 'go', 'MarkerSize', 10, 'LineWidth', 2);
    plot(1.5, 15, 'b*', 'MarkerSize', 12, 'LineWidth', 1.5);
    xlabel('Slip D (km)');
    ylabel('z_{bottom} (km)');
    title(sprintf('\\theta = %d°', theta_vals(i_t)));
end
sgtitle('RMS Misfit (Coulomb-exact 3D): D vs z_{bottom} (green=best, blue=Moruzzi)', 'FontSize', 13);
fname_fig2 = fullfile(out_root, 'figures', 'T04_rms_contour_D_vs_z_taper5.png');
exportgraphics(gcf, fname_fig2, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig2);

% Figure 3: Profile overlay — v2 vs single-fault
figure('Position', [100, 100, 900, 450], 'Visible', 'off');
plot(x_sample, Uz_sample, 'k-', 'LineWidth', 2, 'DisplayName', 'Observed');
hold on;
plot(x_sample, Uz_best, 'r-', 'LineWidth', 2, 'DisplayName', ...
    sprintf('Taper-5 v2: \\theta=%d°, z_{bot}=%.0f, D=%.1f, RMS=%.3f', ...
    best_params.theta, best_params.z_bottom, best_params.D, best_params.rms));
% Load single-fault Uz_best if available
fname_sf_uz = fullfile(out_root, 'profiles', 'site1_T04_single_fault_best.mat');
if exist(fname_sf_uz, 'file')
    S_sf = load(fname_sf_uz);
    plot(x_sample, S_sf.Uz_best, 'b--', 'LineWidth', 1.5, 'DisplayName', ...
        sprintf('Single-fault: \\theta=%d°, RMS=%.3f', S_sf.best_params.theta, S_sf.best_params.rms));
elseif exist(fname_single, 'file')
    T_s = readtable(fname_single);
    [~, idx_best_s] = min(T_s.RMS_km);
    fprintf('(Single-fault best: theta=%d°, z=%.0f km, D=%.1f km, RMS=%.4f)\n', ...
        T_s.theta_deg(idx_best_s), T_s.z_km(idx_best_s), T_s.D_km(idx_best_s), T_s.RMS_km(idx_best_s));
end
grid on;
xlabel('Distance along profile (km)');
ylabel('Vertical displacement (km)');
title('Profile: Taper-5 v2 (3D) vs Observation');
legend('Location', 'best');
fname_fig3 = fullfile(out_root, 'figures', 'T04_taper5_v2_vs_obs.png');
exportgraphics(gcf, fname_fig3, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig3);

%% Save best-fit UZ for later overlay
save(fullfile(out_root, 'profiles', 'site1_T04_taper5_best.mat'), ...
    'Uz_best', 'best_params', 'x_sample', 'Uz_sample');

%% Acceptance checklist
fprintf('\n========================================\n');
fprintf('T04-TAPER5 v2 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');
fprintf('[%s] RMS improvement: %.1f%% (target: >30%%)\n', ...
    iif(rms_improvement > 30, 'PASS', 'FAIL'), rms_improvement);
fprintf('[%s] theta=%d° vs Moruzzi 25° (was 35° single-fault, 30° v1)\n', ...
    iif(theta_diff_moruzzi <= 5, 'PASS', iif(theta_diff_moruzzi <= 10, 'PARTIAL', 'INFO')), best_params.theta);
fprintf('[%s] z_bottom=%.0f km in paper range [10,45] km\n', ...
    iif(best_params.z_bottom >= 10 && best_params.z_bottom <= 45, 'PASS', 'INFO'), best_params.z_bottom);
fprintf('[INFO] Equivalent z_top = %.1f km (innermost patch)\n', best_params.z_top_equiv);

% Check Moruzzi preferred proximity
near_moruzzi = abs(best_params.theta - 25) <= 5 && ...
    best_params.D >= 1.2 && best_params.D <= 1.8 && ...
    best_params.z_bottom >= 10 && best_params.z_bottom <= 25;
fprintf('[%s] Best-fit near Moruzzi preferred (theta~25, D=1.2-1.8, z_bottom=10-25)\n', ...
    iif(near_moruzzi, 'PASS', 'INFO'));

% Top 10% theta range
top10 = results_table.RMS_km <= prctile(results_table.RMS_km, 10);
theta_top10 = results_table.theta_deg(top10);
fprintf('[INFO] Top 10%% theta range: [%d, %d]\n', min(theta_top10), max(theta_top10));

diary off;
fprintf('\nT04-taper5 v2 log written to: %s\n', fullfile(out_root, 'logs', 'T04_grid_search_taper5.txt'));
quit;

function s = iif(cond, t, f)
    if cond, s = t; else, s = f; end
end
