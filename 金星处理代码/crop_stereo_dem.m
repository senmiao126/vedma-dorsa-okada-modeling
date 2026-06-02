function [Z_crop, lon_vec, lat_vec] = crop_stereo_dem(stereoFile, lon_bounds, lat_bounds)
% =========================================================================
% 文件名: crop_stereo_dem.m
% 功能: 根据边界精准裁切读取 Stereo DEM
% 修复: 彻底解决经度跨越 0 度线(360度)导致索引越界的问题
% =========================================================================
    disp('>>> [步骤 2] 正在根据 SAR 边界智能截取高精度 Stereo DEM...');
    if ~exist(stereoFile, 'file')
        warning('未找到 Stereo DEM 文件，将跳过此步骤。');
        Z_crop = []; lon_vec = []; lat_vec = [];
        return;
    end
    
    lines_dem = 21549; samps_dem = 34505;
    ul_x = -1690078.357; ul_y = 8143885.385; res = 600.0; R = 6051800.0;
    
    % --- [核心修复 1]: 经度坐标系转换 ---
    % 如果 SAR 经度边界被转成了 360 以上 (如 346~361)
    % 则减去 360 转换到 DEM 的物理域 (-14~1) 以计算索引
    lon_shift = 0;
    if lon_bounds(1) > 180
        lon_bounds = lon_bounds - 360; 
        lon_shift = 360; % 记住我们借了 360 度，后面要还回去
    end
    
    % 将经纬度转为赤道圆柱物理坐标 (m)
    x_min = lon_bounds(1) * pi/180 * R;
    x_max = lon_bounds(2) * pi/180 * R;
    y_min = lat_bounds(1) * pi/180 * R;
    y_max = lat_bounds(2) * pi/180 * R;
    
    % 计算需要读取的行列范围
    col_start = floor((x_min - ul_x)/res) + 1;
    col_end   = ceil((x_max - ul_x)/res) + 1;
    line_start = floor((ul_y - y_max)/res) + 1;
    line_end   = ceil((ul_y - y_min)/res) + 1;
    
    % 边界收敛
    col_start = max(1, col_start); col_end = min(samps_dem, col_end);
    line_start = max(1, line_start); line_end = min(lines_dem, line_end);
    
    if col_start > col_end || line_start > line_end
        warning('SAR 区域不在 Stereo DEM 覆盖范围内。');
        Z_crop = []; lon_vec = []; lat_vec = [];
        return;
    end
    
    num_cols = col_end - col_start + 1;
    num_lines = line_end - line_start + 1;
    Z_crop = zeros(num_lines, num_cols, 'single');
    
    fid = fopen(stereoFile, 'r', 'ieee-le');
    for i = 1:num_lines
        line_idx = line_start + i - 1;
        offset = ((line_idx - 1) * samps_dem + (col_start - 1)) * 4;
        fseek(fid, offset, 'bof');
        Z_crop(i, :) = fread(fid, num_cols, '*float32');
    end
    fclose(fid);
    
% 物理高程转换
    valid = Z_crop > -50000;
    Z_crop(valid) = Z_crop(valid) + (6040000.0 - R);
    Z_crop(~valid) = NaN;
    
    % --- [终极过滤]: 彻底封杀所有超出金星极限的噪点 ---
    Z_crop(Z_crop < -10000 | Z_crop > 20000) = NaN;
    
    x_vec = ul_x + (col_start-1 : col_end-1) * res;
    y_vec = ul_y - (line_start-1 : line_end-1) * res;
    
    % --- [核心修复 2]: 经度坐标系还原 ---
    % 加回 lon_shift，让 DEM 经度重新变为 346~361，与 SAR 完全对齐
    lon_vec = (x_vec / R * 180/pi) + lon_shift;
    lat_vec = y_vec / R * 180/pi;
end