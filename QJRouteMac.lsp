;;; ============================================================================
;;; QJRouteMac.lsp — macOS AutoCAD 电气桥架、电缆沟、电缆井、埋管与电缆自动敷设系统 (v1.1)
;;; ============================================================================
;;; 专属适配: AutoCAD for Mac (100% 纯经典 AutoLISP + DXF，零 vl-*/vla-*/vlax-* 依赖)
;;; 适用场景:
;;;   1. 工业厂房 / 变配电所 / 建筑强弱电与消防平面桥架、电缆沟、电缆井与埋管设计
;;;   2. 分布式光伏交流/直流侧 (逆变器 -> 汇流箱/并网柜 -> 电缆井/沟 -> 箱变) 自动敷设算量
;;; 默认单位: 1 绘图单位 = 1 mm (标高与统计输出自动换算为米 m)
;;; 配套面板: QJRouteMac.dcl (同目录 UTF-8 中文面板，缺失时自动回退内置 ASCII 面板)
;;;
;;; 核心命令速查 (输入 QJHELP 查看完整列表):
;;;   QJINIT     - 一键初始化 QJ_* 标准图层、线型、安全字体与 XDATA 应用程序
;;;   QJSET      - 全局工程参数 (比例/字高/侧偏倍距/吸附容差/边缘自动上桥阈值/正交引出/波形系数)
;;;   QJTRAY     - 连续绘制双线桥架 (含 100x100 等规格、自动三通/四通/变径/立交避让、侧旁标注)
;;;   QJ2TRAY    - 选中普通 LINE/LWPOLYLINE 一键批量转为双线桥架网络
;;;   QJTRENCH   - 连续绘制双线电缆沟 (含 400x600 / 600x600 等规格、自动三通/四通/入井裁口)
;;;   QJ2TRENCH  - 选中普通 LINE/LWPOLYLINE 一键转为双线电缆沟
;;;   QJWELL     - 布置电缆井 / 手孔井 (宽×长×深支持自由手改，井外壁自动吸附连通并计盘留)
;;;   QJPIPE     - 直接连续绘制圆角埋管 (支持按 S 随时换管径，起终点实时吸附连通提示)
;;;   QJPIPEQ    - 免弹窗极速直画埋管 (直接沿用上次管径/敷设方式开画，按 S 可改规格)
;;;   QJ2PIPE    - 选中普通 LINE/LWPOLYLINE 一键转为智能埋管路由
;;;   QJT2P      - 桥架/电缆沟引出转埋管至设备 (自动建转接点并精确计入垂直高差)
;;;   QJEQ       - 布置 12 类标准电气设备 (AH/AA/AP/AL/APE/INV/BWG/HLX/XB/M/KX/EQ 专属编码与符号)
;;;   QJBIND     - 无损挂载设备属性到图纸已有图块/闭合框 (自动测量外框尺寸，无需重画底图)
;;;   QJNODE     - 放置跨层竖井传送门(RISER)/标高转换(DROP)/过线盒(JB)
;;;   QJLINK     - 点选起止设备 2.5D 自动寻路敷设 (电缆号按系统自动分前缀 WP/WE/WC/WDC)
;;;   QJAUTO     - 批量重算全图所有未锁定电缆路径
;;;   QJIMPORT   - 导入电缆清册 CSV (原生支持 LVSingleLine.lsp 导出表及标准表) 并批量敷设
;;;   QJMATDROP  - 将电缆自动生成的虚拟引出段一键实体化为真实埋管
;;;   QJCHECK    - 全图一键连通性体检 (孤岛设备/重复位号/近距断口/桥架超载红圈定位)
;;;   QJDIAG     - 打印全图 2.5D 拓扑图诊断明细 (路由/电缆井/设备逐项连通状态排查)
;;;   QJTRACE    - 高亮巡检任意电缆完整 2.5D 路径并在命令行打印分段算量明细
;;;   QJREROUTE  - 为已敷设电缆指定必经桥架/沟/管或禁行段，重新寻路并锁定
;;;   QJEDIT     - 快速修改已有桥架/电缆沟/电缆井/埋管规格与标高并联动重建
;;;   QJREDRAW   - 拉伸/移动中心线后一键重建全图桥架与电缆沟双线轮廓及配件
;;;   QJLAB      - 智能批量重新生成全图侧旁防遮挡标注 (绝不压盖桥架/管道/设备)
;;;   QJHR       - 一键显隐 QJ_CABLE 电缆路由示意线图层
;;;   QJSTAT     - 命令行即时汇总电缆、桥架(含填充率)、电缆沟、电缆井与埋管工程量
;;;   QJTABLE    - 绘制全中文 CAD 统计表 (明细 / 规格汇总 / 桥架沟井管BOM)
;;;   QJEXPORT   - 导出标准 JSON 拓扑快照 (v1.1) 与 CSV 工程量清单
;;;   QJCLEAN    - 按类别安全清理高亮检查标记、电缆线、标注或统计表
;;; ============================================================================


;;; ============================================================================
;;; 1. 全局会话配置与国标工程参数库
;;; ============================================================================

(setq *QJ-VERSION* "1.2.0-Mac")
(setq *QJ-APP* "QJ_ROUTE_APP")
(setq *QJ-DCL-PATH* "/Users/zhujie/notebooklm learn/cadlisp/qj-route-mac/QJRouteMac.dcl")
(setq *QJ-DCL-PATH-ALT* "/Users/zhujie/notebooklm learn/cadlisp/QJRouteMac.dcl")
(setq *QJ-PANEL-APP* "/Users/zhujie/notebooklm learn/cadlisp/qj-route-mac/QJRoutePanel.app")
(setq *QJ-PANEL-SCRIPT* "/Users/zhujie/notebooklm learn/cadlisp/qj-route-mac/companion/qj_panel.py")

;; 图纸与标注默认参数 (1单位 = 1mm)
(if (null *QJ-SCALE*)       (setq *QJ-SCALE*       100.0))  ; 出图比例分母 (100 = 1:100)
(if (null *QJ-TXT-H*)       (setq *QJ-TXT-H*       250.0))  ; 标注字高 (mm)
(if (null *QJ-LAB-OFF*)     (setq *QJ-LAB-OFF*     0.90))   ; 侧旁防遮挡标注外偏移倍距 (倍字高)
(if (null *QJ-TBL-H*)       (setq *QJ-TBL-H*       300.0))  ; CAD 表格字高 (mm)
(if (null *QJ-LABEL-MASK*)  (setq *QJ-LABEL-MASK*  T))      ; MTEXT 背景遮罩 + 置顶
(if (null *QJ-TEXT-STYLE*)  (setq *QJ-TEXT-STYLE*  nil))    ; 用户指定字体样式 (nil=自动识别)
(if (null *QJ-RES-STYLE*)   (setq *QJ-RES-STYLE*   nil))    ; 缓存的健康字体样式

;; 拓扑与路由默认参数
(if (null *QJ-SNAP-TOL*)    (setq *QJ-SNAP-TOL*    150.0))  ; 路由节点吸附容差 (mm)
(if (null *QJ-ATTACH-TOL*)  (setq *QJ-ATTACH-TOL*  3000.0)) ; 设备外框边缘自动上桥/入管最大允许净距 (mm)
(if (null *QJ-EL-TOL*)      (setq *QJ-EL-TOL*      0.05))   ; 同标高判定容差 (m)
(if (null *QJ-STRICT-SYS*)  (setq *QJ-STRICT-SYS*  T))      ; 严格强弱电/系统隔离
(if (null *QJ-PIPE-WEIGHT*) (setq *QJ-PIPE-WEIGHT* 1.15))   ; 埋管寻路权重系数
(if (null *QJ-TRENCH-WT*)   (setq *QJ-TRENCH-WT*   1.02))   ; 电缆沟寻路权重系数
(if (null *QJ-DROP-WEIGHT*) (setq *QJ-DROP-WEIGHT* 1.30))   ; 虚拟引出段寻路权重系数
(if (null *QJ-ORTHO-DROP*)  (setq *QJ-ORTHO-DROP*  T))      ; 自动上桥/入沟引出段采用正交 L 形折线

;; 算量口径默认参数 (对标 GB 50217)
(if (null *QJ-K-WAVE*)      (setq *QJ-K-WAVE*      1.025))  ; 波形/驰度附加系数 (2.5%)
(if (null *QJ-ROUND-MODE*)  (setq *QJ-ROUND-MODE*  "0.5"))  ; 取整: "0.1" / "0.5" / "1.0"
(if (null *QJ-TERM-HEAD*)   (setq *QJ-TERM-HEAD*   0.0))    ; 额外终端头余量 (m/端)

;; 桥架当前绘制记忆
(if (null *QJ-TRAY-SYS*)    (setq *QJ-TRAY-SYS*    "P"))
(if (null *QJ-TRAY-TYPE*)   (setq *QJ-TRAY-TYPE*   "CT"))
(if (null *QJ-TRAY-W*)      (setq *QJ-TRAY-W*      300.0))
(if (null *QJ-TRAY-H*)      (setq *QJ-TRAY-H*      150.0))
(if (null *QJ-TRAY-EL1*)    (setq *QJ-TRAY-EL1*    3.60))
(if (null *QJ-TRAY-EL2*)    (setq *QJ-TRAY-EL2*    3.60))
(if (null *QJ-TRAY-ZONE*)   (setq *QJ-TRAY-ZONE*   "1F"))
(if (null *QJ-TRAY-ALIGN*)  (setq *QJ-TRAY-ALIGN*  "C"))
(if (null *QJ-TRAY-BEND*)   (setq *QJ-TRAY-BEND*   "M"))
(if (null *QJ-TRAY-AUTOLAB*)(setq *QJ-TRAY-AUTOLAB* T))

;; 电缆沟当前绘制记忆
(if (null *QJ-TR-SYS*)      (setq *QJ-TR-SYS*      "ALL"))
(if (null *QJ-TR-W*)        (setq *QJ-TR-W*        600.0))
(if (null *QJ-TR-H*)        (setq *QJ-TR-H*        800.0))
(if (null *QJ-TR-EL1*)      (setq *QJ-TR-EL1*      -0.80))
(if (null *QJ-TR-EL2*)      (setq *QJ-TR-EL2*      -0.80))
(if (null *QJ-TR-TIERS*)    (setq *QJ-TR-TIERS*    2))
(if (null *QJ-TR-ZONE*)     (setq *QJ-TR-ZONE*     "OUT"))
(if (null *QJ-TR-ALIGN*)    (setq *QJ-TR-ALIGN*    "C"))
(if (null *QJ-TR-AUTOLAB*)  (setq *QJ-TR-AUTOLAB*  T))

;; 电缆井当前布置记忆
(if (null *QJ-WELL-ID*)     (setq *QJ-WELL-ID*     "DJ-01"))
(if (null *QJ-WELL-SYS*)    (setq *QJ-WELL-SYS*    "ALL"))
(if (null *QJ-WELL-W*)      (setq *QJ-WELL-W*      1200.0))
(if (null *QJ-WELL-L*)      (setq *QJ-WELL-L*      1200.0))
(if (null *QJ-WELL-H*)      (setq *QJ-WELL-H*      1400.0))
(if (null *QJ-WELL-EL*)     (setq *QJ-WELL-EL*     -1.20))
(if (null *QJ-WELL-EXTRA*)  (setq *QJ-WELL-EXTRA*  1.50))
(if (null *QJ-WELL-ZONE*)   (setq *QJ-WELL-ZONE*   "OUT"))

;; 埋管当前绘制记忆
(if (null *QJ-PIPE-SYS*)    (setq *QJ-PIPE-SYS*    "P"))
(if (null *QJ-PIPE-MAT*)    (setq *QJ-PIPE-MAT*    "SC"))
(if (null *QJ-PIPE-DN*)     (setq *QJ-PIPE-DN*     50.0))
(if (null *QJ-PIPE-CNT*)    (setq *QJ-PIPE-CNT*    1))
(if (null *QJ-PIPE-LAY*)    (setq *QJ-PIPE-LAY*    "FC"))
(if (null *QJ-PIPE-EL1*)    (setq *QJ-PIPE-EL1*    -0.10))
(if (null *QJ-PIPE-EL2*)    (setq *QJ-PIPE-EL2*    -0.10))
(if (null *QJ-PIPE-RK*)     (setq *QJ-PIPE-RK*     6.0))
(if (null *QJ-PIPE-ZONE*)   (setq *QJ-PIPE-ZONE*   "1F"))
(if (null *QJ-PIPE-AUTOLAB*)(setq *QJ-PIPE-AUTOLAB* T))

;; 设备当前布置记忆
(if (null *QJ-EQ-TYPE*)     (setq *QJ-EQ-TYPE*     "AP"))
(if (null *QJ-EQ-TAG*)      (setq *QJ-EQ-TAG*      "AP-1F-01"))
(if (null *QJ-EQ-NAME*)     (setq *QJ-EQ-NAME*     "动力配电箱"))
(if (null *QJ-EQ-EL*)       (setq *QJ-EQ-EL*       1.50))
(if (null *QJ-EQ-ENTRY*)    (setq *QJ-EQ-ENTRY*    "BOT"))
(if (null *QJ-EQ-RES*)      (setq *QJ-EQ-RES*      1.50))
(if (null *QJ-EQ-ZONE*)     (setq *QJ-EQ-ZONE*     "1F"))

;; 节点当前布置记忆
(if (null *QJ-NODE-TYPE*)   (setq *QJ-NODE-TYPE*   "RISER"))
(if (null *QJ-NODE-PORTAL*) (setq *QJ-NODE-PORTAL* "R-1#"))
(if (null *QJ-NODE-SYS*)    (setq *QJ-NODE-SYS*    "ALL"))
(if (null *QJ-NODE-EL1*)    (setq *QJ-NODE-EL1*    3.60))
(if (null *QJ-NODE-EL2*)    (setq *QJ-NODE-EL2*    -0.10))
(if (null *QJ-NODE-EXTRA*)  (setq *QJ-NODE-EXTRA*  0.0))
(if (null *QJ-NODE-ZONE*)   (setq *QJ-NODE-ZONE*   "1F"))

;; 电缆敷设当前记忆
(if (null *QJ-CAB-ID*)      (setq *QJ-CAB-ID*      "WP01"))
(if (null *QJ-CAB-SYS*)     (setq *QJ-CAB-SYS*     "P"))
(if (null *QJ-CAB-SPEC*)    (setq *QJ-CAB-SPEC*    "ZC-YJV-0.6/1kV-4x120+1x70"))
(if (null *QJ-CAB-N*)       (setq *QJ-CAB-N*       1))
(if (null *QJ-CAB-OD*)      (setq *QJ-CAB-OD*      46.5))
(if (null *QJ-CAB-VIA*)     (setq *QJ-CAB-VIA*     nil))
(if (null *QJ-CAB-TRACE*)   (setq *QJ-CAB-TRACE*   T))

;; 表格导出记忆
(if (null *QJ-TBL-MODE*)    (setq *QJ-TBL-MODE*    "DET"))
(if (null *QJ-TBL-EXP*)     (setq *QJ-TBL-EXP*     T))
(if (null *QJ-LAST-CSV*)    (setq *QJ-LAST-CSV*    ""))

;; 系统目录: (代码 中文标签 桥架图层 颜色 电缆编号前缀)
(setq *QJ-SYS-LIST*
  '(("P"  "P - 强电电力" "QJ_TRAY_P"  1  "WP")
    ("E"  "E - 消防应急" "QJ_TRAY_E"  30 "WE")
    ("C"  "C - 弱电控制" "QJ_TRAY_C"  4  "WC")
    ("DC" "DC - 光伏直流" "QJ_TRAY_DC" 3  "WDC"))
)

;; 允许系统列表 (含 ALL 通用合建，用于电缆沟/电缆井/竖井)
(setq *QJ-SYS-ALL-LIST*
  '(("ALL" "ALL - 全系统通用/合建")
    ("P"   "P - 强电电力专用")
    ("E"   "E - 消防应急专用")
    ("C"   "C - 弱电控制专用")
    ("DC"  "DC - 光伏直流专用"))
)

;; 桥架类型: (代码 显示名)
(setq *QJ-TTYPE-LIST*
  '(("CT" "CT - 槽式桥架")
    ("PT" "PT - 托盘式桥架")
    ("TT" "TT - 梯级式桥架")
    ("FT" "FT - 防火耐火桥架"))
)

;; 常用桥架规格预设 (含 100x100): (显示名 宽W 高H)
(setq *QJ-TRAY-PRESETS*
  '(("100 x 50 (分支/控制)"   100.0 50.0)
    ("100 x 100 (常规分支)"   100.0 100.0)
    ("150 x 100 (小型动力)"   150.0 100.0)
    ("200 x 100 (常用动力)"   200.0 100.0)
    ("200 x 150 (中型动力)"   200.0 150.0)
    ("300 x 100 (常规主干)"   300.0 100.0)
    ("300 x 150 (主干常用)"   300.0 150.0)
    ("400 x 150 (大主干)"     400.0 150.0)
    ("400 x 200 (重型主干)"   400.0 200.0)
    ("500 x 200 (配电室干线)" 500.0 200.0)
    ("600 x 200 (大型干线)"   600.0 200.0)
    ("800 x 200 (超大干线)"   800.0 200.0)
    ("自定义规格"             nil   nil))
)

;; 常用电缆沟规格预设 (含 400x600 / 600x600): (显示名 宽W 深H)
(setq *QJ-TRENCH-PRESETS*
  '(("400 x 600 (小型浅沟)"    400.0  600.0)
    ("600 x 600 (常规浅沟)"    600.0  600.0)
    ("600 x 800 (常用动力沟)"  600.0  800.0)
    ("800 x 1000 (主干电缆沟)" 800.0 1000.0)
    ("1000 x 1200 (大型主沟)" 1000.0 1200.0)
    ("1200 x 1200 (配电室沟)" 1200.0 1200.0)
    ("自定义规格"              nil    nil))
)

;; 常用电缆井预设 (尺寸均可手动自由修改): (显示名 宽W 长L 深H 默认盘留m)
(setq *QJ-WELL-PRESETS*
  '(("手孔井 (800 x 800 x 1000)"         800.0  800.0 1000.0 1.20)
    ("直线拉线井 (1000 x 1000 x 1200)"  1000.0 1000.0 1200.0 1.50)
    ("转角/三通井 (1200 x 1200 x 1400)" 1200.0 1200.0 1400.0 1.50)
    ("四通工作井 (1500 x 1500 x 1600)"  1500.0 1500.0 1600.0 2.00)
    ("光伏集电井 (1200 x 1200 x 1400)"  1200.0 1200.0 1400.0 1.50)
    ("自定义井体尺寸"                    nil    nil    nil    1.50))
)

;; 管材列表: (代码 显示名)
(setq *QJ-MAT-LIST*
  '(("SC"  "SC - 焊接/镀锌钢管")
    ("RC"  "RC - 水煤气钢管")
    ("JDG" "JDG - 紧定镀锌管")
    ("KBG" "KBG - 扣压镀锌管")
    ("PVC" "PVC - 难燃塑料管")
    ("MPP" "MPP - 电力电缆保护管")
    ("PE"  "PE - 高密度聚乙烯管"))
)

;; 常用管径 DN (mm) 与对应估算内径 (mm，用于穿管率与单根 1.5D 校核)
(setq *QJ-DN-LIST*
  '(20.0 25.0 32.0 40.0 50.0 65.0 80.0 100.0 125.0 150.0 200.0)
)
(setq *QJ-DN-INNER*
  '((20.0 . 18.0) (25.0 . 23.0) (32.0 . 30.0) (40.0 . 37.0) (50.0 . 48.0)
    (65.0 . 62.0) (80.0 . 76.0) (100.0 . 96.0) (125.0 . 120.0) (150.0 . 145.0) (200.0 . 195.0))
)
;; 标准桥架扩容升档序列 (按截面从小到大): (宽W 高H)
(setq *QJ-TRAY-STD-SIZES*
  '((100.0 50.0) (100.0 100.0) (150.0 100.0) (200.0 100.0) (200.0 150.0)
    (300.0 100.0) (300.0 150.0) (400.0 150.0) (400.0 200.0)
    (500.0 200.0) (600.0 200.0) (800.0 200.0) (1000.0 200.0))
)

;; 敷设方式: (代码 显示名 图层 默认标高 默认弯曲倍数)
(setq *QJ-LAY-LIST*
  '(("FC" "FC - 地面/楼板暗敷"   "QJ_PIPE_FC" -0.10 6.0)
    ("WC" "WC - 墙内暗敷"        "QJ_PIPE_WC"  1.50 6.0)
    ("CC" "CC - 顶板/吊顶暗敷"   "QJ_PIPE_CC"  3.20 6.0)
    ("DB" "DB - 室外直埋/排管"   "QJ_PIPE_DB" -0.80 10.0)
    ("WE" "WE - 沿墙/明敷保护管" "QJ_PIPE_WE"  2.50 6.0))
)

;; 12 类标准电气设备模板 (看编号即知设备类型!):
;; 索引: 0:代码 1:显示名 2:编号前缀 3:编号带楼层T/nil 4:默认名称 5:默认EL 6:默认预留m 7:默认进线 8:宽mm 9:深mm 10:色号
(setq *QJ-EQ-TEMPLATES*
  '(("AH"  "AH  - 高压开关柜 (AH-01)"        "AH"  nil "高压开关柜"   0.00 2.50 "BOT"  800.0  800.0 1)
    ("AA"  "AA  - 低压开关柜/馈线柜 (AA-01)" "AA"  nil "低压馈线柜"   0.00 2.00 "BOT"  800.0  600.0 2)
    ("AP"  "AP  - 动力配电箱 (AP-1F-01)"     "AP"  T   "动力配电箱"   1.50 1.50 "BOT"  550.0  350.0 2)
    ("AL"  "AL  - 照明配电箱 (AL-1F-01)"     "AL"  T   "照明配电箱"   1.50 1.20 "BOT"  450.0  300.0 3)
    ("APE" "APE - 消防应急箱 (APE-1F-01)"    "APE" T   "消防应急箱"   1.50 1.50 "BOT"  550.0  350.0 30)
    ("INV" "INV - 光伏组串逆变器 (INV-01)"   "INV" nil "光伏逆变器"   1.50 1.50 "BOT"  700.0  400.0 3)
    ("BWG" "BWG - 光伏并网柜/汇流柜 (BWG-01)" "BWG" nil "光伏并网柜"  0.00 2.00 "BOT"  800.0  600.0 2)
    ("HLX" "HLX - 光伏直流汇流箱 (HLX-01)"   "HLX" nil "直流汇流箱"   1.50 1.20 "BOT"  500.0  300.0 3)
    ("XB"  "XB  - 变压器/箱式变电站 (XB-01)" "XB"  nil "箱式变电站"   0.00 2.50 "BOT" 1800.0 1100.0 1)
    ("M"   "M   - 电机/水泵/风机 (M-01)"     "M"   nil "三相电机"     0.30 0.80 "SID"  500.0  500.0 5)
    ("KX"  "KX  - 现场控制箱/PLC柜 (KX-01)"  "KX"  nil "现场控制箱"   1.50 1.20 "BOT"  500.0  350.0 4)
    ("EQ"  "EQ  - 其他通用电气设备 (EQ-01)"  "EQ"  nil "电气设备"     1.20 1.00 "BOT"  500.0  400.0 7))
)

;; 节点类型模板: (代码 显示名 默认附加盘留m)
(setq *QJ-NODE-TEMPLATES*
  '(("RISER" "RISER - 跨层竖井传送门 (同编号跨层连通)" 0.00)
    ("DROP"  "DROP  - 同层标高转换/引上引下节点"       0.00)
    ("TRANS" "TRANS - 桥架/沟转埋管衔接节点"           0.00)
    ("JB"    "JB    - 过线盒/分支接线盒"               0.30))
)

;; 国标常用电缆外径库: (型号规格 外径OD_mm 默认系统)
(setq *QJ-CABLE-CATALOG*
  '(("ZC-YJV-0.6/1kV-4x240+1x120"   64.0 "P")
    ("ZC-YJV-0.6/1kV-4x185+1x95"    56.5 "P")
    ("ZC-YJV-0.6/1kV-4x150+1x70"    51.0 "P")
    ("ZC-YJV-0.6/1kV-4x120+1x70"    46.5 "P")
    ("ZC-YJV-0.6/1kV-4x95+1x50"     42.0 "P")
    ("ZC-YJV-0.6/1kV-4x70+1x35"     36.5 "P")
    ("ZC-YJV-0.6/1kV-4x50+1x25"     31.5 "P")
    ("ZC-YJV-0.6/1kV-4x35+1x16"     27.5 "P")
    ("ZC-YJV-0.6/1kV-4x25+1x16"     24.5 "P")
    ("ZC-YJV-0.6/1kV-5x16"          21.5 "P")
    ("ZC-YJV-0.6/1kV-5x10"          18.5 "P")
    ("ZC-YJV-0.6/1kV-5x6"           16.0 "P")
    ("ZC-YJV-0.6/1kV-5x4"           14.5 "P")
    ("ZC-YJV-0.6/1kV-3x4"           12.5 "P")
    ("ZC-YJV-0.6/1kV-3x2.5"         11.5 "P")
    ("ZC-YJV22-0.6/1kV-3x240+2x120" 68.0 "P")
    ("ZC-YJV22-0.6/1kV-3x185+2x95"  60.5 "P")
    ("ZC-YJV22-0.6/1kV-3x150+2x70"  55.0 "P")
    ("ZC-YJV22-0.6/1kV-3x120+2x70"  50.0 "P")
    ("ZC-YJV22-0.6/1kV-4x95+1x50"   46.0 "P")
    ("ZC-YJV22-0.6/1kV-4x50+1x25"   35.5 "P")
    ("WDZN-YJY-0.6/1kV-4x120+1x70"  47.5 "E")
    ("WDZN-YJY-0.6/1kV-4x70+1x35"   37.5 "E")
    ("WDZN-YJY-0.6/1kV-5x16"        22.0 "E")
    ("WDZN-YJY-0.6/1kV-5x10"        19.0 "E")
    ("WDZN-BYJ-3x4"                 10.5 "E")
    ("WDZN-BYJ-3x2.5"                9.0 "P")
    ("KVVP-4x1.5"                   11.0 "C")
    ("KVVP-7x1.5"                   13.0 "C")
    ("RVVP-2x1.5"                    8.5 "C")
    ("CAT6-UTP"                      6.2 "C")
    ("PV1-F-1x4"                     5.8 "DC")
    ("PV1-F-1x6"                     6.4 "DC")
    ("自定义型号规格"               20.0 "P"))
)


;;; ============================================================================
;;; 2. 纯 AutoLISP 基础工具 (零 vl-* 依赖，绝不遮蔽内置 rem 函数)
;;; ============================================================================

(setq *QJ-OLD-ERR* nil)
(setq *QJ-TX-STATE* nil)

(defun qj:begin-tx (/ st)
  (setq *QJ-OLD-ERR* *error*)
  (setq st (list (getvar "CMDECHO") (getvar "OSMODE") (getvar "CLAYER") (getvar "ORTHOMODE")))
  (setq *QJ-TX-STATE* st)
  (setvar "CMDECHO" 0)
  (command "_.UNDO" "_Begin")
  (defun *error* (msg)
    (if (and msg (not (member msg '("Function cancelled" "quit / exit abort"))))
      (princ (strcat "\n[QJRouteMac 错误] " msg))
    )
    (qj:end-tx)
    (princ)
  )
  st
)

(defun qj:end-tx (/ st)
  (if *QJ-TX-STATE*
    (progn
      (setq st *QJ-TX-STATE*)
      (setq *QJ-TX-STATE* nil)
      (setvar "CMDECHO" 0)
      (if (> (getvar "CMDACTIVE") 0) (command))
      (command "_.UNDO" "_End")
      (if (nth 3 st) (setvar "ORTHOMODE" (nth 3 st)))
      (if (and (nth 2 st) (tblsearch "LAYER" (nth 2 st))) (setvar "CLAYER" (nth 2 st)))
      (if (nth 1 st) (setvar "OSMODE" (nth 1 st)))
      (if (nth 0 st) (setvar "CMDECHO" (nth 0 st)))
    )
  )
  (if *QJ-OLD-ERR*
    (progn
      (setq *error* *QJ-OLD-ERR*)
      (setq *QJ-OLD-ERR* nil)
    )
  )
)

(defun qj:drain-cmd (max-n / k)
  (setq k 0)
  (while (and (> (getvar "CMDACTIVE") 0) (< k max-n))
    (command "")
    (setq k (1+ k))
  )
)

(defun qj:trim (s / len i j)
  (if (not (and s (= (type s) 'STR)))
    ""
    (progn
      (setq len (strlen s) i 1 j len)
      (while (and (<= i len) (member (substr s i 1) '(" " "\t" "\r" "\n"))) (setq i (1+ i)))
      (while (and (>= j i) (member (substr s j 1) '(" " "\t" "\r" "\n"))) (setq j (1- j)))
      (if (> i j) "" (substr s i (1+ (- j i))))
    )
  )
)

(defun qj:split (s delim / len dlen i start res)
  (if (not (and s (= (type s) 'STR)))
    nil
    (progn
      (setq len (strlen s) dlen (strlen delim) i 1 start 1 res nil)
      (while (<= i len)
        (if (= (substr s i dlen) delim)
          (progn
            (setq res (cons (substr s start (- i start)) res))
            (setq i (+ i dlen) start i)
          )
          (setq i (1+ i))
        )
      )
      (setq res (cons (substr s start (1+ (- len start))) res))
      (reverse res)
    )
  )
)

(defun qj:split-csv (line / len i ch in-q cur res)
  (if (not (and line (= (type line) 'STR)))
    nil
    (progn
      (setq len (strlen line) i 1 in-q nil cur "" res nil)
      (while (<= i len)
        (setq ch (substr line i 1))
        (cond
          ((= ch "\"")
           (if (and in-q (< i len) (= (substr line (1+ i) 1) "\""))
             (progn (setq cur (strcat cur "\"")) (setq i (1+ i)))
             (setq in-q (not in-q))
           ))
          ((and (= ch ",") (not in-q))
           (setq res (cons (qj:trim cur) res) cur ""))
          ((member ch '("\r" "\n")) nil)
          (T (setq cur (strcat cur ch)))
        )
        (setq i (1+ i))
      )
      (setq res (cons (qj:trim cur) res))
      (reverse res)
    )
  )
)

(defun qj:join (lst sep / out first it)
  (setq out "" first T)
  (foreach it lst
    (if it
      (progn
        (if first (setq first nil) (setq out (strcat out sep)))
        (setq out (strcat out (if (= (type it) 'STR) it "")))
      )
    )
  )
  out
)

(defun qj:str-find (hay needle / hlen nlen i found)
  (if (or (not (= (type hay) 'STR)) (not (= (type needle) 'STR)))
    nil
    (progn
      (setq hlen (strlen hay) nlen (strlen needle) i 1 found nil)
      (if (= nlen 0)
        1
        (progn
          (while (and (<= (+ i nlen -1) hlen) (null found))
            (if (= (substr hay i nlen) needle) (setq found i) (setq i (1+ i)))
          )
          found
        )
      )
    )
  )
)

(defun qj:str-replace (s old new / olen pos out cur)
  (if (or (not (= (type s) 'STR)) (= old ""))
    (if (= (type s) 'STR) s "")
    (progn
      (setq olen (strlen old) out "" cur s)
      (while (setq pos (qj:str-find cur old))
        (setq out (strcat out (substr cur 1 (1- pos)) new))
        (setq cur (substr cur (+ pos olen)))
      )
      (strcat out cur)
    )
  )
)

(defun qj:ends-with-ci (s suf / sl fl)
  (if (and (= (type s) 'STR) (= (type suf) 'STR))
    (progn
      (setq sl (strlen s) fl (strlen suf))
      (and (>= sl fl) (= (strcase (substr s (1+ (- sl fl)) fl)) (strcase suf)))
    )
    nil
  )
)

(defun qj:has-non-ascii (s / len i found)
  (setq found nil)
  (if (= (type s) 'STR)
    (progn
      (setq len (strlen s) i 1)
      (while (and (<= i len) (null found))
        (if (> (ascii (substr s i 1)) 127) (setq found T))
        (setq i (1+ i))
      )
    )
  )
  found
)

(defun qj:parse-real (s fallback / tr v)
  (setq tr (qj:trim s))
  (if (= tr "") fallback (if (setq v (distof tr 2)) (float v) fallback))
)

(defun qj:parse-int (s fallback / tr v)
  (setq tr (qj:trim s))
  (if (= tr "") fallback (if (setq v (distof tr 2)) (fix (+ v (if (>= v 0.0) 0.5 -0.5))) fallback))
)

(defun qj:fmt (val prec)
  (if (numberp val) (rtos (float val) 2 prec) "0")
)

(defun qj:fmt-el (el / s)
  (setq s (rtos (float el) 2 2))
  (if (>= el 0.0) (strcat "+" s) s)
)

(defun qj:is-digit (ch)
  (and (= (type ch) 'STR) (= (strlen ch) 1) (>= (ascii ch) 48) (<= (ascii ch) 57))
)

(defun qj:pad-int (n w / s)
  (setq s (itoa n))
  (while (< (strlen s) w) (setq s (strcat "0" s)))
  s
)

(defun qj:inc-id (s / len i end-i start-i pre num-s suf n w)
  (if (not (and (= (type s) 'STR) (> (strlen s) 0)))
    "01"
    (progn
      (setq len (strlen s) i len end-i nil)
      (while (and (>= i 1) (null end-i))
        (if (qj:is-digit (substr s i 1)) (setq end-i i))
        (setq i (1- i))
      )
      (if (null end-i)
        (strcat s "-2")
        (progn
          (setq start-i end-i)
          (while (and (> start-i 1) (qj:is-digit (substr s (1- start-i) 1)))
            (setq start-i (1- start-i))
          )
          (setq pre   (if (> start-i 1) (substr s 1 (1- start-i)) "")
                num-s (substr s start-i (1+ (- end-i start-i)))
                suf   (if (< end-i len) (substr s (1+ end-i)) "")
                w     (strlen num-s)
                n     (1+ (atoi num-s)))
          (strcat pre (qj:pad-int n w) suf)
        )
      )
    )
  )
)

(defun qj:merge (_a _b _cmp / _res)
  (setq _res nil)
  (while (and _a _b)
    (if (apply _cmp (list (car _a) (car _b)))
      (setq _res (cons (car _a) _res) _a (cdr _a))
      (setq _res (cons (car _b) _res) _b (cdr _b))
    )
  )
  (while _a (setq _res (cons (car _a) _res) _a (cdr _a)))
  (while _b (setq _res (cons (car _b) _res) _b (cdr _b)))
  (reverse _res)
)

(defun qj:merge-sort (_lst _cmp / _n _mid _left _right _cur _i)
  (setq _n (length _lst))
  (if (<= _n 1)
    _lst
    (progn
      (setq _mid (/ _n 2) _left nil _cur _lst _i 0)
      (while (< _i _mid)
        (setq _left (cons (car _cur) _left) _cur (cdr _cur) _i (1+ _i))
      )
      (setq _right _cur)
      (qj:merge (qj:merge-sort (reverse _left) _cmp)
                (qj:merge-sort _right _cmp)
                _cmp)
    )
  )
)

(defun qj:list-pos (target lst / i found)
  (setq i 0 found nil)
  (while (and lst (null found))
    (if (= (car lst) target) (setq found i))
    (setq lst (cdr lst) i (1+ i))
  )
  found
)

(defun qj:assoc-get (k alist def / p)
  (setq p (assoc k alist))
  (if p (cdr p) def)
)

;; 顶层安全键值替换 (避免 AutoLISP 递归 subst 误改嵌套子表!)
(defun qj:assoc-set (k v alist / res found pair)
  (setq res nil found nil)
  (foreach pair alist
    (if (and (null found) (= (car pair) k))
      (setq res (cons (cons k v) res) found T)
      (setq res (cons pair res))
    )
  )
  (if (null found) (setq res (cons (cons k v) res)))
  (reverse res)
)

(defun qj:json-esc (s / len i ch out)
  (if (not (= (type s) 'STR))
    ""
    (progn
      (setq len (strlen s) i 1 out "")
      (while (<= i len)
        (setq ch (substr s i 1))
        (cond
          ((= ch "\\") (setq out (strcat out "\\\\")))
          ((= ch "\"") (setq out (strcat out "\\\"")))
          ((= ch "\n") (setq out (strcat out "\\n")))
          ((= ch "\r") (setq out (strcat out "\\r")))
          ((= ch "\t") (setq out (strcat out "\\t")))
          (T (setq out (strcat out ch)))
        )
        (setq i (1+ i))
      )
      out
    )
  )
)

;; 2D 几何基础工具
(defun qj:tan (a / c) (setq c (cos a)) (if (< (abs c) 1e-9) 0.0 (/ (sin a) c)))
(defun qj:pt2d (p) (list (float (car p)) (float (cadr p))))
(defun qj:dist2d (a b) (distance (qj:pt2d a) (qj:pt2d b)))
(defun qj:vsub (a b) (list (- (car a) (car b)) (- (cadr a) (cadr b))))
(defun qj:vadd (a b) (list (+ (car a) (car b)) (+ (cadr a) (cadr b))))
(defun qj:vscale (v s) (list (* (car v) s) (* (cadr v) s)))
(defun qj:vdot (a b) (+ (* (car a) (car b)) (* (cadr a) (cadr b))))
(defun qj:vcross (a b) (- (* (car a) (cadr b)) (* (cadr a) (car b))))

(defun qj:vnorm (v / l)
  (setq l (sqrt (+ (* (car v) (car v)) (* (cadr v) (cadr v)))))
  (if (> l 1e-9) (list (/ (car v) l) (/ (cadr v) l)) '(1.0 0.0))
)

(defun qj:vleft (u) (list (- (cadr u)) (car u)))

;; 点 p 到矩形框 [cx-hw, cx+hw] x [cy-hd, cy+hd] 的外边缘净距 (框内或边上=0.0)
(defun qj:pt-box-dist (p ctr hw hd / dx dy)
  (setq dx (max 0.0 (- (abs (- (car p) (car ctr))) hw))
        dy (max 0.0 (- (abs (- (cadr p) (cadr ctr))) hd)))
  (sqrt (+ (* dx dx) (* dy dy)))
)

;; 点 p 到线段 ab 的投影: 返回 (dist t-param proj-pt)
(defun qj:pt-seg-proj (p a b / dx dy l2 tv qx qy d)
  (setq dx (- (car b) (car a)) dy (- (cadr b) (cadr a))
        l2 (+ (* dx dx) (* dy dy)))
  (if (<= l2 1e-9)
    (list (qj:dist2d p a) 0.0 (qj:pt2d a))
    (progn
      (setq tv (/ (+ (* (- (car p) (car a)) dx) (* (- (cadr p) (cadr a)) dy)) l2))
      (if (< tv 0.0) (setq tv 0.0))
      (if (> tv 1.0) (setq tv 1.0))
      (setq qx (+ (car a) (* tv dx))
            qy (+ (cadr a) (* tv dy))
            d  (qj:dist2d p (list qx qy)))
      (list d tv (list qx qy))
    )
  )
)

(defun qj:line-line-int (p1 d1 p2 d2 / det dp tv)
  (setq det (qj:vcross d1 d2))
  (if (< (abs det) 1e-9)
    nil
    (progn
      (setq dp (qj:vsub p2 p1) tv (/ (qj:vcross dp d2) det))
      (qj:vadd p1 (qj:vscale d1 tv))
    )
  )
)

(defun qj:seg-seg-int (a1 a2 b1 b2 eps / da db det dp t1 t2)
  (setq da (qj:vsub a2 a1) db (qj:vsub b2 b1) det (qj:vcross da db))
  (if (< (abs det) 1e-9)
    nil
    (progn
      (setq dp (qj:vsub b1 a1)
            t1 (/ (qj:vcross dp db) det)
            t2 (/ (qj:vcross dp da) det))
      (if (and (>= t1 (- eps)) (<= t1 (+ 1.0 eps))
               (>= t2 (- eps)) (<= t2 (+ 1.0 eps)))
        (list t1 t2 (qj:vadd a1 (qj:vscale da t1)))
        nil
      )
    )
  )
)

;; 可读角度归一化: 保证文字始终朝上/朝左读，不倒立
(defun qj:upright-angle (ang / a pi2)
  (setq pi2 (* 2.0 pi) a (float ang))
  (while (< a 0.0) (setq a (+ a pi2)))
  (while (>= a pi2) (setq a (- a pi2)))
  (if (and (> a (* 0.5 pi)) (<= a (* 1.5 pi)))
    (setq a (- a pi))
  )
  (while (< a 0.0) (setq a (+ a pi2)))
  a
)

;; 正向可读外偏移法线 (恒指向图面上方或左方，彻底防止文字盖住桥架/沟/管道!)
(defun qj:upright-normal (ang / a)
  (setq a (qj:upright-angle ang))
  (list (- (sin a)) (cos a))
)

;; 1D 区间减法
(defun qj:subtract-intervals (lo hi gaps / sorted cur res g glo ghi)
  (if (<= hi lo)
    nil
    (if (null gaps)
      (list (cons lo hi))
      (progn
        (setq sorted (qj:merge-sort gaps (function (lambda (x y) (< (car x) (car y)))))
              cur lo res nil)
        (foreach g sorted
          (setq glo (max lo (car g)) ghi (min hi (cdr g)))
          (if (< glo ghi)
            (progn
              (if (> glo (+ cur 1e-4)) (setq res (cons (cons cur glo) res)))
              (if (> ghi cur) (setq cur ghi))
            )
          )
        )
        (if (> hi (+ cur 1e-4)) (setq res (cons (cons cur hi) res)))
        (reverse res)
      )
    )
  )
)

;; 折线按偏移量 dist (正=左侧, 负=右侧) 生成偏移中心线顶点
(defun qj:offset-poly-pts (pts dist / n i p0 p1 p2 u1 u2 n1 n2 a1 b1 inter res)
  (setq n (length pts))
  (if (or (< n 2) (< (abs dist) 1e-6))
    pts
    (progn
      (setq res nil i 0)
      (while (< i n)
        (cond
          ((= i 0)
           (setq u1 (qj:vnorm (qj:vsub (nth 1 pts) (nth 0 pts)))
                 n1 (qj:vleft u1)
                 res (cons (qj:vadd (nth 0 pts) (qj:vscale n1 dist)) res)))
          ((= i (1- n))
           (setq u1 (qj:vnorm (qj:vsub (nth i pts) (nth (1- i) pts)))
                 n1 (qj:vleft u1)
                 res (cons (qj:vadd (nth i pts) (qj:vscale n1 dist)) res)))
          (T
           (setq p0 (nth (1- i) pts) p1 (nth i pts) p2 (nth (1+ i) pts)
                 u1 (qj:vnorm (qj:vsub p1 p0)) u2 (qj:vnorm (qj:vsub p2 p1))
                 n1 (qj:vleft u1) n2 (qj:vleft u2)
                 a1 (qj:vadd p0 (qj:vscale n1 dist))
                 b1 (qj:vadd p1 (qj:vscale n2 dist))
                 inter (qj:line-line-int a1 u1 b1 u2))
           (if (and inter (< (qj:dist2d inter p1) (* 6.0 (abs dist))))
             (setq res (cons inter res))
             (setq res (cons (qj:vadd p1 (qj:vscale n1 dist)) res))
           ))
        )
        (setq i (1+ i))
      )
      (reverse res)
    )
  )
)

;; 根据电缆型号规格查找或智能估算外径 OD (mm)
(defun qj:lookup-cable-od (spec / up found it parts p1 core-n area total-a)
  (setq found nil)
  (if (and (= (type spec) 'STR) (> (strlen spec) 0))
    (progn
      (setq up (strcase (qj:str-replace (qj:trim spec) "*" "X")))
      (foreach it *QJ-CABLE-CATALOG*
        (if (and (null found) (= (strcase (qj:str-replace (car it) "*" "X")) up))
          (setq found (cadr it))
        )
      )
      (if (null found)
        (foreach it *QJ-CABLE-CATALOG*
          (if (and (null found) (qj:ends-with-ci (qj:str-replace (car it) "*" "X") up))
            (setq found (cadr it))
          )
        )
      )
      (if (null found)
        (progn
          (setq total-a 0.0)
          (foreach parts (qj:split (qj:str-replace up "-" "+") "+")
            (setq p1 (qj:str-find parts "X"))
            (if p1
              (progn
                (setq core-n (qj:parse-real (substr parts 1 (1- p1)) 0.0)
                      area   (qj:parse-real (substr parts (1+ p1)) 0.0))
                (if (and (> core-n 0.0) (> area 0.0))
                  (setq total-a (+ total-a (* core-n area)))
                )
              )
            )
          )
          (if (> total-a 0.0) (setq found (+ 7.5 (* 2.15 (sqrt total-a)))) (setq found 22.0))
        )
      )
    )
    (setq found 22.0)
  )
  found
)


;;; ============================================================================
;;; 3. 图层、线型、安全字体样式、实体绘制与 XDATA 持久化
;;; ============================================================================

(defun qj:ssget-curtab (flt / ctab)
  (setq ctab (getvar "CTAB"))
  (if (and ctab (= (type ctab) 'STR) (> (strlen ctab) 0))
    (ssget "_X" (cons (cons 410 ctab) flt))
    (ssget "_X" flt)
  )
)

(defun qj:style-usable-p (sty-name / ent ed f4 f4u h)
  (if (not (and sty-name (= (type sty-name) 'STR) (> (strlen sty-name) 0)))
    nil
    (progn
      (setq ent (tblobjname "STYLE" sty-name))
      (if (not ent)
        (not (null (tblsearch "STYLE" sty-name)))
        (progn
          (setq ed (entget ent '("ACAD"))
                f4 (if (assoc 4 ed) (cdr (assoc 4 ed)) "")
                f4u (strcase f4)
                h  (if (assoc 40 ed) (cdr (assoc 40 ed)) 0.0))
          (cond
            ((> (abs h) 1e-6) nil)
            ((member f4u '("BIGFONT.SHX" "EXTFONT2.SHX")) nil)
            ((and (/= f4 "") (null (findfile f4))) nil)
            (T T)
          )
        )
      )
    )
  )
)

(defun qj:resolve-text-style (/ ss n lim i e ed lay txt sty found cur rec nm f3 f4 fb)
  (cond
    ((and *QJ-TEXT-STYLE* (= (type *QJ-TEXT-STYLE*) 'STR) (tblsearch "STYLE" *QJ-TEXT-STYLE*))
     (setq *QJ-RES-STYLE* *QJ-TEXT-STYLE*) *QJ-TEXT-STYLE*)
    ((and *QJ-RES-STYLE* (qj:style-usable-p *QJ-RES-STYLE*))
     *QJ-RES-STYLE*)
    (T
     (setq found nil)
     (setq ss (ssget "_X" '((0 . "TEXT,MTEXT"))))
     (if ss
       (progn
         (setq n (sslength ss) lim (if (> n 250) 250 n) i 0)
         (while (and (< i lim) (null found))
           (setq e   (ssname ss i) ed (if e (entget e) nil)
                 lay (if (and ed (assoc 8 ed)) (strcase (cdr (assoc 8 ed))) "")
                 txt (if (and ed (assoc 1 ed)) (cdr (assoc 1 ed)) "")
                 sty (if (and ed (assoc 7 ed)) (cdr (assoc 7 ed)) ""))
           (if (and (not (qj:str-find lay "QJ_")) (qj:has-non-ascii txt) (qj:style-usable-p sty))
             (setq found sty)
           )
           (setq i (1+ i))
         )
       )
     )
     (if (null found)
       (progn (setq cur (getvar "TEXTSTYLE")) (if (qj:style-usable-p cur) (setq found cur)))
     )
     (if (null found)
       (progn
         (setq fb nil rec (tblnext "STYLE" T))
         (while (and rec (null found))
           (setq nm (if (assoc 2 rec) (cdr (assoc 2 rec)) "")
                 f3 (if (assoc 3 rec) (cdr (assoc 3 rec)) "")
                 f4 (if (assoc 4 rec) (cdr (assoc 4 rec)) ""))
           (if (and (> (strlen nm) 0) (/= (substr nm 1 1) "|") (qj:style-usable-p nm))
             (if (or (and (/= f4 "") (findfile f4))
                     (and (/= f3 "") (not (qj:ends-with-ci f3 ".SHX"))))
               (setq found nm)
               (if (null fb) (setq fb nm))
             )
           )
           (setq rec (tblnext "STYLE"))
         )
         (if (and (null found) fb) (setq found fb))
       )
     )
     (setq *QJ-RES-STYLE* (cond (found found) ((tblsearch "STYLE" "Standard") "Standard") (T (getvar "TEXTSTYLE"))))
     *QJ-RES-STYLE*
    )
  )
)

(defun qj:ensure-ltype (lt-name / lin-f old-echo)
  (if (not (tblsearch "LTYPE" lt-name))
    (progn
      (setq lin-f (findfile "acadiso.lin"))
      (if (not lin-f) (setq lin-f (findfile "acad.lin")))
      (if (and lin-f (= (getvar "CMDACTIVE") 0))
        (progn
          (setq old-echo (getvar "CMDECHO"))
          (setvar "CMDECHO" 0)
          (command "_.-LINETYPE" "_Load" lt-name lin-f "")
          (qj:drain-cmd 4)
          (if old-echo (setvar "CMDECHO" old-echo))
        )
      )
      (if (not (tblsearch "LTYPE" lt-name))
        (cond
          ((= (strcase lt-name) "DASHED")
           (entmake '((0 . "LTYPE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbLinetypeTableRecord")
                      (2 . "DASHED") (70 . 0) (3 . "Dashed __ __") (72 . 65) (73 . 2)
                      (40 . 19.05) (49 . 12.7) (49 . -6.35))))
          ((= (strcase lt-name) "CENTER")
           (entmake '((0 . "LTYPE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbLinetypeTableRecord")
                      (2 . "CENTER") (70 . 0) (3 . "Center ____ _ ____") (72 . 65) (73 . 4)
                      (40 . 50.8) (49 . 31.75) (49 . -6.35) (49 . 6.35) (49 . -6.35))))
          ((= (strcase lt-name) "DASHDOT")
           (entmake '((0 . "LTYPE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbLinetypeTableRecord")
                      (2 . "DASHDOT") (70 . 0) (3 . "Dash dot __ . __") (72 . 65) (73 . 4)
                      (40 . 25.4) (49 . 12.7) (49 . -6.35) (49 . 0.0) (49 . -6.35))))
          ((= (strcase lt-name) "PHANTOM")
           (entmake '((0 . "LTYPE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbLinetypeTableRecord")
                      (2 . "PHANTOM") (70 . 0) (3 . "Phantom _____ _ _") (72 . 65) (73 . 6)
                      (40 . 63.5) (49 . 31.75) (49 . -6.35) (49 . 6.35) (49 . -6.35) (49 . 6.35) (49 . -6.35))))
        )
      )
    )
  )
)

(defun qj:ensure-layer (name color ltype / lt)
  (setq lt (if (and ltype (tblsearch "LTYPE" ltype)) ltype "Continuous"))
  (if (not (tblsearch "LAYER" name))
    (entmake
      (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord")
            (cons 2 name) '(70 . 0) (cons 62 color) (cons 6 lt))
    )
  )
)

(defun qj:init-env ()
  (regapp *QJ-APP*)
  (qj:ensure-ltype "DASHED")
  (qj:ensure-ltype "CENTER")
  (qj:ensure-ltype "DASHDOT")
  (qj:ensure-ltype "PHANTOM")
  (qj:ensure-layer "QJ_TRAY_CL"   8   "CENTER")
  (qj:ensure-layer "QJ_TRAY_P"    1   "Continuous")
  (qj:ensure-layer "QJ_TRAY_E"    30  "Continuous")
  (qj:ensure-layer "QJ_TRAY_C"    4   "Continuous")
  (qj:ensure-layer "QJ_TRAY_DC"   3   "Continuous")
  (qj:ensure-layer "QJ_TRAY_FIT"  7   "Continuous")
  (qj:ensure-layer "QJ_TRENCH_CL" 8   "CENTER")
  (qj:ensure-layer "QJ_TRENCH"    32  "Continuous")
  (qj:ensure-layer "QJ_WELL"      30  "Continuous")
  (qj:ensure-layer "QJ_PIPE_FC"   5   "DASHED")
  (qj:ensure-layer "QJ_PIPE_WC"   6   "DASHED")
  (qj:ensure-layer "QJ_PIPE_CC"   4   "DASHDOT")
  (qj:ensure-layer "QJ_PIPE_DB"   32  "PHANTOM")
  (qj:ensure-layer "QJ_PIPE_WE"   2   "Continuous")
  (qj:ensure-layer "QJ_EQ"        2   "Continuous")
  (qj:ensure-layer "QJ_NODE"      6   "Continuous")
  (qj:ensure-layer "QJ_CABLE"     140 "Continuous")
  (qj:ensure-layer "QJ_ANNO"      7   "Continuous")
  (qj:ensure-layer "QJ_TABLE"     7   "Continuous")
  (qj:ensure-layer "QJ_CHECK"     1   "Continuous")
  (setq *QJ-RES-STYLE* nil)
  (qj:resolve-text-style)
)

(defun qj:sys-tray-layer (sys / it)
  (setq it (assoc (strcase sys) *QJ-SYS-LIST*))
  (if it (nth 2 it) "QJ_TRAY_P")
)

(defun qj:sys-color (sys / it)
  (setq it (assoc (strcase sys) *QJ-SYS-LIST*))
  (if it (nth 3 it) 1)
)

(defun qj:sys-cable-prefix (sys / it)
  (setq it (assoc (strcase sys) *QJ-SYS-LIST*))
  (if it (nth 4 it) "WP")
)

(defun qj:lay-pipe-layer (lay / it)
  (setq it (assoc (strcase lay) *QJ-LAY-LIST*))
  (if it (nth 2 it) "QJ_PIPE_FC")
)

(defun qj:kv-to-xd (kv-list / res pair k v s)
  (setq res nil)
  (foreach pair kv-list
    (setq k (car pair) v (cdr pair))
    (setq s (strcat k "=" (cond ((= (type v) 'STR) v)
                                ((= (type v) 'INT) (itoa v))
                                ((= (type v) 'REAL) (rtos v 2 4))
                                (T ""))))
    (if (> (strlen s) 220) (setq s (substr s 1 220)))
    (setq res (cons (cons 1000 s) res))
  )
  (reverse res)
)

(defun qj:read-kv (ent / ed xd app-d res it s pos k v)
  (setq res nil)
  (if (and ent (setq ed (entget ent (list *QJ-APP*))))
    (progn
      (setq xd (cdr (assoc -3 ed)))
      (if xd
        (progn
          (setq app-d (cdr (assoc *QJ-APP* xd)))
          (foreach it app-d
            (if (= (car it) 1000)
              (progn
                (setq s (cdr it) pos (qj:str-find s "="))
                (if pos
                  (setq k (substr s 1 (1- pos))
                        v (substr s (1+ pos))
                        res (cons (cons k v) res))
                )
              )
            )
          )
        )
      )
    )
  )
  (reverse res)
)

(defun qj:write-kv (ent kv-list / ed xd new-app new-xd)
  (if (and ent (setq ed (entget ent '("*"))))
    (progn
      (regapp *QJ-APP*)
      (setq new-app (cons *QJ-APP* (qj:kv-to-xd kv-list)))
      (setq xd (cdr (assoc -3 ed)))
      (if xd
        (progn
          (if (assoc *QJ-APP* xd)
            (setq new-xd (subst new-app (assoc *QJ-APP* xd) xd))
            (setq new-xd (append xd (list new-app)))
          )
          (entmod (subst (cons -3 new-xd) (assoc -3 ed) ed))
        )
        (entmod (append ed (list (list -3 new-app))))
      )
    )
  )
)

(defun qj:ent-handle (ent / ed)
  (if (and ent (setq ed (entget ent))) (cdr (assoc 5 ed)) "")
)

(defun qj:move-ents-to-top (ent-list / ss e old-echo)
  (if ent-list
    (progn
      (setq ss (ssadd))
      (foreach e ent-list (if (and e (entget e)) (ssadd e ss)))
      (if (> (sslength ss) 0)
        (progn
          (setq old-echo (getvar "CMDECHO"))
          (setvar "CMDECHO" 0)
          (command "_.DRAWORDER" ss "" "_Front")
          (setvar "CMDECHO" old-echo)
        )
      )
    )
  )
)

(defun qj:draw-line (p1 p2 layer col kv / ed)
  (if kv (regapp *QJ-APP*))
  (setq ed
    (append
      (list '(0 . "LINE") '(100 . "AcDbEntity") (cons 8 layer))
      (if col (list (cons 62 col)) nil)
      (list '(100 . "AcDbLine")
            (cons 10 (list (float (car p1)) (float (cadr p1)) 0.0))
            (cons 11 (list (float (car p2)) (float (cadr p2)) 0.0)))
      (if kv (list (list -3 (cons *QJ-APP* (qj:kv-to-xd kv)))) nil)
    )
  )
  (entmakex ed)
)

(defun qj:draw-arc-seg (p1 p2 bulge layer col kv / ed)
  (if kv (regapp *QJ-APP*))
  (setq ed
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 layer))
      (if col (list (cons 62 col)) nil)
      (list '(100 . "AcDbPolyline") '(90 . 2) '(70 . 0)
            (cons 10 (list (float (car p1)) (float (cadr p1))))
            (cons 42 (float bulge))
            (cons 10 (list (float (car p2)) (float (cadr p2))))
            '(42 . 0.0))
      (if kv (list (list -3 (cons *QJ-APP* (qj:kv-to-xd kv)))) nil)
    )
  )
  (entmakex ed)
)

(defun qj:draw-lwpoly (pts closed lw layer col kv / ed v p b)
  (if (< (length pts) 2)
    nil
    (progn
      (if kv (regapp *QJ-APP*))
      (setq ed
        (append
          (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 layer))
          (if col (list (cons 62 col)) nil)
          (list '(100 . "AcDbPolyline")
                (cons 90 (length pts))
                (cons 70 (if closed 1 0)))
          (if (and lw (> lw 0.0)) (list (cons 43 (float lw))) nil)
        )
      )
      (foreach v pts
        (if (and (listp (car v)) (numberp (cdr v)))
          (setq p (car v) b (float (cdr v)))
          (setq p v b 0.0)
        )
        (setq ed (append ed (list (cons 10 (list (float (car p)) (float (cadr p))))
                                  (cons 42 b))))
      )
      (if kv (setq ed (append ed (list (list -3 (cons *QJ-APP* (qj:kv-to-xd kv)))))))
      (entmakex ed)
    )
  )
)

(defun qj:draw-circle (ctr rad layer col kv / ed)
  (if kv (regapp *QJ-APP*))
  (setq ed
    (append
      (list '(0 . "CIRCLE") '(100 . "AcDbEntity") (cons 8 layer))
      (if col (list (cons 62 col)) nil)
      (list '(100 . "AcDbCircle")
            (cons 10 (list (float (car ctr)) (float (cadr ctr)) 0.0))
            (cons 40 (float rad)))
      (if kv (list (list -3 (cons *QJ-APP* (qj:kv-to-xd kv)))) nil)
    )
  )
  (entmakex ed)
)

;; 带背景遮罩的 MTEXT (attach: 1=左上 4=左中 5=正中 6=右中 8=底中)
(defun qj:draw-mtext (pt str h ang layer col attach kv / a sty ed res)
  (if (not (= (type str) 'STR)) (setq str ""))
  (if kv (regapp *QJ-APP*))
  (setq a (qj:upright-angle ang) sty (qj:resolve-text-style))
  (setq ed
    (append
      (list '(0 . "MTEXT") '(100 . "AcDbEntity") (cons 8 layer))
      (if col (list (cons 62 col)) nil)
      (list '(100 . "AcDbMText")
            (cons 10 (list (float (car pt)) (float (cadr pt)) 0.0))
            (cons 40 (float h))
            '(41 . 0.0)
            (cons 71 (if attach attach 5))
            '(72 . 5)
            (cons 1 str))
      (if (and sty (tblsearch "STYLE" sty)) (list (cons 7 sty)) nil)
      (if *QJ-LABEL-MASK*
        (list (cons 50 a) '(90 . 3) '(63 . 256) '(45 . 1.15) '(441 . 0))
        (list (cons 50 a))
      )
      (if kv (list (list -3 (cons *QJ-APP* (qj:kv-to-xd kv)))) nil)
    )
  )
  (setq res (entmakex ed))
  (if (and res *QJ-LABEL-MASK*) (qj:move-ents-to-top (list res)))
  res
)

(defun qj:sample-arc (p1 p2 bulge steps / dx dy c theta r ht cx cy a1 da k pts)
  (setq dx (- (car p2) (car p1)) dy (- (cadr p2) (cadr p1)) c (sqrt (+ (* dx dx) (* dy dy))))
  (if (or (< c 1e-6) (< (abs bulge) 1e-6))
    (list (qj:pt2d p1))
    (progn
      (setq theta (* 4.0 (atan bulge))
            r     (/ c (* 2.0 (sin (abs (/ theta 2.0)))))
            ht    (/ (- 1.0 (* bulge bulge)) (* 2.0 bulge))
            cx    (/ (+ (car p1) (car p2) (* (- ht) dy)) 2.0)
            cy    (/ (+ (cadr p1) (cadr p2) (* ht dx)) 2.0)
            a1    (atan (- (cadr p1) cy) (- (car p1) cx))
            da    (/ theta (float steps))
            k     0 pts nil)
      (while (< k steps)
        (setq pts (cons (list (+ cx (* r (cos (+ a1 (* k da)))))
                              (+ cy (* r (sin (+ a1 (* k da)))))) pts))
        (setq k (1+ k))
      )
      (reverse pts)
    )
  )
)

(defun qj:get-ent-pts (ent / ed etype raw cur-pt cur-b pair vpts n i p1 p2 b pts)
  (setq ed (if ent (entget ent) nil))
  (if (not ed)
    nil
    (progn
      (setq etype (cdr (assoc 0 ed)))
      (cond
        ((= etype "LINE")
         (list (qj:pt2d (cdr (assoc 10 ed))) (qj:pt2d (cdr (assoc 11 ed)))))
        ((= etype "LWPOLYLINE")
         (setq raw nil cur-pt nil cur-b 0.0)
         (foreach pair ed
           (cond
             ((= (car pair) 10)
              (if cur-pt (setq raw (cons (cons cur-pt cur-b) raw)))
              (setq cur-pt (qj:pt2d (cdr pair)) cur-b 0.0))
             ((= (car pair) 42) (setq cur-b (cdr pair)))
           )
         )
         (if cur-pt (setq raw (cons (cons cur-pt cur-b) raw)))
         (setq vpts (reverse raw) n (length vpts) i 0 pts nil)
         (while (< i (1- n))
           (setq p1 (car (nth i vpts)) b (cdr (nth i vpts)) p2 (car (nth (1+ i) vpts)))
           (if (> (abs b) 1e-4)
             (setq pts (append pts (qj:sample-arc p1 p2 b 6)))
             (setq pts (append pts (list p1)))
           )
           (setq i (1+ i))
         )
         (if (> n 0) (setq pts (append pts (list (car (nth (1- n) vpts))))))
         pts
        )
        (T nil)
      )
    )
  )
)

(defun qj:poly-total-len (pts / tot i n)
  (setq tot 0.0 n (length pts) i 0)
  (while (< i (1- n))
    (setq tot (+ tot (qj:dist2d (nth i pts) (nth (1+ i) pts))))
    (setq i (1+ i))
  )
  tot
)

;; 计算实体中心点与外包络宽深: 返回 (list center-pt width depth)
(defun qj:ent-geom-box (ent / ed etype pts minx maxx miny maxy p r cx cy)
  (setq ed (if ent (entget ent) nil))
  (if (not ed)
    nil
    (progn
      (setq etype (cdr (assoc 0 ed)))
      (cond
        ((= etype "CIRCLE")
         (setq r (cdr (assoc 40 ed)))
         (list (qj:pt2d (cdr (assoc 10 ed))) (* 2.0 r) (* 2.0 r)))
        ((member etype '("LINE" "LWPOLYLINE"))
         (setq pts (qj:get-ent-pts ent))
         (if pts
           (progn
             (setq minx (car (car pts)) maxx minx miny (cadr (car pts)) maxy miny)
             (foreach p pts
               (if (< (car p) minx) (setq minx (car p)))
               (if (> (car p) maxx) (setq maxx (car p)))
               (if (< (cadr p) miny) (setq miny (cadr p)))
               (if (> (cadr p) maxy) (setq maxy (cadr p)))
             )
             (list (list (* 0.5 (+ minx maxx)) (* 0.5 (+ miny maxy)))
                   (max 100.0 (- maxx minx))
                   (max 100.0 (- maxy miny)))
           )
           nil
         ))
        ((member etype '("INSERT" "ARC" "POINT" "TEXT" "MTEXT"))
         (list (qj:pt2d (cdr (assoc 10 ed))) 500.0 400.0))
        (T nil)
      )
    )
  )
)

(defun qj:ent-center (ent / gb)
  (setq gb (qj:ent-geom-box ent))
  (if gb (car gb) nil)
)

;; 获取实体下一个可用编号 (如 T-001, G-001, DJ-01, P-001, N-001)
(defun qj:next-entity-id (kind prefix pad-w / ss n i e kv id max-n num)
  (setq max-n 0)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (= (qj:assoc-get "KIND" kv "") kind)
          (progn
            (setq id (qj:assoc-get "ID" kv ""))
            (if (and (> (strlen id) (strlen prefix))
                     (= (strcase (substr id 1 (strlen prefix))) (strcase prefix)))
              (progn
                (setq num (atoi (substr id (1+ (strlen prefix)))))
                (if (> num max-n) (setq max-n num))
              )
            )
          )
        )
        (setq i (1+ i))
      )
    )
  )
  (strcat prefix (qj:pad-int (1+ max-n) pad-w))
)

;; 根据设备分类模板 + 楼层自动计算图面上不重号的下一个设备位号
(defun qj:next-eq-tag (eqtype zone / tpl pre use-z full-pre ss n i e kv tag max-n num)
  (setq tpl (assoc eqtype *QJ-EQ-TEMPLATES*)
        pre (if tpl (nth 2 tpl) "EQ")
        use-z (if tpl (nth 3 tpl) nil))
  (setq full-pre (if (and use-z (/= (qj:trim zone) ""))
                   (strcat pre "-" (qj:trim zone) "-")
                   (strcat pre "-")))
  (setq max-n 0)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (= (qj:assoc-get "KIND" kv "") "EQ")
          (progn
            (setq tag (qj:assoc-get "TAG" kv ""))
            (if (and (> (strlen tag) (strlen full-pre))
                     (= (strcase (substr tag 1 (strlen full-pre))) (strcase full-pre)))
              (progn
                (setq num (atoi (substr tag (1+ (strlen full-pre)))))
                (if (> num max-n) (setq max-n num))
              )
            )
          )
        )
        (setq i (1+ i))
      )
    )
  )
  (strcat full-pre (qj:pad-int (1+ max-n) 2))
)

;; 根据电缆系统类别自动计算不重号的下一个电缆编号 (WP01/WE01/WC01/WDC01)
(defun qj:next-cable-id (sys / pre ss n i e kv cid max-n num)
  (setq pre (qj:sys-cable-prefix sys) max-n 0)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (and (= (qj:assoc-get "KIND" kv "") "CABLE")
                 (= (qj:assoc-get "MASTER" kv "1") "1"))
          (progn
            (setq cid (qj:assoc-get "CID" kv ""))
            (if (and (> (strlen cid) (strlen pre))
                     (= (strcase (substr cid 1 (strlen pre))) (strcase pre)))
              (progn
                (setq num (atoi (substr cid (1+ (strlen pre)))))
                (if (> num max-n) (setq max-n num))
              )
            )
          )
        )
        (setq i (1+ i))
      )
    )
  )
  (strcat pre (qj:pad-int (1+ max-n) 2))
)


;;; ============================================================================
;;; 4. DCL 加载与中文可视化对话框 (含 9 个面板完整纯 ASCII 兜底)
;;; ============================================================================

(defun qj:write-ascii-dcl (filepath / fp ln)
  (setq fp (open filepath "w"))
  (if fp
    (progn
      (foreach ln
        '(
          "qj_tray_dlg : dialog { label = \"Tray Settings (QJTRAY)\";"
          "  : popup_list { key = \"pop_sys\"; label = \"System:\"; edit_width = 18; }"
          "  : popup_list { key = \"pop_ttype\"; label = \"Type:\"; edit_width = 18; }"
          "  : popup_list { key = \"pop_preset\"; label = \"Preset:\"; edit_width = 24; }"
          "  : row { : edit_box { key = \"ed_w\"; label = \"W(mm):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_h\"; label = \"H(mm):\"; edit_width = 8; } }"
          "  : row { : edit_box { key = \"ed_el1\"; label = \"EL1(m):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_el2\"; label = \"EL2(m):\"; edit_width = 8; } }"
          "  : edit_box { key = \"ed_zone\"; label = \"Zone:\"; edit_width = 12; }"
          "  : toggle { key = \"tg_label\"; label = \"Auto Label\"; }"
          "  : radio_row { key = \"rg_align\"; : radio_button { key = \"rb_al_c\"; label = \"Center\"; } : radio_button { key = \"rb_al_l\"; label = \"Left\"; } : radio_button { key = \"rb_al_r\"; label = \"Right\"; } }"
          "  : radio_row { key = \"rg_bend\"; : radio_button { key = \"rb_bd_m\"; label = \"Miter45\"; } : radio_button { key = \"rb_bd_a\"; label = \"Arc\"; } }"
          "  ok_cancel; }"
          "qj_trench_dlg : dialog { label = \"Trench Settings (QJTRENCH)\";"
          "  : popup_list { key = \"pop_sys\"; label = \"System:\"; edit_width = 22; }"
          "  : popup_list { key = \"pop_preset\"; label = \"Preset:\"; edit_width = 24; }"
          "  : row { : edit_box { key = \"ed_w\"; label = \"W(mm):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_h\"; label = \"H(mm):\"; edit_width = 8; } }"
          "  : row { : edit_box { key = \"ed_el1\"; label = \"EL1(m):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_el2\"; label = \"EL2(m):\"; edit_width = 8; } }"
          "  : row { : edit_box { key = \"ed_tiers\"; label = \"Tiers:\"; edit_width = 6; }"
          "          : edit_box { key = \"ed_zone\"; label = \"Zone:\"; edit_width = 10; } }"
          "  : toggle { key = \"tg_label\"; label = \"Auto Label\"; }"
          "  : radio_row { key = \"rg_align\"; : radio_button { key = \"rb_al_c\"; label = \"Center\"; } : radio_button { key = \"rb_al_l\"; label = \"Left\"; } : radio_button { key = \"rb_al_r\"; label = \"Right\"; } }"
          "  ok_cancel; }"
          "qj_well_dlg : dialog { label = \"Cable Well (QJWELL)\";"
          "  : popup_list { key = \"pop_wpreset\"; label = \"Preset:\"; edit_width = 28; }"
          "  : edit_box { key = \"ed_wid\"; label = \"Well ID:\"; edit_width = 12; }"
          "  : popup_list { key = \"pop_sys\"; label = \"Sys:\"; edit_width = 16; }"
          "  : row { : edit_box { key = \"ed_ww\"; label = \"W:\"; edit_width = 7; }"
          "          : edit_box { key = \"ed_wl\"; label = \"L:\"; edit_width = 7; }"
          "          : edit_box { key = \"ed_wh\"; label = \"H:\"; edit_width = 7; } }"
          "  : row { : edit_box { key = \"ed_el\"; label = \"EL(m):\"; edit_width = 7; }"
          "          : edit_box { key = \"ed_extra\"; label = \"Extra(m):\"; edit_width = 7; }"
          "          : edit_box { key = \"ed_zone\"; label = \"Zone:\"; edit_width = 7; } }"
          "  : text { key = \"txt_whint\"; label = \"Pipes/trenches connect at outer wall.\"; }"
          "  ok_cancel; }"
          "qj_pipe_dlg : dialog { label = \"Pipe Settings (QJPIPE)\";"
          "  : popup_list { key = \"pop_sys\"; label = \"System:\"; edit_width = 18; }"
          "  : popup_list { key = \"pop_mat\"; label = \"Mat:\"; edit_width = 18; }"
          "  : popup_list { key = \"pop_dn\"; label = \"DN:\"; edit_width = 12; }"
          "  : edit_box { key = \"ed_cnt\"; label = \"Count:\"; edit_width = 6; }"
          "  : popup_list { key = \"pop_lay\"; label = \"Laying:\"; edit_width = 24; }"
          "  : row { : edit_box { key = \"ed_el1\"; label = \"EL1(m):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_el2\"; label = \"EL2(m):\"; edit_width = 8; } }"
          "  : row { : edit_box { key = \"ed_rk\"; label = \"Bend xDN:\"; edit_width = 6; }"
          "          : edit_box { key = \"ed_zone\"; label = \"Zone:\"; edit_width = 10; } }"
          "  : toggle { key = \"tg_label\"; label = \"Auto Label\"; }"
          "  ok_cancel; }"
          "qj_eq_dlg : dialog { label = \"Equipment (QJEQ)\";"
          "  : popup_list { key = \"pop_eqtype\"; label = \"Type:\"; edit_width = 28; }"
          "  : edit_box { key = \"ed_tag\"; label = \"Tag:\"; edit_width = 16; }"
          "  : edit_box { key = \"ed_name\"; label = \"Name:\"; edit_width = 24; }"
          "  : row { : edit_box { key = \"ed_el\"; label = \"EL(m):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_res\"; label = \"Reserve(m):\"; edit_width = 8; } }"
          "  : edit_box { key = \"ed_zone\"; label = \"Zone:\"; edit_width = 10; }"
          "  : radio_row { key = \"rg_entry\"; : radio_button { key = \"rb_en_bot\"; label = \"Bot\"; } : radio_button { key = \"rb_en_top\"; label = \"Top\"; } : radio_button { key = \"rb_en_sid\"; label = \"Side\"; } }"
          "  ok_cancel; }"
          "qj_node_dlg : dialog { label = \"Node/Riser (QJNODE)\";"
          "  : popup_list { key = \"pop_ntype\"; label = \"Type:\"; edit_width = 26; }"
          "  : edit_box { key = \"ed_portal\"; label = \"Portal/ID:\"; edit_width = 14; }"
          "  : popup_list { key = \"pop_sys\"; label = \"Sys:\"; edit_width = 12; }"
          "  : row { : edit_box { key = \"ed_el1\"; label = \"EL1(m):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_el2\"; label = \"EL2(m):\"; edit_width = 8; } }"
          "  : row { : edit_box { key = \"ed_extra\"; label = \"Extra(m):\"; edit_width = 8; }"
          "          : edit_box { key = \"ed_zone\"; label = \"Zone:\"; edit_width = 10; } }"
          "  : text { key = \"txt_hint\"; label = \"Same Portal links floors.\"; }"
          "  ok_cancel; }"
          "qj_link_dlg : dialog { label = \"Cable Link (QJLINK)\";"
          "  : text { key = \"txt_endpoints\"; label = \"From -> To\"; }"
          "  : edit_box { key = \"ed_cid\"; label = \"CableID:\"; edit_width = 14; }"
          "  : popup_list { key = \"pop_sys\"; label = \"System:\"; edit_width = 16; }"
          "  : popup_list { key = \"pop_spec\"; label = \"Catalog:\"; edit_width = 30; }"
          "  : edit_box { key = \"ed_spec\"; label = \"Spec:\"; edit_width = 30; }"
          "  : row { : edit_box { key = \"ed_n\"; label = \"Count:\"; edit_width = 6; }"
          "          : edit_box { key = \"ed_od\"; label = \"OD(mm):\"; edit_width = 8; } }"
          "  : toggle { key = \"tg_via\"; label = \"Pick Via Point\"; }"
          "  : toggle { key = \"tg_trace\"; label = \"Highlight Route\"; }"
          "  ok_cancel; }"
          "qj_set_dlg : dialog { label = \"Settings (QJSET)\";"
          "  : edit_box { key = \"ed_scale\"; label = \"Scale 1:N:\"; edit_width = 8; }"
          "  : edit_box { key = \"ed_txth\"; label = \"TextH(mm):\"; edit_width = 8; }"
          "  : edit_box { key = \"ed_laboff\"; label = \"LabelOff(xH):\"; edit_width = 8; }"
          "  : toggle { key = \"tg_mask\"; label = \"Mask MTEXT\"; }"
          "  : edit_box { key = \"ed_snap\"; label = \"Snap(mm):\"; edit_width = 8; }"
          "  : edit_box { key = \"ed_attach\"; label = \"EdgeAttach(mm):\"; edit_width = 8; }"
          "  : edit_box { key = \"ed_wpipe\"; label = \"PipeWeight:\"; edit_width = 8; }"
          "  : toggle { key = \"tg_strict\"; label = \"Strict System Isolation\"; }"
          "  : toggle { key = \"tg_ortho_drop\"; label = \"Ortho L-Shape Drop\"; }"
          "  : edit_box { key = \"ed_kwave\"; label = \"K_wave:\"; edit_width = 8; }"
          "  : popup_list { key = \"pop_round\"; label = \"Round:\"; edit_width = 14; }"
          "  : edit_box { key = \"ed_term_head\"; label = \"TermHead(m):\"; edit_width = 8; }"
          "  ok_cancel; }"
          "qj_table_dlg : dialog { label = \"Table & Export (QJTABLE)\";"
          "  : radio_column { key = \"rg_tmode\"; : radio_button { key = \"rb_tb_det\"; label = \"Detail Schedule\"; } : radio_button { key = \"rb_tb_sum\"; label = \"Spec Summary\"; } : radio_button { key = \"rb_tb_bom\"; label = \"Route BOM\"; } }"
          "  : edit_box { key = \"ed_tblh\"; label = \"TextH(mm):\"; edit_width = 8; }"
          "  : toggle { key = \"tg_exp_json\"; label = \"Also Export JSON + CSV\"; }"
          "  ok_cancel; }"
        )
        (write-line ln fp)
      )
      (close fp)
      filepath
    )
    nil
  )
)

(defun qj:load-dcl (/ path id tmp)
  (setq path nil)
  (cond
    ((and *QJ-DCL-PATH* (findfile *QJ-DCL-PATH*)) (setq path *QJ-DCL-PATH*))
    ((and *QJ-DCL-PATH-ALT* (findfile *QJ-DCL-PATH-ALT*)) (setq path *QJ-DCL-PATH-ALT*))
    ((findfile "QJRouteMac.dcl") (setq path (findfile "QJRouteMac.dcl")))
    (T
     (setq tmp "/tmp/QJRouteMac_fallback.dcl")
     (qj:write-ascii-dcl tmp)
     (setq path tmp))
  )
  (setq id (load_dialog path))
  (if (and id (>= id 0)) id nil)
)

(defun qj:fill-list (key items idx / it)
  (start_list key)
  (foreach it items (add_list it))
  (end_list)
  (if (and idx (>= idx 0) (< idx (length items)))
    (set_tile key (itoa idx))
    (set_tile key "0")
  )
)

;; 桥架参数对话框
(defun qj:dlg-tray (/ dcl-id ok sys-idx tt-idx pre-idx i it)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_tray_dlg" dcl-id))
    (progn
      (setq sys-idx (qj:list-pos *QJ-TRAY-SYS* (mapcar 'car *QJ-SYS-LIST*))
            tt-idx  (qj:list-pos *QJ-TRAY-TYPE* (mapcar 'car *QJ-TTYPE-LIST*))
            pre-idx (1- (length *QJ-TRAY-PRESETS*)) i 0)
      (foreach it *QJ-TRAY-PRESETS*
        (if (and (cadr it) (= (cadr it) *QJ-TRAY-W*) (= (caddr it) *QJ-TRAY-H*)) (setq pre-idx i))
        (setq i (1+ i))
      )
      (qj:fill-list "pop_sys" (mapcar 'cadr *QJ-SYS-LIST*) (if sys-idx sys-idx 0))
      (qj:fill-list "pop_ttype" (mapcar 'cadr *QJ-TTYPE-LIST*) (if tt-idx tt-idx 0))
      (qj:fill-list "pop_preset" (mapcar 'car *QJ-TRAY-PRESETS*) pre-idx)
      (set_tile "ed_w" (qj:fmt *QJ-TRAY-W* 0))
      (set_tile "ed_h" (qj:fmt *QJ-TRAY-H* 0))
      (set_tile "ed_el1" (qj:fmt *QJ-TRAY-EL1* 2))
      (set_tile "ed_el2" (qj:fmt *QJ-TRAY-EL2* 2))
      (set_tile "ed_zone" *QJ-TRAY-ZONE*)
      (set_tile "tg_label" (if *QJ-TRAY-AUTOLAB* "1" "0"))
      (set_tile "rg_align" (cond ((= *QJ-TRAY-ALIGN* "L") "rb_al_l") ((= *QJ-TRAY-ALIGN* "R") "rb_al_r") (T "rb_al_c")))
      (set_tile "rg_bend" (if (= *QJ-TRAY-BEND* "A") "rb_bd_a" "rb_bd_m"))

      (action_tile "pop_preset"
        "(progn
           (setq _p (nth (atoi $value) *QJ-TRAY-PRESETS*))
           (if (cadr _p)
             (progn (set_tile \"ed_w\" (qj:fmt (cadr _p) 0))
                    (set_tile \"ed_h\" (qj:fmt (caddr _p) 0)))))")
      (action_tile "ed_el1" "(set_tile \"ed_el2\" $value)")
      (action_tile "accept"
        "(progn
           (setq *QJ-TRAY-SYS*     (car (nth (atoi (get_tile \"pop_sys\")) *QJ-SYS-LIST*))
                 *QJ-TRAY-TYPE*    (car (nth (atoi (get_tile \"pop_ttype\")) *QJ-TTYPE-LIST*))
                 *QJ-TRAY-W*       (max 50.0 (qj:parse-real (get_tile \"ed_w\") *QJ-TRAY-W*))
                 *QJ-TRAY-H*       (max 25.0 (qj:parse-real (get_tile \"ed_h\") *QJ-TRAY-H*))
                 *QJ-TRAY-EL1*     (qj:parse-real (get_tile \"ed_el1\") *QJ-TRAY-EL1*)
                 *QJ-TRAY-EL2*     (qj:parse-real (get_tile \"ed_el2\") *QJ-TRAY-EL2*)
                 *QJ-TRAY-ZONE*    (qj:trim (get_tile \"ed_zone\"))
                 *QJ-TRAY-AUTOLAB* (= (get_tile \"tg_label\") \"1\")
                 *QJ-TRAY-ALIGN*   (cond ((= (get_tile \"rg_align\") \"rb_al_l\") \"L\")
                                         ((= (get_tile \"rg_align\") \"rb_al_r\") \"R\")
                                         (T \"C\"))
                 *QJ-TRAY-BEND*    (if (= (get_tile \"rg_bend\") \"rb_bd_a\") \"A\" \"M\"))
           (if (= *QJ-TRAY-ZONE* \"\") (setq *QJ-TRAY-ZONE* \"1F\"))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 电缆沟参数对话框
(defun qj:dlg-trench (/ dcl-id ok sidx pidx i it)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_trench_dlg" dcl-id))
    (progn
      (setq sidx (qj:list-pos *QJ-TR-SYS* (mapcar 'car *QJ-SYS-ALL-LIST*))
            pidx (1- (length *QJ-TRENCH-PRESETS*)) i 0)
      (foreach it *QJ-TRENCH-PRESETS*
        (if (and (cadr it) (= (cadr it) *QJ-TR-W*) (= (caddr it) *QJ-TR-H*)) (setq pidx i))
        (setq i (1+ i))
      )
      (qj:fill-list "pop_sys" (mapcar 'cadr *QJ-SYS-ALL-LIST*) (if sidx sidx 0))
      (qj:fill-list "pop_preset" (mapcar 'car *QJ-TRENCH-PRESETS*) pidx)
      (set_tile "ed_w" (qj:fmt *QJ-TR-W* 0))
      (set_tile "ed_h" (qj:fmt *QJ-TR-H* 0))
      (set_tile "ed_el1" (qj:fmt *QJ-TR-EL1* 2))
      (set_tile "ed_el2" (qj:fmt *QJ-TR-EL2* 2))
      (set_tile "ed_tiers" (itoa *QJ-TR-TIERS*))
      (set_tile "ed_zone" *QJ-TR-ZONE*)
      (set_tile "tg_label" (if *QJ-TR-AUTOLAB* "1" "0"))
      (set_tile "rg_align" (cond ((= *QJ-TR-ALIGN* "L") "rb_al_l") ((= *QJ-TR-ALIGN* "R") "rb_al_r") (T "rb_al_c")))

      (action_tile "pop_preset"
        "(progn
           (setq _p (nth (atoi $value) *QJ-TRENCH-PRESETS*))
           (if (cadr _p)
             (progn (set_tile \"ed_w\" (qj:fmt (cadr _p) 0))
                    (set_tile \"ed_h\" (qj:fmt (caddr _p) 0)))))")
      (action_tile "ed_el1" "(set_tile \"ed_el2\" $value)")
      (action_tile "accept"
        "(progn
           (setq *QJ-TR-SYS*     (car (nth (atoi (get_tile \"pop_sys\")) *QJ-SYS-ALL-LIST*))
                 *QJ-TR-W*       (max 200.0 (qj:parse-real (get_tile \"ed_w\") *QJ-TR-W*))
                 *QJ-TR-H*       (max 200.0 (qj:parse-real (get_tile \"ed_h\") *QJ-TR-H*))
                 *QJ-TR-EL1*     (qj:parse-real (get_tile \"ed_el1\") *QJ-TR-EL1*)
                 *QJ-TR-EL2*     (qj:parse-real (get_tile \"ed_el2\") *QJ-TR-EL2*)
                 *QJ-TR-TIERS*   (max 1 (qj:parse-int (get_tile \"ed_tiers\") 2))
                 *QJ-TR-ZONE*    (qj:trim (get_tile \"ed_zone\"))
                 *QJ-TR-AUTOLAB* (= (get_tile \"tg_label\") \"1\")
                 *QJ-TR-ALIGN*   (cond ((= (get_tile \"rg_align\") \"rb_al_l\") \"L\")
                                       ((= (get_tile \"rg_align\") \"rb_al_r\") \"R\")
                                       (T \"C\")))
           (if (= *QJ-TR-ZONE* \"\") (setq *QJ-TR-ZONE* \"OUT\"))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 电缆井参数对话框 (井宽 W / 井长 L / 井深 H 均可手改)
(defun qj:dlg-well (/ dcl-id ok pidx sidx i it)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_well_dlg" dcl-id))
    (progn
      (setq sidx (qj:list-pos *QJ-WELL-SYS* (mapcar 'car *QJ-SYS-ALL-LIST*))
            pidx (1- (length *QJ-WELL-PRESETS*)) i 0)
      (foreach it *QJ-WELL-PRESETS*
        (if (and (nth 1 it) (= (nth 1 it) *QJ-WELL-W*) (= (nth 2 it) *QJ-WELL-L*) (= (nth 3 it) *QJ-WELL-H*))
          (setq pidx i)
        )
        (setq i (1+ i))
      )
      (qj:fill-list "pop_wpreset" (mapcar 'car *QJ-WELL-PRESETS*) pidx)
      (qj:fill-list "pop_sys" (mapcar 'cadr *QJ-SYS-ALL-LIST*) (if sidx sidx 0))
      (set_tile "ed_wid" *QJ-WELL-ID*)
      (set_tile "ed_ww" (qj:fmt *QJ-WELL-W* 0))
      (set_tile "ed_wl" (qj:fmt *QJ-WELL-L* 0))
      (set_tile "ed_wh" (qj:fmt *QJ-WELL-H* 0))
      (set_tile "ed_el" (qj:fmt *QJ-WELL-EL* 2))
      (set_tile "ed_extra" (qj:fmt *QJ-WELL-EXTRA* 2))
      (set_tile "ed_zone" *QJ-WELL-ZONE*)

      (action_tile "pop_wpreset"
        "(progn
           (setq _wp (nth (atoi $value) *QJ-WELL-PRESETS*))
           (if (nth 1 _wp)
             (progn
               (set_tile \"ed_ww\" (qj:fmt (nth 1 _wp) 0))
               (set_tile \"ed_wl\" (qj:fmt (nth 2 _wp) 0))
               (set_tile \"ed_wh\" (qj:fmt (nth 3 _wp) 0))
               (set_tile \"ed_extra\" (qj:fmt (nth 4 _wp) 2)))))")
      (action_tile "accept"
        "(progn
           (setq *QJ-WELL-ID*    (qj:trim (get_tile \"ed_wid\"))
                 *QJ-WELL-SYS*   (car (nth (atoi (get_tile \"pop_sys\")) *QJ-SYS-ALL-LIST*))
                 *QJ-WELL-W*     (max 300.0 (qj:parse-real (get_tile \"ed_ww\") *QJ-WELL-W*))
                 *QJ-WELL-L*     (max 300.0 (qj:parse-real (get_tile \"ed_wl\") *QJ-WELL-L*))
                 *QJ-WELL-H*     (max 300.0 (qj:parse-real (get_tile \"ed_wh\") *QJ-WELL-H*))
                 *QJ-WELL-EL*    (qj:parse-real (get_tile \"ed_el\") *QJ-WELL-EL*)
                 *QJ-WELL-EXTRA* (max 0.0 (qj:parse-real (get_tile \"ed_extra\") 1.5))
                 *QJ-WELL-ZONE*  (qj:trim (get_tile \"ed_zone\")))
           (if (= *QJ-WELL-ID* \"\") (setq *QJ-WELL-ID* (qj:next-entity-id \"WELL\" \"DJ-\" 2)))
           (if (= *QJ-WELL-ZONE* \"\") (setq *QJ-WELL-ZONE* \"OUT\"))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 埋管参数对话框
(defun qj:dlg-pipe (/ dcl-id ok sys-idx mat-idx dn-idx lay-idx dn-strs)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_pipe_dlg" dcl-id))
    (progn
      (setq dn-strs (mapcar (function (lambda (d) (strcat "DN" (qj:fmt d 0)))) *QJ-DN-LIST*))
      (setq sys-idx (qj:list-pos *QJ-PIPE-SYS* (mapcar 'car *QJ-SYS-LIST*))
            mat-idx (qj:list-pos *QJ-PIPE-MAT* (mapcar 'car *QJ-MAT-LIST*))
            dn-idx  (qj:list-pos *QJ-PIPE-DN* *QJ-DN-LIST*)
            lay-idx (qj:list-pos *QJ-PIPE-LAY* (mapcar 'car *QJ-LAY-LIST*)))
      (qj:fill-list "pop_sys" (mapcar 'cadr *QJ-SYS-LIST*) (if sys-idx sys-idx 0))
      (qj:fill-list "pop_mat" (mapcar 'cadr *QJ-MAT-LIST*) (if mat-idx mat-idx 0))
      (qj:fill-list "pop_dn" dn-strs (if dn-idx dn-idx 4))
      (qj:fill-list "pop_lay" (mapcar 'cadr *QJ-LAY-LIST*) (if lay-idx lay-idx 0))
      (set_tile "ed_cnt" (itoa *QJ-PIPE-CNT*))
      (set_tile "ed_el1" (qj:fmt *QJ-PIPE-EL1* 2))
      (set_tile "ed_el2" (qj:fmt *QJ-PIPE-EL2* 2))
      (set_tile "ed_rk" (qj:fmt *QJ-PIPE-RK* 1))
      (set_tile "ed_zone" *QJ-PIPE-ZONE*)
      (set_tile "tg_label" (if *QJ-PIPE-AUTOLAB* "1" "0"))

      (action_tile "pop_lay"
        "(progn
           (setq _l (nth (atoi $value) *QJ-LAY-LIST*))
           (set_tile \"ed_el1\" (qj:fmt (nth 3 _l) 2))
           (set_tile \"ed_el2\" (qj:fmt (nth 3 _l) 2))
           (set_tile \"ed_rk\"  (qj:fmt (nth 4 _l) 1)))")
      (action_tile "ed_el1" "(set_tile \"ed_el2\" $value)")
      (action_tile "accept"
        "(progn
           (setq *QJ-PIPE-SYS*     (car (nth (atoi (get_tile \"pop_sys\")) *QJ-SYS-LIST*))
                 *QJ-PIPE-MAT*     (car (nth (atoi (get_tile \"pop_mat\")) *QJ-MAT-LIST*))
                 *QJ-PIPE-DN*      (nth (atoi (get_tile \"pop_dn\")) *QJ-DN-LIST*)
                 *QJ-PIPE-CNT*     (max 1 (qj:parse-int (get_tile \"ed_cnt\") 1))
                 *QJ-PIPE-LAY*     (car (nth (atoi (get_tile \"pop_lay\")) *QJ-LAY-LIST*))
                 *QJ-PIPE-EL1*     (qj:parse-real (get_tile \"ed_el1\") *QJ-PIPE-EL1*)
                 *QJ-PIPE-EL2*     (qj:parse-real (get_tile \"ed_el2\") *QJ-PIPE-EL2*)
                 *QJ-PIPE-RK*      (max 0.0 (qj:parse-real (get_tile \"ed_rk\") 6.0))
                 *QJ-PIPE-ZONE*    (qj:trim (get_tile \"ed_zone\"))
                 *QJ-PIPE-AUTOLAB* (= (get_tile \"tg_label\") \"1\"))
           (if (= *QJ-PIPE-ZONE* \"\") (setq *QJ-PIPE-ZONE* \"1F\"))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 设备参数对话框 (切换设备分类或楼层时自动生成专属编号前缀!)
(defun qj:dlg-eq (keep-tag-p / dcl-id ok idx)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_eq_dlg" dcl-id))
    (progn
      (setq idx (qj:list-pos *QJ-EQ-TYPE* (mapcar 'car *QJ-EQ-TEMPLATES*)))
      (if (not keep-tag-p)
        (setq *QJ-EQ-TAG* (qj:next-eq-tag *QJ-EQ-TYPE* *QJ-EQ-ZONE*))
      )
      (qj:fill-list "pop_eqtype" (mapcar 'cadr *QJ-EQ-TEMPLATES*) (if idx idx 2))
      (set_tile "ed_tag" *QJ-EQ-TAG*)
      (set_tile "ed_name" *QJ-EQ-NAME*)
      (set_tile "ed_el" (qj:fmt *QJ-EQ-EL* 2))
      (set_tile "ed_res" (qj:fmt *QJ-EQ-RES* 2))
      (set_tile "ed_zone" *QJ-EQ-ZONE*)
      (set_tile "rg_entry" (cond ((= *QJ-EQ-ENTRY* "TOP") "rb_en_top") ((= *QJ-EQ-ENTRY* "SID") "rb_en_sid") (T "rb_en_bot")))

      (action_tile "pop_eqtype"
        "(progn
           (setq _t (nth (atoi $value) *QJ-EQ-TEMPLATES*)
                 _z (qj:trim (get_tile \"ed_zone\")))
           (set_tile \"ed_tag\"  (qj:next-eq-tag (car _t) _z))
           (set_tile \"ed_name\" (nth 4 _t))
           (set_tile \"ed_el\"   (qj:fmt (nth 5 _t) 2))
           (set_tile \"ed_res\"  (qj:fmt (nth 6 _t) 2))
           (set_tile \"rg_entry\" (cond ((= (nth 7 _t) \"TOP\") \"rb_en_top\")
                                        ((= (nth 7 _t) \"SID\") \"rb_en_sid\")
                                        (T \"rb_en_bot\"))))")
      (action_tile "ed_zone"
        "(progn
           (setq _t (nth (atoi (get_tile \"pop_eqtype\")) *QJ-EQ-TEMPLATES*))
           (if (nth 3 _t)
             (set_tile \"ed_tag\" (qj:next-eq-tag (car _t) (qj:trim $value)))))")
      (action_tile "accept"
        "(progn
           (setq *QJ-EQ-TYPE*  (car (nth (atoi (get_tile \"pop_eqtype\")) *QJ-EQ-TEMPLATES*))
                 *QJ-EQ-TAG*   (qj:trim (get_tile \"ed_tag\"))
                 *QJ-EQ-NAME*  (qj:trim (get_tile \"ed_name\"))
                 *QJ-EQ-EL*    (qj:parse-real (get_tile \"ed_el\") *QJ-EQ-EL*)
                 *QJ-EQ-RES*   (max 0.0 (qj:parse-real (get_tile \"ed_res\") *QJ-EQ-RES*))
                 *QJ-EQ-ZONE*  (qj:trim (get_tile \"ed_zone\"))
                 *QJ-EQ-ENTRY* (cond ((= (get_tile \"rg_entry\") \"rb_en_top\") \"TOP\")
                                     ((= (get_tile \"rg_entry\") \"rb_en_sid\") \"SID\")
                                     (T \"BOT\")))
           (if (= *QJ-EQ-ZONE* \"\") (setq *QJ-EQ-ZONE* \"1F\"))
           (if (= *QJ-EQ-TAG* \"\") (setq *QJ-EQ-TAG* (qj:next-eq-tag *QJ-EQ-TYPE* *QJ-EQ-ZONE*)))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 节点/竖井对话框
(defun qj:dlg-node (/ dcl-id ok idx sidx)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_node_dlg" dcl-id))
    (progn
      (setq idx (qj:list-pos *QJ-NODE-TYPE* (mapcar 'car *QJ-NODE-TEMPLATES*))
            sidx (qj:list-pos *QJ-NODE-SYS* (mapcar 'car *QJ-SYS-ALL-LIST*)))
      (qj:fill-list "pop_ntype" (mapcar 'cadr *QJ-NODE-TEMPLATES*) (if idx idx 0))
      (qj:fill-list "pop_sys" (mapcar 'cadr *QJ-SYS-ALL-LIST*) (if sidx sidx 0))
      (set_tile "ed_portal" *QJ-NODE-PORTAL*)
      (set_tile "ed_el1" (qj:fmt *QJ-NODE-EL1* 2))
      (set_tile "ed_el2" (qj:fmt *QJ-NODE-EL2* 2))
      (set_tile "ed_extra" (qj:fmt *QJ-NODE-EXTRA* 2))
      (set_tile "ed_zone" *QJ-NODE-ZONE*)

      (action_tile "pop_ntype"
        "(progn
           (setq _nt (nth (atoi $value) *QJ-NODE-TEMPLATES*))
           (set_tile \"ed_extra\" (qj:fmt (nth 2 _nt) 2)))")
      (action_tile "accept"
        "(progn
           (setq *QJ-NODE-TYPE*   (car (nth (atoi (get_tile \"pop_ntype\")) *QJ-NODE-TEMPLATES*))
                 *QJ-NODE-PORTAL* (qj:trim (get_tile \"ed_portal\"))
                 *QJ-NODE-SYS*    (car (nth (atoi (get_tile \"pop_sys\")) *QJ-SYS-ALL-LIST*))
                 *QJ-NODE-EL1*    (qj:parse-real (get_tile \"ed_el1\") *QJ-NODE-EL1*)
                 *QJ-NODE-EL2*    (qj:parse-real (get_tile \"ed_el2\") *QJ-NODE-EL2*)
                 *QJ-NODE-EXTRA*  (max 0.0 (qj:parse-real (get_tile \"ed_extra\") 0.0))
                 *QJ-NODE-ZONE*   (qj:trim (get_tile \"ed_zone\")))
           (if (= *QJ-NODE-ZONE* \"\") (setq *QJ-NODE-ZONE* \"1F\"))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 电缆敷设参数对话框 (切换系统自动更新电缆前缀 WP/WE/WC/WDC)
(defun qj:dlg-link (from-tag to-tag / dcl-id ok sidx cidx i it)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_link_dlg" dcl-id))
    (progn
      (setq *QJ-CAB-ID* (qj:next-cable-id *QJ-CAB-SYS*))
      (set_tile "txt_endpoints" (strcat "敷设路径:  " from-tag "  --->  " to-tag))
      (set_tile "ed_cid" *QJ-CAB-ID*)
      (setq sidx (qj:list-pos *QJ-CAB-SYS* (mapcar 'car *QJ-SYS-LIST*)))
      (qj:fill-list "pop_sys" (mapcar 'cadr *QJ-SYS-LIST*) (if sidx sidx 0))
      (setq cidx (1- (length *QJ-CABLE-CATALOG*)) i 0)
      (foreach it *QJ-CABLE-CATALOG*
        (if (= (strcase (car it)) (strcase *QJ-CAB-SPEC*)) (setq cidx i))
        (setq i (1+ i))
      )
      (qj:fill-list "pop_spec" (mapcar 'car *QJ-CABLE-CATALOG*) cidx)
      (set_tile "ed_spec" *QJ-CAB-SPEC*)
      (set_tile "ed_n" (itoa *QJ-CAB-N*))
      (set_tile "ed_od" (qj:fmt *QJ-CAB-OD* 1))
      (set_tile "tg_via" (if *QJ-CAB-VIA* "1" "0"))
      (set_tile "tg_trace" (if *QJ-CAB-TRACE* "1" "0"))

      (action_tile "pop_sys"
        "(progn
           (setq _sc (car (nth (atoi $value) *QJ-SYS-LIST*)))
           (set_tile \"ed_cid\" (qj:next-cable-id _sc)))")
      (action_tile "pop_spec"
        "(progn
           (setq _c (nth (atoi $value) *QJ-CABLE-CATALOG*))
           (if (/= (car _c) \"自定义型号规格\")
             (progn
               (set_tile \"ed_spec\" (car _c))
               (set_tile \"ed_od\" (qj:fmt (cadr _c) 1))
               (setq _si (qj:list-pos (caddr _c) (mapcar 'car *QJ-SYS-LIST*)))
               (if _si
                 (progn
                   (set_tile \"pop_sys\" (itoa _si))
                   (set_tile \"ed_cid\" (qj:next-cable-id (caddr _c))))))))")
      (action_tile "ed_spec"
        "(set_tile \"ed_od\" (qj:fmt (qj:lookup-cable-od $value) 1))")
      (action_tile "accept"
        "(progn
           (setq *QJ-CAB-ID*    (qj:trim (get_tile \"ed_cid\"))
                 *QJ-CAB-SYS*   (car (nth (atoi (get_tile \"pop_sys\")) *QJ-SYS-LIST*))
                 *QJ-CAB-SPEC*  (qj:trim (get_tile \"ed_spec\"))
                 *QJ-CAB-N*     (max 1 (qj:parse-int (get_tile \"ed_n\") 1))
                 *QJ-CAB-OD*    (max 2.0 (qj:parse-real (get_tile \"ed_od\") (qj:lookup-cable-od (get_tile \"ed_spec\"))))
                 *QJ-CAB-VIA*   (= (get_tile \"tg_via\") \"1\")
                 *QJ-CAB-TRACE* (= (get_tile \"tg_trace\") \"1\"))
           (if (= *QJ-CAB-ID* \"\") (setq *QJ-CAB-ID* (qj:next-cable-id *QJ-CAB-SYS*)))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 全局设置对话框
(defun qj:dlg-set (/ dcl-id ok rlist ridx)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_set_dlg" dcl-id))
    (progn
      (setq rlist '("0.1" "0.5" "1.0"))
      (setq ridx (qj:list-pos *QJ-ROUND-MODE* rlist))
      (set_tile "ed_scale" (qj:fmt *QJ-SCALE* 0))
      (set_tile "ed_txth" (qj:fmt *QJ-TXT-H* 0))
      (set_tile "ed_laboff" (qj:fmt *QJ-LAB-OFF* 2))
      (set_tile "tg_mask" (if *QJ-LABEL-MASK* "1" "0"))
      (set_tile "ed_snap" (qj:fmt *QJ-SNAP-TOL* 0))
      (set_tile "ed_attach" (qj:fmt *QJ-ATTACH-TOL* 0))
      (set_tile "ed_wpipe" (qj:fmt *QJ-PIPE-WEIGHT* 2))
      (set_tile "tg_strict" (if *QJ-STRICT-SYS* "1" "0"))
      (set_tile "tg_ortho_drop" (if *QJ-ORTHO-DROP* "1" "0"))
      (set_tile "ed_kwave" (qj:fmt *QJ-K-WAVE* 3))
      (qj:fill-list "pop_round" '("保留 0.1 m" "向上进至 0.5 m" "向上进至 1.0 m") (if ridx ridx 1))
      (set_tile "ed_term_head" (qj:fmt *QJ-TERM-HEAD* 2))

      (action_tile "accept"
        "(progn
           (setq _rl '(\"0.1\" \"0.5\" \"1.0\"))
           (setq *QJ-SCALE*       (max 1.0 (qj:parse-real (get_tile \"ed_scale\") 100.0))
                 *QJ-TXT-H*       (max 10.0 (qj:parse-real (get_tile \"ed_txth\") 250.0))
                 *QJ-LAB-OFF*     (max 0.25 (qj:parse-real (get_tile \"ed_laboff\") 0.90))
                 *QJ-LABEL-MASK*  (= (get_tile \"tg_mask\") \"1\")
                 *QJ-SNAP-TOL*    (max 10.0 (qj:parse-real (get_tile \"ed_snap\") 150.0))
                 *QJ-ATTACH-TOL*  (max 0.0 (qj:parse-real (get_tile \"ed_attach\") 3000.0))
                 *QJ-PIPE-WEIGHT* (max 0.5 (qj:parse-real (get_tile \"ed_wpipe\") 1.15))
                 *QJ-STRICT-SYS*  (= (get_tile \"tg_strict\") \"1\")
                 *QJ-ORTHO-DROP*  (= (get_tile \"tg_ortho_drop\") \"1\")
                 *QJ-K-WAVE*      (max 1.0 (qj:parse-real (get_tile \"ed_kwave\") 1.025))
                 *QJ-ROUND-MODE*  (nth (atoi (get_tile \"pop_round\")) _rl)
                 *QJ-TERM-HEAD*   (max 0.0 (qj:parse-real (get_tile \"ed_term_head\") 0.0)))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 表格与导出选择对话框
(defun qj:dlg-table (/ dcl-id ok)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_table_dlg" dcl-id))
    (progn
      (set_tile "rg_tmode" (cond ((= *QJ-TBL-MODE* "SUM") "rb_tb_sum") ((= *QJ-TBL-MODE* "BOM") "rb_tb_bom") (T "rb_tb_det")))
      (set_tile "ed_tblh" (qj:fmt *QJ-TBL-H* 0))
      (set_tile "tg_exp_json" (if *QJ-TBL-EXP* "1" "0"))
      (action_tile "accept"
        "(progn
           (setq *QJ-TBL-MODE* (cond ((= (get_tile \"rg_tmode\") \"rb_tb_sum\") \"SUM\")
                                     ((= (get_tile \"rg_tmode\") \"rb_tb_bom\") \"BOM\")
                                     (T \"DET\"))
                 *QJ-TBL-H*    (max 20.0 (qj:parse-real (get_tile \"ed_tblh\") 300.0))
                 *QJ-TBL-EXP*  (= (get_tile \"tg_exp_json\") \"1\"))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)


;;; ============================================================================
;;; 5. 桥架与电缆沟双线及自动配件引擎 (1D 边线区间裁剪 + 电缆井入井裁口)
;;; ============================================================================

(defun qj:delete-by-kind (kind / ss n i e kv cnt)
  (setq cnt 0)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (= (qj:assoc-get "KIND" kv "") kind)
          (progn (entdel e) (setq cnt (1+ cnt)))
        )
        (setq i (1+ i))
      )
    )
  )
  cnt
)

(defun qj:seg-is-lower (sa sb / ela elb sysa sysb wa wb)
  (setq ela (* 0.5 (+ (nth 10 sa) (nth 11 sa)))
        elb (* 0.5 (+ (nth 10 sb) (nth 11 sb)))
        sysa (nth 9 sa) sysb (nth 9 sb)
        wa (nth 7 sa) wb (nth 7 sb))
  (cond
    ((< (+ ela *QJ-EL-TOL*) elb) T)
    ((> (- ela *QJ-EL-TOL*) elb) nil)
    ((and (= sysa "C") (/= sysb "C")) T)
    ((and (/= sysa "C") (= sysb "C")) nil)
    ((< wa wb) T)
    ((> wa wb) nil)
    (T (< (nth 0 sa) (nth 0 sb)))
  )
)

(defun qj:seg-el-at (seg tv)
  (+ (nth 10 seg) (* tv (- (nth 11 seg) (nth 10 seg))))
)

;; 收集所有电缆井矩形框 (供电缆沟入井墙体自动裁口): 返回 ((ctr hw hd) ...)
(defun qj:collect-well-boxes (/ ss n i e kv ctr ww wl res)
  (setq res nil)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (= (qj:assoc-get "KIND" kv "") "WELL")
          (progn
            (setq ctr (qj:ent-center e)
                  ww  (qj:parse-real (qj:assoc-get "WW" kv "1200") 1200.0)
                  wl  (qj:parse-real (qj:assoc-get "WL" kv "1200") 1200.0))
            (if ctr (setq res (cons (list ctr (* 0.5 ww) (* 0.5 wl)) res)))
          )
        )
        (setq i (1+ i))
      )
    )
  )
  res
)

;; 通用双线廊道重建核心 (target-kind = "TRAY" 或 "TRENCH")
(defun qj:rebuild-corridor-kind (target-kind gfx-kind well-boxes
                                 / ss n i e kv pts pn k p1 p2 d u nl w h sys el1 el2 bmode hdl lay
                                   segs sidx tidx total-len acc-len e1 e2
                                   l-trim-s l-trim-e r-trim-s r-trim-e l-gaps r-gaps cap-s cap-e
                                   sa sb j cross-v dot-v half-ang hw miter-d corner-l corner-r
                                   int-r t1 t2 ela elb sin-a half-span gap-pad
                                   proj dist-p tv-p side-sgn end-pt o-pt trim-d
                                   l-vis r-vis g1 g2 sp1 sp2 gfx-kv oa1 oa2 ob1 ob2 s1 s2 wb wctr whw whd wrad
                                   ep-pair t-case sp)
  (qj:delete-by-kind gfx-kind)
  (setq segs nil sidx 0 tidx 0)
  (setq ss (qj:ssget-curtab (list '(0 . "LWPOLYLINE,LINE") (list -3 (list *QJ-APP*)))))
  (if (not ss)
    0
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (= (qj:assoc-get "KIND" kv "") target-kind)
          (progn
            (setq pts (qj:get-ent-pts e) pn (length pts))
            (if (>= pn 2)
              (progn
                (setq w     (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
                      h     (qj:parse-real (qj:assoc-get "H" kv "150") 150.0)
                      sys   (strcase (qj:assoc-get "SYS" kv (if (= target-kind "TRENCH") "ALL" "P")))
                      el1   (qj:parse-real (qj:assoc-get "EL1" kv (if (= target-kind "TRENCH") "-0.80" "3.60")) 3.60)
                      el2   (qj:parse-real (qj:assoc-get "EL2" kv (qj:fmt el1 2)) el1)
                      bmode (strcase (qj:assoc-get "BEND" kv "M"))
                      hdl   (qj:ent-handle e)
                      lay   (if (= target-kind "TRENCH") "QJ_TRENCH" (qj:sys-tray-layer sys))
                      total-len (max 1e-6 (qj:poly-total-len pts))
                      acc-len 0.0 k 0)
                (while (< k (1- pn))
                  (setq p1 (nth k pts) p2 (nth (1+ k) pts) d (qj:dist2d p1 p2))
                  (if (> d 1.0)
                    (progn
                      (setq u  (qj:vnorm (qj:vsub p2 p1))
                            nl (qj:vleft u)
                            e1 (+ el1 (* (/ acc-len total-len) (- el2 el1)))
                            e2 (+ el1 (* (/ (+ acc-len d) total-len) (- el2 el1))))
                      (setq segs (cons (list sidx tidx p1 p2 d u nl w h sys e1 e2 bmode hdl lay) segs))
                      (setq sidx (1+ sidx) acc-len (+ acc-len d))
                    )
                  )
                  (setq k (1+ k))
                )
                (setq tidx (1+ tidx))
              )
            )
          )
        )
        (setq i (1+ i))
      )
      (setq segs (reverse segs))

      (setq l-trim-s nil l-trim-e nil r-trim-s nil r-trim-e nil
            l-gaps nil r-gaps nil cap-s nil cap-e nil)
      (foreach sa segs
        (setq i (nth 0 sa) d (nth 4 sa))
        (setq l-trim-s (cons (cons i 0.0) l-trim-s)
              l-trim-e (cons (cons i d)   l-trim-e)
              r-trim-s (cons (cons i 0.0) r-trim-s)
              r-trim-e (cons (cons i d)   r-trim-e)
              l-gaps   (cons (cons i nil) l-gaps)
              r-gaps   (cons (cons i nil) r-gaps)
              cap-s    (cons (cons i T)   cap-s)
              cap-e    (cons (cons i T)   cap-e))
      )

      ;; 若为电缆沟，检测接入电缆井的端头并按井壁外沿裁切双线
      (if (and (= target-kind "TRENCH") well-boxes)
        (foreach sa segs
          (setq i (nth 0 sa))
          (foreach wb well-boxes
            (setq wctr (nth 0 wb) whw (nth 1 wb) whd (nth 2 wb)
                  wrad (+ (max whw whd) *QJ-SNAP-TOL*))
            (if (<= (qj:pt-box-dist (nth 2 sa) wctr whw whd) *QJ-SNAP-TOL*)
              (progn
                (setq cap-s (qj:assoc-set i nil cap-s))
                (setq proj (qj:pt-seg-proj wctr (nth 2 sa) (nth 3 sa)))
                (if (< (qj:dist2d (nth 2 sa) wctr) (max whw whd))
                  (progn
                    (setq trim-d (max 0.0 (- (max whw whd) (qj:dist2d (nth 2 sa) wctr))))
                    (setq l-trim-s (qj:assoc-set i (max trim-d (qj:assoc-get i l-trim-s 0.0)) l-trim-s)
                          r-trim-s (qj:assoc-set i (max trim-d (qj:assoc-get i r-trim-s 0.0)) r-trim-s))
                  )
                )
              )
            )
            (if (<= (qj:pt-box-dist (nth 3 sa) wctr whw whd) *QJ-SNAP-TOL*)
              (progn
                (setq cap-e (qj:assoc-set i nil cap-e))
                (if (< (qj:dist2d (nth 3 sa) wctr) (max whw whd))
                  (progn
                    (setq trim-d (max 0.0 (- (max whw whd) (qj:dist2d (nth 3 sa) wctr))))
                    (setq l-trim-e (qj:assoc-set i (min (- (nth 4 sa) trim-d) (qj:assoc-get i l-trim-e (nth 4 sa))) l-trim-e)
                          r-trim-e (qj:assoc-set i (min (- (nth 4 sa) trim-d) (qj:assoc-get i r-trim-e (nth 4 sa))) r-trim-e))
                  )
                )
              )
            )
          )
        )
      )

      ;; 同条多段线转角弯通
      (setq n (length segs) i 0)
      (while (< i (1- n))
        (setq sa (nth i segs) sb (nth (1+ i) segs))
        (if (and (= (nth 1 sa) (nth 1 sb))
                 (< (qj:dist2d (nth 3 sa) (nth 2 sb)) 2.0))
          (progn
            (setq cap-e (qj:assoc-set (nth 0 sa) nil cap-e)
                  cap-s (qj:assoc-set (nth 0 sb) nil cap-s))
            (setq hw (* 0.5 (nth 7 sa))
                  cross-v (qj:vcross (nth 5 sa) (nth 5 sb))
                  dot-v   (qj:vdot   (nth 5 sa) (nth 5 sb)))
            (if (> (abs cross-v) 0.05)
              (progn
                (setq half-ang (* 0.5 (atan (abs cross-v) (max -0.999 (min 0.999 dot-v))))
                      miter-d  (* hw (/ (sin half-ang) (max 0.15 (cos half-ang)))))
                (setq miter-d (min miter-d (* 0.42 (min (nth 4 sa) (nth 4 sb)))))
                (setq gfx-kv (list (cons "KIND" gfx-kind) (cons "PARENT" (nth 13 sa))))
                (if (> cross-v 0.0)
                  (progn
                    (setq l-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) miter-d) l-trim-e)
                          l-trim-s (qj:assoc-set (nth 0 sb) miter-d l-trim-s))
                    (if (and (= target-kind "TRAY") (= (nth 12 sa) "A"))
                      (progn
                        (setq trim-d (min (* 1.2 miter-d) (* 0.42 (min (nth 4 sa) (nth 4 sb)))))
                        (setq r-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) trim-d) r-trim-e)
                              r-trim-s (qj:assoc-set (nth 0 sb) trim-d r-trim-s))
                        (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) trim-d))) (qj:vscale (nth 6 sa) (- hw)))
                              oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) trim-d)) (qj:vscale (nth 6 sb) (- hw))))
                        (qj:draw-arc-seg oa1 oa2 (qj:tan (* 0.5 half-ang)) (nth 14 sa) nil gfx-kv)
                      )
                      (progn
                        (setq trim-d (if (= target-kind "TRENCH") 0.0 (min (* 0.35 (nth 7 sa)) (* 0.35 (min (nth 4 sa) (nth 4 sb))))))
                        (setq r-trim-e (qj:assoc-set (nth 0 sa) (+ (nth 4 sa) (- miter-d trim-d)) r-trim-e)
                              r-trim-s (qj:assoc-set (nth 0 sb) (- trim-d miter-d) r-trim-s))
                        (if (> trim-d 1.0)
                          (progn
                            (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (qj:assoc-get (nth 0 sa) r-trim-e (nth 4 sa)))) (qj:vscale (nth 6 sa) (- hw)))
                                  oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) (qj:assoc-get (nth 0 sb) r-trim-s 0.0))) (qj:vscale (nth 6 sb) (- hw))))
                            (qj:draw-line oa1 oa2 (nth 14 sa) nil gfx-kv)
                          )
                        )
                      )
                    )
                    (if (= target-kind "TRAY")
                      (progn
                        (setq corner-l (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d))) (qj:vscale (nth 6 sa) hw))
                              corner-r (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d))) (qj:vscale (nth 6 sa) (- hw))))
                        (qj:draw-line corner-l corner-r "QJ_TRAY_FIT" nil gfx-kv)
                      )
                    )
                  )
                  (progn
                    (setq r-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) miter-d) r-trim-e)
                          r-trim-s (qj:assoc-set (nth 0 sb) miter-d r-trim-s))
                    (if (and (= target-kind "TRAY") (= (nth 12 sa) "A"))
                      (progn
                        (setq trim-d (min (* 1.2 miter-d) (* 0.42 (min (nth 4 sa) (nth 4 sb)))))
                        (setq l-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) trim-d) l-trim-e)
                              l-trim-s (qj:assoc-set (nth 0 sb) trim-d l-trim-s))
                        (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) trim-d))) (qj:vscale (nth 6 sa) hw))
                              oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) trim-d)) (qj:vscale (nth 6 sb) hw)))
                        (qj:draw-arc-seg oa1 oa2 (- (qj:tan (* 0.5 half-ang))) (nth 14 sa) nil gfx-kv)
                      )
                      (progn
                        (setq trim-d (if (= target-kind "TRENCH") 0.0 (min (* 0.35 (nth 7 sa)) (* 0.35 (min (nth 4 sa) (nth 4 sb))))))
                        (setq l-trim-e (qj:assoc-set (nth 0 sa) (+ (nth 4 sa) (- miter-d trim-d)) l-trim-e)
                              l-trim-s (qj:assoc-set (nth 0 sb) (- trim-d miter-d) l-trim-s))
                        (if (> trim-d 1.0)
                          (progn
                            (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (qj:assoc-get (nth 0 sa) l-trim-e (nth 4 sa)))) (qj:vscale (nth 6 sa) hw))
                                  oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) (qj:assoc-get (nth 0 sb) l-trim-s 0.0))) (qj:vscale (nth 6 sb) hw)))
                            (qj:draw-line oa1 oa2 (nth 14 sa) nil gfx-kv)
                          )
                        )
                      )
                    )
                    (if (= target-kind "TRAY")
                      (progn
                        (setq corner-l (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d))) (qj:vscale (nth 6 sa) hw))
                              corner-r (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d))) (qj:vscale (nth 6 sa) (- hw))))
                        (qj:draw-line corner-l corner-r "QJ_TRAY_FIT" nil gfx-kv)
                      )
                    )
                  )
                )
              )
            )
          )
        )
        (setq i (1+ i))
      )

      ;; 跨段衔接: 变径 / 三通 / 四通 / 立交避让
      (setq i 0)
      (while (< i n)
        (setq sa (nth i segs) j (1+ i))
        (while (< j n)
          (setq sb (nth j segs))
          (if (not (and (= (nth 1 sa) (nth 1 sb)) (<= (abs (- i j)) 1)))
            (progn
              (setq gfx-kv (list (cons "KIND" gfx-kind) (cons "PARENT" (nth 13 sa))))
              (foreach ep-pair (list (list (nth 2 sa) T (nth 2 sb) T (nth 10 sa) (nth 10 sb))
                                     (list (nth 2 sa) T (nth 3 sb) nil (nth 10 sa) (nth 11 sb))
                                     (list (nth 3 sa) nil (nth 2 sb) T (nth 11 sa) (nth 10 sb))
                                     (list (nth 3 sa) nil (nth 3 sb) nil (nth 11 sa) (nth 11 sb)))
                (if (< (qj:dist2d (nth 0 ep-pair) (nth 2 ep-pair)) *QJ-SNAP-TOL*)
                  (progn
                    (if (nth 1 ep-pair) (setq cap-s (qj:assoc-set (nth 0 sa) nil cap-s))
                                        (setq cap-e (qj:assoc-set (nth 0 sa) nil cap-e)))
                    (if (nth 3 ep-pair) (setq cap-s (qj:assoc-set (nth 0 sb) nil cap-s))
                                        (setq cap-e (qj:assoc-set (nth 0 sb) nil cap-e)))
                    (if (and (or (= target-kind "TRENCH") (= (nth 9 sa) (nth 9 sb)))
                             (<= (abs (- (nth 4 ep-pair) (nth 5 ep-pair))) *QJ-EL-TOL*)
                             (> (abs (- (nth 7 sa) (nth 7 sb))) 5.0))
                      (progn
                        (if (nth 1 ep-pair)
                          (setq oa1 (qj:vadd (nth 2 sa) (qj:vscale (nth 6 sa) (* 0.5 (nth 7 sa))))
                                oa2 (qj:vadd (nth 2 sa) (qj:vscale (nth 6 sa) (* -0.5 (nth 7 sa)))))
                          (setq oa1 (qj:vadd (nth 3 sa) (qj:vscale (nth 6 sa) (* 0.5 (nth 7 sa))))
                                oa2 (qj:vadd (nth 3 sa) (qj:vscale (nth 6 sa) (* -0.5 (nth 7 sa)))))
                        )
                        (if (nth 3 ep-pair)
                          (setq ob1 (qj:vadd (nth 2 sb) (qj:vscale (nth 6 sb) (* 0.5 (nth 7 sb))))
                                ob2 (qj:vadd (nth 2 sb) (qj:vscale (nth 6 sb) (* -0.5 (nth 7 sb)))))
                          (setq ob1 (qj:vadd (nth 3 sb) (qj:vscale (nth 6 sb) (* 0.5 (nth 7 sb))))
                                ob2 (qj:vadd (nth 3 sb) (qj:vscale (nth 6 sb) (* -0.5 (nth 7 sb)))))
                        )
                        (if (< (qj:dist2d oa1 ob1) (qj:dist2d oa1 ob2))
                          (progn (qj:draw-line oa1 ob1 (if (= target-kind "TRENCH") "QJ_TRENCH" "QJ_TRAY_FIT") nil gfx-kv)
                                 (qj:draw-line oa2 ob2 (if (= target-kind "TRENCH") "QJ_TRENCH" "QJ_TRAY_FIT") nil gfx-kv))
                          (progn (qj:draw-line oa1 ob2 (if (= target-kind "TRENCH") "QJ_TRENCH" "QJ_TRAY_FIT") nil gfx-kv)
                                 (qj:draw-line oa2 ob1 (if (= target-kind "TRENCH") "QJ_TRENCH" "QJ_TRAY_FIT") nil gfx-kv))
                        )
                      )
                    )
                    (if (and (= target-kind "TRAY") (= (nth 9 sa) (nth 9 sb))
                             (> (abs (- (nth 4 ep-pair) (nth 5 ep-pair))) *QJ-EL-TOL*))
                      (qj:draw-circle (nth 0 ep-pair) (* 0.28 (min (nth 7 sa) (nth 7 sb))) "QJ_TRAY_FIT" nil gfx-kv)
                    )
                  )
                )
              )

              ;; T 形三通
              (foreach t-case (list (list sa sb (nth 2 sb) T (nth 3 sb))
                                    (list sa sb (nth 3 sb) nil (nth 2 sb))
                                    (list sb sa (nth 2 sa) T (nth 3 sa))
                                    (list sb sa (nth 3 sa) nil (nth 2 sa)))
                (setq s1 (nth 0 t-case) s2 (nth 1 t-case) end-pt (nth 2 t-case) o-pt (nth 4 t-case))
                (setq proj (qj:pt-seg-proj end-pt (nth 2 s1) (nth 3 s1))
                      dist-p (nth 0 proj) tv-p (nth 1 proj))
                (if (and (> tv-p 0.01) (< tv-p 0.99)
                         (<= dist-p (+ (* 0.5 (nth 7 s1)) *QJ-SNAP-TOL*))
                         (or (= target-kind "TRENCH") (= (nth 9 s1) (nth 9 s2))))
                  (progn
                    (setq ela (qj:seg-el-at s1 tv-p)
                          elb (if (nth 3 t-case) (nth 10 s2) (nth 11 s2)))
                    (if (<= (abs (- ela elb)) (if (= target-kind "TRENCH") 0.30 *QJ-EL-TOL*))
                      (progn
                        (setq sin-a (max 0.35 (abs (qj:vcross (nth 5 s1) (nth 5 s2))))
                              half-span (* 0.5 (/ (nth 7 s2) sin-a))
                              side-sgn (qj:vdot (qj:vsub o-pt (nth 2 proj)) (nth 6 s1))
                              g1 (- (* tv-p (nth 4 s1)) half-span)
                              g2 (+ (* tv-p (nth 4 s1)) half-span))
                        (if (>= side-sgn 0.0)
                          (setq l-gaps (qj:assoc-set (nth 0 s1) (cons (cons g1 g2) (qj:assoc-get (nth 0 s1) l-gaps nil)) l-gaps))
                          (setq r-gaps (qj:assoc-set (nth 0 s1) (cons (cons g1 g2) (qj:assoc-get (nth 0 s1) r-gaps nil)) r-gaps))
                        )
                        (setq trim-d (max 0.0 (- (/ (* 0.5 (nth 7 s1)) sin-a) dist-p)))
                        (if (nth 3 t-case)
                          (progn
                            (setq cap-s (qj:assoc-set (nth 0 s2) nil cap-s))
                            (if (> trim-d (qj:assoc-get (nth 0 s2) l-trim-s 0.0))
                              (setq l-trim-s (qj:assoc-set (nth 0 s2) trim-d l-trim-s)
                                    r-trim-s (qj:assoc-set (nth 0 s2) trim-d r-trim-s))
                            )
                          )
                          (progn
                            (setq cap-e (qj:assoc-set (nth 0 s2) nil cap-e))
                            (if (< (- (nth 4 s2) trim-d) (qj:assoc-get (nth 0 s2) l-trim-e (nth 4 s2)))
                              (setq l-trim-e (qj:assoc-set (nth 0 s2) (- (nth 4 s2) trim-d) l-trim-e)
                                    r-trim-e (qj:assoc-set (nth 0 s2) (- (nth 4 s2) trim-d) r-trim-e))
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )

              ;; X 形四通 / 立交避让
              (setq int-r (qj:seg-seg-int (nth 2 sa) (nth 3 sa) (nth 2 sb) (nth 3 sb) -0.005))
              (if int-r
                (progn
                  (setq t1 (nth 0 int-r) t2 (nth 1 int-r)
                        ela (qj:seg-el-at sa t1) elb (qj:seg-el-at sb t2)
                        sin-a (max 0.35 (abs (qj:vcross (nth 5 sa) (nth 5 sb)))))
                  (if (and (or (= target-kind "TRENCH") (= (nth 9 sa) (nth 9 sb)))
                           (<= (abs (- ela elb)) (if (= target-kind "TRENCH") 0.30 *QJ-EL-TOL*)))
                    (progn
                      (setq half-span (* 0.5 (/ (nth 7 sb) sin-a))
                            g1 (- (* t1 (nth 4 sa)) half-span) g2 (+ (* t1 (nth 4 sa)) half-span))
                      (setq l-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) l-gaps nil)) l-gaps)
                            r-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) r-gaps nil)) r-gaps))
                      (setq half-span (* 0.5 (/ (nth 7 sa) sin-a))
                            g1 (- (* t2 (nth 4 sb)) half-span) g2 (+ (* t2 (nth 4 sb)) half-span))
                      (setq l-gaps (qj:assoc-set (nth 0 sb) (cons (cons g1 g2) (qj:assoc-get (nth 0 sb) l-gaps nil)) l-gaps)
                            r-gaps (qj:assoc-set (nth 0 sb) (cons (cons g1 g2) (qj:assoc-get (nth 0 sb) r-gaps nil)) r-gaps))
                    )
                    (progn
                      (setq gap-pad 40.0)
                      (if (qj:seg-is-lower sa sb)
                        (progn
                          (setq half-span (+ (* 0.5 (/ (nth 7 sb) sin-a)) gap-pad)
                                g1 (- (* t1 (nth 4 sa)) half-span) g2 (+ (* t1 (nth 4 sa)) half-span))
                          (setq l-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) l-gaps nil)) l-gaps)
                                r-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) r-gaps nil)) r-gaps))
                        )
                        (progn
                          (setq half-span (+ (* 0.5 (/ (nth 7 sa) sin-a)) gap-pad)
                                g1 (- (* t2 (nth 4 sb)) half-span) g2 (+ (* t2 (nth 4 sb)) half-span))
                          (setq l-gaps (qj:assoc-set (nth 0 sb) (cons (cons g1 g2) (qj:assoc-get (nth 0 sb) l-gaps nil)) l-gaps)
                                r-gaps (qj:assoc-set (nth 0 sb) (cons (cons g1 g2) (qj:assoc-get (nth 0 sb) r-gaps nil)) r-gaps))
                        )
                      )
                    )
                  )
                )
              )
            )
          )
          (setq j (1+ j))
        )
        (setq i (1+ i))
      )

      ;; 输出裁剪后的双线轮廓与封口端盖
      (foreach sa segs
        (setq i (nth 0 sa) p1 (nth 2 sa) u (nth 5 sa) nl (nth 6 sa)
              hw (* 0.5 (nth 7 sa)) lay (nth 14 sa)
              gfx-kv (list (cons "KIND" gfx-kind) (cons "PARENT" (nth 13 sa))))
        (setq l-vis (qj:subtract-intervals (qj:assoc-get i l-trim-s 0.0) (qj:assoc-get i l-trim-e (nth 4 sa)) (qj:assoc-get i l-gaps nil))
              r-vis (qj:subtract-intervals (qj:assoc-get i r-trim-s 0.0) (qj:assoc-get i r-trim-e (nth 4 sa)) (qj:assoc-get i r-gaps nil)))
        (foreach sp l-vis
          (setq sp1 (qj:vadd (qj:vadd p1 (qj:vscale u (car sp))) (qj:vscale nl hw))
                sp2 (qj:vadd (qj:vadd p1 (qj:vscale u (cdr sp))) (qj:vscale nl hw)))
          (qj:draw-line sp1 sp2 lay nil gfx-kv)
        )
        (foreach sp r-vis
          (setq sp1 (qj:vadd (qj:vadd p1 (qj:vscale u (car sp))) (qj:vscale nl (- hw)))
                sp2 (qj:vadd (qj:vadd p1 (qj:vscale u (cdr sp))) (qj:vscale nl (- hw))))
          (qj:draw-line sp1 sp2 lay nil gfx-kv)
        )
        (if (qj:assoc-get i cap-s nil)
          (qj:draw-line (qj:vadd p1 (qj:vscale nl hw)) (qj:vadd p1 (qj:vscale nl (- hw))) lay nil gfx-kv)
        )
        (if (qj:assoc-get i cap-e nil)
          (qj:draw-line (qj:vadd (nth 3 sa) (qj:vscale nl hw)) (qj:vadd (nth 3 sa) (qj:vscale nl (- hw))) lay nil gfx-kv)
        )
      )
      (length segs)
    )
  )
)

(defun qj:rebuild-all-corridor-gfx (/ wboxes c1 c2)
  (setq wboxes (qj:collect-well-boxes)
        c1 (qj:rebuild-corridor-kind "TRAY"   "TRAY_GFX"   nil)
        c2 (qj:rebuild-corridor-kind "TRENCH" "TRENCH_GFX" wboxes))
  (+ c1 c2)
)

(defun qj:rebuild-all-tray-gfx () (qj:rebuild-all-corridor-gfx))

;; 侧旁防遮挡路由标注 (严格沿正向可读法线偏移至桥架/沟/埋管外侧，底中对齐 71=8，绝不盖线!)
(defun qj:make-route-label (ent / kv kind pts n i best-i best-d d p1 p2 mid ang n-up off-d lpt
                                  txt sys tt w h el1 el2 mat dn cnt lay th)
  (setq kv (qj:read-kv ent) kind (qj:assoc-get "KIND" kv ""))
  (setq pts (qj:get-ent-pts ent) n (length pts))
  (if (>= n 2)
    (progn
      (setq best-i 0 best-d -1.0 i 0)
      (while (< i (1- n))
        (setq d (qj:dist2d (nth i pts) (nth (1+ i) pts)))
        (if (> d best-d) (setq best-d d best-i i))
        (setq i (1+ i))
      )
      (setq p1   (nth best-i pts)
            p2   (nth (1+ best-i) pts)
            mid  (list (* 0.5 (+ (car p1) (car p2))) (* 0.5 (+ (cadr p1) (cadr p2))))
            ang  (angle p1 p2)
            n-up (qj:upright-normal ang))
      (cond
        ((= kind "TRAY")
         (setq sys (qj:assoc-get "SYS" kv "P")
               tt  (qj:assoc-get "TTYPE" kv "CT")
               w   (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
               h   (qj:assoc-get "H" kv "150")
               el1 (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
               el2 (qj:parse-real (qj:assoc-get "EL2" kv "3.60") el1)
               th  *QJ-TXT-H*
               off-d (+ (* 0.5 w) (* *QJ-LAB-OFF* th))
               lpt (qj:vadd mid (qj:vscale n-up off-d))
               txt (strcat sys "-" tt "-" (qj:fmt w 0) "x" h " EL" (qj:fmt-el el1)
                           (if (> (abs (- el1 el2)) 0.01) (strcat "->" (qj:fmt-el el2)) "")))
         (qj:draw-mtext lpt txt th ang "QJ_ANNO" (qj:sys-color sys) 8
                        (list (cons "KIND" "LABEL") (cons "PARENT" (qj:ent-handle ent)))))
        ((= kind "TRENCH")
         (setq w   (qj:parse-real (qj:assoc-get "W" kv "600") 600.0)
               h   (qj:assoc-get "H" kv "800")
               el1 (qj:parse-real (qj:assoc-get "EL1" kv "-0.80") -0.80)
               th  *QJ-TXT-H*
               off-d (+ (* 0.5 w) (* *QJ-LAB-OFF* th))
               lpt (qj:vadd mid (qj:vscale n-up off-d))
               txt (strcat "电缆沟 " (qj:fmt w 0) "x" h " EL" (qj:fmt-el el1)))
         (qj:draw-mtext lpt txt th ang "QJ_ANNO" 32 8
                        (list (cons "KIND" "LABEL") (cons "PARENT" (qj:ent-handle ent)))))
        ((= kind "PIPE")
         (setq mat (qj:assoc-get "MAT" kv "SC")
               dn  (qj:assoc-get "DN" kv "50")
               cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
               lay (qj:assoc-get "LAY" kv "FC")
               th  (* 0.85 *QJ-TXT-H*)
               off-d (+ (* 0.25 *QJ-SCALE*) (* *QJ-LAB-OFF* th))
               lpt (qj:vadd mid (qj:vscale n-up off-d))
               txt (strcat (if (> cnt 1) (strcat (itoa cnt) "x") "") mat dn "-" lay))
         (qj:draw-mtext lpt txt th ang "QJ_ANNO" nil 8
                        (list (cons "KIND" "LABEL") (cons "PARENT" (qj:ent-handle ent)))))
      )
    )
  )
)


;;; ============================================================================
;;; 6. 埋管圆角折线生成工具
;;; ============================================================================

(defun qj:fillet-poly-verts (pts rad / n i p0 p1 p2 d1 d2 u1 u2 cross-v dot-v theta half-t tan-h tdist b out)
  (setq n (length pts))
  (if (or (< n 3) (<= rad 1.0))
    (mapcar (function (lambda (p) (cons (qj:pt2d p) 0.0))) pts)
    (progn
      (setq out (list (cons (qj:pt2d (nth 0 pts)) 0.0)) i 1)
      (while (< i (1- n))
        (setq p0 (nth (1- i) pts) p1 (nth i pts) p2 (nth (1+ i) pts)
              d1 (qj:dist2d p0 p1) d2 (qj:dist2d p1 p2))
        (if (and (> d1 10.0) (> d2 10.0))
          (progn
            (setq u1 (qj:vnorm (qj:vsub p1 p0))
                  u2 (qj:vnorm (qj:vsub p2 p1))
                  cross-v (qj:vcross u1 u2)
                  dot-v   (qj:vdot   u1 u2))
            (if (> (abs cross-v) 0.05)
              (progn
                (setq theta  (atan (abs cross-v) (max -0.999 (min 0.999 dot-v)))
                      half-t (* 0.5 theta)
                      tan-h  (/ (sin half-t) (max 0.05 (cos half-t)))
                      tdist  (min (* rad tan-h) (* 0.42 (min d1 d2)))
                      b      (* (if (> cross-v 0.0) 1.0 -1.0)
                                (/ (sin (* 0.25 theta)) (cos (* 0.25 theta)))))
                (setq out (append out (list
                  (cons (qj:vsub p1 (qj:vscale u1 tdist)) b)
                  (cons (qj:vadd p1 (qj:vscale u2 tdist)) 0.0)
                )))
              )
              (setq out (append out (list (cons (qj:pt2d p1) 0.0))))
            )
          )
          (setq out (append out (list (cons (qj:pt2d p1) 0.0))))
        )
        (setq i (1+ i))
      )
      (append out (list (cons (qj:pt2d (nth (1- n) pts)) 0.0)))
    )
  )
)


;;; ============================================================================
;;; 7. 12 类电气设备、独立电缆井与竖井节点绘制 (全侧旁外移防遮挡标注)
;;; ============================================================================

(defun qj:draw-eq-entity (pt eqtype tag name el entry res zone
                          / tpl w d hw hd col kv ent gkv cx cy r lpt)
  (setq tpl (assoc eqtype *QJ-EQ-TEMPLATES*)
        w   (if tpl (nth 8 tpl) 500.0)
        d   (if tpl (nth 9 tpl) 400.0)
        col (if tpl (nth 10 tpl) 2)
        hw  (* 0.5 w) hd (* 0.5 d)
        cx  (car pt) cy (cadr pt))
  (setq kv (list (cons "KIND" "EQ")
                 (cons "TAG" tag)
                 (cons "NAME" name)
                 (cons "EQTYPE" eqtype)
                 (cons "EL" (qj:fmt el 2))
                 (cons "ENTRY" entry)
                 (cons "RESERVE" (qj:fmt res 2))
                 (cons "W" (qj:fmt w 0))
                 (cons "D" (qj:fmt d 0))
                 (cons "ZONE" zone)))
  (if (= eqtype "M")
    (progn
      (setq ent (qj:draw-circle pt hw "QJ_EQ" col kv))
      (setq gkv (list (cons "KIND" "EQ_GFX") (cons "PARENT" (qj:ent-handle ent))))
      (qj:draw-mtext pt "M" (* 0.9 *QJ-TXT-H*) 0.0 "QJ_EQ" col 5 gkv)
    )
    (progn
      (setq ent (qj:draw-lwpoly
                  (list (list (- cx hw) (- cy hd)) (list (+ cx hw) (- cy hd))
                        (list (+ cx hw) (+ cy hd)) (list (- cx hw) (+ cy hd)))
                  T (* 0.04 *QJ-SCALE*) "QJ_EQ" col kv))
      (setq gkv (list (cons "KIND" "EQ_GFX") (cons "PARENT" (qj:ent-handle ent))))
      ;; 按设备类型绘制一眼可辨识的内部标准图例符号
      (cond
        ((= eqtype "AH")
         (qj:draw-lwpoly
           (list (list (- cx (* 0.82 hw)) (- cy (* 0.82 hd))) (list (+ cx (* 0.82 hw)) (- cy (* 0.82 hd)))
                 (list (+ cx (* 0.82 hw)) (+ cy (* 0.82 hd))) (list (- cx (* 0.82 hw)) (+ cy (* 0.82 hd))))
           T 0.0 "QJ_EQ" col gkv)
         (qj:draw-line (list (- cx hw) (- cy hd)) (list (+ cx hw) (+ cy hd)) "QJ_EQ" col gkv))
        ((= eqtype "AA")
         (qj:draw-line (list (- cx hw) (- cy hd)) (list (+ cx hw) (+ cy hd)) "QJ_EQ" col gkv)
         (qj:draw-line (list (- cx hw) cy) (list (+ cx hw) cy) "QJ_EQ" 8 gkv))
        ((= eqtype "AP")
         (qj:draw-line (list (- cx hw) (- cy hd)) (list (+ cx hw) (+ cy hd)) "QJ_EQ" col gkv))
        ((= eqtype "AL")
         (qj:draw-line (list (- cx hw) (- cy hd)) (list (+ cx hw) (+ cy hd)) "QJ_EQ" col gkv)
         (qj:draw-line (list cx (- cy hd)) (list (+ cx hw) cy) "QJ_EQ" col gkv))
        ((= eqtype "APE")
         (qj:draw-line (list (- cx hw) (- cy hd)) (list (+ cx hw) (+ cy hd)) "QJ_EQ" col gkv)
         (qj:draw-line (list (- cx hw) (+ cy hd)) (list (+ cx hw) (- cy hd)) "QJ_EQ" col gkv))
        ((= eqtype "INV")
         (qj:draw-line (list (- cx hw) (- cy hd)) (list (+ cx hw) (+ cy hd)) "QJ_EQ" col gkv)
         (qj:draw-mtext (list (- cx (* 0.42 hw)) (+ cy (* 0.32 hd))) "=" (* 0.65 *QJ-TXT-H*) 0.0 "QJ_EQ" col 5 gkv)
         (qj:draw-mtext (list (+ cx (* 0.42 hw)) (- cy (* 0.32 hd))) "~" (* 0.65 *QJ-TXT-H*) 0.0 "QJ_EQ" col 5 gkv))
        ((= eqtype "BWG")
         (qj:draw-lwpoly
           (list (list cx (+ cy (* 0.7 hd))) (list (+ cx (* 0.7 hw)) cy)
                 (list cx (- cy (* 0.7 hd))) (list (- cx (* 0.7 hw)) cy))
           T 0.0 "QJ_EQ" col gkv))
        ((= eqtype "HLX")
         (qj:draw-line (list (- cx hw) cy) (list (+ cx hw) cy) "QJ_EQ" col gkv)
         (qj:draw-mtext (list cx (+ cy (* 0.45 hd))) "DC" (* 0.55 *QJ-TXT-H*) 0.0 "QJ_EQ" col 5 gkv))
        ((= eqtype "XB")
         (setq r (* 0.55 hd))
         (qj:draw-circle (list (- cx (* 0.35 r)) cy) r "QJ_EQ" col gkv)
         (qj:draw-circle (list (+ cx (* 0.35 r)) cy) r "QJ_EQ" col gkv))
        ((= eqtype "KX")
         (qj:draw-line (list (- cx (* 0.6 hw)) cy) (list (+ cx (* 0.6 hw)) cy) "QJ_EQ" col gkv)
         (qj:draw-line (list cx (- cy (* 0.6 hd))) (list cx (+ cy (* 0.6 hd))) "QJ_EQ" col gkv))
      )
    )
  )
  ;; 设备编号外移至设备外框上方净距处 (底中对齐 71=8，绝不压盖设备符号!)
  (setq lpt (list cx (+ cy hd (* *QJ-LAB-OFF* *QJ-TXT-H*))))
  (qj:draw-mtext lpt tag *QJ-TXT-H* 0.0 "QJ_ANNO" col 8
                 (list (cons "KIND" "EQ_LABEL") (cons "PARENT" (qj:ent-handle ent))))
  ent
)

;; 绘制独立电缆井 / 手孔井 (按真实 W x L 外框绘制 + 内壁线 + 对角标 + 外侧防遮挡标注)
(defun qj:draw-well-entity (pt wid sys ww wl wh el extra zone / hw hl ihw ihl cx cy kv ent gkv lpt lbl)
  (setq cx (car pt) cy (cadr pt)
        hw (* 0.5 ww) hl (* 0.5 wl)
        ihw (max 60.0 (- hw (min 120.0 (* 0.14 ww))))
        ihl (max 60.0 (- hl (min 120.0 (* 0.14 wl)))))
  (setq kv (list (cons "KIND" "WELL")
                 (cons "ID" wid)
                 (cons "SYS" sys)
                 (cons "WW" (qj:fmt ww 0))
                 (cons "WL" (qj:fmt wl 0))
                 (cons "WH" (qj:fmt wh 0))
                 (cons "EL" (qj:fmt el 2))
                 (cons "EXTRA" (qj:fmt extra 2))
                 (cons "ZONE" zone)))
  (setq ent (qj:draw-lwpoly
              (list (list (- cx hw) (- cy hl)) (list (+ cx hw) (- cy hl))
                    (list (+ cx hw) (+ cy hl)) (list (- cx hw) (+ cy hl)))
              T (* 0.04 *QJ-SCALE*) "QJ_WELL" 30 kv))
  (setq gkv (list (cons "KIND" "WELL_GFX") (cons "PARENT" (qj:ent-handle ent))))
  (qj:draw-lwpoly
    (list (list (- cx ihw) (- cy ihl)) (list (+ cx ihw) (- cy ihl))
          (list (+ cx ihw) (+ cy ihl)) (list (- cx ihw) (+ cy ihl)))
    T 0.0 "QJ_WELL" 8 gkv)
  (qj:draw-line (list (- cx ihw) (- cy ihl)) (list (+ cx ihw) (+ cy ihl)) "QJ_WELL" 8 gkv)
  (qj:draw-line (list (- cx ihw) (+ cy ihl)) (list (+ cx ihw) (- cy ihl)) "QJ_WELL" 8 gkv)
  ;; 外侧上方标注，绝不压盖井体
  (setq lpt (list cx (+ cy hl (* *QJ-LAB-OFF* *QJ-TXT-H*)))
        lbl (strcat wid " (" (qj:fmt ww 0) "x" (qj:fmt wl 0) "x" (qj:fmt wh 0) ")"))
  (qj:draw-mtext lpt lbl (* 0.85 *QJ-TXT-H*) 0.0 "QJ_ANNO" 30 8
                 (list (cons "KIND" "WELL_LABEL") (cons "PARENT" (qj:ent-handle ent))))
  ent
)

(defun qj:draw-node-entity (pt ntype portal sys el1 el2 extra zone / nid r kv ent lbl lpt)
  (setq nid (qj:next-entity-id "NODE" "N-" 3)
        r   (* 1.6 *QJ-SCALE*))
  (setq kv (list (cons "KIND" "NODE")
                 (cons "ID" nid)
                 (cons "NTYPE" ntype)
                 (cons "PORTAL" portal)
                 (cons "SYS" sys)
                 (cons "EL" (qj:fmt el1 2))
                 (cons "EL2" (qj:fmt el2 2))
                 (cons "EXTRA" (qj:fmt extra 2))
                 (cons "ZONE" zone)))
  (cond
    ((= ntype "RISER")
     (setq ent (qj:draw-circle pt r "QJ_NODE" 6 kv))
     (qj:draw-line (list (- (car pt) r) (cadr pt)) (list (+ (car pt) r) (cadr pt)) "QJ_NODE" 6 nil)
     (qj:draw-line (list (car pt) (- (cadr pt) r)) (list (car pt) (+ (cadr pt) r)) "QJ_NODE" 6 nil)
     (setq lbl (strcat "竖井:" portal " (" zone " EL" (qj:fmt-el el1) ")")))
    ((= ntype "DROP")
     (setq ent (qj:draw-circle pt (* 0.8 r) "QJ_NODE" 30 kv))
     (qj:draw-line (list (- (car pt) (* 0.8 r)) (- (cadr pt) (* 0.8 r)))
                   (list (+ (car pt) (* 0.8 r)) (+ (cadr pt) (* 0.8 r))) "QJ_NODE" 30 nil)
     (setq lbl (strcat "变标高:" (qj:fmt-el el1) "->" (qj:fmt-el el2))))
    ((= ntype "TRANS")
     (setq ent (qj:draw-circle pt (* 0.6 r) "QJ_NODE" 4 kv))
     (setq lbl (strcat "转管:" (qj:fmt-el el1) "->" (qj:fmt-el el2))))
    (T
     (setq ent (qj:draw-circle pt (* 0.7 r) "QJ_NODE" 5 kv))
     (setq lbl (strcat "JB:" (if (/= portal "") portal nid))))
  )
  (setq lpt (list (car pt) (+ (cadr pt) r (* *QJ-LAB-OFF* *QJ-TXT-H*))))
  (qj:draw-mtext lpt lbl (* 0.8 *QJ-TXT-H*) 0.0 "QJ_ANNO" 6 8
                 (list (cons "KIND" "NODE_LABEL") (cons "PARENT" (qj:ent-handle ent))))
  ent
)


;;; ============================================================================
;;; 8. 2.5D 拓扑图构建、正交引出与多约束 Dijkstra 引擎
;;; ============================================================================

(defun qj:sys-compat-p (cab-sys route-sys / cs rs)
  (setq cs (strcase (if cab-sys cab-sys "")) rs (strcase (if route-sys route-sys "")))
  (cond
    ((or (null cab-sys) (= cs "") (= cs "ALL")) T)
    ((not *QJ-STRICT-SYS*) T)
    ((or (= rs "ALL") (= rs "")) T)
    ((= cs rs) T)
    (T nil)
  )
)

;; 两段路由共同兼容的系统标签 (不兼容返回 nil)
(defun qj:common-sys (s1 s2 / a b)
  (setq a (strcase (if s1 s1 "ALL")) b (strcase (if s2 s2 "ALL")))
  (cond
    ((or (= a "ALL") (= a "")) b)
    ((or (= b "ALL") (= b "")) a)
    ((= a b) a)
    ((not *QJ-STRICT-SYS*) "ALL")
    (T nil)
  )
)

;; 扫描全图实体索引: TRAYS / TRENCHS / PIPES / WELLS / NODES / EQS / CABLES
(defun qj:scan-scene (/ ss n i e kv kind trays trenchs pipes wells nodes eqs cables pt pts hdl gb)
  (setq trays nil trenchs nil pipes nil wells nil nodes nil eqs nil cables nil)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e) kind (qj:assoc-get "KIND" kv "") hdl (qj:ent-handle e))
        (cond
          ((= kind "TRAY")
           (setq pts (qj:get-ent-pts e))
           (if (>= (length pts) 2) (setq trays (cons (list hdl e kv pts) trays))))
          ((= kind "TRENCH")
           (setq pts (qj:get-ent-pts e))
           (if (>= (length pts) 2) (setq trenchs (cons (list hdl e kv pts) trenchs))))
          ((= kind "PIPE")
           (setq pts (qj:get-ent-pts e))
           (if (>= (length pts) 2) (setq pipes (cons (list hdl e kv pts) pipes))))
          ((= kind "WELL")
           (setq pt (qj:ent-center e))
           (if pt (setq wells (cons (list hdl e kv pt) wells))))
          ((= kind "NODE")
           (setq pt (qj:ent-center e))
           (if pt (setq nodes (cons (list hdl e kv pt) nodes))))
          ((= kind "EQ")
           (setq gb (qj:ent-geom-box e))
           (if gb (setq eqs (cons (list hdl e kv (nth 0 gb) (nth 1 gb) (nth 2 gb)) eqs))))
          ((= kind "CABLE")
           (setq cables (cons (list hdl e kv) cables)))
        )
        (setq i (1+ i))
      )
    )
  )
  (list (cons "TRAYS"   (reverse trays))
        (cons "TRENCHS" (reverse trenchs))
        (cons "PIPES"   (reverse pipes))
        (cons "WELLS"   (reverse wells))
        (cons "NODES"   (reverse nodes))
        (cons "EQS"     (reverse eqs))
        (cons "CABLES"  (reverse cables)))
)

;; 实时检测点 pt 吸附到了什么实体 (供连续绘图起终点即时回显)
(defun qj:describe-snap (pt scene / it kv ctr ww wl w d pts n i proj res eq-w eq-d pair)
  (setq res nil)
  ;; 1. 优先检查电缆井外壁 (与拓扑建图 w-tol 一致)
  (foreach it (qj:assoc-get "WELLS" scene nil)
    (if (null res)
      (progn
        (setq kv (nth 2 it) ctr (nth 3 it)
              ww (qj:parse-real (qj:assoc-get "WW" kv "1200") 1200.0)
              wl (qj:parse-real (qj:assoc-get "WL" kv "1200") 1200.0))
        (if (<= (qj:pt-box-dist pt ctr (* 0.5 ww) (* 0.5 wl)) (+ *QJ-SNAP-TOL* 450.0))
          (setq res (strcat "电缆井 " (qj:assoc-get "ID" kv "") " (" (qj:fmt ww 0) "x" (qj:fmt wl 0) ")"))
        )
      )
    )
  )
  ;; 2. 检查电气设备外框
  (if (null res)
    (foreach it (qj:assoc-get "EQS" scene nil)
      (if (null res)
        (progn
          (setq kv (nth 2 it) ctr (nth 3 it)
                eq-w (qj:parse-real (qj:assoc-get "W" kv (qj:fmt (nth 4 it) 0)) (nth 4 it))
                eq-d (qj:parse-real (qj:assoc-get "D" kv (qj:fmt (nth 5 it) 0)) (nth 5 it))
                d (qj:pt-box-dist pt ctr (* 0.5 eq-w) (* 0.5 eq-d)))
          (if (<= d (+ *QJ-SNAP-TOL* 200.0))
            (setq res (strcat "设备 " (qj:assoc-get "TAG" kv "") " (距边缘 " (qj:fmt (* 0.001 d) 2) "m)"))
          )
        )
      )
    )
  )
  ;; 3. 检查电缆沟 / 桥架 / 埋管
  (if (null res)
    (foreach pair (list (cons "TRENCHS" "电缆沟 ") (cons "TRAYS" "桥架 ") (cons "PIPES" "埋管 "))
      (foreach it (qj:assoc-get (car pair) scene nil)
        (if (null res)
          (progn
            (setq kv (nth 2 it) pts (nth 3 it) n (length pts) i 0
                  w (qj:parse-real (qj:assoc-get "W" kv "100") 100.0))
            (while (and (< i (1- n)) (null res))
              (setq proj (qj:pt-seg-proj pt (nth i pts) (nth (1+ i) pts)))
              (if (<= (nth 0 proj) (+ (* 0.5 w) *QJ-SNAP-TOL*))
                (setq res (strcat (cdr pair) (qj:assoc-get "ID" kv "")))
              )
              (setq i (1+ i))
            )
          )
        )
      )
    )
  )
  res
)

;; 生成正交 L 形折线点表 (设备 -> 路由引出段)
(defun qj:make-ortho-pts (p1 p2 / dx dy corner)
  (setq dx (- (car p2) (car p1)) dy (- (cadr p2) (cadr p1)))
  (if (and *QJ-ORTHO-DROP* (> (abs dx) 50.0) (> (abs dy) 50.0))
    (progn
      (if (>= (abs dx) (abs dy))
        (setq corner (list (car p2) (cadr p1)))
        (setq corner (list (car p1) (cadr p2)))
      )
      (list (qj:pt2d p1) corner (qj:pt2d p2))
    )
    (list (qj:pt2d p1) (qj:pt2d p2))
  )
)

(defun qj:graph-intern-node (pt el zone nodes-ref / found it)
  (setq found nil)
  (foreach it nodes-ref
    (if (and (null found)
             (<= (qj:dist2d pt (nth 1 it)) *QJ-SNAP-TOL*)
             (<= (abs (- el (nth 2 it))) *QJ-EL-TOL*))
      (setq found (car it))
    )
  )
  found
)

;; 仅在路由顶点范围 (< max-vid) 内匹配同坐标同标高顶点 (严防误匹配设备顶点!)
(defun qj:graph-find-route-node (pt el max-vid nodes-ref / found it best-d d)
  (setq found nil best-d 1e18)
  (foreach it nodes-ref
    (if (and (< (car it) max-vid)
             (<= (abs (- el (nth 2 it))) *QJ-EL-TOL*))
      (progn
        (setq d (qj:dist2d pt (nth 1 it)))
        (if (and (<= d *QJ-SNAP-TOL*) (< d best-d))
          (setq best-d d found (car it))
        )
      )
    )
  )
  found
)

;; 顶层纯函数式顶点驻留/新增 (彻底避免嵌套 defun 在 Mac AutoLISP 中的作用域隐患)
;; 返回: (list vid gnodes next-vid rad-map)
(defun qj:graph-intern-or-add (pt el zone rad gnodes next-vid rad-map / vid prev-r)
  (setq vid (qj:graph-intern-node pt el zone gnodes))
  (if (null vid)
    (progn
      (setq vid next-vid next-vid (1+ next-vid))
      (setq gnodes (cons (list vid (qj:pt2d pt) (float el) zone) gnodes))
      (setq rad-map (qj:assoc-set vid (float rad) rad-map))
    )
    (progn
      (setq prev-r (qj:assoc-get vid rad-map 0.0))
      (if (> rad prev-r) (setq rad-map (qj:assoc-set vid (float rad) rad-map)))
    )
  )
  (list vid gnodes next-vid rad-map)
)

;; edge = (to-v mode rid sys lh lv extra pts-2d)
(defun qj:add-edge (adj u v mode rid sys lh lv extra pts / eu ev)
  (setq eu (list v mode rid sys lh lv extra pts)
        ev (list u mode rid sys lh lv extra (if pts (reverse pts) nil)))
  (setq adj (qj:assoc-set u (cons eu (qj:assoc-get u adj nil)) adj))
  (setq adj (qj:assoc-set v (cons ev (qj:assoc-get v adj nil)) adj))
  adj
)

;; 构建 2.5D 拓扑图 (支持桥架、电缆沟、电缆井全路由连通、埋管、跨层竖井、外壁T接桥接、设备直连挂载)
;; extra-pts: 可选必经点列表，会自动切分所在路由段
;; 返回: (list gnodes adj eq-vmap scene route-vid-limit)
(defun qj:build-graph-ex (scene extra-pts
                          / raw-segs sidx item hdl kv pts pn k p1 p2 d total-len acc-len
                            el1 el2 e1 e2 id sys w zone n
                            splits junc-bridges well-bridges eq-direct-attach
                            i j sa sb int-r proj dist-p tv-p csys jb jmode wb cand-p cand-t cand-d
                            gnodes next-vid adj eq-vmap nd npt nkv ntype portal nel1 nel2 nsys nzone extra
                            vid1 vid2 iv tlist prev-t cur-t pa pb ea eb lh lv
                            eq-it eq-hdl eq-pt eq-kv eq-tag eq-el eq-zone eq-hw eq-hd drop-pts drop-lh
                            w-it w-hdl wpt wkv wid ww wl wsys wel wextra wzone w-tol
                            rlist ra rb route-vid-limit rad-map v-sys-map ed-lst ed vsys attach-sys
                            ep ep-pt ep-el spec-pair gn attached-vids da best-v best-d cmp-lt)
  (setq raw-segs nil sidx 0 w-tol (+ *QJ-SNAP-TOL* 450.0)
        cmp-lt (function (lambda (a b) (< a b))))
  ;; 1. 拆解桥架、电缆沟、埋管为直线子段
  (foreach spec-pair (list (list "TRAYS"   "TRAY"   "P"   "300" "3.60")
                           (list "TRENCHS" "TRENCH" "ALL" "600" "-0.80")
                           (list "PIPES"   "PIPE"   "P"   "50"  "-0.10"))
    (foreach item (qj:assoc-get (nth 0 spec-pair) scene nil)
      (setq hdl (nth 0 item) kv (nth 2 item) pts (nth 3 item) pn (length pts)
            id  (qj:assoc-get "ID" kv hdl)
            sys (strcase (qj:assoc-get "SYS" kv (nth 2 spec-pair)))
            w   (qj:parse-real (qj:assoc-get (if (= (nth 1 spec-pair) "PIPE") "DN" "W") kv (nth 3 spec-pair)) 100.0)
            el1 (qj:parse-real (qj:assoc-get "EL1" kv (nth 4 spec-pair)) 0.0)
            el2 (qj:parse-real (qj:assoc-get "EL2" kv (qj:fmt el1 2)) el1)
            zone (qj:assoc-get "ZONE" kv "1F")
            total-len (max 1e-6 (qj:poly-total-len pts)) acc-len 0.0 k 0)
      (while (< k (1- pn))
        (setq p1 (nth k pts) p2 (nth (1+ k) pts) d (qj:dist2d p1 p2))
        (if (> d 1e-3)
          (progn
            (setq e1 (+ el1 (* (/ acc-len total-len) (- el2 el1)))
                  e2 (+ el1 (* (/ (+ acc-len d) total-len) (- el2 el1))))
            (setq raw-segs (cons (list sidx (nth 1 spec-pair) id sys w p1 p2 d e1 e2 zone hdl) raw-segs))
            (setq sidx (1+ sidx) acc-len (+ acc-len d))
          )
        )
        (setq k (1+ k))
      )
    )
  )
  (setq raw-segs (reverse raw-segs))

  ;; 2. 收集切分点 + 外壁 T 接 / 宽廊道端头衔接桥接表
  (setq splits nil junc-bridges nil well-bridges nil eq-direct-attach nil)
  (foreach sa raw-segs (setq splits (cons (cons (nth 0 sa) '(0.0 1.0)) splits)))

  (setq n (length raw-segs) i 0)
  (while (< i n)
    (setq sa (nth i raw-segs) j (1+ i))
    (while (< j n)
      (setq sb (nth j raw-segs)
            csys (qj:common-sys (nth 3 sa) (nth 3 sb)))
      (if csys
        (progn
          (foreach ep (list (cons (nth 5 sb) (nth 8 sb)) (cons (nth 6 sb) (nth 9 sb)))
            (setq ep-pt (car ep) ep-el (cdr ep)
                  proj (qj:pt-seg-proj ep-pt (nth 5 sa) (nth 6 sa))
                  dist-p (nth 0 proj) tv-p (nth 1 proj))
            (if (<= dist-p (+ (* 0.5 (nth 4 sa)) *QJ-SNAP-TOL*))
              (progn
                (if (and (> tv-p 1e-6) (< tv-p 0.999999))
                  (setq splits (qj:assoc-set (nth 0 sa) (cons tv-p (qj:assoc-get (nth 0 sa) splits nil)) splits))
                )
                (setq ea (+ (nth 8 sa) (* tv-p (- (nth 9 sa) (nth 8 sa))))
                      jmode (cond ((and (= (nth 1 sa) "TRAY") (= (nth 1 sb) "TRAY")) "TRAY")
                                  ((and (= (nth 1 sa) "TRENCH") (= (nth 1 sb) "TRENCH")) "TRENCH")
                                  (T "PIPE")))
                (setq junc-bridges (cons (list ep-pt ep-el (nth 2 proj) ea csys jmode (nth 10 sb) (nth 10 sa)) junc-bridges))
              )
            )
          )
          (foreach ep (list (cons (nth 5 sa) (nth 8 sa)) (cons (nth 6 sa) (nth 9 sa)))
            (setq ep-pt (car ep) ep-el (cdr ep)
                  proj (qj:pt-seg-proj ep-pt (nth 5 sb) (nth 6 sb))
                  dist-p (nth 0 proj) tv-p (nth 1 proj))
            (if (<= dist-p (+ (* 0.5 (nth 4 sb)) *QJ-SNAP-TOL*))
              (progn
                (if (and (> tv-p 1e-6) (< tv-p 0.999999))
                  (setq splits (qj:assoc-set (nth 0 sb) (cons tv-p (qj:assoc-get (nth 0 sb) splits nil)) splits))
                )
                (setq eb (+ (nth 8 sb) (* tv-p (- (nth 9 sb) (nth 8 sb))))
                      jmode (cond ((and (= (nth 1 sa) "TRAY") (= (nth 1 sb) "TRAY")) "TRAY")
                                  ((and (= (nth 1 sa) "TRENCH") (= (nth 1 sb) "TRENCH")) "TRENCH")
                                  (T "PIPE")))
                (setq junc-bridges (cons (list ep-pt ep-el (nth 2 proj) eb csys jmode (nth 10 sa) (nth 10 sb)) junc-bridges))
              )
            )
          )
          ;; X 型平面中段交叉 (仅同标高连通，异标高立交不连通!)
          (setq int-r (qj:seg-seg-int (nth 5 sa) (nth 6 sa) (nth 5 sb) (nth 6 sb) 0.002))
          (if int-r
            (progn
              (setq ea (+ (nth 8 sa) (* (nth 0 int-r) (- (nth 9 sa) (nth 8 sa))))
                    eb (+ (nth 8 sb) (* (nth 1 int-r) (- (nth 9 sb) (nth 8 sb)))))
              (if (<= (abs (- ea eb)) (if (or (= (nth 1 sa) "TRENCH") (= (nth 1 sb) "TRENCH")) 0.30 *QJ-EL-TOL*))
                (progn
                  (setq splits (qj:assoc-set (nth 0 sa) (cons (nth 0 int-r) (qj:assoc-get (nth 0 sa) splits nil)) splits))
                  (setq splits (qj:assoc-set (nth 0 sb) (cons (nth 1 int-r) (qj:assoc-get (nth 0 sb) splits nil)) splits))
                )
              )
            )
          )
        )
      )
      (setq j (1+ j))
    )
    (setq i (1+ i))
  )

  ;; 2b. 电缆井(全路由桥接: 桥架/电缆沟/埋管接入或经过井外壁均连通!)、节点与必经点切分
  (foreach w-it (qj:assoc-get "WELLS" scene nil)
    (setq w-hdl (nth 0 w-it) wpt (nth 3 w-it) wkv (nth 2 w-it)
          wsys  (strcase (qj:assoc-get "SYS" wkv "ALL"))
          ww    (qj:parse-real (qj:assoc-get "WW" wkv "1200") 1200.0)
          wl    (qj:parse-real (qj:assoc-get "WL" wkv "1200") 1200.0))
    (foreach sa raw-segs
      (setq csys (qj:common-sys wsys (nth 3 sa)))
      (if csys
        (progn
          ;; 同时比对井中心投影点与线段两端点到井矩形外壁的最小净距 (避免长方形井角点漏检!)
          (setq proj   (qj:pt-seg-proj wpt (nth 5 sa) (nth 6 sa))
                cand-p (nth 2 proj)
                cand-t (nth 1 proj)
                cand-d (max 0.0 (- (qj:pt-box-dist cand-p wpt (* 0.5 ww) (* 0.5 wl)) (* 0.5 (nth 4 sa)))))
          (setq d (max 0.0 (- (qj:pt-box-dist (nth 5 sa) wpt (* 0.5 ww) (* 0.5 wl)) (* 0.5 (nth 4 sa)))))
          (if (< d cand-d) (setq cand-d d cand-p (nth 5 sa) cand-t 0.0))
          (setq d (max 0.0 (- (qj:pt-box-dist (nth 6 sa) wpt (* 0.5 ww) (* 0.5 wl)) (* 0.5 (nth 4 sa)))))
          (if (< d cand-d) (setq cand-d d cand-p (nth 6 sa) cand-t 1.0))
          (if (<= cand-d w-tol)
            (progn
              (if (and (> cand-t 1e-6) (< cand-t 0.999999))
                (setq splits (qj:assoc-set (nth 0 sa) (cons cand-t (qj:assoc-get (nth 0 sa) splits nil)) splits))
              )
              (setq ea (+ (nth 8 sa) (* cand-t (- (nth 9 sa) (nth 8 sa)))))
              (setq well-bridges (cons (list w-hdl cand-p ea csys (nth 10 sa)) well-bridges))
            )
          )
        )
      )
    )
  )
  (foreach nd (qj:assoc-get "NODES" scene nil)
    (setq npt (nth 3 nd))
    (foreach sa raw-segs
      (setq proj (qj:pt-seg-proj npt (nth 5 sa) (nth 6 sa)))
      (if (and (> (nth 1 proj) 1e-6) (< (nth 1 proj) 0.999999)
               (<= (nth 0 proj) (+ (* 0.5 (nth 4 sa)) *QJ-SNAP-TOL*)))
        (setq splits (qj:assoc-set (nth 0 sa) (cons (nth 1 proj) (qj:assoc-get (nth 0 sa) splits nil)) splits))
      )
    )
  )
  (foreach ep-pt extra-pts
    (foreach sa raw-segs
      (setq proj (qj:pt-seg-proj ep-pt (nth 5 sa) (nth 6 sa)))
      (if (and (> (nth 1 proj) 1e-6) (< (nth 1 proj) 0.999999)
               (<= (nth 0 proj) (+ (* 0.5 (nth 4 sa)) (* 4.0 *QJ-SNAP-TOL*))))
        (setq splits (qj:assoc-set (nth 0 sa) (cons (nth 1 proj) (qj:assoc-get (nth 0 sa) splits nil)) splits))
      )
    )
  )

  ;; 2c. 设备外框边缘投影切分 + 显式直连表 eq-direct-attach (按实体句柄绑定，彻底杜绝近桥架设备变孤岛!)
  (foreach eq-it (qj:assoc-get "EQS" scene nil)
    (setq eq-hdl (nth 0 eq-it) eq-pt (nth 3 eq-it) eq-kv (nth 2 eq-it)
          eq-hw (* 0.5 (qj:parse-real (qj:assoc-get "W" eq-kv (qj:fmt (nth 4 eq-it) 0)) (nth 4 eq-it)))
          eq-hd (* 0.5 (qj:parse-real (qj:assoc-get "D" eq-kv (qj:fmt (nth 5 eq-it) 0)) (nth 5 eq-it))))
    (foreach sa raw-segs
      (setq proj (qj:pt-seg-proj eq-pt (nth 5 sa) (nth 6 sa))
            tv-p (nth 1 proj)
            dist-p (max 0.0 (- (qj:pt-box-dist (nth 2 proj) eq-pt eq-hw eq-hd) (* 0.5 (nth 4 sa)))))
      (if (<= dist-p *QJ-ATTACH-TOL*)
        (progn
          (if (and (> tv-p 1e-6) (< tv-p 0.999999))
            (setq splits (qj:assoc-set (nth 0 sa) (cons tv-p (qj:assoc-get (nth 0 sa) splits nil)) splits))
          )
          (setq ea (+ (nth 8 sa) (* tv-p (- (nth 9 sa) (nth 8 sa)))))
          (setq eq-direct-attach (cons (list eq-hdl (nth 2 proj) ea (nth 3 sa) (nth 10 sa)) eq-direct-attach))
        )
      )
    )
  )

  ;; 3. 切分线段建边，同时记录每个路由顶点的廊道半宽 rad-map (无嵌套 defun!)
  (setq gnodes nil next-vid 0 adj nil rad-map nil)
  (foreach sa raw-segs
    (setq tlist (qj:merge-sort (qj:assoc-get (nth 0 sa) splits '(0.0 1.0)) cmp-lt)
          prev-t (car tlist))
    (foreach cur-t (cdr tlist)
      (if (> (- cur-t prev-t) 1e-6)
        (progn
          (setq pa (qj:vadd (nth 5 sa) (qj:vscale (qj:vsub (nth 6 sa) (nth 5 sa)) prev-t))
                pb (qj:vadd (nth 5 sa) (qj:vscale (qj:vsub (nth 6 sa) (nth 5 sa)) cur-t))
                ea (+ (nth 8 sa) (* prev-t (- (nth 9 sa) (nth 8 sa))))
                eb (+ (nth 8 sa) (* cur-t  (- (nth 9 sa) (nth 8 sa))))
                lh (* 0.001 (qj:dist2d pa pb))
                lv (abs (- eb ea)))
          (setq iv   (qj:graph-intern-or-add pa ea (nth 10 sa) (* 0.5 (nth 4 sa)) gnodes next-vid rad-map)
                vid1 (nth 0 iv) gnodes (nth 1 iv) next-vid (nth 2 iv) rad-map (nth 3 iv))
          (setq iv   (qj:graph-intern-or-add pb eb (nth 10 sa) (* 0.5 (nth 4 sa)) gnodes next-vid rad-map)
                vid2 (nth 0 iv) gnodes (nth 1 iv) next-vid (nth 2 iv) rad-map (nth 3 iv))
          (if (/= vid1 vid2)
            (setq adj (qj:add-edge adj vid1 vid2 (nth 1 sa) (nth 2 sa) (nth 3 sa) lh lv 0.0 (list pa pb)))
          )
          (setq prev-t cur-t)
        )
      )
    )
  )

  ;; 3b. 写入全部外壁 T 接 / 端头衔接桥接边
  (foreach jb junc-bridges
    (setq iv   (qj:graph-intern-or-add (nth 0 jb) (nth 1 jb) (nth 6 jb) 0.0 gnodes next-vid rad-map)
          vid1 (nth 0 iv) gnodes (nth 1 iv) next-vid (nth 2 iv) rad-map (nth 3 iv))
    (setq iv   (qj:graph-intern-or-add (nth 2 jb) (nth 3 jb) (nth 7 jb) 0.0 gnodes next-vid rad-map)
          vid2 (nth 0 iv) gnodes (nth 1 iv) next-vid (nth 2 iv) rad-map (nth 3 iv))
    (if (/= vid1 vid2)
      (setq adj (qj:add-edge adj vid1 vid2 (nth 5 jb) "JUNC" (nth 4 jb)
                             (* 0.001 (qj:dist2d (nth 0 jb) (nth 2 jb)))
                             (abs (- (nth 1 jb) (nth 3 jb)))
                             0.0 (list (nth 0 jb) (nth 2 jb))))
    )
  )

  ;; 4. 同 XY 不同标高自然衔接
  (setq gnodes (reverse gnodes) n (length gnodes) i 0)
  (while (< i n)
    (setq sa (nth i gnodes) j (1+ i))
    (while (< j n)
      (setq sb (nth j gnodes))
      (if (and (<= (qj:dist2d (nth 1 sa) (nth 1 sb)) *QJ-SNAP-TOL*)
               (> (abs (- (nth 2 sa) (nth 2 sb))) *QJ-EL-TOL*))
        (setq adj (qj:add-edge adj (nth 0 sa) (nth 0 sb) "VERT" "VERT" "ALL"
                               0.0 (abs (- (nth 2 sa) (nth 2 sb))) 0.0 (list (nth 1 sa) (nth 1 sb))))
      )
      (setq j (1+ j))
    )
    (setq i (1+ i))
  )

  ;; 5a. 独立电缆井 (WELL): 接入或经过井外壁(含桥架/沟半宽+容差)的所有路由 100% 连通，单次过井计 1.0x 盘留!
  (foreach w-it (qj:assoc-get "WELLS" scene nil)
    (setq w-hdl  (nth 0 w-it) wkv (nth 2 w-it) wpt (nth 3 w-it)
          wid    (qj:assoc-get "ID" wkv "DJ-01")
          wsys   (strcase (qj:assoc-get "SYS" wkv "ALL"))
          ww     (qj:parse-real (qj:assoc-get "WW" wkv "1200") 1200.0)
          wl     (qj:parse-real (qj:assoc-get "WL" wkv "1200") 1200.0)
          wel    (qj:parse-real (qj:assoc-get "EL" wkv "-1.20") -1.20)
          wextra (qj:parse-real (qj:assoc-get "EXTRA" wkv "1.50") 1.50)
          wzone  (qj:assoc-get "ZONE" wkv "OUT"))
    (setq vid1 next-vid next-vid (1+ next-vid))
    (setq gnodes (append gnodes (list (list vid1 wpt wel wzone))))
    (setq rad-map (qj:assoc-set vid1 (* 0.5 (max ww wl)) rad-map))
    (setq attached-vids nil)
    ;; 5a-1: 先接所有经过/指向该井的显式段投影桥接点 (well-bridges)
    (foreach wb well-bridges
      (if (= (nth 0 wb) w-hdl)
        (progn
          (setq vid2 (qj:graph-find-route-node (nth 1 wb) (nth 2 wb) vid1 gnodes))
          (if (null vid2)
            (progn
              (setq best-v nil best-d 1e18)
              (foreach gn gnodes
                (if (and (< (car gn) vid1)
                         (<= (abs (- (nth 2 gn) (nth 2 wb))) (+ *QJ-EL-TOL* 0.2)))
                  (progn
                    (setq d (qj:dist2d (nth 1 gn) (nth 1 wb)))
                    (if (< d best-d) (setq best-d d best-v (car gn)))
                  )
                )
              )
              (if (and best-v (<= best-d (+ w-tol 500.0))) (setq vid2 best-v))
            )
          )
          (if (and vid2 (/= vid2 vid1) (not (member vid2 attached-vids)))
            (progn
              (setq attached-vids (cons vid2 attached-vids))
              (setq adj (qj:add-edge adj vid1 vid2 "WELL" wid (nth 3 wb)
                                     (* 0.001 (qj:dist2d wpt (nth 1 wb)))
                                     (abs (- wel (nth 2 wb)))
                                     (* 0.5 wextra)
                                     (list wpt (nth 1 wb))))
            )
          )
        )
      )
    )
    ;; 5a-2: 再接井外框+廊道半宽+容差内的所有路由/邻井顶点
    (foreach gn gnodes
      (if (and (/= (car gn) vid1)
               (not (member (car gn) attached-vids))
               (<= (max 0.0 (- (qj:pt-box-dist (nth 1 gn) wpt (* 0.5 ww) (* 0.5 wl))
                               (qj:assoc-get (car gn) rad-map 0.0)))
                   w-tol))
        (progn
          (setq attached-vids (cons (car gn) attached-vids))
          (setq adj (qj:add-edge adj vid1 (car gn) "WELL" wid wsys
                                 (* 0.001 (qj:dist2d wpt (nth 1 gn)))
                                 (abs (- wel (nth 2 gn)))
                                 (* 0.5 wextra)
                                 (list wpt (nth 1 gn))))
        )
      )
    )
  )

  ;; 5b. 竖井/变标高/过线盒节点 (NODE)
  (setq rlist nil)
  (foreach nd (qj:assoc-get "NODES" scene nil)
    (setq nkv (nth 2 nd) npt (nth 3 nd)
          ntype  (strcase (qj:assoc-get "NTYPE" nkv "RISER"))
          portal (strcase (qj:assoc-get "PORTAL" nkv ""))
          nsys   (strcase (qj:assoc-get "SYS" nkv "ALL"))
          nel1   (qj:parse-real (qj:assoc-get "EL" nkv "3.60") 3.60)
          nel2   (qj:parse-real (qj:assoc-get "EL2" nkv (qj:fmt nel1 2)) nel1)
          extra  (qj:parse-real (qj:assoc-get "EXTRA" nkv "0.0") 0.0)
          nzone  (qj:assoc-get "ZONE" nkv "1F"))
    (setq iv   (qj:graph-intern-or-add npt nel1 nzone 0.0 gnodes next-vid rad-map)
          vid1 (nth 0 iv) gnodes (nth 1 iv) next-vid (nth 2 iv) rad-map (nth 3 iv))
    (if (and (member ntype '("DROP" "TRANS")) (> (abs (- nel1 nel2)) *QJ-EL-TOL*))
      (progn
        (setq iv   (qj:graph-intern-or-add npt nel2 nzone 0.0 gnodes next-vid rad-map)
              vid2 (nth 0 iv) gnodes (nth 1 iv) next-vid (nth 2 iv) rad-map (nth 3 iv))
        (if (/= vid1 vid2)
          (setq adj (qj:add-edge adj vid1 vid2 "VERT"
                                 (if (/= portal "") portal (qj:assoc-get "ID" nkv "NODE"))
                                 nsys 0.0 (abs (- nel1 nel2)) extra (list npt npt)))
        )
      )
    )
    (foreach gn gnodes
      (if (and (/= (car gn) vid1)
               (<= (qj:dist2d npt (nth 1 gn)) (+ *QJ-SNAP-TOL* 250.0)))
        (setq adj (qj:add-edge adj vid1 (car gn)
                               (if (= ntype "WELL") "WELL" "VERT")
                               (if (/= portal "") portal (qj:assoc-get "ID" nkv "NODE"))
                               nsys
                               (* 0.001 (qj:dist2d npt (nth 1 gn)))
                               (abs (- nel1 (nth 2 gn)))
                               (* 0.5 extra)
                               (list npt (nth 1 gn))))
      )
    )
    (if (and (= ntype "RISER") (/= portal ""))
      (setq rlist (cons (list portal vid1 nel1 nsys npt nzone) rlist))
    )
  )

  ;; 5c. 跨层竖井传送门配对
  (setq n (length rlist) i 0)
  (while (< i n)
    (setq ra (nth i rlist) j (1+ i))
    (while (< j n)
      (setq rb (nth j rlist))
      (if (= (nth 0 ra) (nth 0 rb))
        (setq adj (qj:add-edge adj (nth 1 ra) (nth 1 rb) "RISER" (nth 0 ra) (nth 3 ra)
                               0.0 (abs (- (nth 2 ra) (nth 2 rb))) 0.0 nil))
      )
      (setq j (1+ j))
    )
    (setq i (1+ i))
  )

  ;; 5d. 统计每个路由顶点关联的系统集合 (防止强电电缆借弱电孤立点发生 EQ->C->EQ 弹跳!)
  (setq route-vid-limit next-vid v-sys-map nil)
  (foreach gn gnodes
    (setq ed-lst (qj:assoc-get (car gn) adj nil) vsys nil)
    (foreach ed ed-lst
      (if (and (not (= (nth 1 ed) "VERT")) (not (member (nth 3 ed) vsys)))
        (setq vsys (cons (nth 3 ed) vsys))
      )
    )
    (setq v-sys-map (cons (cons (car gn) vsys) v-sys-map))
  )

  ;; 6. 挂载全部电气设备 (显式直连投影点 + 全部路由/井顶点双重保障，绝不漏挂近桥架设备!)
  (setq eq-vmap nil)
  (foreach eq-it (qj:assoc-get "EQS" scene nil)
    (setq eq-hdl  (nth 0 eq-it)
          eq-kv   (nth 2 eq-it)
          eq-pt   (nth 3 eq-it)
          eq-tag  (qj:trim (strcase (qj:assoc-get "TAG" eq-kv "")))
          eq-el   (qj:parse-real (qj:assoc-get "EL" eq-kv "0.0") 0.0)
          eq-zone (qj:assoc-get "ZONE" eq-kv "1F")
          eq-hw   (* 0.5 (qj:parse-real (qj:assoc-get "W" eq-kv (qj:fmt (nth 4 eq-it) 0)) (nth 4 eq-it)))
          eq-hd   (* 0.5 (qj:parse-real (qj:assoc-get "D" eq-kv (qj:fmt (nth 5 eq-it) 0)) (nth 5 eq-it))))
    (setq vid1 next-vid next-vid (1+ next-vid))
    (setq gnodes (append gnodes (list (list vid1 eq-pt eq-el eq-zone))))
    (setq eq-vmap (cons (list eq-tag vid1 eq-it) eq-vmap))
    (setq attached-vids nil)

    ;; 6a. 显式直连 Step 2c 记录的每段路由精确投影点 (100% 消除近桥架变孤岛可能!)
    (foreach da eq-direct-attach
      (if (= (nth 0 da) eq-hdl)
        (progn
          (setq vid2 (qj:graph-find-route-node (nth 1 da) (nth 2 da) route-vid-limit gnodes)
                best-v nil best-d 1e18)
          (if (null vid2)
            ;; 兜底 1: 匹配同标高最近路由顶点
            (progn
              (foreach gn gnodes
                (if (and (< (car gn) route-vid-limit)
                         (<= (abs (- (nth 2 gn) (nth 2 da))) (+ *QJ-EL-TOL* 0.2)))
                  (progn
                    (setq d (qj:dist2d (nth 1 gn) (nth 1 da)))
                    (if (< d best-d) (setq best-d d best-v gn))
                  )
                )
              )
              (if (and best-v (<= best-d (+ *QJ-ATTACH-TOL* 1000.0)))
                (setq vid2 (car best-v))
                (setq best-v nil)
              )
            )
          )
          (if (and vid2 (< vid2 route-vid-limit) (not (member vid2 attached-vids)))
            (progn
              (setq attached-vids (cons vid2 attached-vids))
              (setq drop-pts (qj:make-ortho-pts eq-pt (if best-v (nth 1 best-v) (nth 1 da)))
                    drop-lh  (* 0.001 (qj:poly-total-len drop-pts)))
              (setq adj (qj:add-edge adj vid1 vid2 "ATTACH"
                                     (strcat "DROP-" eq-tag) (nth 3 da)
                                     drop-lh (abs (- eq-el (if best-v (nth 2 best-v) (nth 2 da)))) 0.0 drop-pts))
            )
          )
        )
      )
    )

    ;; 6b. 扫描容差内所有其他路由/电缆井顶点 (含 WELL 外壁净距)
    (foreach gn gnodes
      (if (and (< (car gn) route-vid-limit)
               (not (member (car gn) attached-vids)))
        (progn
          (setq d (max 0.0 (- (qj:pt-box-dist (nth 1 gn) eq-pt eq-hw eq-hd)
                              (qj:assoc-get (car gn) rad-map 0.0))))
          (if (<= d *QJ-ATTACH-TOL*)
            (progn
              (setq attached-vids (cons (car gn) attached-vids))
              (setq vsys (qj:assoc-get (car gn) v-sys-map nil))
              (setq attach-sys
                (cond
                  ((or (null vsys) (member "ALL" vsys) (> (length vsys) 1)) "ALL")
                  (T (car vsys))
                ))
              (setq drop-pts (qj:make-ortho-pts eq-pt (nth 1 gn))
                    drop-lh  (* 0.001 (qj:poly-total-len drop-pts)))
              (setq adj (qj:add-edge adj vid1 (car gn) "ATTACH"
                                     (strcat "DROP-" eq-tag) attach-sys
                                     drop-lh (abs (- eq-el (nth 2 gn))) 0.0 drop-pts))
            )
          )
        )
      )
    )
  )

  (list gnodes adj eq-vmap scene route-vid-limit)
)

(defun qj:build-graph (scene)
  (qj:build-graph-ex scene nil)
)

;; BFS 连通可达集合 (cab-sys=nil 表示仅查物理几何连通性，绝不穿透无关中间设备!)
(defun qj:bfs-reachable (adj start-v cab-sys route-vid-limit / queue visited cur ed to-v)
  (setq queue (list start-v) visited (list start-v))
  (while queue
    (setq cur (car queue) queue (cdr queue))
    (foreach ed (qj:assoc-get cur adj nil)
      (setq to-v (nth 0 ed))
      (if (and (not (member to-v visited))
               (qj:sys-compat-p cab-sys (nth 3 ed)))
        (progn
          ;; 若到达另一台设备，标记其可达但不加入扩展队列，防止穿透无关设备!
          (setq visited (cons to-v visited))
          (if (< to-v route-vid-limit)
            (setq queue (append queue (list to-v)))
          )
        )
      )
    )
  )
  visited
)

;; 查找两个不连通集合间最近的路由顶点对 (精确定位图面断口坐标与间距!)
(defun qj:find-closest-break (gnodes set-a set-b route-vid-limit / gmap gn va vb ga gb best-d best-a best-b d)
  (setq gmap nil best-d 1e18 best-a nil best-b nil)
  (foreach gn gnodes (setq gmap (cons (cons (car gn) gn) gmap)))
  (foreach va set-a
    (if (< va route-vid-limit)
      (progn
        (setq ga (cdr (assoc va gmap)))
        (foreach vb set-b
          (if (< vb route-vid-limit)
            (progn
              (setq gb (cdr (assoc vb gmap))
                    d  (qj:dist2d (nth 1 ga) (nth 1 gb)))
              (if (< d best-d)
                (setq best-d d best-a ga best-b gb)
              )
            )
          )
        )
      )
    )
  )
  (if (and best-a best-b) (list best-d (nth 1 best-a) (nth 1 best-b) (nth 2 best-a) (nth 2 best-b)) nil)
)

;; 计算某台设备外框边缘到最近兼容路由的真实距离 (扣除桥架/沟半宽与井半宽，与 build-graph 100% 一致!)
(defun qj:nearest-route-dist-for-eq (eq-it scene cab-sys / eq-pt eq-kv eq-hw eq-hd best-d best-pt best-name
                                                           pair it kv pts n i proj d w wpt ww wl)
  (setq eq-pt (nth 3 eq-it) eq-kv (nth 2 eq-it)
        eq-hw (* 0.5 (qj:parse-real (qj:assoc-get "W" eq-kv (qj:fmt (nth 4 eq-it) 0)) (nth 4 eq-it)))
        eq-hd (* 0.5 (qj:parse-real (qj:assoc-get "D" eq-kv (qj:fmt (nth 5 eq-it) 0)) (nth 5 eq-it)))
        best-d 1e18 best-pt nil best-name "")
  (foreach pair (list (list "TRAYS" "桥架" "W") (list "TRENCHS" "电缆沟" "W") (list "PIPES" "埋管" "DN"))
    (foreach it (qj:assoc-get (nth 0 pair) scene nil)
      (setq kv (nth 2 it) pts (nth 3 it)
            w  (qj:parse-real (qj:assoc-get (nth 2 pair) kv "50") 50.0))
      (if (or (null cab-sys) (qj:sys-compat-p cab-sys (qj:assoc-get "SYS" kv "ALL")))
        (progn
          (setq n (length pts) i 0)
          (while (< i (1- n))
            (setq proj (qj:pt-seg-proj eq-pt (nth i pts) (nth (1+ i) pts))
                  d    (max 0.0 (- (qj:pt-box-dist (nth 2 proj) eq-pt eq-hw eq-hd) (* 0.5 w))))
            (if (< d best-d)
              (setq best-d d best-pt (nth 2 proj) best-name (strcat (nth 1 pair) " " (qj:assoc-get "ID" kv "")))
            )
            (setq i (1+ i))
          )
        )
      )
    )
  )
  (foreach it (qj:assoc-get "WELLS" scene nil)
    (setq kv (nth 2 it) wpt (nth 3 it)
          ww (qj:parse-real (qj:assoc-get "WW" kv "1200") 1200.0)
          wl (qj:parse-real (qj:assoc-get "WL" kv "1200") 1200.0))
    (if (or (null cab-sys) (qj:sys-compat-p cab-sys (qj:assoc-get "SYS" kv "ALL")))
      (progn
        (setq d (max 0.0 (- (qj:pt-box-dist wpt eq-pt eq-hw eq-hd) (* 0.5 (max ww wl)))))
        (if (< d best-d)
          (setq best-d d best-pt wpt best-name (strcat "电缆井 " (qj:assoc-get "ID" kv "")))
        )
      )
    )
  )
  (list best-d best-pt best-name)
)

;; 单段加权 Dijkstra 寻路 (严禁穿透无关中间设备顶点!)
(defun qj:dijkstra-single (gnodes adj start-v goal-v cab-sys avoid-ids route-vid-limit
                           / dist prev visited cur best-d ed to-v mode rid sys lh lv ex wcost ndist path u pe pr)
  (if (= start-v goal-v)
    '()
    (progn
      (setq dist (list (cons start-v 0.0)) prev nil visited nil cur start-v)
      (while (and cur (/= cur goal-v))
        (setq visited (cons cur visited))
        (setq best-d (qj:assoc-get cur dist 1e18))
        (foreach ed (qj:assoc-get cur adj nil)
          (setq to-v (nth 0 ed) mode (nth 1 ed) rid (nth 2 ed) sys (nth 3 ed)
                lh   (nth 4 ed) lv   (nth 5 ed) ex  (nth 6 ed))
          (if (and (not (member to-v visited))
                   (or (< to-v route-vid-limit) (= to-v goal-v))
                   (qj:sys-compat-p cab-sys sys)
                   (not (member (strcase rid) avoid-ids)))
            (progn
              (setq wcost (+ (* lh (cond ((= mode "TRAY")   1.0)
                                         ((= mode "TRENCH") *QJ-TRENCH-WT*)
                                         ((= mode "PIPE")   *QJ-PIPE-WEIGHT*)
                                         ((= mode "ATTACH") *QJ-DROP-WEIGHT*)
                                         (T 1.0)))
                             (* lv 1.05)
                             ex
                             (if (= mode "ATTACH") 0.05 0.0)))
              (setq ndist (+ best-d wcost))
              (if (< ndist (qj:assoc-get to-v dist 1e18))
                (setq dist (qj:assoc-set to-v ndist dist)
                      prev (qj:assoc-set to-v (cons cur ed) prev))
              )
            )
          )
        )
        (setq cur nil best-d 1e17)
        (foreach pr dist
          (if (and (not (member (car pr) visited)) (< (cdr pr) best-d))
            (setq best-d (cdr pr) cur (car pr))
          )
        )
      )
      (if (null (qj:assoc-get goal-v prev nil))
        nil
        (progn
          (setq path nil u goal-v)
          (while (/= u start-v)
            (setq pe (qj:assoc-get u prev nil))
            (setq path (cons (cdr pe) path) u (car pe))
          )
          path
        )
      )
    )
  )
)

(defun qj:apply-round (val / step n)
  (cond
    ((= *QJ-ROUND-MODE* "1.0")
     (setq n (fix val))
     (if (> (- val n) 1e-4) (float (1+ n)) (float n)))
    ((= *QJ-ROUND-MODE* "0.5")
     (setq step (* 2.0 val) n (fix step))
     (if (> (- step n) 1e-4) (* 0.5 (1+ n)) (* 0.5 n)))
    (T (* 0.1 (fix (+ (* 10.0 val) 0.5))))
  )
)

(defun qj:delete-cable-by-id (cid / ss n i e kv cnt)
  (setq cnt 0)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (and (member (qj:assoc-get "KIND" kv "") '("CABLE" "VDROP"))
                 (= (strcase (qj:assoc-get "CID" kv "")) (strcase cid)))
          (progn (entdel e) (setq cnt (1+ cnt)))
        )
        (setq i (1+ i))
      )
    )
  )
  cnt
)

;; 完整路由一条电缆并写入 DWG (支持桥架/电缆沟/电缆井/埋管/竖井/正交引出 + BFS 精准断口定位!)
(defun qj:route-and-draw-cable (graph cid from-tag to-tag cab-sys spec cnt od via-vlist avoid-ids locked-flag
                                / gnodes adj eq-vmap scene rv-lim feq teq fv tv waypoints full-edges i w1 w2 seg-e ok
                                  l-tray l-trench l-pipe l-vert l-drop l-well l-term-f l-term-t l-net l-single l-total
                                  rids prev-rid ed mode rid pts chains cur-chain pt-it
                                  path-str c-ents seg-idx seg-n kv ent fkv tkv diag-f diag-t drop-rec
                                  reach-f reach-t phys-f brk ch dp)
  (setq gnodes  (nth 0 graph)
        adj     (nth 1 graph)
        eq-vmap (nth 2 graph)
        scene   (nth 3 graph)
        rv-lim  (nth 4 graph)
        feq     (assoc (strcase from-tag) eq-vmap)
        teq     (assoc (strcase to-tag)   eq-vmap))
  (if (or (null feq) (null teq))
    (progn
      (princ (strcat "\n[跳过] 未在图上找到设备: "
                     (if (null feq) from-tag "") " " (if (null teq) to-tag "")))
      nil
    )
    (progn
      (setq fv (nth 1 feq) tv (nth 1 teq)
            fkv (nth 2 (nth 2 feq)) tkv (nth 2 (nth 2 teq)))
      (setq waypoints (append (list fv) via-vlist (list tv))
            full-edges nil ok T i 0)
      (while (and ok (< i (1- (length waypoints))))
        (setq w1 (nth i waypoints) w2 (nth (1+ i) waypoints))
        (setq seg-e (qj:dijkstra-single gnodes adj w1 w2 cab-sys avoid-ids rv-lim))
        (if (null seg-e) (setq ok nil) (setq full-edges (append full-edges seg-e)))
        (setq i (1+ i))
      )
      (if (not ok)
        (progn
          ;; BFS 精准诊断失败原因并在 QJ_CHECK 标出确切断口/系统阻断点!
          (setq diag-f  (qj:nearest-route-dist-for-eq (nth 2 feq) scene cab-sys)
                diag-t  (qj:nearest-route-dist-for-eq (nth 2 teq) scene cab-sys)
                reach-f (qj:bfs-reachable adj fv cab-sys rv-lim)
                reach-t (qj:bfs-reachable adj tv cab-sys rv-lim)
                phys-f  (qj:bfs-reachable adj fv nil rv-lim))
          (princ (strcat "\n[无法连通] 电缆 " cid " (" from-tag " -> " to-tag ", 系统=" cab-sys "):"))
          (cond
            ((<= (length reach-f) 1)
             (princ (strcat "\n  原因: 起点 [" from-tag "] 未接入任何 [" cab-sys "] 兼容路由！最近兼容路由("
                            (nth 2 diag-f) ") 距外框 " (qj:fmt (* 0.001 (nth 0 diag-f)) 2)
                            " m (阈值 " (qj:fmt (* 0.001 *QJ-ATTACH-TOL*) 2) " m)。"))
             (qj:draw-circle (nth 3 (nth 2 feq)) (* 4.0 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
             (if (nth 1 diag-f) (qj:draw-line (nth 3 (nth 2 feq)) (nth 1 diag-f) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))))
            ((<= (length reach-t) 1)
             (princ (strcat "\n  原因: 终点 [" to-tag "] 未接入任何 [" cab-sys "] 兼容路由！最近兼容路由("
                            (nth 2 diag-t) ") 距外框 " (qj:fmt (* 0.001 (nth 0 diag-t)) 2)
                            " m (阈值 " (qj:fmt (* 0.001 *QJ-ATTACH-TOL*) 2) " m)。"))
             (qj:draw-circle (nth 3 (nth 2 teq)) (* 4.0 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
             (if (nth 1 diag-t) (qj:draw-line (nth 3 (nth 2 teq)) (nth 1 diag-t) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))))
            ((member tv phys-f)
             (princ (strcat "\n  原因: 物理路由已连通，但被【强弱电系统隔离】阻断！沿途有桥架/埋管不是 [" cab-sys "] 或 [ALL] 系统。"))
             (princ "\n  建议: 用 QJEDIT 检查并统一沿途路由系统类别，或在 QJSET 关闭严格系统隔离。"))
            (T
             (setq brk (qj:find-closest-break gnodes reach-f reach-t rv-lim))
             (if brk
               (progn
                 (princ (strcat "\n  原因: 中间路由存在物理断口！两段路由最近断口相距 "
                                (qj:fmt (* 0.001 (nth 0 brk)) 2) " m (标高 "
                                (qj:fmt-el (nth 3 brk)) " vs " (qj:fmt-el (nth 4 brk)) ")，已在图面红圈标出！"))
                 (qj:draw-circle (nth 1 brk) (* 3.5 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
                 (qj:draw-circle (nth 2 brk) (* 3.5 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
                 (qj:draw-line (nth 1 brk) (nth 2 brk) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
                 (qj:draw-mtext (list (* 0.5 (+ (car (nth 1 brk)) (car (nth 2 brk))))
                                      (+ (* 0.5 (+ (cadr (nth 1 brk)) (cadr (nth 2 brk)))) (* 1.5 *QJ-TXT-H*)))
                                (strcat "断口:" (qj:fmt (* 0.001 (nth 0 brk)) 2) "m")
                                (* 0.9 *QJ-TXT-H*) 0.0 "QJ_CHECK" 1 8 (list (cons "KIND" "TRACE_GFX")))
               )
               (princ "\n  原因: 起止设备位于互不连通的两张子网 (如跨楼层未配对相同 PORTAL 竖井)，请运行 QJCHECK 查看。")
             ))
          )
          nil
        )
        (progn
          (setq l-tray 0.0 l-trench 0.0 l-pipe 0.0 l-vert 0.0 l-drop 0.0 l-well 0.0
                rids nil prev-rid "" chains nil cur-chain nil drop-rec nil)
          (foreach ed full-edges
            (setq mode (nth 1 ed) rid (nth 2 ed) pts (nth 7 ed))
            (cond
              ((= mode "TRAY")   (setq l-tray   (+ l-tray   (nth 4 ed))))
              ((= mode "TRENCH") (setq l-trench (+ l-trench (nth 4 ed))))
              ((= mode "PIPE")   (setq l-pipe   (+ l-pipe   (nth 4 ed))))
              ((= mode "ATTACH")
               (setq l-drop (+ l-drop (nth 4 ed)))
               (if (and pts (> (nth 4 ed) 0.15)) (setq drop-rec (cons pts drop-rec))))
              ((= mode "WELL")   (setq l-pipe   (+ l-pipe   (nth 4 ed))))
            )
            (setq l-vert (+ l-vert (nth 5 ed))
                  l-well (+ l-well (nth 6 ed)))
            (if (and (/= rid "") (/= rid "VERT") (/= rid "JUNC") (/= rid prev-rid) (not (qj:str-find rid "DROP-")))
              (setq rids (cons rid rids) prev-rid rid)
            )
            ;; 组装连续 2D 折线 (支持 3 点正交 L 形引出段与跨楼层断链!)
            (if (null pts)
              (if (>= (length cur-chain) 2)
                (setq chains (cons cur-chain chains) cur-chain nil)
                (setq cur-chain nil)
              )
              (progn
                (if (null cur-chain)
                  (setq cur-chain pts)
                  (if (< (qj:dist2d (last cur-chain) (car pts)) (+ *QJ-SNAP-TOL* 250.0))
                    (foreach pt-it (cdr pts)
                      (if (> (qj:dist2d (last cur-chain) pt-it) 1.0)
                        (setq cur-chain (append cur-chain (list pt-it)))
                      )
                    )
                    (progn
                      (if (>= (length cur-chain) 2) (setq chains (cons cur-chain chains)))
                      (setq cur-chain pts)
                    )
                  )
                )
              )
            )
          )
          (if (>= (length cur-chain) 2) (setq chains (cons cur-chain chains)))
          (setq chains (reverse chains) rids (reverse rids))

          (setq l-term-f (+ (qj:parse-real (qj:assoc-get "RESERVE" fkv "1.5") 1.5) *QJ-TERM-HEAD*)
                l-term-t (+ (qj:parse-real (qj:assoc-get "RESERVE" tkv "1.5") 1.5) *QJ-TERM-HEAD*)
                l-net    (+ l-tray l-trench l-pipe l-vert l-drop l-well l-term-f l-term-t)
                l-single (qj:apply-round (* l-net *QJ-K-WAVE*))
                l-total  (* (float cnt) l-single)
                path-str (qj:join (append (list from-tag) rids (list to-tag)) "->"))

          (qj:delete-cable-by-id cid)
          (setq c-ents nil seg-n (max 1 (length chains)) seg-idx 1)
          (foreach ch chains
            (setq kv (list (cons "KIND" "CABLE")
                           (cons "CID" cid)
                           (cons "MASTER" (if (= seg-idx 1) "1" "0"))
                           (cons "SEG" (strcat (itoa seg-idx) "/" (itoa seg-n)))
                           (cons "FROM" from-tag)
                           (cons "TO" to-tag)
                           (cons "SYS" cab-sys)
                           (cons "SPEC" spec)
                           (cons "CNT" (itoa cnt))
                           (cons "OD" (qj:fmt od 1))
                           (cons "LTRAY" (qj:fmt l-tray 2))
                           (cons "LTRENCH" (qj:fmt l-trench 2))
                           (cons "LPIPE" (qj:fmt l-pipe 2))
                           (cons "LVERT" (qj:fmt l-vert 2))
                           (cons "LDROP" (qj:fmt l-drop 2))
                           (cons "LTERM" (qj:fmt (+ l-term-f l-term-t) 2))
                           (cons "LWELL" (qj:fmt l-well 2))
                           (cons "KWAVE" (qj:fmt *QJ-K-WAVE* 3))
                           (cons "LSINGLE" (qj:fmt l-single 2))
                           (cons "LTOTAL" (qj:fmt l-total 2))
                           (cons "RIDS" (qj:join rids ","))
                           (cons "PATH" path-str)
                           (cons "LOCKED" (if locked-flag "1" "0"))))
            (setq ent (qj:draw-lwpoly ch nil (* 0.35 *QJ-SCALE*) "QJ_CABLE" (qj:sys-color cab-sys) kv))
            (if ent (setq c-ents (cons ent c-ents)))
            (setq seg-idx (1+ seg-idx))
          )
          ;; 记录虚拟引出段坐标到独立轻量标记 (供 QJMATDROP 一键转实管)
          (foreach dp drop-rec
            (qj:draw-lwpoly dp nil 0.0 "QJ_CABLE" 8
                            (list (cons "KIND" "VDROP") (cons "CID" cid) (cons "SYS" cab-sys)))
          )
          (list (cons "CID" cid) (cons "FROM" from-tag) (cons "TO" to-tag)
                (cons "SYS" cab-sys) (cons "SPEC" spec) (cons "CNT" cnt) (cons "OD" od)
                (cons "LTRAY" l-tray) (cons "LTRENCH" l-trench) (cons "LPIPE" l-pipe)
                (cons "LVERT" l-vert) (cons "LDROP" l-drop)
                (cons "LTERM" (+ l-term-f l-term-t)) (cons "LWELL" l-well)
                (cons "LSINGLE" l-single) (cons "LTOTAL" l-total)
                (cons "PATH" path-str) (cons "ENTS" (reverse c-ents)))
        )
      )
    )
  )
)

(defun qj:highlight-cable (cid / ss n i e kv pts master-kv cnt)
  (qj:delete-by-kind "TRACE_GFX")
  (setq master-kv nil cnt 0)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (and (= (qj:assoc-get "KIND" kv "") "CABLE")
                 (= (strcase (qj:assoc-get "CID" kv "")) (strcase cid)))
          (progn
            (if (= (qj:assoc-get "MASTER" kv "1") "1") (setq master-kv kv))
            (setq pts (qj:get-ent-pts e))
            (if (>= (length pts) 2)
              (progn
                (qj:move-ents-to-top
                  (list
                    (qj:draw-lwpoly pts nil (* 1.2 *QJ-SCALE*) "QJ_CHECK" 1
                                    (list (cons "KIND" "TRACE_GFX") (cons "CID" cid)))
                    (qj:draw-circle (car pts) (* 1.6 *QJ-SCALE*) "QJ_CHECK" 3 (list (cons "KIND" "TRACE_GFX")))
                    (qj:draw-circle (last pts) (* 1.6 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
                  )
                )
                (setq cnt (1+ cnt))
              )
            )
          )
        )
        (setq i (1+ i))
      )
    )
  )
  (if master-kv
    (progn
      (princ "\n=====================================================================")
      (princ (strcat "\n[路径巡检] 电缆 " (qj:assoc-get "CID" master-kv "")
                     " | " (qj:assoc-get "FROM" master-kv "") " -> " (qj:assoc-get "TO" master-kv "")
                     " | 规格: " (qj:assoc-get "CNT" master-kv "1") "x(" (qj:assoc-get "SPEC" master-kv "") ")"
                     (if (= (qj:assoc-get "LOCKED" master-kv "0") "1") " [已锁定]" "")))
      (princ (strcat "\n  桥架: " (qj:assoc-get "LTRAY" master-kv "0") " m"
                     " | 电缆沟: " (qj:assoc-get "LTRENCH" master-kv "0") " m"
                     " | 埋管: " (qj:assoc-get "LPIPE" master-kv "0") " m"
                     " | 垂直高差: " (qj:assoc-get "LVERT" master-kv "0") " m"
                     " | 引出: " (qj:assoc-get "LDROP" master-kv "0") " m"))
      (princ (strcat "\n  端头预留: " (qj:assoc-get "LTERM" master-kv "0") " m"
                     " | 过井盘留: " (qj:assoc-get "LWELL" master-kv "0") " m"
                     " | 波形系数: " (qj:assoc-get "KWAVE" master-kv "1.025")))
      (princ (strcat "\n  >> 单根工程长: " (qj:assoc-get "LSINGLE" master-kv "0") " m"
                     "  |  合计总长: " (qj:assoc-get "LTOTAL" master-kv "0") " m"))
      (princ (strcat "\n  >> 途径路由: " (qj:assoc-get "PATH" master-kv "")))
      (princ "\n=====================================================================")
    )
  )
  cnt
)


;;; ============================================================================
;;; 9. CAD 统计表格绘制与 JSON (v1.1) / CSV 导出引擎
;;; ============================================================================

(defun qj:collect-master-cables (scene / res it kv)
  (setq res nil)
  (foreach it (qj:assoc-get "CABLES" scene nil)
    (setq kv (nth 2 it))
    (if (= (qj:assoc-get "MASTER" kv "1") "1") (setq res (cons kv res)))
  )
  (qj:merge-sort res (function (lambda (a b) (< (qj:assoc-get "CID" a "") (qj:assoc-get "CID" b "")))))
)

(defun qj:draw-cad-table (ins-pt title headers col-ws rows txt-h / total-w row-h hdr-h cur-y x0 x1 r c cell tx ty cw)
  (setq total-w 0.0)
  (foreach cw col-ws (setq total-w (+ total-w cw)))
  (setq row-h (* 2.2 txt-h) hdr-h (* 2.8 txt-h) x0 (car ins-pt) cur-y (cadr ins-pt))
  (qj:draw-lwpoly
    (list (list x0 cur-y) (list (+ x0 total-w) cur-y)
          (list (+ x0 total-w) (- cur-y hdr-h)) (list x0 (- cur-y hdr-h)))
    T (* 0.06 txt-h) "QJ_TABLE" 7 (list (cons "KIND" "TABLE_GFX")))
  (qj:draw-mtext (list (+ x0 (* 0.5 total-w)) (- cur-y (* 0.5 hdr-h)))
                 title (* 1.25 txt-h) 0.0 "QJ_TABLE" 2 5 (list (cons "KIND" "TABLE_GFX")))
  (setq cur-y (- cur-y hdr-h))
  (foreach r (cons headers rows)
    (qj:draw-line (list x0 (- cur-y row-h)) (list (+ x0 total-w) (- cur-y row-h))
                  "QJ_TABLE" 7 (list (cons "KIND" "TABLE_GFX")))
    (setq x1 x0 c 0)
    (foreach cw col-ws
      (qj:draw-line (list x1 cur-y) (list x1 (- cur-y row-h))
                    "QJ_TABLE" 7 (list (cons "KIND" "TABLE_GFX")))
      (setq cell (if (< c (length r)) (nth c r) ""))
      (setq tx (+ x1 (* 0.5 cw)) ty (- cur-y (* 0.5 row-h)))
      (qj:draw-mtext (list tx ty) cell txt-h 0.0 "QJ_TABLE"
                     (if (= r headers) 3 7) 5 (list (cons "KIND" "TABLE_GFX")))
      (setq x1 (+ x1 cw) c (1+ c))
    )
    (qj:draw-line (list (+ x0 total-w) cur-y) (list (+ x0 total-w) (- cur-y row-h))
                  "QJ_TABLE" 7 (list (cons "KIND" "TABLE_GFX")))
    (setq cur-y (- cur-y row-h))
  )
  (princ (strcat "\n[完成] 已绘制 CAD 表格: " title " (共 " (itoa (length rows)) " 行数据)"))
)

;; 根据电缆占用总截面推荐下一档安全标准桥架规格 (强电目标<=35%, 弱电<=45%)
(defun qj:recommend-tray-size (used-area sys cur-w cur-h / tgt found sz sw sh pct best)
  (setq tgt (if (= (strcase sys) "C") 45.0 35.0)
        found nil best nil)
  (foreach sz *QJ-TRAY-STD-SIZES*
    (if (null found)
      (progn
        (setq sw (car sz) sh (cadr sz)
              pct (* 100.0 (/ used-area (max 1.0 (* sw sh)))))
        (if (and (>= sw cur-w) (>= sh cur-h) (<= pct tgt))
          (setq found (list sw sh pct))
        )
        (setq best (list sw sh pct))
      )
    )
  )
  (if found found (if best best (list 1000.0 200.0 (* 100.0 (/ used-area 200000.0)))))
)

;; 查找标准管径估算内径 (mm)
(defun qj:pipe-inner-dia (dn / it)
  (setq it (assoc (float dn) *QJ-DN-INNER*))
  (if it (cdr it) (* 0.92 (float dn)))
)

;; 根据管内电缆截面积与最大单根外径反推推荐标准管径 DN (满足 <=40% 且单根 D_in >= 1.5*OD)
(defun qj:recommend-pipe-dn (used-area max-od pcnt cur-dn / found dn din area pct-per ok best)
  (setq found nil best nil)
  (foreach dn *QJ-DN-LIST*
    (if (null found)
      (progn
        (setq din  (qj:pipe-inner-dia dn)
              area (* (float (max 1 pcnt)) 0.785398 din din)
              pct-per (* 100.0 (/ used-area (max 1.0 area)))
              ok (and (<= pct-per 40.0) (>= din (* 1.5 max-od))))
        (if (and (>= dn cur-dn) ok)
          (setq found (list dn pct-per))
        )
        (setq best (list dn pct-per))
      )
    )
  )
  (if found found (if best best (list 200.0 0.0)))
)

;; 精准统计埋管多段线的等效弯头个数 (自动合并圆角采样弧段，1个90°圆角计为1弯!)
(defun qj:poly-bend-count (pts / n i p0 p1 p2 u1 u2 dot crs ang acc sgn bends)
  (setq n (length pts) bends 0 acc 0.0 sgn 0 i 1)
  (while (< i (1- n))
    (setq p0 (nth (1- i) pts) p1 (nth i pts) p2 (nth (1+ i) pts))
    (if (and (> (qj:dist2d p0 p1) 1.0) (> (qj:dist2d p1 p2) 1.0))
      (progn
        (setq u1  (qj:vnorm (qj:vsub p1 p0))
              u2  (qj:vnorm (qj:vsub p2 p1))
              dot (max -1.0 (min 1.0 (qj:vdot u1 u2)))
              crs (qj:vcross u1 u2)
              ang (atan (abs crs) dot))
        (if (> ang 0.035) ;; > 2 deg
          (progn
            (if (or (= sgn 0) (and (> crs 0.0) (> sgn 0)) (and (< crs 0.0) (< sgn 0)))
              (setq acc (+ acc ang) sgn (if (>= crs 0.0) 1 -1))
              (progn
                (if (>= acc 0.436) (setq bends (+ bends (max 1 (fix (/ (+ acc 0.785) 1.5708))))))
                (setq acc ang sgn (if (>= crs 0.0) 1 -1))
              )
            )
          )
          (progn
            (if (>= acc 0.436) (setq bends (+ bends (max 1 (fix (/ (+ acc 0.785) 1.5708))))))
            (setq acc 0.0 sgn 0)
          )
        )
      )
    )
    (setq i (1+ i))
  )
  (if (>= acc 0.436) (setq bends (+ bends (max 1 (fix (/ (+ acc 0.785) 1.5708))))))
  bends
)

;; GB 50217 埋管无过线盒最大允许长度 (m): 0弯<=30m, 1弯<=20m, 2弯<=15m, >=3弯<=8m
(defun qj:pipe-max-len-by-bends (bends)
  (cond
    ((<= bends 0) 30.0)
    ((=  bends 1) 20.0)
    ((=  bends 2) 15.0)
    (T 8.0)
  )
)

;; 桥架填充率计算 (含限值、状态 OK/WARN/OVER 及推荐扩容规格)
;; 返回每项: (list tid cnt used cap pct sys ent w h lim-pct status rec-size)
(defun qj:calc-tray-fills (scene / cables trays res it kv tid w h cap used cnt ckv rids od n-c pct sys lim-pct st rec)
  (setq cables (qj:collect-master-cables scene)
        trays  (qj:assoc-get "TRAYS" scene nil)
        res    nil)
  (foreach it trays
    (setq kv  (nth 2 it) tid (qj:assoc-get "ID" kv "")
          sys (strcase (qj:assoc-get "SYS" kv "P"))
          w   (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
          h   (qj:parse-real (qj:assoc-get "H" kv "150") 150.0)
          cap (max 1.0 (* w h)) used 0.0 cnt 0)
    (foreach ckv cables
      (setq rids (qj:split (qj:assoc-get "RIDS" ckv "") ","))
      (if (member tid rids)
        (progn
          (setq od  (qj:parse-real (qj:assoc-get "OD" ckv "20.0") 20.0)
                n-c (qj:parse-int  (qj:assoc-get "CNT" ckv "1") 1))
          (setq used (+ used (* (float n-c) 0.785398 od od)) cnt (+ cnt n-c))
        )
      )
    )
    (setq pct     (* 100.0 (/ used cap))
          lim-pct (if (= sys "C") 50.0 40.0)
          st      (cond ((> pct lim-pct) "OVER")
                        ((>= pct (* 0.75 lim-pct)) "WARN")
                        (T "OK"))
          rec     (if (= st "OVER") (qj:recommend-tray-size used sys w h) (list w h pct)))
    (setq res (cons (list tid cnt used cap pct sys (nth 1 it) w h lim-pct st rec) res))
  )
  (reverse res)
)

;; 埋管穿管率、单根 1.5D 校核与弯头/无过线盒长度规范校核
;; 返回每项: (list pid ent kv cnt-cab used-area pipe-area pct max-od din pcnt len-m bends max-len status rec-dn)
(defun qj:calc-pipe-fills (scene / cables pipes res it kv pts pid dn pcnt din area used cnt max-od
                                   ckv rids od n-c pct len-m bends max-len st rec)
  (setq cables (qj:collect-master-cables scene)
        pipes  (qj:assoc-get "PIPES" scene nil)
        res    nil)
  (foreach it pipes
    (setq kv    (nth 2 it) pts (nth 3 it)
          pid   (qj:assoc-get "ID" kv "")
          dn    (qj:parse-real (qj:assoc-get "DN" kv "50") 50.0)
          pcnt  (max 1 (qj:parse-int (qj:assoc-get "CNT" kv "1") 1))
          din   (qj:pipe-inner-dia dn)
          area  (max 1.0 (* (float pcnt) 0.785398 din din))
          used  0.0 cnt 0 max-od 0.0)
    (foreach ckv cables
      (setq rids (qj:split (qj:assoc-get "RIDS" ckv "") ","))
      (if (member pid rids)
        (progn
          (setq od  (qj:parse-real (qj:assoc-get "OD" ckv "20.0") 20.0)
                n-c (qj:parse-int  (qj:assoc-get "CNT" ckv "1") 1))
          (setq used (+ used (* (float n-c) 0.785398 od od))
                cnt  (+ cnt n-c))
          (if (> od max-od) (setq max-od od))
        )
      )
    )
    (setq pct     (* 100.0 (/ used area))
          len-m   (* 0.001 (qj:poly-total-len pts))
          bends   (qj:poly-bend-count pts)
          max-len (qj:pipe-max-len-by-bends bends)
          st      (cond ((> pct 40.0) "OVER_FILL")
                        ((and (> cnt 0) (< din (* 1.5 max-od))) "OVER_DIA")
                        ((> len-m max-len) "OVER_BEND")
                        ((>= pct 30.0) "WARN")
                        (T "OK"))
          rec     (if (member st '("OVER_FILL" "OVER_DIA"))
                    (qj:recommend-pipe-dn used max-od pcnt dn)
                    (list dn pct)))
    (setq res (cons (list pid (nth 1 it) kv cnt used area pct max-od din pcnt len-m bends max-len st rec) res))
  )
  (reverse res)
)

;; 执行一键自动扩容超载桥架 & 反推升级超载埋管管径 (供 QJUPGRADE / QJHEAT 调用)
(defun qj:do-auto-upgrade (/ scene fills pfills up-t up-p f ent kv rec new-w new-h new-kv p new-dn)
  (setq scene  (qj:scan-scene)
        fills  (qj:calc-tray-fills scene)
        pfills (qj:calc-pipe-fills scene)
        up-t   0 up-p 0)
  (foreach f fills
    (if (= (nth 10 f) "OVER")
      (progn
        (setq ent   (nth 6 f)
              kv    (qj:read-kv ent)
              rec   (nth 11 f)
              new-w (car rec) new-h (cadr rec))
        (if (or (> new-w (nth 7 f)) (> new-h (nth 8 f)))
          (progn
            (setq new-kv (qj:assoc-set "W" (qj:fmt new-w 0) (qj:assoc-set "H" (qj:fmt new-h 0) kv)))
            (qj:write-kv ent new-kv)
            (qj:refresh-ent-label ent)
            (setq up-t (1+ up-t))
            (princ (strcat "\n  [桥架扩容] " (nth 0 f) ": "
                           (qj:fmt (nth 7 f) 0) "x" (qj:fmt (nth 8 f) 0) " (" (qj:fmt (nth 4 f) 1) "%) -> "
                           (qj:fmt new-w 0) "x" (qj:fmt new-h 0) " (" (qj:fmt (nth 2 rec) 1) "%)"))
          )
        )
      )
    )
  )
  (if (> up-t 0) (qj:rebuild-all-corridor-gfx))
  (foreach p pfills
    (if (member (nth 13 p) '("OVER_FILL" "OVER_DIA"))
      (progn
        (setq ent    (nth 1 p)
              kv     (qj:read-kv ent)
              rec    (nth 14 p)
              new-dn (car rec))
        (if (> new-dn (qj:parse-real (qj:assoc-get "DN" kv "50") 50.0))
          (progn
            (setq new-kv (qj:assoc-set "DN" (qj:fmt new-dn 0) kv))
            (qj:write-kv ent new-kv)
            (qj:refresh-ent-label ent)
            (setq up-p (1+ up-p))
            (princ (strcat "\n  [埋管升档] " (nth 0 p) ": DN"
                           (qj:assoc-get "DN" kv "50") " (" (qj:fmt (nth 6 p) 1) "%) -> DN"
                           (qj:fmt new-dn 0) " (" (qj:fmt (cadr rec) 1) "%)"))
          )
        )
      )
    )
  )
  (princ (strcat "\n[一键扩容完成] 桥架扩容: " (itoa up-t) " 段 | 埋管升档: " (itoa up-p) " 段。"))
  (list up-t up-p)
)

;; 辅助: 2D 点表序列化为 JSON 数组 [[x1,y1],[x2,y2]]
(defun qj:pts-to-json (pts / out first p)
  (setq out "[" first T)
  (foreach p pts
    (if first (setq first nil) (setq out (strcat out ",")))
    (setq out (strcat out "[" (qj:fmt (car p) 1) "," (qj:fmt (cadr p) 1) "]"))
  )
  (strcat out "]")
)

;; 导出完整 v1.2 JSON 拓扑快照 (含折线坐标、节点、配置与实时校核，供 macOS 伴生面板直接读取!) + CSV
(defun qj:export-snapshot (/ scene dir base json-path csv-path fp first it kv pts p cables fills pfills f pf rec)
  (setq scene  (qj:scan-scene)
        fills  (qj:calc-tray-fills scene)
        pfills (qj:calc-pipe-fills scene)
        dir    (getvar "DWGPREFIX")
        base   (getvar "DWGNAME"))
  (if (or (null dir) (= dir "")) (setq dir "/tmp/"))
  (if (qj:ends-with-ci base ".DWG") (setq base (substr base 1 (- (strlen base) 4))))
  (setq json-path (strcat dir base "_qj_snapshot.json")
        csv-path  (strcat dir base "_qj_cables.csv"))

  (setq fp (open json-path "w"))
  (if fp
    (progn
      (write-line "{" fp)
      (write-line "  \"schema_version\": \"1.2\"," fp)
      (write-line (strcat "  \"plugin_version\": \"" *QJ-VERSION* "\",") fp)
      (write-line (strcat "  \"dwg_dir\": \"" (qj:json-esc dir) "\",") fp)
      (write-line (strcat "  \"dwg_base\": \"" (qj:json-esc base) "\",") fp)
      (write-line "  \"unit\": \"mm\"," fp)
      (write-line (strcat "  \"k_wave\": " (qj:fmt *QJ-K-WAVE* 3) ",") fp)
      (write-line (strcat "  \"settings\": {\"snap_tol\":" (qj:fmt *QJ-SNAP-TOL* 1)
                          ",\"attach_tol\":" (qj:fmt *QJ-ATTACH-TOL* 1)
                          ",\"el_tol\":" (qj:fmt *QJ-EL-TOL* 3)
                          ",\"strict_sys\":" (if *QJ-STRICT-SYS* "true" "false")
                          ",\"k_wave\":" (qj:fmt *QJ-K-WAVE* 3)
                          ",\"round_mode\":\"" *QJ-ROUND-MODE* "\""
                          ",\"term_head\":" (qj:fmt *QJ-TERM-HEAD* 2)
                          ",\"pipe_weight\":" (qj:fmt *QJ-PIPE-WEIGHT* 2)
                          ",\"trench_wt\":" (qj:fmt *QJ-TRENCH-WT* 2)
                          ",\"drop_weight\":" (qj:fmt *QJ-DROP-WEIGHT* 2) "},") fp)

      (write-line "  \"trays\": [" fp)
      (setq first T)
      (foreach it (qj:assoc-get "TRAYS" scene nil)
        (setq kv (nth 2 it) pts (nth 3 it))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"id\":\"" (qj:json-esc (qj:assoc-get "ID" kv ""))
                       "\",\"sys\":\"" (qj:json-esc (qj:assoc-get "SYS" kv "P"))
                       "\",\"ttype\":\"" (qj:json-esc (qj:assoc-get "TTYPE" kv "CT"))
                       "\",\"w\":" (qj:assoc-get "W" kv "300")
                       ",\"h\":" (qj:assoc-get "H" kv "150")
                       ",\"el1\":" (qj:assoc-get "EL1" kv "3.60")
                       ",\"el2\":" (qj:assoc-get "EL2" kv "3.60")
                       ",\"len_m\":" (qj:fmt (* 0.001 (qj:poly-total-len pts)) 3)
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "1F"))
                       "\",\"pts\":" (qj:pts-to-json pts) "}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"trenches\": [" fp)
      (setq first T)
      (foreach it (qj:assoc-get "TRENCHS" scene nil)
        (setq kv (nth 2 it) pts (nth 3 it))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"id\":\"" (qj:json-esc (qj:assoc-get "ID" kv ""))
                       "\",\"sys\":\"" (qj:json-esc (qj:assoc-get "SYS" kv "ALL"))
                       "\",\"w\":" (qj:assoc-get "W" kv "600")
                       ",\"h\":" (qj:assoc-get "H" kv "800")
                       ",\"tiers\":" (qj:assoc-get "TIERS" kv "2")
                       ",\"el1\":" (qj:assoc-get "EL1" kv "-0.80")
                       ",\"el2\":" (qj:assoc-get "EL2" kv "-0.80")
                       ",\"len_m\":" (qj:fmt (* 0.001 (qj:poly-total-len pts)) 3)
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "OUT"))
                       "\",\"pts\":" (qj:pts-to-json pts) "}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"wells\": [" fp)
      (setq first T)
      (foreach it (qj:assoc-get "WELLS" scene nil)
        (setq kv (nth 2 it) p (nth 3 it))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"id\":\"" (qj:json-esc (qj:assoc-get "ID" kv ""))
                       "\",\"sys\":\"" (qj:json-esc (qj:assoc-get "SYS" kv "ALL"))
                       "\",\"w\":" (qj:assoc-get "WW" kv "1200")
                       ",\"l\":" (qj:assoc-get "WL" kv "1200")
                       ",\"h\":" (qj:assoc-get "WH" kv "1400")
                       ",\"el\":" (qj:assoc-get "EL" kv "-1.20")
                       ",\"extra\":" (qj:assoc-get "EXTRA" kv "1.50")
                       ",\"x\":" (qj:fmt (car p) 1) ",\"y\":" (qj:fmt (cadr p) 1)
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "OUT")) "\"}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"pipes\": [" fp)
      (setq first T)
      (foreach it (qj:assoc-get "PIPES" scene nil)
        (setq kv (nth 2 it) pts (nth 3 it))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"id\":\"" (qj:json-esc (qj:assoc-get "ID" kv ""))
                       "\",\"sys\":\"" (qj:json-esc (qj:assoc-get "SYS" kv "P"))
                       "\",\"mat\":\"" (qj:json-esc (qj:assoc-get "MAT" kv "SC"))
                       "\",\"dn\":" (qj:assoc-get "DN" kv "50")
                       ",\"cnt\":" (qj:assoc-get "CNT" kv "1")
                       ",\"lay\":\"" (qj:json-esc (qj:assoc-get "LAY" kv "FC"))
                       "\",\"el1\":" (qj:assoc-get "EL1" kv "-0.10")
                       ",\"el2\":" (qj:assoc-get "EL2" kv "-0.10")
                       ",\"len_m\":" (qj:fmt (* 0.001 (qj:poly-total-len pts)) 3)
                       ",\"bends\":" (itoa (qj:poly-bend-count pts))
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "1F"))
                       "\",\"pts\":" (qj:pts-to-json pts) "}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"nodes\": [" fp)
      (setq first T)
      (foreach it (qj:assoc-get "NODES" scene nil)
        (setq kv (nth 2 it) p (nth 3 it))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"id\":\"" (qj:json-esc (qj:assoc-get "ID" kv ""))
                       "\",\"ntype\":\"" (qj:json-esc (qj:assoc-get "NTYPE" kv "RISER"))
                       "\",\"portal\":\"" (qj:json-esc (qj:assoc-get "PORTAL" kv ""))
                       "\",\"sys\":\"" (qj:json-esc (qj:assoc-get "SYS" kv "ALL"))
                       "\",\"el1\":" (qj:assoc-get "EL" kv "3.60")
                       ",\"el2\":" (qj:assoc-get "EL2" kv (qj:assoc-get "EL" kv "3.60"))
                       ",\"extra\":" (qj:assoc-get "EXTRA" kv "0.0")
                       ",\"x\":" (qj:fmt (car p) 1) ",\"y\":" (qj:fmt (cadr p) 1)
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "1F")) "\"}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"equipment\": [" fp)
      (setq first T)
      (foreach it (qj:assoc-get "EQS" scene nil)
        (setq kv (nth 2 it) p (nth 3 it))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"tag\":\"" (qj:json-esc (qj:assoc-get "TAG" kv ""))
                       "\",\"eqtype\":\"" (qj:json-esc (qj:assoc-get "EQTYPE" kv "AP"))
                       "\",\"el\":" (qj:assoc-get "EL" kv "0.00")
                       ",\"reserve\":" (qj:assoc-get "RESERVE" kv "1.50")
                       ",\"w\":" (qj:assoc-get "W" kv "500") ",\"d\":" (qj:assoc-get "D" kv "400")
                       ",\"x\":" (qj:fmt (car p) 1) ",\"y\":" (qj:fmt (cadr p) 1)
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "1F")) "\"}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"cables\": [" fp)
      (setq first T cables (qj:collect-master-cables scene))
      (foreach kv cables
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"cid\":\"" (qj:json-esc (qj:assoc-get "CID" kv ""))
                       "\",\"from\":\"" (qj:json-esc (qj:assoc-get "FROM" kv ""))
                       "\",\"to\":\"" (qj:json-esc (qj:assoc-get "TO" kv ""))
                       "\",\"sys\":\"" (qj:json-esc (qj:assoc-get "SYS" kv "P"))
                       "\",\"spec\":\"" (qj:json-esc (qj:assoc-get "SPEC" kv ""))
                       "\",\"cnt\":" (qj:assoc-get "CNT" kv "1")
                       ",\"od\":" (qj:assoc-get "OD" kv "20.0")
                       ",\"locked\":" (if (= (qj:assoc-get "LOCKED" kv "0") "1") "true" "false")
                       ",\"l_tray\":" (qj:assoc-get "LTRAY" kv "0")
                       ",\"l_trench\":" (qj:assoc-get "LTRENCH" kv "0")
                       ",\"l_pipe\":" (qj:assoc-get "LPIPE" kv "0")
                       ",\"l_vert\":" (qj:assoc-get "LVERT" kv "0")
                       ",\"l_drop\":" (qj:assoc-get "LDROP" kv "0")
                       ",\"l_term\":" (qj:assoc-get "LTERM" kv "0")
                       ",\"l_well\":" (qj:assoc-get "LWELL" kv "0")
                       ",\"l_single\":" (qj:assoc-get "LSINGLE" kv "0")
                       ",\"l_total\":" (qj:assoc-get "LTOTAL" kv "0")
                       ",\"rids\":\"" (qj:json-esc (qj:assoc-get "RIDS" kv ""))
                       "\",\"path\":\"" (qj:json-esc (qj:assoc-get "PATH" kv "")) "\"}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"tray_fills\": [" fp)
      (setq first T)
      (foreach f fills
        (setq rec (nth 11 f))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"id\":\"" (qj:json-esc (nth 0 f))
                       "\",\"cnt\":" (itoa (nth 1 f))
                       ",\"pct\":" (qj:fmt (nth 4 f) 2)
                       ",\"lim\":" (qj:fmt (nth 9 f) 0)
                       ",\"status\":\"" (nth 10 f)
                       "\",\"rec_w\":" (qj:fmt (car rec) 0)
                       ",\"rec_h\":" (qj:fmt (cadr rec) 0) "}") fp)
      )
      (write-line "\n  ]," fp)

      (write-line "  \"pipe_checks\": [" fp)
      (setq first T)
      (foreach pf pfills
        (setq rec (nth 14 pf))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"id\":\"" (qj:json-esc (nth 0 pf))
                       "\",\"cnt\":" (itoa (nth 3 pf))
                       ",\"pct\":" (qj:fmt (nth 6 pf) 2)
                       ",\"max_od\":" (qj:fmt (nth 7 pf) 1)
                       ",\"din\":" (qj:fmt (nth 8 pf) 1)
                       ",\"len_m\":" (qj:fmt (nth 10 pf) 2)
                       ",\"bends\":" (itoa (nth 11 pf))
                       ",\"max_len\":" (qj:fmt (nth 12 pf) 1)
                       ",\"status\":\"" (nth 13 pf)
                       "\",\"rec_dn\":" (qj:fmt (car rec) 0) "}") fp)
      )
      (write-line "\n  ]" fp)
      (write-line "}" fp)
      (close fp)
      (princ (strcat "\n[导出成功] JSON 拓扑快照 (v1.2): " json-path))
    )
  )

  (setq fp (open csv-path "w"))
  (if fp
    (progn
      (write-line "CableID,From,To,System,Spec,Count,OD_mm,L_Tray_m,L_Trench_m,L_Pipe_m,L_Vert_m,L_Drop_m,L_Term_m,L_Well_m,K_Wave,L_Single_m,L_Total_m,Route_Path" fp)
      (foreach kv cables
        (write-line
          (qj:join
            (list (qj:assoc-get "CID" kv "") (qj:assoc-get "FROM" kv "") (qj:assoc-get "TO" kv "")
                  (qj:assoc-get "SYS" kv "") (qj:assoc-get "SPEC" kv "") (qj:assoc-get "CNT" kv "1")
                  (qj:assoc-get "OD" kv "20") (qj:assoc-get "LTRAY" kv "0") (qj:assoc-get "LTRENCH" kv "0")
                  (qj:assoc-get "LPIPE" kv "0") (qj:assoc-get "LVERT" kv "0") (qj:assoc-get "LDROP" kv "0")
                  (qj:assoc-get "LTERM" kv "0") (qj:assoc-get "LWELL" kv "0") (qj:assoc-get "KWAVE" kv "1.025")
                  (qj:assoc-get "LSINGLE" kv "0") (qj:assoc-get "LTOTAL" kv "0") (qj:assoc-get "PATH" kv ""))
            ",")
          fp)
      )
      (close fp)
      (princ (strcat "\n[导出成功] 电缆工程量 CSV: " csv-path))
    )
  )
  json-path
)


;;; ============================================================================
;;; 10. 交互命令定义 (全部以 QJ 开头，连续高效绘图 + 实时吸附回显)
;;; ============================================================================

;; 辅助: 交互式连续采点 (支持实时吸附连通提示、预览与单步回退; 返回 pts / "Settings" / nil)
(defun qj:pick-poly-pts (start-prompt preview-col allow-set-p scene / pts p cur-p i cont hit)
  (setq pts nil cont T)
  (if allow-set-p (initget "Settings"))
  (setq p (getpoint start-prompt))
  (cond
    ((= p "Settings") (setq pts "Settings" cont nil))
    ((null p) (setq pts nil cont nil))
    (T
     (setq pts (list (qj:pt2d p)))
     (if (and scene (setq hit (qj:describe-snap p scene)))
       (princ (strcat "\n  [已吸附连通] 起点 -> " hit))
     ))
  )
  (while (and (listp pts) pts cont)
    (setq p (last pts))
    (initget "Undo")
    (setq cur-p (getpoint p "\n下一点 [回退(U)] <回车结束本段>: "))
    (cond
      ((null cur-p) (setq cont nil))
      ((= cur-p "Undo")
       (if (> (length pts) 1)
         (progn
           (setq pts (reverse (cdr (reverse pts))))
           (redraw)
           (setq i 0)
           (while (< i (1- (length pts)))
             (grdraw (nth i pts) (nth (1+ i) pts) preview-col 1)
             (setq i (1+ i))
           )
         )
         (progn
           (redraw)
           (setq pts nil)
           (if allow-set-p (initget "Settings"))
           (setq p (getpoint start-prompt))
           (cond
             ((= p "Settings") (setq pts "Settings" cont nil))
             ((null p) (setq pts nil cont nil))
             (T (setq pts (list (qj:pt2d p))))
           )
         )
       ))
      (T
       (if (> (qj:dist2d p cur-p) 1.0)
         (progn
           (grdraw p (qj:pt2d cur-p) preview-col 1)
           (setq pts (append pts (list (qj:pt2d cur-p))))
           (if (and scene (setq hit (qj:describe-snap cur-p scene)))
             (princ (strcat "\n  [已吸附连通] 当前点 -> " hit))
           )
         )
       ))
    )
  )
  (redraw)
  pts
)

;; 10.1 QJHELP — 命令行速查帮助
(defun c:QJHELP ()
  (princ "\n=====================================================================")
  (princ (strcat "\n  QJRouteMac (" *QJ-VERSION* ") — macOS AutoCAD 桥架/沟/井/埋管/敷设助手"))
  (princ "\n=====================================================================")
  (princ "\n  [初始化与设置]")
  (princ "\n    QJINIT     初始化 QJ_* 标准图层、线型与安全字体样式")
  (princ "\n    QJSET      全局参数 (比例/字高/标注侧偏倍距/设备边缘上桥阈值/正交引出)")
  (princ "\n  [桥架、电缆沟、电缆井与直接画埋管]")
  (princ "\n    QJTRAY     连续绘制双线桥架 (含100x100，自动三通/四通/立交避让，按S换规格)")
  (princ "\n    QJ2TRAY    普通直线/多段线一键转双线桥架")
  (princ "\n    QJTRENCH   连续绘制双线电缆沟 (含400x600/600x600，自动三通/四通/入井裁口)")
  (princ "\n    QJ2TRENCH  普通直线/多段线一键转双线电缆沟")
  (princ "\n    QJWELL     布置电缆井/手孔井 (宽x长x深可手改，井外壁自动连通并计盘留)")
  (princ "\n    QJPIPE     直接连续绘制圆角埋管 (画完回车接着画，按S随时换管径)")
  (princ "\n    QJPIPEQ    免弹窗极速直画埋管 (沿用上次规格立刻开画，按S改参数)")
  (princ "\n    QJ2PIPE    普通直线/多段线一键转智能埋管")
  (princ "\n    QJT2P      桥架/电缆沟引出转埋管至设备 (自动建转接点并计垂直高差)")
  (princ "\n    QJEDIT     修改已有桥架/电缆沟/电缆井/埋管参数并联动重建")
  (princ "\n    QJREDRAW   拉伸移动中心线后一键重建全图桥架与电缆沟双线配件")
  (princ "\n    QJLAB      一键刷新全图侧旁防遮挡标注 (绝不盖住桥架/沟/管道)")
  (princ "\n  [12类设备、竖井、自动敷设与体检]")
  (princ "\n    QJEQ       布置标准设备 (AH/AA/AP/AL/APE/INV/BWG/HLX/XB/M/KX/EQ 专属编号)")
  (princ "\n    QJBIND     无损绑定底图已有设备块/框线 (自动取外框尺寸)")
  (princ "\n    QJNODE     放置跨层竖井传送门(RISER)/变标高(DROP)/过线盒(JB)")
  (princ "\n    QJLINK     点选起止设备 2.5D 自动敷设 (电缆号按系统分前缀 WP/WE/WC/WDC)")
  (princ "\n    QJAUTO     一键重算全图所有未锁定电缆路径")
  (princ "\n    QJIMPORT   导入 CSV 清册 (兼容 LVSingleLine.lsp) 并批量敷设")
  (princ "\n    QJMATDROP  将电缆自动上桥的虚拟引出段一键转为真实埋管")
  (princ "\n    QJCHECK    一键全图工程自检 (拓扑断连/系统隔离/桥架超载/埋管穿管率与弯头限值)")
  (princ "\n    QJHEAT     绘制桥架与埋管填充率热力图 (绿安全/黄预警/红超载，支持立即扩容)")
  (princ "\n    QJUPGRADE  一键自动扩容全部超载桥架并升档超载埋管管径 (联动重建双线与标注)")
  (princ "\n    QJDIAG     打印全图 2.5D 拓扑诊断明细 (逐项查看桥架/井/管/设备挂接状态)")
  (princ "\n    QJTRACE    高亮巡检电缆 2.5D 路径及分段算量明细")
  (princ "\n    QJREROUTE  指定必经路由或禁行段重新敷设单条电缆并锁定")
  (princ "\n  [macOS 伴生面板、统计、出表与清理]")
  (princ "\n    QJPANEL    导出最新拓扑快照并启动 macOS 伴生工作台 (电缆清册/互斥寻路/5-Sheet Excel)")
  (princ "\n    QJSYNC     一键同步 macOS 伴生面板保存的扩容方案与电缆清册回写至 DWG")
  (princ "\n    QJSTAT     命令行汇总电缆/桥架(含填充率)/电缆沟/电缆井/埋管工程量")
  (princ "\n    QJTABLE    生成全中文 CAD 统计表 (明细/规格汇总/路由BOM)")
  (princ "\n    QJEXPORT   导出 JSON 拓扑快照 (v1.2) 与 CSV 工程量清单")
  (princ "\n    QJHR       一键开关显示/隐藏 QJ_CABLE 电缆路由线")
  (princ "\n    QJCLEAN    按类别安全清理检查高亮、热力图、电缆线、标注或表格")
  (princ "\n=====================================================================")
  (princ)
)

;; 10.2 QJINIT
(defun c:QJINIT ()
  (qj:begin-tx)
  (qj:init-env)
  (princ (strcat "\n[QJINIT] 已初始化 QJ_* 标准图层(含电缆沟/电缆井)与线型，当前安全字体: " (qj:resolve-text-style)))
  (qj:end-tx)
  (princ)
)

;; 10.3 QJSET
(defun c:QJSET ()
  (if (qj:dlg-set)
    (princ (strcat "\n[QJSET] 已更新全局参数: 比例 1:" (qj:fmt *QJ-SCALE* 0)
                   " | 标注侧偏 " (qj:fmt *QJ-LAB-OFF* 2) "x字高"
                   " | 吸附 " (qj:fmt *QJ-SNAP-TOL* 0) "mm"
                   " | 设备边缘上桥 " (qj:fmt *QJ-ATTACH-TOL* 0) "mm"
                   " | 正交引出=" (if *QJ-ORTHO-DROP* "开" "关")))
  )
  (princ)
)

;; 10.4 QJTRAY — 连续绘制双线桥架 (画完回车继续下一段，按 S 随时换规格)
(defun c:QJTRAY (/ loop pts off-d cpts tid kv ent scene drawn)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-tray)
    (progn
      (setq loop T drawn 0)
      (while loop
        (setq scene (qj:scan-scene))
        (princ (strcat "\n[QJTRAY] 当前: " *QJ-TRAY-SYS* "-" *QJ-TRAY-TYPE* "-"
                       (qj:fmt *QJ-TRAY-W* 0) "x" (qj:fmt *QJ-TRAY-H* 0)
                       " EL" (qj:fmt-el *QJ-TRAY-EL1*) " | 对齐=" *QJ-TRAY-ALIGN*))
        (setq pts (qj:pick-poly-pts "\n请指定桥架起点 [修改规格(S)] <回车结束>: " (qj:sys-color *QJ-TRAY-SYS*) T scene))
        (cond
          ((= pts "Settings") (qj:dlg-tray))
          ((or (null pts) (< (length pts) 2)) (setq loop nil))
          (T
           (setq off-d (cond ((= *QJ-TRAY-ALIGN* "L") (* -0.5 *QJ-TRAY-W*))
                             ((= *QJ-TRAY-ALIGN* "R") (*  0.5 *QJ-TRAY-W*))
                             (T 0.0)))
           (setq cpts (qj:offset-poly-pts pts off-d)
                 tid  (qj:next-entity-id "TRAY" "T-" 3))
           (setq kv (list (cons "KIND" "TRAY") (cons "ID" tid) (cons "SYS" *QJ-TRAY-SYS*)
                          (cons "TTYPE" *QJ-TRAY-TYPE*) (cons "W" (qj:fmt *QJ-TRAY-W* 0))
                          (cons "H" (qj:fmt *QJ-TRAY-H* 0)) (cons "EL1" (qj:fmt *QJ-TRAY-EL1* 2))
                          (cons "EL2" (qj:fmt *QJ-TRAY-EL2* 2)) (cons "ZONE" *QJ-TRAY-ZONE*)
                          (cons "ALIGN" *QJ-TRAY-ALIGN*) (cons "BEND" *QJ-TRAY-BEND*)))
           (setq ent (qj:draw-lwpoly cpts nil 0.0 "QJ_TRAY_CL" nil kv))
           (qj:rebuild-all-corridor-gfx)
           (if (and ent *QJ-TRAY-AUTOLAB*) (qj:make-route-label ent))
           (setq drawn (1+ drawn))
           (princ (strcat "\n[完成] 桥架 " tid "，长 " (qj:fmt (* 0.001 (qj:poly-total-len cpts)) 2) " m (继续点起点可连续画，按S改规格，回车退出)。")))
        )
      )
      (if (> drawn 0) (princ (strcat "\n[QJTRAY] 本次共绘制 " (itoa drawn) " 条桥架。")))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.5 QJ2TRAY
(defun c:QJ2TRAY (/ ss n i e pts tid kv ent cnt)
  (qj:begin-tx)
  (qj:init-env)
  (princ "\n请选择要转换为桥架中心线的直线/多段线: ")
  (setq ss (ssget '((0 . "LINE,LWPOLYLINE"))))
  (if (and ss (qj:dlg-tray))
    (progn
      (setq n (sslength ss) i 0 cnt 0)
      (while (< i n)
        (setq e (ssname ss i) pts (qj:get-ent-pts e))
        (if (>= (length pts) 2)
          (progn
            (setq tid (qj:next-entity-id "TRAY" "T-" 3))
            (setq kv (list (cons "KIND" "TRAY") (cons "ID" tid) (cons "SYS" *QJ-TRAY-SYS*)
                           (cons "TTYPE" *QJ-TRAY-TYPE*) (cons "W" (qj:fmt *QJ-TRAY-W* 0))
                           (cons "H" (qj:fmt *QJ-TRAY-H* 0)) (cons "EL1" (qj:fmt *QJ-TRAY-EL1* 2))
                           (cons "EL2" (qj:fmt *QJ-TRAY-EL2* 2)) (cons "ZONE" *QJ-TRAY-ZONE*)
                           (cons "ALIGN" "C") (cons "BEND" *QJ-TRAY-BEND*)))
            (setq ent (qj:draw-lwpoly pts nil 0.0 "QJ_TRAY_CL" nil kv))
            (entdel e)
            (if (and ent *QJ-TRAY-AUTOLAB*) (qj:make-route-label ent))
            (setq cnt (1+ cnt))
          )
        )
        (setq i (1+ i))
      )
      (qj:rebuild-all-corridor-gfx)
      (princ (strcat "\n[完成] 已转换 " (itoa cnt) " 条桥架并生成双线、弯通、三通、四通与侧旁标注！"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.6 QJTRENCH — 连续绘制双线电缆沟 (支持 400x600 / 600x600 等规格，自动入井裁口)
(defun c:QJTRENCH (/ loop pts off-d cpts gid kv ent scene drawn)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-trench)
    (progn
      (setq loop T drawn 0)
      (while loop
        (setq scene (qj:scan-scene))
        (princ (strcat "\n[QJTRENCH] 当前电缆沟: " (qj:fmt *QJ-TR-W* 0) "x" (qj:fmt *QJ-TR-H* 0)
                       " EL" (qj:fmt-el *QJ-TR-EL1*) " | 系统=" *QJ-TR-SYS* " | 支架=" (itoa *QJ-TR-TIERS*) "层"))
        (setq pts (qj:pick-poly-pts "\n请指定电缆沟起点 [修改规格(S)] <回车结束>: " 32 T scene))
        (cond
          ((= pts "Settings") (qj:dlg-trench))
          ((or (null pts) (< (length pts) 2)) (setq loop nil))
          (T
           (setq off-d (cond ((= *QJ-TR-ALIGN* "L") (* -0.5 *QJ-TR-W*))
                             ((= *QJ-TR-ALIGN* "R") (*  0.5 *QJ-TR-W*))
                             (T 0.0)))
           (setq cpts (qj:offset-poly-pts pts off-d)
                 gid  (qj:next-entity-id "TRENCH" "G-" 3))
           (setq kv (list (cons "KIND" "TRENCH") (cons "ID" gid) (cons "SYS" *QJ-TR-SYS*)
                          (cons "W" (qj:fmt *QJ-TR-W* 0)) (cons "H" (qj:fmt *QJ-TR-H* 0))
                          (cons "TIERS" (itoa *QJ-TR-TIERS*))
                          (cons "EL1" (qj:fmt *QJ-TR-EL1* 2)) (cons "EL2" (qj:fmt *QJ-TR-EL2* 2))
                          (cons "ZONE" *QJ-TR-ZONE*) (cons "ALIGN" *QJ-TR-ALIGN*) (cons "BEND" "M")))
           (setq ent (qj:draw-lwpoly cpts nil 0.0 "QJ_TRENCH_CL" nil kv))
           (qj:rebuild-all-corridor-gfx)
           (if (and ent *QJ-TR-AUTOLAB*) (qj:make-route-label ent))
           (setq drawn (1+ drawn))
           (princ (strcat "\n[完成] 电缆沟 " gid "，长 " (qj:fmt (* 0.001 (qj:poly-total-len cpts)) 2) " m (可继续画，按S改规格，回车退出)。")))
        )
      )
      (if (> drawn 0) (princ (strcat "\n[QJTRENCH] 本次共绘制 " (itoa drawn) " 条电缆沟。")))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.7 QJ2TRENCH — 单线一键转双线电缆沟
(defun c:QJ2TRENCH (/ ss n i e pts gid kv ent cnt)
  (qj:begin-tx)
  (qj:init-env)
  (princ "\n请选择要转换为电缆沟中心线的直线/多段线: ")
  (setq ss (ssget '((0 . "LINE,LWPOLYLINE"))))
  (if (and ss (qj:dlg-trench))
    (progn
      (setq n (sslength ss) i 0 cnt 0)
      (while (< i n)
        (setq e (ssname ss i) pts (qj:get-ent-pts e))
        (if (>= (length pts) 2)
          (progn
            (setq gid (qj:next-entity-id "TRENCH" "G-" 3))
            (setq kv (list (cons "KIND" "TRENCH") (cons "ID" gid) (cons "SYS" *QJ-TR-SYS*)
                           (cons "W" (qj:fmt *QJ-TR-W* 0)) (cons "H" (qj:fmt *QJ-TR-H* 0))
                           (cons "TIERS" (itoa *QJ-TR-TIERS*))
                           (cons "EL1" (qj:fmt *QJ-TR-EL1* 2)) (cons "EL2" (qj:fmt *QJ-TR-EL2* 2))
                           (cons "ZONE" *QJ-TR-ZONE*) (cons "ALIGN" "C") (cons "BEND" "M")))
            (setq ent (qj:draw-lwpoly pts nil 0.0 "QJ_TRENCH_CL" nil kv))
            (entdel e)
            (if (and ent *QJ-TR-AUTOLAB*) (qj:make-route-label ent))
            (setq cnt (1+ cnt))
          )
        )
        (setq i (1+ i))
      )
      (qj:rebuild-all-corridor-gfx)
      (princ (strcat "\n[完成] 已转换 " (itoa cnt) " 条电缆沟！"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.8 QJWELL — 布置独立电缆井/手孔井 (宽x长x深支持手改，自动裁切接入的电缆沟壁!)
(defun c:QJWELL (/ p cnt)
  (qj:begin-tx)
  (qj:init-env)
  (setq *QJ-WELL-ID* (qj:next-entity-id "WELL" "DJ-" 2))
  (if (qj:dlg-well)
    (progn
      (setq cnt 0)
      (while (setq p (getpoint (strcat "\n请点选电缆井 [" *QJ-WELL-ID* " " (qj:fmt *QJ-WELL-W* 0) "x" (qj:fmt *QJ-WELL-L* 0) "] 中心位置 <回车结束>: ")))
        (qj:draw-well-entity (qj:pt2d p) *QJ-WELL-ID* *QJ-WELL-SYS*
                             *QJ-WELL-W* *QJ-WELL-L* *QJ-WELL-H*
                             *QJ-WELL-EL* *QJ-WELL-EXTRA* *QJ-WELL-ZONE*)
        (princ (strcat "\n  已布置电缆井: " *QJ-WELL-ID* " (" (qj:fmt *QJ-WELL-W* 0) "x" (qj:fmt *QJ-WELL-L* 0) "x" (qj:fmt *QJ-WELL-H* 0)
                       ", 盘留 " (qj:fmt *QJ-WELL-EXTRA* 2) "m)"))
        (setq *QJ-WELL-ID* (qj:inc-id *QJ-WELL-ID*) cnt (1+ cnt))
      )
      (if (> cnt 0)
        (progn
          (qj:rebuild-all-corridor-gfx)
          (princ (strcat "\n[QJWELL] 共布置 " (itoa cnt) " 座电缆井并自动裁切关联电缆沟端头。"))
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 辅助: 直接连续画埋管核心 (skip-dlg-p = T 为免弹窗极速模式 QJPIPEQ)
(defun qj:run-pipe-draw (skip-dlg-p / ok loop pts fverts pid kv ent rad lay-lyr scene drawn)
  (qj:begin-tx)
  (qj:init-env)
  (setq ok (if skip-dlg-p T (qj:dlg-pipe)))
  (if ok
    (progn
      (setq loop T drawn 0)
      (while loop
        (setq scene (qj:scan-scene))
        (princ (strcat "\n[直接画埋管] 当前: " (if (> *QJ-PIPE-CNT* 1) (strcat (itoa *QJ-PIPE-CNT*) "x") "")
                       *QJ-PIPE-MAT* (qj:fmt *QJ-PIPE-DN* 0) "-" *QJ-PIPE-LAY*
                       " (系统=" *QJ-PIPE-SYS* ", EL" (qj:fmt-el *QJ-PIPE-EL1*) ")"))
        (setq pts (qj:pick-poly-pts "\n请指定埋管起点 [修改规格(S)] <回车退出>: " 5 T scene))
        (cond
          ((= pts "Settings") (qj:dlg-pipe))
          ((or (null pts) (< (length pts) 2)) (setq loop nil))
          (T
           (setq rad     (* *QJ-PIPE-DN* *QJ-PIPE-RK*)
                 fverts  (qj:fillet-poly-verts pts rad)
                 pid     (qj:next-entity-id "PIPE" "P-" 3)
                 lay-lyr (qj:lay-pipe-layer *QJ-PIPE-LAY*))
           (setq kv (list (cons "KIND" "PIPE") (cons "ID" pid) (cons "SYS" *QJ-PIPE-SYS*)
                          (cons "MAT" *QJ-PIPE-MAT*) (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                          (cons "CNT" (itoa *QJ-PIPE-CNT*)) (cons "LAY" *QJ-PIPE-LAY*)
                          (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2)) (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                          (cons "ZONE" *QJ-PIPE-ZONE*)))
           (setq ent (qj:draw-lwpoly fverts nil (* 0.25 *QJ-SCALE*) lay-lyr nil kv))
           (if (and ent *QJ-PIPE-AUTOLAB*) (qj:make-route-label ent))
           (setq drawn (1+ drawn))
           (princ (strcat "\n[完成] 埋管 " pid " (" *QJ-PIPE-MAT* (qj:fmt *QJ-PIPE-DN* 0) "-" *QJ-PIPE-LAY*
                          ")，长 " (qj:fmt (* 0.001 (qj:poly-total-len (qj:get-ent-pts ent))) 2)
                          " m (继续点起点可连续画，按S改管径，回车退出)。")))
        )
      )
      (if (> drawn 0) (princ (strcat "\n[埋管绘制] 本次共直接绘制 " (itoa drawn) " 条埋管。")))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.9 QJPIPE — 直接连续绘制埋管 (首次弹窗设定规格后可连续画多根)
(defun c:QJPIPE () (qj:run-pipe-draw nil))

;; 10.10 QJPIPEQ — 免弹窗极速直接画埋管 (直接沿用上次规格开画，按 S 随时换规格)
(defun c:QJPIPEQ () (qj:run-pipe-draw T))

;; 10.11 QJ2PIPE — 单线一键转埋管
(defun c:QJ2PIPE (/ ss n i e pts fverts pid kv ent rad lay-lyr cnt)
  (qj:begin-tx)
  (qj:init-env)
  (princ "\n请选择要转换为埋管/保护管的直线/多段线: ")
  (setq ss (ssget '((0 . "LINE,LWPOLYLINE"))))
  (if (and ss (qj:dlg-pipe))
    (progn
      (setq rad (* *QJ-PIPE-DN* *QJ-PIPE-RK*)
            lay-lyr (qj:lay-pipe-layer *QJ-PIPE-LAY*)
            n (sslength ss) i 0 cnt 0)
      (while (< i n)
        (setq e (ssname ss i) pts (qj:get-ent-pts e))
        (if (>= (length pts) 2)
          (progn
            (setq fverts (qj:fillet-poly-verts pts rad)
                  pid    (qj:next-entity-id "PIPE" "P-" 3))
            (setq kv (list (cons "KIND" "PIPE") (cons "ID" pid) (cons "SYS" *QJ-PIPE-SYS*)
                           (cons "MAT" *QJ-PIPE-MAT*) (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                           (cons "CNT" (itoa *QJ-PIPE-CNT*)) (cons "LAY" *QJ-PIPE-LAY*)
                           (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2)) (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                           (cons "ZONE" *QJ-PIPE-ZONE*)))
            (setq ent (qj:draw-lwpoly fverts nil (* 0.25 *QJ-SCALE*) lay-lyr nil kv))
            (entdel e)
            (if (and ent *QJ-PIPE-AUTOLAB*) (qj:make-route-label ent))
            (setq cnt (1+ cnt))
          )
        )
        (setq i (1+ i))
      )
      (princ (strcat "\n[完成] 已转换 " (itoa cnt) " 条埋管并添加侧旁标注！"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.12 QJT2P — 桥架/电缆沟引出转埋管至设备
(defun c:QJT2P (/ scene pick-p best-d best-pt best-el best-sys best-zone it kv pts n i proj d el1 el2
                  pipe-pts p fverts pid p-ent rad lay-lyr corr-list hit)
  (qj:begin-tx)
  (qj:init-env)
  (setq scene (qj:scan-scene)
        corr-list (append (qj:assoc-get "TRAYS" scene nil) (qj:assoc-get "TRENCHS" scene nil)))
  (if (null corr-list)
    (princ "\n[提示] 当前图纸尚无桥架或电缆沟，请先运行 QJTRAY 或 QJTRENCH 绘制。")
    (progn
      (setq pick-p (getpoint "\n请在桥架或电缆沟上点选引出位置: "))
      (if pick-p
        (progn
          (setq best-d 1e18 best-pt nil best-el 3.60 best-sys "P" best-zone "1F")
          (foreach it corr-list
            (setq kv (nth 2 it) pts (nth 3 it) n (length pts) i 0
                  el1 (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
                  el2 (qj:parse-real (qj:assoc-get "EL2" kv (qj:fmt el1 2)) el1))
            (while (< i (1- n))
              (setq proj (qj:pt-seg-proj pick-p (nth i pts) (nth (1+ i) pts)) d (nth 0 proj))
              (if (< d best-d)
                (setq best-d d best-pt (nth 2 proj)
                      best-el (+ el1 (* (nth 1 proj) (- el2 el1)))
                      best-sys (if (= (qj:assoc-get "SYS" kv "P") "ALL") "P" (qj:assoc-get "SYS" kv "P"))
                      best-zone (qj:assoc-get "ZONE" kv "1F"))
              )
              (setq i (1+ i))
            )
          )
          (if best-pt
            (progn
              (setq *QJ-PIPE-SYS* best-sys *QJ-PIPE-ZONE* best-zone)
              (if (qj:dlg-pipe)
                (progn
                  (setq pipe-pts (list best-pt))
                  (setq p (getpoint best-pt "\n指定埋管路径下一点或目标设备位置: "))
                  (while p
                    (setq pipe-pts (append pipe-pts (list (qj:pt2d p))))
                    (grdraw (nth (- (length pipe-pts) 2) pipe-pts) (last pipe-pts) 4 1)
                    (if (setq hit (qj:describe-snap p scene))
                      (princ (strcat "\n  [已吸附连通] -> " hit))
                    )
                    (setq p (getpoint p "\n下一点 <回车结束>: "))
                  )
                  (redraw)
                  (if (>= (length pipe-pts) 2)
                    (progn
                      (qj:draw-node-entity best-pt "TRANS" "" best-sys best-el *QJ-PIPE-EL1* 0.0 best-zone)
                      (setq rad (* *QJ-PIPE-DN* *QJ-PIPE-RK*)
                            fverts (qj:fillet-poly-verts pipe-pts rad)
                            pid (qj:next-entity-id "PIPE" "P-" 3)
                            lay-lyr (qj:lay-pipe-layer *QJ-PIPE-LAY*))
                      (setq kv (list (cons "KIND" "PIPE") (cons "ID" pid) (cons "SYS" *QJ-PIPE-SYS*)
                                     (cons "MAT" *QJ-PIPE-MAT*) (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                                     (cons "CNT" (itoa *QJ-PIPE-CNT*)) (cons "LAY" *QJ-PIPE-LAY*)
                                     (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2)) (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                                     (cons "ZONE" *QJ-PIPE-ZONE*)))
                      (setq p-ent (qj:draw-lwpoly fverts nil (* 0.25 *QJ-SCALE*) lay-lyr nil kv))
                      (if (and p-ent *QJ-PIPE-AUTOLAB*) (qj:make-route-label p-ent))
                      (princ (strcat "\n[完成] 转埋管 " pid " 已生成！水平长 "
                                     (qj:fmt (* 0.001 (qj:poly-total-len (qj:get-ent-pts p-ent))) 2)
                                     " m，垂直转换高差 " (qj:fmt (abs (- best-el *QJ-PIPE-EL1*)) 2) " m。"))
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.13 QJEQ — 布置 12 类标准电气设备 (按分类自动切换专属编号前缀)
(defun c:QJEQ (/ p cnt)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-eq nil)
    (progn
      (setq cnt 0)
      (while (setq p (getpoint (strcat "\n请点选设备 [" *QJ-EQ-TAG* " - " *QJ-EQ-NAME* "] 安装位置 <回车结束>: ")))
        (qj:draw-eq-entity (qj:pt2d p) *QJ-EQ-TYPE* *QJ-EQ-TAG* *QJ-EQ-NAME*
                           *QJ-EQ-EL* *QJ-EQ-ENTRY* *QJ-EQ-RES* *QJ-EQ-ZONE*)
        (princ (strcat "\n  已布置: " *QJ-EQ-TAG* " (" *QJ-EQ-NAME* ", EL" (qj:fmt-el *QJ-EQ-EL*) ", 预留 " (qj:fmt *QJ-EQ-RES* 2) "m)"))
        (setq *QJ-EQ-TAG* (qj:inc-id *QJ-EQ-TAG*) cnt (1+ cnt))
      )
      (princ (strcat "\n[QJEQ] 共布置 " (itoa cnt) " 台电气设备。"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.14 QJBIND — 无损挂载设备属性到图纸已有图块/闭合框 (自动测量外框尺寸 + 外移防遮挡标注)
(defun c:QJBIND (/ sel e ed sub sub-ed att-val kv gb ctr bw bd lpt)
  (qj:begin-tx)
  (qj:init-env)
  (setq sel (entsel "\n请点选图纸中已有的设备图块/矩形/圆: "))
  (if sel
    (progn
      (setq e (car sel) ed (entget e) att-val nil)
      (if (and (= (cdr (assoc 0 ed)) "INSERT") (= (cdr (assoc 66 ed)) 1))
        (progn
          (setq sub (entnext e))
          (while (and sub (null att-val))
            (setq sub-ed (entget sub))
            (cond
              ((= (cdr (assoc 0 sub-ed)) "SEQEND") (setq sub nil))
              ((= (cdr (assoc 0 sub-ed)) "ATTRIB")
               (if (/= (qj:trim (cdr (assoc 1 sub-ed))) "") (setq att-val (qj:trim (cdr (assoc 1 sub-ed)))))
               (setq sub (entnext sub)))
              (T (setq sub (entnext sub)))
            )
          )
          (if att-val (setq *QJ-EQ-TAG* att-val))
        )
      )
      (if (qj:dlg-eq (not (null att-val)))
        (progn
          (setq gb  (qj:ent-geom-box e)
                ctr (if gb (nth 0 gb) nil)
                bw  (if gb (nth 1 gb) 500.0)
                bd  (if gb (nth 2 gb) 400.0))
          (setq kv (list (cons "KIND" "EQ") (cons "TAG" *QJ-EQ-TAG*) (cons "NAME" *QJ-EQ-NAME*)
                         (cons "EQTYPE" *QJ-EQ-TYPE*) (cons "EL" (qj:fmt *QJ-EQ-EL* 2))
                         (cons "ENTRY" *QJ-EQ-ENTRY*) (cons "RESERVE" (qj:fmt *QJ-EQ-RES* 2))
                         (cons "W" (qj:fmt bw 0)) (cons "D" (qj:fmt bd 0))
                         (cons "ZONE" *QJ-EQ-ZONE*)))
          (qj:write-kv e kv)
          (if ctr
            (progn
              (setq lpt (list (car ctr) (+ (cadr ctr) (* 0.5 bd) (* *QJ-LAB-OFF* *QJ-TXT-H*))))
              (qj:draw-mtext lpt (strcat "[" *QJ-EQ-TAG* "]") (* 0.9 *QJ-TXT-H*) 0.0 "QJ_ANNO" 2 8
                             (list (cons "KIND" "EQ_LABEL") (cons "PARENT" (qj:ent-handle e))))
            )
          )
          (princ (strcat "\n[QJBIND] 已无损绑定设备 [" *QJ-EQ-TAG* "] (外框 " (qj:fmt bw 0) "x" (qj:fmt bd 0) "mm, EL" (qj:fmt-el *QJ-EQ-EL*) ")。"))
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.15 QJNODE — 放置跨层竖井/变标高/过线盒
(defun c:QJNODE (/ p)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-node)
    (while (setq p (getpoint (strcat "\n请点选节点 [" *QJ-NODE-TYPE* " " *QJ-NODE-PORTAL* "] 放置位置 <回车结束>: ")))
      (qj:draw-node-entity (qj:pt2d p) *QJ-NODE-TYPE* *QJ-NODE-PORTAL* *QJ-NODE-SYS*
                           *QJ-NODE-EL1* *QJ-NODE-EL2* *QJ-NODE-EXTRA* *QJ-NODE-ZONE*)
      (princ (strcat "\n  已放置节点: " *QJ-NODE-TYPE* " (" *QJ-NODE-PORTAL* ", EL" (qj:fmt-el *QJ-NODE-EL1*) ")"))
    )
  )
  (qj:end-tx)
  (princ)
)

(defun qj:pick-eq-tag (prompt-str scene / sel e kv kind)
  (setq sel (entsel prompt-str))
  (if sel
    (progn
      (setq e (car sel) kv (qj:read-kv e) kind (qj:assoc-get "KIND" kv ""))
      (cond
        ((= kind "EQ") (qj:assoc-get "TAG" kv ""))
        ((member kind '("EQ_LABEL" "EQ_GFX"))
         (setq e (handent (qj:assoc-get "PARENT" kv "")))
         (if e (qj:assoc-get "TAG" (qj:read-kv e) "") nil))
        (T
         (princ "\n[提示] 选中的图元不是电气设备，请先用 QJEQ 布置或 QJBIND 绑定。")
         nil)
      )
    )
    nil
  )
)

;; 查找离点 pt 最近的真实路由顶点 vid (严格排除设备顶点 >= rv-lim!)
(defun qj:nearest-graph-v (gnodes pt rv-lim / best-v best-d gn d)
  (setq best-v nil best-d 1e18)
  (foreach gn gnodes
    (if (< (car gn) rv-lim)
      (progn
        (setq d (qj:dist2d pt (nth 1 gn)))
        (if (< d best-d) (setq best-d d best-v (car gn)))
      )
    )
  )
  best-v
)

;; 10.16 QJLINK — 点选起止设备单条自动敷设电缆
(defun c:QJLINK (/ scene graph ftag ttag via-p via-v res)
  (qj:begin-tx)
  (qj:init-env)
  (setq scene (qj:scan-scene))
  (if (< (length (qj:assoc-get "EQS" scene nil)) 2)
    (princ "\n[提示] 图纸中至少需要 2 台电气设备 (请先运行 QJEQ 或 QJBIND)。")
    (progn
      (setq ftag (qj:pick-eq-tag "\n请点选【起点】电气设备: " scene))
      (if ftag
        (progn
          (setq ttag (qj:pick-eq-tag (strcat "\n已选起点 [" ftag "]，请点选【终点】电气设备: ") scene))
          (if (and ttag (/= (strcase ftag) (strcase ttag)))
            (if (qj:dlg-link ftag ttag)
              (progn
                (setq via-p nil via-v nil)
                (if *QJ-CAB-VIA*
                  (setq via-p (getpoint "\n请在图上点选必经桥架/电缆沟/电缆井/埋管位置: "))
                )
                (princ "\n正在构建 2.5D 拓扑图并执行自动寻路...")
                (setq graph (qj:build-graph-ex scene (if via-p (list (qj:pt2d via-p)) nil)))
                (if via-p
                  (setq via-v (list (qj:nearest-graph-v (nth 0 graph) via-p (nth 4 graph))))
                )
                (setq res (qj:route-and-draw-cable
                            graph *QJ-CAB-ID* ftag ttag *QJ-CAB-SYS* *QJ-CAB-SPEC*
                            *QJ-CAB-N* *QJ-CAB-OD* via-v nil (not (null via-v))))
                (if (and res *QJ-CAB-TRACE*) (qj:highlight-cable *QJ-CAB-ID*))
              )
            )
          )
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.17 QJAUTO — 批量重算全图所有未锁定电缆路径
(defun c:QJAUTO (/ scene graph cables ok-cnt skip-cnt fail-cnt kv cid ftag ttag sys spec cnt od res)
  (qj:begin-tx)
  (qj:init-env)
  (setq scene  (qj:scan-scene)
        cables (qj:collect-master-cables scene))
  (if (null cables)
    (princ "\n[提示] 当前图纸暂无已登记电缆，请先用 QJLINK 敷设或 QJIMPORT 导入清册。")
    (progn
      (qj:delete-by-kind "VDROP")
      (princ (strcat "\n正在构建 2.5D 拓扑图并重算 " (itoa (length cables)) " 条电缆..."))
      (setq graph (qj:build-graph scene) ok-cnt 0 skip-cnt 0 fail-cnt 0)
      (foreach kv cables
        (if (= (qj:assoc-get "LOCKED" kv "0") "1")
          (setq skip-cnt (1+ skip-cnt))
          (progn
            (setq cid  (qj:assoc-get "CID" kv "") ftag (qj:assoc-get "FROM" kv "")
                  ttag (qj:assoc-get "TO" kv "")  sys  (qj:assoc-get "SYS" kv "P")
                  spec (qj:assoc-get "SPEC" kv "")
                  cnt  (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
                  od   (qj:parse-real (qj:assoc-get "OD" kv "20.0") 20.0))
            (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od nil nil nil))
            (if res (setq ok-cnt (1+ ok-cnt)) (setq fail-cnt (1+ fail-cnt)))
          )
        )
      )
      (princ (strcat "\n[QJAUTO 完成] 成功重算: " (itoa ok-cnt)
                     " 条 | 已锁定跳过: " (itoa skip-cnt)
                     " 条 | 无法连通: " (itoa fail-cnt) " 条。"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.18 QJMATDROP — 将自动生成的虚拟引出段一键转为真实埋管
(defun c:QJMATDROP (/ ss n i e kv pts fverts pid p-ent rad lay-lyr cnt pkv)
  (qj:begin-tx)
  (qj:init-env)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))) cnt 0)
  (if ss
    (progn
      (if (qj:dlg-pipe)
        (progn
          (setq rad (* *QJ-PIPE-DN* *QJ-PIPE-RK*) lay-lyr (qj:lay-pipe-layer *QJ-PIPE-LAY*)
                n (sslength ss) i 0)
          (while (< i n)
            (setq e (ssname ss i) kv (qj:read-kv e))
            (if (= (qj:assoc-get "KIND" kv "") "VDROP")
              (progn
                (setq pts (qj:get-ent-pts e))
                (if (>= (length pts) 2)
                  (progn
                    (setq fverts (qj:fillet-poly-verts pts rad)
                          pid    (qj:next-entity-id "PIPE" "P-" 3))
                    (setq pkv (list (cons "KIND" "PIPE") (cons "ID" pid)
                                    (cons "SYS" (qj:assoc-get "SYS" kv *QJ-PIPE-SYS*))
                                    (cons "MAT" *QJ-PIPE-MAT*) (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                                    (cons "CNT" (itoa *QJ-PIPE-CNT*)) (cons "LAY" *QJ-PIPE-LAY*)
                                    (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2)) (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                                    (cons "ZONE" *QJ-PIPE-ZONE*)))
                    (setq p-ent (qj:draw-lwpoly fverts nil (* 0.25 *QJ-SCALE*) lay-lyr nil pkv))
                    (if (and p-ent *QJ-PIPE-AUTOLAB*) (qj:make-route-label p-ent))
                    (entdel e)
                    (setq cnt (1+ cnt))
                  )
                )
              )
            )
            (setq i (1+ i))
          )
          (princ (strcat "\n[QJMATDROP] 已将 " (itoa cnt) " 段虚拟引出线转化为真实埋管！建议运行 QJAUTO 刷新算量。"))
        )
      )
    )
    (princ "\n[提示] 当前没有待实体化的虚拟引出段。")
  )
  (qj:end-tx)
  (princ)
)

;; 10.19 QJCHECK — 全图真实拓扑连通性与工程健康体检 (含 BFS 分区/系统隔离/竖井/桥架填充/埋管穿管率与弯头限值!)
(defun c:QJCHECK (/ scene graph gnodes adj eq-vmap rv-lim
                    eqs trays trenchs pipes wells nodes fills pfills
                    iso-cnt dup-cnt gap-cnt ov-cnt pov-cnt bend-cnt comp-cnt riser-cnt sys-split-cnt
                    seen-tags eq-it kv tag diag pt lpt
                    endpts lst it pts n i j pa pb d f pf rec lim-pct va vb reach-a mid-p
                    att-eqs visited-eqs comps cur-eq other-eq cur-v reach comp-tags comp-vs
                    c1 c2 brk portal-map pkey pcnt sys-comps sys-reach)
  (qj:begin-tx)
  (qj:init-env)
  (qj:delete-by-kind "TRACE_GFX")
  (setq scene   (qj:scan-scene)
        graph   (qj:build-graph scene)
        gnodes  (nth 0 graph)
        adj     (nth 1 graph)
        eq-vmap (nth 2 graph)
        rv-lim  (nth 4 graph)
        eqs     (qj:assoc-get "EQS" scene nil)
        trays   (qj:assoc-get "TRAYS" scene nil)
        trenchs (qj:assoc-get "TRENCHS" scene nil)
        pipes   (qj:assoc-get "PIPES" scene nil)
        wells   (qj:assoc-get "WELLS" scene nil)
        nodes   (qj:assoc-get "NODES" scene nil)
        fills   (qj:calc-tray-fills scene)
        pfills  (qj:calc-pipe-fills scene)
        iso-cnt 0 dup-cnt 0 gap-cnt 0 ov-cnt 0 pov-cnt 0 bend-cnt 0 comp-cnt 0 riser-cnt 0 sys-split-cnt 0
        seen-tags nil att-eqs nil)

  (princ "\n=====================================================================")
  (princ "\n  QJCHECK 全图真实 2.5D 拓扑连通性与工程健康体检报告")
  (princ "\n=====================================================================")

  ;; 1. 检查孤岛设备 (直接按真实图邻接表判定，与 QJLINK 100% 一致!) & 重复位号
  (foreach eq-it eqs
    (setq kv (nth 2 eq-it) tag (qj:trim (strcase (qj:assoc-get "TAG" kv ""))) pt (nth 3 eq-it))
    (if (member tag seen-tags)
      (progn
        (setq dup-cnt (1+ dup-cnt))
        (qj:draw-circle pt (* 3.2 *QJ-SCALE*) "QJ_CHECK" 6 (list (cons "KIND" "TRACE_GFX")))
        (qj:draw-mtext (list (car pt) (- (cadr pt) (* 4.0 *QJ-SCALE*)))
                       (strcat "重号:" tag) (* 0.9 *QJ-TXT-H*) 0.0 "QJ_CHECK" 6 5 (list (cons "KIND" "TRACE_GFX")))
        (princ (strcat "\n  [重号警告] 发现重复设备位号: " tag))
      )
      (setq seen-tags (cons tag seen-tags))
    )
    (setq cur-eq (assoc tag eq-vmap))
    (if (or (null cur-eq) (null (qj:assoc-get (nth 1 cur-eq) adj nil)))
      (progn
        (setq iso-cnt (1+ iso-cnt)
              diag (qj:nearest-route-dist-for-eq eq-it scene nil))
        (qj:draw-circle pt (* 3.8 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
        (if (nth 1 diag) (qj:draw-line pt (nth 1 diag) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX"))))
        (setq lpt (list (car pt) (- (cadr pt) (* 4.5 *QJ-SCALE*))))
        (qj:draw-mtext lpt (strcat "孤岛:" tag " (距路由" (qj:fmt (* 0.001 (nth 0 diag)) 1) "m)")
                       (* 0.85 *QJ-TXT-H*) 0.0 "QJ_CHECK" 1 5 (list (cons "KIND" "TRACE_GFX")))
        (princ (strcat "\n  [孤岛设备] " tag " 外框距最近路由(" (nth 2 diag) ") "
                       (qj:fmt (* 0.001 (nth 0 diag)) 2) " m > 阈值 " (qj:fmt (* 0.001 *QJ-ATTACH-TOL*) 2) " m"))
      )
      (setq att-eqs (cons cur-eq att-eqs))
    )
  )

  ;; 2. 真实图 BFS 物理连通分区分析 (检测哪些已上桥设备彼此之间存在物理断口!)
  (setq visited-eqs nil comps nil)
  (foreach cur-eq att-eqs
    (setq cur-v (nth 1 cur-eq))
    (if (not (member cur-v visited-eqs))
      (progn
        (setq reach (qj:bfs-reachable adj cur-v nil rv-lim)
              comp-tags nil)
        (foreach other-eq att-eqs
          (if (member (nth 1 other-eq) reach)
            (setq visited-eqs (cons (nth 1 other-eq) visited-eqs)
                  comp-tags   (cons (car other-eq) comp-tags))
          )
        )
        (setq comps (cons (list comp-tags reach) comps))
      )
    )
  )
  (if (> (length comps) 1)
    (progn
      (setq comp-cnt (1- (length comps)) i 1)
      (princ (strcat "\n  [路由断连] 检测到 " (itoa (length comps)) " 个互不连通的物理子网:"))
      (foreach c1 comps
        (princ (strcat "\n    • 子网 #" (itoa i) " (" (itoa (length (car c1))) " 台设备): " (qj:join (car c1) ", ")))
        (setq i (1+ i))
      )
      ;; 找出每对相邻子网间最近断口并在图上标红圈!
      (setq c1 (nth 0 comps) i 1)
      (while (< i (length comps))
        (setq c2 (nth i comps)
              brk (qj:find-closest-break gnodes (cadr c1) (cadr c2) rv-lim))
        (if brk
          (progn
            (princ (strcat "\n    >> 最近断口 #" (itoa i) ": 相距 " (qj:fmt (* 0.001 (nth 0 brk)) 2)
                           " m (标高 " (qj:fmt-el (nth 3 brk)) " vs " (qj:fmt-el (nth 4 brk)) ")，已红圈标出！"))
            (qj:draw-circle (nth 1 brk) (* 3.5 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
            (qj:draw-circle (nth 2 brk) (* 3.5 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
            (qj:draw-line (nth 1 brk) (nth 2 brk) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
            (qj:draw-mtext (list (* 0.5 (+ (car (nth 1 brk)) (car (nth 2 brk))))
                                 (+ (* 0.5 (+ (cadr (nth 1 brk)) (cadr (nth 2 brk)))) (* 1.5 *QJ-TXT-H*)))
                           (strcat "路由断口:" (qj:fmt (* 0.001 (nth 0 brk)) 2) "m")
                           (* 0.9 *QJ-TXT-H*) 0.0 "QJ_CHECK" 1 8 (list (cons "KIND" "TRACE_GFX")))
          )
        )
        (setq i (1+ i))
      )
    )
  )

  ;; 2b. 检查强电 (P) 严格系统隔离是否导致物理相连却逻辑断连
  (if (and *QJ-STRICT-SYS* (= (length comps) 1) (> (length att-eqs) 1))
    (progn
      (setq visited-eqs nil sys-comps nil)
      (foreach cur-eq att-eqs
        (setq cur-v (nth 1 cur-eq))
        (if (not (member cur-v visited-eqs))
          (progn
            (setq sys-reach (qj:bfs-reachable adj cur-v "P" rv-lim)
                  comp-tags nil)
            (foreach other-eq att-eqs
              (if (member (nth 1 other-eq) sys-reach)
                (setq visited-eqs (cons (nth 1 other-eq) visited-eqs)
                      comp-tags   (cons (car other-eq) comp-tags))
              )
            )
            (if (> (length sys-reach) 1)
              (setq sys-comps (cons comp-tags sys-comps))
            )
          )
        )
      )
      (if (> (length sys-comps) 1)
        (progn
          (setq sys-split-cnt (1- (length sys-comps)))
          (princ "\n  [系统隔离提示] 全图物理路由相连，但在强电(P)系统隔离下被拆分为多个分区:")
          (setq i 1)
          (foreach c1 sys-comps
            (princ (strcat "\n    • 强电(P)分区 #" (itoa i) ": " (qj:join c1 ", ")))
            (setq i (1+ i))
          )
          (princ "\n    >> 请检查中间桥架/埋管是否误设为弱电(C)/消防(E)，或用 QJEDIT 统一系统类别。")
        )
      )
    )
  )

  ;; 3. 检查单端未配对跨层竖井 (RISER)
  (setq portal-map nil)
  (foreach it nodes
    (setq kv (nth 2 it))
    (if (= (strcase (qj:assoc-get "NTYPE" kv "")) "RISER")
      (progn
        (setq pkey (strcase (qj:assoc-get "PORTAL" kv "")))
        (if (/= pkey "")
          (setq portal-map (qj:assoc-set pkey (cons (nth 3 it) (qj:assoc-get pkey portal-map nil)) portal-map))
        )
      )
    )
  )
  (foreach it portal-map
    (if (< (length (cdr it)) 2)
      (progn
        (setq riser-cnt (1+ riser-cnt) pt (car (cdr it)))
        (qj:draw-circle pt (* 3.2 *QJ-SCALE*) "QJ_CHECK" 30 (list (cons "KIND" "TRACE_GFX")))
        (princ (strcat "\n  [单端竖井] 跨层竖井 [" (car it) "] 仅找到 1 处，缺少配对楼层竖井！"))
      )
    )
  )

  ;; 4. 检查疑似近距未接通断口 (*QJ-SNAP-TOL* < d <= 650mm)
  (setq endpts nil)
  (foreach lst (list trays trenchs pipes)
    (foreach it lst
      (setq pts (nth 3 it) kv (nth 2 it))
      (if (>= (length pts) 2)
        (setq endpts (cons (list (car pts) (qj:assoc-get "ID" kv "")) endpts)
              endpts (cons (list (last pts) (qj:assoc-get "ID" kv "")) endpts))
      )
    )
  )
  (setq n (length endpts) i 0)
  (while (< i n)
    (setq pa (nth i endpts) j (1+ i))
    (while (< j n)
      (setq pb (nth j endpts))
      (if (/= (cadr pa) (cadr pb))
        (progn
          (setq d (qj:dist2d (car pa) (car pb)))
          (if (and (> d *QJ-SNAP-TOL*) (<= d 650.0))
            (progn
              ;; 若两端头已在真实拓扑图中连通 (如经由电缆井或宽廊道外壁桥接)，则不误报疑似断口!
              (setq va (qj:nearest-graph-v gnodes (car pa) rv-lim)
                    vb (qj:nearest-graph-v gnodes (car pb) rv-lim)
                    reach-a (if va (qj:bfs-reachable adj va nil rv-lim) nil))
              (if (or (null va) (null vb) (not (member vb reach-a)))
                (progn
                  (setq gap-cnt (1+ gap-cnt))
                  (qj:draw-circle (car pa) (* 2.5 *QJ-SCALE*) "QJ_CHECK" 2 (list (cons "KIND" "TRACE_GFX")))
                  (princ (strcat "\n  [疑似断口] " (cadr pa) " 与 " (cadr pb) " 端头相距 " (qj:fmt d 0) " mm (超出吸附容差 " (qj:fmt *QJ-SNAP-TOL* 0) " mm)"))
                )
              )
            )
          )
        )
      )
      (setq j (1+ j))
    )
    (setq i (1+ i))
  )

  ;; 5. 检查桥架填充率超载 (高亮标红并给出推荐扩容规格)
  (foreach f fills
    (setq lim-pct (nth 9 f) rec (nth 11 f))
    (if (= (nth 10 f) "OVER")
      (progn
        (setq ov-cnt (1+ ov-cnt)
              pts    (qj:get-ent-pts (nth 6 f)))
        (if (>= (length pts) 2)
          (progn
            (qj:draw-lwpoly pts nil (* 0.55 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
            (setq mid-p (nth (/ (length pts) 2) pts))
            (qj:draw-mtext (list (car mid-p) (+ (cadr mid-p) (* 1.6 *QJ-TXT-H*)))
                           (strcat "超载:" (nth 0 f) " " (qj:fmt (nth 4 f) 1) "%->建议" (qj:fmt (car rec) 0) "x" (qj:fmt (cadr rec) 0))
                           (* 0.85 *QJ-TXT-H*) 0.0 "QJ_CHECK" 1 8 (list (cons "KIND" "TRACE_GFX")))
          )
        )
        (princ (strcat "\n  [桥架超载] " (nth 0 f) " (" (qj:fmt (nth 7 f) 0) "x" (qj:fmt (nth 8 f) 0)
                       ") 填充率 " (qj:fmt (nth 4 f) 1) "% > 限值 " (qj:fmt lim-pct 0)
                       "%，建议扩容为 " (qj:fmt (car rec) 0) "x" (qj:fmt (cadr rec) 0) " (可运行 QJUPGRADE 一键扩容)！"))
      )
    )
  )

  ;; 6. 检查埋管穿管率/单根1.5D管径及 GB 50217 无过线盒长度/弯头数限值
  (foreach pf pfills
    (setq pts (qj:get-ent-pts (nth 1 pf))
          rec (nth 14 pf))
    (cond
      ((member (nth 13 pf) '("OVER_FILL" "OVER_DIA"))
       (setq pov-cnt (1+ pov-cnt))
       (if (>= (length pts) 2)
         (progn
           (qj:draw-lwpoly pts nil (* 0.45 *QJ-SCALE*) "QJ_CHECK" 1 (list (cons "KIND" "TRACE_GFX")))
           (setq mid-p (nth (/ (length pts) 2) pts))
           (qj:draw-mtext (list (car mid-p) (+ (cadr mid-p) (* 1.5 *QJ-TXT-H*)))
                          (strcat "埋管超载:" (nth 0 pf) "->建议DN" (qj:fmt (car rec) 0))
                          (* 0.85 *QJ-TXT-H*) 0.0 "QJ_CHECK" 1 8 (list (cons "KIND" "TRACE_GFX")))
         )
       )
       (princ (strcat "\n  [埋管超载] " (nth 0 pf)
                      (if (= (nth 13 pf) "OVER_FILL")
                        (strcat " 穿管率 " (qj:fmt (nth 6 pf) 1) "% > 40%")
                        (strcat " 管内径 " (qj:fmt (nth 8 pf) 0) "mm < 1.5x电缆外径(" (qj:fmt (nth 7 pf) 1) "mm)"))
                      "，建议升档为 DN" (qj:fmt (car rec) 0) " (可运行 QJUPGRADE 一键升档)！")))
      ((= (nth 13 pf) "OVER_BEND")
       (setq bend-cnt (1+ bend-cnt))
       (if (>= (length pts) 2)
         (progn
           (qj:draw-lwpoly pts nil (* 0.35 *QJ-SCALE*) "QJ_CHECK" 30 (list (cons "KIND" "TRACE_GFX")))
           (setq mid-p (nth (/ (length pts) 2) pts))
           (qj:draw-mtext (list (car mid-p) (+ (cadr mid-p) (* 1.5 *QJ-TXT-H*)))
                          (strcat "需增过线盒:" (nth 0 pf) " (" (itoa (nth 11 pf)) "弯/" (qj:fmt (nth 10 pf) 1) "m)")
                          (* 0.85 *QJ-TXT-H*) 0.0 "QJ_CHECK" 30 8 (list (cons "KIND" "TRACE_GFX")))
         )
       )
       (princ (strcat "\n  [弯头/管长超限] " (nth 0 pf) " 含 " (itoa (nth 11 pf)) " 个弯头，长 "
                      (qj:fmt (nth 10 pf) 1) "m > 规范限值 " (qj:fmt (nth 12 pf) 0) "m，建议中间增设过线盒 (QJNODE -> JB)！")))
    )
  )

  (princ (strcat "\n>> 体检汇总: 孤岛设备=" (itoa iso-cnt) " | 物理断连子网=" (itoa comp-cnt)
                 " | 系统隔离拆分=" (itoa sys-split-cnt) " | 单端竖井=" (itoa riser-cnt)
                 " | 重复位号=" (itoa dup-cnt) " | 疑似端头断口=" (itoa gap-cnt)
                 " | 超载桥架=" (itoa ov-cnt) " | 超载埋管=" (itoa pov-cnt) " | 弯头超限=" (itoa bend-cnt)))
  (if (= (+ iso-cnt comp-cnt sys-split-cnt riser-cnt dup-cnt gap-cnt ov-cnt pov-cnt bend-cnt) 0)
    (princ "\n>> 全图 2.5D 拓扑与工程规范检查 100% 通过！")
    (princ "\n>> 异常点已在 QJ_CHECK 层高亮标出；超载路由可运行 QJUPGRADE 一键扩容，清除标记请运行 QJCLEAN T。")
  )
  (princ "\n=====================================================================")
  (qj:end-tx)
  (princ)
)

;; 10.20 QJIMPORT — 导入 CSV 电缆清册并批量自动敷设
(defun c:QJIMPORT (/ fpath fp line cols header is-lv scene graph ok-cnt fail-cnt
                     cid ftag ttag sys spec cnt od res row-idx)
  (qj:begin-tx)
  (qj:init-env)
  (setq fpath (getfiled "选择电缆清册 CSV (支持标准格式或 LVSingleLine 导出表)" *QJ-LAST-CSV* "csv" 0))
  (if (and fpath (findfile fpath))
    (progn
      (setq *QJ-LAST-CSV* fpath)
      (setq scene (qj:scan-scene) graph (qj:build-graph scene))
      (setq fp (open fpath "r") ok-cnt 0 fail-cnt 0 row-idx 0 is-lv nil)
      (if fp
        (progn
          (setq line (read-line fp))
          (if line
            (progn
              (setq header (qj:split-csv line))
              (if (>= (length header) 14) (setq is-lv T))
              (princ (strcat "\n[QJIMPORT] 检测到格式: " (if is-lv "LVSingleLine 一次系统图 CSV" "QJ 标准电缆清册 CSV")))
              (while (setq line (read-line fp))
                (if (/= (qj:trim line) "")
                  (progn
                    (setq cols (qj:split-csv line) row-idx (1+ row-idx))
                    (if is-lv
                      (progn
                        (setq ftag (if (> (length cols) 0) (nth 0 cols) "")
                              ttag (if (and (> (length cols) 5) (/= (nth 5 cols) "")) (nth 5 cols)
                                     (if (> (length cols) 4) (nth 4 cols) ""))
                              cid  (if (and (> (length cols) 12) (/= (nth 12 cols) "")) (nth 12 cols)
                                     (if (> (length cols) 3) (nth 3 cols) (strcat "WP" (qj:pad-int row-idx 2))))
                              spec (if (> (length cols) 13) (nth 13 cols) "ZC-YJV-4x120+1x70")
                              sys  "P" cnt 1)
                        (if (and (/= spec "") (not (qj:str-find (strcase spec) "YJ")) (not (qj:str-find (strcase spec) "BYJ")))
                          (setq spec (strcat "ZC-YJV-0.6/1kV-" spec))
                        )
                        (setq od (qj:lookup-cable-od spec))
                      )
                      (progn
                        (setq cid  (if (> (length cols) 0) (nth 0 cols) (strcat "WP" (qj:pad-int row-idx 2)))
                              ftag (if (> (length cols) 1) (nth 1 cols) "")
                              ttag (if (> (length cols) 2) (nth 2 cols) "")
                              sys  (if (and (> (length cols) 3) (/= (nth 3 cols) "")) (strcase (nth 3 cols)) "P")
                              spec (if (and (> (length cols) 4) (/= (nth 4 cols) "")) (nth 4 cols) "ZC-YJV-0.6/1kV-5x16")
                              cnt  (if (> (length cols) 5) (max 1 (qj:parse-int (nth 5 cols) 1)) 1)
                              od   (if (and (> (length cols) 6) (> (qj:parse-real (nth 6 cols) 0.0) 0.0))
                                     (qj:parse-real (nth 6 cols) 20.0) (qj:lookup-cable-od spec)))
                      )
                    )
                    (if (and (/= ftag "") (/= ttag ""))
                      (progn
                        (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od nil nil nil))
                        (if res (setq ok-cnt (1+ ok-cnt)) (setq fail-cnt (1+ fail-cnt)))
                      )
                      (setq fail-cnt (1+ fail-cnt))
                    )
                  )
                )
              )
            )
          )
          (close fp)
          (princ (strcat "\n[QJIMPORT 完成] 批量自动敷设成功: " (itoa ok-cnt) " 条 | 失败/未匹配设备: " (itoa fail-cnt) " 条。"))
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.21 QJTRACE
(defun c:QJTRACE (/ sel e kv kind tag scene cables hit-cids ckv)
  (qj:begin-tx)
  (setq sel (entsel "\n请点选要巡检的电缆路由线或电气设备 <直接回车清除高亮>: "))
  (if (null sel)
    (progn (qj:delete-by-kind "TRACE_GFX") (princ "\n[QJTRACE] 已清除高亮路径标记。"))
    (progn
      (setq e (car sel) kv (qj:read-kv e) kind (qj:assoc-get "KIND" kv ""))
      (cond
        ((= kind "CABLE") (qj:highlight-cable (qj:assoc-get "CID" kv "")))
        ((member kind '("EQ" "EQ_LABEL" "EQ_GFX"))
         (if (member kind '("EQ_LABEL" "EQ_GFX"))
           (setq e (handent (qj:assoc-get "PARENT" kv "")) kv (if e (qj:read-kv e) nil))
         )
         (setq tag (strcase (qj:assoc-get "TAG" kv ""))
               scene (qj:scan-scene) cables (qj:collect-master-cables scene) hit-cids nil)
         (foreach ckv cables
           (if (or (= (strcase (qj:assoc-get "FROM" ckv "")) tag)
                   (= (strcase (qj:assoc-get "TO" ckv "")) tag))
             (setq hit-cids (cons (qj:assoc-get "CID" ckv "") hit-cids))
           )
         )
         (if (null hit-cids)
           (princ (strcat "\n[QJTRACE] 设备 [" tag "] 当前没有已敷设的关联电缆。"))
           (progn
             (princ (strcat "\n[QJTRACE] 设备 [" tag "] 关联电缆 (" (itoa (length hit-cids)) " 条): " (qj:join (reverse hit-cids) ", ")))
             (qj:highlight-cable (car (reverse hit-cids)))
           )
         ))
        (T (princ "\n[提示] 请点选 QJ_CABLE 电缆线或已绑定的电气设备。"))
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.22 QJREROUTE
(defun c:QJREROUTE (/ sel e kv cid ftag ttag sys spec cnt od scene graph opt via-p via-v ban-sel ban-kv avoid-ids res)
  (qj:begin-tx)
  (setq sel (entsel "\n请点选要改道重算的电缆路由线: "))
  (if sel
    (progn
      (setq e (car sel) kv (qj:read-kv e))
      (if (/= (qj:assoc-get "KIND" kv "") "CABLE")
        (princ "\n[提示] 选中的图元不是电缆路由线。")
        (progn
          (setq cid (qj:assoc-get "CID" kv "") ftag (qj:assoc-get "FROM" kv "")
                ttag (qj:assoc-get "TO" kv "") sys (qj:assoc-get "SYS" kv "P")
                spec (qj:assoc-get "SPEC" kv "")
                cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
                od  (qj:parse-real (qj:assoc-get "OD" kv "20.0") 20.0)
                scene (qj:scan-scene)
                via-v nil avoid-ids nil)
          (initget "Via Avoid Unlock")
          (setq opt (getkword "\n改道方式 [必经点(V)/避开某段(A)/解除锁定并自动重算(U)] <V>: "))
          (if (null opt) (setq opt "Via"))
          (cond
            ((= opt "Via")
             (setq via-p (getpoint "\n请点选必经桥架/电缆沟/电缆井/埋管位置: "))
             (setq graph (qj:build-graph-ex scene (if via-p (list (qj:pt2d via-p)) nil)))
             (if via-p (setq via-v (list (qj:nearest-graph-v (nth 0 graph) via-p (nth 4 graph)))))
             (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od via-v nil T)))
            ((= opt "Avoid")
             (setq graph (qj:build-graph scene))
             (setq ban-sel (entsel "\n请点选禁止通行的桥架/电缆沟/埋管: "))
             (if ban-sel
               (progn
                 (setq ban-kv (qj:read-kv (car ban-sel)))
                 (if (member (qj:assoc-get "KIND" ban-kv "") '("TRAY_GFX" "TRENCH_GFX"))
                   (setq ban-kv (qj:read-kv (handent (qj:assoc-get "PARENT" ban-kv ""))))
                 )
                 (if (/= (qj:assoc-get "ID" ban-kv "") "")
                   (setq avoid-ids (list (strcase (qj:assoc-get "ID" ban-kv ""))))
                 )
               )
             )
             (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od nil avoid-ids T)))
            ((= opt "Unlock")
             (setq graph (qj:build-graph scene))
             (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od nil nil nil)))
          )
          (if res (qj:highlight-cable cid))
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 辅助: 刷新单条路由实体的侧旁标注
(defun qj:refresh-ent-label (ent / hdl ss n i se skv)
  (setq hdl (qj:ent-handle ent)
        ss  (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq se (ssname ss i) skv (qj:read-kv se))
        (if (and (= (qj:assoc-get "KIND" skv "") "LABEL")
                 (= (qj:assoc-get "PARENT" skv "") hdl))
          (entdel se)
        )
        (setq i (1+ i))
      )
    )
  )
  (qj:make-route-label ent)
)

;; 10.23 QJEDIT — 修改已有桥架/电缆沟/电缆井/埋管规格与标高并联动重建
(defun c:QJEDIT (/ sel e kv kind new-kv ed ctr k ss n i se skv)
  (qj:begin-tx)
  (setq sel (entsel "\n请点选要修改参数的桥架、电缆沟、电缆井或埋管: "))
  (if sel
    (progn
      (setq e (car sel) kv (qj:read-kv e) kind (qj:assoc-get "KIND" kv ""))
      (if (member kind '("TRAY_GFX" "TRENCH_GFX" "WELL_GFX" "WELL_LABEL"))
        (setq e (handent (qj:assoc-get "PARENT" kv "")) kv (if e (qj:read-kv e) nil) kind (qj:assoc-get "KIND" kv ""))
      )
      (cond
        ((= kind "TRAY")
         (setq *QJ-TRAY-SYS*  (qj:assoc-get "SYS" kv "P")
               *QJ-TRAY-TYPE* (qj:assoc-get "TTYPE" kv "CT")
               *QJ-TRAY-W*    (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
               *QJ-TRAY-H*    (qj:parse-real (qj:assoc-get "H" kv "150") 150.0)
               *QJ-TRAY-EL1*  (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
               *QJ-TRAY-EL2*  (qj:parse-real (qj:assoc-get "EL2" kv "3.60") 3.60)
               *QJ-TRAY-ZONE* (qj:assoc-get "ZONE" kv "1F")
               *QJ-TRAY-BEND* (qj:assoc-get "BEND" kv "M"))
         (if (qj:dlg-tray)
           (progn
             (setq new-kv (list (cons "KIND" "TRAY") (cons "ID" (qj:assoc-get "ID" kv "T-001"))
                                (cons "SYS" *QJ-TRAY-SYS*) (cons "TTYPE" *QJ-TRAY-TYPE*)
                                (cons "W" (qj:fmt *QJ-TRAY-W* 0)) (cons "H" (qj:fmt *QJ-TRAY-H* 0))
                                (cons "EL1" (qj:fmt *QJ-TRAY-EL1* 2)) (cons "EL2" (qj:fmt *QJ-TRAY-EL2* 2))
                                (cons "ZONE" *QJ-TRAY-ZONE*) (cons "ALIGN" (qj:assoc-get "ALIGN" kv "C"))
                                (cons "BEND" *QJ-TRAY-BEND*)))
             (qj:write-kv e new-kv)
             (qj:rebuild-all-corridor-gfx)
             (qj:refresh-ent-label e)
             (princ (strcat "\n[QJEDIT] 已更新桥架 " (qj:assoc-get "ID" kv "") " 并重建双线、配件与标注。"))
           )
         ))
        ((= kind "TRENCH")
         (setq *QJ-TR-SYS*   (qj:assoc-get "SYS" kv "ALL")
               *QJ-TR-W*     (qj:parse-real (qj:assoc-get "W" kv "600") 600.0)
               *QJ-TR-H*     (qj:parse-real (qj:assoc-get "H" kv "800") 800.0)
               *QJ-TR-TIERS* (qj:parse-int (qj:assoc-get "TIERS" kv "2") 2)
               *QJ-TR-EL1*   (qj:parse-real (qj:assoc-get "EL1" kv "-0.80") -0.80)
               *QJ-TR-EL2*   (qj:parse-real (qj:assoc-get "EL2" kv "-0.80") -0.80)
               *QJ-TR-ZONE*  (qj:assoc-get "ZONE" kv "OUT"))
         (if (qj:dlg-trench)
           (progn
             (setq new-kv (list (cons "KIND" "TRENCH") (cons "ID" (qj:assoc-get "ID" kv "G-001"))
                                (cons "SYS" *QJ-TR-SYS*) (cons "W" (qj:fmt *QJ-TR-W* 0))
                                (cons "H" (qj:fmt *QJ-TR-H* 0)) (cons "TIERS" (itoa *QJ-TR-TIERS*))
                                (cons "EL1" (qj:fmt *QJ-TR-EL1* 2)) (cons "EL2" (qj:fmt *QJ-TR-EL2* 2))
                                (cons "ZONE" *QJ-TR-ZONE*) (cons "ALIGN" (qj:assoc-get "ALIGN" kv "C")) (cons "BEND" "M")))
             (qj:write-kv e new-kv)
             (qj:rebuild-all-corridor-gfx)
             (qj:refresh-ent-label e)
             (princ (strcat "\n[QJEDIT] 已更新电缆沟 " (qj:assoc-get "ID" kv "") " 并重建双线、配件与标注。"))
           )
         ))
        ((= kind "WELL")
         (setq *QJ-WELL-ID*    (qj:assoc-get "ID" kv "DJ-01")
               *QJ-WELL-SYS*   (qj:assoc-get "SYS" kv "ALL")
               *QJ-WELL-W*     (qj:parse-real (qj:assoc-get "WW" kv "1200") 1200.0)
               *QJ-WELL-L*     (qj:parse-real (qj:assoc-get "WL" kv "1200") 1200.0)
               *QJ-WELL-H*     (qj:parse-real (qj:assoc-get "WH" kv "1400") 1400.0)
               *QJ-WELL-EL*    (qj:parse-real (qj:assoc-get "EL" kv "-1.20") -1.20)
               *QJ-WELL-EXTRA* (qj:parse-real (qj:assoc-get "EXTRA" kv "1.50") 1.50)
               *QJ-WELL-ZONE*  (qj:assoc-get "ZONE" kv "OUT")
               ctr (qj:ent-center e))
         (if (and ctr (qj:dlg-well))
           (progn
             ;; 原地按新尺寸重绘该电缆井及关联内框/标签
             (foreach k '("WELL_GFX" "WELL_LABEL")
               (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
               (if ss
                 (progn
                   (setq n (sslength ss) i 0)
                   (while (< i n)
                     (setq se (ssname ss i) skv (qj:read-kv se))
                     (if (and (= (qj:assoc-get "KIND" skv "") k)
                              (= (qj:assoc-get "PARENT" skv "") (qj:ent-handle e)))
                       (entdel se)
                     )
                     (setq i (1+ i))
                   )
                 )
               )
             )
             (entdel e)
             (qj:draw-well-entity ctr *QJ-WELL-ID* *QJ-WELL-SYS*
                                  *QJ-WELL-W* *QJ-WELL-L* *QJ-WELL-H*
                                  *QJ-WELL-EL* *QJ-WELL-EXTRA* *QJ-WELL-ZONE*)
             (qj:rebuild-all-corridor-gfx)
             (princ (strcat "\n[QJEDIT] 已按新尺寸重建电缆井 " *QJ-WELL-ID* " (" (qj:fmt *QJ-WELL-W* 0) "x" (qj:fmt *QJ-WELL-L* 0) "x" (qj:fmt *QJ-WELL-H* 0) ")。"))
           )
         ))
        ((= kind "PIPE")
         (setq *QJ-PIPE-SYS*  (qj:assoc-get "SYS" kv "P")
               *QJ-PIPE-MAT*  (qj:assoc-get "MAT" kv "SC")
               *QJ-PIPE-DN*   (qj:parse-real (qj:assoc-get "DN" kv "50") 50.0)
               *QJ-PIPE-CNT*  (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
               *QJ-PIPE-LAY*  (qj:assoc-get "LAY" kv "FC")
               *QJ-PIPE-EL1*  (qj:parse-real (qj:assoc-get "EL1" kv "-0.10") -0.10)
               *QJ-PIPE-EL2*  (qj:parse-real (qj:assoc-get "EL2" kv "-0.10") -0.10)
               *QJ-PIPE-ZONE* (qj:assoc-get "ZONE" kv "1F"))
         (if (qj:dlg-pipe)
           (progn
             (setq new-kv (list (cons "KIND" "PIPE") (cons "ID" (qj:assoc-get "ID" kv "P-001"))
                                (cons "SYS" *QJ-PIPE-SYS*) (cons "MAT" *QJ-PIPE-MAT*)
                                (cons "DN" (qj:fmt *QJ-PIPE-DN* 0)) (cons "CNT" (itoa *QJ-PIPE-CNT*))
                                (cons "LAY" *QJ-PIPE-LAY*) (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2))
                                (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2)) (cons "ZONE" *QJ-PIPE-ZONE*)))
             (qj:write-kv e new-kv)
             (setq ed (entget e))
             (entmod (subst (cons 8 (qj:lay-pipe-layer *QJ-PIPE-LAY*)) (assoc 8 ed) ed))
             (qj:refresh-ent-label e)
             (princ (strcat "\n[QJEDIT] 已更新埋管 " (qj:assoc-get "ID" kv "") " 属性、图层与标注。"))
           )
         ))
        (T (princ "\n[提示] 选中的图元不是 QJ 桥架、电缆沟、电缆井或埋管。"))
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.24 QJREDRAW
(defun c:QJREDRAW (/ cnt)
  (qj:begin-tx)
  (qj:init-env)
  (setq cnt (qj:rebuild-all-corridor-gfx))
  (princ (strcat "\n[QJREDRAW] 已根据中心线重建 " (itoa cnt) " 段桥架与电缆沟的双线及配件！"))
  (qj:end-tx)
  (princ)
)

;; 10.25 QJLAB — 批量重建全图侧旁防遮挡标注
(defun c:QJLAB (/ scene it cnt lst)
  (qj:begin-tx)
  (qj:init-env)
  (qj:delete-by-kind "LABEL")
  (setq scene (qj:scan-scene) cnt 0)
  (foreach lst (list (qj:assoc-get "TRAYS" scene nil)
                     (qj:assoc-get "TRENCHS" scene nil)
                     (qj:assoc-get "PIPES" scene nil))
    (foreach it lst (qj:make-route-label (nth 1 it)) (setq cnt (1+ cnt)))
  )
  (princ (strcat "\n[QJLAB] 已生成 " (itoa cnt) " 处侧旁防遮挡标注 (偏移=" (qj:fmt *QJ-LAB-OFF* 2) "x字高)。"))
  (qj:end-tx)
  (princ)
)

;; 10.26 QJHR
(defun c:QJHR (/ lent ed col)
  (setq lent (tblobjname "LAYER" "QJ_CABLE"))
  (if lent
    (progn
      (setq ed (entget lent) col (cdr (assoc 62 ed)))
      (entmod (subst (cons 62 (- col)) (assoc 62 ed) ed))
      (princ (strcat "\n[QJHR] 电缆路由线层 (QJ_CABLE) 已" (if (> col 0) "隐藏" "显示") "。"))
    )
    (princ "\n[提示] 尚未初始化 QJ_CABLE 图层。")
  )
  (princ)
)

;; 10.27 QJSTAT — 命令行完整汇总 (电缆/桥架+填充率/电缆沟/电缆井/埋管)
(defun c:QJSTAT (/ scene cables trays trenchs wells pipes spec-map tray-map tr-map well-map pipe-map fills
                   kv key prev len-m cnt grand-cab it f lim-pct warn-str)
  (setq scene   (qj:scan-scene)
        cables  (qj:collect-master-cables scene)
        trays   (qj:assoc-get "TRAYS" scene nil)
        trenchs (qj:assoc-get "TRENCHS" scene nil)
        wells   (qj:assoc-get "WELLS" scene nil)
        pipes   (qj:assoc-get "PIPES" scene nil)
        fills   (qj:calc-tray-fills scene))

  (princ "\n========================================================================")
  (princ "\n  QJRouteMac v1.1 工程量统计汇总 (1单位=1mm -> 输出单位: m / 座)")
  (princ "\n========================================================================")

  (setq spec-map nil grand-cab 0.0)
  (foreach kv cables
    (setq key (qj:assoc-get "SPEC" kv "未知规格")
          len-m (qj:parse-real (qj:assoc-get "LTOTAL" kv "0") 0.0)
          cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
          prev (qj:assoc-get key spec-map '(0 . 0.0)))
    (setq spec-map (qj:assoc-set key (cons (+ (car prev) cnt) (+ (cdr prev) len-m)) spec-map)
          grand-cab (+ grand-cab len-m))
  )
  (princ (strcat "\n[1] 电缆统计 (共 " (itoa (length cables)) " 条回路，合计总长 " (qj:fmt grand-cab 1) " m):"))
  (if (null spec-map) (princ "\n    (暂无已敷设电缆)")
    (foreach it spec-map (princ (strcat "\n    • " (car it) "  |  " (itoa (cadr it)) " 根  |  " (qj:fmt (cddr it) 1) " m")))
  )

  (setq tray-map nil)
  (foreach it trays
    (setq kv (nth 2 it)
          key (strcat (qj:assoc-get "SYS" kv "P") "-" (qj:assoc-get "TTYPE" kv "CT") "-" (qj:assoc-get "W" kv "300") "x" (qj:assoc-get "H" kv "150"))
          len-m (* 0.001 (qj:poly-total-len (nth 3 it)))
          tray-map (qj:assoc-set key (+ (qj:assoc-get key tray-map 0.0) len-m) tray-map))
  )
  (princ (strcat "\n[2] 桥架统计 (共 " (itoa (length trays)) " 段):"))
  (if (null tray-map) (princ "\n    (暂无桥架)")
    (foreach it tray-map (princ (strcat "\n    • " (car it) "  |  " (qj:fmt (cdr it) 2) " m")))
  )
  (if fills
    (foreach f fills
      (setq lim-pct (if (= (nth 5 f) "C") 50.0 40.0)
            warn-str (if (> (nth 4 f) lim-pct) "  <<< [超载! 建议扩容]" ""))
      (if (> (nth 1 f) 0)
        (princ (strcat "\n      -> 填充率 " (nth 0 f) " [" (nth 5 f) "]: " (itoa (nth 1 f)) "根, " (qj:fmt (nth 4 f) 1) "%" warn-str))
      )
    )
  )

  (setq tr-map nil)
  (foreach it trenchs
    (setq kv (nth 2 it)
          key (strcat "电缆沟 " (qj:assoc-get "W" kv "600") "x" (qj:assoc-get "H" kv "800") " (" (qj:assoc-get "TIERS" kv "2") "层支架)")
          len-m (* 0.001 (qj:poly-total-len (nth 3 it)))
          tr-map (qj:assoc-set key (+ (qj:assoc-get key tr-map 0.0) len-m) tr-map))
  )
  (princ (strcat "\n[3] 电缆沟统计 (共 " (itoa (length trenchs)) " 段):"))
  (if (null tr-map) (princ "\n    (暂无电缆沟)")
    (foreach it tr-map (princ (strcat "\n    • " (car it) "  |  " (qj:fmt (cdr it) 2) " m")))
  )

  (setq well-map nil)
  (foreach it wells
    (setq kv (nth 2 it)
          key (strcat "电缆井 " (qj:assoc-get "WW" kv "1200") "x" (qj:assoc-get "WL" kv "1200") "x" (qj:assoc-get "WH" kv "1400"))
          well-map (qj:assoc-set key (1+ (qj:assoc-get key well-map 0)) well-map))
  )
  (princ (strcat "\n[4] 电缆井统计 (共 " (itoa (length wells)) " 座):"))
  (if (null well-map) (princ "\n    (暂无电缆井)")
    (foreach it well-map (princ (strcat "\n    • " (car it) "  |  " (itoa (cdr it)) " 座")))
  )

  (setq pipe-map nil)
  (foreach it pipes
    (setq kv (nth 2 it) cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
          key (strcat (qj:assoc-get "MAT" kv "SC") (qj:assoc-get "DN" kv "50") "-" (qj:assoc-get "LAY" kv "FC"))
          len-m (* (float cnt) 0.001 (qj:poly-total-len (nth 3 it)))
          pipe-map (qj:assoc-set key (+ (qj:assoc-get key pipe-map 0.0) len-m) pipe-map))
  )
  (princ (strcat "\n[5] 埋管统计 (共 " (itoa (length pipes)) " 段，含并行管数折算单管长):"))
  (if (null pipe-map) (princ "\n    (暂无埋管)")
    (foreach it pipe-map (princ (strcat "\n    • " (car it) "  |  " (qj:fmt (cdr it) 2) " m")))
  )
  (princ "\n========================================================================")
  (princ)
)

;; 10.28 QJTABLE — 绘制全中文 CAD 统计表 (含桥架/电缆沟/电缆井/埋管)
(defun c:QJTABLE (/ scene cables trays trenchs wells pipes fills ins-pt rows headers col-ws h
                    kv spec-map it key prev len-m cnt grand-len f-str fill-item)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-table)
    (progn
      (setq scene   (qj:scan-scene)
            cables  (qj:collect-master-cables scene)
            trays   (qj:assoc-get "TRAYS" scene nil)
            trenchs (qj:assoc-get "TRENCHS" scene nil)
            wells   (qj:assoc-get "WELLS" scene nil)
            pipes   (qj:assoc-get "PIPES" scene nil)
            fills   (qj:calc-tray-fills scene)
            h       *QJ-TBL-H*)
      (setq ins-pt (getpoint "\n请点选 CAD 统计表左上角插入点: "))
      (if ins-pt
        (cond
          ((= *QJ-TBL-MODE* "DET")
           (setq headers '("电缆编号" "起点" "终点" "系统" "电缆型号规格" "根数" "桥架(m)" "沟道(m)" "埋管(m)" "垂直(m)" "预留(m)" "单根(m)" "总长(m)")
                 col-ws  (list (* 11 h) (* 11 h) (* 11 h) (* 5 h) (* 25 h) (* 5 h) (* 8 h) (* 8 h) (* 8 h) (* 8 h) (* 8 h) (* 9 h) (* 9 h))
                 rows nil grand-len 0.0)
           (foreach kv cables
             (setq grand-len (+ grand-len (qj:parse-real (qj:assoc-get "LTOTAL" kv "0") 0.0)))
             (setq rows (cons (list (qj:assoc-get "CID" kv "") (qj:assoc-get "FROM" kv "") (qj:assoc-get "TO" kv "")
                                    (qj:assoc-get "SYS" kv "") (qj:assoc-get "SPEC" kv "") (qj:assoc-get "CNT" kv "1")
                                    (qj:assoc-get "LTRAY" kv "0") (qj:assoc-get "LTRENCH" kv "0") (qj:assoc-get "LPIPE" kv "0")
                                    (qj:assoc-get "LVERT" kv "0") (qj:assoc-get "LTERM" kv "0")
                                    (qj:assoc-get "LSINGLE" kv "0") (qj:assoc-get "LTOTAL" kv "0")) rows))
           )
           (setq rows (append (reverse rows)
                              (list (list "合计" (strcat (itoa (length cables)) " 回路") "" "" "" "" "" "" "" "" "" "" (qj:fmt grand-len 1)))))
           (qj:draw-cad-table ins-pt "电缆自动敷设清册及 2.5D 分段长度明细表" headers col-ws rows h))

          ((= *QJ-TBL-MODE* "SUM")
           (setq spec-map nil grand-len 0.0)
           (foreach kv cables
             (setq key (qj:assoc-get "SPEC" kv "")
                   len-m (qj:parse-real (qj:assoc-get "LTOTAL" kv "0") 0.0)
                   cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
                   prev (qj:assoc-get key spec-map '(0 . 0.0)))
             (setq spec-map (qj:assoc-set key (cons (+ (car prev) cnt) (+ (cdr prev) len-m)) spec-map)
                   grand-len (+ grand-len len-m))
           )
           (setq headers '("序号" "电缆型号规格" "总根数" "汇总长度 (m)" "备注")
                 col-ws  (list (* 7 h) (* 30 h) (* 10 h) (* 14 h) (* 16 h))
                 rows nil cnt 1)
           (foreach it spec-map
             (setq rows (cons (list (itoa cnt) (car it) (itoa (cadr it)) (qj:fmt (cddr it) 1) "含预留及波形系数") rows)
                   cnt (1+ cnt))
           )
           (setq rows (append (reverse rows) (list (list "合计" "" "" (qj:fmt grand-len 1) ""))))
           (qj:draw-cad-table ins-pt "电缆工程量按型号规格汇总表" headers col-ws rows h))

          ((= *QJ-TBL-MODE* "BOM")
           (setq headers '("类别" "编号与规格" "系统 / 标高 / 敷设" "工程量" "备注 / 填充率")
                 col-ws  (list (* 10 h) (* 26 h) (* 16 h) (* 14 h) (* 18 h))
                 rows nil)
           (foreach it trays
             (setq kv (nth 2 it) key (qj:assoc-get "ID" kv "")
                   len-m (* 0.001 (qj:poly-total-len (nth 3 it)))
                   fill-item (assoc key fills)
                   f-str (if fill-item (strcat (itoa (nth 1 fill-item)) "根 / " (qj:fmt (nth 4 fill-item) 1) "%") "-"))
             (setq rows (cons (list "桥架"
                                    (strcat key " (" (qj:assoc-get "TTYPE" kv "CT") "-" (qj:assoc-get "W" kv "300") "x" (qj:assoc-get "H" kv "150") ")")
                                    (strcat (qj:assoc-get "SYS" kv "P") " EL" (qj:fmt-el (qj:parse-real (qj:assoc-get "EL1" kv "3.6") 3.6)))
                                    (strcat (qj:fmt len-m 2) " m") f-str) rows))
           )
           (foreach it trenchs
             (setq kv (nth 2 it) len-m (* 0.001 (qj:poly-total-len (nth 3 it))))
             (setq rows (cons (list "电缆沟"
                                    (strcat (qj:assoc-get "ID" kv "") " (" (qj:assoc-get "W" kv "600") "x" (qj:assoc-get "H" kv "800") ")")
                                    (strcat (qj:assoc-get "SYS" kv "ALL") " EL" (qj:fmt-el (qj:parse-real (qj:assoc-get "EL1" kv "-0.8") -0.8)))
                                    (strcat (qj:fmt len-m 2) " m")
                                    (strcat (qj:assoc-get "TIERS" kv "2") "层支架")) rows))
           )
           (foreach it wells
             (setq kv (nth 2 it))
             (setq rows (cons (list "电缆井"
                                    (strcat (qj:assoc-get "ID" kv "") " (" (qj:assoc-get "WW" kv "1200") "x" (qj:assoc-get "WL" kv "1200") "x" (qj:assoc-get "WH" kv "1400") ")")
                                    (strcat (qj:assoc-get "SYS" kv "ALL") " EL" (qj:fmt-el (qj:parse-real (qj:assoc-get "EL" kv "-1.2") -1.2)))
                                    "1 座"
                                    (strcat "盘留 " (qj:assoc-get "EXTRA" kv "1.5") "m")) rows))
           )
           (foreach it pipes
             (setq kv (nth 2 it) cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
                   len-m (* (float cnt) 0.001 (qj:poly-total-len (nth 3 it))))
             (setq rows (cons (list "埋管"
                                    (strcat (qj:assoc-get "ID" kv "") " (" (if (> cnt 1) (strcat (itoa cnt) "x") "")
                                            (qj:assoc-get "MAT" kv "SC") (qj:assoc-get "DN" kv "50") ")")
                                    (strcat (qj:assoc-get "SYS" kv "P") " / " (qj:assoc-get "LAY" kv "FC"))
                                    (strcat (qj:fmt len-m 2) " m") "-") rows))
           )
           (qj:draw-cad-table ins-pt "桥架、电缆沟、电缆井与埋管工程量汇总表" headers col-ws (reverse rows) h))
        )
      )
      (if *QJ-TBL-EXP* (qj:export-snapshot))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.29 QJEXPORT
(defun c:QJEXPORT ()
  (qj:export-snapshot)
  (princ)
)

;; 10.30 QJCLEAN
(defun c:QJCLEAN (/ opt cnt k)
  (qj:begin-tx)
  (initget "Trace Cable Label Table All")
  (setq opt (getkword "\n清理类别 [高亮检查(T)/电缆路由线(C)/标注文字(L)/统计表格(B)/全部QJ图元(A)] <T>: "))
  (if (null opt) (setq opt "Trace"))
  (setq cnt 0)
  (cond
    ((= opt "Trace") (setq cnt (qj:delete-by-kind "TRACE_GFX")))
    ((= opt "Cable") (setq cnt (+ (qj:delete-by-kind "CABLE") (qj:delete-by-kind "VDROP") (qj:delete-by-kind "TRACE_GFX"))))
    ((= opt "Label") (setq cnt (+ (qj:delete-by-kind "LABEL") (qj:delete-by-kind "EQ_LABEL") (qj:delete-by-kind "WELL_LABEL") (qj:delete-by-kind "NODE_LABEL"))))
    ((= opt "Table") (setq cnt (qj:delete-by-kind "TABLE_GFX")))
    ((= opt "All")
     (foreach k '("TRACE_GFX" "CABLE" "VDROP" "LABEL" "EQ_LABEL" "WELL_LABEL" "NODE_LABEL" "TABLE_GFX"
                  "TRAY_GFX" "TRENCH_GFX" "TRAY" "TRENCH" "WELL" "WELL_GFX" "PIPE" "EQ" "EQ_GFX" "NODE")
       (setq cnt (+ cnt (qj:delete-by-kind k)))
     ))
  )
  (princ (strcat "\n[QJCLEAN] 已安全清理 " (itoa cnt) " 个图元。"))
  (qj:end-tx)
  (princ)
)

;; 10.31 QJDIAG — 命令行输出全图 2.5D 拓扑图逐项诊断明细 (桥架/沟/井/管/设备连通排查)
(defun c:QJDIAG (/ scene graph gnodes adj eq-vmap rv-lim
                   trays trenchs wells pipes nodes eqs
                   it kv pts p1 p2 id sys w el1 el2 ctr ww wl tag cur-eq ed-lst ed syss diag
                   edge-cnt gn wv w-rids)
  (setq scene   (qj:scan-scene)
        graph   (qj:build-graph scene)
        gnodes  (nth 0 graph)
        adj     (nth 1 graph)
        eq-vmap (nth 2 graph)
        rv-lim  (nth 4 graph)
        trays   (qj:assoc-get "TRAYS" scene nil)
        trenchs (qj:assoc-get "TRENCHS" scene nil)
        wells   (qj:assoc-get "WELLS" scene nil)
        pipes   (qj:assoc-get "PIPES" scene nil)
        nodes   (qj:assoc-get "NODES" scene nil)
        eqs     (qj:assoc-get "EQS" scene nil)
        edge-cnt 0)
  (foreach it adj (setq edge-cnt (+ edge-cnt (length (cdr it)))))
  (setq edge-cnt (/ edge-cnt 2))

  (princ "\n========================================================================")
  (princ (strcat "\n  QJDIAG 2.5D 拓扑诊断明细 (QJRouteMac " *QJ-VERSION* ")"))
  (princ "\n========================================================================")
  (princ (strcat "\n  参数: 吸附容差=" (qj:fmt *QJ-SNAP-TOL* 0) "mm | 设备上桥阈值=" (qj:fmt *QJ-ATTACH-TOL* 0)
                 "mm | 标高容差=" (qj:fmt *QJ-EL-TOL* 2) "m | 系统隔离=" (if *QJ-STRICT-SYS* "开" "关")))
  (princ (strcat "\n  实体: 桥架=" (itoa (length trays)) " | 电缆沟=" (itoa (length trenchs))
                 " | 电缆井=" (itoa (length wells)) " | 埋管=" (itoa (length pipes))
                 " | 节点=" (itoa (length nodes)) " | 设备=" (itoa (length eqs))))
  (princ (strcat "\n  图谱: 路由顶点=" (itoa rv-lim) " | 总顶点=" (itoa (length gnodes)) " | 无向边=" (itoa edge-cnt)))

  (princ "\n  [路由明细]")
  (foreach it (append trays (append trenchs pipes))
    (setq kv (nth 2 it) pts (nth 3 it) p1 (car pts) p2 (last pts)
          id (qj:assoc-get "ID" kv "") sys (qj:assoc-get "SYS" kv "")
          w  (qj:assoc-get (if (= (qj:assoc-get "KIND" kv "") "PIPE") "DN" "W") kv "")
          el1 (qj:assoc-get "EL1" kv "0") el2 (qj:assoc-get "EL2" kv el1))
    (princ (strcat "\n    • " (qj:assoc-get "KIND" kv "") " " id " [SYS=" sys " W/DN=" w " EL=" el1 "->" el2
                   "] 顶点=" (itoa (length pts)) " 起点(" (qj:fmt (car p1) 0) "," (qj:fmt (cadr p1) 0)
                   ")->终点(" (qj:fmt (car p2) 0) "," (qj:fmt (cadr p2) 0) ")"))
  )

  (if wells
    (progn
      (princ "\n  [电缆井连通明细]")
      (foreach it wells
        (setq kv (nth 2 it) ctr (nth 3 it) id (qj:assoc-get "ID" kv "")
              ww (qj:assoc-get "WW" kv "1200") wl (qj:assoc-get "WL" kv "1200")
              el1 (qj:assoc-get "EL" kv "-1.20")
              wv nil w-rids nil)
        (foreach gn gnodes
          (if (and (< (car gn) rv-lim) (<= (qj:dist2d ctr (nth 1 gn)) 1.0)
                   (<= (abs (- (qj:parse-real el1 -1.2) (nth 2 gn))) 0.05))
            (setq wv (car gn))
          )
        )
        (setq ed-lst (if wv (qj:assoc-get wv adj nil) nil))
        (foreach ed ed-lst
          (if (not (member (nth 1 ed) w-rids)) (setq w-rids (cons (nth 1 ed) w-rids)))
        )
        (princ (strcat "\n    • 电缆井 " id " (" ww "x" wl " EL=" el1 ") 中心("
                       (qj:fmt (car ctr) 0) "," (qj:fmt (cadr ctr) 0) ") | 连通边=" (itoa (length ed-lst))
                       (if (> (length ed-lst) 0) " [OK]" " [未接入路由!]")))
      )
    )
  )

  (princ "\n  [设备挂载明细]")
  (foreach it eqs
    (setq kv (nth 2 it) ctr (nth 3 it) tag (qj:trim (strcase (qj:assoc-get "TAG" kv "")))
          cur-eq (assoc tag eq-vmap)
          ed-lst (if cur-eq (qj:assoc-get (nth 1 cur-eq) adj nil) nil)
          syss nil
          diag (qj:nearest-route-dist-for-eq it scene nil))
    (foreach ed ed-lst
      (if (not (member (nth 3 ed) syss)) (setq syss (cons (nth 3 ed) syss)))
    )
    (princ (strcat "\n    • " tag " (" (qj:fmt (car ctr) 0) "," (qj:fmt (cadr ctr) 0)
                   " EL=" (qj:assoc-get "EL" kv "0") " " (qj:assoc-get "W" kv "500") "x" (qj:assoc-get "D" kv "400")
                   ") | 挂接边=" (itoa (length ed-lst))
                   " 系统=" (if syss (qj:join syss "/") "无")
                   " | 最近=" (nth 2 diag) " (" (qj:fmt (* 0.001 (nth 0 diag)) 2) "m)"
                   (if (> (length ed-lst) 0) " [已接入]" " [孤岛!]")))
  )
  (princ "\n========================================================================")
  (princ)
)

;; 10.32 QJHEAT — 桥架填充率与埋管穿管率彩色热力图 (绿安全 / 黄预警 / 红超载，支持立即一键扩容!)
(defun c:QJHEAT (/ scene fills pfills f pf pts mid-p ang nvec lpt col lbl rec st
                   ok-t warn-t over-t ok-p warn-p over-p opt)
  (qj:begin-tx)
  (qj:init-env)
  (qj:delete-by-kind "TRACE_GFX")
  (setq scene  (qj:scan-scene)
        fills  (qj:calc-tray-fills scene)
        pfills (qj:calc-pipe-fills scene)
        ok-t 0 warn-t 0 over-t 0 ok-p 0 warn-p 0 over-p 0)

  (princ "\n========================================================================")
  (princ "\n  QJHEAT 桥架填充率 & 埋管穿管率热力图 (绿=安全 | 黄=预警 | 红=超载)")
  (princ "\n========================================================================")

  ;; 桥架热力渲染
  (foreach f fills
    (setq st  (nth 10 f)
          rec (nth 11 f)
          pts (qj:get-ent-pts (nth 6 f))
          col (cond ((= st "OVER") 1) ((= st "WARN") 2) (T 3)))
    (cond ((= st "OVER") (setq over-t (1+ over-t)))
          ((= st "WARN") (setq warn-t (1+ warn-t)))
          (T             (setq ok-t   (1+ ok-t))))
    (if (>= (length pts) 2)
      (progn
        (qj:draw-lwpoly pts nil (* (if (= st "OVER") 0.65 0.40) *QJ-SCALE*)
                        "QJ_CHECK" col (list (cons "KIND" "TRACE_GFX")))
        (setq mid-p (list (* 0.5 (+ (car (car pts)) (car (cadr pts))))
                          (* 0.5 (+ (cadr (car pts)) (cadr (cadr pts)))))
              ang   (angle (car pts) (cadr pts))
              nvec  (qj:upright-normal ang)
              lpt   (qj:vadd mid-p (qj:vscale nvec (+ (* 0.5 (nth 7 f)) (* 1.35 *QJ-TXT-H*))))
              lbl   (strcat (nth 0 f) " " (qj:fmt (nth 4 f) 1) "% (" (itoa (nth 1 f)) "根)"
                            (if (= st "OVER")
                              (strcat " [超载->建议" (qj:fmt (car rec) 0) "x" (qj:fmt (cadr rec) 0) "]")
                              (if (= st "WARN") " [预警]" " [安全]"))))
        (qj:draw-mtext lpt lbl (* 0.85 *QJ-TXT-H*) ang "QJ_CHECK" col 8 (list (cons "KIND" "TRACE_GFX")))
      )
    )
    (princ (strcat "\n  [桥架] " (nth 0 f) " (" (qj:fmt (nth 7 f) 0) "x" (qj:fmt (nth 8 f) 0) " " (nth 5 f)
                   ") | " (itoa (nth 1 f)) "根 | 填充率=" (qj:fmt (nth 4 f) 1) "% (限" (qj:fmt (nth 9 f) 0) "%) | "
                   (cond ((= st "OVER") (strcat "超载 -> 建议 " (qj:fmt (car rec) 0) "x" (qj:fmt (cadr rec) 0)))
                         ((= st "WARN") "接近限值预警")
                         (T "安全"))))
  )

  ;; 埋管热力渲染
  (foreach pf pfills
    (setq st  (nth 13 pf)
          rec (nth 14 pf)
          pts (qj:get-ent-pts (nth 1 pf))
          col (cond ((member st '("OVER_FILL" "OVER_DIA")) 1)
                    ((member st '("OVER_BEND" "WARN")) 2)
                    (T 3)))
    (cond ((member st '("OVER_FILL" "OVER_DIA")) (setq over-p (1+ over-p)))
          ((member st '("OVER_BEND" "WARN"))     (setq warn-p (1+ warn-p)))
          (T                                     (setq ok-p   (1+ ok-p))))
    (if (>= (length pts) 2)
      (progn
        (qj:draw-lwpoly pts nil (* (if (= col 1) 0.50 0.30) *QJ-SCALE*)
                        "QJ_CHECK" col (list (cons "KIND" "TRACE_GFX")))
        (setq mid-p (list (* 0.5 (+ (car (car pts)) (car (cadr pts))))
                          (* 0.5 (+ (cadr (car pts)) (cadr (cadr pts)))))
              ang   (angle (car pts) (cadr pts))
              nvec  (qj:upright-normal ang)
              lpt   (qj:vadd mid-p (qj:vscale nvec (* 1.25 *QJ-TXT-H*)))
              lbl   (strcat (nth 0 pf) " " (qj:fmt (nth 6 pf) 1) "%"
                            (cond ((member st '("OVER_FILL" "OVER_DIA")) (strcat " [超载->建议DN" (qj:fmt (car rec) 0) "]"))
                                  ((= st "OVER_BEND") (strcat " [" (itoa (nth 11 pf)) "弯/" (qj:fmt (nth 10 pf) 1) "m 需过线盒]"))
                                  ((= st "WARN") " [预警]")
                                  (T " [安全]"))))
        (qj:draw-mtext lpt lbl (* 0.80 *QJ-TXT-H*) ang "QJ_CHECK" col 8 (list (cons "KIND" "TRACE_GFX")))
      )
    )
    (princ (strcat "\n  [埋管] " (nth 0 pf) " (DN" (qj:assoc-get "DN" (nth 2 pf) "50")
                   ", " (itoa (nth 11 pf)) "弯/" (qj:fmt (nth 10 pf) 1) "m) | " (itoa (nth 3 pf))
                   "根 | 穿管率=" (qj:fmt (nth 6 pf) 1) "% | "
                   (cond ((= st "OVER_FILL") (strcat "穿管率超限 -> 建议 DN" (qj:fmt (car rec) 0)))
                         ((= st "OVER_DIA")  (strcat "管径<1.5D -> 建议 DN" (qj:fmt (car rec) 0)))
                         ((= st "OVER_BEND") (strcat "超长>" (qj:fmt (nth 12 pf) 0) "m 需增过线盒"))
                         ((= st "WARN")      "接近限值预警")
                         (T                  "安全"))))
  )

  (princ (strcat "\n>> 热力统计: 桥架[安全=" (itoa ok-t) " 预警=" (itoa warn-t) " 超载=" (itoa over-t)
                 "] | 埋管[安全=" (itoa ok-p) " 预警/弯头=" (itoa warn-p) " 超载=" (itoa over-p) "]"))
  (princ "\n>> 热力图层位于 QJ_CHECK，随时可运行 QJCLEAN T 清除。")
  (if (> (+ over-t over-p) 0)
    (progn
      (initget "Yes No")
      (setq opt (getkword (strcat "\n检测到 " (itoa (+ over-t over-p)) " 段超载路由，是否立即一键自动扩容/升档 [是(Y)/否(N)] <N>: ")))
      (if (= opt "Yes")
        (progn
          (qj:delete-by-kind "TRACE_GFX")
          (qj:do-auto-upgrade)
        )
      )
    )
  )
  (princ "\n========================================================================")
  (qj:end-tx)
  (princ)
)

;; 10.33 QJUPGRADE — 一键自动扩容全部超载桥架并反推升档超载埋管管径
(defun c:QJUPGRADE ()
  (qj:begin-tx)
  (qj:init-env)
  (qj:delete-by-kind "TRACE_GFX")
  (princ "\n[QJUPGRADE] 正在扫描全图超载桥架与埋管并按国标序列自动扩容...")
  (qj:do-auto-upgrade)
  (qj:end-tx)
  (princ)
)

;; 10.34 QJPANEL — 导出 v1.2 拓扑快照并启动 macOS 原生伴生工作台 (QJRoutePanel.app)
(defun c:QJPANEL (/ json-path ptr-fp can-start launched)
  (qj:init-env)
  (setq json-path (qj:export-snapshot))
  (setq ptr-fp (open "/tmp/qj_route_latest.txt" "w"))
  (if ptr-fp
    (progn
      (write-line json-path ptr-fp)
      (close ptr-fp)
    )
  )
  (setq can-start (not (null (member (type startapp) '(SUBR EXRXSUBR))))
        launched  nil)
  (if (and can-start (findfile *QJ-PANEL-APP*))
    (setq launched (or (startapp *QJ-PANEL-APP*)
                       (startapp (strcat *QJ-PANEL-APP* "/Contents/MacOS/QJRoutePanel"))))
  )
  (if launched
    (princ (strcat "\n[QJPANEL] 已启动 macOS 伴生工作台 QJRoutePanel.app，自动加载快照:\n  " json-path))
    (progn
      (princ (strcat "\n[QJPANEL] 拓扑快照已导出至: " json-path))
      (princ (strcat "\n  请在 Finder 双击打开 QJRoutePanel.app，或在终端运行:\n  python3 \"" *QJ-PANEL-SCRIPT* "\" \"" json-path "\""))
    )
  )
  (princ)
)

;; 10.35 QJSYNC — 同步 macOS 伴生工作台生成的扩容方案与电缆清册 (_qj_sync.csv) 回写至 DWG
(defun c:QJSYNC (/ dir base def-path fpath fp line cols cmd scene graph
                   trays pipes it kv tid pid ent new-kv
                   up-t up-p cab-ok cab-fail cid ftag ttag sys spec cnt od locked via-id res)
  (qj:begin-tx)
  (qj:init-env)
  (setq dir  (getvar "DWGPREFIX")
        base (getvar "DWGNAME"))
  (if (or (null dir) (= dir "")) (setq dir "/tmp/"))
  (if (qj:ends-with-ci base ".DWG") (setq base (substr base 1 (- (strlen base) 4))))
  (setq def-path (strcat dir base "_qj_sync.csv"))
  (if (findfile def-path)
    (setq fpath def-path)
    (setq fpath (getfiled "选择伴生面板生成的回写文件 (*_qj_sync.csv)" dir "csv" 0))
  )
  (if (and fpath (findfile fpath))
    (progn
      (setq scene  (qj:scan-scene)
            trays  (qj:assoc-get "TRAYS" scene nil)
            pipes  (qj:assoc-get "PIPES" scene nil)
            up-t 0 up-p 0 cab-ok 0 cab-fail 0
            fp (open fpath "r"))
      (if fp
        (progn
          ;; 第 1 遍: 先应用所有桥架扩容 & 埋管升档指令
          (while (setq line (read-line fp))
            (if (and (/= (qj:trim line) "") (/= (substr (qj:trim line) 1 1) "#"))
              (progn
                (setq cols (qj:split-csv line)
                      cmd  (strcase (qj:trim (if cols (car cols) ""))))
                (cond
                  ((and (= cmd "UPGRADE_TRAY") (>= (length cols) 4))
                   (setq tid (qj:trim (nth 1 cols)))
                   (foreach it trays
                     (setq kv (nth 2 it) ent (nth 1 it))
                     (if (= (strcase (qj:assoc-get "ID" kv "")) (strcase tid))
                       (progn
                         (setq new-kv (qj:assoc-set "W" (qj:trim (nth 2 cols))
                                        (qj:assoc-set "H" (qj:trim (nth 3 cols)) kv)))
                         (qj:write-kv ent new-kv)
                         (qj:refresh-ent-label ent)
                         (setq up-t (1+ up-t))
                       )
                     )
                   ))
                  ((and (= cmd "UPGRADE_PIPE") (>= (length cols) 3))
                   (setq pid (qj:trim (nth 1 cols)))
                   (foreach it pipes
                     (setq kv (nth 2 it) ent (nth 1 it))
                     (if (= (strcase (qj:assoc-get "ID" kv "")) (strcase pid))
                       (progn
                         (setq new-kv (qj:assoc-set "DN" (qj:trim (nth 2 cols)) kv))
                         (qj:write-kv ent new-kv)
                         (qj:refresh-ent-label ent)
                         (setq up-p (1+ up-p))
                       )
                     )
                   ))
                )
              )
            )
          )
          (close fp)
          (if (> up-t 0) (qj:rebuild-all-corridor-gfx))

          ;; 第 2 遍: 重新建图并按同步指令批量敷设/更新电缆
          (setq scene (qj:scan-scene)
                graph (qj:build-graph scene)
                fp    (open fpath "r"))
          (while (setq line (read-line fp))
            (if (and (/= (qj:trim line) "") (/= (substr (qj:trim line) 1 1) "#"))
              (progn
                (setq cols (qj:split-csv line)
                      cmd  (strcase (qj:trim (if cols (car cols) ""))))
                (if (and (= cmd "CABLE") (>= (length cols) 8))
                  (progn
                    (setq cid    (qj:trim (nth 1 cols))
                          ftag   (qj:trim (nth 2 cols))
                          ttag   (qj:trim (nth 3 cols))
                          sys    (strcase (qj:trim (nth 4 cols)))
                          spec   (qj:trim (nth 5 cols))
                          cnt    (max 1 (qj:parse-int (nth 6 cols) 1))
                          od     (qj:parse-real (nth 7 cols) 20.0)
                          locked (and (> (length cols) 8) (= (qj:trim (nth 8 cols)) "1")))
                    (if (= sys "") (setq sys "P"))
                    (if (and (/= cid "") (/= ftag "") (/= ttag ""))
                      (progn
                        (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od nil nil locked))
                        (if res (setq cab-ok (1+ cab-ok)) (setq cab-fail (1+ cab-fail)))
                      )
                    )
                  )
                )
              )
            )
          )
          (close fp)
          (princ (strcat "\n[QJSYNC 完成] 桥架扩容=" (itoa up-t) " | 埋管升档=" (itoa up-p)
                         " | 电缆敷设成功=" (itoa cab-ok) " | 失败=" (itoa cab-fail)))
        )
      )
    )
    (princ "\n[提示] 未找到回写同步文件，请先在 macOS 伴生面板点击“生成 CAD 回写方案”。")
  )
  (qj:end-tx)
  (princ)
)

(princ (strcat "\n[QJRouteMac " *QJ-VERSION* "] 加载成功！(macOS 纯 AutoLISP 桥架/电缆沟/电缆井/埋管/热力图/伴生面板系统)"))
(princ "\n输入 QJHELP 查看全部 35 条命令速查表；运行 QJPANEL 启动 macOS 伴生工作台与 Excel 导出。")
(princ)
