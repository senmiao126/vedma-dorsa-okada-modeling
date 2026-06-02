# D 变量操作定义 — Vedma Site 1

数据来源: `C:\venus\venus_agent\csvdata\Moruzzi_Site1.csv` (run 20260522_114828)

| 符号 | 含义 | 本 run 数值 | 能否作 S/D 分母 |
|------|------|-------------|----------------|
| D_lit | Moruzzi Table 2 断层 slip（模型参数） | 1.50 km | 仅文献对标 |
| D_geom | 全长剖面弧长 − 弦长（含平原段） | 0.0166 km | **否** |
| D_ridge | flexural_slip_restore 脊段弯滑缩短 | 0.0166 km | 可试（独立观测） |
| D_full | flexural_slip_restore 全长 | 0.0166 km | 否 |

## S 与 S/D

- S (超额面积): **19.3513 km²**
- S / D_lit: **12.9009 km**（Moruzzi z=15 km 对标量级）
- S / D_ridge: **1167.1577 km**
- H_bad = S / D_geom: **1167.2 km**（无构造意义，勿用）

## 重建说明

Kinematic 交互 run 未保存逐点剖面 CSV；本 agent 用 CSV 中 `baseline_west/east_m` 与 `L0_km`，
在 Fusion DEM 上搜索剖面方位（最优 az=124°）使 S 与汇总 CSV 一致（误差 0.0263 km²）。
