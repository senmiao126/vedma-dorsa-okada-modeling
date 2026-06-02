% 1. 准备数据
[X, Y] = meshgrid(-3:0.1:3);
Z = peaks(X, Y);

% 2. 创建图形窗口并设置纯白背景
figure('Color', 'w'); 

% 3. 定义并计算纯蓝色 (天蓝色) RGB比例 [135, 206, 235]/255
sky_blue_rgb = [135, 206, 235] / 255; 

% 4. 绘制带有底部等高线的三维曲面图
h = surfc(X, Y, Z);

% 5. 颜色与网格样式修改 (关键修改点)

% h(1) 是 3D 曲面对象
% 设置曲面为纯蓝色，去掉高度颜色映射
h(1).FaceColor = sky_blue_rgb; 
h(1).FaceAlpha = 0.9; % 保持较高的不透明度，使颜色饱满

% 设置曲面网格线为黑色
h(1).EdgeColor = 'k'; % 'k' 是黑色的简写
h(1).EdgeAlpha = 0.5; % 提高网格线清晰度，增加卡通质感

% h(2) 是底部的等高线对象
% 美化底部的等高线，让它们和曲面拉开距离
z_offset = min(Z(:)) - 3; 
h(2).ZLocation = z_offset; 
h(2).LineWidth = 1.0; % 稍加粗，更清晰

% 6. 视角与光照
view(-45, 30);      % 调整视角
lighting gouraud;   % 设置平滑渲染

% 7. 隐藏坐标轴
axis off; 
grid off;

% 8. 增加外围虚线框 (可选，增强示意图感)
hold on;
x_box = [-3, 3, 3, -3, -3];
y_box = [-3, -3, 3, 3, -3];
z_box = [z_offset, z_offset, z_offset, z_offset, z_offset];