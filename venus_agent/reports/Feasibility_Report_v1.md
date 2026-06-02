# Feasibility Report v1 — Vedma Dorsa Site 1 Local Pilot

**Project:** venus-vedma-local-pilot  
**Site:** Moruzzi (2023) Site 1 — 28.7°N, 159.3°E  
**Date:** 2026-05-22  
**Pipeline:** T00–T06 complete (local Fusion.mat + Kinematic CSV + Okada grid search)

---

## Executive Summary

本地已有 `Vedma_Site1_Fusion.mat` 与 Kinematic 交互结果的前提下，Site 1 **可行性验证基本完成**。S 提取稳定，S/D 与 Moruzzi z=15 km 同量级，Okada 正演可显著拟合观测剖面。但 **断层深度 z 在好解中跨度达 20 km**，参数不能由剖面 RMS 唯一约束。

**决策: ADJUST** — 进入下一阶段需联合 morphometry（峰位、不对称性、FWHM）或多剖面约束，而非纯 RMS grid search。

---

## 1. 数据与流程摘要

| 阶段 | 状态 | 关键结果 |
|------|------|----------|
| T00 环境 | PASS | MATLAB R2021a + IPT；Fusion.mat 可加载 |
| T01 QA | PASS | Z_fused 194×193；NNE 脊带可见；去趋势 relief≈0.68 km |
| T02 Kinematic | PASS | S=19.33 km²；max_relief=0.776 km；5 剖面 S 离散 9.9% |
| T03 D 定义 | PASS | D_lit / D_geom / D_ridge 已区分；S/D_lit=12.88 km |
| T04 正演 | PASS | 264 models；RMS 改善 63.5%；best RMS=0.142 km |
| T05 可识别性 | PASS | z 跨度 20 km (weak)；S_obs 在可行域内 |
| T06 Moruzzi 对比 | PASS | ≥5 项同量级；S/D vs z 偏差 14.1% |

**数据来源:** 无 PDS 下载；Fusion.mat + `csvdata/Moruzzi_Site1.csv`。

---

## 2. 核心观测指标（Site 1, 20260522）

| 指标 | 值 |
|------|-----|
| S_mean | 19.33 km² |
| max_relief | 0.776 km |
| fwhm | 22.0 km |
| S/D_lit (D=1.5 km) | 12.88 km |
| D_geom | 0.029 km（非 slip） |
| L0 | 59.7 km |

---

## 3. 正演与可识别性

- **Grid:** θ∈[25,30,35]°, z∈[10–45] km, D∈[0.6–3.0] km  
- **Best RMS:** θ=35°, z=45 km, D=0.8 km, RMS=0.142 km  
- **Nearest good to obs:** θ=25°, z=30 km, D=1.2 km, S/D=14.0 km  
- **Top 10% RMS spans:** z=20 km, D=0.6 km, θ=10°  

正演**能拟合**（RMS 比中位模型低 >30%），但 RMS 最优与 Moruzzi 文献首选 (θ=25, D=1.5, z=15) **不一致**，说明需多目标或 morphometry 约束。

---

## 4. 可行性问题 Q1–Q4

### Q1: 本地 Fusion + Kinematic 流程能否稳定提取 S？

**是。** Site 1 新 run：S=19.33 km²（验收 18–25），5 剖面相对离散 9.9%（<15%），max_relief=0.776 km（0.6–1.0）。`Z_fused` 100% 有效，脊带清晰。

### Q2: 观测 S/D 是否与 Moruzzi 深度 z 同量级耦合？

**是。** S/D_lit=12.88 km vs Moruzzi z=15 km，相对偏差 14.1%（<20%）。T05 显示 S_obs 与 S/D_obs 均落在正演好解可行域内。耦合关系成立，但 z 本身不可唯一。

### Q3: Okada/Coulomb 正演能否拟合观测剖面？

**是。** 264 组参数中 RMS 最小 0.142 km，较中位模型改善 63.5%。`T04_obs_vs_best_fit.png` 显示主隆起段可拟合；西段 10–30 km 低幅隆起拟合较差（可能与剖面方位重建或参考面有关）。

### Q4: 断层参数 (θ, D, z) 能否由剖面拟合唯一约束？

**不能完全唯一。** z 在好解中跨度 20 km（weak identifiability）；RMS 最优与形态/文献最优分离。D 相对可约束（好解 0.6–1.2 km）；θ 在 25–35° 均可产生低 RMS。

---

## 5. 与 Moruzzi (2023) 对比要点

详见 `comparison_notes.md` 与 `T06_moruzzi_comparison.csv`。

- **同量级:** max_relief, fwhm, D, θ, S/D–z 关系  
- **差异:** 本研究 RMS 最优 z 偏深；观测 S 略低于旧 baseline（19.3 vs 21.2 km²）  
- **禁止混用:** D_geom、D_ridge 不作断层 slip

---

## 6. 风险与限制

1. 剖面 CSV 为 agent 重建，非 Kinematic 直接导出；T04/T05 结论依赖 az=124° 重建精度。  
2. Site2 CSV 存在但未纳入本 pilot（仅 Site1 标准）。  
3. 未做反演/MCMC；grid search 为可行性扫描，非最终反演。  
4. Coulomb 路径需 `okada_source_conversion` 优先于外部 mex，否则 batch 失败。

---

## 7. 建议下一步（ADJUST 路径）

1. **Kinematic 增加 profile 导出** — 避免重建误差。  
2. **联合目标函数** — RMS + 峰位 + 不对称性 + FWHM（已有 `compute_site1_profile_metrics.m`）。  
3. **收紧 z 先验** — 利用 S/D–z 关系或 Moruzzi 热流讨论作 soft constraint。  
4. **Site 2/3 扩展** — 用户已有 Site3 CSV，可作独立验证。  
5. **Phase 2** — 若 ADJUST 后 z 跨度 <10 km，升级为 GO 并做 Coulomb 反演/不确定性量化。

---

## 8. 交付物清单

```
outputs/figures/   T01, T04, T05 QA & fit figures
outputs/tables/    T02–T06 CSV tables
outputs/profiles/  site1_avg_profile.csv
outputs/logs/      T00–T05 logs, task_log.md
reports/           D_definitions.md, comparison_notes.md, this report, decision doc
full_map/          agent_site1_t02_t03.m, t04, t05
csvdata/           Moruzzi_Site1.csv (canonical kinematic)
```

---

*End of Feasibility Report v1*
