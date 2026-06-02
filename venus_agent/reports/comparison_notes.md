# Moruzzi (2023) 定量对比说明 — Site 1

**参考:** Moruzzi et al., Icarus 392, 115378, Table 2 (preferred model)  
**本研究观测:** `csvdata/Moruzzi_Site1.csv` (20260522_114828, plain_gridmean)  
**正演:** T04 grid search (264 models, Okada half-space, blind taper 10×5 km)

---

## 1. 同量级参数（≥2 项，T06 acceptance PASS）

| 参数 | Moruzzi | 本研究 | 判定 |
|------|---------|--------|------|
| max_relief | 0.67–0.81 km | **0.776 km** | 同量级 |
| fwhm / 脊宽 | ~20 km | **22.0 km** | 同量级 |
| S/D vs z | z=15 km ↔ S/D~15 km | **S/D_lit=12.88 km** | 差异 14.1% (<20%) |
| D (断层 slip) | 1.5 km (1.0–2.0) | 好解 0.6–1.2 km；最近好解 **1.2 km** | 同量级 |
| θ (dip) | 25° | 最近好解 **25°** | 一致 |

---

## 2. S/D 与 z 耦合

- 观测 **S/D_primary = 12.88 km**（分母 D_lit=1.5 km，仅文献对标）。
- Moruzzi 首选 **z = 15 km**；S/D 与 z 在同一量级，相对偏差 **14.1%**，满足 <20% 阈值。
- T05：S_obs 与 S/D_obs 均落在 RMS 前 10% 好解可行域内。
- **注意:** 好解 z 跨度 20 km（25–45 km），说明 S/D 耦合成立，但 **z 不能由剖面 RMS 单独唯一约束**。

---

## 3. 正演拟合 vs 文献首选

| 最优类型 | θ | z (km) | D (km) | RMS (km) | max_relief (km) |
|----------|---|--------|--------|----------|-----------------|
| Moruzzi preferred | 25 | 15 | 1.5 | — | ~0.7–0.8 |
| 本研究 RMS 最小 | 35 | 45 | 0.8 | 0.142 | 0.606 |
| 本研究形态最优 | 30 | 40 | 1.0 | 0.164 | 0.688 |
| 本研究最近好解 | 25 | 30 | 1.2 | 0.163 | 0.753 |

**解读:** RMS 全局最优偏向深部（z=45 km）和小 slip（D=0.8 km），与 Moruzzi 文献首选不完全一致；形态最优与最近好解更接近文献 θ=25°、D≈1.0–1.2 km，但 z 仍偏深（30–40 km）。这与 T05 weak z-identifiability 一致。

---

## 4. 不可直接对标的量

- **D_geom = 0.029 km**、**D_ridge ≈ 0.017 km**：弧长几何量，不是 Moruzzi 断层 slip（D_lit=1.5 km）。**禁止**用于 S/D 分母。
- **S_excess = 19.33 km²**：Moruzzi Table 2 未直接给出；用于正演拟合，不与文献数值逐项对比。

---

## 5. 数据与方法差异（记录）

1. **剖面:** Kinematic 交互 run 仅导出汇总 CSV；`site1_avg_profile.csv` 由 agent 根据 L0 与 baseline 重建（az=124°，S 误差 0.026 km²）。
2. **Baseline 模式:** plain_gridmean（东西平原 polygon 网格均值），与 Moruzzi 方法类同但 polygon 由用户手绘，存在 run-to-run 差异。
3. **相对旧 baseline (20260519):** 新 Site1 S=19.33 km²（旧 21.21），S/D=12.88（旧 14.14），仍在验收范围内。

---

## 6. T06 Acceptance

- [x] ≥2 项参数与 Moruzzi 同量级（max_relief, fwhm, S/D-z, D, θ）
- [x] S/D_primary ≈ 14 vs z=15 差异 < 20%（实际 14.1%）
