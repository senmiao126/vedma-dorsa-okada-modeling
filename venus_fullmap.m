% =========================================================================
% Magellan MIDR 金星全球 SAR 高清制图 (并行降采样 + 内存控制版)
% 内存占用严格控制在 20GB 以内，支持断点续传
% =========================================================================

clear; clc;

% -------------------------------------------------------------------------
% 1. 全局路径与分辨率设置
% -------------------------------------------------------------------------
dataDir = 'C:\venus\full_map';                % 原始 .img 文件夹路径
tempDir = 'C:\venus\temp_processed';          % 中间降采样碎片的缓存文件夹
outMatFile = 'C:\venus\Venus_Global_Map.mat'; % 最终全球矩阵保存路径

if ~exist(tempDir, 'dir'), mkdir(tempDir); end

% 设置全球分辨率 (0.02度/像素 约等于 2km/像素。如果需要更高清可设为 0.01)
res_deg = 0.005; 

% 建立全球网格尺寸参数
lon_grid = 0 : res_deg : 360;
lat_grid = 90 : -res_deg : -90;
num_lons = length(lon_grid) - 1;
num_lats = length(lat_grid) - 1;

% 获取全部数据列表
files = dir(fullfile(dataDir, '*.img'));
num_files = length(files);
if num_files == 0
    error('在 %s 中未找到任何 .img 文件，请检查路径！', dataDir);
end

disp('=========================================================================');
fprintf('开始金星全球制图任务\n数据总数: %d 个\n目标分辨率: %.3f°/像素\n', num_files, res_deg);
disp('=========================================================================');

% -------------------------------------------------------------------------
% 2. 启动并行池 (控制内存的核心)
% -------------------------------------------------------------------------
p = gcp('nocreate'); 
if isempty(p)
    % 开启 4 个并行工作线程 (根据你的 CPU 情况可以改为 6 或 8，求稳则用 4)
    parpool('local', 8); 
end

disp('>>> 阶段 1/3: 并行读取、滤波与降采样映射...');

% -------------------------------------------------------------------------
% 3. 并行处理所有文件 (parfor)
% -------------------------------------------------------------------------
parfor i = 1:num_files
    imgFileName = files(i).name;
    imgFilePath = fullfile(dataDir, imgFileName);
    [~, baseName, ~] = fileparts(imgFileName);
    tempFilePath = fullfile(tempDir, [baseName, '_temp.mat']);
    
    % 支持断点续传：如果已经存在缓存文件，直接跳过
    if exist(tempFilePath, 'file')
        continue;
    end
    
    % 读取同名 XML
    xmlFileName = [baseName, '.xml'];
    xmlFilePath = fullfile(dataDir, xmlFileName);
    if ~exist(xmlFilePath, 'file')
        warning('缺失 XML 文件，跳过: %s', baseName);
        continue;
    end
    
    xmlText = fileread(xmlFilePath);
    
    % 解析行列数
    lineToken = regexp(xmlText, '<axis_name>Line</axis_name>\s*<elements>(\d+)</elements>', 'tokens', 'once');
    sampleToken = regexp(xmlText, '<axis_name>Sample</axis_name>\s*<elements>(\d+)</elements>', 'tokens', 'once');
    if isempty(lineToken) || isempty(sampleToken), continue; end
    lines_img = str2double(lineToken{1});
    samples_img = str2double(sampleToken{1});
    
    % 解析经纬度
    westTok  = regexp(xmlText, '<cart:west_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once');
    eastTok  = regexp(xmlText, '<cart:east_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once');
    northTok = regexp(xmlText, '<cart:north_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once');
    southTok = regexp(xmlText, '<cart:south_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once');
    
    if isempty(westTok), continue; end
    
    westLon = str2double(westTok{1});
    eastLon = str2double(eastTok{1});
    southLat = str2double(southTok{1});
    northLat = str2double(northTok{1});
    
    if westLon > eastLon, eastLon = eastLon + 360; end 
    
    % 计算当前图像在全球网格中的行列索引范围
    r1 = round((90 - northLat) / res_deg) + 1;
    r2 = round((90 - southLat) / res_deg) + 1;
    c1 = round(westLon / res_deg) + 1;
    c2 = round(eastLon / res_deg) + 1;
    
    target_rows = r2 - r1 + 1;
    target_cols = c2 - c1 + 1;
    
    if target_rows <= 0 || target_cols <= 0, continue; end
    
    % 读取 IMG 二进制数据
    fid = fopen(imgFilePath, 'r');
    if fid == -1, continue; end
    rawData = fread(fid, [samples_img, lines_img], '*uint8')';
    fclose(fid);
    
    % 辐射定标
    sigma0_dB = (double(rawData) - 101) / 5;
    nan_mask = (rawData == 0) | (rawData > 251);
    sigma0_dB(nan_mask) = NaN;
    
    % Lee 滤波
    linear_data = 10.^(sigma0_dB / 10);
    linear_data(nan_mask) = 0;
    
    win_size = 5; ENL = 4;
    h = ones(win_size, win_size) / (win_size^2);
    local_mean = imfilter(linear_data, h, 'symmetric');
    local_sqr_mean = imfilter(linear_data.^2, h, 'symmetric');
    local_var = max(local_sqr_mean - local_mean.^2, 0);
    noise_var_term = (local_mean.^2) / ENL;
    K = local_var ./ (local_var + noise_var_term + eps);
    filtered_linear = local_mean + K .* (linear_data - local_mean);
    
    filtered_dB = 10 .* log10(filtered_linear);
    filtered_dB(nan_mask) = NaN;
    
    % 降采样到全球网格比例 (转换为 single 单精度节省一半内存)
    small_img = imresize(filtered_dB, [target_rows, target_cols], 'nearest');
    small_img = single(small_img); 
    
    % 保存临时数据及坐标参数
    parsave(tempFilePath, small_img, r1, r2, c1, c2);
    fprintf('处理完成: %s\n', baseName);
end

disp('>>> 阶段 2/3: 开始组装金星全球底图 (占用内存极小，请稍候)...');

% -------------------------------------------------------------------------
% 4. 串行组装全球矩阵
% -------------------------------------------------------------------------
% 预分配全球大矩阵 (全部填满 NaN，使用 single 格式存放)
global_map = NaN(num_lats, num_lons, 'single');

for i = 1:num_files
    [~, baseName, ~] = fileparts(files(i).name);
    tempFilePath = fullfile(tempDir, [baseName, '_temp.mat']);
    if ~exist(tempFilePath, 'file'), continue; end
    
    % 加载碎片
    tmp = load(tempFilePath); 
    img_patch = tmp.data;
    [h_patch, w_patch] = size(img_patch);
    
    r1 = tmp.r1; r2 = tmp.r2;
    c1 = tmp.c1; c2 = tmp.c2;
    
    % 截断越界部分（防止浮点计算导致的轻微溢出）
    if r1 < 1, r1 = 1; img_patch = img_patch(2:end, :); end
    if r2 > num_lats, r2 = num_lats; img_patch = img_patch(1:end-1, :); end
    
    [h_patch, w_patch] = size(img_patch);
    if h_patch ~= (r2-r1+1) || w_patch ~= (c2-c1+1)
        continue; % 尺寸不匹配的异常碎片跳过
    end
    
    % 贴图：处理跨越本初子午线 (360度/0度) 的情况
    if c2 <= num_lons
        bg_patch = global_map(r1:r2, c1:c2);
        global_map(r1:r2, c1:c2) = nanmax(bg_patch, img_patch); % 重叠区域保留最大亮值
    else
        % 越过了 360 度经线，将碎片切分为左右两半
        overflow = c2 - num_lons;
        part1 = img_patch(:, 1 : end-overflow);
        part2 = img_patch(:, end-overflow+1 : end);
        
        % 贴在 360 度边缘
        bg_part1 = global_map(r1:r2, c1:num_lons);
        global_map(r1:r2, c1:num_lons) = nanmax(bg_part1, part1);
        
        % 贴在 0 度边缘
        bg_part2 = global_map(r1:r2, 1:overflow);
        global_map(r1:r2, 1:overflow) = nanmax(bg_part2, part2);
    end
end

% 保存全球矩阵至 MAT 文件 (必须使用 -v7.3，支持大于 2GB 的数据)
disp('正在保存全球矩阵数据...');
save(outMatFile, 'global_map', 'lon_grid', 'lat_grid', 'res_deg', '-v7.3');

disp('>>> 阶段 3/3: 绘制并导出全球渲染图...');

% -------------------------------------------------------------------------
% 5. 可视化并导出
% -------------------------------------------------------------------------
figure('Name', 'Venus Global SAR Map', 'Position', [100, 100, 1600, 800]);

h_img = imagesc([0 360], [90 -90], global_map);
colormap(gray);
set(h_img, 'AlphaData', ~isnan(global_map)); 

set(gca, 'Color', 'w', 'YDir', 'normal'); 
axis image; 

validData = global_map(~isnan(global_map));
if ~isempty(validData)
    caxis([prctile(validData, 1), prctile(validData, 99)]); % 使用1%到99%拉伸，去除极端噪点，图像更美观
end

cb = colorbar;
cb.Label.String = 'Backscatter Coefficient (\sigma_0) [dB]';
cb.Label.FontSize = 11;
cb.Label.FontWeight = 'bold';

xlabel('Longitude (Degrees East)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel('Latitude (Degrees North)', 'FontSize', 12, 'FontWeight', 'bold');
title('Venus Global Magellan SAR Map', 'FontSize', 14, 'FontWeight', 'bold');

% 去除周围白边并高分辨率导出
set(gca, 'LooseInset', [0,0,0,0]);
outPngPath = fullfile(dataDir, 'Venus_Global_Map_HighRes.png');
exportgraphics(gca, outPngPath, 'Resolution', 600, 'BackgroundColor', 'w');

disp('=========================================================================');
fprintf('处理全部完成！\n数据文件: %s\n高清图片: %s\n', outMatFile, outPngPath);
disp('=========================================================================');

% =========================================================================
% 本地辅助函数 (必须放在脚本文件的最下方)
% 用于 parfor 循环中保存变量的透明化处理
% =========================================================================
function parsave(fname, data, r1, r2, c1, c2)
    save(fname, 'data', 'r1', 'r2', 'c1', 'c2');
end