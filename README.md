# QJRouteMac — macOS AutoCAD 电气桥架、电缆沟、电缆井、埋管与电缆自动敷设系统

一款专为 **AutoCAD for Mac** 打造的电气桥架、电缆沟、电缆井、埋管及 2.5D 电缆自动敷设与工程校核系统（**100% 纯经典 AutoLISP + DXF，零 `vl-*/vla-*/vlax-*` 依赖**，搭配**零第三方依赖的 macOS 原生伴生工作台与多 Sheet Excel 报表引擎**），适用于工业厂房/变配电/建筑强弱电平面图及分布式光伏交流/直流并网路由设计。

## 目录与文件说明

- `QJRouteMac.lsp`：纯 AutoLISP 主程序（v1.2.0-Mac，UTF-8 无 BOM，LF；默认 `1 单位 = 1 mm`，共 35 条命令）
- `QJRouteMac.dcl`：9 个全中文 UTF-8 可视化 DCL 参数面板（缺失时自动回退内置纯 ASCII 面板，防 Mac 乱码）
- `QJRoutePanel.app`：macOS 原生伴生工作台启动包（在 AutoCAD 中运行 `QJPANEL` 或在 Finder 双击即可启动）
- `companion/`：零第三方依赖 Python 3 伴生引擎
  - `qj_panel.py` + `index.html`：macOS 伴生可视化工作台（电缆清册管理、热力看板、自检报告、双向 CAD 同步）
  - `qj_engine.py`：Python 高性能 2.5D 多约束路由引擎（含双电源互斥 `MutexGroup`、电压降 `ΔU%`、`LVSingleLine.lsp` CSV 导入）
  - `qj_xlsx.py`：零依赖标准 OOXML 5-Sheet Excel (`.xlsx`) 报表生成器（含样式、冻结窗格与原生 `SUM`/`SUMIF`/`COUNTIF` 公式）
- `QJRouteMac_Template.csv`：标准电缆清册 CSV 导入示例模板

## 核心特性（v1.2.0 — Phase 1 + Phase 2 + Phase 3 全部落地）

- **完整路由体系（桥架 + 电缆沟 + 电缆井 + 直接画埋管全连通）**：
  - **桥架 (`QJTRAY` / `QJ2TRAY`)**：含 `100×50`、`100×100`、`150×100`~`800×200` 常用规格及自定义，分系统绘制、自动三通/四通/变径及异系统/异标高立交避让。
  - **电缆沟 (`QJTRENCH` / `QJ2TRENCH`)**：含 `400×600`、`600×600`~`1200×1200` 规格，自动双线沟壁与入井裁口。
  - **电缆井 (`QJWELL`)**：宽×长×深支持手改，桥架/沟/埋管接入或经过井外壁自动拓扑连通并计单次过井盘留。
  - **直接画埋管 (`QJPIPE` / `QJPIPEQ` / `QJT2P`)**：直接连续绘制圆角埋管，起终点实时回显吸附连通目标。
- **12 类设备专属编号 & 侧旁防遮挡标注**：
  - `AH/AA/AP/AL/APE/INV/BWG/HLX/XB/M/KX/EQ` 专属前缀与符号，`QJBIND` 无损绑定已有图块；全部标注自动沿外侧偏移，绝不遮盖图形。
- **Phase 2 工程级规范自检、热力图与一键扩容**：
  - **`QJHEAT`（填充率热力图）**：在 `QJ_CHECK` 层按**绿（安全）/ 黄（预警）/ 红（超载）**渲染全图桥架填充率与埋管穿管率，并标注推荐扩容规格，支持当场一键扩容；
  - **`QJUPGRADE`（一键自动扩容）**：自动将全部超载桥架按国标规格升档并重建双线配件与标注，同步反推升级穿管率超限或管径 `< 1.5D` 的埋管管径；
  - **`QJCHECK`（全图真实拓扑与规范体检）**：BFS 排查孤岛设备、物理断连子网（红圈定位断口）、强弱电隔离拆分、单端竖井、重号、超载桥架、埋管穿管率/1.5D 不足及 **GB 50217 埋管弯头与无过线盒长度限值**（`0弯≤30m / 1弯≤20m / 2弯≤15m / ≥3弯≤8m`）。
- **Phase 3 macOS 伴生工作台与 5-Sheet Excel 报表 (`QJPANEL` / `QJSYNC`)**：
  - AutoCAD 中运行 **`QJPANEL`** 自动导出 v1.2 拓扑快照并唤起 **`QJRoutePanel.app`**；
  - 支持上百条电缆可视化管理、`LVSingleLine.lsp` 回路表一键导入、**双电源/消防主备回路物理分离 (`MutexGroup`)** 与真实路径**电压降 `ΔU%`** 验算；
  - **一键导出专业 5-Sheet 带公式 `.xlsx` 报表**（无需安装 `openpyxl`）：① 电缆清册明细（含 `SUM`）、② 电缆采购汇总（含跨表 `SUMIF`/`COUNTIF`）、③ 桥架与电缆沟 BOM 及支吊架估算、④ 埋管与电缆井清单及校核、⑤ 全图工程自检报告；
  - 点击“生成 CAD 回写”后在 AutoCAD 运行 **`QJSYNC`**，一键把扩容后的规格与批量寻路方案写回 DWG！

## 命令一览（共 35 条）

| 类别 | 命令 | 说明 |
| :--- | :--- | :--- |
| 初始化与配置 | `QJINIT` / `QJSET` / `QJHELP` | 初始化图层线型安全字体 / 全局参数设置 / 命令行速查帮助 |
| 桥架与电缆沟 | `QJTRAY` / `QJ2TRAY` / `QJTRENCH` / `QJ2TRENCH` | 连续绘制或单线转换双线桥架与电缆沟（按 `S` 随时换规格） |
| 电缆井与埋管 | `QJWELL` / `QJPIPE` / `QJPIPEQ` / `QJ2PIPE` / `QJT2P` | 布置可改尺寸电缆井 / 直接连续画埋管 / 极速直画 / 转换 / 桥架沟转埋管 |
| 编辑与标注 | `QJEDIT` / `QJREDRAW` / `QJLAB` | 修改桥架/沟/井/埋管并联动重建 / 重建双线配件 / 刷新全图侧旁标注 |
| 设备与竖井 | `QJEQ` / `QJBIND` / `QJNODE` | 布置 12 类专属编码设备 / 无损绑定已有图块 / 跨层竖井与标高节点 |
| 敷设与校核 | `QJLINK` / `QJAUTO` / `QJIMPORT` / `QJMATDROP` / `QJCHECK` / `QJHEAT` / `QJUPGRADE` / `QJDIAG` | 自动敷设 / 重算 / CSV导入 / 虚拟引出转实管 / 全图体检 / 热力图 / 一键扩容 / 拓扑诊断 |
| 巡检与改道 | `QJTRACE` / `QJREROUTE` / `QJHR` | 高亮巡检 2.5D 路径及明细 / 必经点或避让改道锁定 / 显隐电缆层 |
| macOS 面板与出表 | `QJPANEL` / `QJSYNC` / `QJSTAT` / `QJTABLE` / `QJEXPORT` / `QJCLEAN` | 启动伴生工作台 / 回写同步 DWG / 统计汇总 / CAD 表格 / 导出快照 / 分类清理 |

## 安装与快速开始

1. 将仓库目录保留完整（含 `QJRouteMac.lsp`、`QJRouteMac.dcl`、`QJRoutePanel.app`、`companion/`）。
2. 在 AutoCAD for Mac 命令行输入 `APPLOAD` 加载 `QJRouteMac.lsp`。
3. 完整闭环体验：
   - 运行 `QJINIT` → 绘制桥架/电缆沟/电缆井/埋管 → 布置或绑定设备；
   - 运行 `QJCHECK` / `QJHEAT` 检查连通性与填充率热力图，超载段运行 `QJUPGRADE` 一键扩容；
   - 运行 `QJPANEL` 打开 macOS 伴生工作台，批量管理电缆/配置双电源互斥、一键导出 **5-Sheet Excel (`.xlsx`)**，或生成同步文件回 CAD 运行 `QJSYNC` 写回图纸。
