% T11: Forward modeling animation — blind thrust fault deformation process
% Generates an animated GIF for group meeting presentation
% Shows: fault geometry → slip accumulation → surface uplift → comparison with observations

out_root = 'C:\venus\venus_agent_claude_code\outputs';
addpath('C:\venus\coulomb3402\okada_source_conversion');

% ---- Best-fit model parameters (T10 definitive) ----
theta = 23.5;
z_bottom = 28.5;
z_top = z_bottom - 15;
z_center = (z_top + z_bottom) / 2;
D_max = 1.784;
taper_w = sqrt(1 - (2*((1:5)' - 0.5)/5 - 1).^2);  % [0.6000, 0.9165, 1.0000, 0.9165, 0.6000]
D_avg = D_max * mean(taper_w);  % 1.439 km

% Observed diagnostics
Rg_obs = 1.811;
FWHM_obs = 20.71;
Yp_obs = 5.85;
S_obs = 18.78;

% ---- Okada setup ----
alpha = 1 / (2 * (1 - 0.25));
N_patches = 5;
L_half = 100;
dip_rad = theta * pi / 180;
dV = 15 / N_patches;
w_patch = dV / sin(dip_rad);
AW = w_patch / 2;

% Computation grid
x_comp = (-60:0.25:60)';
n_comp = length(x_comp);
X_ok = zeros(n_comp, 1);
Y_ok = x_comp;
Z_ok = zeros(n_comp, 1);

% ---- Pre-compute D=1 uplift for each patch ----
fprintf('Pre-computing D=1 uplift for each patch...\n');
tic;
Uz_per_patch_D1 = zeros(n_comp, N_patches);
for ip = 1:N_patches
    z_i = z_top + (ip - 0.5) * dV;
    [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
        z_i, theta, L_half, L_half, AW, AW, 0, 1.0, 0);
    Uz_per_patch_D1(:, ip) = UZ_i(:);
end
fprintf('  Done in %.1f s.\n', toc);

% Total D=1 uplift
Uz_D1_total = Uz_per_patch_D1 * taper_w;

% ---- Load observed profile ----
S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;

% ---- Animation parameters ----
n_frames = 100;
fps = 6;  % frames per second for GIF

% Frame sequence:
%   1-10:  Show fault geometry, no slip (hold)
%   11-65: D linearly increases from 0 to D_max (55 frames)
%   66-80: Hold at full D_max (15 frames)
%   81-90: Observed profile overlay fades in
%   91-100: Diagnostics annotated, final hold

D_seq = zeros(1, n_frames);
D_seq(11:65) = linspace(0, D_max, 55);
D_seq(66:100) = D_max;

obs_alpha = zeros(1, n_frames);
obs_alpha(81:90) = linspace(0, 1, 10);
obs_alpha(91:100) = 1;

show_diag = zeros(1, n_frames);
show_diag(91:100) = 1;

% ---- Create figure ----
fig = figure('Position', [50, 50, 1400, 800], 'Color', 'w', 'Visible', 'off');

% Pre-compute cross-section geometry
fault_x_top = (z_top - z_center) / tand(theta);
fault_x_bottom = (z_bottom - z_center) / tand(theta);
fault_z_plot = linspace(z_top, z_bottom, 100)';
fault_x_plot = (fault_z_plot - z_center) / tand(theta);

% Patch segment endpoints for colored fault segments
patch_x_start = zeros(N_patches, 1);
patch_x_end = zeros(N_patches, 1);
patch_z_mid = zeros(N_patches, 1);
patch_x_mid = zeros(N_patches, 1);
for ip = 1:N_patches
    zs = z_top + (ip-1) * dV;
    ze = z_top + ip * dV;
    patch_x_start(ip) = (zs - z_center) / tand(theta);
    patch_x_end(ip) = (ze - z_center) / tand(theta);
    patch_z_mid(ip) = (zs + ze) / 2;
    patch_x_mid(ip) = (patch_x_start(ip) + patch_x_end(ip)) / 2;
end

% Compute vertical exaggeration surface for cross-section
% Surface uplift at 15× vertical exaggeration for visibility in cross-section
ve_surface = 15;

fprintf('Rendering %d frames...\n', n_frames);
tic;

for i_frame = 1:n_frames
    clf;
    D_current = D_seq(i_frame);

    % Current uplift
    Uz_current = Uz_D1_total * D_current;
    [Uz_peak, i_peak] = max(Uz_current);
    Y_peak_current = x_comp(i_peak);

    % ---- PANEL 1: Surface Profile (top 45%) ----
    ax1 = subplot(2, 1, 1);
    set(ax1, 'Position', [0.08, 0.52, 0.88, 0.43]);

    % Model profile
    h_model = plot(x_comp, Uz_current, '-', 'LineWidth', 2.5, 'Color', [0.85 0.2 0.2]);
    hold on;

    % Observed profile (fade in at end)
    if obs_alpha(i_frame) > 0
        h_obs = plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.2);
        h_obs.Color(4) = obs_alpha(i_frame);
    end

    % Fault trace projection
    xline(0, 'k--', 'LineWidth', 1.2);

    % Diagnostics (appear at end)
    if show_diag(i_frame) && Uz_peak > 0
        % FWHM
        hm = Uz_peak / 2;
        li = find(Uz_current(1:i_peak) <= hm, 1, 'last');
        if ~isempty(li) && li < i_peak
            Y_l = interp1([Uz_current(li), Uz_current(li+1)], [x_comp(li), x_comp(li+1)], hm, 'linear');
            ri_rel = find(Uz_current(i_peak:end) <= hm, 1, 'first');
            if ~isempty(ri_rel)
                ri = i_peak + ri_rel - 1;
                if ri <= n_comp && ri > i_peak
                    Y_r = interp1([Uz_current(ri-1), Uz_current(ri)], [x_comp(ri-1), x_comp(ri)], hm, 'linear');
                    FWHM_now = Y_r - Y_l;
                    plot([Y_l, Y_r], [hm, hm], 'b-', 'LineWidth', 2.5);
                    plot([Y_l, Y_l], [0, hm], 'b:', 'LineWidth', 1);
                    plot([Y_r, Y_r], [0, hm], 'b:', 'LineWidth', 1);
                    text((Y_l+Y_r)/2, hm + 0.03, sprintf('FWHM = %.1f km', FWHM_now), ...
                        'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', 'b', 'FontWeight', 'bold');
                end
            end
        end

        % Y_peak
        plot(Y_peak_current, Uz_peak, 'ro', 'MarkerSize', 10, 'MarkerFaceColor', 'r', 'LineWidth', 1.5);
        text(Y_peak_current + 2, Uz_peak + 0.02, sprintf('Y_{peak}=%+.1f km', Y_peak_current), ...
            'FontSize', 10, 'Color', 'r', 'FontWeight', 'bold');

        % Forelimb/backlimb labels
        text(Y_peak_current + 1, Uz_peak*0.7, 'FORELIMB', 'FontSize', 9, ...
            'Color', [0.6 0.1 0.1], 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        text(Y_peak_current - 10, Uz_peak*0.7, 'BACKLIMB', 'FontSize', 9, ...
            'Color', [0.1 0.1 0.6], 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
    end

    % Slip progress indicator
    if D_current > 0 && D_current < D_max
        text(-45, max(Uz_obs)*1.1, sprintf('Slip: %.2f / %.2f km (%.0f%%)', ...
            D_current, D_max, 100*D_current/D_max), ...
            'FontSize', 10, 'Color', [0.5 0.2 0.2], 'FontWeight', 'bold');
    elseif D_current >= D_max && obs_alpha(i_frame) < 1
        text(-45, max(Uz_obs)*1.1, sprintf('D_{max} = %.2f km  |  D_{avg} = %.2f km', D_max, D_avg), ...
            'FontSize', 10, 'Color', [0.5 0.2 0.2], 'FontWeight', 'bold');
    end

    xlabel('Cross-strike distance (km)', 'FontSize', 12);
    ylabel('Uplift (km)', 'FontSize', 12);
    title(sprintf('Surface Uplift Profile  |  Vedma Dorsa Site 1  |  \\theta=%.0f\\circ, z_{top}=%.0f km, z_{bottom}=%.0f km', ...
        theta, z_top, z_bottom), 'FontSize', 13);
    if obs_alpha(i_frame) > 0
        legend([h_model, h_obs], {'5-patch taper model', 'Magellan DEM observation'}, ...
            'Location', 'northeast', 'FontSize', 10);
    end
    grid on;
    xlim([-50, 50]);
    ylim([0, max(Uz_obs)*1.25]);

    % ---- PANEL 2: Cross-Section (bottom 50%) ----
    ax2 = subplot(2, 1, 2);
    set(ax2, 'Position', [0.08, 0.05, 0.88, 0.42]);

    % Surface line (with exaggerated vertical deformation)
    surface_base = zeros(size(x_comp));
    surface_deformed = surface_base + Uz_current * ve_surface;

    % Fill between surface and reference
    x_fill = [x_comp; flipud(x_comp)];
    y_fill = [surface_deformed; flipud(surface_base)];
    fill(x_fill, y_fill, [0.85 0.85 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.5);
    hold on;

    % Flat reference surface
    plot([-60, 60], [0, 0], 'k-', 'LineWidth', 1);

    % Deformed surface outline
    plot(x_comp, surface_deformed, '-', 'LineWidth', 1.5, 'Color', [0.6 0.2 0.2]);

    % Surface annotation
    text(-52, -1, 'SURFACE', 'FontSize', 9, 'Color', [0.3 0.3 0.3], 'FontWeight', 'bold');
    text(-52, ve_surface * max(Uz_current) + 0.5, sprintf('VE = %dx', ve_surface), ...
        'FontSize', 8, 'Color', [0.5 0.5 0.5]);

    % Draw fault patches (colored by slip)
    cmap = autumn(256);
    patch_slips = D_current * taper_w;
    max_slip_plot = max(patch_slips);

    for ip = 1:N_patches
        if max_slip_plot > 0
            c_idx = max(1, round(patch_slips(ip) / max_slip_plot * 255));
        else
            c_idx = 1;
        end
        line_width = 4 + 8 * (patch_slips(ip) / max(1e-6, max_slip_plot));
        plot([patch_x_start(ip), patch_x_end(ip)], [-patch_z_mid(ip)-dV/2, -patch_z_mid(ip)+dV/2], ...
            '-', 'LineWidth', line_width, 'Color', cmap(c_idx, :));

        % Slip label at patch center
        if patch_slips(ip) > 0.05
            text(patch_x_mid(ip) + 3, -patch_z_mid(ip), sprintf('D=%.2f', patch_slips(ip)), ...
                'FontSize', 7, 'Color', 'r');
        end
    end

    % Draw fault plane outline
    plot(fault_x_plot, -fault_z_plot, 'k-', 'LineWidth', 1.5);

    % Slip direction arrows on each patch (quiver)
    if max_slip_plot > 0
        for ip = 1:N_patches
            arrow_scale = 10 * (patch_slips(ip) / max(1e-6, max_slip_plot));
            dx = -arrow_scale * sind(theta);
            dz = -arrow_scale * cosd(theta);
            quiver(patch_x_mid(ip), -patch_z_mid(ip), dx, dz, 0, 'r', ...
                'LineWidth', 1.5, 'MaxHeadSize', 0.6);
        end
    end

    % Depth reference lines
    plot([fault_x_top, fault_x_top], [0, -z_top], 'k:', 'LineWidth', 0.8);
    plot([fault_x_bottom, fault_x_bottom], [0, -z_bottom], 'k:', 'LineWidth', 0.8);

    % Depth labels
    text(fault_x_top - 8, -z_top + 1, sprintf('z_{top}=%.0f km', z_top), ...
        'FontSize', 9, 'Color', 'b');
    text(fault_x_bottom - 8, -z_bottom + 1, sprintf('z_{bottom}=%.0f km', z_bottom), ...
        'FontSize', 9, 'Color', 'b');

    % Dip angle annotation
    text((fault_x_top+fault_x_bottom)/2 - 20, -(z_top+z_bottom)/2, ...
        sprintf('\\theta = %.0f\\circ', theta), ...
        'FontSize', 12, 'Color', 'b', 'FontWeight', 'bold', 'Rotation', -theta);

    % Elliptical taper label
    if D_current > 0.1
        text(30, -15, 'Elliptical taper:', 'FontSize', 9, 'Color', [0.4 0.2 0.2], 'FontWeight', 'bold');
        text(30, -13, 'D(s) = D_{max} sqrt(1-(2s/W-1)^2)', 'FontSize', 9, 'Color', [0.4 0.2 0.2]);
        text(30, -11, '5 patches along dip', 'FontSize', 9, 'Color', [0.4 0.2 0.2]);
    end

    % Status text (bottom right)
    if D_current < 0.01
        status_str = 'INITIAL STATE: No slip';
    elseif D_current < D_max * 0.99
        status_str = sprintf('SLIP ACCUMULATING: D = %.2f km', D_current);
    elseif obs_alpha(i_frame) < 1
        status_str = sprintf('FINAL STATE: D_{max} = %.2f km, D_{avg} = %.2f km', D_max, D_avg);
    else
        % Compute current diagnostics
        dUz = gradient(Uz_current, x_comp(2)-x_comp(1));
        g_pos = max(dUz);
        g_neg = abs(min(dUz));
        Rg_now = max(g_pos, g_neg) / max(min(g_pos, g_neg), 1e-12);
        status_str = sprintf('MODEL vs OBS: R_g=%.2f (obs %.2f) | FWHM=%.1f (obs %.1f) km | Y_{peak}=%+.1f (obs %+.1f) km', ...
            Rg_now, Rg_obs, 21.2, FWHM_obs, Y_peak_current, Yp_obs);
    end
    text(0, -z_bottom - 6, status_str, 'FontSize', 9, 'Color', [0.2 0.2 0.2], ...
        'FontWeight', 'bold', 'HorizontalAlignment', 'center');

    xlabel('Cross-strike distance (km)', 'FontSize', 12);
    ylabel('Depth (km)', 'FontSize', 12);
    title('Subsurface Fault Geometry  |  Blind Thrust Fault with Elliptical Taper Slip Distribution', 'FontSize', 13);
    set(gca, 'YDir', 'reverse');
    grid on;
    xlim([-55, 55]);
    ylim([-z_bottom-8, 6]);

    % ---- Capture frame ----
    drawnow;
    frame = getframe(fig);
    im = frame2im(frame);
    [im_idx, cmap_gif] = rgb2ind(im, 256);

    if i_frame == 1
        gif_file = fullfile(out_root, 'figures', 'T11_forward_modeling_animation.gif');
        imwrite(im_idx, cmap_gif, gif_file, 'gif', 'LoopCount', Inf, 'DelayTime', 1/fps);
    else
        imwrite(im_idx, cmap_gif, gif_file, 'gif', 'WriteMode', 'append', 'DelayTime', 1/fps);
    end

    if mod(i_frame, 10) == 0
        fprintf('  Frame %d/%d (%.0f s elapsed)\n', i_frame, n_frames, toc);
    end
end

elapsed = toc;
fprintf('\nAnimation complete in %.0f s.\n', elapsed);
fprintf('Saved: %s\n', gif_file);
fprintf('Frames: %d, Duration: %.1f s, FPS: %d\n', n_frames, n_frames/fps, fps);

% ---- Also create a "patch contribution" version ----
fprintf('\nCreating patch-contribution animation...\n');
n_frames2 = 80;

fig2 = figure('Position', [50, 50, 1400, 800], 'Color', 'w', 'Visible', 'off');

for i_frame = 1:n_frames2
    clf;

    % Phase 1 (1-15): center patch only
    % Phase 2 (16-30): add patches 2&4
    % Phase 3 (31-45): add patches 1&5
    % Phase 4 (46-60): hold full model
    % Phase 5 (61-80): compare with observations

    if i_frame <= 15
        active_patches = 3;  % center only
        D_scale = i_frame / 15 * D_max;
    elseif i_frame <= 30
        active_patches = [2, 3, 4];
        D_scale = D_max;
    elseif i_frame <= 45
        active_patches = 1:5;
        D_scale = D_max;
    elseif i_frame <= 60
        active_patches = 1:5;
        D_scale = D_max;
    else
        active_patches = 1:5;
        D_scale = D_max;
    end

    % Build uplift from active patches
    Uz_current = zeros(n_comp, 1);
    for ip = active_patches
        if i_frame <= 15
            Uz_current = Uz_current + Uz_per_patch_D1(:, ip) * (D_scale * taper_w(ip));
        else
            Uz_current = Uz_current + Uz_per_patch_D1(:, ip) * (D_max * taper_w(ip));
        end
    end

    [Uz_peak, i_peak] = max(Uz_current);
    Y_peak_current = x_comp(i_peak);

    % Panel 1: Surface Profile
    ax1 = subplot(2, 1, 2);
    set(ax1, 'Position', [0.08, 0.05, 0.88, 0.42]);

    h_model = plot(x_comp, Uz_current, '-', 'LineWidth', 2.5, 'Color', [0.85 0.2 0.2]);
    hold on;

    if i_frame >= 61
        plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.2);
    end

    xline(0, 'k--', 'LineWidth', 1.2);

    phase_str = '';
    if i_frame <= 15
        phase_str = 'Phase 1: Center patch only (largest slip)';
    elseif i_frame <= 30
        phase_str = 'Phase 2: Adding intermediate patches';
    elseif i_frame <= 45
        phase_str = 'Phase 3: Adding edge patches (crack-tip taper)';
    elseif i_frame <= 60
        phase_str = sprintf('Full 5-patch elliptical taper model | D_{avg}=%.2f km', D_avg);
    else
        phase_str = 'Comparison with Magellan DEM observation';
    end
    text(-45, max(Uz_obs)*1.15, phase_str, 'FontSize', 10, 'Color', [0.5 0.2 0.2], 'FontWeight', 'bold');

    xlabel('Cross-strike distance (km)', 'FontSize', 12);
    ylabel('Uplift (km)', 'FontSize', 12);
    title('Surface Uplift — Patch-by-Patch Build-up Demonstrating Elliptical Taper', 'FontSize', 13);
    if i_frame >= 61
        legend({'5-patch taper model', 'Magellan DEM observation'}, 'Location', 'northeast', 'FontSize', 10);
    end
    grid on;
    xlim([-50, 50]);
    ylim([0, max(Uz_obs)*1.25]);

    % Panel 2: Cross-Section
    ax2 = subplot(2, 1, 1);
    set(ax2, 'Position', [0.08, 0.52, 0.88, 0.43]);

    % Surface
    surface_deformed = Uz_current * ve_surface;
    x_fill = [x_comp; flipud(x_comp)];
    y_fill = [surface_deformed; zeros(n_comp, 1)];
    fill(x_fill, y_fill, [0.85 0.85 0.85], 'EdgeColor', 'none', 'FaceAlpha', 0.5);
    hold on;
    plot([-60, 60], [0, 0], 'k-', 'LineWidth', 1);
    plot(x_comp, surface_deformed, '-', 'LineWidth', 1.5, 'Color', [0.6 0.2 0.2]);

    % Fault plane
    plot(fault_x_plot, -fault_z_plot, 'k-', 'LineWidth', 1.5);

    % Draw each patch, highlight active ones
    full_slips = D_max * taper_w;
    for ip = 1:N_patches
        if ismember(ip, active_patches)
            c_idx = max(1, round(full_slips(ip) / max(full_slips) * 255));
            lw = 8;
        else
            c_idx = 50;  % gray
            lw = 3;
        end
        plot([patch_x_start(ip), patch_x_end(ip)], [-patch_z_mid(ip)-dV/2, -patch_z_mid(ip)+dV/2], ...
            '-', 'LineWidth', lw, 'Color', cmap(c_idx, :));

        if ismember(ip, active_patches)
            arrow_scale = 10 * (full_slips(ip) / max(full_slips));
            dx = -arrow_scale * sind(theta);
            dz = -arrow_scale * cosd(theta);
            quiver(patch_x_mid(ip), -patch_z_mid(ip), dx, dz, 0, 'r', ...
                'LineWidth', 1.5, 'MaxHeadSize', 0.6);
            text(patch_x_mid(ip) + 2, -patch_z_mid(ip), sprintf('D=%.2f', full_slips(ip)), ...
                'FontSize', 7, 'Color', 'r');
        end
    end

    % Depth labels
    text(fault_x_top - 8, -z_top + 1, sprintf('z_{top}=%.0f km', z_top), 'FontSize', 9, 'Color', 'b');
    text(fault_x_bottom - 8, -z_bottom + 1, sprintf('z_{bottom}=%.0f km', z_bottom), 'FontSize', 9, 'Color', 'b');
    text(-50, -2, 'SURFACE', 'FontSize', 9, 'Color', [0.3 0.3 0.3], 'FontWeight', 'bold');

    xlabel('Cross-strike distance (km)', 'FontSize', 12);
    ylabel('Depth (km)', 'FontSize', 12);
    title('Subsurface Fault — 5-Patch Elliptical Taper Model', 'FontSize', 13);
    set(gca, 'YDir', 'reverse');
    grid on;
    xlim([-55, 55]);
    ylim([-z_bottom-6, 5]);

    % Capture
    drawnow;
    frame = getframe(fig2);
    im = frame2im(frame);
    [im_idx, cmap_gif2] = rgb2ind(im, 256);

    gif_file2 = fullfile(out_root, 'figures', 'T11_patch_buildup_animation.gif');
    if i_frame == 1
        imwrite(im_idx, cmap_gif2, gif_file2, 'gif', 'LoopCount', Inf, 'DelayTime', 0.25);
    else
        imwrite(im_idx, cmap_gif2, gif_file2, 'gif', 'WriteMode', 'append', 'DelayTime', 0.25);
    end

    if mod(i_frame, 10) == 0
        fprintf('  Frame %d/%d\n', i_frame, n_frames2);
    end
end

fprintf('Patch-contribution animation saved: %s\n', gif_file2);
fprintf('\nAll animations complete.\n');
quit;
