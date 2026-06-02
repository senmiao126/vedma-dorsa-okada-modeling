% =========================================================================
% 文件名: Venus_Data_Fusion.m
% 金星多源数据融合 (SAR + Stereo DEM + GTDR)
% 保存时选择 Moruzzi Site 1/2/3，输出不同文件名至 c:\venus\full_map
% =========================================================================

clear; clc; close all;

disp('===================================================');
disp('   金星 Magellan SAR 与高程数据自动匹配与融合系统   ');
disp('===================================================');
disp('Moruzzi (2023) 参考中心:');
disp('  裁剪: 以各 Site 中心为基准, 纬向±3°、经向±3° (可在 vedma_site_config 中改 crop_margin_deg)');
disp('请确保所选 SAR 镶嵌范围覆盖目标 Site。');

% 1. SAR 拼贴
[sar_mosaic, lon_sar, lat_sar, imgPath] = build_sar_mosaic();
if isempty(sar_mosaic)
    disp('操作已取消。');
    return;
end

lon_bounds = [min(lon_sar), max(lon_sar)];
lat_bounds = [min(lat_sar), max(lat_sar)];
disp(['>>> 当前 SAR 边界: 经度 ', num2str(lon_bounds(1)), '° ~ ', num2str(lon_bounds(2)), ...
    '°, 纬度 ', num2str(lat_bounds(1)), '° ~ ', num2str(lat_bounds(2)), '°']);

% 2. Stereo DEM
stereo_file = 'C:\venus\stereo high\mosaic_allstereo.img';
[Z_stereo, lon_stereo, lat_stereo] = crop_stereo_dem(stereo_file, lon_bounds, lat_bounds);

% 3. GTDR
gtdr_file = 'C:\venus\GTDR\gtdr_merc.img';
[Z_gtdr, lon_gtdr, lat_gtdr] = read_gtdr_dem(gtdr_file);

% 4. 融合
disp('>>> 正在进行高程数据的内部融合 (保留高程数据的原生分辨率)...');

if ~isempty(Z_stereo)
    [Lon_gtdr_grid, Lat_gtdr_grid] = meshgrid(lon_gtdr, lat_gtdr);
    [Lon_ste_grid, Lat_ste_grid] = meshgrid(lon_stereo, lat_stereo);
    Z_gtdr_interp = interp2(Lon_gtdr_grid, Lat_gtdr_grid, double(Z_gtdr), ...
        Lon_ste_grid, Lat_ste_grid, 'linear');
    Z_fused = Z_stereo;
    nan_mask = isnan(Z_fused);
    Z_fused(nan_mask) = Z_gtdr_interp(nan_mask);
    lon_final_dem = lon_stereo;
    lat_final_dem = lat_stereo;
    dem_name = '高程图 (Stereo + GTDR修补, Stereo 原生分辨率)';
    filled_pixels = sum(nan_mask(:) & ~isnan(Z_gtdr_interp(:)));
    disp(['>>> 融合完成！GTDR 修补像素: ', num2str(filled_pixels)]);
else
    lon_idx = find(lon_gtdr >= lon_bounds(1) & lon_gtdr <= lon_bounds(2));
    lat_idx = find(lat_gtdr >= lat_bounds(1) & lat_gtdr <= lat_bounds(2));
    Z_fused = Z_gtdr(lat_idx, lon_idx);
    lon_final_dem = lon_gtdr(lon_idx);
    lat_final_dem = lat_gtdr(lat_idx);
    dem_name = '高程图 (仅 GTDR)';
    disp('>>> 目标区域内无 Stereo，已使用 GTDR。');
end

% 5. 可视化
disp('>>> 正在渲染结果对比图...');
figure('Name', 'Venus SAR & DEM Fusion', 'Position', [100, 100, 1400, 600], 'Color', 'w');
subplot(1, 2, 1);
imagesc(lon_sar, lat_sar, sar_mosaic);
set(gca, 'YDir', 'normal');
axis image;
colormap(gca, gray);
caxis([min(sar_mosaic(:)), max(sar_mosaic(:))]);
title('高分辨率 SAR (F-MIDR) 镶嵌图', 'FontSize', 12);
xlabel('经度 (°E)');
ylabel('纬度 (°N)');
colorbar;

subplot(1, 2, 2);
imagesc(lon_final_dem, lat_final_dem, Z_fused);
set(gca, 'YDir', 'normal');
axis image;
colormap(gca, parula);
title(dem_name, 'FontSize', 12);
xlabel('经度 (°E)');
ylabel('纬度 (°N)');
colorbar;

disp('================ 融合完成 ================');
disp(['[验证] SAR: ', num2str(size(sar_mosaic, 1)), ' x ', num2str(size(sar_mosaic, 2))]);
disp(['[验证] DEM: ', num2str(size(Z_fused, 1)), ' x ', num2str(size(Z_fused, 2))]);

% 6. 选择 Site 并保存
site_num = choose_vedma_site_dialog();
site_cfg = vedma_site_config(site_num);
warn_if_site_outside_bounds(site_cfg, lon_bounds, lat_bounds);

out_dir = 'c:\venus\full_map';
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

[sar_site, lon_sar_site, lat_sar_site] = crop_geo_grid(sar_mosaic, lon_sar, lat_sar, site_cfg);
[dem_site, lon_dem_site, lat_dem_site] = crop_geo_grid(Z_fused, lon_final_dem, lat_final_dem, site_cfg);

if isempty(sar_site) || isempty(dem_site)
    warning('裁剪后矩阵为空，将保存全幅镶嵌数据（未裁剪）。');
    sar_site = sar_mosaic;
    lon_sar_site = lon_sar;
    lat_sar_site = lat_sar;
    dem_site = Z_fused;
    lon_dem_site = lon_final_dem;
    lat_dem_site = lat_final_dem;
end

fclose('all');

tag = site_cfg.file_tag;
mat_file = fullfile(out_dir, ['Vedma_', tag, '_Fusion.mat']);
tif_sar = fullfile(out_dir, ['Vedma_', tag, '_SAR.tif']);
tif_dem = fullfile(out_dir, ['Vedma_', tag, '_DEM.tif']);

sar_export = single(sar_site);
dem_export = single(dem_site);
R_sar = georefcells([min(lat_sar_site), max(lat_sar_site)], ...
    [min(lon_sar_site), max(lon_sar_site)], size(sar_export));
R_dem = georefcells([min(lat_dem_site), max(lat_dem_site)], ...
    [min(lon_dem_site), max(lon_dem_site)], size(dem_export));

safe_delete(mat_file);
safe_delete(tif_sar);
safe_delete(tif_dem);

vedma_site_num = site_num;
vedma_site_tag = tag;
vedma_site_center_lat = site_cfg.lat;
vedma_site_center_lon = site_cfg.lon;
target_lat = site_cfg.target_lat;
target_lon = site_cfg.target_lon;
crop_margin_deg = site_cfg.crop_margin_deg;
sar_mosaic_full = sar_mosaic;
lon_sar_full = lon_sar;
lat_sar_full = lat_sar;
Z_fused_full = Z_fused;
lon_final_dem_full = lon_final_dem;
lat_final_dem_full = lat_final_dem;

sar_mosaic = sar_site;
lon_sar = lon_sar_site;
lat_sar = lat_sar_site;
Z_fused = dem_site;
lon_final_dem = lon_dem_site;
lat_final_dem = lat_dem_site;

save(mat_file, 'sar_mosaic', 'lon_sar', 'lat_sar', 'Z_fused', 'lon_final_dem', ...
    'lat_final_dem', 'site_cfg', 'site_num', 'vedma_site_num', 'vedma_site_tag', ...
    'vedma_site_center_lat', 'vedma_site_center_lon', 'target_lat', 'target_lon', ...
    'crop_margin_deg', ...
    'sar_mosaic_full', 'lon_sar_full', 'lat_sar_full', 'Z_fused_full', ...
    'lon_final_dem_full', 'lat_final_dem_full', 'imgPath', '-v7.3');

geotiffwrite(tif_sar, sar_export, R_sar);
geotiffwrite(tif_dem, dem_export, R_dem);

disp('===================================================');
disp(['>>> 已保存 Site ', num2str(site_num), ' (', site_cfg.name, ')']);
disp(['    MAT (分析用): ', mat_file]);
disp(['    SAR GeoTIFF : ', tif_sar]);
disp(['    DEM GeoTIFF : ', tif_dem]);
disp(['    中心: ', num2str(vedma_site_center_lat), '°N, ', num2str(vedma_site_center_lon), '°E']);
disp(['    裁剪 (±', num2str(site_cfg.crop_margin_deg), '°): 纬 ', ...
    num2str(target_lat(1)), '~', num2str(target_lat(2)), '°, 经 ', ...
    num2str(target_lon(1)), '~', num2str(target_lon(2)), '°']);
disp('>>> 下一步: 运行 c:\venus\full_map\Venus_Kinematic_Analysis.m');
disp('===================================================');

% =========================================================================
function site_num = choose_vedma_site_dialog()
choice = questdlg( ...
    {'保存为哪个 Moruzzi (2023) 研究区？'; ...
    'Site 1: 28.7°N, 159.3°E'; ...
    'Site 2: 中心 37.5°N, 152.6°E ±3°'; ...
    'Site 3: 中心 41.4°N, 158.1°E ±3°'}, ...
    '选择 Vedma Site', 'Site 1', 'Site 2', 'Site 3', 'Site 1');
if isempty(choice)
    error('未选择 Site，已取消保存。');
end
switch choice
    case 'Site 1', site_num = 1;
    case 'Site 2', site_num = 2;
    case 'Site 3', site_num = 3;
    otherwise, site_num = 1;
end
end

function cfg = vedma_site_config(site_num)
% 以 Moruzzi Table 2 中心坐标为基准, 四向各扩展 crop_margin_deg (默认 3°)
crop_margin_deg = 3;

switch site_num
    case 2
        cfg.lat = 37.5;
        cfg.lon = 152.6;
        cfg.name = 'Site 2 (western bifurcation)';
        cfg.file_tag = 'Site2';
        cfg.n_profiles_moruzzi = 3;
    case 3
        cfg.lat = 41.4;
        cfg.lon = 158.1;
        cfg.name = 'Site 3 (northern Vedma)';
        cfg.file_tag = 'Site3';
        cfg.n_profiles_moruzzi = 4;
    otherwise
        cfg.lat = 28.7;
        cfg.lon = 159.3;
        cfg.name = 'Site 1 (southern Vedma)';
        cfg.file_tag = 'Site1';
        cfg.n_profiles_moruzzi = 5;
end

cfg.crop_margin_deg = crop_margin_deg;
cfg.target_lat = [cfg.lat - crop_margin_deg, cfg.lat + crop_margin_deg];
cfg.target_lon = [cfg.lon - crop_margin_deg, cfg.lon + crop_margin_deg];
cfg.mat_file = fullfile('c:\venus\full_map', ['Vedma_', cfg.file_tag, '_Fusion.mat']);
end

function warn_if_site_outside_bounds(cfg, lon_bounds, lat_bounds)
lat_ok = cfg.lat >= lat_bounds(1) && cfg.lat <= lat_bounds(2);
lon_ok = cfg.lon >= lon_bounds(1) && cfg.lon <= lon_bounds(2);
if ~(lat_ok && lon_ok)
    warning('VenusDataFusion:Bounds', ...
        ['所选 Site 中心 (%.2f°N, %.2f°E) 不在当前 SAR 镶嵌范围内。\n' ...
        '保存的裁剪区可能为空；请重新选择覆盖该 Site 的 SAR 影像。'], ...
        cfg.lat, cfg.lon);
end
end

function [Z_out, lon_out, lat_out] = crop_geo_grid(Z_in, lon_in, lat_in, cfg)
lat_idx = lat_in >= cfg.target_lat(1) & lat_in <= cfg.target_lat(2);
lon_idx = lon_in >= cfg.target_lon(1) & lon_in <= cfg.target_lon(2);
if ~any(lat_idx) || ~any(lon_idx)
    Z_out = [];
    lon_out = [];
    lat_out = [];
    return;
end
[lon_sorted, ix] = sort(lon_in(lon_idx));
[lat_sorted, iy] = sort(lat_in(lat_idx));
Z_out = Z_in(lat_idx, lon_idx);
Z_out = Z_out(iy, ix);
lon_out = lon_sorted;
lat_out = lat_sorted;
end

function safe_delete(fpath)
if exist(fpath, 'file')
    try
        delete(fpath);
    catch
        warning('无法删除 %s，请关闭占用该文件的程序后重试。', fpath);
    end
end
end
