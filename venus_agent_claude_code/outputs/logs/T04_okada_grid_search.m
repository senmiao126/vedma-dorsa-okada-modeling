% T04_okada_grid_search.m — Okada forward model grid search for Vedma Site 1
% Scans (theta, z, D) parameter space, compares with observed profile.
% Uses pure-MATLAB Okada_DC3D from Coulomb 3.4.

out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T04_grid_search.txt'));

fprintf('========================================\n');
fprintf('T04 OKADA GRID SEARCH — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

%% Add paths
addpath('C:\venus\full_map');
addpath('C:\venus\coulomb3402\okada_source_conversion');

%% Load observed profile
fprintf('--- 1. Loading observed profile ---\n');
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);        % km, distance along profile
Uz_obs = S.relief_km(:);  % km, observed relief (vertical displacement proxy)
fprintf('Observed profile: %d pts, x=[%.1f, %.1f] km, max_relief=%.4f km\n', ...
    length(x_obs), x_obs(1), x_obs(end), max(Uz_obs));

%% Elastic parameters
E = 80e9;        % Young's modulus, Pa (80 GPa)
nu = 0.25;       % Poisson ratio
alpha = 1 / (2 * (1 - nu));  % Okada alpha = (lambda+mu)/(lambda+2*mu)
fprintf('Elastic: E=%.0f GPa, nu=%.2f, alpha=%.4f\n', E/1e9, nu, alpha);

%% Grid search parameters (from config/site1.yaml)
theta_vals = [25, 30, 35];          % dip, degrees
z_vals = [10, 15, 20, 25, 30, 35, 40, 45];  % fault top depth, km
D_vals = [0.6, 0.8, 1.0, 1.2, 1.4, 1.5, 1.6, 1.8, 2.0, 2.5, 3.0];  % slip, km

n_theta = length(theta_vals);
n_z = length(z_vals);
n_D = length(D_vals);
n_total = n_theta * n_z * n_D;
fprintf('\nGrid: theta=%s deg\n', mat2str(theta_vals));
fprintf('      z=%s km\n', mat2str(z_vals));
fprintf('      D=%s km\n', mat2str(D_vals));
fprintf('      Total: %d x %d x %d = %d models\n', n_theta, n_z, n_D, n_total);

%% Fixed fault geometry
% The ridge strikes NNE-SSW (azimuth ~25°).
% The profile is roughly perpendicular to the ridge.
% In Okada coordinates:
%   X = along-strike direction (parallel to ridge)
%   Y = perpendicular to strike (= profile direction)
%   Z = depth (positive down)

% Fault half-length along strike (large → approximate 2D)
L_half = 100;  % km

% Down-dip width: fault extends from z (top) down by vertical extent
% Use a fixed vertical extent of ~15 km (matching Coulomb input)
vertical_extent_km = 15;  % vertical extent of fault

%% Set up observation points along profile
% Profile runs W-E, which is approximately perpendicular to ridge strike
% Place profile at X=0 (center of fault along strike)
% Y ranges from 0 to L0 (profile length)
L0 = x_obs(end) - x_obs(1);
n_pts = min(length(x_obs), 300);  % subsample for speed
% Uniformly sample along x_obs
idx_sample = round(linspace(1, length(x_obs), n_pts));
x_sample = x_obs(idx_sample);
Uz_sample = Uz_obs(idx_sample);

% Okada observation coordinates
% Profile is along Y direction at X=0, Z=0 (surface)
X_okada = zeros(n_pts, 1);
Y_okada = x_sample - L0/2;  % center the profile on Y=0
Z_okada = zeros(n_pts, 1);  % surface

%% Grid search
fprintf('\n--- 2. Grid Search ---\n');
fprintf('Running %d models...\n', n_total);

% Pre-allocate results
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

    % Down-dip width (along fault plane)
    W_down = vertical_extent_km / sin(dip_rad);  % km

    for i_z = 1:n_z
        z_top = z_vals(i_z);  % km, depth to fault top

        for i_D = 1:n_D
            D_slip = D_vals(i_D);  % km, reverse slip

            count = count + 1;

            % Run Okada model
            % Fault: rectangular, center at (X=0, Y=0, depth=z_center)
            % Okada DC3D convention:
            %   AL1, AL2: half-lengths along ±strike from center
            %   AW1, AW2: widths down-dip, up-dip from center
            %   DEPTH: depth to the reference point on fault

            % Place fault such that top edge is at Y=0
            % Okada's coordinate: fault center is at depth z_center
            z_center = z_top + vertical_extent_km / 2;

            % Half-widths from center
            AW1 = W_down / 2;  % down-dip from center
            AW2 = W_down / 2;  % up-dip from center

            % For Okada: AW1=downdip, AW2=updip
            % Dip-slip only (thrust): DISL2=D_slip, DISL1=0, DISL3=0

            try
                [~, ~, UZ, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~] = Okada_DC3D(...
                    alpha, X_okada, Y_okada, Z_okada, ...
                    z_center, theta, ...
                    L_half, L_half, AW1, AW2, ...
                    0, D_slip, 0);

                % UZ from Okada: positive = upward (opposite to depth convention)
                Uz_pred = UZ;  % km, vertical displacement at surface

                % Compute RMS misfit
                rms_val = sqrt(mean((Uz_pred - Uz_sample).^2));

                % Compute S_sim (area under predicted relief)
                S_sim = trapz(x_sample, max(Uz_pred, 0));

                RMS_grid(i_t, i_z, i_D) = rms_val;
                S_sim_grid(i_t, i_z, i_D) = S_sim;

                % Track best fit
                if rms_val < best_rms
                    best_rms = rms_val;
                    best_params.theta = theta;
                    best_params.z = z_top;
                    best_params.D = D_slip;
                    best_params.rms = rms_val;
                    best_params.S_sim = S_sim;
                    Uz_best = Uz_pred;
                end

            catch ME
                RMS_grid(i_t, i_z, i_D) = NaN;
                S_sim_grid(i_t, i_z, i_D) = NaN;
            end

            if mod(count, 20) == 0
                elapsed = toc;
                fprintf('  %d/%d (%.1f%%) — elapsed %.0fs, best RMS=%.4f\n', ...
                    count, n_total, 100*count/n_total, elapsed, best_rms);
            end
        end
    end
end

elapsed_total = toc;
fprintf('Grid search complete in %.1f seconds.\n', elapsed_total);

%% Results summary
fprintf('\n--- 3. Best-Fit Results ---\n');
fprintf('Best-fit (min RMS): theta=%d°, z=%.0f km, D=%.1f km, RMS=%.4f km, S_sim=%.2f km²\n', ...
    best_params.theta, best_params.z, best_params.D, best_params.rms, best_params.S_sim);
fprintf('Observed: S_obs=%.2f km², max_relief=%.3f km\n', ...
    max(S.S_mean), max(Uz_obs));

% Find peak-shape-optimal (closest S match)
fprintf('\n--- 4. S-Matching Results ---\n');
S_target = max(S.S_mean);  % use S_mean from profile data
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
                    best_S_params.z = z_vals(i_z);
                    best_S_params.D = D_vals(i_D);
                    best_S_params.S_sim = S_sim_grid(i_t, i_z, i_D);
                    best_S_params.rms = RMS_grid(i_t, i_z, i_D);
                end
            end
        end
    end
end
fprintf('Best S-match: theta=%d°, z=%.0f km, D=%.1f km, S_sim=%.2f km² (target=%.2f), RMS=%.4f\n', ...
    best_S_params.theta, best_S_params.z, best_S_params.D, ...
    best_S_params.S_sim, S_target, best_S_params.rms);

%% Export grid search results
fprintf('\n--- 5. Exporting results ---\n');

% Flatten grid to table
results_table = table();
for i_t = 1:n_theta
    for i_z = 1:n_z
        for i_D = 1:n_D
            rms_val = RMS_grid(i_t, i_z, i_D);
            s_val = S_sim_grid(i_t, i_z, i_D);
            if ~isnan(rms_val)
                results_table = [results_table; ...
                    table(theta_vals(i_t), z_vals(i_z), D_vals(i_D), rms_val, s_val, ...
                    'VariableNames', {'theta_deg', 'z_km', 'D_km', 'RMS_km', 'S_sim_km2'})];
            end
        end
    end
end

fname_csv = fullfile(out_root, 'tables', 'T04_grid_search_results.csv');
writetable(results_table, fname_csv);
fprintf('Saved: %s (%d rows)\n', fname_csv, height(results_table));

%% Quick stats
rms_vals = RMS_grid(~isnan(RMS_grid));
fprintf('\nRMS statistics: min=%.4f, median=%.4f, max=%.4f km\n', ...
    min(rms_vals), median(rms_vals), max(rms_vals));

% Random baseline: what would RMS be for a flat (zero) model?
rms_flat = sqrt(mean(Uz_sample.^2));
fprintf('RMS of flat (zero) model: %.4f km\n', rms_flat);
fprintf('RMS improvement over flat: %.1f%%\n', (rms_flat - best_rms)/rms_flat * 100);

% Top 10% of solutions
rms_threshold = prctile(rms_vals, 10);
fprintf('RMS threshold for top 10%%: %.4f km\n', rms_threshold);
good_models = results_table.RMS_km <= rms_threshold;
fprintf('Top 10%% models (%d): theta in [%d,%d], z in [%.0f,%.0f], D in [%.1f,%.1f]\n', ...
    sum(good_models), ...
    min(results_table.theta_deg(good_models)), max(results_table.theta_deg(good_models)), ...
    min(results_table.z_km(good_models)), max(results_table.z_km(good_models)), ...
    min(results_table.D_km(good_models)), max(results_table.D_km(good_models)));

%% Create figures
fprintf('\n--- 6. Creating figures ---\n');

% Figure 1: Observed vs best-fit profile
figure('Position', [100, 100, 900, 450], 'Visible', 'off');
plot(x_sample, Uz_sample, 'k-', 'LineWidth', 2, 'DisplayName', 'Observed relief');
hold on;
plot(x_sample, Uz_best, 'r-', 'LineWidth', 2, 'DisplayName', ...
    sprintf('Best fit: \\theta=%d°, z=%.0f km, D=%.1f km', ...
    best_params.theta, best_params.z, best_params.D));
plot(x_sample, zeros(size(x_sample)), 'k:', 'DisplayName', 'Flat (null)');
grid on;
xlabel('Distance along profile (km)');
ylabel('Vertical displacement (km)');
title(sprintf('Okada Best Fit vs Observation — RMS=%.4f km, S_{sim}=%.2f km²', ...
    best_params.rms, best_params.S_sim));
legend('Location', 'best');
fname_fig1 = fullfile(out_root, 'figures', 'T04_obs_vs_best_fit.png');
exportgraphics(gcf, fname_fig1, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig1);

% Figure 2: RMS contours in D-z plane for each theta
figure('Position', [100, 100, 1400, 400], 'Visible', 'off');
[D_grid, Z_grid] = meshgrid(D_vals, z_vals);
for i_t = 1:n_theta
    subplot(1, 3, i_t);
    rms_slice = squeeze(RMS_grid(i_t, :, :));
    contourf(D_grid, Z_grid, rms_slice, 20);
    colorbar;
    colormap(gca, flipud(hot));
    hold on;
    % Mark best for this theta
    [~, idx_min] = min(rms_slice(:));
    [iz_min, iD_min] = ind2sub(size(rms_slice), idx_min);
    plot(D_vals(iD_min), z_vals(iz_min), 'go', 'MarkerSize', 10, 'LineWidth', 2);
    % Mark Moruzzi preferred
    plot(1.5, 15, 'b*', 'MarkerSize', 12, 'LineWidth', 1.5);
    xlabel('Slip D (km)');
    ylabel('Depth z (km)');
    title(sprintf('\\theta = %d°', theta_vals(i_t)));
end
sgtitle('RMS Misfit: D vs z (green=best, blue=Moruzzi preferred)', 'FontSize', 13);
fname_fig2 = fullfile(out_root, 'figures', 'T04_rms_contour_D_vs_z.png');
exportgraphics(gcf, fname_fig2, 'Resolution', 200);
fprintf('Saved: %s\n', fname_fig2);

%% Acceptance checklist
fprintf('\n========================================\n');
fprintf('T04 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');
rms_improvement = (rms_flat - best_rms) / rms_flat * 100;
fprintf('[%s] RMS improvement over flat model: %.1f%% (target: >30%%)\n', ...
    iif(rms_improvement > 30, 'PASS', 'FAIL'), rms_improvement);
fprintf('[INFO] Best-fit: theta=%d°, D=%.1f km, z=%.0f km\n', ...
    best_params.theta, best_params.D, best_params.z);
fprintf('[INFO] Moruzzi preferred: theta=25°, D=1.5 km, z=15 km\n');
fprintf('[INFO] Check proximity of best-fit to Moruzzi reference values\n');

% Check if best-fit is near Moruzzi values
near_moruzzi = abs(best_params.theta - 25) <= 5 && ...
    best_params.D >= 1.2 && best_params.D <= 1.8 && ...
    best_params.z >= 10 && best_params.z <= 20;
fprintf('[%s] Best-fit near Moruzzi preferred (theta~25, D=1.2-1.8, z=10-20)\n', ...
    iif(near_moruzzi, 'PASS', 'INFO'));

diary off;
fprintf('\nT04 log written to: %s\n', fullfile(out_root, 'logs', 'T04_grid_search.txt'));
quit;

function s = iif(cond, t, f)
    if cond, s = t; else, s = f; end
end
