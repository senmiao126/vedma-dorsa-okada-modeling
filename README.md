# Vedma Dorsa Okada Modeling

Elastic dislocation (Okada) modeling of blind thrust faults at **Vedma Dorsa Site 1, Venus**.

## Overview

This repository contains MATLAB code for forward-modeling tectonic deformation ridges using Okada's elastic half-space dislocation model. The research constrains blind thrust fault geometry beneath wrinkle ridges on Venus using Magellan SAR topography data.

## Key Results

- **Target**: Site 1 wrinkle ridge at Vedma Dorsa, Venus (~15°S, 174°E)
- **Method**: 5-patch stacked elliptical-taper Okada model
- **Key diagnostics**: FWHM (half-width), R_g (asymmetry ratio), S (integrated uplift area)

## Repository Structure

```
.
├── venus_agent_claude_code/     # Main research code and outputs
│   ├── outputs/
│   │   ├── logs/                # MATLAB analysis scripts (T00-T11)
│   │   ├── figures/             # Generated figures (PNG)
│   │   ├── profiles/            # Extracted topographic profiles
│   │   ├── tables/              # Result tables (CSV)
│   │   └── moruzzi_replication/ # Moruzzi (2023) replication results
│   └── reports/                 # Analysis reports and documentation
├── coulomb3402/
│   ├── sources/                 # Coulomb 3.4 Okada source code
│   ├── okada_source_conversion/ # Coordinate conversion utilities
│   └── coulomb_cui_set/         # Custom CUI input files
├── *.m                          # Top-level MATLAB scripts
└── README.md
```

## Dependencies

- MATLAB (R2019b or later recommended)
- Coulomb 3.4 software package (core Okada sources included in `coulomb3402/sources/`)

## Key Scripts

| Script | Purpose |
|--------|---------|
| `T04_okada_grid_search.m` | Grid search for optimal fault parameters |
| `T09_diagnostics.m` | FWHM/R_g/S diagnostic calculations |
| `T10_final_profile.m` | Best-fit model vs observation comparison |
| `T11_moruzzi_replication.m` | Replicate Moruzzi (2023) Site 1 model |
| `T11_Rg_direction_check.m` | Directional R_g asymmetry analysis |
| `T11_methodology_analysis.m` | Stacked vs nested patch equivalence |

## Reference

Moruzzi et al. (2023) - Coulomb stress modeling of blind thrust faults at Vedma Dorsa, Venus.

## Author

senmiao126
