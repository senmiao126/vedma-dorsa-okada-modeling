% T00_env_check.m — Environment and resource validation for Vedma Site 1
diary('C:\venus\venus_agent\outputs\logs\T00_env_check.txt');
fprintf('========================================\n');
fprintf('T00 ENVIRONMENT CHECK — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

%% 1. MATLAB environment
fprintf('--- 1. MATLAB Environment ---\n');
fprintf('MATLAB version: %s\n', version);
v = ver;
fprintf('Release: %s\n', version('-release'));
fprintf('Toolboxes:\n');
for i = 1:length(v)
    fprintf('  [%s] %s %s\n', v(i).Name, v(i).Version, v(i).Release);
end

ipt_ok = license('test', 'image_toolbox');
fprintf('\nImage Processing Toolbox licensed: %d\n', ipt_ok);
if ~ipt_ok
    fprintf('WARNING: Image Processing Toolbox not available.\n');
end

%% 2. File existence checks
fprintf('\n--- 2. Core File Existence ---\n');
files_to_check = {
    'Vedma_Site1_Fusion.mat', 'C:\venus\full_map\Vedma_Site1_Fusion.mat'
    'Venus_Kinematic_Analysis.m', 'C:\venus\full_map\Venus_Kinematic_Analysis.m'
    'Site1_Vedma_Moruzzi2023.inp', 'C:\venus\coulomb3402\coulomb_cui_set\Site1_Vedma_Moruzzi2023.inp'
    'mosaic_allstereo.img', 'C:\venus\stereo high\mosaic_allstereo.img'
    'gtdr_merc.img', 'C:\venus\GTDR\gtdr_merc.img'
    'Venus_Global_Map.mat', 'C:\venus\Venus_Global_Map.mat'
    'Vedma_Site2_Fusion.mat', 'C:\venus\full_map\Vedma_Site2_Fusion.mat'
    'Vedma_Site3_Fusion.mat', 'C:\venus\full_map\Vedma_Site3_Fusion.mat'
    'Vedma_Site1_SAR.tif', 'C:\venus\full_map\Vedma_Site1_SAR.tif'
    'Vedma_Site1_DEM.tif', 'C:\venus\full_map\Vedma_Site1_DEM.tif'
    'compute_site1_profile_metrics.m', 'C:\venus\full_map\compute_site1_profile_metrics.m'
    'flexural_slip_restore.m', 'C:\venus\full_map\flexural_slip_restore.m'
    'Okada_halfspace_one.m', 'C:\venus\coulomb3402\sources\Okada_halfspace_one.m'
    'Moruzzi_Site1.csv (baseline)', 'C:\venus\venus_agent\csvdata\Moruzzi_Site1.csv'
    };
all_files_exist = true;
for i = 1:size(files_to_check,1)
    ok = exist(files_to_check{i,2}, 'file') == 2;
    if ok, status = 'OK'; else status = 'MISSING'; all_files_exist = false; end
    fprintf('  [%s] %s\n', status, files_to_check{i,1});
end

%% 3. Load Vedma_Site1_Fusion.mat and print summary
fprintf('\n--- 3. Load Vedma_Site1_Fusion.mat ---\n');
try
    S = load('C:\venus\full_map\Vedma_Site1_Fusion.mat');
    fprintf('Loaded successfully. Variables:\n');
    var_names = fieldnames(S);
    for i = 1:length(var_names)
        vn = var_names{i};
        val = S.(vn);
        sz = size(val);
        cls = class(val);
        sz_str = sprintf('%dx', sz);
        sz_str = sz_str(1:end-1);
        fprintf('  %-25s  %-10s  [%s]\n', vn, cls, sz_str);
    end

    %% 4. Check DEM (Z_fused)
    fprintf('\n--- 4. DEM Check (Z_fused) ---\n');
    if isfield(S, 'Z_fused')
        Z = S.Z_fused;
        fprintf('Z_fused:  class=%s,  size=[%dx%d],  min=%.4f km,  max=%.4f km\n', ...
            class(Z), size(Z,1), size(Z,2), min(Z(:)), max(Z(:)));
        fprintf('Z_fused is non-empty: %d\n', ~isempty(Z));
        fprintf('Z_fused has NaNs: %d,  fraction_NaN=%.3f\n', ...
            any(isnan(Z(:))), sum(isnan(Z(:)))/numel(Z));
    else
        fprintf('WARNING: Z_fused not found in MAT file.\n');
        % try other DEM fields
        if isfield(S, 'dem')
            Z = S.dem;
            fprintf('Found "dem" instead: size=[%dx%d], min=%.4f, max=%.4f\n', ...
                size(Z,1), size(Z,2), min(Z(:)), max(Z(:)));
        end
    end

    %% 5. Check coordinates and center
    fprintf('\n--- 5. Coordinate Check ---\n');
    if isfield(S, 'lon_final_dem') && isfield(S, 'lat_final_dem')
        lon = S.lon_final_dem;
        lat = S.lat_final_dem;
        fprintf('lon_final_dem:  range [%.4f, %.4f]  center=%.4f°E\n', ...
            min(lon(:)), max(lon(:)), mean([min(lon(:)), max(lon(:))]));
        fprintf('lat_final_dem:  range [%.4f, %.4f]  center=%.4f°N\n', ...
            min(lat(:)), max(lat(:)), mean([min(lat(:)), max(lat(:))]));
        lon_c = mean([min(lon(:)), max(lon(:))]);
        lat_c = mean([min(lat(:)), max(lat(:))]);
        fprintf('Expected center: 28.7°N, 159.3°E\n');
        fprintf('Actual center:   %.2f°N, %.2f°E\n', lat_c, lon_c);
        lon_err = abs(lon_c - 159.3);
        lat_err = abs(lat_c - 28.7);
        fprintf('Offset: dlon=%.2f°, dlat=%.2f°\n', lon_err, lat_err);
    elseif isfield(S, 'lon_sar') && isfield(S, 'lat_sar')
        lon = S.lon_sar;
        lat = S.lat_sar;
        fprintf('lon_sar:  range [%.4f, %.4f]\n', min(lon(:)), max(lon(:)));
        fprintf('lat_sar:  range [%.4f, %.4f]\n', min(lat(:)), max(lat(:)));
    else
        fprintf('WARNING: No coordinate fields found.\n');
        fprintf('Available fields: %s\n', strjoin(var_names, ', '));
    end

    %% 6. Check SAR data
    fprintf('\n--- 6. SAR Mosaic Check ---\n');
    if isfield(S, 'sar_mosaic')
        sar = S.sar_mosaic;
        fprintf('sar_mosaic: class=%s, size=[%dx%d], min=%.4f, max=%.4f\n', ...
            class(sar), size(sar,1), size(sar,2), min(sar(:)), max(sar(:)));
    else
        fprintf('sar_mosaic not found.\n');
    end

    %% 7. Check site_cfg
    fprintf('\n--- 7. Site Configuration ---\n');
    if isfield(S, 'site_cfg')
        disp(S.site_cfg);
    else
        fprintf('site_cfg not found in MAT file.\n');
    end

catch e
    fprintf('ERROR loading MAT file:\n%s\n', getReport(e));
end

%% 8. Summary
fprintf('\n========================================\n');
fprintf('T00 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');
fprintf('[ ] Vedma_Site1_Fusion.mat exists and loadable\n');
fprintf('[ ] DEM non-empty\n');
fprintf('[ ] Center approx 28.7N, 159.3E\n');
fprintf('[ ] MATLAB available with Image Processing Toolbox\n');
fprintf('[ ] All required scripts present\n');
fprintf('[ ] Coulomb input file present\n');
fprintf('[ ] Output directory structure created\n');
fprintf('\n');

diary off;
fprintf('T00 log written to: C:\\venus\\venus_agent\\outputs\\logs\\T00_env_check.txt\n');
quit;
