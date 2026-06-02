% T11_keyframe_figures.m  (V2 — improved layout)
% Generate clean keyframe images for group meeting PPT
% Fixes V2:
%   - Taller figure (850 px) to prevent title/label overlap, no sgtitle
%   - Left panel: clean subsurface model schematic (fault + deformation)
%   - Right panel: surface uplift profile
% Key frames: initial -> 25% -> 50% -> 75% -> 100% -> +observation -> +diagnostics

out_root = 'C:\venus\venus_agent_claude_code\outputs';
fig_dir = fullfile(out_root, 'figures');
addpath('C:\venus\coulomb3402\okada_source_conversion');

% ---- Best-fit model parameters ----
theta   = 23.5;
z_bottom = 28.5;
z_top   = 13.5;
z_center = (z_top + z_bottom) / 2;
D_max   = 1.784;
taper_w = sqrt(1 - (2*((1:5)'-0.5)/5 - 1).^2);
D_avg   = D_max * mean(taper_w);
D_patch = D_max * taper_w;

% Observed diagnostics
Rg_obs   = 1.811;
FWHM_obs = 20.71;
Yp_obs   = 5.85;

% ---- Okada setup ----
alpha   = 1 / (2 * (1 - 0.25));
N_patches = 5;
L_half  = 100;
dip_rad = theta * pi / 180;
dV      = 15 / N_patches;
w_patch = dV / sin(dip_rad);
AW      = w_patch / 2;

% Computation grid for profile
dx_profile = 0.25;
x_comp = (-60:dx_profile:60)';
n_comp = length(x_comp);
X_ok = zeros(n_comp, 1);
Y_ok = x_comp;
Z_ok = zeros(n_comp, 1);

% ---- Pre-compute D=1 uplift ----
fprintf('Pre-computing D=1 uplift...\n');
Uz_D1_patches = zeros(n_comp, N_patches);
for ip = 1:N_patches
    z_i = z_top + (ip - 0.5) * dV;
    [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
        z_i, theta, L_half, L_half, AW, AW, 0, 1.0, 0);
    Uz_D1_patches(:, ip) = UZ_i(:);
end
Uz_D1_total = Uz_D1_patches * taper_w;

% ---- Load observed profile ----
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;

% ---- Pre-compute cross-section geometry ----
fault_z_line = linspace(z_top, z_bottom, 100)';
fault_x_line = (fault_z_line - z_center) / tand(theta);

patch_x_start = zeros(N_patches, 1);
patch_x_end   = zeros(N_patches, 1);
patch_z_mid   = zeros(N_patches, 1);
patch_x_mid   = zeros(N_patches, 1);
for ip = 1:N_patches
    zs = z_top + (ip-1) * dV;
    ze = z_top + ip * dV;
    patch_x_start(ip) = (zs - z_center) / tand(theta);
    patch_x_end(ip)   = (ze - z_center) / tand(theta);
    patch_z_mid(ip)   = (zs + ze) / 2;
    patch_x_mid(ip)   = (patch_x_start(ip) + patch_x_end(ip)) / 2;
end

% ---- Key frames definition ----
frames = struct();

frames(1).name     = '01_initial';
frames(1).title    = 'Initial State — D = 0';
frames(1).D        = 0;
frames(1).show_obs = false;
frames(1).show_diag = false;

frames(2).name     = '02_slip_25pct';
frames(2).title    = sprintf('D = %.2f km (25%% of max)', 0.25 * D_max);
frames(2).D        = 0.25 * D_max;
frames(2).show_obs = false;
frames(2).show_diag = false;

frames(3).name     = '03_slip_50pct';
frames(3).title    = sprintf('D = %.2f km (50%% of max)', 0.50 * D_max);
frames(3).D        = 0.50 * D_max;
frames(3).show_obs = false;
frames(3).show_diag = false;

frames(4).name     = '04_slip_75pct';
frames(4).title    = sprintf('D = %.2f km (75%% of max)', 0.75 * D_max);
frames(4).D        = 0.75 * D_max;
frames(4).show_obs = false;
frames(4).show_diag = false;

frames(5).name     = '05_full_slip';
frames(5).title    = sprintf('Full Slip — D_{max}=%.2f, D_{avg}=%.2f km', D_max, D_avg);
frames(5).D        = D_max;
frames(5).show_obs = false;
frames(5).show_diag = false;

frames(6).name     = '06_with_observation';
frames(6).title    = 'Model vs Magellan DEM Observation';
frames(6).D        = D_max;
frames(6).show_obs = true;
frames(6).show_diag = false;

frames(7).name     = '07_with_diagnostics';
frames(7).title    = 'Diagnostic Analysis — FWHM, Y_{peak}, R_g';
frames(7).D        = D_max;
frames(7).show_obs = true;
frames(7).show_diag = true;

n_frames = length(frames);

% ---- Color setup ----
cmap = autumn(256);
ve   = 15;  % vertical exaggeration for cross-section surface deformation

fprintf('Generating %d keyframe figures...\n', n_frames);

for i_frame = 1:n_frames
    fr = frames(i_frame);
    D_current = fr.D;

    % Current uplift
    Uz_current = Uz_D1_total * D_current;
    [Uz_peak, i_peak] = max(Uz_current);
    Y_peak_current = x_comp(i_peak);

    % ---- Create figure (taller: 850 px to avoid overlap) ----
    fig = figure('Position', [50, 50, 1600, 850], 'Color', 'w', 'Visible', 'off');

    % ============================================================
    %  LEFT PANEL: Subsurface Model Cross-Section
    %  Shows the fault geometry that PRODUCES the surface uplift
    % ============================================================
    ax_left = axes('Position', [0.07, 0.16, 0.50, 0.76]);
    hold on;

    % --- Reference surface (flat) ---
    plot([-55, 55], [0, 0], 'k-', 'LineWidth', 2.0);

    % --- Deformed surface (VE exaggerated) ---
    % Uz > 0 = uplift -> above reference surface
    % In geological convention (depth positive down): above surface = negative y
    surface_y = -Uz_current * ve;

    % Fill uplift region (between deformed surface and reference)
    x_fill = [x_comp; flipud(x_comp)];
    y_fill = [surface_y; zeros(n_comp, 1)];
    fill(x_fill, y_fill, [0.82 0.82 0.88], 'EdgeColor', 'none', 'FaceAlpha', 0.55);

    % Deformed surface outline
    plot(x_comp, surface_y, '-', 'LineWidth', 2.2, 'Color', [0.75 0.15 0.15]);

    % --- Surface label ---
    text(-53, -1.0, 'SURFACE', 'FontSize', 11, 'Color', [0.2 0.2 0.2], 'FontWeight', 'bold');
    text(-53, -2.2, sprintf('(VE = %dx)', ve), 'FontSize', 8, 'Color', [0.5 0.5 0.5]);

    % --- Fault plane ---
    plot(fault_x_line, fault_z_line, 'k-', 'LineWidth', 2.5);

    % --- Colored fault patches (slip distribution) ---
    patch_slips = D_current * taper_w;
    max_slip_plot = max(patch_slips);

    for ip = 1:N_patches
        if max_slip_plot > 0.001
            c_idx = max(1, round(patch_slips(ip) / max_slip_plot * 255));
        else
            c_idx = 1;
        end
        lw = 6 + 12 * (patch_slips(ip) / max(1e-6, max_slip_plot));
        patch_z_seg = linspace(z_top + (ip-1)*dV, z_top + ip*dV, 30)';
        patch_x_seg = (patch_z_seg - z_center) / tand(theta);
        plot(patch_x_seg, patch_z_seg, '-', 'LineWidth', lw, 'Color', cmap(c_idx, :));
    end

    % --- Slip arrows (reverse fault: hanging wall moves up-dip) ---
    if max_slip_plot > 0.01
        for ip = 1:N_patches
            arrow_len = 9 * (patch_slips(ip) / max(1e-6, max_slip_plot));
            % HW moves up relative to FW: up-dip direction = (+cosθ, -sinθ) in our coordinates
            dx =  arrow_len * cosd(theta);
            dz = -arrow_len * sind(theta);
            quiver(patch_x_mid(ip), patch_z_mid(ip), dx, dz, 0, 'r', ...
                'LineWidth', 2.0, 'MaxHeadSize', 0.55);
        end
    end

    % --- Slip amount labels on patches ---
    if max_slip_plot > 0.05
        for ip = 1:N_patches
            text(patch_x_mid(ip) + 3.5, patch_z_mid(ip) + 1.0, ...
                sprintf('D=%.2f', patch_slips(ip)), ...
                'FontSize', 8, 'Color', 'r', 'FontWeight', 'bold');
        end
    end

    % --- Depth reference dashed lines (fault edges -> surface) ---
    plot([fault_x_line(1),   fault_x_line(1)],   [0, z_top],    'k:', 'LineWidth', 0.9);
    plot([fault_x_line(end), fault_x_line(end)], [0, z_bottom], 'k:', 'LineWidth', 0.9);

    % --- Depth annotations ---
    text(fault_x_line(1) + 2.5, z_top - 0.6, ...
        sprintf('z_{top} = %.1f km', z_top), ...
        'FontSize', 10, 'Color', [0.1 0.2 0.7], 'FontWeight', 'bold');
    text(fault_x_line(end) + 2.5, z_bottom - 0.6, ...
        sprintf('z_{bottom} = %.1f km', z_bottom), ...
        'FontSize', 10, 'Color', [0.1 0.2 0.7], 'FontWeight', 'bold');

    % --- Dip angle annotation ---
    text_x = (fault_x_line(1) + fault_x_line(end)) / 2 - 24;
    text_z = (z_top + z_bottom) / 2;
    text(text_x, text_z, sprintf('\\theta = %.1f\\circ', theta), ...
        'FontSize', 14, 'Color', [0.1 0.2 0.7], 'FontWeight', 'bold', ...
        'Rotation', -theta);

    % --- Hanging Wall / Footwall labels ---
    % Fault dips east (right), so HW is above-right of fault, FW below-left
    hw_x = fault_x_line(round(end/2)) + 15;
    hw_z = fault_z_line(round(end/2)) - 5;
    text(hw_x, hw_z, 'HANGING WALL', 'FontSize', 11, 'Color', [0.6 0.2 0.2], ...
        'FontWeight', 'bold', 'HorizontalAlignment', 'center');
    text(hw_x, hw_z + 3, '(up-dip slip)', 'FontSize', 9, 'Color', [0.6 0.2 0.2], ...
        'HorizontalAlignment', 'center');

    fw_x = fault_x_line(round(end/2)) - 12;
    fw_z = fault_z_line(round(end/2)) + 5;
    text(fw_x, fw_z, 'FOOTWALL', 'FontSize', 11, 'Color', [0.1 0.1 0.6], ...
        'FontWeight', 'bold', 'HorizontalAlignment', 'center');

    % --- Blind zone indicator (arrow from fault tip to surface) ---
    mid_surface_x = fault_x_line(1);
    plot([mid_surface_x, mid_surface_x], [z_top - 2, 1], 'b--', 'LineWidth', 1.0);
    text(mid_surface_x + 2, z_top/2, 'Blind', 'FontSize', 9, 'Color', [0.2 0.2 0.6], ...
        'FontWeight', 'bold');
    text(mid_surface_x + 2, z_top/2 - 2, 'zone', 'FontSize', 9, 'Color', [0.2 0.2 0.6], ...
        'FontWeight', 'bold');

    % --- Status bar at bottom ---
    if D_current < 0.01
        status = 'Initial undeformed state — no slip on fault';
    elseif D_current < D_max * 0.99
        status = sprintf('Slip accumulating: D = %.2f / %.2f km (%.0f%%)', ...
            D_current, D_max, 100 * D_current / D_max);
    else
        status = sprintf('Full slip achieved: D_{max} = %.2f km  |  D_{avg} = %.2f km', D_max, D_avg);
    end
    text(0, z_bottom + 4.5, status, 'FontSize', 10, 'Color', [0.6 0.1 0.1], ...
        'FontWeight', 'bold', 'HorizontalAlignment', 'center');

    % --- Taper note (small, bottom-right) ---
    if D_current > 0.1
        text(40, z_bottom + 4.0, ...
            '$D(s) = D_{\rm max} \cdot \sqrt{\,1 - (2s/W - 1)^2\,}$', ...
            'FontSize', 9, 'Color', [0.4 0.25 0.25], ...
            'HorizontalAlignment', 'right', 'Interpreter', 'latex');
    end

    xlabel('Cross-strike Distance (km)', 'FontSize', 12);
    ylabel('Depth (km)', 'FontSize', 12);
    set(gca, 'YDir', 'reverse');   % Depth increases downward
    grid on;
    xlim([-55, 55]);
    ylim([-5, z_bottom + 6]);

    title(sprintf('Subsurface Model | Blind Thrust Fault, \\theta=%.1f\\circ, z_{top}=%.1f km, z_{bottom}=%.1f km', ...
        theta, z_top, z_bottom), 'FontSize', 13, 'FontWeight', 'bold');

    % ============================================================
    %  RIGHT PANEL: Surface Uplift Profile
    %  Shows the RESULT of the model: the surface uplift curve
    % ============================================================
    ax_right = axes('Position', [0.61, 0.16, 0.36, 0.76]);
    hold on;

    % Model uplift profile
    h_model = plot(x_comp, Uz_current, '-', 'LineWidth', 2.5, 'Color', [0.85 0.15 0.15]);

    % Observed profile
    if fr.show_obs
        h_obs = plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.2);
    end

    % Fault surface projection (x=0 reference)
    xline(0, 'k--', 'LineWidth', 1.2);

    % --- Diagnostics ---
    if fr.show_diag && Uz_peak > 0.01
        % FWHM
        hm = Uz_peak / 2;
        li = find(Uz_current(1:i_peak) <= hm, 1, 'last');
        if ~isempty(li) && li < i_peak
            Y_l = interp1([Uz_current(li), Uz_current(li+1)], ...
                [x_comp(li), x_comp(li+1)], hm, 'linear');
            ri_rel = find(Uz_current(i_peak:end) <= hm, 1, 'first');
            if ~isempty(ri_rel)
                ri = i_peak + ri_rel - 1;
                if ri > i_peak && ri <= n_comp
                    Y_r = interp1([Uz_current(ri-1), Uz_current(ri)], ...
                        [x_comp(ri-1), x_comp(ri)], hm, 'linear');
                    FWHM_now = Y_r - Y_l;

                    plot([Y_l, Y_r], [hm, hm], 'b-', 'LineWidth', 2.5);
                    plot([Y_l, Y_l], [0, hm], 'b:', 'LineWidth', 1);
                    plot([Y_r, Y_r], [0, hm], 'b:', 'LineWidth', 1);
                    text((Y_l+Y_r)/2, hm + 0.03, sprintf('FWHM = %.1f km', FWHM_now), ...
                        'HorizontalAlignment', 'center', 'FontSize', 11, ...
                        'Color', 'b', 'FontWeight', 'bold');
                end
            end
        end

        % Y_peak marker
        plot(Y_peak_current, Uz_peak, 'ro', 'MarkerSize', 12, ...
            'MarkerFaceColor', 'r', 'LineWidth', 1.5);
        text(Y_peak_current + 3, Uz_peak + 0.02, ...
            sprintf('Y_{peak} = %+.1f km', Y_peak_current), ...
            'FontSize', 11, 'Color', 'r', 'FontWeight', 'bold');

        % Forelimb / Backlimb
        text(Y_peak_current + 1.5, Uz_peak * 0.72, 'FORELIMB', 'FontSize', 10, ...
            'Color', [0.6 0.1 0.1], 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        text(Y_peak_current - 12, Uz_peak * 0.72, 'BACKLIMB', 'FontSize', 10, ...
            'Color', [0.1 0.1 0.6], 'FontWeight', 'bold', 'HorizontalAlignment', 'center');

        % R_g
        dUz = gradient(Uz_current, dx_profile);
        g_pos = max(dUz);
        g_neg = abs(min(dUz));
        g_fore = max(g_pos, g_neg);
        g_back = min(g_pos, g_neg);
        Rg_now = g_fore / max(g_back, 1e-12);
        text(-43, max(Uz_obs) * 1.18, ...
            sprintf('R_g = %.2f  (obs: %.2f)', Rg_now, Rg_obs), ...
            'FontSize', 11, 'Color', [0.3 0.3 0.3], 'FontWeight', 'bold');
    end

    % Slip progress info (top-left of panel)
    if D_current > 0.01
        text(-43, max(Uz_obs) * 1.30, ...
            sprintf('D = %.2f / %.2f km', D_current, D_max), ...
            'FontSize', 11, 'Color', [0.6 0.2 0.2], 'FontWeight', 'bold');
    else
        text(-43, max(Uz_obs) * 1.30, 'D = 0 (initial)', ...
            'FontSize', 11, 'Color', [0.6 0.2 0.2], 'FontWeight', 'bold');
    end

    xlabel('Cross-strike Distance (km)', 'FontSize', 12);
    ylabel('Uplift (km)', 'FontSize', 12);

    % Right-panel title
    title(sprintf('Surface Uplift Profile | %s', fr.title), 'FontSize', 13, 'FontWeight', 'bold');

    if fr.show_obs
        legend([h_model, h_obs], ...
            {'5-Patch Elliptical Taper Model', 'Magellan DEM Observation'}, ...
            'Location', 'northeast', 'FontSize', 10);
    else
        legend(h_model, {'5-Patch Elliptical Taper Model'}, ...
            'Location', 'northeast', 'FontSize', 10);
    end

    grid on;
    xlim([-50, 50]);
    ylim([0, max(Uz_obs) * 1.38]);

    % ---- Add panel labels (a), (b) ----
    annotation('textbox', [0.055, 0.935, 0.04, 0.04], 'String', '(a)', ...
        'FontSize', 15, 'FontWeight', 'bold', 'EdgeColor', 'none');
    annotation('textbox', [0.595, 0.935, 0.04, 0.04], 'String', '(b)', ...
        'FontSize', 15, 'FontWeight', 'bold', 'EdgeColor', 'none');

    % ---- Save ----
    fname = fullfile(fig_dir, sprintf('T11_keyframe_%s.png', fr.name));
    exportgraphics(fig, fname, 'Resolution', 300);
    fprintf('  [%d/%d] Saved: %s\n', i_frame, n_frames, fname);

    close(fig);
end

fprintf('\nAll %d keyframe figures generated.\n', n_frames);
quit;
