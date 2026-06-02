# Decision: ADJUST

**Project:** venus-vedma-local-pilot  
**Site:** Vedma Dorsa Site 1 (28.7°N, 159.3°E)  
**Date:** 2026-05-22  
**Report:** Feasibility_Report_v1.md

---

## Decision Matrix (from AGENT_EXECUTION_PLAN §0)

| 结论 | 条件 | 本 pilot |
|------|------|----------|
| **GO** | 正演可拟合 + S/D 与 z 有耦合 + 至少 1 个参数可约束 | 部分满足 |
| **ADJUST** | 能拟合但参数不可唯一 → 加 morphometry 联合约束 | **匹配** |
| **STOP** | 无法拟合或 S 提取不稳定 | 不满足 |

---

## Rationale

### 支持继续（非 STOP）

- S 提取稳定：S=19.33 km²，剖面离散 9.9%，max_relief=0.776 km  
- S/D_lit=12.88 km 与 Moruzzi z=15 km 偏差 14.1%（<20%）  
- Okada 正演 RMS 改善 63.5%，观测落在好解可行域  

### 不支持直接 GO

- **z 不可唯一：** 好解 z 跨度 20 km（weak identifiability）  
- **RMS 最优 ≠ 文献最优：** best RMS 为 z=45/D=0.8，与 Moruzzi preferred (z=15/D=1.5) 分离  
- **剖面重建：** Kinematic 未导出逐点 profile，存在 agent 重建不确定性  

---

## Recommended Actions

1. 修改 `Venus_Kinematic_Analysis.m` 导出 `site1_avg_profile.csv`（避免重建）  
2. T04 扩展为多目标：RMS + morphometry（峰位、FWHM、Sw/Se）  
3. 在 z∈[10,25] km 子域重跑 grid，检验 z 跨度是否收窄  
4. 完成上述后复评 → 若 z 跨度 ≤10 km 且 morph 最优接近文献，升级为 **GO**

---

## Q1–Q4 速答

| 问题 | 答案 |
|------|------|
| Q1 S 提取可行？ | **是** |
| Q2 S/D–z 耦合？ | **是**（同量级，14% 偏差） |
| Q3 正演可拟合？ | **是**（RMS↓63.5%） |
| Q4 参数可唯一？ | **否**（z weak；需 ADJUST） |

---

**Final decision: ADJUST**
