%% T01 — Site1 Fusion.mat QA (SAR + DEM, no interactive steps)
% Output: T01_site1_sar_dem_qa.png, T01_dem_stats.txt
% Uses Z_fused (Stereo + GTDR fill), NOT GTDR alone.

mat_path = 'C:\venus\full_map\Vedma_Site1_Fusion.mat';
fig_path = 'C:\venus\venus_agent\outputs\figures\T01_site1_sar_dem_qa.png';
log_path = 'C:\venus\venus_agent\outputs\logs\T01_dem_stats.txt';

site_lat = 28.7;
site_lon = 159.3;
target_lat = [26.7, 30.7];
target_lon = [157.3, 161.3];

assert(exist(mat_path, 'file') == 2, 'Missing: %s', mat_path);
S = load(mat_path);

sar = S.sar_mosaic;
lon_sar = S.lon_sar(:);
lat_sar = S.lat_sar(:);
Z = S.Z_fused;
lon_dem = S.lon_final_dem(:);
lat_dem = S.lat_final_dem(:);

% --- crop/sort like Venus_Kinematic_Analysis ---
lat_idx_sar = find(lat_sar >= target_lat(1) & lat_sar <= target_lat(2));
lon_idx_sar = find(lon_sar >= target_lon(1) & lon_sar <= target_lon(2));
[lon_sar_s, ix_s] = sort(lon_sar(lon_idx_sar), 'ascend');
[lat_sar_s, iy_s] = sort(lat_sar(lat_idx_sar), 'ascend');
sar_plot = sar(lat_idx_sar, lon_idx_sar);
sar_plot = sar_plot(iy_s, ix_s);

lat_idx_dem = find(lat_dem >= target_lat(1) & lat_dem <= target_lat(2));
lon_idx_dem = find(lon_dem >= target_lon(1) & lon_dem <= target_lon(2));
[lon_dem_s, ix_d] = sort(lon_dem(lon_idx_dem), 'ascend');
[lat_dem_s, iy_d] = sort(lat_dem(lat_idx_dem), 'ascend');
dem_plot = Z(lat_idx_dem, lon_idx_dem);
dem_plot = dem_plot(iy_d, ix_d);
[Lon, Lat] = meshgrid(lon_dem_s, lat_dem_s);

% --- detrended relief estimate (m -> km) ---
valid = ~isnan(dem_plot);
Zv = dem_plot(valid);
Lonv = Lon(valid);
Latv = Lat(valid);
A = [Lonv, Latv, ones(size(Lonv))];
coef = A \ Zv(:);
resid = dem_plot - (coef(1) * Lon + coef(2) * Lat + coef(3));
resid_valid = resid(valid);
max_relief_km = max(resid_valid) / 1000;
min_relief_km = min(resid_valid) / 1000;
peak_to_trough_km = (max(resid_valid) - min(resid_valid)) / 1000;

% GTDR-only fraction (if full grid available in MAT)
gtdr_fill_pct = NaN;
if isfield(S, 'Z_fused_full') && isfield(S, 'lon_final_dem_full')
    Zfull = S.Z_fused_full;
    % site Z_fused is cropped; compare valid count vs stereo-native NaN pattern not stored
    gtdr_fill_pct = NaN; % not directly recoverable from saved MAT without stereo-only layer
end

% --- figure ---
f = figure('Visible', 'off', 'Position', [50, 50, 1400, 620], 'Color', 'w');

subplot(1, 2, 1);
imagesc(lon_sar_s, lat_sar_s, sar_plot);
set(gca, 'YDir', 'normal');
axis image;
colormap(gca, gray);
caxis([prctile(sar_plot(:), 2), prctile(sar_plot(:), 98)]);
hold on;
plot(site_lon, site_lat, 'r+', 'MarkerSize', 16, 'LineWidth', 2.5);
plot(site_lon, site_lat, 'wo', 'MarkerSize', 10, 'LineWidth', 1.5);
title({'Site 1 SAR (F-MIDR mosaic)'; 'Moruzzi center 28.7°N, 159.3°E'}, 'FontSize', 12);
xlabel('Longitude (°E)');
ylabel('Latitude (°N)');
colorbar;

subplot(1, 2, 2);
imagesc(lon_dem_s, lat_dem_s, dem_plot);
set(gca, 'YDir', 'normal');
axis image;
colormap(gca, parula);
hold on;
plot(site_lon, site_lat, 'r+', 'MarkerSize', 16, 'LineWidth', 2.5);
plot(site_lon, site_lat, 'wo', 'MarkerSize', 10, 'LineWidth', 1.5);
title({'Site 1 DEM — Z_fused (Stereo + GTDR fill)'; ...
    sprintf('Detrended peak relief \\approx %.2f km', max_relief_km)}, 'FontSize', 12);
xlabel('Longitude (°E)');
ylabel('Latitude (°N)');
cb = colorbar;
ylabel(cb, 'Elevation (m, Venus radius ref.)');

sgtitle('T01 QA — Vedma Dorsa Site 1 Fusion', 'FontSize', 14, 'FontWeight', 'bold');

if ~exist(fileparts(fig_path), 'dir')
    mkdir(fileparts(fig_path));
end
exportgraphics(f, fig_path, 'Resolution', 150);
close(f);

% --- log ---
fid = fopen(log_path, 'w');
fprintf(fid, 'T01 Fusion.mat QA\n');
fprintf(fid, 'Timestamp: %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf(fid, 'Source: %s\n', mat_path);
fprintf(fid, 'Elevation product for forward modeling: Z_fused (NOT GTDR alone)\n\n');

fprintf(fid, '=== Grid summary ===\n');
fprintf(fid, 'SAR size: [%d x %d], lon [%.3f, %.3f], lat [%.3f, %.3f]\n', ...
    size(sar_plot, 1), size(sar_plot, 2), min(lon_sar_s), max(lon_sar_s), min(lat_sar_s), max(lat_sar_s));
fprintf(fid, 'DEM Z_fused size: [%d x %d], lon [%.3f, %.3f], lat [%.3f, %.3f]\n', ...
    size(dem_plot, 1), size(dem_plot, 2), min(lon_dem_s), max(lon_dem_s), min(lat_dem_s), max(lat_dem_s));
fprintf(fid, 'DEM valid pixels: %d / %d (%.1f%%)\n', ...
    sum(valid(:)), numel(dem_plot), 100 * sum(valid(:)) / numel(dem_plot));
fprintf(fid, 'Site center (Moruzzi): %.1f N, %.1f E\n', site_lat, site_lon);
fprintf(fid, 'Grid center: %.3f N, %.3f E\n', mean(lat_dem_s), mean(lon_dem_s));

fprintf(fid, '\n=== Z_fused elevation (m) ===\n');
fprintf(fid, 'min=%.2f, max=%.2f, mean=%.2f, std=%.2f\n', ...
    min(Zv), max(Zv), mean(Zv), std(Zv));
fprintf(fid, 'p02=%.2f, p50=%.2f, p98=%.2f\n', ...
    prctile(Zv, 2), prctile(Zv, 50), prctile(Zv, 98));

fprintf(fid, '\n=== Detrended relief (plane removed) ===\n');
fprintf(fid, 'max_above_plane_km=%.3f\n', max_relief_km);
fprintf(fid, 'min_below_plane_km=%.3f\n', min_relief_km);
fprintf(fid, 'peak_to_trough_km=%.3f\n', peak_to_trough_km);

baseline_csv = 'C:\venus\full_map\Moruzzi_Site1_profiles_20260519_115450.csv';
if exist(baseline_csv, 'file')
    T = readtable(baseline_csv);
    fprintf(fid, '\n=== Baseline kinematic CSV (reference) ===\n');
    fprintf(fid, 'max_relief_km=%.4f (profile-based, T02 method)\n', T.max_relief_km(1));
    fprintf(fid, 'S_mean_km2=%.4f\n', T.S_mean_km2(1));
end

fprintf(fid, '\n=== T01 acceptance ===\n');
ridge_vis = 'MANUAL — inspect T01_site1_sar_dem_qa.png for N-S/NNE ridge band';
relief_ok = max_relief_km >= 0.5 && max_relief_km <= 1.0;
fprintf(fid, '[CHECK] N-S ridge band visible in SAR: %s\n', ridge_vis);
fprintf(fid, '[%s] Detrended peak relief 0.5-1.0 km (approx=%.3f km)\n', ...
    ternary(relief_ok, 'PASS', 'REVIEW'), max_relief_km);
fprintf(fid, '[PASS] Using Z_fused for elevation (Stereo primary + GTDR gap-fill)\n');

fprintf(fid, '\nNext: T02 Venus_Kinematic_Analysis (interactive ginput/drawpolygon)\n');
fclose(fid);

fprintf('T01 complete.\n  Figure: %s\n  Log: %s\n', fig_path, log_path);

function s = ternary(cond, a, b)
if cond, s = a; else, s = b; end
end
