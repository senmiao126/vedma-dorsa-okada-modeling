% One-time Coulomb 3.3 setup for this machine (Windows + MATLAB R2021a).
% Updates preference paths and verifies a sample calculation.
%
%   >> setup_coulomb

coulombRoot = fullfile(fileparts(mfilename('fullpath')), 'coulomb3402');
prefDir = fullfile(coulombRoot, 'input_file');
prefFile = fullfile(coulombRoot, 'preferences', 'preferences2.mat');

assert(exist(coulombRoot, 'dir') == 7, 'Missing folder: %s', coulombRoot);

% coulomb.m adds "input_files"; official folder name is "input_file".
inputFilesLink = fullfile(coulombRoot, 'input_files');
if exist(inputFilesLink, 'dir') ~= 7
    system(sprintf('cmd /c mklink /J "%s" "%s"', inputFilesLink, prefDir));
end

PREF_DIR = [prefDir filesep];
INPUT_FILE = 'Example-1.inp';
OUTFLAG = 1;
save(prefFile, 'PREF_DIR', 'INPUT_FILE', 'OUTFLAG');

% Smoke test (no GUI)
oldDir = cd(fullfile(coulombRoot, 'coulomb_cui_set'));
addpath(coulombRoot);
addpath(fullfile(coulombRoot, 'sources'));
addpath(fullfile(coulombRoot, 'resources'));
addpath(fullfile(coulombRoot, 'resources', 'ge_toolbox'));
addpath(fullfile(coulombRoot, 'okada_source_conversion'));
addpath(fullfile(coulombRoot, 'utm'));
addpath(prefDir);
coulomb_cui('sourceFileName', 'Example-1.inp', 'calcFunction', 'deformation');
cd(oldDir);

fprintf('\nCoulomb setup complete.\n');
fprintf('  Install path : %s\n', coulombRoot);
fprintf('  Input folder : %s\n', prefDir);
fprintf('  Launch GUI   : start_coulomb\n');
fprintf('  Batch/CUI    : cd coulomb3402/coulomb_cui_set; coulomb_cui(...)\n\n');
