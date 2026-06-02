% =========================================================================
% 金星 Stereo DEM 三维高程独立渲染工具 (矩形/等距圆柱投影)
% 核心技术：直接渲染原始的 Equirectangular 数据网格 (经纬度坐标)
% 包含修改：
% 1. 在地图上使用红、蓝方框标记 Lavinia Planitia 和 Eistla Regio
% 2. 自动计算并输出实际有效数据（非NaN区域）的精确经纬度边界
% =========================================================================

clear; clc; close all;
disp('--- 开始执行高程数据处理与渲染 ---');

%% 1. 读取 Stereo DEM 并进行降采样
disp('[1/4] 正在读取 Stereo DEM 高程数据...');
stereo_imgFile = 'C:\venus\stereo high\mosaic_allstereo.img';

if ~exist(stereo_imgFile, 'file')
    error('❌ 找不到 Stereo DEM 高程数据，请检查路径。');
end

lines_dem = 21549;
samps_dem = 34505;
scale_factor = 5; % 保持降采样，保证内存安全

num_chunks = ceil(lines_dem / 1000);
out_lines = ceil(lines_dem / scale_factor);
out_samps = ceil(samps_dem / scale_factor);
Z_downsampled = zeros(out_lines, out_samps, 'single');

fid_dem = fopen(stereo_imgFile, 'r', 'ieee-le');
for i = 1:num_chunks
    start_line = (i-1)*1000 + 1;
    end_line = min(i*1000, lines_dem);
    num_read = end_line - start_line + 1;
    chunk = fread(fid_dem, [samps_dem, num_read], '*float32')';
    
    chunk_rows = 1:scale_factor:num_read;
    out_start = ceil(start_line / scale_factor);
    out_end = out_start + length(chunk_rows) - 1;
    
    Z_downsampled(out_start:out_end, :) = single(chunk(chunk_rows, 1:scale_factor:end));
end
fclose(fid_dem);


%% 2. 高程物理换算
disp('[2/4] 执行高程基准面校正...');
valid_mask = (Z_downsampled > -50000);
value_offset = 6040000.0;
venus_radius_dem = 6051800.0; % DEM使用的参考半径
Z_downsampled(valid_mask) = Z_downsampled(valid_mask) + (value_offset - venus_radius_dem);
Z_downsampled(~valid_mask) = NaN;


%% 3. 构建 Equirectangular (等距圆柱) 投影经纬度坐标
disp('[3/4] 构建经纬度坐标网格...');

ul_x_dem = -1690078.357;
ul_y_dem = 8143885.385;
res_dem = 600.0 * scale_factor; % 降采样后的空间分辨率

% 构建 DEM 的等距圆柱一维物理坐标向量 (米)
x_dem_eq = ul_x_dem + (0:out_samps-1) * res_dem;
y_dem_eq = ul_y_dem - (0:out_lines-1) * res_dem;

% 将物理坐标转换为经纬度 (度)
lon_dem_deg = (x_dem_eq / venus_radius_dem) * (180 / pi);
lat_dem_deg = (y_dem_eq / venus_radius_dem) * (180 / pi);


%% 3.5 [新增] 计算并输出实际有效数据的经纬度边界
disp('[+] 正在计算有效数据的地理覆盖范围...');
% any(..., 1) 按列扫描找有效经度，any(..., 2) 按行扫描找有效纬度
valid_cols = any(valid_mask, 1); 
valid_rows = any(valid_mask, 2); 

% 提取存在有效数据的经纬度子集
valid_lons = lon_dem_deg(valid_cols);
valid_lats = lat_dem_deg(valid_rows);

% 获取极值边界
min_valid_lon = min(valid_lons);
max_valid_lon = max(valid_lons);
min_valid_lat = min(valid_lats);
max_valid_lat = max(valid_lats);

disp('===================================================');
disp('         ✨ 实际有效数据 (非 NaN) 覆盖范围 ✨         ');
fprintf(' 经度 (Longitude): %8.4f°E  至  %8.4f°E\n', min_valid_lon, max_valid_lon);
fprintf(' 纬度 (Latitude) : %8.4f°N  至  %8.4f°N\n', min_valid_lat, max_valid_lat);
disp('===================================================');


%% 4. 渲染二维高程地图 (经纬度视角)
disp('[4/4] 正在生成高程影像...');
figure('Name', '金星 Stereo DEM 高程地形 (经纬度)', 'Units', 'normalized', 'Position', [0.1 0.1 0.8 0.8], 'Color', 'w');

% 使用经纬度向量绘制 2D 栅格图像
imagesc(lon_dem_deg, lat_dem_deg, Z_downsampled);

% 由于 y_dem_eq 坐标是从北向南递减的，需将 Y 轴方向设为 'normal'，确保图像北方朝上
set(gca, 'YDir', 'normal');

% 处理无效值 (NaN) 的透明度：让 NaN 区域完全透明，露出背景色
h_img = get(gca, 'Children');
set(h_img, 'AlphaData', valid_mask); 

% 将背景设为浅灰色，方便分辨出地图的边缘与缺失数据(NaN)区域
set(gca, 'Color', [0.9 0.9 0.9]); 

colormap(parula);
cb = colorbar;
ylabel(cb, '相对海拔高度 (米)', 'FontSize', 11);
caxis([-2000, 8000]);

title('Magellan Stereo DEM 高程地形', 'FontSize', 14, 'FontWeight', 'bold');

% 更新坐标轴标签
xlabel('经度 Longitude (°E)', 'FontSize', 11);
ylabel('纬度 Latitude (°N)', 'FontSize', 11);

% 强制地图的 X 和 Y 保持等比例
axis image; 
hold on; % 保持图像以绘制后续的标记框

% ---- 区域 3: Lakshmi Planum 东侧边缘 / 麦克斯韦山前陆 (绿色框) ----
% 范围: 经度 -10° ~ 5°, 纬度 60°N ~ 72°N
lon_min_lakshmi = -10; 
lon_max_lakshmi = 5;
lat_min_lakshmi = 60;   
lat_max_lakshmi = 72;

width_lakshmi = lon_max_lakshmi - lon_min_lakshmi;
height_lakshmi = lat_max_lakshmi - lat_min_lakshmi;

% 绘制绿框并添加文字
rectangle('Position', [lon_min_lakshmi, lat_min_lakshmi, width_lakshmi, height_lakshmi], ...
          'EdgeColor', 'g', 'LineWidth', 2.5, 'LineStyle', '-');
text(lon_min_lakshmi + 0.5, lat_max_lakshmi - 1.5, 'Lakshmi Margin', ...
     'Color', 'g', 'FontSize', 12, 'FontWeight', 'bold', 'BackgroundColor', [1 1 1 0.7]);

hold off;
disp('--- 🚀 运行完成！---');