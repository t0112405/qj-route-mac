# QJRouteMac — macOS AutoCAD 电气桥架、电缆沟、电缆井、埋管与电缆自动敷设系统

一款专为 **AutoCAD for Mac** 打造的电气桥架、电缆沟、电缆井、埋管及 2.5D 电缆自动敷设与工程校核系统（**100% 纯经典 AutoLISP + DXF，零 `vl-*/vla-*/vlax-*` 依赖**，搭配 **macOS 原生悬浮工具条 `QJToolbar.app`** 与**零依赖伴生工作台 / 5-Sheet Excel 报表引擎**）。

## 目录与文件说明

- `QJRouteMac.lsp`：纯 AutoLISP 主程序（v1.2.4-Mac，UTF-8 无 BOM，LF；默认 `1 单位 = 1 mm`，自动探测插件根目录）
- `QJRouteMac.dcl`：9 个全中文 UTF-8 可视化 DCL 参数面板（缺失时自动回退内置 ASCII 面板）
- `QJToolbar.app`：原生 Swift 编译的 **macOS 常驻悬浮置顶工具条**（CAD 输入 **`QJ`** 通过 LaunchServices 独立呼出，顶部 `常用 | 更多` 双页签固定高度防出屏、物理键码 `CGKeyCode` 防中文输入法吞字、内置辅助功能引导条与 1.5s 自动检测、支持本机持久证书签名避免升级掉权限）
- `toolbar_src/QJToolbar.swift`：`QJToolbar.app` 完整源码
- `QJRoutePanel.app`：macOS 原生伴生工作台启动包（CAD 输入 `QJPANEL` 或 Finder 双击启动，端口自动记录防多开）
- `companion/`：零第三方依赖 Python 3 伴生引擎（`qj_panel.py` + `index.html`、`qj_engine.py`、`qj_xlsx.py`）
- `QJRouteMac_Template.csv`：标准电缆清册 CSV 导入示例模板

## 核心亮点（v1.2.4）

- **实时实体预览（缩放/平移绝不消失）+ 埋管放井双向自动分断 + 13 类标准设备（含 `APW` 户外落地式动力箱）**
  - 全面淘汰临时 `grdraw` 矢量，绘制桥架、电缆沟、埋管与桥架转管时改用**真实临时预览图元（含桥架/电缆沟真实宽度双线轮廓）**，滚轮放大、缩小、平移视图始终清晰可见，按 `U` 回退即时缩短，结束或按 `ESC` 自动彻底清除零残留；
  - 在埋管上布置电缆井（`QJWELL`，支持按 `S` 改尺寸并自动吸附管/沟中心线），或先放井后画长埋管穿过井时，系统自动按井外壁精确分断/裁齐埋管、刷新两段独立标注并联动同步经过电缆的 `RIDS` 与 GB 50217 长度/弯头校核；
  - `QJEQ` 新增第 13 类设备 **`APW`（户外落地式动力配电箱）**（默认 `APW-01`、`EL+0.00`、`800×500mm`、预留 `2.00m`、防雨双框+底座+`W`专属图例，切室外/室内设备自动联动 `OUT`/`1F` 区域）。

- **只需记住 1 个命令：`QJ`（常驻双页签悬浮工具条，根治 macOS 权限与吞字）**
  - `c:QJ` 优先走 `/usr/bin/open` LaunchServices 独立启动，且 `QJToolbar.app` 内置 `getppid() != 1` 自解耦机制，彻底杜绝 AutoCAD 子进程 TCC 责任链劫持导致的“已勾选辅助功能仍弹窗”；
  - 升级为**等待 AutoCAD 置前 + 物理键码 (`CGKeyCode`) 投递**，第三方中文输入法下也能零丢字执行命令；面板内置授权状态引导条（一键打开辅助功能设置 / 定位 App / 1.5s 自动检测解锁）；
  - `常用` 页签内置 **`格式刷 (QJMATCH)`**、**`打断桥架 (QJSPLIT)`**、**`显隐电缆 (QJHR)`** 等 24 个高频按钮，`更多` 页签覆盖单线转换、巡检改道与系统工具；同时保留 10 个 3 键极速短别名（`QJT`/`QJG`/`QJW`/`QJP`/`QJE`/`QJL`/`QJI`/`QJC`/`QJH`/`QJU`）。
- **防碰撞交叉逐段标注 + `QJSPLIT` 自动同步填充率 + `QJMATCH` 规格格式刷**
  - 十字交叉、上下跨越、T 形三通与折弯分段自动逐段独立标注，并新增**防碰撞自动翻侧**（遇到相邻平行/交叉桥架挡字时自动翻转至对侧）；批量标注刷新采用末尾一次性 `DRAWORDER` 置顶，大图提速 5–10 倍；
  - **`QJSPLIT`** 交叉口吸附打断后，**自动同步重算经过该段的全部电缆 `RIDS`**，两段桥架填充率即刻精确无误差；
  - 新增 **`QJMATCH`**：点选一根桥架/电缆沟/埋管作为源格式，连续点选同类路由一键刷成同规格、同标高、同系统（保留各自独立编号并联动重建双线与标注）。
- **全能穿透点查 `QJINFO` + 全对象 `QJEDIT`**
  - **`QJINFO`**（短别名 `QJI`）分层穿透显示重叠区域的设备/电缆井/竖井 + 底层路由 + 关联电缆，且支持直接点击空地上的裸电缆/虚拟引出段命中；
  - **`QJEDIT`** 支持直接编辑**桥架、电缆沟、电缆井、埋管、设备 (`EQ`) 及跨层竖井 (`NODE`)**，穿透电缆防误选，修改后自动清除旧红标并联动刷新交叉标注。
- **Phase 2 工程级规范自检、热力图与一键扩容 (`QJHEAT` / `QJUPGRADE` / `QJCHECK`)**
  - `QJHEAT` 按绿/黄/红渲染桥架填充率与埋管穿管率热力图；
  - `QJUPGRADE` 一键自动扩容超载桥架与升档超载埋管，自动清除旧红标、重建双线轮廓并批量置顶刷新全部文字标注；
  - `QJCHECK` 基于真实 BFS 拓扑图排查孤岛、断连子网、系统隔离、单端竖井、重号、桥架/埋管超载及 GB 50217 埋管弯头/无过线盒长度限值。
- **Phase 3 零依赖 macOS 伴生工作台与 5-Sheet Excel 报表 (`QJPANEL` / `QJSYNC`)**
  - `QJPANEL` 导出 v1.2 拓扑快照并打开 `QJRoutePanel.app`（记录运行端口防止多开），支持 `LVSingleLine.lsp` 导入、双电源互斥路由（`MutexGroup`）、含交流电缆感抗项 `X·sinφ` 的真实路径电压降 `ΔU%` 验算与**零依赖 5-Sheet 带公式 `.xlsx` 导出**；
  - 点击「生成 CAD 回写」后在 AutoCAD 输入 **`QJSYNC`**，**零选文件弹窗直接自动同步**扩容规格、双线、标注与批量电缆。

## 常用命令速查（推荐直接输入 `QJ` 用悬浮工具条点击）

| 类别 | 命令（括号内为 3 键短别名） | 说明 |
| :--- | :--- | :--- |
| 悬浮条与设置 | `QJ` / `QJINIT` / `QJSET` / `QJHELP` | 呼出常驻双页签悬浮条 / 初始化图层 / 全局设置 / 帮助 |
| 路由绘制 | `QJTRAY`(`QJT`) / `QJTRENCH`(`QJG`) / `QJWELL`(`QJW`) / `QJPIPE`(`QJP`) / `QJT2P` / `QJMATCH` | 桥架 / 电缆沟 / 电缆井 / 直接画埋管 / 桥架转管 / 规格格式刷 |
| 设备与敷设 | `QJEQ`(`QJE`) / `QJBIND` / `QJNODE` / `QJLINK`(`QJL`) / `QJAUTO` / `QJHR` | 13类设备(含APW户外箱) / 绑已有块 / 竖井 / 自动敷设 / 全图重算 / 一键显隐电缆 |
| 点查与校核 | `QJINFO`(`QJI`) / `QJEDIT` / `QJSPLIT` / `QJHEAT`(`QJH`) / `QJUPGRADE`(`QJU`) / `QJCHECK`(`QJC`) | 分层穿透点查 / 全对象改参数 / 打断并同步填充率 / 热力图 / 一键扩容 / 全图体检 |
| 出表与协同 | `QJTABLE` / `QJPANEL` / `QJSYNC` / `QJLAB` / `QJSTAT` / `QJCLEAN` | 3类CAD中文表 / 伴生工作台与5-Sheet Excel / 零弹窗回写同步 / 防撞刷标 / 统计 / 清理 |

## 快速开始

1. 在 AutoCAD for Mac 命令行输入 `APPLOAD` 加载 `QJRouteMac.lsp`。
2. 输入 **`QJ`** 弹出常驻悬浮工具条（首次点击按钮按提示在 macOS「系统设置 → 隐私与安全性 → 辅助功能」勾选 `QJToolbar` 即可）。
3. 直接在悬浮工具条点击画桥架、电缆沟、电缆井、埋管、放设备、连电缆、点查标高、热力图扩容、开伴生工作台导 5-Sheet Excel 或一键回写同步！
