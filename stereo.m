function sar_location_error_demo()
    % 演示地形高度如何误导雷达对波束位置的判断
    fig = figure('Name', '地形高度导致的波束指向判断误差', 'Position', [100, 100, 900, 500]);

    % 初始参数
    radar_pos = [0, 10]; % 雷达坐标
    
    % 创建绘图区
    ax = axes('Parent', fig);
    hold on; grid on; axis equal;
    xlim([-2, 15]); ylim([-2, 12]);
    title('拖动滑块改变山体高度，观察处理器预判的“伪位置”');
    xlabel('距离'); ylabel('高度');

    % 绘制天线波束范围 (示意)
    fill([-0.2, 15, 15], [10, 2, 8], [1 1 0.8], 'EdgeColor', 'none', 'DisplayName', '天线波束范围');
    plot([0, 15], [10, 5], 'y--', 'LineWidth', 2, 'DisplayName', '波束中心线');

    % 初始化山体
    h_slider = uicontrol('Style', 'slider', 'Min', 0, 'Max', 6, 'Value', 0, ...
                        'Position', [350, 20, 200, 20], 'Callback', @update_plot);
    uicontrol('Style', 'text', 'Position', [350, 45, 200, 20], 'String', '调整真实地形高度');

    update_plot(h_slider, []);

    function update_plot(source, ~)
        h_real = source.Value;
        cla(ax);
        
        % 重新绘制背景
        fill([-0.2, 15, 15], [10, 2, 8], [1 1 0.8], 'EdgeColor', 'none', 'HandleVisibility', 'off');
        plot([0, 15], [10, 5], 'y--', 'LineWidth', 2, 'HandleVisibility', 'off');
        plot(radar_pos(1), radar_pos(2), 'ro', 'MarkerSize', 10, 'LineWidth', 2);
        
        % 1. 真实山体位置 (在边缘)
        real_x = 10;
        plot(real_x, h_real, 'k^', 'MarkerSize', 15, 'LineWidth', 2, 'DisplayName', '真实山体');
        R_actual = sqrt((real_x - radar_pos(1))^2 + (h_real - radar_pos(2))^2);
        
        % 绘制实际雷达波路径
        line([radar_pos(1), real_x], [radar_pos(2), h_real], 'Color', 'blue', 'LineStyle', '-');

        % 2. 处理器根据错误模型(高度=0)推算出的“伪位置”
        % 处理器只知道距离 R_actual，它假设高度是 0，计算出的投影位置是 x_pseudo
        x_pseudo = sqrt(R_actual^2 - radar_pos(2)^2);
        
        if isreal(x_pseudo)
            plot(x_pseudo, 0, 'rx', 'MarkerSize', 12, 'LineWidth', 2, 'DisplayName', '处理器误以为的位置');
            line([radar_pos(1), x_pseudo], [radar_pos(2), 0], 'Color', 'red', 'LineStyle', '--');
            
            % 标注逻辑
            if h_real > 0
                text(2, 2, sprintf('高度增加 -> 距离变短\n处理器以为目标移动到了中心(红X处)'), 'Color', 'red', 'FontSize', 10);
            end
        end
        
        legend('Location', 'northeast');
    end
end