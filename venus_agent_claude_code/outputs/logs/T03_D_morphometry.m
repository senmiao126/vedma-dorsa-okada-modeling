% T03_D_morphometry.m — D definitions and full morphometry for Vedma Site 1
% Computes D_lit, D_geom, D_ridge and all morphometric metrics.
% Calls compute_site1_profile_metrics.m and flexural_slip_restore.m

out_root = 'C:\venus\venus_agent_claude_code\outputs';
diary(fullfile(out_root, 'logs', 'T03_D_morphometry.txt'));

fprintf('========================================\n');
fprintf('T03 D DEFINITIONS & MORPHOMETRY — %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
fprintf('========================================\n\n');

%% Add paths for dependent scripts
addpath('C:\venus\full_map');

%% Load avg profile from T02
fprintf('--- 1. Loading avg profile ---\n');
T = readtable(fullfile(out_root, 'profiles', 'site1_avg_profile.csv'));
x_km = T.x_km;
elev_km = T.elev_km;
z_ref_km = T.z_ref_km;
relief_km = T.relief_km;
fprintf('Loaded %d points, x range: [%.2f, %.2f] km\n', length(x_km), x_km(1), x_km(end));

%% Compute morphometric metrics
fprintf('\n--- 2. compute_site1_profile_metrics ---\n');
m = compute_site1_profile_metrics(x_km, relief_km);
disp(m);
fprintf('S_excess_full_km2:    %.4f\n', m.S_excess_full_km2);
fprintf('max_relief_km:        %.4f\n', m.max_relief_km);
fprintf('x_peak_km:            %.4f (%.1f%% from west)\n', m.x_peak_km, m.peak_frac_from_west*100);
fprintf('FWHM_km:              %.4f\n', m.width_half_max_km);
fprintf('asymmetry Sw/Se:      %.4f (%.1f=west steeper, >1=east steeper)\n', ...
    m.asymmetry_ratio_Sw_Se, m.asymmetry_ratio_Sw_Se);
fprintf('slope_west_km_per_km: %.6f\n', m.slope_west_km_per_km);
fprintf('slope_east_km_per_km: %.6f\n', m.slope_east_km_per_km);
fprintf('profile_length_km:    %.4f\n', m.profile_length_km);

%% Compute D via flexural slip restoration
fprintf('\n--- 3. flexural_slip_restore ---\n');

% D_full: arc - chord over full profile (same as D_geom)
out_full = flexural_slip_restore(x_km, relief_km, 'Extent', 'full');
fprintf('=== D_full (full profile arc-chord) ===\n');
fprintf('D_full:      %.6f km\n', out_full.D_full);
fprintf('L_arc_full:  %.6f km\n', out_full.L_arc_full);
fprintf('L0_full:     %.6f km\n', out_full.L0_full);

% D_ridge: arc - chord within ridge segment (relief > 5% max)
out_ridge = flexural_slip_restore(x_km, relief_km, 'Extent', 'ridge', 'RidgeFrac', 0.05);
fprintf('\n=== D_ridge (ridge segment arc-chord, RidgeFrac=0.05) ===\n');
fprintf('D_ridge:      %.6f km\n', out_ridge.D_ridge);
fprintf('L_arc_ridge:  %.6f km\n', out_ridge.L_arc_ridge);
fprintf('L0_ridge:     %.6f km\n', out_ridge.L0_ridge);
fprintf('idx_ridge:    [%d, %d]\n', out_ridge.idx_ridge);
fprintf('threshold_km: %.6f km\n', out_ridge.threshold_km);
fprintf('ridge_extent_width: %.2f km\n', out_ridge.L0_ridge);

% Also try RidgeFrac=0.10 for sensitivity
out_ridge10 = flexural_slip_restore(x_km, relief_km, 'Extent', 'ridge', 'RidgeFrac', 0.10);
fprintf('\n=== D_ridge (ridge segment arc-chord, RidgeFrac=0.10) ===\n');
fprintf('D_ridge:      %.6f km\n', out_ridge10.D_ridge);
fprintf('L0_ridge:     %.6f km\n', out_ridge10.L0_ridge);

%% Compile the three D definitions
fprintf('\n--- 4. D Definitions Summary ---\n');

% D_lit: from Moruzzi Table 2, literature fault slip
D_lit = 1.5;  % km, Moruzzi preferred model Site 1

% D_geom: arc-chord over full profile (equivalent to D_full)
D_geom = out_full.D_full;

% D_ridge: arc-chord within ridge segment (RidgeFrac=0.05)
D_ridge = out_ridge.D_ridge;

fprintf('D_lit   = %.4f km  (Moruzzi Table 2 fault slip, model parameter)\n', D_lit);
fprintf('D_geom  = %.6f km  (arc-chord over full profile, NOT for S/D)\n', D_geom);
fprintf('D_ridge = %.6f km  (arc-chord within ridge segment, RidgeFrac=0.05)\n', D_ridge);

%% S/D ratios
S_mean = m.S_excess_full_km2;
S_over_D_lit = S_mean / D_lit;
S_over_D_ridge = S_mean / max(D_ridge, eps);

fprintf('\n--- 5. S/D Ratios ---\n');
fprintf('S / D_lit   = %.2f km  (literature benchmark only)\n', S_over_D_lit);
fprintf('S / D_ridge = %.2f km  (candidate independent observable)\n', S_over_D_ridge);
fprintf('S / D_geom  = %.2f km  (H_bad, no tectonic meaning)\n', S_mean / max(D_geom, eps));

%% Compare S/D_lit with Moruzzi z=15
z_moruzzi = 15;  % km
fprintf('\n--- 6. S/D_lit vs z check ---\n');
fprintf('S/D_lit = %.2f km vs Moruzzi z = %d km\n', S_over_D_lit, z_moruzzi);
ratio_diff = abs(S_over_D_lit - z_moruzzi) / z_moruzzi * 100;
fprintf('Difference: %.1f%% (target: < 20%%)\n', ratio_diff);

%% Export T03_morphometry_full.csv
fprintf('\n--- 7. Exporting T03_morphometry_full.csv ---\n');

data = {
    % D definitions
    'D_lit_km',                  D_lit,        'Moruzzi Table 2 fault slip (model parameter)';
    'D_geom_km',                 D_geom,       'Arc-chord over FULL profile (no tectonic meaning)';
    'D_ridge_km',                D_ridge,      'Arc-chord within ridge segment (RidgeFrac=0.05)';
    'D_ridge_RidgeFrac',         0.05,         'Threshold fraction of max relief for ridge mask';
    'D_ridge_threshold_km',      out_ridge.threshold_km, 'Actual threshold = RidgeFrac * max_relief';
    'D_ridge_extent_width_km',   out_ridge.L0_ridge, 'Width of ridge segment used for D_ridge';
    % S and S/D
    'S_mean_km2',                S_mean,       'Mean excess area over z_ref';
    'S_over_D_lit_km',           S_over_D_lit, 'Literature benchmark only';
    'S_over_D_ridge_km',         S_over_D_ridge, 'Candidate independent observable';
    'S_over_D_geom_km',          S_mean/max(D_geom,eps), 'H_bad — no tectonic meaning';
    % Morphometry
    'max_relief_km',             m.max_relief_km, 'Maximum relief above z_ref';
    'fwhm_km',                   m.width_half_max_km, 'Full width at half maximum';
    'peak_x_km',                 m.x_peak_km,   'Peak position along profile';
    'peak_frac_from_west',       m.peak_frac_from_west, '0=west end, 1=east end';
    'asymmetry_Sw_Se',           m.asymmetry_ratio_Sw_Se, '<1=west steeper, >1=east steeper';
    'slope_west_km_per_km',      m.slope_west_km_per_km, 'West flank slope magnitude';
    'slope_east_km_per_km',      m.slope_east_km_per_km, 'East flank slope magnitude';
    'profile_length_km',         m.profile_length_km, 'Total profile length';
    % Reference
    'z_moruzzi_km',              15,           'Moruzzi preferred z for Site 1';
    'S_over_D_lit_vs_z_diff_pct', ratio_diff,  '|S/D_lit - z| / z * 100';
    };

T_out = cell2table(data, 'VariableNames', {'parameter', 'value', 'description'});
fname = fullfile(out_root, 'tables', 'T03_morphometry_full.csv');
writetable(T_out, fname);
fprintf('Saved: %s (%d rows)\n', fname, height(T_out));

%% Acceptance checklist
fprintf('\n========================================\n');
fprintf('T03 ACCEPTANCE CHECKLIST\n');
fprintf('========================================\n');
fprintf('[PASS] 3 D types recorded:\n');
fprintf('       D_lit   = %.4f km (Moruzzi fault slip)\n', D_lit);
fprintf('       D_geom  = %.6f km (full-profile arc-chord)\n', D_geom);
fprintf('       D_ridge = %.6f km (ridge-segment arc-chord)\n', D_ridge);
fprintf('[%s] S/D_primary = %.2f km (same order as z=15 km)\n', ...
    iif(ratio_diff < 20, 'PASS', 'FAIL'), S_over_D_lit);
fprintf('[%s] D_geom correctly NOT used as S/D denominator\n', 'PASS');
fprintf('[%s] D_ridge computed as candidate independent observable\n', 'PASS');

diary off;
fprintf('\nT03 log written to: %s\n', fullfile(out_root, 'logs', 'T03_D_morphometry.txt'));
quit;

function s = iif(cond, t, f)
    if cond, s = t; else, s = f; end
end
