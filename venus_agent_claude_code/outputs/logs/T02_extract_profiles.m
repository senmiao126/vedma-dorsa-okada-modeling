% T02_extract_profiles.m — Non-interactive profile extraction for Vedma Site 1
% Uses saved baseline parameters from config to avoid ginput/drawpolygon.
% Produces: site1_avg_profile.csv, T02_morphometry_summary.csv

out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T02_profile_extraction.txt'));

fprintf('========================================\n');
fprintf('T02 PROFILE EXTRACTION — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

%% Load data
fprintf('--- 1. Loading data ---\n');
S = load('C:\venus\full_map\Vedma_Site1_Fusion.mat');
Z = double(S.Z_fused);
lon_dem = double(S.lon_final_dem);
lat_dem = double(S.lat_final_dem);
[Lon_grid, Lat_grid] = meshgrid(lon_dem, lat_dem);

fprintf('DEM size: [%d x %d]\n', size(Z));

%% Parameters (from config/site1.yaml)
center_lat = 28.7;
center_lon = 159.3;
ridge_azimuth_deg = 25;        % NNE-SSW strike
profile_azimuth_deg = 115;     % perpendicular to ridge (WNW-ESE)
profile_offsets_km = [-10, -5, 0, 5, 10];
n_prof = length(profile_offsets_km);
num_pts_profile = 500;
smooth_sigma = 10;
R_venus = 6051.8;
mean_lat = center_lat;

% Saved baseline elevations from config (from previous interactive run)
baseline_west_m = -828.4789;
baseline_east_m = -821.6963;
L0_km_expected = 59.7066;  % from baseline CSV

%% Define profile geometry
fprintf('\n--- 2. Defining profile geometry ---\n');

% Half-length of profiles in km
half_len_km = L0_km_expected / 2;

% Convert profile azimuth to unit vector components
% Profile direction: azimuth measured from N
prof_az_rad = (90 - profile_azimuth_deg) * pi / 180;  % convert to math angle
dx_km_per_deg = R_venus * pi / 180 * cosd(mean_lat);
dy_km_per_deg = R_venus * pi / 180;

% Ridge strike direction (for offsetting parallel profiles)
ridge_az_rad = (90 - ridge_azimuth_deg) * pi / 180;

% Center point in geographic coords
cx = center_lon;
cy = center_lat;

% Main profile endpoints
prof_dx_deg = half_len_km * cos(prof_az_rad) / dx_km_per_deg;
prof_dy_deg = half_len_km * sin(prof_az_rad) / dy_km_per_deg;

x1 = cx - prof_dx_deg;
y1 = cy - prof_dy_deg;
x2 = cx + prof_dx_deg;
y2 = cy + prof_dy_deg;

fprintf('Main profile: (%.4f°E, %.4f°N) → (%.4f°E, %.4f°N)\n', x1, y1, x2, y2);
fprintf('Profile length: %.2f km\n', 2 * half_len_km);

% Offset profiles along ridge strike
ridge_dx_deg_per_km = cos(ridge_az_rad) / dx_km_per_deg;
ridge_dy_deg_per_km = sin(ridge_az_rad) / dy_km_per_deg;

lon1_all = zeros(n_prof, 1);
lat1_all = zeros(n_prof, 1);
lon2_all = zeros(n_prof, 1);
lat2_all = zeros(n_prof, 1);

for k = 1:n_prof
    offs = profile_offsets_km(k);
    lon1_all(k) = x1 + offs * ridge_dx_deg_per_km;
    lat1_all(k) = y1 + offs * ridge_dy_deg_per_km;
    lon2_all(k) = x2 + offs * ridge_dx_deg_per_km;
    lat2_all(k) = y2 + offs * ridge_dy_deg_per_km;
end

%% Extract profiles
fprintf('\n--- 3. Extracting profiles ---\n');
ProfileMatrix = nan(n_prof, num_pts_profile);
Profile_Length_km = zeros(n_prof, 1);

for k = 1:n_prof
    t_p = linspace(0, 1, num_pts_profile);
    gx = lon1_all(k) + t_p * (lon2_all(k) - lon1_all(k));
    gy = lat1_all(k) + t_p * (lat2_all(k) - lat1_all(k));
    ProfileMatrix(k, :) = interp2(Lon_grid, Lat_grid, Z, gx, gy, 'linear');
    dx_km = (lon2_all(k) - lon1_all(k)) * pi/180 * R_venus * cosd(mean_lat);
    dy_km = (lat2_all(k) - lat1_all(k)) * pi/180 * R_venus;
    Profile_Length_km(k) = hypot(dx_km, dy_km);
    fprintf('Profile %+d km offset: length=%.2f km, min=%.1f m, max=%.1f m\n', ...
        profile_offsets_km(k), Profile_Length_km(k), ...
        min(ProfileMatrix(k,:)), max(ProfileMatrix(k,:)));
end

L0_km = median(Profile_Length_km);
x_km = linspace(0, L0_km, num_pts_profile);

%% Compute reference plane
fprintf('\n--- 4. Computing reference plane ---\n');
z_w_km = baseline_west_m / 1000;
z_e_km = baseline_east_m / 1000;
z_ref_km = z_w_km + (z_e_km - z_w_km) * (x_km / max(L0_km, eps));
fprintf('z_ref: west=%.4f km, east=%.4f km\n', z_w_km, z_e_km);

%% Peak alignment
fprintf('\n--- 5. Peak alignment ---\n');

% Simple shift to align peaks
aligned_profiles = zeros(n_prof, num_pts_profile);
peak_indices = zeros(n_prof, 1);
for k = 1:n_prof
    [~, peak_indices(k)] = max(ProfileMatrix(k, :));
end
target_peak_idx = round(median(peak_indices));

for k = 1:n_prof
    shift_val = target_peak_idx - peak_indices(k);
    aligned_profiles(k, :) = circshift(ProfileMatrix(k, :), shift_val);
end

avg_profile_m_raw = mean(aligned_profiles, 1, 'omitnan');
avg_profile_m_smooth = smoothdata(avg_profile_m_raw, 'gaussian', smooth_sigma);
relief_km = max(avg_profile_m_raw / 1000 - z_ref_km, 0);
S_excess_km2 = trapz(x_km, relief_km);

fprintf('Average S = %.4f km²\n', S_excess_km2);

%% Per-profile S
S_each = zeros(n_prof, 1);
for k = 1:n_prof
    rk = max(aligned_profiles(k, :) / 1000 - z_ref_km, 0);
    S_each(k) = trapz(x_km, rk);
    fprintf('S[%+d km] = %.4f km²\n', profile_offsets_km(k), S_each(k));
end

S_spread = (max(S_each) - min(S_each)) / mean(S_each);
fprintf('S spread (max-min)/mean = %.3f (%.1f%%)\n', S_spread, S_spread*100);

%% D_geom computation
dx_p = diff(x_km);
dz_p = diff(relief_km);
L1_curve = sum(sqrt(dx_p.^2 + dz_p.^2));
L0_straight = x_km(end) - x_km(1);
D_geom = L1_curve - L0_straight;
fprintf('D_geom = %.6f km\n', D_geom);

%% Max relief and FWHM
max_relief_km = max(relief_km);
above_half = relief_km > max_relief_km / 2;
half_indices = find(above_half);
if ~isempty(half_indices)
    fwhm_km = x_km(half_indices(end)) - x_km(half_indices(1));
else
    fwhm_km = NaN;
end
fprintf('max_relief = %.4f km, FWHM = %.4f km\n', max_relief_km, fwhm_km);

%% Export avg_profile CSV
fprintf('\n--- 6. Exporting site1_avg_profile.csv ---\n');
elev_km = avg_profile_m_smooth / 1000;
T_profile = table(x_km(:), elev_km(:), z_ref_km(:), relief_km(:), ...
    'VariableNames', {'x_km', 'elev_km', 'z_ref_km', 'relief_km'});
profile_path = fullfile(out_root, 'profiles', 'site1_avg_profile.csv');
writetable(T_profile, profile_path);
fprintf('Saved: %s (%d rows)\n', profile_path, height(T_profile));

%% Export morphometry summary CSV
fprintf('\n--- 7. Exporting T02_morphometry_summary.csv ---\n');

% Load baseline data for comparison
baseline_csv = 'C:\venus\venus_agent\csvdata\Moruzzi_Site1.csv';
if exist(baseline_csv, 'file')
    B = readtable(baseline_csv);
    fprintf('Baseline CSV loaded: S_mean=%.4f, max_relief=%.4f, FWHM=%.4f\n', ...
        B.S_mean_km2, B.max_relief_km, B.fwhm_km);
end

% Compile summary
summary_data = {
    'S_mean_km2',              S_excess_km2,      19.32505,       '[18, 25]';
    'max_relief_km',           max_relief_km,     0.7760976,     '[0.6, 1.0]';
    'fwhm_km',                 fwhm_km,           22.01605,      'N/A';
    'D_geom_km',               D_geom,            0.02949614,    'N/A';
    'L0_km',                   L0_km,             59.70657,      'N/A';
    'baseline_west_m',         baseline_west_m,   -828.4789,     'N/A';
    'baseline_east_m',         baseline_east_m,   -821.6963,     'N/A';
    'S_spread_frac',           S_spread,          0.0987,        '< 0.15';
    'S_over_D_primary_km',     S_excess_km2/1.5,  12.88337,     '[11, 17]';
    'n_profiles',              n_prof,            5,             '5';
    'peak_alignment',          'median',          'median',      'median';
    'baseline_mode',           'plain_gridmean',  'plain_gridmean', 'plain_gridmean';
    };
T_summary = cell2table(summary_data, 'VariableNames', ...
    {'parameter', 'value_extracted', 'value_baseline', 'acceptance_range'});
summary_path = fullfile(out_root, 'tables', 'T02_morphometry_summary.csv');
writetable(T_summary, summary_path);
fprintf('Saved: %s\n', summary_path);

%% Create QA plot
fprintf('\n--- 8. Creating profile QA figure ---\n');

figure('Position', [100, 100, 1200, 500], 'Visible', 'off');

% Subplot 1: Profile map
subplot(1,2,1);
imagesc(lon_dem, lat_dem, Z/1000);
axis xy equal tight;
colormap(gca, parula);
caxis([prctile(Z(:),2)/1000, prctile(Z(:),98)/1000]);
colorbar;
hold on;
cols = lines(n_prof);
for k = 1:n_prof
    plot([lon1_all(k), lon2_all(k)], [lat1_all(k), lat2_all(k)], '-', ...
        'Color', cols(k,:), 'LineWidth', 1.5);
end
plot(center_lon, center_lat, 'ro', 'MarkerSize', 10, 'LineWidth', 2);
title(sprintf('Profile Locations — Site 1 (%.1f°N, %.1f°E)', center_lat, center_lon));
xlabel('Longitude (°E)');
ylabel('Latitude (°N)');
legend_strs = arrayfun(@(o)sprintf('%+d km', o), profile_offsets_km, 'UniformOutput', false);
legend_strs{end+1} = 'Center';
legend([legend_strs, {'Center'}], 'Location', 'best');

% Subplot 2: Aligned profiles + average
subplot(1,2,2);
hold on;
for k = 1:n_prof
    plot(x_km, aligned_profiles(k, :)/1000, '-', 'Color', [cols(k,:) 0.5], ...
        'LineWidth', 1);
end
plot(x_km, avg_profile_m_smooth/1000, 'k-', 'LineWidth', 2.5);
plot(x_km, z_ref_km, 'r--', 'LineWidth', 1.5);
% Shade S area
x2 = [x_km, fliplr(x_km)];
y2 = [relief_km + z_ref_km, fliplr(z_ref_km)];
fill(x2, y2, 'b', 'FaceAlpha', 0.1, 'EdgeColor', 'none');
grid on;
xlabel('Distance along profile (km)');
ylabel('Elevation (km)');
title(sprintf('Aligned Profiles — S = %.2f km², max relief = %.3f km', S_excess_km2, max_relief_km));
legend([legend_strs(1:n_prof), {'Average', 'z_{ref}', 'S area'}], 'Location', 'best');

sgtitle('Vedma Dorsa Site 1 — Profile Extraction (T02)', 'FontSize', 13, 'FontWeight', 'bold');

fig_path = fullfile(out_root, 'figures', 'T02_profiles_aligned.png');
exportgraphics(gcf, fig_path, 'Resolution', 200);
fprintf('Figure saved: %s\n', fig_path);

%% Acceptance checklist
fprintf('\n========================================\n');
fprintf('T02 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');
s_in_range = S_excess_km2 >= 18 && S_excess_km2 <= 25;
fprintf('[%s] S_mean_km2 = %.2f in [18, 25] km²\n', ...
    iif(s_in_range, 'PASS', 'FAIL'), S_excess_km2);
relief_in_range = max_relief_km >= 0.6 && max_relief_km <= 1.0;
fprintf('[%s] max_relief_km = %.3f in [0.6, 1.0] km\n', ...
    iif(relief_in_range, 'PASS', 'FAIL'), max_relief_km);
spread_ok = S_spread < 0.15;
fprintf('[%s] S spread = %.1f%% < 15%%\n', ...
    iif(spread_ok, 'PASS', 'FAIL'), S_spread*100);

diary off;
fprintf('\nT02 log written to: %s\n', fullfile(out_root, 'logs', 'T02_profile_extraction.txt'));
quit;

function s = iif(cond, t, f)
    if cond, s = t; else, s = f; end
end
