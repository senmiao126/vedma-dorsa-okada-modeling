%% T00 environment check — load Site1 Fusion.mat summary
% Agent task T00 — no PDS download, no interactive steps
log_file = 'C:\venus\venus_agent\outputs\logs\T00_env_check.txt';
fid = fopen(log_file, 'w');
if fid < 0
    error('Cannot open log file: %s', log_file);
end
cleanup = onCleanup(@() fclose(fid));

fprintf(fid, 'T00 Environment Check\n');
fprintf(fid, 'Timestamp: %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf(fid, 'Task: T00 | venus-vedma-local-pilot | Site 1\n');
fprintf(fid, 'Config: C:\\venus\\venus_agent\\config\\site1.yaml\n\n');

%% 1. MATLAB + toolbox
fprintf(fid, '=== 1. MATLAB ===\n');
fprintf(fid, 'Version: %s\n', version);
v = ver;
hasIPT = any(strcmp({v.Name}, 'Image Processing Toolbox'));
fprintf(fid, 'Image Processing Toolbox: %s\n', ternary(hasIPT, 'YES', 'NO'));
if ~hasIPT
    warning('Image Processing Toolbox not found.');
end

%% 2. Required file existence
fprintf(fid, '\n=== 2. Required files ===\n');
required = {
    'C:\venus\full_map\Vedma_Site1_Fusion.mat'
    'C:\venus\full_map\Venus_Kinematic_Analysis.m'
    'C:\venus\coulomb3402\coulomb_cui_set\Site1_Vedma_Moruzzi2023.inp'
    'C:\venus\full_map\Moruzzi_Site1_profiles_20260519_115450.csv'
    'C:\venus\金星处理代码\Venus_Data_Fusion.m'
    'C:\venus\coulomb3402\sources\Okada_halfspace_one.m'
    'C:\venus\stereo high\mosaic_allstereo.img'
    'C:\venus\GTDR\gtdr_merc.img'
    };
all_ok = true;
for i = 1:numel(required)
    p = required{i};
    ok = exist(p, 'file') == 2;
    fprintf(fid, '%s : %s\n', ternary(ok, 'OK', 'MISSING'), p);
    all_ok = all_ok && ok;
end

%% 3. Load Site1 Fusion.mat
fprintf(fid, '\n=== 3. Vedma_Site1_Fusion.mat summary ===\n');
mat_path = 'C:\venus\full_map\Vedma_Site1_Fusion.mat';
assert(exist(mat_path, 'file') == 2, 'Vedma_Site1_Fusion.mat missing');
S = load(mat_path);
vars = sort(fieldnames(S));
fprintf(fid, 'Variables (%d): %s\n', numel(vars), strjoin(vars, ', '));

dem_ok = false;
center_ok = false;
expected_lat = 28.7;
expected_lon = 159.3;
lat_tol = 0.5;
lon_tol = 0.5;

if isfield(S, 'Z_fused')
    Z = S.Z_fused;
    n_nan = sum(isnan(Z(:)));
    n_valid = sum(~isnan(Z(:)));
    fprintf(fid, 'Z_fused size: [%d x %d]\n', size(Z, 1), size(Z, 2));
    fprintf(fid, 'Z_fused valid pixels: %d / %d (%.1f%%)\n', ...
        n_valid, numel(Z), 100 * n_valid / numel(Z));
    if n_valid > 0
        zv = Z(~isnan(Z));
        fprintf(fid, 'Z_fused range (km): min=%.3f, max=%.3f, mean=%.3f\n', ...
            min(zv), max(zv), mean(zv));
        dem_ok = true;
    end
else
    fprintf(fid, 'ERROR: Z_fused not found in MAT\n');
end

if isfield(S, 'lon_final_dem') && isfield(S, 'lat_final_dem')
    lon = S.lon_final_dem(:);
    lat = S.lat_final_dem(:);
    lon_c = mean(lon, 'omitnan');
    lat_c = mean(lat, 'omitnan');
    fprintf(fid, 'DEM grid lon: [%.3f, %.3f] deg, center=%.3f\n', min(lon), max(lon), lon_c);
    fprintf(fid, 'DEM grid lat: [%.3f, %.3f] deg, center=%.3f\n', min(lat), max(lat), lat_c);
    fprintf(fid, 'Expected center: %.1f N, %.1f E\n', expected_lat, expected_lon);
    dlat = abs(lat_c - expected_lat);
    dlon = abs(lon_c - expected_lon);
    fprintf(fid, 'Center offset: dlat=%.3f deg, dlon=%.3f deg\n', dlat, dlon);
    center_ok = dlat <= lat_tol && dlon <= lon_tol;
    fprintf(fid, 'Center within tolerance (±%.1f deg): %s\n', lat_tol, ternary(center_ok, 'YES', 'NO'));
end

if isfield(S, 'sar_mosaic')
    sar = S.sar_mosaic;
    fprintf(fid, 'sar_mosaic size: [%d x %d], valid=%d\n', ...
        size(sar, 1), size(sar, 2), sum(~isnan(sar(:))));
end

if isfield(S, 'lon_sar') && isfield(S, 'lat_sar')
    fprintf(fid, 'SAR grid lon: [%.3f, %.3f], lat: [%.3f, %.3f]\n', ...
        min(S.lon_sar(:)), max(S.lon_sar(:)), min(S.lat_sar(:)), max(S.lat_sar(:)));
end

if isfield(S, 'vedma_site_center_lat')
    fprintf(fid, 'vedma_site_center_lat: %.4f\n', S.vedma_site_center_lat);
end
if isfield(S, 'vedma_site_center_lon')
    fprintf(fid, 'vedma_site_center_lon: %.4f\n', S.vedma_site_center_lon);
end
if isfield(S, 'crop_margin_deg')
    fprintf(fid, 'crop_margin_deg: %.1f\n', S.crop_margin_deg);
end

%% 4. Acceptance summary
fprintf(fid, '\n=== 4. T00 acceptance checklist ===\n');
fprintf(fid, '[%s] Vedma_Site1_Fusion.mat exists and loads\n', ternary(all_ok, 'PASS', 'FAIL'));
fprintf(fid, '[%s] DEM non-empty (Z_fused has valid pixels)\n', ternary(dem_ok, 'PASS', 'FAIL'));
fprintf(fid, '[%s] Center approx 28.7 N, 159.3 E\n', ternary(center_ok, 'PASS', 'FAIL'));
fprintf(fid, '[%s] Image Processing Toolbox available\n', ternary(hasIPT, 'PASS', 'FAIL'));

overall = all_ok && dem_ok && center_ok && hasIPT;
fprintf(fid, '\n=== 5. Overall T00 status ===\n');
fprintf(fid, 'Status: %s\n', ternary(overall, 'PASS — ready for T01', 'FAIL — see items above'));
fprintf(fid, 'Next task: T01 Fusion.mat QA\n');
fprintf(fid, 'Note: No PDS download performed (per plan).\n');

fprintf('T00 complete. Log written to %s\n', log_file);
if ~overall
    exit(1);
end

function s = ternary(cond, a, b)
if cond
    s = a;
else
    s = b;
end
end
