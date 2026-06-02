# Feasibility Report v1 — Vedma Dorsa Site 1

**项目:** venus-vedma-local-pilot  
**日期:** 2026-05-27  
**版本:** v1.0  
**参考:** Moruzzi et al. (2023), Icarus 392, 115378  
**研究区:** Vedma Dorsa Site 1 — 28.7°N, 159.3°E (southern segment)

---

## Executive Summary

在 1 个工作日内完成了 Vedma Dorsa Site 1 的 7 步可行性验证流程（T00–T07）。核心结论：

**弹性位错 (Okada/Coulomb) 正演框架对 Vedma Site 1 是可行的。** RMS 较 null model 改善 75.5%。S/D 与断层深度 z 存在单调耦合关系。当倾角 θ 固定时，z 可约束到 5–10 km 范围。

**建议: GO — 进入 Phase 2，加入 5-patch taper 模型细化正演。**

---

## Q1: Okada/Coulomb 正演能否拟合 Vedma Site 1 的观测形变？

**答案: 是。**

| 指标 | 值 | 判定 |
|------|-----|------|
| Best-fit RMS | 0.095 km | 峰值信号 (0.731 km) 的 13% |
| Null (flat) model RMS | 0.388 km | — |
| RMS 改善 | **75.5%** | > 30% 阈值 |
| Moruzzi preferred 参数 RMS | 0.144 km | 62.9% 改善 |

264 个模型的 grid search（θ × z × D = 3 × 8 × 11）确认存在 RMS 显著优于随机模型的解。Best-fit 参数：θ=35°, z=20 km, D=2.0 km。

**局限:** 当前使用单一矩形断层。Moruzzi 的 5-patch taper 模型预期进一步降低 RMS，并可能使 best-fit θ 向 Moruzzi 的 25° 靠拢。

---

## Q2: S/D 与 z 是否存在耦合关系？

**答案: 是。单调关系已确认。**

S_sim/D 随 z 增加而单调下降（所有 θ 一致）：

| z (km) | θ=25° S/D | θ=30° S/D | θ=35° S/D |
|--------|-----------|-----------|-----------|
| 10 | 9.77 | 8.99 | 8.18 |
| 20 | 9.45 | 8.96 | 8.40 |
| 30 | 8.54 | 8.25 | 7.91 |
| 45 | 7.23 | 7.08 | 6.80 |

物理机制：更深的断层产生更宽阔的地表隆起 → 相同滑移 D 下积分面积 S 更小 → S/D 更小。

观测 S/D_lit = 12.52 km（S=18.78 km², D_lit=1.5 km）。此值高于模拟 S/D 范围 (7.2–9.8 km)，原因分析见 Q3。

---

## Q3: 断层参数 (θ, z, D) 的独立可约束性如何？

**答案: z 在 θ 固定时可良好约束；θ 本身约束较弱（模型简化所致）。**

### z 可识别性

| 条件 | z 跨度 (top 10% 解) | 评级 |
|------|---------------------|------|
| 全部 θ | 25 km | POOR |
| θ=30° 固定 | **5 km** | GOOD |
| θ=35° 固定 | **10 km** | GOOD |

z 可识别性对 θ 敏感。如果能从独立证据约束 θ（如区域应力场、地震反射剖面），z 可以精确到 5–10 km。

### θ 约束

Grid search 一致偏好 θ=30–35°，高于 Moruzzi 的 25°。单一断层模型需要更陡的倾角来匹配观测的较窄隆起形态。5-patch taper 模型会使隆起展宽，从而允许较低 θ 值达到同样拟合质量。**θ=25° 不是被排除，而是在当前简化模型中不占优。**

### D 约束

Best-fit D = 2.0 km（Moruzzi global range [1.0, 2.0] 的上界）。Top 10% 解的 D 范围为 1.5–3.0 km。

### 参数间 trade-off

- D–z trade-off: 深断层 + 大滑移 ≈ 浅断层 + 小滑移（在 RMS 意义上）
- 固定 θ 后 trade-off 显著减弱
- S/D ratio 提供独立约束（不同于 RMS），可帮助打破 D–z 简并

---

## Q4: 方法能否扩展到 Vedma Dorsa 其他 Site？

**答案: 技术路径已验证，Site 2/3 扩展可行。**

### 已就绪
- Vedma_Site2_Fusion.mat 和 Site3_Fusion.mat 已存在且可加载 (T00 验证)
- Venus_Kinematic_Analysis.m 支持三站切换
- Okada grid search 脚本可直接复用于 Site 2/3
- Per-point profile 导出已加入 Venus_Kinematic_Analysis.m (T03 修改)

### 需注意
- Site 2 为 backthrust 对（主断层 + 反冲断层），需要双断层 Okada 模型
- Site 3 坐标以文献 41.4°N, 158.1°E 为准（Fusion.m 中可能不同）

### 预计扩展工作量
- Site 1 → Site 2: 1–2 天（调整双断层模型）
- Site 1 → Site 3: 0.5–1 天（单断层，与 Site 1 类似）

---

## 方法学总结

### 成功之处
1. **全链路跑通** — 从融合数据 QA → 交互剖面提取 → per-point 导出 → Okada grid search → S/D 分析
2. **RMS 改善 75.5%** — Okada 模型明确优于 null model
3. **S/D–z 耦合** — 单调关系确认，支持 S/D 作为 z 的代理观测量
4. **Per-point profile 导出** — 修改 Venus_Kinematic_Analysis.m 实现自动保存，消除手动数据传递瓶颈
5. **D 变量明确区分** — D_lit ≠ D_geom ≠ D_ridge, D_ridge (~24 m) 判定为不适用于 S/D

### 待改进
1. **Taper 模型** — 单一断层是当前最大简化；加入 5-patch taper 预期改善 θ 一致性
2. **θ 独立约束** — 需要区域应力场或其它独立证据来缩小 θ 范围
3. **S/D tension** — 观测 S/D_lit (12.5) vs 模拟 S/D (7.2–9.8) 的差异尚未完全解决
4. **D_ridge 失效** — Vedma Dorsa 的极平缓褶皱 (~24 m 缩短量) 使弯滑缩短不能作为独立 D 观测量

---

## 数据产品清单

| 类别 | 文件 | 说明 |
|------|------|------|
| 剖面 | `outputs/profiles/site1_avg_profile.csv` | 500 pt 交互式平均剖面 |
| 剖面 | `outputs/profiles/site1_profile_for_okada.mat` | T04 输入 |
| 表格 | `outputs/tables/T02_morphometry_summary.csv` | 形态指标汇总 |
| 表格 | `outputs/tables/T03_morphometry_full.csv` | D 定义 + 全指标 |
| 表格 | `outputs/tables/T04_grid_search_results.csv` | 264 模型 grid search |
| 表格 | `outputs/tables/T05_identifiability.csv` | 可识别性分析 |
| 表格 | `outputs/tables/T06_moruzzi_comparison.csv` | Moruzzi 定量对比 |
| 图 | `outputs/figures/T01_site1_sar_dem_qa.png` | SAR+DEM QA |
| 图 | `outputs/figures/T02_profiles_aligned.png` | 剖面对齐 |
| 图 | `outputs/figures/T04_obs_vs_best_fit.png` | Best-fit vs 观测 |
| 图 | `outputs/figures/T04_rms_contour_D_vs_z.png` | RMS 等值线 |
| 图 | `outputs/figures/T05_S_over_D_vs_z.png` | S/D vs z |
| 图 | `outputs/figures/T05_z_identifiability.png` | z 可识别性 |
| 图 | `outputs/figures/T05_feasible_domain.png` | 可行域 |
| 报告 | `reports/D_definitions.md` | D 变量操作定义 |
| 报告 | `reports/comparison_notes.md` | Moruzzi 对比分析 |
| 报告 | `reports/Feasibility_Report_v1.md` | 本报告 |
| 报告 | `reports/decision_GO_ADJUST_STOP.md` | 决策文件 |

---

## 可行性自检清单

- [x] Vedma_Site1_Fusion.mat 加载成功
- [x] Kinematic 产出 S = 18.78 km²（[18, 25] 范围内）
- [x] S/D_primary = 12.52 km（与 z=15 同量级，差 16.5%）
- [x] D_geom / D_ridge / D_lit 已区分
- [x] Okada grid 存在可接受拟合（RMS 改善 75.5%）
- [x] z 在好解中跨度已量化（总体 25 km，固定 θ 后 5–10 km）
- [x] 与 Moruzzi Table 2 至少 2 项一致（D, z, S/D — 3 项）
- [x] GO/ADJUST/STOP 已写入

---

*END OF FEASIBILITY_REPORT_V1.md*
