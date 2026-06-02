% T01_qa_plot.m — SAR + DEM QA for Vedma Site 1
% Outputs: figures/T01_site1_sar_dem_qa.png, logs/T01_dem_stats.txt

out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T01_dem_stats.txt'));

fprintf('========================================\n');
fprintf('T01 FUSION DATA QA — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

%% Load data
fprintf('--- 1. Loading Vedma_Site1_Fusion.mat ---\n');
S = load('C:\venus\full_map\Vedma_Site1_Fusion.mat');
fprintf('Loaded. Variables: %d\n', length(fieldnames(S)));

Z = double(S.Z_fused);       % DEM
sar = double(S.sar_mosaic);   % SAR
lon_dem = double(S.lon_final_dem);
lat_dem = double(S.lat_final_dem);
lon_sar = double(S.lon_sar);
lat_sar = double(S.lat_sar);
center_lat = 28.7;
center_lon = 159.3;

%% DEM statistics
fprintf('\n--- 2. DEM Statistics (Z_fused) ---\n');
fprintf('Grid size: %d x %d = %d pixels\n', size(Z,1), size(Z,2), numel(Z));
fprintf('NaN count: %d (%.2f%%)\n', sum(isnan(Z(:))), 100*sum(isnan(Z(:)))/numel(Z));
Z_valid = Z(~isnan(Z));
fprintf('Elevation range: min=%.2f m, max=%.2f m\n', min(Z_valid), max(Z_valid));
fprintf('Elevation mean: %.2f m, median: %.2f m\n', mean(Z_valid), median(Z_valid));
fprintf('Elevation std: %.2f m\n', std(Z_valid));

% Relief = max - min in region
relief_total_m = max(Z_valid) - min(Z_valid);
fprintf('Total relief (max-min): %.2f m = %.3f km\n', relief_total_m, relief_total_m/1000);

% Ridge relief: 95th percentile minus 5th percentile (exclude outlier plains)
p95 = prctile(Z_valid, 95);
p05 = prctile(Z_valid, 5);
relief_ridge_m = p95 - p05;
fprintf('Ridge relief (P95-P05): %.2f m = %.3f km\n', relief_ridge_m, relief_ridge_m/1000);

% Check: peak magnitude 0.5-1.0 km?
fprintf('Peak relief check (P95-P05): %.3f km — within [0.5, 1.0] km: %d\n', ...
    relief_ridge_m/1000, relief_ridge_m/1000 >= 0.5 && relief_ridge_m/1000 <= 1.0);

%% SAR statistics
fprintf('\n--- 3. SAR Statistics ---\n');
sar_valid = sar(~isnan(sar));
fprintf('SAR range: [%.2f, %.2f] dB\n', min(sar_valid), max(sar_valid));
fprintf('SAR mean: %.2f dB, std: %.2f dB\n', mean(sar_valid), std(sar_valid));

%% Coordinate check
fprintf('\n--- 4. Coordinate Ranges ---\n');
fprintf('DEM lon: [%.4f, %.4f], DEM lat: [%.4f, %.4f]\n', ...
    min(lon_dem), max(lon_dem), min(lat_dem), max(lat_dem));
fprintf('SAR lon: [%.4f, %.4f], SAR lat: [%.4f, %.4f]\n', ...
    min(lon_sar), max(lon_sar), min(lat_sar), max(lat_sar));

% Check that DEM is within SAR bounds
fprintf('DEM fully within SAR lon: %d\n', ...
    min(lon_dem) >= min(lon_sar) && max(lon_dem) <= max(lon_sar));
fprintf('DEM fully within SAR lat: %d\n', ...
    min(lat_dem) >= min(lat_sar) && max(lat_dem) <= max(lat_sar));

%% Create QA figure
fprintf('\n--- 5. Creating QA Figure ---\n');

figure('Position', [100, 100, 1400, 550], 'Visible', 'off');

% --- Panel A: SAR mosaic ---
subplot(1,2,1);
imagesc(lon_sar, lat_sar, sar);
axis xy equal tight;
colormap(gca, gray);
caxis([-15, 10]);
cbar1 = colorbar;
ylabel(cbar1, 'SAR backscatter (dB)');
hold on;
plot(center_lon, center_lat, 'ro', 'MarkerSize', 12, 'LineWidth', 2);
plot(center_lon, center_lat, 'rx', 'MarkerSize', 14, 'LineWidth', 1.5);
% Mark ridge trend line (NNE-SSW, ~25 km along strike)
trend_az = 25;  % NNE-SSW trend in degrees
trend_len_km = 27.5;  % half strike length
% Approximate degree per km at this latitude
deg_per_km_lat = 1/111.32;
deg_per_km_lon = 1/(111.32 * cosd(center_lat));
dx = trend_len_km * sind(trend_az) * deg_per_km_lon;
dy = trend_len_km * cosd(trend_az) * deg_per_km_lat;
plot([center_lon-dx, center_lon+dx], [center_lat-dy, center_lat+dy], ...
    'r--', 'LineWidth', 1.5);
title(sprintf('SAR Mosaic — Vedma Site 1 (%.1f\\circN, %.1f\\circE)', center_lat, center_lon));
xlabel('Longitude (°E)');
ylabel('Latitude (°N)');

% --- Panel B: DEM Z_fused ---
subplot(1,2,2);
imagesc(lon_dem, lat_dem, Z/1000);  % convert to km for display
axis xy equal tight;
cmap_dem = jet(256);
colormap(gca, cmap_dem);
caxis([prctile(Z_valid,2)/1000, prctile(Z_valid,98)/1000]);
cbar2 = colorbar;
ylabel(cbar2, 'Elevation (km)');
hold on;
plot(center_lon, center_lat, 'wo', 'MarkerSize', 12, 'LineWidth', 2);
plot(center_lon, center_lat, 'k+', 'MarkerSize', 14, 'LineWidth', 1.5);
plot([center_lon-dx, center_lon+dx], [center_lat-dy, center_lat+dy], ...
    'w--', 'LineWidth', 1.5);
% Annotate relief
text(center_lon+0.02, center_lat-0.08, ...
    sprintf('Relief: %.2f km\n(P95-P05: %.2f km)', relief_total_m/1000, relief_ridge_m/1000), ...
    'Color', 'w', 'FontSize', 9, 'BackgroundColor', [0 0 0 0.5]);
title(sprintf('DEM Z_{fused} — Vedma Site 1'));
xlabel('Longitude (°E)');
ylabel('Latitude (°N)');

sgtitle(sprintf('Vedma Dorsa Site 1 — Fusion Data QA (%s)', datestr(now, 'yyyy-mm-dd')), ...
    'FontSize', 13, 'FontWeight', 'bold');

%% Save figure
fig_path = fullfile(out_root, 'figures', 'T01_site1_sar_dem_qa.png');
exportgraphics(gcf, fig_path, 'Resolution', 200);
fprintf('Figure saved: %s\n', fig_path);

%% Ridge cross-section check
fprintf('\n--- 6. Ridge Cross-Section Quick Check ---\n');
% Extract a profile roughly through center lat
[~, lat_idx] = min(abs(lat_dem - center_lat));
profile_elev = Z(lat_idx, :);
profile_lon = lon_dem;
fprintf('E-W profile at center lat (%.2f°N):\n', lat_dem(lat_idx));
fprintf('  Length: %.2f° lon = %.2f km\n', ...
    max(profile_lon)-min(profile_lon), ...
    (max(profile_lon)-min(profile_lon)) * 111.32 * cosd(center_lat));
fprintf('  Min elev: %.2f m, Max elev: %.2f m\n', ...
    min(profile_elev), max(profile_elev));
fprintf('  Ridge relief (max-min): %.2f m = %.3f km\n', ...
    max(profile_elev)-min(profile_elev), (max(profile_elev)-min(profile_elev))/1000);

%% Extract N-S profile at center lon
[~, lon_idx] = min(abs(lon_dem - center_lon));
profile_elev_ns = Z(:, lon_idx);
profile_lat_ns = lat_dem;
fprintf('\nN-S profile at center lon (%.2f°E):\n', lon_dem(lon_idx));
fprintf('  Length: %.2f° lat = %.2f km\n', ...
    max(profile_lat_ns)-min(profile_lat_ns), ...
    (max(profile_lat_ns)-min(profile_lat_ns)) * 111.32);
fprintf('  Min elev: %.2f m, Max elev: %.2f m\n', ...
    min(profile_elev_ns), max(profile_elev_ns));

%% Z_fused vs GTDR check
fprintf('\n--- 7. Data Source Confirmation ---\n');
fprintf('Primary elevation data: Z_fused (Stereo DEM + GTDR fusion)\n');
fprintf('NOT using GTDR alone — per plan rule 2.\n');
fprintf('Stereo mosaic source: C:\\venus\\stereo high\\mosaic_allstereo.img\n');
fprintf('GTDR source: C:\\venus\\GTDR\\gtdr_merc.img\n');

%% Acceptance checklist
fprintf('\n========================================\n');
fprintf('T01 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');

% Check 1: N-S ridge belt visible
% Look for elongated high features in DEM
Z_binary = Z > prctile(Z_valid, 70);
fprintf('[ ] N-S ridge belt visible in DEM — check figure manually\n');

% Check 2: Peak height 0.5-1.0 km
fprintf('[ ] Peak height 0.5-1.0 km — P95-P05 relief = %.3f km (target: 0.5-1.0)\n', relief_ridge_m/1000);

% Check 3: Z_fused is primary
fprintf('[ ] Z_fused used as primary DEM (confirmed)\n');

% Check 4: No PDS download
fprintf('[ ] No PDS download performed\n');

diary off;
fprintf('\nT01 log written to: %s\n', fullfile(out_root, 'logs', 'T01_dem_stats.txt'));
quit;
