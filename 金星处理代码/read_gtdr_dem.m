function [Z_gtdr, lon_vec, lat_vec] = read_gtdr_dem(gtdrFile)
% =========================================================================
% 文件名: read_gtdr_dem.m
% 功能: 根据官方 XML 元数据精准解析 Magellan GTDR_MERC 高程数据
% 核心修复: 小端序 uint16、官方定标公式、墨卡托非线性纬度逆解算
% =========================================================================
    disp('>>> [步骤 3] 正在根据 XML 规格精准解析 GTDR 高程数据...');
    if ~exist(gtdrFile, 'file')
        warning('未找到 GTDR 数据，请检查路径。后续插值将仅包含 Stereo DEM。');
        Z_gtdr = []; lon_vec = []; lat_vec = [];
        return;
    end
    
    try
        % 1. 严格按照 XML 规定读取: UnsignedLSB2 -> uint16, Little-Endian
        fid = fopen(gtdrFile, 'r', 'ieee-le'); 
        A = fread(fid, [8192, 4096], '*uint16')'; 
        fclose(fid);
        
        Z_gtdr = single(A);
        
        % uint16 通常用 0 作为无数据填充值
        nan_mask = (Z_gtdr == 0);
        
        % 2. 官方物理定标: Radius [meters] = DN + 6039999
        Z_gtdr = Z_gtdr + 6039999.0;
        
        % 为了与 Stereo DEM 融合，转换为相对海拔
        % Stereo DEM 的基准参考半径是 6051800.0 米
        Z_gtdr = Z_gtdr - 6051800.0;
        
        Z_gtdr(nan_mask) = NaN;
        Z_gtdr(Z_gtdr < -10000 | Z_gtdr > 20000) = NaN; % 最后的物理极限防线
        
        % =================================================================
        % 3. 极其重要的墨卡托坐标逆解算 (Mercator Projection Inverse)
        % =================================================================
        % 根据 XML 提取的制图参数：
        ul_y = 9504888.6;   % upperleft_corner_y (米)
        dy   = 4641.0589;   % pixel_resolution_y (米/像素)
        R    = 6051000.0;   % a_axis_radius (米)
        
        % 生成 Y 轴物理距离向量
        y_vec = ul_y - (0 : 4095) * dy;
        
        % 墨卡托纬度逆投影公式: Lat = 2 * atan(exp(Y / R)) - pi/2
        lat_vec_rad = 2 * atan(exp(y_vec / R)) - pi/2;
        lat_vec = lat_vec_rad * (180 / pi); % 转为角度
        
        % 经度是线性投影，XML 明确了范围是 -120° 到 240°
        lon_vec = linspace(-120, 240, 8192);
        
        % 4. 矩阵翻转，满足 MATLAB interp2 的网格必须单调递增要求
        lat_vec = fliplr(lat_vec); 
        Z_gtdr  = flipud(Z_gtdr); 
        
        % 5. 横向拼贴克隆，解决 SAR 画布经度越界 (Wrap-around) 的问题
        lon_vec_extended = [lon_vec - 360, lon_vec, lon_vec + 360];
        Z_gtdr_extended  = [Z_gtdr, Z_gtdr, Z_gtdr];
        
        % --- [核心修复]：利用 unique 自动剔除拼接边缘重复的 -120° 和 240° ---
        [lon_vec, unique_idx] = unique(lon_vec_extended);
        Z_gtdr = Z_gtdr_extended(:, unique_idx);
        
    catch ME
        warning(['读取 GTDR 出现异常: ', ME.message]);
        Z_gtdr = []; lon_vec = []; lat_vec = [];
    end
end