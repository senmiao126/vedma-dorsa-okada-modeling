% T10 profile comparison: RMS-minimum vs Morphology-minimum vs Observed
out_root = 'C:\venus\venus_agent_claude_code\outputs';
addpath('C:\venus\coulomb3402\okada_source_conversion');

S = load(fullfile(out_root, 'profiles', 'site1_profile_for_okada.mat'));
x_obs = S.x_km(:);
Uz_obs = S.relief_km(:);
L0 = x_obs(end) - x_obs(1);
Y_obs = x_obs - L0/2;

alpha = 1 / (2 * (1 - 0.25));
N_patches = 5;
patch_idx = (1:N_patches)';
s_norm = (patch_idx - 0.5) / N_patches;
taper_w = sqrt(1 - (2*s_norm - 1).^2);
L_half = 100;

x_comp = (-200:0.5:200)';
n_comp = length(x_comp);
X_ok = zeros(n_comp, 1);
Y_ok = x_comp;
Z_ok = zeros(n_comp, 1);

% ---- Two models to compare ----
models = struct();
models(1).name = 'RMS-minimum';
models(1).theta = 16.0;
models(1).z_bottom = 30.0;
models(1).D_max = 1.628;
models(1).color = [0 0.2 0.8];
models(2).name = 'Morphology-minimum';
models(2).theta = 25.0;
models(2).z_bottom = 32.0;
models(2).D_max = 1.784;
models(2).color = [0.8 0.1 0.1];

% Compute profiles
for m = 1:2
    theta = models(m).theta;
    z_bottom = models(m).z_bottom;
    D_max = models(m).D_max;
    z_top = z_bottom - 15;
    dip_rad = theta * pi / 180;
    dV = 15 / N_patches;
    w_patch = dV / sin(dip_rad);
    AW = w_patch / 2;

    Uz = zeros(n_comp, 1);
    for ip = 1:N_patches
        z_i = z_top + (ip - 0.5) * dV;
        D_i = D_max * taper_w(ip);
        [~, ~, UZ_i] = Okada_DC3D(alpha, X_ok, Y_ok, Z_ok, ...
            z_i, theta, L_half, L_half, AW, AW, 0, D_i, 0);
        Uz = Uz + UZ_i(:);
    end
    models(m).Uz = Uz;

    [pk, i_pk] = max(Uz);
    models(m).Uz_peak = pk;
    models(m).Y_peak = x_comp(i_pk);

    % FWHM
    hm = pk / 2;
    left_seg = Uz(1:i_pk);
    li = find(left_seg <= hm, 1, 'last');
    if ~isempty(li) && li < i_pk
        Y_l = interp1([Uz(li), Uz(li+1)], [x_comp(li), x_comp(li+1)], hm, 'linear');
    else
        Y_l = NaN;
    end
    right_seg = Uz(i_pk:end);
    ri_rel = find(right_seg <= hm, 1, 'first');
    if ~isempty(ri_rel)
        ri = i_pk + ri_rel - 1;
        if ri > i_pk && ri <= n_comp
            Y_r = interp1([Uz(ri-1), Uz(ri)], [x_comp(ri-1), x_comp(ri)], hm, 'linear');
        else
            Y_r = NaN;
        end
    else
        Y_r = NaN;
    end
    models(m).FWHM = Y_r - Y_l;

    % Slopes
    dUz = gradient(Uz, x_comp(2)-x_comp(1));
    g_pos = max(dUz);
    g_neg = abs(min(dUz));
    models(m).g_fore = max(g_pos, g_neg);
    models(m).g_back = min(g_pos, g_neg);
    models(m).R_g = max(g_pos, g_neg) / max(min(g_pos, g_neg), 1e-12);

    % RMS on observed domain
    Uz_at_obs = interp1(x_comp, Uz, Y_obs, 'linear', 0);
    models(m).RMS = sqrt(mean((Uz_at_obs - Uz_obs).^2));
end

% ---- Print comparison ----
fprintf('========================================\n');
fprintf('PROFILE FIT COMPARISON\n');
fprintf('========================================\n\n');
fprintf('%-20s %-15s %-15s %-10s\n', 'Diagnostic', 'RMS-minimum', 'Morph-minimum', 'Observed');
fprintf('%-20s %-15s %-15s %-10s\n', '----------', '-----------', '-------------', '--------');
fprintf('%-20s %5.1f deg       %5.1f deg       %-10s\n', 'theta', models(1).theta, models(2).theta, '—');
fprintf('%-20s %5.1f km        %5.1f km        %-10s\n', 'z_bottom', models(1).z_bottom, models(2).z_bottom, '—');
fprintf('%-20s %5.1f km        %5.1f km        %-10s\n', 'z_top', models(1).z_bottom-15, models(2).z_bottom-15, '—');
fprintf('%-20s %5.3f km        %5.3f km        %-10s\n', 'D_max', models(1).D_max, models(2).D_max, '—');
fprintf('%-20s %5.3f km        %5.3f km        %-10s\n', 'D_avg', models(1).D_max*0.8066, models(2).D_max*0.8066, '1.5 (lit)');
fprintf('%-20s %7.4f km       %7.4f km       %-10s\n', 'RMS', models(1).RMS, models(2).RMS, 'min possible');
fprintf('%-20s %7.4f km       %7.4f km       %7.4f km\n', 'Uz_peak', models(1).Uz_peak, models(2).Uz_peak, max(Uz_obs));
fprintf('%-20s %7.1f km        %7.1f km        %7.1f km\n', 'Y_peak', models(1).Y_peak, models(2).Y_peak, 5.85);
fprintf('%-20s %6.1f km         %6.1f km         %6.1f km\n', 'FWHM', models(1).FWHM, models(2).FWHM, 20.71);
fprintf('%-20s %7.3f           %7.3f           %7.3f\n', 'R_g', models(1).R_g, models(2).R_g, 1.811);
fprintf('%-20s %7.4f          %7.4f          %7.4f\n', 'g_fore', models(1).g_fore, models(2).g_fore, 0.0783);
fprintf('%-20s %7.4f          %7.4f          %7.4f\n', 'g_back', models(1).g_back, models(2).g_back, 0.0432);

% ---- Figure ----
figure('Position', [50, 50, 1100, 600], 'Visible', 'off');
plot(Y_obs, Uz_obs, 'k-', 'LineWidth', 2.5, 'DisplayName', 'Observed (Magellan DEM)');
hold on;
plot(x_comp, models(1).Uz, '-', 'LineWidth', 2, 'Color', models(1).color, ...
    'DisplayName', sprintf('RMS-min: \\theta=%d\\circ, z_b=%d km, D_{avg}=%.2f km | RMS=%.3f km', ...
    models(1).theta, models(1).z_bottom, models(1).D_max*0.8066, models(1).RMS));
plot(x_comp, models(2).Uz, '-', 'LineWidth', 2, 'Color', models(2).color, ...
    'DisplayName', sprintf('Morph-min: \\theta=%d\\circ, z_b=%d km, D_{avg}=%.2f km | RMS=%.3f km', ...
    models(2).theta, models(2).z_bottom, models(2).D_max*0.8066, models(2).RMS));

% Shade the RMS difference
x_fill = [x_comp; flipud(x_comp)];
y_fill = [models(1).Uz; flipud(models(2).Uz)];
fill(x_fill, y_fill, [0.5 0.5 0.5], 'FaceAlpha', 0.12, 'EdgeColor', 'none', ...
    'DisplayName', 'RMS-min vs Morph-min envelope');

xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Uplift (km)', 'FontSize', 13);
title({'T10 Taper: RMS-minimum vs Morphology-minimum Model Profiles', ...
    'Both models fit the observed profile within Magellan DEM noise (~30-50 m)'}, 'FontSize', 14);
legend('Location', 'northeast', 'FontSize', 9);
grid on;
xlim([-40, 40]);

fname = fullfile(out_root, 'figures', 'T10_RMS_vs_Morph_profile.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('\nSaved: %s\n', fname);

% ---- Residuals ----
figure('Position', [50, 50, 1100, 350], 'Visible', 'off');
Uz_rms_obs = interp1(x_comp, models(1).Uz, Y_obs, 'linear', 0);
Uz_morph_obs = interp1(x_comp, models(2).Uz, Y_obs, 'linear', 0);
res_rms = Uz_obs - Uz_rms_obs;
res_morph = Uz_obs - Uz_morph_obs;

plot(Y_obs, res_rms, '-', 'LineWidth', 1.5, 'Color', models(1).color, ...
    'DisplayName', sprintf('RMS-min residual (std=%.4f km)', std(res_rms)));
hold on;
plot(Y_obs, res_morph, '-', 'LineWidth', 1.5, 'Color', models(2).color, ...
    'DisplayName', sprintf('Morph-min residual (std=%.4f km)', std(res_morph)));
yline(0, 'k--', 'LineWidth', 1);
xlabel('Cross-strike distance (km)', 'FontSize', 13);
ylabel('Residual (obs - model) (km)', 'FontSize', 13);
title('T10 Taper: Fit Residuals', 'FontSize', 14);
legend('Location', 'best', 'FontSize', 10);
grid on;
xlim([-30, 30]);

fname = fullfile(out_root, 'figures', 'T10_RMS_vs_Morph_residuals.png');
exportgraphics(gcf, fname, 'Resolution', 200);
fprintf('Saved: %s\n', fname);

quit;
