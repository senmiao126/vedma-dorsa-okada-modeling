% =========================================================================
% 多图拼贴版：自动化读取 Magellan MIDR 二进制图像、定标、滤波与区域镶嵌
% 功能: 批量选择多个 IMG 文件 -> 独立滤波去噪 -> 自动地理匹配拼贴成大图
% =========================================================================

clear; clc; close all;

% -------------------------------------------------------------------------
% 1. 弹出窗口让用户选择多个 IMG 文件 (支持按住 Ctrl 多选)
% -------------------------------------------------------------------------
defaultPath = 'C:\venus\*.img';
if ~exist('C:\venus', 'dir')
    disp('提示: 未找到 C:\venus 文件夹，将打开默认路径。');
    defaultPath = '*.img';
end

[imgFileNames, imgPath] = uigetfile(defaultPath, '请选择 Magellan MIDR IMG 文件 (支持多选)', 'MultiSelect', 'on');
if isequal(imgFileNames, 0)
    disp('用户取消了选择。');
    return;
end

% 如果只选了一个文件，MATLAB 会返回字符串，需要转为元胞数组统一处理
if ischar(imgFileNames)
    imgFileNames = {imgFileNames};
end
numFiles = length(imgFileNames);
disp(['共选择了 ', num2str(numFiles), ' 个文件，准备开始解析与拼贴...']);

% -------------------------------------------------------------------------
% 2. 第一遍扫描：解析所有 XML，确定全局“大画布”的地理边界与像素分辨率
% -------------------------------------------------------------------------
minLon = inf; maxLon = -inf; 
minLat = inf; maxLat = -inf;

% 存储每个图像的元数据，方便后面读取
imgMeta = struct('name', {}, 'west', {}, 'east', {}, 'north', {}, 'south', {}, 'samples', {}, 'lines', {});

for i = 1:numFiles
    baseName = strrep(imgFileNames{i}, '.img', '');
    xmlFilePath = fullfile(imgPath, [baseName, '.xml']);
    
    if ~exist(xmlFilePath, 'file')
        error('未找到文件 %s 对应的 XML 文件！', imgFileNames{i});
    end
    xmlText = fileread(xmlFilePath);
    
    % 提取行列与经纬度
    lines   = str2double(regexp(xmlText, '<axis_name>Line</axis_name>\s*<elements>(\d+)</elements>', 'tokens', 'once'));
    samples = str2double(regexp(xmlText, '<axis_name>Sample</axis_name>\s*<elements>(\d+)</elements>', 'tokens', 'once'));
    west  = str2double(regexp(xmlText, '<cart:west_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
    east  = str2double(regexp(xmlText, '<cart:east_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
    north = str2double(regexp(xmlText, '<cart:north_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
    south = str2double(regexp(xmlText, '<cart:south_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
    
    if west > east, east = east + 360; end % 修复跨 0度/360度问题
    
    imgMeta(i).name = imgFileNames{i};
    imgMeta(i).samples = samples; imgMeta(i).lines = lines;
    imgMeta(i).west = west; imgMeta(i).east = east;
    imgMeta(i).north = north; imgMeta(i).south = south;
    
    % 更新全局画布边界
    minLon = min(minLon, west); maxLon = max(maxLon, east);
    minLat = min(minLat, south); maxLat = max(maxLat, north);
end

% 计算局部 SAR 图像的平均空间分辨率 (度/像素)
dLon_pixel = (imgMeta(1).east - imgMeta(1).west) / imgMeta(1).samples;
dLat_pixel = (imgMeta(1).north - imgMeta(1).south) / imgMeta(1).lines;

% 计算全局画布的总行列数 (加 10 像素作为安全边距，防止舍入越界)
total_cols = ceil((maxLon - minLon) / dLon_pixel) + 10;
total_rows = ceil((maxLat - minLat) / dLat_pixel) + 10;

% 初始化全局画布 (全填充 NaN)
master_canvas = NaN(total_rows, total_cols);

disp(sprintf('已生成拼贴画布：大小 %d x %d 像素，覆盖经度 %.2f°~%.2f°，纬度 %.2f°~%.2f°', ...
    total_rows, total_cols, minLon, maxLon, minLat, maxLat));

% -------------------------------------------------------------------------
% 3. 第二遍扫描：读取数据、定标、滤波，并“贴”入全局画布
% -------------------------------------------------------------------------
for i = 1:numFiles
    disp(['正在处理第 ', num2str(i), '/', num2str(numFiles), ' 个文件: ', imgMeta(i).name]);
    
    % 读取二进制
    fid = fopen(fullfile(imgPath, imgMeta(i).name), 'r');
    rawData = fread(fid, [imgMeta(i).samples, imgMeta(i).lines], '*uint8')';
    fclose(fid);
    
    % 辐射定标
    dataDouble = double(rawData);
    sigma0_dB = (dataDouble - 101) / 5;
    nan_mask = (rawData == 0) | (rawData > 251);
    sigma0_dB(nan_mask) = NaN;
    
    % 线性域 Lee 滤波
    linear_data = 10.^(sigma0_dB / 10);
    linear_data(nan_mask) = 0;
    
    win_size = 5; ENL = 4;
    h = ones(win_size, win_size) / (win_size^2);
    local_mean = imfilter(linear_data, h, 'symmetric');
    local_var  = max(imfilter(linear_data.^2, h, 'symmetric') - local_mean.^2, 0);
    K = local_var ./ (local_var + (local_mean.^2) / ENL + eps);
    filtered_linear = local_mean + K .* (linear_data - local_mean);
    
    sigma0_dB_filtered = 10 .* log10(filtered_linear);
    sigma0_dB_filtered(nan_mask) = NaN;
    
    % --- 坐标映射与拼贴镶嵌 ---
    % 计算当前图像在全局画布中的起始行和列索引 (基于左上角坐标)
    col_start = round((imgMeta(i).west - minLon) / dLon_pixel) + 1;
    row_start = round((maxLat - imgMeta(i).north) / dLat_pixel) + 1;
    
    col_end = col_start + imgMeta(i).samples - 1;
    row_end = row_start + imgMeta(i).lines - 1;
    
    % 提取画布的局部切片
    sub_canvas = master_canvas(row_start:row_end, col_start:col_end);
    
    % 只用当前图像中有效的数据覆盖画布 (智能融合)
    valid_pixels = ~isnan(sigma0_dB_filtered);
    sub_canvas(valid_pixels) = sigma0_dB_filtered(valid_pixels);
    
    % 写回大画布
    master_canvas(row_start:row_end, col_start:col_end) = sub_canvas;
end

% -------------------------------------------------------------------------
% 4. 可视化拼贴结果
% -------------------------------------------------------------------------
disp('拼贴完成，正在渲染全局图...');
figure('Name', 'Magellan SAR - Mosaic', 'Position', [50, 50, 1200, 900], 'Color', 'w');

% 画布的地理坐标轴
x_range = [minLon, maxLon];
y_range = [maxLat, minLat]; % 图像行是从北到南

h_img = imagesc(x_range, y_range, master_canvas);
colormap(gray);
set(h_img, 'AlphaData', ~isnan(master_canvas)); 

% 动态极值
validData = master_canvas(~isnan(master_canvas));
if ~isempty(validData)
    caxis([min(validData), max(validData)]);
end

set(gca, 'YDir', 'normal'); % 确保北朝上
axis image; % 强制经纬度等比例

% 装饰图表
cb = colorbar;
cb.Label.String = '回波强度 (\sigma_0) [dB]';
cb.Label.FontSize = 11;
title(sprintf('金星高分辨率 SAR 拼贴图 (共 %d 个文件)', numFiles), 'FontSize', 14);
xlabel('经度 (Degrees East)');
ylabel('纬度 (Degrees North)');

% -------------------------------------------------------------------------
% 5. 导出保存
% -------------------------------------------------------------------------
outImgName = sprintf('SAR_Mosaic_%d_files.png', numFiles);
outImgPath = fullfile(imgPath, outImgName);
set(gca, 'LooseInset', [0,0,0,0]);
exportgraphics(gca, outImgPath, 'Resolution', 300, 'BackgroundColor', 'w');

disp('=========================================================================');
fprintf('高清拼贴图已成功保存至:\n%s\n', outImgPath);
disp('=========================================================================');