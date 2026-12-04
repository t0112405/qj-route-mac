# QJRouteMac — macOS AutoCAD 电气桥架、电缆沟、电缆井、埋管与电缆自动敷设系统

一款专为 **AutoCAD for Mac** 打造的电气桥架、电缆沟、电缆井、埋管及 2.5D 电缆自动敷设与工程校核系统（**100% 纯经典 AutoLISP + DXF，零 `vl-*/vla-*/vlax-*` 依赖**，搭配 **macOS 原生悬浮工具条 `QJToolbar.app`** 与**零依赖伴生工作台 / 5-Sheet Excel 报表引擎**）。

## 目录与文件说明

- `QJRouteMac.lsp`：纯 AutoLISP 主程序（v1.2.1-Mac，UTF-8 无 BOM，LF；默认 `1 单位 = 1 mm`）
- `QJRouteMac.dcl`：9 个全中文 UTF-8 可视化 DCL 参数面板（缺失时自动回退内置 ASCII 面板）
- `QJToolbar.app`：原生 Swift 编译的 **macOS 常驻悬浮置顶工具条**（CAD 输入 **`QJ`** 呼出，常驻不消失、可折叠、点 `×` 关闭、点击按钮直接在 CAD 中画图，内置英文输入源切换彻底防中文输入法拦截）
- `toolbar_src/QJToolbar.swift`：`QJToolbar.app` 完整源码
- `QJRoutePanel.app`：macOS 原生伴生工作台启动包（CAD 输入 `QJPANEL` 或 Finder 双击启动）
- `companion/`：零第三方依赖 Python 3 伴生引擎（`qj_panel.py` + `index.html`、`qj_engine.py`、`qj_xlsx.py`）
- `QJRouteMac_Template.csv`：标准电缆清册 CSV 导入示例模板

## 核心亮点（v1.2.1）

- **只需记住 1 个命令：`QJ`（常驻悬浮工具条）**
  - 在 AutoCAD for Mac 中输入 **`QJ`** 呼出原生毛玻璃悬浮面板 `QJToolbar.app`，永远浮在 CAD 窗口上方、画图时绝不消失、支持收起/展开与记忆屏幕位置，点击左上角 `×` 才关闭；
  - 将高频功能按工作流分为 **① 路由绘制 / ② 设备与敷设 / ③ 点查与校核 / ④ 出表与伴生台**，低频命令折叠在“更多命令”抽屉内；同时提供 10 个 3 键极速短别名（`QJT`/`QJG`/`QJW`/`QJP`/`QJE`/`QJL`/`QJI`/`QJC`/`QJH`/`QJU`）。
  - *首次点击按钮向 AutoCAD 发送命令时，按系统提示在「系统设置 → 隐私与安全性 → 辅助功能」勾选一次 `QJToolbar` 即可永久生效。*
- **一眼看清全图路由标高与尺寸 (`QJINFO` + 增强侧旁标注)**
  - 桥架、电缆沟、埋管、电缆井侧旁防遮挡标注全面带齐**编号 + 规格 + 标高**（如 `T-001 P-CT-300x150 EL+3.60`、`P-001 SC50-FC EL-0.10`）；
  - 新增 **`QJINFO`**（短别名 `QJI`）：连续点选图上任意双线桥架/电缆沟/埋管/电缆井/竖井/设备，即时高亮并在命令行与图面气泡显示尺寸、标高、长度、穿缆根数、填充率与弯头数。
- **Phase 2 工程级规范自检、热力图与一键扩容 (`QJHEAT` / `QJUPGRADE` / `QJCHECK`)**
  - `QJHEAT` 按绿/黄/红渲染桥架填充率与埋管穿管率热力图；
  - `QJUPGRADE` 一键自动扩容超载桥架与升档超载埋管，自动清除旧红标、重建双线轮廓并置顶同步刷新全部文字标注；
  - `QJCHECK` 基于真实 BFS 拓扑图排查孤岛、断连子网、系统隔离、单端竖井、重号、桥架/埋管超载及 GB 50217 埋管弯头/无过线盒长度限值。
- **Phase 3 零依赖 macOS 伴生工作台与 5-Sheet Excel 报表 (`QJPANEL` / `QJSYNC`)**
  - `QJPANEL` 导出 v1.2 拓扑快照并打开 `QJRoutePanel.app`，支持 `LVSingleLine.lsp` 导入、双电源互斥路由（`MutexGroup`）、真实路径电压降 `ΔU%` 验算与**零依赖 5-Sheet 带公式 `.xlsx` 导出**；
  - 点击「生成 CAD 回写」后在 AutoCAD 输入 **`QJSYNC`**，**零选文件弹窗直接自动同步**扩容规格、双线、标注与批量电缆。

## 常用命令速查（推荐直接输入 `QJ` 用悬浮工具条点击）

| 类别 | 命令（括号内为 3 键短别名） | 说明 |
| :--- | :--- | :--- |
| 悬浮条与设置 | `QJ` / `QJINIT` / `QJSET` / `QJHELP` | 呼出常驻悬浮工具条 / 初始化图层 / 全局设置 / 帮助 |
| 路由绘制 | `QJTRAY`(`QJT`) / `QJTRENCH`(`QJG`) / `QJWELL`(`QJW`) / `QJPIPE`(`QJP`) / `QJPIPEQ` / `QJT2P` | 桥架 / 电缆沟 / 可改尺寸电缆井 / 直接画埋管 / 极速埋管 / 桥架转管 |
| 设备与敷设 | `QJEQ`(`QJE`) / `QJBIND` / `QJNODE` / `QJLINK`(`QJL`) / `QJAUTO` / `QJIMPORT` | 12类编号设备 / 绑已有块 / 竖井 / 自动敷设 / 全图重算 / CSV导入 |
| 点查与校核 | `QJINFO`(`QJI`) / `QJEDIT` / `QJHEAT`(`QJH`) / `QJUPGRADE`(`QJU`) / `QJCHECK`(`QJC`) / `QJDIAG` | 连续点查标高尺寸 / 改规格 / 热力图 / 一键扩容 / 全图体检 / 拓扑诊断 |
| 出表与协同 | `QJTABLE` / `QJPANEL` / `QJSYNC` / `QJLAB` / `QJSTAT` / `QJCLEAN` | 3类CAD中文表 / 伴生工作台与5-Sheet Excel / 零弹窗回写同步 / 刷新标注 / 统计 / 清理 |

## 快速开始

1. 在 AutoCAD for Mac 命令行输入 `APPLOAD` 加载 `QJRouteMac.lsp`。
2. 输入 **`QJ`** 弹出常驻悬浮工具条（首次点击按钮按提示在 macOS「系统设置 → 隐私与安全性 → 辅助功能」勾选 `QJToolbar` 即可）。
3. 直接在悬浮工具条点击画桥架、电缆沟、电缆井、埋管、放设备、连电缆、点查标高、热力图扩容、开伴生工作台导 5-Sheet Excel 或一键回写同步！
