% RUN_VEDMA_SITE1_COULOMB  Moruzzi (2023) Vedma Site 1 Coulomb modeling workflow
%
% 1) Builds Site1_Vedma_Moruzzi2023.inp (Table 1/2 preferred model)
% 2) Runs elastic half-space deformation (Coulomb CUI / Okada 1992)
% 3) Plots model surface uplift along the W-E profile (y = 0)
%
% GUI: after running this script once, in Coulomb type:
%   Input -> Open input file -> Site1_Vedma_Moruzzi2023.inp
%   Input -> Open -> Deformation -> vertical displacement
%   Cross section along y = 0 (west x=0 to east x=60 km)

clear; clc; close all;

coulombRoot = fullfile(fileparts(mfilename('fullpath')), 'coulomb3402');
inpDir = fullfile(coulombRoot, 'input_file');
cuiDir = fullfile(coulombRoot, 'coulomb_cui_set');

addpath(coulombRoot);
addpath(fullfile(coulombRoot, 'sources'));
addpath(fullfile(coulombRoot, 'resources'));
addpath(fullfile(coulombRoot, 'resources', 'ge_toolbox'));
addpath(fullfile(coulombRoot, 'okada_source_conversion'));
addpath(fullfile(coulombRoot, 'utm'));
addpath(inpDir);
addpath(cuiDir);

inpPath = build_vedma_site1_coulomb_inp();

% Update Coulomb preferences so GUI opens this file by default
prefFile = fullfile(coulombRoot, 'preferences', 'preferences2.mat');
PREF_DIR = [inpDir filesep];
INPUT_FILE = 'Site1_Vedma_Moruzzi2023.inp';
OUTFLAG = 1;
save(prefFile, 'PREF_DIR', 'INPUT_FILE', 'OUTFLAG');

oldDir = cd(cuiDir);
inpName = 'Site1_Vedma_Moruzzi2023.inp';
copyfile(inpPath, fullfile(cuiDir, inpName), 'f');
coulomb_cui('sourceFileName', inpName, 'calcFunction', 'deformation');

dat = readmatrix('halfspace_def_out.dat', 'NumHeaderLines', 2);
x = dat(:,1);
y = dat(:,2);
uz = dat(:,5);  % meters

y0 = 0;
tol = 0.05;
mask = abs(y - y0) < tol;
xs = unique(x(mask));
uzProf = zeros(size(xs));
for i = 1:numel(xs)
    idx = mask & abs(x - xs(i)) < tol;
    uzProf(i) = mean(uz(idx));
end
relief_km = (uzProf - min(uzProf)) / 1000;

[mx, ip] = max(relief_km);
fprintf('\n--- Site 1 Coulomb preferred model ---\n');
fprintf('Peak model relief : %.3f km at x = %.1f km\n', mx, xs(ip));
fprintf('Moruzzi Table 2   : D = 1.5 km, z = 15 km, dip = 25 deg\n');
fprintf('Moruzzi observed  : max relief ~0.67-0.81 km (your DEM profiles)\n');

figure('Name', 'Vedma Site 1 Coulomb model', 'Color', 'w', 'Position', [100 100 900 420]);
plot(xs, relief_km, 'r-', 'LineWidth', 2.2);
grid on;
xlabel('Distance along profile (km) — west forelimb \rightarrow east backlimb');
ylabel('Modeled surface uplift (km, relative to profile minimum)');
title({'Moruzzi et al. (2023) Site 1 — Coulomb 3.3 preferred thrust model', ...
    sprintf('D = 1.5 km, z = 15 km, \\theta = 25^\\circ, blind taper 10 km / 5 km / 5 patches')});

outFig = fullfile(fileparts(mfilename('fullpath')), 'full_map', 'Site1_Coulomb_preferred_profile.png');
try
    exportgraphics(gcf, outFig, 'Resolution', 150);
    fprintf('Saved figure: %s\n', outFig);
catch
end

cd(oldDir);
fprintf('\nIn Coulomb GUI: Input menu -> Open input file -> Site1_Vedma_Moruzzi2023.inp\n');
fprintf('Then: Input -> Open -> Deformation (Uz), cross-section y = 0.\n');
