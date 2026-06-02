% Launch Coulomb 3.3 (v3.4.2 package from temblor.net/coulomb)
% Usage: run this script from MATLAB command window, or double-click in MATLAB Editor.
%
%   >> start_coulomb

coulombRoot = fullfile(fileparts(mfilename('fullpath')), 'coulomb3402');

if ~exist(coulombRoot, 'dir')
    error('Coulomb not found at %s. Re-download from https://temblor.net/coulomb/', coulombRoot);
end

cd(coulombRoot);
coulomb;
