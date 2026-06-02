function [master_canvas, lon_vec, lat_vec, img_path] = build_sar_mosaic()
% =========================================================================
% 文件名: build_sar_mosaic.m
% 功能: 生成 SAR 拼贴图，并返回带有经纬度坐标的网格
% 包含修改: 添加了 Lee 滤波的控制开关，默认关闭以查看原始定标数据
% =========================================================================
    
    % === 【核心配置区】 ===
    use_lee_filter = false; % 开关：设为 false 查看原始数据，设为 true 开启滤波去噪
    % =====================

    disp('>>> [步骤 1] 请选择 SAR (MIDR) IMG 文件...');
    defaultPath = 'C:\venus\*.img';
    [imgFileNames, imgPath] = uigetfile(defaultPath, '请选择 Magellan MIDR IMG 文件', 'MultiSelect', 'on');
    
    if isequal(imgFileNames, 0)
          master_canvas = []; lon_vec = []; lat_vec = []; img_path = ''; % 新增这部分
          return;
    end
    if ischar(imgFileNames), imgFileNames = {imgFileNames}; end
    
    numFiles = length(imgFileNames);
    minLon = inf; maxLon = -inf; minLat = inf; maxLat = -inf;
    imgMeta = struct();
    
    for i = 1:numFiles
        baseName = strrep(imgFileNames{i}, '.img', '');
        xmlFilePath = fullfile(imgPath, [baseName, '.xml']);
        xmlText = fileread(xmlFilePath);
        
        imgMeta(i).lines = str2double(regexp(xmlText, '<axis_name>Line</axis_name>\s*<elements>(\d+)</elements>', 'tokens', 'once'));
        imgMeta(i).samps = str2double(regexp(xmlText, '<axis_name>Sample</axis_name>\s*<elements>(\d+)</elements>', 'tokens', 'once'));
        imgMeta(i).west  = str2double(regexp(xmlText, '<cart:west_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
        imgMeta(i).east  = str2double(regexp(xmlText, '<cart:east_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
        imgMeta(i).north = str2double(regexp(xmlText, '<cart:north_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
        imgMeta(i).south = str2double(regexp(xmlText, '<cart:south_bounding_coordinate[^>]*>([^<]+)</', 'tokens', 'once'));
        if imgMeta(i).west > imgMeta(i).east, imgMeta(i).east = imgMeta(i).east + 360; end
        
        minLon = min(minLon, imgMeta(i).west); maxLon = max(maxLon, imgMeta(i).east);
        minLat = min(minLat, imgMeta(i).south); maxLat = max(maxLat, imgMeta(i).north);
    end
    
    dLon_pixel = (imgMeta(1).east - imgMeta(1).west) / imgMeta(1).samps;
    dLat_pixel = (imgMeta(1).north - imgMeta(1).south) / imgMeta(1).lines;
    total_cols = ceil((maxLon - minLon) / dLon_pixel) + 10;
    total_rows = ceil((maxLat - minLat) / dLat_pixel) + 10;
    
    master_canvas = NaN(total_rows, total_cols);
    for i = 1:numFiles
        fid = fopen(fullfile(imgPath, imgFileNames{i}), 'r');
        rawData = fread(fid, [imgMeta(i).samps, imgMeta(i).lines], '*uint8')';
        fclose(fid);
        
        % 辐射定标 (计算后向散射系数 sigma0)
        sigma0_dB = (double(rawData) - 101) / 5;
        nan_mask = (rawData == 0) | (rawData > 251);
        
        if use_lee_filter
            % --- 开启滤波 ---
            disp(['      -> 正在处理并滤波: ', imgFileNames{i}]);
            linear_data = 10.^(sigma0_dB / 10);
            linear_data(nan_mask) = 0;
            
            % 简易 Lee 滤波
            win_size = 5; ENL = 4;
            h = ones(win_size, win_size) / (win_size^2);
            local_mean = imfilter(linear_data, h, 'symmetric');
            local_var  = max(imfilter(linear_data.^2, h, 'symmetric') - local_mean.^2, 0);
            K = local_var ./ (local_var + (local_mean.^2) / ENL + eps);
            filtered_linear = local_mean + K .* (linear_data - local_mean);
            
            final_sigma0_dB = 10 .* log10(filtered_linear);
            final_sigma0_dB(nan_mask) = NaN;
        else
            % --- 关闭滤波，保留原始定标数据 ---
            disp(['      -> 正在处理 (保留原始数据): ', imgFileNames{i}]);
            final_sigma0_dB = sigma0_dB;
            final_sigma0_dB(nan_mask) = NaN;
        end
        
        col_start = round((imgMeta(i).west - minLon) / dLon_pixel) + 1;
        row_start = round((maxLat - imgMeta(i).north) / dLat_pixel) + 1;
        col_end = col_start + imgMeta(i).samps - 1;
        row_end = row_start + imgMeta(i).lines - 1;
        
        sub_canvas = master_canvas(row_start:row_end, col_start:col_end);
        valid_pixels = ~isnan(final_sigma0_dB);
        sub_canvas(valid_pixels) = final_sigma0_dB(valid_pixels);
        master_canvas(row_start:row_end, col_start:col_end) = sub_canvas;
    end
    
    lon_vec = minLon + (0:total_cols-1) * dLon_pixel;
    lat_vec = maxLat - (0:total_rows-1) * dLat_pixel;
    
    if use_lee_filter
        disp('>>> SAR 影像镶嵌(滤波后)与地理网格构建完成。');
    else
        disp('>>> SAR 影像镶嵌(原始数据)与地理网格构建完成。');
    end
    img_path = imgPath; % 将获取到的路径赋值给函数的输出参数
end