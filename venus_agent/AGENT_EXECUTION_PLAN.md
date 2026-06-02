# AGENT_EXECUTION_PLAN.md

# Vedma Dorsa Site 1 — 本地数据 + 既有 MATLAB 代码可行性验证计划

**版本:** v2.0-local  
**工作区:** `C:\venus\venus_agent`  
**项目根目录:** `C:\venus`  
**周期:** 4–8 周  
**主参考:** Moruzzi et al. (2023), Icarus 392, 115378  
**配置文件:** `config/site1.yaml`

---

## 0. 项目元数据

| 字段 | 值 |
|------|-----|
| project_id | venus-vedma-local-pilot |
| pilot_site | Site 1 — 28.7°N, 159.3°E |
| research_goal | 1–2 个月内验证 S/D 耦合 + Okada/Coulomb 正演反演在 Vedma Site 1 是否可行 |
| deliverable | Feasibility_Report_v1 + Moruzzi 定量对比表 + 可复现 MATLAB 流程 |

### 决策输出

| 结论 | 条件 |
|------|------|
| **GO** | 正演可拟合 + S/D 与 z 有耦合 + 至少 1 个参数可约束 |
| **ADJUST** | 能拟合但参数不可唯一 → 加 morphometry 联合约束 |
| **STOP** | 无法拟合或 S 提取不稳定 |

---

## 1. 本地资源清单（禁止从 PDS 重复下载）

### 1.1 原始数据（已存在，仅校验）

| 类型 | 路径 | 用途 |
|------|------|------|
| Stereo DEM 镶嵌 | `C:\venus\stereo high\mosaic_allstereo.img` | 主高程（~600 m 分辨率） |
| GTDR 高程 | `C:\venus\GTDR\gtdr_merc.img` | Stereo 空洞修补 |
| SAR MIDR | `C:\venus\full_map\fmidr_*.img` + `.xml` | 定位、剖面交互 |
| 全球图 | `C:\venus\Venus_Global_Map.mat` | 背景（可选） |

### 1.2 已处理融合产品（优先直接使用）

| 文件 | 说明 |
|------|------|
| `C:\venus\full_map\Vedma_Site1_Fusion.mat` | **主 pilot**（28.7°N, 159.3°E） |
| `C:\venus\full_map\Vedma_Site2_Fusion.mat` | 扩展用（37.5°N, 152.6°E） |
| `C:\venus\full_map\Vedma_Site3_Fusion.mat` | 扩展用 |
| `C:\venus\full_map\Vedma_Site1_SAR.tif` / `_DEM.tif` | GeoTIFF 导出（若存在） |

MAT 内关键变量: `sar_mosaic`, `lon_sar`, `lat_sar`, `Z_fused`, `lon_final_dem`, `lat_final_dem`, `site_cfg`

### 1.3 既有 MATLAB 代码

| 脚本 | 路径 | 功能 |
|------|------|------|
| `Venus_Data_Fusion.m` | `C:\venus\金星处理代码\` | SAR+Stereo+GTDR 融合 → 保存 Site MAT |
| `build_sar_mosaic.m` | 同上 | SAR 镶嵌 |
| `crop_stereo_dem.m` | 同上 | Stereo 裁剪 |
| `read_gtdr_dem.m` | 同上 | GTDR 读取 |
| `Venus_Kinematic_Analysis.m` | `C:\venus\full_map\` | 剖面提取、S、Moruzzi 对照 |
| `compute_site1_profile_metrics.m` | `C:\venus\full_map\` | 形态指标 |
| `flexural_slip_restore.m` | `C:\venus\full_map\` | 弯滑缩短量 D_ridge / D_full |

### 1.4 Coulomb / Okada

| 资源 | 路径 |
|------|------|
| Coulomb 3.4 | `C:\venus\coulomb3402\` |
| Site1 参考输入 | `C:\venus\coulomb3402\coulomb_cui_set\Site1_Vedma_Moruzzi2023.inp` |
| Okada 实现 | `C:\venus\coulomb3402\sources\Okada_halfspace_one.m` |

### 1.5 已有 kinematic 结果

- 最新 Site1 CSV: `C:\venus\full_map\Moruzzi_Site1_profiles_20260519_115450.csv`
- S_mean_km2 ≈ 21.21 | S_over_D_primary ≈ 14.14 | max_relief_km ≈ 0.815 | fwhm_km ≈ 20.6

### 1.6 已知代码差异（须记录）

| 项 | Fusion.m | Kinematic.m | 文献 |
|----|----------|-------------|------|
| Site1 crop_margin | ±3° | ±2° | — |
| Site3 中心 | 41.4°N, 158.1°E | 42°N, 159°E | 以文献为准 |
| D 含义 | — | D_geom=弧长差; D_lit=Moruzzi slip | 勿混用 |

---

## 2. 目录结构

```
C:\venus\
├── venus_agent\                    # 本 agent 工作区
│   ├── AGENT_EXECUTION_PLAN.md
│   ├── config\site1.yaml
│   ├── outputs\                    # agent 统一输出（运行 T00 时创建）
│   │   ├── figures\
│   │   ├── tables\
│   │   ├── profiles\
│   │   └── logs\
│   └── reports\
├── 金星处理代码\
├── full_map\
└── coulomb3402\
```

---

## 3. 任务依赖图

```
T00 环境校验
  → T01 Fusion.mat QA
  → T02 Kinematic 剖面导出
  → T03 D 定义 + morphometry
  → T04 Okada grid search
  → T05 S/D 耦合 + 可识别性
  → T06 Moruzzi 对比
  → T07 可行性报告 + GO/ADJUST/STOP
```

---

## 4. 分步任务

### TASK T00 | 环境与本地资源校验

- **duration:** 0.5 day
- **depends_on:** 无

**actions:**

1. 确认 MATLAB 可用（需 Image Processing Toolbox）
2. 检查文件存在性:

```matlab
assert(exist('C:\venus\full_map\Vedma_Site1_Fusion.mat','file')==2);
assert(exist('C:\venus\full_map\Venus_Kinematic_Analysis.m','file')==2);
assert(exist('C:\venus\coulomb3402\coulomb_cui_set\Site1_Vedma_Moruzzi2023.inp','file')==2);
```

3. 创建 `C:\venus\venus_agent\outputs\{figures,tables,profiles,logs}` 与 `reports\`
4. 加载 Site1 MAT 打印摘要

**outputs:** `outputs/logs/T00_env_check.txt`

**acceptance:**

- [ ] Vedma_Site1_Fusion.mat 存在且可 load
- [ ] DEM 非空，中心 ≈ 28.7°N, 159.3°E

**fallback:** MAT 缺失 → 运行 `C:\venus\金星处理代码\Venus_Data_Fusion.m`，选 Site 1；**不要**从 PDS 下载

---

### TASK T01 | 融合数据 QA

- **duration:** 0.5 day
- **depends_on:** T00

**actions:**

1. 加载 `Vedma_Site1_Fusion.mat`
2. 绘制 SAR + DEM QA 图，标 Moruzzi 中心
3. 确认拟合用 `Z_fused`（非 GTDR alone）

**outputs:** `outputs/figures/T01_site1_sar_dem_qa.png`, `outputs/logs/T01_dem_stats.txt`

**acceptance:**

- [ ] 可见 N-S 脊带
- [ ] 峰高量级 0.5–1 km

---

### TASK T02 | 运行 Venus_Kinematic_Analysis（Site 1）

- **duration:** 1–2 days（含人工交互）
- **depends_on:** T01

**actions:**

1. `cd('C:\venus\full_map');` 运行 `Venus_Kinematic_Analysis.m`，选 Site 1
2. 交互: 剖面西端 → 东端 → 沿脊走向点；西侧/东侧平原 polygon
3. 参数见 `config/site1.yaml` → `kinematic` 段
4. 导出 `outputs/profiles/site1_avg_profile.csv`（列: x_km, elev_km, z_ref_km, relief_km）

**outputs:**

- `outputs/profiles/site1_avg_profile.csv`
- `outputs/tables/T02_morphometry_summary.csv`
- Kinematic 自动 CSV（`Moruzzi_Site1_profiles_*.csv`）

**acceptance:**

- [ ] S_mean_km2 在 18–25 km²（已有 ~21.2）
- [ ] max_relief_km 在 0.6–1.0 km
- [ ] 5 条剖面 S 差异 < 15%

---

### TASK T03 | D 的操作定义与 morphometry 扩展

- **duration:** 2 days
- **depends_on:** T02

**actions:**

1. 调用 `compute_site1_profile_metrics.m` 与 `flexural_slip_restore.m`
2. 撰写 `reports/D_definitions.md`，区分:

| 符号 | 含义 | 能否作 S/D 分母 |
|------|------|----------------|
| D_lit | Moruzzi 断层 slip | 仅文献对标 |
| D_geom | 弧长−弦长 | 否 |
| D_ridge | 脊段弯滑缩短 | 可试 |

3. 记录 S, D_ridge, S/D_lit, S/D_ridge

**outputs:** `reports/D_definitions.md`, `outputs/tables/T03_morphometry_full.csv`

**acceptance:**

- [ ] 三种 D 均已记录且未混用
- [ ] S/D_primary ≈ 14 km（与 z=15 同量级）

---

### TASK T04 | Coulomb/Okada 正演 grid search

- **duration:** 3–5 days
- **depends_on:** T02, T03

**actions:**

1. 基准 inp: `Site1_Vedma_Moruzzi2023.inp`
2. 扫描范围见 `config/site1.yaml` → `fault_search`
3. 固定: E=80 GPa, nu=0.25, taper 10 km × 5 km
4. 对每组 (theta, z, D): 计算 RMS，记录 S_sim
5. 两种最优: RMS 最小 vs 峰值形态最优

**outputs:**

- `outputs/tables/T04_grid_search_results.csv`
- `outputs/figures/T04_obs_vs_best_fit.png`
- `outputs/figures/T04_rms_contour_D_vs_z.png`

**acceptance:**

- [ ] 存在 RMS 比随机模型低 >30% 的解
- [ ] 峰值最优接近 {theta:25, D:1.2–1.8, z:10–20 km}

---

### TASK T05 | S/D 耦合与可识别性

- **duration:** 2–3 days
- **depends_on:** T04

**actions:**

1. 从 grid 结果提取 S_sim/D vs z
2. 统计 RMS 前 10% 解中 z、D、theta 跨度
3. 将观测 (S_obs, D_ridge) 投影到可行域

**outputs:** `outputs/figures/T05_S_over_D_vs_z.png`, `outputs/tables/T05_identifiability.csv`

**acceptance:**

- [ ] z 在好解中的变化范围已量化
- [ ] 观测 S 落在可行域内或原因已解释

---

### TASK T06 | Moruzzi 定量对比

- **duration:** 1 day
- **depends_on:** T03, T04, T05

**outputs:** `outputs/tables/T06_moruzzi_comparison.csv`, `reports/comparison_notes.md`

**acceptance:**

- [ ] ≥2 项参数与 Moruzzi 同量级
- [ ] S/D_primary ≈ 14 vs z=15 差异 < 20% 或有解释

---

### TASK T07 | 可行性报告与决策

- **duration:** 2 days
- **depends_on:** T06

**actions:**

1. 撰写 `reports/Feasibility_Report_v1.md`
2. 回答 Q1–Q4，给出 GO / ADJUST / STOP

**outputs:** `reports/Feasibility_Report_v1.md`, `reports/decision_GO_ADJUST_STOP.md`

---

## 5. 时间表

### 8 周版

| 周 | 任务 | 交付 |
|----|------|------|
| W1 | T00–T02 | Fusion QA + 剖面 CSV + S 值 |
| W2 | T03 | D 定义 + morphometry |
| W3–W4 | T04 | Grid search + 拟合图 |
| W5 | T05 | S/D 耦合 + 可识别性 |
| W6 | T06 | Moruzzi 对比 |
| W7–W8 | T07 | 可行性报告 |

### 4 周极速版

| 周 | 任务 | 跳过 |
|----|------|------|
| W1 | T00–T02（复用已有 CSV 若剖面未变） | 重复 Fusion |
| W2 | T03 + T04 粗网格 | 细步长 |
| W3 | T05 + T06 | MCMC |
| W4 | T07 | Site 2/3 |

---

## 6. Agent 操作规则

1. **数据优先级:** `Vedma_Site1_Fusion.mat` > 重新 Fusion > **绝不 PDS 下载**
2. **高程拟合只用** `Z_fused`（Stereo 为主），不用 GTDR alone
3. **D_lit ≠ D_geom ≠ D_ridge**；任何 S/D 必须标注分母
4. **交互步骤** (ginput/drawpolygon) 需用户协助时，暂停并记录 checkpoint
5. 每 task 完成写入 `outputs/logs/task_log.md`
6. 新 `.m` 脚本放 `C:\venus\full_map\`，不修改 Fusion 核心逻辑除非 bug
7. Site3 坐标以文献 41.4°N, 158.1°E 为准

### 日志格式

```markdown
## [TASK_ID] [DATE]
Status: done | blocked | needs_user
Outputs: [paths]
Metrics: S=..., S/D=..., RMS=..., z_range=...
Next: [task_id]
```

---

## 7. 新 Agent 启动指令

```
你在 C:\venus 工作，执行 C:\venus\venus_agent\AGENT_EXECUTION_PLAN.md v2.0-local。
配置: C:\venus\venus_agent\config\site1.yaml

研究区: Moruzzi (2023) Vedma Dorsa Site 1, 28.7°N, 159.3°E。
本地已有 Vedma_Site1_Fusion.mat，禁止从 PDS 下载数据。

从 T00 开始，输出写入 C:\venus\venus_agent\outputs\。
遇到 ginput/drawpolygon 交互时暂停请求用户操作。
```

---

## 8. 可行性自检清单

- [ ] Vedma_Site1_Fusion.mat 加载成功
- [ ] Kinematic 产出 S ≈ 21±3 km²
- [ ] S/D_primary ≈ 14±3 km
- [ ] D_geom / D_ridge / D_lit 已区分
- [ ] Okada grid 存在可接受拟合
- [ ] z 在好解中跨度已量化
- [ ] 与 Moruzzi Table 2 至少 2 项一致
- [ ] GO/ADJUST/STOP 已写入

---

## 9. 先验判断（供验证，非假定结论）

已有 Site1 CSV 表明:

- S 提取流程**已跑通**
- S/D_primary=14.14 与 Moruzzi z=15 **量级吻合**
- D_geom=0.034 km **不能**作断层 slip
- 下一步瓶颈在 **T04 正演 + T05 可识别性**，而非数据获取

---

*END OF AGENT EXECUTION PLAN*
