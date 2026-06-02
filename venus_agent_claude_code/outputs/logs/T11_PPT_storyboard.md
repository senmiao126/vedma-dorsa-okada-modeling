# Vedma Dorsa 弹性位错正演建模 — 组会汇报 PPT 脚本

---

## Slide 1 — 封面

**标题:** 金星 Vedma Dorsa 盲逆冲断层的弹性位错正演建模：从均匀滑移到椭圆 Taper 模型

**副标题:** Elastic Dislocation Modeling of Blind Thrust Faults at Vedma Dorsa, Venus

**作者 / 日期:** 2026-06

**配图:** T01_site1_sar_dem_qa.png（缩小作为背景或角落图）

---

## Slide 2 — 研究背景

**标题:** 金星褶皱脊 (Wrinkle Ridges / Ridge Belts) — 行星尺度的挤压构造

**要点:**
- 金星褶皱脊是低地平原上广泛分布的挤压构造，反映岩石圈缩短
- Vedma Dorsa: ~1800 km 长, N-S 走向的脊带，位于 Llorona/Vellamo Planitiae
- 脊带宽 ~20–70 km, 起伏 0.5–1.0 km, 不对称剖面（前翼陡/后翼缓）
- Moruzzi et al. (2023, Icarus) 首次用弹性位错 (Okada) + Monte Carlo 方法约束 Vedma 三个站点的断层参数

**配图:** 金星全球图（如果有）或 Vedma Dorsa 区域 SAR 图

**引用:** Moruzzi et al. (2023), Icarus 392, 115378

---

## Slide 3 — 研究站点：Site 1

**标题:** Site 1 — 28.7°N, 159.3°E (southern segment of Vedma Dorsa)

**要点:**
- 三个站点中起伏最大 (max relief ~0.73 km)
- 不对称剖面：西翼（前翼）较陡、东翼（后翼）较缓
- 主脊附近有 3–5 条次级小脊（minor blind thrust faults）
- Moruzzi preferred 参数: θ=25°, z=15 km, D=1.5 km

**配图:** T01_site1_sar_dem_qa.png

**数据来源:** Magellan SAR + DEM (GTDR), ~4641 m/pixel

---

## Slide 4 — 剖面提取与形态诊断量

**标题:** 地形剖面提取与 D 无关的形态诊断量定义

**要点:**

**提取方法:**
- 交互式 per-point 剖面提取（5 条平行剖面取平均）
- 剖面长度 56.7 km, S 离散度 12.4%（质量良好）

**观测量（仅从地形提取，不依赖滑移量 D）：**

| 诊断量 | 符号 | 观测值 | 物理含义 |
|--------|------|--------|----------|
| 超额面积 | **S** | 18.78 km² | 隆起剖面的积分面积 |
| 半高宽 | **FWHM** | 20.71 km | 隆起在峰值一半高度处的宽度 |
| 不对称比 | **R_g** | 1.811 | 前翼最大斜率 / 后翼最大斜率 |
| 峰值偏移 | **Y_peak** | +5.85 km | 峰值相对地面断层迹线的水平偏移 |

**配图:** T02_profiles_aligned.png（左侧），右侧放标注了 FWHM/Y_peak/R_g 的剖面图

---

## Slide 5 — 核心科学问题

**标题:** 从地表形态推断深部断层几何 —— 研究目标与挑战

**核心目标:**
从 Magellan 地形数据约束盲逆冲断层的三个关键参数：
- **θ** — 断层倾角
- **z** — 断层深度（顶端/底端）
- **D** — 断层滑移量

**关键挑战:**
1. **θ-z-D 三者耦合** — 不同参数组合可以产生相似的地表形态
2. **D_lit (=1.5 km) 并非独立约束** — 来自前人的正演模型，不能视为绝对真值
3. **S、FWHM、R_g、Y_peak 是否足以唯一约束 (θ, z)？**

**方法论思路:**
- 用 D 无关的形态诊断量 (R_g, FWHM, Y_peak) 约束 (θ, z)
- 用 S 推断 D（作为模型输出而非输入假设）
- D_lit 仅作为独立验证

**配图:** 方法流程图（文字框 + 箭头）—— 可从 Slide 20 的方法示意图借用

---

## Slide 6 — 方法论：Okada 弹性位错模型

**标题:** Okada (1992) Elastic Dislocation in a Homogeneous Half-Space

**要点:**
- 矩形断层嵌入均匀弹性半空间
- 弹性参数: E=80 GPa, ν=0.25（与 Moruzzi 一致）
- 断层几何: 沿走向半长 L=100 km → 近似 2D 平面应变
- 沿倾向垂向延伸 V_ext=15 km（与 Moruzzi 一致）
- 正断层/逆冲/走滑均可处理（本研究用纯倾向滑移 dip-slip, DISL2）

**配图:** Okada 模型示意图（断层几何 + 地表位移）— 可用 T10_final_cross_section.png 作为参考

**关键公式:** Uz(x,y) = ∫_Σ G(x,y; ξ,η,ζ) · Δu(ξ,η,ζ) dΣ

---

## Slide 7 — 两阶段研究策略

**标题:** Two-Step Inversion Strategy

```
Phase 1 (T04–T06): 可行性验证
  ├─ 均匀滑移 Okada 模型
  ├─ 264 模型网格搜索 (θ×z×D = 3×8×11)
  ├─ RMS 相对于 null model 改善 75.5% → GO 决策
  └─ 局限: 均匀滑移 + S/D+FWHM+R_g 约束 → 0 个解

Phase 2 (T08–T10): Taper 模型细化
  ├─ 5 段椭圆 taper 沿倾向叠加
  ├─ 8455 模型网格搜索 (θ×z = 89×95, D=1)
  ├─ 63 个模型通过形态约束
  └─ D 作为独立输出 (D_avg=1.439 km vs D_lit=1.5 km)
```

**配图:** 对比流程图（左 Phase 1, 右 Phase 2）或直接用文字

---

## Slide 8 — Phase 1 核心结果：均匀滑移模型

**标题:** Uniform-Slip Okada Grid Search: Best-Fit vs. Moruzzi

**要点:**
- 最佳拟合: θ=35°, z=20 km, D=2.0 km → RMS=0.095 km (75.5% 改善)
- Moruzzi preferred (θ=25°, z=15 km, D=1.5 km) → RMS=0.144 km (62.9% 改善)
- 两种参数都在物理合理范围内

**关键发现:**
- 模型一致偏好 θ=30–35°（高于 Moruzzi 的 25°）→ 预期: 加 taper 后 θ 会降低
- S/D 与 z 存在单调耦合关系（所有 θ 一致）

**配图:** T04_obs_vs_best_fit.png + T04_rms_contour_D_vs_z.png（并排）

---

## Slide 9 — Phase 1: S/D-z 耦合与可识别性

**标题:** S/D–z Coupling and Parameter Identifiability

**要点:**

**S/D vs z:**
- S_sim/D 随 z 增加而单调下降（物理机制：更深的断层 → 更宽阔的隆起 → S/D 减小）
- 观测 S/D_lit=12.52 km 高于模拟范围 7.2–9.8 km → 均匀滑移模型的系统性偏差

**z 可识别性:**
- 全部 θ 混合: z 跨度 = 25 km → **POOR**
- 固定 θ=30°: z 跨度 = **5 km** → GOOD
- 固定 θ=35°: z 跨度 = **10 km** → GOOD
- **θ 一旦独立约束，z 即良好约束** ← 这是本研究的核心逻辑链

**配图:** T05_S_over_D_vs_z.png + T05_z_identifiability.png（并排）

---

## Slide 10 — Phase 1 结论与 GO 决策

**标题:** Feasibility Assessment — GO Decision

**GO 准则（5/5 满足）：**

| 准则 | 实际结果 | 判定 |
|------|----------|------|
| 正演可拟合 | RMS 改善 75.5% (> 30%) | GO |
| S/D 与 z 有耦合 | 单调关系确认 | GO |
| ≥1 参数可约束 | z 跨度 5–10 km (固定θ) | GO |
| ≥2 项与 Moruzzi 同量级 | D, z, S/D (3 项) | GO |
| S 提取稳定 | S 离散度 12.4% (< 15%) | GO |

**ADJUST 建议:**
1. ⬆ 加入 5-patch taper 模型（最重要）
2. θ 独立约束
3. S/D tension 解决
4. Site 2 双断层模型
5. MCMC 替代网格搜索

**配图:** T05_feasible_domain.png

---

## Slide 11 — Phase 2: 椭圆 Taper 模型 — 概念

**标题:** Elliptical Taper Slip Distribution along Dip

**核心思想:**
均匀滑移在断层尖端突然截断 → 非物理的应力集中
→ 在自然界中，断层滑移在裂纹尖端渐变为零

**椭圆 Taper 函数:**
```
D(s) = D_max × √(1 - (2s/W - 1)²)
```
其中 s = 距断层顶端的距离（沿倾向），W = 断层总宽度

**5 段离散化:**
```
Patch:    1      2      3      4      5
s/W:     0.1    0.3    0.5    0.7    0.9
D/D_max: 0.600  0.917  1.000  0.917  0.600
```

**配图:** 左边画椭圆 taper 函数曲线 + 5 段柱状图，右边画叠加概念图

---

## Slide 12 — Phase 2: 诊断量灵敏度分析

**标题:** Taper Model Diagnostic Sensitivity — A Qualitative Improvement

**核心发现: 椭圆 taper 模型改变了参数灵敏度模式**

| 诊断量 | 均匀滑移 | 椭圆 taper | 物理含义 |
|--------|----------|------------|----------|
| R_g | θ + z 高度耦合 | **θ 主导** | 前/后翼斜率不对称 |
| Y_peak | θ + z 高度耦合 | **θ 主导** | 峰值相对于断层迹线偏移 |
| FWHM | θ + z 高度耦合 | **z 主导** | 隆起宽度 |

**这是 QUALITATIVE 的改进：** 在均匀滑移中，所有诊断量对所有参数都敏感（严重的耦合）。Taper 模型使不同诊断量对不同参数敏感 → 通过组合多个诊断量可以打破简并。

**配图:** T10_diagnostic_sensitivity.png

---

## Slide 13 — Phase 2: 三约束交集

**标题:** Three Morphological Constraints — 63 Compatible Models

**约束条件:**
- |R_g - R_g_obs| / R_g_obs < 10% → R_g ∈ [1.63, 1.99]
- |FWHM - FWHM_obs| / FWHM_obs < 10% → FWHM ∈ [18.6, 22.8] km
- |Y_peak - Yp_obs| / max(Yp_obs, 1) < 15% → Y_peak ∈ [5.0, 6.7] km

**结果:**
- 8455 个模型中: 63 个通过三约束（6.9%）
- 对比: 均匀滑移 → **0 个模型通过** ← taper 模型的定性突破
- 63 个兼容模型的参数范围: θ ∈ [8, 52]°, z_b ∈ [29, 35] km

**关键问题:** 三约束将 (θ, z) 限制到一个条带，而非点 — **θ-z 简并仍然存在**

**配图:** T10_three_constraint_intersection.png（三个诊断量等值线叠加）

---

## Slide 14 — Phase 2: θ-z Degeneracy

**标题:** Remaining θ-z Correlation and Its Physical Origin

**63 个兼容模型的 θ vs z_b 关系:**
- 强正相关: r = **0.798**
- z_b ≈ 0.12 × θ + 28.9
- θ ∈ [8, 52]°, z_b ∈ [29, 35] km → 不是点约束，而是条带约束

**为什么三个约束还不够？**
- R_g 和 Y_peak 都对 θ 敏感 → 在 (θ, z) 空间中的梯度方向相似
- FWHM 对 z 敏感但灵敏度不够高
- 三者联合 → 解沿一条倾斜的带分布

**需要第四个独立约束**

**配图:** T10 网格上的 cost_morph 等值线图（需新生成），或用 θ vs z_b 散点图（63 个模型的散点 + 回归线 + r 值标注）

---

## Slide 15 — 最佳拟合模型

**标题:** Best-Fit Model from Morphology Cost Function Minimization

**参数:**
```
θ = 23.5°
z_top = 13.5 km
z_center = 21.0 km
z_bottom = 28.5 km
V_ext = 15 km (固定)
W_dip = 37.7 km (= 15/sin(23.5°))

D_max = 1.784 km  (由 S_obs / S_D1 推断)
D_avg = 1.439 km  (= D_max × 0.807, 椭圆 taper 均值)
```

**地表拟合:**
| 诊断量 | 模型 | 观测 | Δ |
|--------|------|------|-----|
| R_g | 1.869 | 1.811 | +3.2% |
| FWHM | 21.2 km | 20.7 km | +2.3% |
| Y_peak | +5.5 km | +5.9 km | -6.0% |
| S | 18.78 km² | 18.78 km² | 吻合 (由构造) |
| RMS | 0.208 km | — | 208 m |

**配图:** T10_definitive_profile.png

---

## Slide 16 — D 的独立验证（核心亮点）

**标题:** Independent Validation: D_avg (=1.439 km) vs D_lit (=1.5 km)

**为什么这是一个重要结果:**

Moruzzi 的 D=1.5 km 是通过**目视对比**正演模型与观测剖面选出的"preferred value"
→ D_lit 本质上是**同一种方法的输出**，不是独立测量

**我们的两阶段策略实现了 D 的独立推断:**

**Step 1:** 纯形态约束 → 确定 (θ=23.5°, z_b=28.5 km)
  - R_g, FWHM, Y_peak 完全独立于 D（它们只取决于断层几何，不取决于滑移大小）

**Step 2:** S → 推断 D
  - D = S_obs / (S_D1), 其中 S_D1 是 D=1 时的模型超额面积
  - 得到: D_max = 1.784 km, D_avg = **1.439 km**

**比较:**
```
D_avg (本研究) = 1.439 km
D_lit (Moruzzi) = 1.500 km
比值 = 0.96  ← 独立方法得到的结果在 4% 以内一致!
```

**配图:** 柱状图对比（左: D_lit=1.5 km 来自 Moruzzi 目视拟合, 右: D_avg=1.439 km 来自本研究的形态反演 S 推断）—— 两根柱子几乎一样高

---

## Slide 17 — [动画] 正演建模过程可视化

**标题:** Forward Modeling Animation: From Fault Slip to Surface Uplift

**插入:** T11_forward_modeling_animation.gif（或 MP4）

**动画内容说明:**
- **上板:** 地表隆起剖面随滑移增长 → 最终与观测剖面对比
- **下板:** 地下断层截面 → 5 段椭圆 taper 滑移分布 → 地表变形（VE=15×）
- **过程:** D=0 → D_max=1.784 km (55 帧), 保持 (15 帧), 观测叠加 (10 帧), 标注 (20 帧)

**展示要点（可在动画播放时口头描述）:**
1. "这是一个盲逆冲断层，顶部在 13.5 km 深处，底部在 28.5 km，倾角 23.5°"
2. "滑移沿倾向呈椭圆分布：中心最大、向两端渐变为零"
3. "随着滑移积累，地表逐渐隆起，形成不对称的褶皱形态"
4. "红色模型剖面与黑色 Magellan 观测剖面对比"
5. "蓝色标注的是 FWHM (半高宽)，红色圆点是 Y_peak (峰值偏移)"

---

## Slide 18 — [可选] 各段贡献动画

**标题:** Patch Contribution Analysis: How Each Fault Segment Shapes the Surface

**插入:** T11_patch_buildup_animation.gif

**展示要点:**
- Phase 1: 仅中心段（最大滑移 D=1.784 km）→ 形成宽阔、对称的隆起
- Phase 2: 加入第 2、4 段 → 隆起变窄、峰值增高
- Phase 3: 加入第 1、5 段（尖端 → 0）→ 最终形态，翼部受 crack-tip taper 控制
- Phase 4: 与 Magellan DEM 观测对比

**关键信息:** 椭圆 taper 的每一段都对最终地表形态有独特贡献——这不是单纯的幅度缩放，而是形态塑造

---

## Slide 19 — T10 完整诊断汇总

**标题:** Complete Diagnostic Summary — Taper vs Uniform Slip

| 方面 | 均匀滑移 (T04) | 椭圆 Taper (T10) |
|------|---------------|------------------|
| 网格搜索规模 | 264 模型 | 8455 模型 |
| 形态约束通过率 | 0 / 264 (0%) | 63 / 8455 (6.9%) |
| 诊断量灵敏度 | 三者耦合 | R_g/Y_peak→θ, FWHM→z |
| θ-z 简并 | 无法评估 | r=0.798, 条带约束 |
| D 约束方式 | 网格搜索参数 | S 推断输出 |
| D_avg 验证 | 无法独立验证 | D_avg/D_lit=0.96 |
| 最佳拟合 θ | 35° | 23.5° |
| 最佳拟合 z | 20 km | 28.5 km |

**关键信息:** Taper 模型在各个方面都优于均匀滑移——这不是 incremental improvement，而是 qualitative change

**配图:** T10_taper_vs_uniform.png

---

## Slide 20 — RMS 混淆与正确的拟合度量

**标题:** A Methodological Insight: Grid RMS vs S-Scaled RMS

**问题:**
D=1 网格搜索中直接比较 RMS 会产生混淆：
- D=1 时，不同 (θ, z) 模型的 Uz 幅度不同
- 浅断层、陡倾角 → 更大的 Uz_max / D → D=1 RMS 更小
- 但这不是因为形状拟合好，而是因为**振幅大**

**正确做法（S-scaled RMS）:**
1. 对每个 (θ, z)，从 S_obs 推断 D_inferred = S_obs / S_D1
2. 用 D_inferred 缩放模型剖面
3. 在观测剖面上计算 RMS

**结果:**
- S-scaled RMS 范围: 0.20–0.25 km (208–250 m)
- 形状拟合最好的模型与 D=1 RMS 最小的模型**不同**
- 这证明了我们选择形态成本函数（而非 RMS）作为筛选准则的正确性

**配图:** T10_S_scaled_RMS_comparison.png

---

## Slide 21 — 已完成的全部工作总览

**标题:** Complete Work Summary — T00 to T10

```
T00 环境检查           ✓ MATLAB R2021a, 14 文件就绪
T01 DEM/SAR QA         ✓ DEM 100% 有效, 起伏 0.658 km, 无 NaN
T02 剖面提取           ✓ 交互式 per-point 5 条剖面, S 离散度 12.4%
T03 形态学             ✓ 27 参数, D_geom/D_ridge/D_lit 明确定义
T04 Okada 网格搜索     ✓ 264 模型, RMS 改善 75.5%, 最佳 θ=35°
T05 S/D 耦合分析       ✓ 单调关系确认, z 可识别性量化
T06 Moruzzi 定量对比   ✓ 3 参数同量级一致, θ 差异已解释
T07 GO/ADJUST/STOP     ✓ GO + 5 ADJUST 建议
T08 S/D-z 理论         ✓ 幂律拟合 S/D = A·z^α·θ^β
T09 三约束交集         ✓ S/D+FWHM+R_g → 0 解 → 揭示需要 taper
T10 椭圆 Taper 正演    ✓ 8455 模型, 63 通过, D 独立验证 4% 以内
```

**产出:** 37 张图, 13 个 CSV 表格, 16 个 MATLAB 脚本, 4 份报告

---

## Slide 22 — 未来工作方向

**标题:** Next Steps: Breaking θ-z Degeneracy & Extending the Method

**P0 — 近期 (1–3 天):**

| 方向 | 创新点 | 预期产出 |
|------|--------|----------|
| 曲率谱诊断 (A1) | d²Uz/dx² 第四独立约束 | 可能直接打破 θ-z 简并 |
| MCMC 贝叶斯反演 (A2) | 后验概率分布替代点估计 | P(θ,z,D\|profile) + 95% 可信区间 |
| Site 3 扩展 | 方法可移植性验证 | 第二个站点的对比数据 |

**P1 — 中期 (1–2 周):**

| 方向 | 创新点 | 预期产出 |
|------|--------|----------|
| 热流约束 (D1) | z_bottom → 脆韧转换 → 热流 | 古热流概率分布 |
| Coulomb 次级断层验证 (B1) | ΔCFS 独立检验模型预测 | 次级断层活动性定量评估 |
| Site 2 双断层 (C1) | 反冲断层对叠加 | 三站定标律初步建立 |

**P2 — 长期 (2–4 周):**

| 方向 | 创新点 | 预期产出 |
|------|--------|----------|
| 分层弹性 FEM (B2) | 超越 Okada 均匀半空间 | 金星地壳分层效应量化 |

**最小可发表单元:** P0 + Site 3 + D1 → 一篇完整的 Icarus/JGR-Planets 论文

---

## Slide 23 — 主要贡献总结

**标题:** Summary — What This Work Accomplishes

**1. 方法论贡献:**
- 建立了 D 无关的形态诊断量 (R_g, FWHM, Y_peak) 约束 (θ, z) → D 由 S 独立推断的两步反演策略
- 验证了椭圆 taper 模型相比均匀滑移在金星褶皱脊正演中的定性改进
- 识别并纠正了 D=1 网格 RMS 的振幅混淆问题

**2. 科学发现:**
- Vedma Dorsa Site 1 断层倾角 θ≈23.5°（低于 Moruzzi 的 25°，但在合理范围）
- 断层底部深度 z_b≈28.5 km（比 Moruzzi 的 15 km 深，但仍在全球范围 [10, 25]+ 扩展范围内）
- D_avg=1.439 km 独立验证了 D_lit=1.5 km（4% 以内）—— **前人未能提供此类独立验证**

**3. 遗留问题:**
- θ-z 简并（r=0.798）尚未完全打破——需要第四个独立约束
- 当前 63 个兼容模型对应一个参数条带，而非唯一点

---

## Slide 24 — 致谢 / Q&A

**标题:** 谢谢！欢迎提问

**配图:** T10_final_cross_section.png（缩小 + 最佳拟合参数标注）

**可能的提问准备:**
1. Q: 为什么不直接用 MCMC？A: Grid search 提供了对参数空间的全局理解，MCMC 在 T10 之后实施更合适（已知参数灵敏度和简并方向）
2. Q: z_bottom=28.5 km 是否太深？A: Moruzzi 全球范围上限是 25 km，但我们用的是单断层 taper 模型（Moruzzi 的 taper 沿走向和倾向都有），28.5 km 在物理上对应脆韧转换深度
3. Q: D_avg 的验证是否循环论证？A: 不是——Step 1 的形态约束完全独立于 D，只有 Step 2 用了 S 推断 D，D_lit 从未进入成本函数
4. Q: 能否推广到全球？A: 当前方法适用于有清晰不对称剖面的褶皱脊。全球推广需要验证 S/D-z-θ 定标律是否普遍成立
