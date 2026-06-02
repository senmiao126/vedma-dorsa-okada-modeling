% T11_Coulomb_style_figures.m
% Generate Coulomb 3.4-style map-view displacement figures for Vedma Dorsa Site 1
% Coulomb shows: (1) map-view color contours, (2) cross-section, (3) fault geometry overlay

out_root = 'C:\venus\venus_agent_claude_code\outputs';
fig_dir = fullfile(out_root, 'figures');
addpath('C:\venus\coulomb3402\okada_source_conversion');

% ---- Best-fit model parameters (T10 definitive) ----
theta = 23.5;
z_bottom = 28.5;
z_top = z_bottom - 15;
z_center = (z_top + z_bottom) / 2;
D_max = 1.784;
taper_w = sqrt(1 - (2*((1:5)'-0.5)/5 - 1).^2);
D_avg = D_max * mean(taper_w);

% Elastic parameters (same as Moruzzi/Coulomb)
E_GPa = 80;
nu = 0.25;
alpha = 1 / (2 * (1 - nu));

% Fault geometry (Coulomb convention)
% Fault is along-strike N-S direction (strike ≈ 0° in our E-W cross-section convention)
% For Coulomb: X is East, Y is North
strike_deg = 0;      % N-S striking fault
dip_deg = theta;     % dipping east
L_along_strike = 100; % half-length along strike (km)
V_ext = 15;           % vertical extent (km)
W_dip = V_ext / sind(theta); % down-dip width (km)

N_patches = 5;
dV = V_ext / N_patches;

% ---- Create 2D map-view grid (Coulomb style) ----
% Coulomb convention: X = East, Y = North
x_map = (-80:2:80)';    % cross-strike (East)
y_map = (-120:2:120)';  % along-strike (North)
nx = length(x_map);
ny = length(y_map);
[X_map, Y_map] = meshgrid(x_map, y_map);
X_flat = X_map(:);
Y_flat = Y_map(:);
Z_flat = zeros(size(X_flat));
n_pts = length(X_flat);

% ---- Compute 2D surface displacement ----
fprintf('Computing 2D displacement field (%d points)...\n', n_pts);
tic;

Uz_2d = zeros(n_pts, 1);
Ux_2d = zeros(n_pts, 1);
Uy_2d = zeros(n_pts, 1);

for ip = 1:N_patches
    z_i = z_top + (ip - 0.5) * dV;
    D_i = D_max * taper_w(ip);
    % Note: Okada_DC3D has AL1,AL2 = along-strike half-lengths, AW1,AW2 = down-dip half-widths
    % For Coulomb compatibility, AL1=AL2=L_half, AW1=AW2=dV/(2*sin(dip))
    AW_patch = dV / (2 * sind(theta));

    [UX, UY, UZ] = Okada_DC3D(alpha, X_flat, Y_flat, Z_flat, ...
        z_i, theta, L_along_strike, L_along_strike, AW_patch, AW_patch, ...
        0, D_i, 0);  % pure dip-slip (DISL2=D_i)
    Uz_2d = Uz_2d + UZ(:);
    Ux_2d = Ux_2d + UX(:);
    Uy_2d = Uy_2d + UY(:);
end

Uz_map = reshape(Uz_2d, [ny, nx]);
Ux_map = reshape(Ux_2d, [ny, nx]);
Uy_map = reshape(Uy_2d, [ny, nx]);
Uh_map = sqrt(Ux_map.^2 + Uy_map.^2);  % horizontal displacement magnitude

elapsed = toc;
fprintf('  Done in %.1f s.\n', elapsed);

% Fault surface trace (Coulomb convention: fault from [X1,Y1] to [X2,Y2])
% In our coordinate system: fault center is at (x=0, y=0), strike = 0° (N-S)
% The fault trace at surface (projected upward along dip) would be:
fault_trace_x = (0 - z_center) / tand(theta);  % x offset of fault center projected to surface
fault_x1 = fault_trace_x;
fault_y1 = -L_along_strike;
fault_x2 = fault_trace_x;
fault_y2 = +L_along_strike;

% Fault bottom projection
fault_bot_x1 = (z_bottom - z_center) / tand(theta);
fault_bot_x2 = fault_bot_x1;
% Fault top projection
fault_top_x1 = (z_top - z_center) / tand(theta);
fault_top_x2 = fault_top_x1;

fprintf('Fault surface trace at x = %.1f km\n', fault_trace_x);
fprintf('Fault bottom (z=%.1f km) projects to x = %.1f km\n', z_bottom, fault_bot_x1);
fprintf('Fault top (z=%.1f km) projects to x = %.1f km\n', z_top, fault_top_x1);

% ---- FIGURE 1: Map-view vertical displacement (Coulomb style) ----
figure('Position', [50, 50, 1200, 800], 'Color', 'w', 'Visible', 'off');

% Panel 1: Map-view Uz (vertical displacement)
ax1 = subplot(2, 2, 1);
pcolor(x_map, y_map, Uz_map);
shading interp;
hold on;
% Fault surface trace
plot([fault_x1, fault_x2], [fault_y1, fault_y2], 'k-', 'LineWidth', 3);
% Fault bottom edge projection (dashed)
plot([fault_bot_x1, fault_bot_x2], [-L_along_strike, L_along_strike], 'k--', 'LineWidth', 1.5);
% Fault top edge projection (dashed)
plot([fault_top_x1, fault_top_x2], [-L_along_strike, L_along_strike], 'k--', 'LineWidth', 1.5);
% Profile line (E-W cross section at y=0)
plot([-60, 60], [0, 0], 'r-', 'LineWidth', 2);
% Peak displacement marker
[max_Uz, idx_max] = max(Uz_2d);
plot(X_flat(idx_max), Y_flat(idx_max), 'rp', 'MarkerSize', 15, 'MarkerFaceColor', 'r');

cb = colorbar;
cb.Label.String = 'Vertical displacement U_z (km)';
cb.Label.FontSize = 12;
colormap(ax1, jet);

xlabel('East (km)', 'FontSize', 13);
ylabel('North (km)', 'FontSize', 13);
title(sprintf('Map View: Vertical Surface Displacement | U_z_{max}=%.4f km at (%.1f, %.1f)', ...
    max_Uz, X_flat(idx_max), Y_flat(idx_max)), 'FontSize', 13);
axis equal tight;
grid on;
text(55, 105, '(a)', 'FontSize', 14, 'FontWeight', 'bold');

% Panel 2: Map-view horizontal displacement
ax2 = subplot(2, 2, 2);
pcolor(x_map, y_map, Uh_map);
shading interp;
hold on;
% Displacement vectors (subsampled)
skip = 5;
quiver(X_map(1:skip:end, 1:skip:end), Y_map(1:skip:end, 1:skip:end), ...
    Ux_map(1:skip:end, 1:skip:end), Uy_map(1:skip:end, 1:skip:end), ...
    3, 'k', 'LineWidth', 0.8);
plot([fault_x1, fault_x2], [fault_y1, fault_y2], 'k-', 'LineWidth', 3);
plot([-60, 60], [0, 0], 'r-', 'LineWidth', 2);

cb = colorbar;
cb.Label.String = 'Horizontal displacement |U_h| (km)';
cb.Label.FontSize = 12;
colormap(ax2, hot);

xlabel('East (km)', 'FontSize', 13);
ylabel('North (km)', 'FontSize', 13);
title(sprintf('Map View: Horizontal Surface Displacement with Vectors'), 'FontSize', 13);
axis equal tight;
grid on;
text(55, 105, '(b)', 'FontSize', 14, 'FontWeight', 'bold');

% Panel 3: E-W cross-section (same as before, but in Coulomb style)
ax3 = subplot(2, 2, 3:4);

% Extract E-W profile at y=0
i_profile = find(abs(y_map) < 1, 1);
if isempty(i_profile)
    i_profile = round(ny/2);
end
Uz_profile = Uz_map(i_profile, :);
Ux_profile = Ux_map(i_profile, :);

% Observed profile
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;

plot(x_map, Uz_profile, '-', 'LineWidth', 2.5, 'Color', [0.85 0.2 0.2]);
hold on;
plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.2);

% FWHM
[Uz_pk, i_pk] = max(Uz_profile);
Y_pk = x_map(i_pk);
hm = Uz_pk / 2;
li = find(Uz_profile(1:i_pk) <= hm, 1, 'last');
if ~isempty(li)
    Y_l = interp1([Uz_profile(li), Uz_profile(li+1)], [x_map(li), x_map(li+1)], hm, 'linear');
    ri_rel = find(Uz_profile(i_pk:end) <= hm, 1, 'first');
    ri = i_pk + ri_rel - 1;
    Y_r = interp1([Uz_profile(ri-1), Uz_profile(ri)], [x_map(ri-1), x_map(ri)], hm, 'linear');
    FWHM_now = Y_r - Y_l;
    plot([Y_l, Y_r], [hm, hm], 'b-', 'LineWidth', 2.5);
end

xline(0, 'k--', 'LineWidth', 1.5);
plot(Y_pk, Uz_pk, 'ro', 'MarkerSize', 10, 'MarkerFaceColor', 'r');

xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Uplift (km)', 'FontSize', 13);
title({'E-W Cross-Section at y=0 | Comparison with Magellan DEM Observation', ...
    sprintf('\\theta=%.0f\\circ, z_{top}=%.0f km, z_{bottom}=%.0f km, D_{max}=%.3f km, D_{avg}=%.3f km', ...
    theta, z_top, z_bottom, D_max, D_avg)}, 'FontSize', 13);
legend({'5-patch taper model', 'Magellan DEM observation'}, 'Location', 'northeast', 'FontSize', 11);
grid on;
xlim([-50, 50]);

fname = fullfile(fig_dir, 'T11_Coulomb_style_map_view.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('\nSaved: %s\n', fname);

% ---- FIGURE 2: 3D perspective surface (Coulomb-like) ----
figure('Position', [50, 50, 1000, 800], 'Color', 'w', 'Visible', 'off');

surf(x_map, y_map, Uz_map, 'EdgeColor', 'none', 'FaceAlpha', 0.85);
hold on;
% Fault plane in 3D
fault_z_3d = linspace(z_top, z_bottom, 20)';
fault_x_3d = (fault_z_3d - z_center) / tand(theta);
fault_y_3d_top = -L_along_strike * ones(size(fault_z_3d));
fault_y_3d_bot = +L_along_strike * ones(size(fault_z_3d));

% Plot fault plane corners
FX = [min(fault_x_3d), max(fault_x_3d), max(fault_x_3d), min(fault_x_3d)];
FY = [-L_along_strike, -L_along_strike, L_along_strike, L_along_strike];
FZ = -[z_top, z_bottom, z_bottom, z_top];
fill3(FX, FY, FZ, 'r', 'FaceAlpha', 0.3, 'EdgeColor', 'r', 'LineWidth', 2);

% Surface trace
plot3([fault_x1, fault_x2], [fault_y1, fault_y2], [0, 0], 'k-', 'LineWidth', 3);

colormap(jet);
cb = colorbar;
cb.Label.String = 'U_z (km)';

xlabel('East (km)', 'FontSize', 13);
ylabel('North (km)', 'FontSize', 13);
zlabel('Uplift (km)', 'FontSize', 13);
title({'3D Perspective: Surface Displacement Field', ...
    sprintf('Vedma Dorsa Site 1 | \\theta=%.0f\\circ, D_{avg}=%.3f km', theta, D_avg)}, 'FontSize', 14);
view(-35, 30);
grid on;

fname = fullfile(fig_dir, 'T11_Coulomb_style_3D.png');
exportgraphics(gcf, fname, 'Resolution', 300);
fprintf('Saved: %s\n', fname);

% ---- Write Coulomb 3.4 input file for reference ----
coulomb_inp = fullfile(out_root, 'tables', 'T11_Vedma_Site1_Coulomb.inp');
fid = fopen(coulomb_inp, 'w');
fprintf(fid, 'Vedma Dorsa Site 1 - Best-fit Elliptical Taper Model\n');
fprintf(fid, 'theta=23.5 deg, z_top=13.5 km, z_bottom=28.5 km, D_max=1.784 km\n');
fprintf(fid, '#reg1=  0  #reg2=  0   #fixed=  1  sym=  1\n');
fprintf(fid, ' PR1=       %.3f      PR2=       %.3f    DEPTH=       %.1f\n', nu, nu, z_top);
fprintf(fid, '  E1=   %.6E   E2=   %.6E\n', E_GPa*1e4, E_GPa*1e4);  % Convert GPa to bars
fprintf(fid, 'XSYM=       .000     YSYM=       .000\n');
fprintf(fid, 'FRIC=          0.400\n');
fprintf(fid, 'S1DR=         89.900 S1DP=          0.000 S1IN=        100.000 S1GD=          0.000\n');
fprintf(fid, 'S2DR=         89.900 S2DP=         90.000 S2IN=         20.000 S2GD=          0.000\n');
fprintf(fid, 'S3DR=        179.900 S3DP=          0.000 S3IN=          0.000 S3GD=          0.000\n');
fprintf(fid, '\n');
fprintf(fid, '  #   X-start    Y-start     X-fin      Y-fin   Kode  rt.lat    reverse   dip angle     top      bot\n');
fprintf(fid, 'xxx xxxxxxxxxx xxxxxxxxxx xxxxxxxxxx xxxxxxxxxx xxx xxxxxxxxxx xxxxxxxxxx xxxxxxxxxx xxxxxxxxxx xxxxxxxxxx\n');
% Single fault (Coulomb uses a single rectangular fault; we approximate with 5 patches individually)
for ip = 1:N_patches
    zs = z_top + (ip-1)*dV;
    ze = z_top + ip*dV;
    xs = (zs - z_center) / tand(theta);
    xe = (ze - z_center) / tand(theta);
    xc = (xs + xe) / 2;  % center x
    D_i = D_max * taper_w(ip);
    fprintf(fid, '  1   %10.2f %10.2f %10.2f %10.2f 100     0.0000   %10.4f    %10.2f    %10.2f   %10.2f    patch-%d\n', ...
        xc, -L_along_strike, xc, L_along_strike, D_i, theta, zs, ze, ip);
end
fprintf(fid, '\n');
fprintf(fid, '    Grid Parameters\n');
fprintf(fid, '  1  ----------------------------  Start-x =    -100.0000000\n');
fprintf(fid, '  2  ----------------------------  Start-y =    -150.0000000\n');
fprintf(fid, '  3  --------------------------   Finish-x =     100.0100021\n');
fprintf(fid, '  4  --------------------------   Finish-y =     150.0100021\n');
fprintf(fid, '  5  ------------------------  x-increment =        2.0000000\n');
fprintf(fid, '  6  ------------------------  y-increment =        2.0000000\n');
fprintf(fid, '     Size Parameters\n');
fprintf(fid, '  1  --------------------------  Plot size =        1.0000000\n');
fprintf(fid, '  2  --------------  Shade/Color increment =        0.0500000\n');
fprintf(fid, '  3  ------  Exaggeration for disp.& dist. =    10000.0000000\n');
fprintf(fid, '\n');
fprintf(fid, '     Cross section default\n');
fprintf(fid, '  1  ----------------------------  Start-x =      -50.0000000\n');
fprintf(fid, '  2  ----------------------------  Start-y =        0.0000000\n');
fprintf(fid, '  3  --------------------------   Finish-x =       50.0000000\n');
fprintf(fid, '  4  --------------------------   Finish-y =        0.0000000\n');
fprintf(fid, '  5  ------------------  Distant-increment =        1.0000000\n');
fprintf(fid, '  6  ----------------------------  Z-depth =      -40.0000000\n');
fprintf(fid, '  7  ------------------------  Z-increment =        1.0000000\n');
fclose(fid);
fprintf('Coulomb input file saved: %s\n', coulomb_inp);

quit;
