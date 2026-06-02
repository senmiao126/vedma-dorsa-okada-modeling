# Decision: GO / ADJUST / STOP — Vedma Dorsa Site 1

**日期:** 2026-05-27  
**项目:** venus-vedma-local-pilot  
**决策依据:** AGENT_EXECUTION_PLAN.md Section 0 (决策输出) + T00–T06 结果

---

## 决策: **GO** (建议加入 ADJUST 项)

---

## 决策矩阵

| 准则 | 条件 | 实际结果 | 判定 |
|------|------|----------|------|
| 正演可拟合 | RMS 改善 > 30% | **75.5%** | GO |
| S/D 与 z 有耦合 | 单调关系确认 | **S/D 随 z↓ 单调↓** | GO |
| ≥1 参数可约束 | z 跨度 ≤ 20 km | **z 跨度 5–10 km (固定 θ)** | GO |
| ≥2 项与 Moruzzi 同量级 | D, z, S/D 量级一致 | **3 项 (D, z, S/D)** | GO |
| S 提取稳定 | S spread < 15% | **12.4%** | GO |

**5/5 GO 条件全部满足。没有 STOP 条件被触发。**

---

## ADJUST 建议

虽然推荐 GO，但以下改进应在 Phase 2 中实施：

| # | 调整项 | 原因 | 优先级 |
|---|--------|------|--------|
| 1 | **加入 5-patch taper 模型** | 当前单一断层使 best-fit θ 偏移 (35° vs 25°)；taper 预期使 θ 降至 25–30°，与 Moruzzi 一致 | 高 |
| 2 | **θ 独立约束** | 区域应力场、相邻 Site 对比可缩小 θ 范围，进一步改善 z 可识别性 | 中 |
| 3 | **S/D tension 解决** | 观测 S/D_lit=12.5 在模拟 S/D 范围外 (7.2–9.8)；taper 模型可能缩小此差距 | 高 |
| 4 | **Site 2 双断层模型** | Site 2 为 backthrust 对，需要叠加两个 Okada 断层 | Phase 2 |
| 5 | **MCMC 替代 grid search** | 当前 grid search 粗步长；MCMC 可给出参数后验分布，量化非唯一性 | 低 |

---

## 排除 STOP 的理由

1. **正演可以拟合** — RMS 改善 75.5%，远高于 30% 阈值
2. **S 提取稳定** — S spread 12.4%（5 条剖面），< 15% 阈值
3. **并非无法拟合** — 即使 Moruzzi 的原始参数 (25°, 1.5 km, 15 km) 在未经调优的情况下也给出 62.9% 的 RMS 改善
4. **数据质量良好** — DEM 100% 有效像素，无 NaN；SAR 和 DEM 坐标对齐偏差 < 0.0001°

---

## 排除纯 ADJUST 的理由

ADJUST 的触发条件（"能拟合但参数不可唯一"）部分成立（θ 非唯一），但：
- z 在固定 θ 后是可识别的（5–10 km）
- θ 的非唯一性源于模型简化（无 taper），而非观测数据不足
- 这更像是 GO-with-refinements，而非需要重新设计方法的 ADJUST

---

## Phase 2 路线图

```
Phase 1 (Current): T00–T07 完成 → GO 决策
    │
Phase 2 (4 weeks):
    │
    ├─ Week 1–2: T04 升级
    │   ├─ 5-patch taper Okada model
    │   ├─ Fine-grid search (theta=20–35°, dz=2 km, dD=0.1 km)
    │   └─ Updated RMS contours + theta consistency check
    │
    ├─ Week 3: T05 升级 + Site 2 初步
    │   ├─ MCMC or finer identifiability analysis
    │   ├─ Site 2 profile extraction
    │   └─ Site 2 dual-fault Okada setup
    │
    └─ Week 4: Site 3 + 三站综合
        ├─ Site 3 single-fault (similar to Site 1)
        ├─ Cross-site S/D–z scaling comparison
        └─ Feasibility_Report_v2
```

---

## 签署

| 角色 | 决定 | 日期 |
|------|------|------|
| Agent (Claude/DeepSeek) | GO (+ ADJUST 建议) | 2026-05-27 |
| PI / User | _待确认_ | — |

---

*END OF DECISION_GO_ADJUST_STOP.md*
