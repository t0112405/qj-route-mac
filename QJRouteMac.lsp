;;; ============================================================================
;;; QJRouteMac.lsp — macOS AutoCAD 电气桥架、埋管与电缆自动敷设辅助设计系统 (Phase 1 MVP)
;;; ============================================================================
;;; 专属适配: AutoCAD for Mac (100% 纯经典 AutoLISP + DXF，零 vl-*/vla-*/vlax-* 依赖)
;;; 适用场景:
;;;   1. 工业厂房 / 变配电所 / 建筑强弱电与消防平面桥架、埋管及电缆敷设设计
;;;   2. 分布式光伏交流/直流侧 (逆变器 -> 并网柜 -> 箱变) 桥架与埋管路由算量
;;; 默认单位: 1 绘图单位 = 1 mm (标高与统计输出自动换算为米 m)
;;; 配套面板: QJRouteMac.dcl (同目录 UTF-8 中文面板，缺失时自动回退内置 ASCII 面板)
;;;
;;; 核心命令速查 (输入 QJHELP 查看完整列表):
;;;   QJINIT    - 一键初始化 QJ_* 标准图层、线型、安全字体与 XDATA 应用程序
;;;   QJSET     - 全局工程参数设置 (比例/字高/吸附容差/自动上桥阈值/波形系数/取整)
;;;   QJTRAY    - 交互式绘制双线桥架 (支持中心/左/右对齐、45度/圆弧弯通、自动三通/四通/立交避让)
;;;   QJ2TRAY   - 选中普通 LINE/LWPOLYLINE 一键批量转为双线桥架网络
;;;   QJPIPE    - 绘制埋管/保护管 (按规范弯曲半径自动倒圆角、按敷设方式分图层与线型)
;;;   QJ2PIPE   - 选中普通 LINE/LWPOLYLINE 一键转为智能埋管路由
;;;   QJT2P     - 桥架引出转埋管至设备 (自动创建转接点并精确计入垂直引下高差)
;;;   QJEQ      - 布置标准电气设备块 (柜/箱/逆变器/并网柜/箱变/电机, 自动递增位号)
;;;   QJBIND    - 无损挂载设备属性到图纸已有图块/闭合框 (无需重画底图设备!)
;;;   QJNODE    - 放置跨层竖井传送门(RISER)/标高转换(DROP)/手孔井(WELL)/过线盒(JB)
;;;   QJLINK    - 点选起点->终点设备，沿桥架/埋管/竖井 2.5D 自动寻路敷设电缆并算量
;;;   QJAUTO    - 批量重算全图所有未锁定电缆路径 (改完桥架/埋管后一键刷新)
;;;   QJIMPORT  - 导入电缆清册 CSV (原生支持 LVSingleLine.lsp 导出表及标准表) 并批量敷设
;;;   QJTRACE   - 高亮巡检任意电缆完整 2.5D 路径并在命令行打印分段算量明细
;;;   QJREROUTE - 为已敷设电缆指定必经桥架/埋管或禁行段，重新寻路并锁定
;;;   QJEDIT    - 快速修改已有桥架或埋管的规格、系统与标高并联动重建双线
;;;   QJREDRAW  - 拉伸/移动桥架中心线后，一键重建全图双线轮廓、三通、四通与立交避让
;;;   QJLAB     - 智能批量标注桥架与埋管 (自动沿线正向对齐 + MTEXT 背景遮罩置顶)
;;;   QJHR      - 一键显隐 QJ_CABLE 电缆路由示意线图层
;;;   QJSTAT    - 命令行即时汇总电缆规格、桥架/埋管长度及每段桥架填充率预览
;;;   QJTABLE   - 绘制全中文 CAD 统计表 (逐条明细 / 规格汇总 / 桥架埋管BOM)
;;;   QJEXPORT  - 导出标准 JSON 拓扑快照 (预留 Phase 3 macOS 伴生面板协议) 与 CSV 清单
;;;   QJCLEAN   - 按类别安全清理高亮检查标记、电缆线、标注或统计表
;;; ============================================================================


;;; ============================================================================
;;; 1. 全局会话配置与国标工程参数库
;;; ============================================================================

(setq *QJ-VERSION* "1.0.0-Mac-Phase1")
(setq *QJ-APP* "QJ_ROUTE_APP")
(setq *QJ-DCL-PATH* "/Users/zhujie/notebooklm learn/cadlisp/qj-route-mac/QJRouteMac.dcl")
(setq *QJ-DCL-PATH-ALT* "/Users/zhujie/notebooklm learn/cadlisp/QJRouteMac.dcl")

;; 图纸与标注默认参数 (1单位 = 1mm)
(if (null *QJ-SCALE*)       (setq *QJ-SCALE*       100.0))  ; 出图比例分母 (100 = 1:100)
(if (null *QJ-TXT-H*)       (setq *QJ-TXT-H*       250.0))  ; 标注字高 (mm, 1:100 下约 2.5mm)
(if (null *QJ-TBL-H*)       (setq *QJ-TBL-H*       300.0))  ; CAD 表格字高 (mm)
(if (null *QJ-LABEL-MASK*)  (setq *QJ-LABEL-MASK*  T))      ; MTEXT 背景遮罩 + 置顶
(if (null *QJ-TEXT-STYLE*)  (setq *QJ-TEXT-STYLE*  nil))    ; 用户指定字体样式 (nil=自动识别)
(if (null *QJ-RES-STYLE*)   (setq *QJ-RES-STYLE*   nil))    ; 缓存的健康字体样式

;; 拓扑与路由默认参数
(if (null *QJ-SNAP-TOL*)    (setq *QJ-SNAP-TOL*    150.0))  ; 路由节点吸附容差 (mm)
(if (null *QJ-ATTACH-TOL*)  (setq *QJ-ATTACH-TOL*  3000.0)) ; 设备自动就近上桥/入管最大允许距离 (mm)
(if (null *QJ-EL-TOL*)      (setq *QJ-EL-TOL*      0.05))   ; 同标高判定容差 (m)
(if (null *QJ-STRICT-SYS*)  (setq *QJ-STRICT-SYS*  T))      ; 严格强弱电/系统隔离
(if (null *QJ-PIPE-WEIGHT*) (setq *QJ-PIPE-WEIGHT* 1.15))   ; 埋管寻路权重系数 (鼓励优先走桥架)
(if (null *QJ-DROP-WEIGHT*) (setq *QJ-DROP-WEIGHT* 1.30))   ; 虚拟引出段寻路权重系数

;; 算量口径默认参数 (对标 GB 50217)
(if (null *QJ-K-WAVE*)      (setq *QJ-K-WAVE*      1.025))  ; 波形/驰度附加系数 (2.5%)
(if (null *QJ-ROUND-MODE*)  (setq *QJ-ROUND-MODE*  "0.5"))  ; 取整: "0.1" / "0.5" / "1.0"
(if (null *QJ-TERM-HEAD*)   (setq *QJ-TERM-HEAD*   0.0))    ; 额外终端头制作余量 (m/端, 0=已含在设备预留内)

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
(if (null *QJ-EQ-TYPE*)     (setq *QJ-EQ-TYPE*     "BOX"))
(if (null *QJ-EQ-TAG*)      (setq *QJ-EQ-TAG*      "AL-1F-01"))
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
(if (null *QJ-CAB-ID*)      (setq *QJ-CAB-ID*      "W01"))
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

;; 系统目录: (代码 中文标签 桥架图层 颜色)
(setq *QJ-SYS-LIST*
  '(("P"  "P - 强电电力" "QJ_TRAY_P"  1)
    ("E"  "E - 消防应急" "QJ_TRAY_E"  30)
    ("C"  "C - 弱电控制" "QJ_TRAY_C"  4)
    ("DC" "DC - 光伏直流" "QJ_TRAY_DC" 3))
)

;; 桥架类型: (代码 显示名)
(setq *QJ-TTYPE-LIST*
  '(("CT" "CT - 槽式桥架")
    ("PT" "PT - 托盘式桥架")
    ("TT" "TT - 梯级式桥架")
    ("FT" "FT - 防火耐火桥架"))
)

;; 常用桥架规格预设: (显示名 宽W 高H)
(setq *QJ-TRAY-PRESETS*
  '(("100 x 50 (分支/控制)"   100.0 50.0)
    ("150 x 100 (小型动力)"  150.0 100.0)
    ("200 x 100 (常用动力)"  200.0 100.0)
    ("200 x 150 (中型动力)"  200.0 150.0)
    ("300 x 100 (常规主干)"  300.0 100.0)
    ("300 x 150 (主干常用)"  300.0 150.0)
    ("400 x 150 (大主干)"    400.0 150.0)
    ("400 x 200 (重型主干)"  400.0 200.0)
    ("500 x 200 (配电室干线)" 500.0 200.0)
    ("600 x 200 (大型干线)"  600.0 200.0)
    ("800 x 200 (超大干线)"  800.0 200.0)
    ("自定义规格"            nil   nil))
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

;; 常用管径 DN (mm)
(setq *QJ-DN-LIST*
  '(20.0 25.0 32.0 40.0 50.0 65.0 80.0 100.0 125.0 150.0 200.0)
)

;; 敷设方式: (代码 显示名 图层 默认标高 默认弯曲倍数)
(setq *QJ-LAY-LIST*
  '(("FC" "FC - 地面/楼板暗敷" "QJ_PIPE_FC" -0.10 6.0)
    ("WC" "WC - 墙内暗敷"      "QJ_PIPE_WC"  1.50 6.0)
    ("CC" "CC - 顶板/吊顶暗敷" "QJ_PIPE_CC"  3.20 6.0)
    ("DB" "DB - 室外直埋/排管" "QJ_PIPE_DB" -0.80 10.0)
    ("WE" "WE - 沿墙/明敷保护管" "QJ_PIPE_WE" 2.50 6.0))
)

;; 设备类型模板: (代码 显示名 默认名称 默认EL 默认预留m 默认进线 宽mm 深mm)
(setq *QJ-EQ-TEMPLATES*
  '(("CAB"   "CAB - 高低压开关柜/馈线柜" "低压馈线柜"   0.00 2.00 "BOT" 800.0  600.0)
    ("BOX"   "BOX - 配电箱/动力控制箱"   "动力配电箱"   1.50 1.50 "BOT" 500.0  300.0)
    ("INV"   "INV - 光伏组串逆变器"      "光伏逆变器"   1.50 1.50 "BOT" 700.0  400.0)
    ("ACBOX" "ACBOX - 光伏并网柜/汇流柜" "光伏并网柜"   0.00 2.00 "BOT" 800.0  600.0)
    ("XFMR"  "XFMR - 变压器/箱式变电站"  "箱式变电站"   0.00 2.50 "BOT" 1600.0 1000.0)
    ("MOT"   "MOT - 电机/水泵/风机"      "三相电机"     0.30 0.80 "SID" 500.0  500.0)
    ("DEV"   "DEV - 通用电气设备"        "电气设备"     1.20 1.00 "BOT" 500.0  400.0))
)

;; 节点类型模板: (代码 显示名 默认附加盘留m)
(setq *QJ-NODE-TEMPLATES*
  '(("RISER" "RISER - 跨层竖井传送门 (同编号跨层连通)" 0.00)
    ("DROP"  "DROP - 同层标高转换/引上引下节点"        0.00)
    ("TRANS" "TRANS - 桥架转埋管衔接节点"              0.00)
    ("WELL"  "WELL - 室外手孔井/电缆井 (自动计盘留)"   1.50)
    ("JB"    "JB - 过线盒/分支接线盒"                  0.30))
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

(defun qj:trim (s / len i j ch)
  (if (not (and s (= (type s) 'STR)))
    ""
    (progn
      (setq len (strlen s) i 1 j len)
      (while (and (<= i len) (member (substr s i 1) '(" " "\t" "\r" "\n")))
        (setq i (1+ i))
      )
      (while (and (>= j i) (member (substr s j 1) '(" " "\t" "\r" "\n")))
        (setq j (1- j))
      )
      (if (> i j) "" (substr s i (1+ (- j i))))
    )
  )
)

(defun qj:split (s delim / len dlen i start res ch)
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

;; 支持带双引号字段的 CSV 行解析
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
            (if (= (substr hay i nlen) needle)
              (setq found i)
              (setq i (1+ i))
            )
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
  (if (= tr "")
    fallback
    (progn
      (setq v (distof tr 2))
      (if v (float v) fallback)
    )
  )
)

(defun qj:parse-int (s fallback / tr v)
  (setq tr (qj:trim s))
  (if (= tr "")
    fallback
    (progn
      (setq v (distof tr 2))
      (if v (fix (+ v (if (>= v 0.0) 0.5 -0.5))) fallback)
    )
  )
)

(defun qj:fmt (val prec / )
  (if (numberp val) (rtos (float val) 2 prec) "0")
)

(defun qj:fmt-el (el / s)
  (setq s (rtos (float el) 2 2))
  (if (>= el 0.0) (strcat "+" s) s)
)

;; 字符串内最后一段数字自动递增 (如 AL-1F-01 -> AL-1F-02, 1#INV -> 2#INV, W09 -> W10)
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

(defun qj:assoc-set (k v alist / p)
  (setq p (assoc k alist))
  (if p
    (subst (cons k v) p alist)
    (append alist (list (cons k v)))
  )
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

;; 左侧单位法向量 (旋转 +90 度)
(defun qj:vleft (u) (list (- (cadr u)) (car u)))

;; 点 p 到线段 ab 的投影: 返回 (dist t-param proj-pt)
(defun qj:pt-seg-proj (p a b / dx dy l2 tv qx qy d)
  (setq dx (- (car b) (car a))
        dy (- (cadr b) (cadr a))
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

;; 无限直线 (p1,d1) 与 (p2,d2) 交点，平行返回 nil
(defun qj:line-line-int (p1 d1 p2 d2 / det dp tv)
  (setq det (qj:vcross d1 d2))
  (if (< (abs det) 1e-9)
    nil
    (progn
      (setq dp (qj:vsub p2 p1)
            tv (/ (qj:vcross dp d2) det))
      (qj:vadd p1 (qj:vscale d1 tv))
    )
  )
)

;; 线段 a1-a2 与 b1-b2 交点: 返回 (t1 t2 pt) 或 nil
(defun qj:seg-seg-int (a1 a2 b1 b2 eps / da db det dp t1 t2)
  (setq da  (qj:vsub a2 a1)
        db  (qj:vsub b2 b1)
        det (qj:vcross da db))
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

;; 1D 区间减法: 从 [lo, hi] 中剔除所有 gaps ((g1 . g2) ...), 返回剩余可见区间列表
(defun qj:subtract-intervals (lo hi gaps / sorted cur res g glo ghi)
  (if (<= hi lo)
    nil
    (if (null gaps)
      (list (cons lo hi))
      (progn
        (setq sorted (qj:merge-sort gaps (function (lambda (x y) (< (car x) (car y)))))
              cur lo
              res nil)
        (foreach g sorted
          (setq glo (max lo (car g))
                ghi (min hi (cdr g)))
          (if (< glo ghi)
            (progn
              (if (> glo (+ cur 1e-4))
                (setq res (cons (cons cur glo) res))
              )
              (if (> ghi cur) (setq cur ghi))
            )
          )
        )
        (if (> hi (+ cur 1e-4))
          (setq res (cons (cons cur hi) res))
        )
        (reverse res)
      )
    )
  )
)

;; 折线按偏移量 dist (正=左侧, 负=右侧) 生成偏移中心线顶点
(defun qj:offset-poly-pts (pts dist / n i p0 p1 p2 u1 u2 n1 n2 a1 a2 b1 b2 inter res)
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
           (setq p0 (nth (1- i) pts)
                 p1 (nth i pts)
                 p2 (nth (1+ i) pts)
                 u1 (qj:vnorm (qj:vsub p1 p0))
                 u2 (qj:vnorm (qj:vsub p2 p1))
                 n1 (qj:vleft u1)
                 n2 (qj:vleft u2)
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
(defun qj:lookup-cable-od (spec / up found it d p1 p2 parts core-n area core-s total-a)
  (setq found nil)
  (if (and (= (type spec) 'STR) (> (strlen spec) 0))
    (progn
      (setq up (strcase (qj:str-replace (qj:trim spec) "*" "X")))
      (foreach it *QJ-CABLE-CATALOG*
        (if (and (null found)
                 (= (strcase (qj:str-replace (car it) "*" "X")) up))
          (setq found (cadr it))
        )
      )
      ;; 若未完全匹配，尝试按 "4X150+1X70" 或 "5X16" 等尾部核心截面匹配
      (if (null found)
        (foreach it *QJ-CABLE-CATALOG*
          (if (and (null found)
                   (qj:ends-with-ci (qj:str-replace (car it) "*" "X") up))
            (setq found (cadr it))
          )
        )
      )
      ;; 仍未命中则按芯数与截面积经验公式估算: OD ~= 2.15 * sqrt(sum(n_i * S_i)) + 7.5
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
          (if (> total-a 0.0)
            (setq found (+ 7.5 (* 2.15 (sqrt total-a))))
            (setq found 22.0)
          )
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

;; 自动检测当前图纸健康中文样式 (绝不裸 entmake 假 TTF 样式以防 Mac 字体黑块)
(defun qj:style-usable-p (sty-name / ent ed f4 f4u h)
  (if (not (and sty-name (= (type sty-name) 'STR) (> (strlen sty-name) 0)))
    nil
    (progn
      (setq ent (tblobjname "STYLE" sty-name))
      (if (not ent)
        (not (null (tblsearch "STYLE" sty-name)))
        (progn
          (setq ed  (entget ent '("ACAD"))
                f4  (if (assoc 4 ed) (cdr (assoc 4 ed)) "")
                f4u (strcase f4)
                h   (if (assoc 40 ed) (cdr (assoc 40 ed)) 0.0))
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
     ;; 1. 优先复用图纸已有正常显示中文的样式
     (setq ss (ssget "_X" '((0 . "TEXT,MTEXT"))))
     (if ss
       (progn
         (setq n (sslength ss) lim (if (> n 250) 250 n) i 0)
         (while (and (< i lim) (null found))
           (setq e   (ssname ss i)
                 ed  (if e (entget e) nil)
                 lay (if (and ed (assoc 8 ed)) (strcase (cdr (assoc 8 ed))) "")
                 txt (if (and ed (assoc 1 ed)) (cdr (assoc 1 ed)) "")
                 sty (if (and ed (assoc 7 ed)) (cdr (assoc 7 ed)) ""))
           (if (and (not (qj:str-find lay "QJ_"))
                    (qj:has-non-ascii txt)
                    (qj:style-usable-p sty))
             (setq found sty)
           )
           (setq i (1+ i))
         )
       )
     )
     ;; 2. 沿用当前 TEXTSTYLE
     (if (null found)
       (progn
         (setq cur (getvar "TEXTSTYLE"))
         (if (qj:style-usable-p cur) (setq found cur))
       )
     )
     ;; 3. 扫描 STYLE 表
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

;; 加载标准线型 (优先 acadiso.lin / acad.lin，失败则纯 DXF 兜底)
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
      (list '(0 . "LAYER")
            '(100 . "AcDbSymbolTableRecord")
            '(100 . "AcDbLayerTableRecord")
            (cons 2 name)
            '(70 . 0)
            (cons 62 color)
            (cons 6 lt))
    )
  )
)

(defun qj:init-env ()
  (regapp *QJ-APP*)
  (qj:ensure-ltype "DASHED")
  (qj:ensure-ltype "CENTER")
  (qj:ensure-ltype "DASHDOT")
  (qj:ensure-ltype "PHANTOM")
  (qj:ensure-layer "QJ_TRAY_CL"  8   "CENTER")
  (qj:ensure-layer "QJ_TRAY_P"   1   "Continuous")
  (qj:ensure-layer "QJ_TRAY_E"   30  "Continuous")
  (qj:ensure-layer "QJ_TRAY_C"   4   "Continuous")
  (qj:ensure-layer "QJ_TRAY_DC"  3   "Continuous")
  (qj:ensure-layer "QJ_TRAY_FIT" 7   "Continuous")
  (qj:ensure-layer "QJ_PIPE_FC"  5   "DASHED")
  (qj:ensure-layer "QJ_PIPE_WC"  6   "DASHED")
  (qj:ensure-layer "QJ_PIPE_CC"  4   "DASHDOT")
  (qj:ensure-layer "QJ_PIPE_DB"  32  "PHANTOM")
  (qj:ensure-layer "QJ_PIPE_WE"  2   "Continuous")
  (qj:ensure-layer "QJ_EQ"       2   "Continuous")
  (qj:ensure-layer "QJ_NODE"     6   "Continuous")
  (qj:ensure-layer "QJ_CABLE"    140 "Continuous")
  (qj:ensure-layer "QJ_ANNO"     7   "Continuous")
  (qj:ensure-layer "QJ_TABLE"    7   "Continuous")
  (qj:ensure-layer "QJ_CHECK"    1   "Continuous")
  (setq *QJ-RES-STYLE* nil)
  (qj:resolve-text-style)
)

;; 获取系统对应的桥架图层与色号
(defun qj:sys-tray-layer (sys / it)
  (setq it (assoc (strcase sys) *QJ-SYS-LIST*))
  (if it (nth 2 it) "QJ_TRAY_P")
)

(defun qj:sys-color (sys / it)
  (setq it (assoc (strcase sys) *QJ-SYS-LIST*))
  (if it (nth 3 it) 1)
)

(defun qj:lay-pipe-layer (lay / it)
  (setq it (assoc (strcase lay) *QJ-LAY-LIST*))
  (if it (nth 2 it) "QJ_PIPE_FC")
)

;; XDATA 读写: 统一以 "KEY=VALUE" 编码写入 1000 组码 (超长自动安全截断至 220 字节防 DXF 拒绝)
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
      (foreach e ent-list
        (if (and e (entget e)) (ssadd e ss))
      )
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

;; 基础 DXF 图元创建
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

;; 带可选凸度与线宽的 LWPOLYLINE: vlist = ((pt . bulge) ...) 或 (pt1 pt2 ...)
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
      (if kv
        (setq ed (append ed (list (list -3 (cons *QJ-APP* (qj:kv-to-xd kv))))))
      )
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

;; 带绘图区背景遮罩的 MTEXT (attach: 1=左上 4=左中 5=正中 6=右中)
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
        (list (cons 50 a) '(90 . 3) '(63 . 256) '(45 . 1.18) '(441 . 0))
        (list (cons 50 a))
      )
      (if kv (list (list -3 (cons *QJ-APP* (qj:kv-to-xd kv)))) nil)
    )
  )
  (setq res (entmakex ed))
  (if (and res *QJ-LABEL-MASK*) (qj:move-ents-to-top (list res)))
  res
)

;; 从 LINE 或 LWPOLYLINE 提取顶点及真实几何长度 (支持含圆弧凸度的埋管)
(defun qj:sample-arc (p1 p2 bulge steps / dx dy c theta r ht h cx cy a1 da k pts)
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
            k     0
            pts   nil)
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
             ((= (car pair) 42)
              (setq cur-b (cdr pair)))
           )
         )
         (if cur-pt (setq raw (cons (cons cur-pt cur-b) raw)))
         (setq vpts (reverse raw) n (length vpts) i 0 pts nil)
         (while (< i (1- n))
           (setq p1 (car (nth i vpts))
                 b  (cdr (nth i vpts))
                 p2 (car (nth (1+ i) vpts)))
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

;; 精确计算含圆弧凸度段长度
(defun qj:seg-arc-len (p1 p2 bulge / c theta r)
  (setq c (qj:dist2d p1 p2))
  (if (or (< c 1e-9) (< (abs bulge) 1e-6))
    c
    (progn
      (setq theta (* 4.0 (atan (abs bulge)))
            r     (/ c (* 2.0 (sin (/ theta 2.0)))))
      (* r theta)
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

;; 计算实体中心点 (兼容 INSERT / CIRCLE / LWPOLYLINE / LINE)
(defun qj:ent-center (ent / ed etype pts sx sy n p)
  (setq ed (if ent (entget ent) nil))
  (if (not ed)
    nil
    (progn
      (setq etype (cdr (assoc 0 ed)))
      (cond
        ((member etype '("INSERT" "CIRCLE" "ARC" "POINT" "TEXT" "MTEXT"))
         (qj:pt2d (cdr (assoc 10 ed))))
        ((member etype '("LINE" "LWPOLYLINE"))
         (setq pts (qj:get-ent-pts ent) n (length pts) sx 0.0 sy 0.0)
         (if (> n 0)
           (progn
             (foreach p pts (setq sx (+ sx (car p)) sy (+ sy (cadr p))))
             (list (/ sx (float n)) (/ sy (float n)))
           )
           nil
         ))
        (T nil)
      )
    )
  )
)

;; 获取实体下一个可用编号 (如 T-001, P-001, N-001)
(defun qj:next-entity-id (kind prefix / ss n i e kv id max-n num)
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
  (strcat prefix (qj:pad-int (1+ max-n) 3))
)


;;; ============================================================================
;;; 4. DCL 加载与中文可视化对话框 (含纯 ASCII 兜底，彻底防 Mac 乱码)
;;; ============================================================================

(defun qj:write-ascii-dcl (filepath / fp)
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
          "  : popup_list { key = \"pop_eqtype\"; label = \"Type:\"; edit_width = 24; }"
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
          "  : toggle { key = \"tg_mask\"; label = \"Mask MTEXT\"; }"
          "  : edit_box { key = \"ed_snap\"; label = \"Snap(mm):\"; edit_width = 8; }"
          "  : edit_box { key = \"ed_attach\"; label = \"Attach(mm):\"; edit_width = 8; }"
          "  : edit_box { key = \"ed_wpipe\"; label = \"PipeWeight:\"; edit_width = 8; }"
          "  : toggle { key = \"tg_strict\"; label = \"Strict System Isolation\"; }"
          "  : edit_box { key = \"ed_kwave\"; label = \"K_wave:\"; edit_width = 8; }"
          "  : popup_list { key = \"pop_round\"; label = \"Round:\"; edit_width = 14; }"
          "  : edit_box { key = \"ed_term_head\"; label = \"TermHead(m):\"; edit_width = 8; }"
          "  ok_cancel; }"
          "qj_table_dlg : dialog { label = \"Table & Export (QJTABLE)\";"
          "  : radio_column { key = \"rg_tmode\"; : radio_button { key = \"rb_tb_det\"; label = \"Detail Schedule\"; } : radio_button { key = \"rb_tb_sum\"; label = \"Spec Summary\"; } : radio_button { key = \"rb_tb_bom\"; label = \"Tray/Pipe BOM\"; } }"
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

(defun qj:fill-list (key items idx)
  (start_list key)
  (foreach it items (add_list it))
  (end_list)
  (if (and idx (>= idx 0) (< idx (length items)))
    (set_tile key (itoa idx))
    (set_tile key "0")
  )
)

;; 桥架参数对话框
(defun qj:dlg-tray (/ dcl-id ok sys-idx tt-idx pre-idx i it sys-names tt-names pre-names)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_tray_dlg" dcl-id))
    (progn
      (setq sys-names (mapcar 'cadr *QJ-SYS-LIST*)
            tt-names  (mapcar 'cadr *QJ-TTYPE-LIST*)
            pre-names (mapcar 'car *QJ-TRAY-PRESETS*))
      (setq sys-idx (qj:list-pos *QJ-TRAY-SYS* (mapcar 'car *QJ-SYS-LIST*))
            tt-idx  (qj:list-pos *QJ-TRAY-TYPE* (mapcar 'car *QJ-TTYPE-LIST*)))
      (setq pre-idx (1- (length *QJ-TRAY-PRESETS*)) i 0)
      (foreach it *QJ-TRAY-PRESETS*
        (if (and (cadr it) (= (cadr it) *QJ-TRAY-W*) (= (caddr it) *QJ-TRAY-H*))
          (setq pre-idx i)
        )
        (setq i (1+ i))
      )
      (qj:fill-list "pop_sys" sys-names (if sys-idx sys-idx 0))
      (qj:fill-list "pop_ttype" tt-names (if tt-idx tt-idx 0))
      (qj:fill-list "pop_preset" pre-names pre-idx)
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
      (action_tile "ed_el1"
        "(set_tile \"ed_el2\" $value)")
      (action_tile "accept"
        "(progn
           (setq *QJ-TRAY-SYS*    (car (nth (atoi (get_tile \"pop_sys\")) *QJ-SYS-LIST*))
                 *QJ-TRAY-TYPE*   (car (nth (atoi (get_tile \"pop_ttype\")) *QJ-TTYPE-LIST*))
                 *QJ-TRAY-W*      (max 50.0 (qj:parse-real (get_tile \"ed_w\") *QJ-TRAY-W*))
                 *QJ-TRAY-H*      (max 25.0 (qj:parse-real (get_tile \"ed_h\") *QJ-TRAY-H*))
                 *QJ-TRAY-EL1*    (qj:parse-real (get_tile \"ed_el1\") *QJ-TRAY-EL1*)
                 *QJ-TRAY-EL2*    (qj:parse-real (get_tile \"ed_el2\") *QJ-TRAY-EL2*)
                 *QJ-TRAY-ZONE*   (qj:trim (get_tile \"ed_zone\"))
                 *QJ-TRAY-AUTOLAB* (= (get_tile \"tg_label\") \"1\")
                 *QJ-TRAY-ALIGN*  (cond ((= (get_tile \"rg_align\") \"rb_al_l\") \"L\")
                                        ((= (get_tile \"rg_align\") \"rb_al_r\") \"R\")
                                        (T \"C\"))
                 *QJ-TRAY-BEND*   (if (= (get_tile \"rg_bend\") \"rb_bd_a\") \"A\" \"M\"))
           (if (= *QJ-TRAY-ZONE* \"\") (setq *QJ-TRAY-ZONE* \"1F\"))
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

;; 设备参数对话框
(defun qj:dlg-eq (/ dcl-id ok idx)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_eq_dlg" dcl-id))
    (progn
      (setq idx (qj:list-pos *QJ-EQ-TYPE* (mapcar 'car *QJ-EQ-TEMPLATES*)))
      (qj:fill-list "pop_eqtype" (mapcar 'cadr *QJ-EQ-TEMPLATES*) (if idx idx 1))
      (set_tile "ed_tag" *QJ-EQ-TAG*)
      (set_tile "ed_name" *QJ-EQ-NAME*)
      (set_tile "ed_el" (qj:fmt *QJ-EQ-EL* 2))
      (set_tile "ed_res" (qj:fmt *QJ-EQ-RES* 2))
      (set_tile "ed_zone" *QJ-EQ-ZONE*)
      (set_tile "rg_entry" (cond ((= *QJ-EQ-ENTRY* "TOP") "rb_en_top") ((= *QJ-EQ-ENTRY* "SID") "rb_en_sid") (T "rb_en_bot")))

      (action_tile "pop_eqtype"
        "(progn
           (setq _t (nth (atoi $value) *QJ-EQ-TEMPLATES*))
           (set_tile \"ed_name\" (nth 2 _t))
           (set_tile \"ed_el\"   (qj:fmt (nth 3 _t) 2))
           (set_tile \"ed_res\"  (qj:fmt (nth 4 _t) 2))
           (set_tile \"rg_entry\" (cond ((= (nth 5 _t) \"TOP\") \"rb_en_top\")
                                        ((= (nth 5 _t) \"SID\") \"rb_en_sid\")
                                        (T \"rb_en_bot\"))))")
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
           (if (= *QJ-EQ-TAG* \"\") (setq *QJ-EQ-TAG* \"EQ-01\"))
           (if (= *QJ-EQ-ZONE* \"\") (setq *QJ-EQ-ZONE* \"1F\"))
           (done_dialog 1))")
      (setq ok (= (start_dialog) 1))
    )
  )
  (if dcl-id (unload_dialog dcl-id))
  ok
)

;; 节点/竖井对话框
(defun qj:dlg-node (/ dcl-id ok idx sys-opts sidx)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_node_dlg" dcl-id))
    (progn
      (setq sys-opts '("ALL" "P" "E" "C" "DC"))
      (setq idx (qj:list-pos *QJ-NODE-TYPE* (mapcar 'car *QJ-NODE-TEMPLATES*))
            sidx (qj:list-pos *QJ-NODE-SYS* sys-opts))
      (qj:fill-list "pop_ntype" (mapcar 'cadr *QJ-NODE-TEMPLATES*) (if idx idx 0))
      (qj:fill-list "pop_sys" '("ALL - 全系统" "P - 强电" "E - 消防" "C - 弱电" "DC - 直流") (if sidx sidx 0))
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
           (setq _sopts '(\"ALL\" \"P\" \"E\" \"C\" \"DC\"))
           (setq *QJ-NODE-TYPE*   (car (nth (atoi (get_tile \"pop_ntype\")) *QJ-NODE-TEMPLATES*))
                 *QJ-NODE-PORTAL* (qj:trim (get_tile \"ed_portal\"))
                 *QJ-NODE-SYS*    (nth (atoi (get_tile \"pop_sys\")) _sopts)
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

;; 电缆敷设参数对话框
(defun qj:dlg-link (from-tag to-tag / dcl-id ok sidx cidx i it)
  (setq dcl-id (qj:load-dcl) ok nil)
  (if (and dcl-id (new_dialog "qj_link_dlg" dcl-id))
    (progn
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

      (action_tile "pop_spec"
        "(progn
           (setq _c (nth (atoi $value) *QJ-CABLE-CATALOG*))
           (if (/= (car _c) \"自定义型号规格\")
             (progn
               (set_tile \"ed_spec\" (car _c))
               (set_tile \"ed_od\" (qj:fmt (cadr _c) 1))
               (setq _si (qj:list-pos (caddr _c) (mapcar 'car *QJ-SYS-LIST*)))
               (if _si (set_tile \"pop_sys\" (itoa _si))))))")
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
           (if (= *QJ-CAB-ID* \"\") (setq *QJ-CAB-ID* \"W01\"))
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
      (set_tile "tg_mask" (if *QJ-LABEL-MASK* "1" "0"))
      (set_tile "ed_snap" (qj:fmt *QJ-SNAP-TOL* 0))
      (set_tile "ed_attach" (qj:fmt *QJ-ATTACH-TOL* 0))
      (set_tile "ed_wpipe" (qj:fmt *QJ-PIPE-WEIGHT* 2))
      (set_tile "tg_strict" (if *QJ-STRICT-SYS* "1" "0"))
      (set_tile "ed_kwave" (qj:fmt *QJ-K-WAVE* 3))
      (qj:fill-list "pop_round" '("保留 0.1 m" "向上进至 0.5 m" "向上进至 1.0 m") (if ridx ridx 1))
      (set_tile "ed_term_head" (qj:fmt *QJ-TERM-HEAD* 2))

      (action_tile "accept"
        "(progn
           (setq _rl '(\"0.1\" \"0.5\" \"1.0\"))
           (setq *QJ-SCALE*       (max 1.0 (qj:parse-real (get_tile \"ed_scale\") 100.0))
                 *QJ-TXT-H*       (max 10.0 (qj:parse-real (get_tile \"ed_txth\") 250.0))
                 *QJ-LABEL-MASK*  (= (get_tile \"tg_mask\") \"1\")
                 *QJ-SNAP-TOL*    (max 10.0 (qj:parse-real (get_tile \"ed_snap\") 150.0))
                 *QJ-ATTACH-TOL*  (max 100.0 (qj:parse-real (get_tile \"ed_attach\") 3000.0))
                 *QJ-PIPE-WEIGHT* (max 0.5 (qj:parse-real (get_tile \"ed_wpipe\") 1.15))
                 *QJ-STRICT-SYS*  (= (get_tile \"tg_strict\") \"1\")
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
;;; 5. 桥架双线与自动配件引擎 (中心线唯一权威 + 1D 边线区间裁剪)
;;; ============================================================================
;; 桥架段数据结构:
;;   (list idx tray-idx p1 p2 len u nleft w h sys el1 el2 bend-mode parent-hdl lay)
;; 索引:
;;   0:idx 1:tray-idx 2:p1 3:p2 4:len 5:u 6:nleft 7:w 8:h 9:sys 10:el1 11:el2 12:bend 13:hdl 14:lay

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

;; 比较两条立交桥架谁在下层 (返回 T 表示 seg-a 在下层需要断线避让)
(defun qj:seg-is-lower (sa sb / ela elb sysa sysb wa wb)
  (setq ela (* 0.5 (+ (nth 10 sa) (nth 11 sa)))
        elb (* 0.5 (+ (nth 10 sb) (nth 11 sb)))
        sysa (nth 9 sa) sysb (nth 9 sb)
        wa (nth 7 sa) wb (nth 7 sb))
  (cond
    ((< (+ ela *QJ-EL-TOL*) elb) T)
    ((> (- ela *QJ-EL-TOL*) elb) nil)
    ;; 标高相近但系统不同: 弱电 C 让位于强电/消防/直流
    ((and (= sysa "C") (/= sysb "C")) T)
    ((and (/= sysa "C") (= sysb "C")) nil)
    ((< wa wb) T)
    ((> wa wb) nil)
    (T (< (nth 0 sa) (nth 0 sb)))
  )
)

;; 计算单个桥架段上的某点标高 (线性插值)
(defun qj:seg-el-at (seg tv)
  (+ (nth 10 seg) (* tv (- (nth 11 seg) (nth 10 seg))))
)

;; 重建当前空间内全部桥架的双线轮廓、弯通、三通、四通、变径及立交跨越断线
(defun qj:rebuild-all-tray-gfx (/ ss n i e kv pts pn k p1 p2 d u nl w h sys el1 el2 bmode hdl lay
                                   segs sidx tidx total-len acc-len e1 e2
                                   l-trim-s l-trim-e r-trim-s r-trim-e l-gaps r-gaps cap-s cap-e
                                   sa sb j cross-v dot-v half-ang hw miter-d corner-l corner-r
                                   int-r t1 t2 ipt ela elb sin-a half-span gap-pad
                                   proj dist-p tv-p side-sgn end-pt o-pt trim-d
                                   pl1 pl2 pr1 pr2 l-vis r-vis g1 g2 sp1 sp2 gfx-kv
                                   fit-cnt red-d oa1 oa2 ob1 ob2 s1 s2)
  (qj:delete-by-kind "TRAY_GFX")
  (setq segs nil sidx 0 tidx 0)
  (setq ss (qj:ssget-curtab (list '(0 . "LWPOLYLINE,LINE") (list -3 (list *QJ-APP*)))))
  (if (not ss)
    0
    (progn
      ;; 1. 拆解所有桥架中心线为直线子段
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (= (qj:assoc-get "KIND" kv "") "TRAY")
          (progn
            (setq pts (qj:get-ent-pts e) pn (length pts))
            (if (>= pn 2)
              (progn
                (setq w     (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
                      h     (qj:parse-real (qj:assoc-get "H" kv "150") 150.0)
                      sys   (strcase (qj:assoc-get "SYS" kv "P"))
                      el1   (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
                      el2   (qj:parse-real (qj:assoc-get "EL2" kv (qj:fmt el1 2)) el1)
                      bmode (strcase (qj:assoc-get "BEND" kv "M"))
                      hdl   (qj:ent-handle e)
                      lay   (qj:sys-tray-layer sys)
                      total-len (max 1e-6 (qj:poly-total-len pts))
                      acc-len 0.0
                      k 0)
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

      ;; 2. 初始化每段的左右壁起止修剪、开口区间列表、端盖标记
      ;; 使用关联表按 seg-idx 存储状态
      (setq l-trim-s nil l-trim-e nil r-trim-s nil r-trim-e nil
            l-gaps nil r-gaps nil cap-s nil cap-e nil fit-cnt 0)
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

      ;; 3. 同条桥架相邻转角弯通计算 (斜切 45° 或圆弧弯通)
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
                ;; 计算内外角斜切偏移距离
                (setq half-ang (* 0.5 (atan (abs cross-v) (max -0.999 (min 0.999 dot-v))))
                      miter-d  (* hw (/ (sin half-ang) (max 0.15 (cos half-ang)))))
                (setq miter-d (min miter-d (* 0.42 (min (nth 4 sa) (nth 4 sb)))))
                (setq gfx-kv (list (cons "KIND" "TRAY_GFX") (cons "PARENT" (nth 13 sa))))
                (if (> cross-v 0.0)
                  ;; 左转: 左侧为内角(缩短), 右侧为外角(延长或斜切)
                  (progn
                    (setq l-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) miter-d) l-trim-e)
                          l-trim-s (qj:assoc-set (nth 0 sb) miter-d l-trim-s))
                    (if (= (nth 12 sa) "A")
                      ;; 圆弧弯通: 外侧与内侧连接弧
                      (progn
                        (setq trim-d (min (* 1.2 miter-d) (* 0.42 (min (nth 4 sa) (nth 4 sb)))))
                        (setq r-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) trim-d) r-trim-e)
                              r-trim-s (qj:assoc-set (nth 0 sb) trim-d r-trim-s))
                        (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) trim-d)))
                                           (qj:vscale (nth 6 sa) (- hw)))
                              oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) trim-d))
                                           (qj:vscale (nth 6 sb) (- hw))))
                        (qj:draw-arc-seg oa1 oa2 (qj:tan (* 0.5 half-ang)) (nth 14 sa) nil gfx-kv)
                      )
                      ;; 45度斜切弯通: 外侧齐平中心交点再切 45° 斜边
                      (progn
                        (setq trim-d (min (* 0.35 (nth 7 sa)) (* 0.35 (min (nth 4 sa) (nth 4 sb)))))
                        (setq r-trim-e (qj:assoc-set (nth 0 sa) (+ (nth 4 sa) (- miter-d trim-d)) r-trim-e)
                              r-trim-s (qj:assoc-set (nth 0 sb) (- trim-d miter-d) r-trim-s))
                        (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (qj:assoc-get (nth 0 sa) r-trim-e (nth 4 sa))))
                                           (qj:vscale (nth 6 sa) (- hw)))
                              oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) (qj:assoc-get (nth 0 sb) r-trim-s 0.0)))
                                           (qj:vscale (nth 6 sb) (- hw))))
                        (qj:draw-line oa1 oa2 (nth 14 sa) nil gfx-kv)
                      )
                    )
                    ;; 内角转角拼接线 (标示弯通)
                    (setq corner-l (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d)))
                                            (qj:vscale (nth 6 sa) hw))
                          corner-r (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d)))
                                            (qj:vscale (nth 6 sa) (- hw))))
                    (qj:draw-line corner-l corner-r "QJ_TRAY_FIT" nil gfx-kv)
                    (setq fit-cnt (1+ fit-cnt))
                  )
                  ;; 右转: 右侧为内角(缩短), 左侧为外角
                  (progn
                    (setq r-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) miter-d) r-trim-e)
                          r-trim-s (qj:assoc-set (nth 0 sb) miter-d r-trim-s))
                    (if (= (nth 12 sa) "A")
                      (progn
                        (setq trim-d (min (* 1.2 miter-d) (* 0.42 (min (nth 4 sa) (nth 4 sb)))))
                        (setq l-trim-e (qj:assoc-set (nth 0 sa) (- (nth 4 sa) trim-d) l-trim-e)
                              l-trim-s (qj:assoc-set (nth 0 sb) trim-d l-trim-s))
                        (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) trim-d)))
                                           (qj:vscale (nth 6 sa) hw))
                              oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) trim-d))
                                           (qj:vscale (nth 6 sb) hw)))
                        (qj:draw-arc-seg oa1 oa2 (- (qj:tan (* 0.5 half-ang))) (nth 14 sa) nil gfx-kv)
                      )
                      (progn
                        (setq trim-d (min (* 0.35 (nth 7 sa)) (* 0.35 (min (nth 4 sa) (nth 4 sb)))))
                        (setq l-trim-e (qj:assoc-set (nth 0 sa) (+ (nth 4 sa) (- miter-d trim-d)) l-trim-e)
                              l-trim-s (qj:assoc-set (nth 0 sb) (- trim-d miter-d) l-trim-s))
                        (setq oa1 (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (qj:assoc-get (nth 0 sa) l-trim-e (nth 4 sa))))
                                           (qj:vscale (nth 6 sa) hw))
                              oa2 (qj:vadd (qj:vadd (nth 2 sb) (qj:vscale (nth 5 sb) (qj:assoc-get (nth 0 sb) l-trim-s 0.0)))
                                           (qj:vscale (nth 6 sb) hw)))
                        (qj:draw-line oa1 oa2 (nth 14 sa) nil gfx-kv)
                      )
                    )
                    (setq corner-l (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d)))
                                            (qj:vscale (nth 6 sa) hw))
                          corner-r (qj:vadd (qj:vadd (nth 2 sa) (qj:vscale (nth 5 sa) (- (nth 4 sa) miter-d)))
                                            (qj:vscale (nth 6 sa) (- hw))))
                    (qj:draw-line corner-l corner-r "QJ_TRAY_FIT" nil gfx-kv)
                    (setq fit-cnt (1+ fit-cnt))
                  )
                )
              )
            )
          )
        )
        (setq i (1+ i))
      )

      ;; 4. 跨桥架拓扑衔接: 三通 / 四通 / 变径 / 立交跨越断线
      (setq i 0)
      (while (< i n)
        (setq sa (nth i segs) j (1+ i))
        (while (< j n)
          (setq sb (nth j segs))
          (if (not (and (= (nth 1 sa) (nth 1 sb)) (<= (abs (- i j)) 1)))
            (progn
              (setq gfx-kv (list (cons "KIND" "TRAY_GFX") (cons "PARENT" (nth 13 sa))))
              ;; 4a. 检查端点-端点衔接 (变径或变标高)
              (foreach ep-pair (list (list (nth 2 sa) T (nth 2 sb) T (nth 10 sa) (nth 10 sb))
                                     (list (nth 2 sa) T (nth 3 sb) nil (nth 10 sa) (nth 11 sb))
                                     (list (nth 3 sa) nil (nth 2 sb) T (nth 11 sa) (nth 10 sb))
                                     (list (nth 3 sa) nil (nth 3 sb) nil (nth 11 sa) (nth 11 sb)))
                (if (< (qj:dist2d (nth 0 ep-pair) (nth 2 ep-pair)) *QJ-SNAP-TOL*)
                  (progn
                    (if (nth 1 ep-pair)
                      (setq cap-s (qj:assoc-set (nth 0 sa) nil cap-s))
                      (setq cap-e (qj:assoc-set (nth 0 sa) nil cap-e))
                    )
                    (if (nth 3 ep-pair)
                      (setq cap-s (qj:assoc-set (nth 0 sb) nil cap-s))
                      (setq cap-e (qj:assoc-set (nth 0 sb) nil cap-e))
                    )
                    ;; 同系统同标高但异宽 -> 绘制变径大小头
                    (if (and (= (nth 9 sa) (nth 9 sb))
                             (<= (abs (- (nth 4 ep-pair) (nth 5 ep-pair))) *QJ-EL-TOL*)
                             (> (abs (- (nth 7 sa) (nth 7 sb))) 5.0))
                      (progn
                        (setq red-d (min 250.0 (* 0.35 (min (nth 4 sa) (nth 4 sb)))))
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
                          (progn (qj:draw-line oa1 ob1 "QJ_TRAY_FIT" nil gfx-kv)
                                 (qj:draw-line oa2 ob2 "QJ_TRAY_FIT" nil gfx-kv))
                          (progn (qj:draw-line oa1 ob2 "QJ_TRAY_FIT" nil gfx-kv)
                                 (qj:draw-line oa2 ob1 "QJ_TRAY_FIT" nil gfx-kv))
                        )
                        (setq fit-cnt (1+ fit-cnt))
                      )
                    )
                    ;; 同系统异标高 -> 绘制爬坡/引上引下标记
                    (if (and (= (nth 9 sa) (nth 9 sb))
                             (> (abs (- (nth 4 ep-pair) (nth 5 ep-pair))) *QJ-EL-TOL*))
                      (progn
                        (qj:draw-circle (nth 0 ep-pair) (* 0.28 (min (nth 7 sa) (nth 7 sb))) "QJ_TRAY_FIT" nil gfx-kv)
                        (setq fit-cnt (1+ fit-cnt))
                      )
                    )
                  )
                )
              )

              ;; 4b. 检查 T 形衔接 (一方端点落在另一方中段)
              (foreach t-case (list (list sa sb (nth 2 sb) T (nth 3 sb))
                                    (list sa sb (nth 3 sb) nil (nth 2 sb))
                                    (list sb sa (nth 2 sa) T (nth 3 sa))
                                    (list sb sa (nth 3 sa) nil (nth 2 sa)))
                (setq s1 (nth 0 t-case) s2 (nth 1 t-case) end-pt (nth 2 t-case) o-pt (nth 4 t-case))
                (setq proj (qj:pt-seg-proj end-pt (nth 2 s1) (nth 3 s1))
                      dist-p (nth 0 proj) tv-p (nth 1 proj))
                (if (and (> tv-p 0.01) (< tv-p 0.99)
                         (<= dist-p (+ (* 0.5 (nth 7 s1)) *QJ-SNAP-TOL*))
                         (= (nth 9 s1) (nth 9 s2)))
                  (progn
                    (setq ela (qj:seg-el-at s1 tv-p)
                          elb (if (nth 3 t-case) (nth 10 s2) (nth 11 s2)))
                    (if (<= (abs (- ela elb)) *QJ-EL-TOL*)
                      (progn
                        (setq sin-a (max 0.35 (abs (qj:vcross (nth 5 s1) (nth 5 s2))))
                              half-span (* 0.5 (/ (nth 7 s2) sin-a))
                              side-sgn (qj:vdot (qj:vsub o-pt (nth 2 proj)) (nth 6 s1)))
                        ;; 在主桥架面对分支的一侧壁切开三通开口
                        (setq g1 (- (* tv-p (nth 4 s1)) half-span)
                              g2 (+ (* tv-p (nth 4 s1)) half-span))
                        (if (>= side-sgn 0.0)
                          (setq l-gaps (qj:assoc-set (nth 0 s1) (cons (cons g1 g2) (qj:assoc-get (nth 0 s1) l-gaps nil)) l-gaps))
                          (setq r-gaps (qj:assoc-set (nth 0 s1) (cons (cons g1 g2) (qj:assoc-get (nth 0 s1) r-gaps nil)) r-gaps))
                        )
                        ;; 修剪分支桥架端头到主桥架边线并取消端盖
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
                        (setq fit-cnt (1+ fit-cnt))
                      )
                    )
                  )
                )
              )

              ;; 4c. 检查 X 形十字交叉 (同系统同标高=水平四通; 异系统或异标高=立交避让断线)
              (setq int-r (qj:seg-seg-int (nth 2 sa) (nth 3 sa) (nth 2 sb) (nth 3 sb) -0.005))
              (if int-r
                (progn
                  (setq t1 (nth 0 int-r) t2 (nth 1 int-r)
                        ela (qj:seg-el-at sa t1) elb (qj:seg-el-at sb t2)
                        sin-a (max 0.35 (abs (qj:vcross (nth 5 sa) (nth 5 sb)))))
                  (if (and (= (nth 9 sa) (nth 9 sb))
                           (<= (abs (- ela elb)) *QJ-EL-TOL*))
                    ;; 同系统同标高 -> 水平四通: 双方两侧壁均开口
                    (progn
                      (setq half-span (* 0.5 (/ (nth 7 sb) sin-a))
                            g1 (- (* t1 (nth 4 sa)) half-span)
                            g2 (+ (* t1 (nth 4 sa)) half-span))
                      (setq l-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) l-gaps nil)) l-gaps)
                            r-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) r-gaps nil)) r-gaps))
                      (setq half-span (* 0.5 (/ (nth 7 sa) sin-a))
                            g1 (- (* t2 (nth 4 sb)) half-span)
                            g2 (+ (* t2 (nth 4 sb)) half-span))
                      (setq l-gaps (qj:assoc-set (nth 0 sb) (cons (cons g1 g2) (qj:assoc-get (nth 0 sb) l-gaps nil)) l-gaps)
                            r-gaps (qj:assoc-set (nth 0 sb) (cons (cons g1 g2) (qj:assoc-get (nth 0 sb) r-gaps nil)) r-gaps))
                      (setq fit-cnt (1+ fit-cnt))
                    )
                    ;; 异系统或异标高 -> 立交跨越: 下层桥架双侧断线避让 (+40mm 净距)
                    (progn
                      (setq gap-pad 40.0)
                      (if (qj:seg-is-lower sa sb)
                        (progn
                          (setq half-span (+ (* 0.5 (/ (nth 7 sb) sin-a)) gap-pad)
                                g1 (- (* t1 (nth 4 sa)) half-span)
                                g2 (+ (* t1 (nth 4 sa)) half-span))
                          (setq l-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) l-gaps nil)) l-gaps)
                                r-gaps (qj:assoc-set (nth 0 sa) (cons (cons g1 g2) (qj:assoc-get (nth 0 sa) r-gaps nil)) r-gaps))
                        )
                        (progn
                          (setq half-span (+ (* 0.5 (/ (nth 7 sa) sin-a)) gap-pad)
                                g1 (- (* t2 (nth 4 sb)) half-span)
                                g2 (+ (* t2 (nth 4 sb)) half-span))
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

      ;; 5. 按 1D 裁剪后的可见区间输出全部双线轮廓与末端封头
      (foreach sa segs
        (setq i (nth 0 sa) p1 (nth 2 sa) u (nth 5 sa) nl (nth 6 sa)
              hw (* 0.5 (nth 7 sa)) lay (nth 14 sa)
              gfx-kv (list (cons "KIND" "TRAY_GFX") (cons "PARENT" (nth 13 sa))))
        (setq l-vis (qj:subtract-intervals (qj:assoc-get i l-trim-s 0.0)
                                           (qj:assoc-get i l-trim-e (nth 4 sa))
                                           (qj:assoc-get i l-gaps nil))
              r-vis (qj:subtract-intervals (qj:assoc-get i r-trim-s 0.0)
                                           (qj:assoc-get i r-trim-e (nth 4 sa))
                                           (qj:assoc-get i r-gaps nil)))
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
        ;; 悬空末端画封口端盖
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

;; 为单条桥架或埋管在最长段中点自动生成遮罩标注
(defun qj:make-route-label (ent / kv kind pts n i best-i best-d d p1 p2 mid ang txt sys tt w h el1 el2 mat dn cnt lay)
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
      (setq p1 (nth best-i pts) p2 (nth (1+ best-i) pts)
            mid (list (* 0.5 (+ (car p1) (car p2))) (* 0.5 (+ (cadr p1) (cadr p2))))
            ang (angle p1 p2))
      (cond
        ((= kind "TRAY")
         (setq sys (qj:assoc-get "SYS" kv "P")
               tt  (qj:assoc-get "TTYPE" kv "CT")
               w   (qj:assoc-get "W" kv "300")
               h   (qj:assoc-get "H" kv "150")
               el1 (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
               el2 (qj:parse-real (qj:assoc-get "EL2" kv "3.60") el1))
         (setq txt (strcat sys "-" tt "-" w "x" h " EL" (qj:fmt-el el1)
                           (if (> (abs (- el1 el2)) 0.01) (strcat "->" (qj:fmt-el el2)) "")))
         (qj:draw-mtext mid txt *QJ-TXT-H* ang "QJ_ANNO" (qj:sys-color sys) 5
                        (list (cons "KIND" "LABEL") (cons "PARENT" (qj:ent-handle ent)))))
        ((= kind "PIPE")
         (setq mat (qj:assoc-get "MAT" kv "SC")
               dn  (qj:assoc-get "DN" kv "50")
               cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
               lay (qj:assoc-get "LAY" kv "FC")
               el1 (qj:parse-real (qj:assoc-get "EL1" kv "-0.10") -0.10))
         (setq txt (strcat (if (> cnt 1) (strcat (itoa cnt) "x") "") mat dn "-" lay))
         (qj:draw-mtext mid txt (* 0.85 *QJ-TXT-H*) ang "QJ_ANNO" nil 5
                        (list (cons "KIND" "LABEL") (cons "PARENT" (qj:ent-handle ent)))))
      )
    )
  )
)


;;; ============================================================================
;;; 6. 埋管圆角折线生成工具
;;; ============================================================================

;; 将尖角折线顶点按弯曲半径 R 转为带精确圆弧凸度 (bulge) 的 LWPOLYLINE 顶点表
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
;;; 7. 设备与竖井/节点绘制函数
;;; ============================================================================

(defun qj:draw-eq-entity (pt eqtype tag name el entry res zone / tpl w d hw hd kv ent)
  (setq tpl (assoc eqtype *QJ-EQ-TEMPLATES*)
        w   (if tpl (nth 6 tpl) 500.0)
        d   (if tpl (nth 7 tpl) 400.0)
        hw  (* 0.5 w) hd (* 0.5 d))
  (setq kv (list (cons "KIND" "EQ")
                 (cons "TAG" tag)
                 (cons "NAME" name)
                 (cons "EQTYPE" eqtype)
                 (cons "EL" (qj:fmt el 2))
                 (cons "ENTRY" entry)
                 (cons "RESERVE" (qj:fmt res 2))
                 (cons "ZONE" zone)))
  (if (= eqtype "MOT")
    (progn
      (setq ent (qj:draw-circle pt hw "QJ_EQ" nil kv))
      (qj:draw-mtext pt (strcat "M\n" tag) (* 0.8 *QJ-TXT-H*) 0.0 "QJ_ANNO" 2 5
                     (list (cons "KIND" "EQ_LABEL") (cons "PARENT" (qj:ent-handle ent))))
    )
    (progn
      (setq ent (qj:draw-lwpoly
                  (list (list (- (car pt) hw) (- (cadr pt) hd))
                        (list (+ (car pt) hw) (- (cadr pt) hd))
                        (list (+ (car pt) hw) (+ (cadr pt) hd))
                        (list (- (car pt) hw) (+ (cadr pt) hd)))
                  T (* 0.04 *QJ-SCALE*) "QJ_EQ" nil kv))
      ;; 柜/箱对角标识线
      (qj:draw-line (list (- (car pt) hw) (- (cadr pt) hd))
                    (list (+ (car pt) hw) (+ (cadr pt) hd))
                    "QJ_EQ" 8 (list (cons "KIND" "EQ_GFX") (cons "PARENT" (qj:ent-handle ent))))
      (qj:draw-mtext (list (car pt) (+ (cadr pt) hd (* 0.7 *QJ-TXT-H*)))
                     tag *QJ-TXT-H* 0.0 "QJ_ANNO" 2 5
                     (list (cons "KIND" "EQ_LABEL") (cons "PARENT" (qj:ent-handle ent))))
    )
  )
  ent
)

(defun qj:draw-node-entity (pt ntype portal sys el1 el2 extra zone / nid r kv ent lbl)
  (setq nid (qj:next-entity-id "NODE" "N-")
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
    ((= ntype "WELL")
     (setq ent (qj:draw-lwpoly
                 (list (list (- (car pt) r) (- (cadr pt) r))
                       (list (+ (car pt) r) (- (cadr pt) r))
                       (list (+ (car pt) r) (+ (cadr pt) r))
                       (list (- (car pt) r) (+ (cadr pt) r)))
                 T (* 0.03 *QJ-SCALE*) "QJ_NODE" nil kv))
     (qj:draw-line (list (- (car pt) r) (- (cadr pt) r)) (list (+ (car pt) r) (+ (cadr pt) r)) "QJ_NODE" nil nil)
     (qj:draw-line (list (- (car pt) r) (+ (cadr pt) r)) (list (+ (car pt) r) (- (cadr pt) r)) "QJ_NODE" nil nil)
     (setq lbl (strcat "井:" (if (/= portal "") portal nid))))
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
  (qj:draw-mtext (list (+ (car pt) (* 1.3 r)) (+ (cadr pt) (* 1.0 r)))
                 lbl (* 0.8 *QJ-TXT-H*) 0.0 "QJ_ANNO" 6 4
                 (list (cons "KIND" "NODE_LABEL") (cons "PARENT" (qj:ent-handle ent))))
  ent
)


;;; ============================================================================
;;; 8. 2.5D 拓扑图构建与多约束加权 Dijkstra 自动敷设引擎
;;; ============================================================================
;; 系统兼容判定: 电缆系统 cab-sys 能否走路由系统 route-sys
(defun qj:sys-compat-p (cab-sys route-sys / cs rs)
  (setq cs (strcase cab-sys) rs (strcase route-sys))
  (cond
    ((not *QJ-STRICT-SYS*) T)
    ((or (= rs "ALL") (= rs "")) T)
    ((= cs rs) T)
    (T nil)
  )
)

;; 扫描全图提取全部实体索引 (返回关联表: TRAYS / PIPES / NODES / EQS / CABLES)
(defun qj:scan-scene (/ ss n i e kv kind trays pipes nodes eqs cables pt pts hdl)
  (setq trays nil pipes nil nodes nil eqs nil cables nil)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e) kind (qj:assoc-get "KIND" kv "") hdl (qj:ent-handle e))
        (cond
          ((= kind "TRAY")
           (setq pts (qj:get-ent-pts e))
           (if (>= (length pts) 2)
             (setq trays (cons (list hdl e kv pts) trays))
           ))
          ((= kind "PIPE")
           (setq pts (qj:get-ent-pts e))
           (if (>= (length pts) 2)
             (setq pipes (cons (list hdl e kv pts) pipes))
           ))
          ((= kind "NODE")
           (setq pt (qj:ent-center e))
           (if pt (setq nodes (cons (list hdl e kv pt) nodes))))
          ((= kind "EQ")
           (setq pt (qj:ent-center e))
           (if pt (setq eqs (cons (list hdl e kv pt) eqs))))
          ((= kind "CABLE")
           (setq cables (cons (list hdl e kv) cables)))
        )
        (setq i (1+ i))
      )
    )
  )
  (list (cons "TRAYS"  (reverse trays))
        (cons "PIPES"  (reverse pipes))
        (cons "NODES"  (reverse nodes))
        (cons "EQS"    (reverse eqs))
        (cons "CABLES" (reverse cables)))
)

;; 合并/查找图顶点 (同一 XY 在容差内 且 同标高在 *QJ-EL-TOL* 内 合并为同一顶点)
;; 顶点表格式: (vid pt el zone)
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

;; 添加无向边 (邻接表 adj: ((u . (edge1 edge2 ...)) ...))
;; edge = (to-v mode rid sys lh lv extra pts-2d)
(defun qj:add-edge (adj u v mode rid sys lh lv extra pts / eu ev)
  (setq eu (list v mode rid sys lh lv extra pts)
        ev (list u mode rid sys lh lv extra (reverse pts)))
  (setq adj (qj:assoc-set u (cons eu (qj:assoc-get u adj nil)) adj))
  (setq adj (qj:assoc-set v (cons ev (qj:assoc-get v adj nil)) adj))
  adj
)

;; 构建完整 2.5D 拓扑图: 返回 (list gnodes adj eq-vmap scene)
(defun qj:build-graph (scene / raw-segs sidx item hdl e kv pts pn k p1 p2 d total-len acc-len
                               el1 el2 e1 e2 id sys w lay extra mode zone
                               splits i j sa sb int-r proj dist-p tv-p
                               gnodes next-vid adj eq-vmap nd npt nkv ntype portal nel1 nel2 nsys nzone
                               vid1 vid2 tlist prev-t cur-t pa pb ea eb lh lv
                               best-seg best-proj best-d best-v eq-pt eq-kv eq-tag eq-el eq-zone
                               rlist ra rb pkey extra-map route-vid-limit)
  ;; 1. 将所有桥架和埋管拆成原子直线段
  ;; raw-seg = (idx mode id sys w p1 p2 len el1 el2 zone hdl)
  (setq raw-segs nil sidx 0)
  (foreach item (qj:assoc-get "TRAYS" scene nil)
    (setq hdl (nth 0 item) kv (nth 2 item) pts (nth 3 item) pn (length pts)
          id  (qj:assoc-get "ID" kv hdl)
          sys (strcase (qj:assoc-get "SYS" kv "P"))
          w   (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
          el1 (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
          el2 (qj:parse-real (qj:assoc-get "EL2" kv (qj:fmt el1 2)) el1)
          zone (qj:assoc-get "ZONE" kv "1F")
          total-len (max 1e-6 (qj:poly-total-len pts)) acc-len 0.0 k 0)
    (while (< k (1- pn))
      (setq p1 (nth k pts) p2 (nth (1+ k) pts) d (qj:dist2d p1 p2))
      (if (> d 1.0)
        (progn
          (setq e1 (+ el1 (* (/ acc-len total-len) (- el2 el1)))
                e2 (+ el1 (* (/ (+ acc-len d) total-len) (- el2 el1))))
          (setq raw-segs (cons (list sidx "TRAY" id sys w p1 p2 d e1 e2 zone hdl) raw-segs))
          (setq sidx (1+ sidx) acc-len (+ acc-len d))
        )
      )
      (setq k (1+ k))
    )
  )
  (foreach item (qj:assoc-get "PIPES" scene nil)
    (setq hdl (nth 0 item) kv (nth 2 item) pts (nth 3 item) pn (length pts)
          id  (qj:assoc-get "ID" kv hdl)
          sys (strcase (qj:assoc-get "SYS" kv "P"))
          w   (qj:parse-real (qj:assoc-get "DN" kv "50") 50.0)
          el1 (qj:parse-real (qj:assoc-get "EL1" kv "-0.10") -0.10)
          el2 (qj:parse-real (qj:assoc-get "EL2" kv (qj:fmt el1 2)) el1)
          zone (qj:assoc-get "ZONE" kv "1F")
          total-len (max 1e-6 (qj:poly-total-len pts)) acc-len 0.0 k 0)
    (while (< k (1- pn))
      (setq p1 (nth k pts) p2 (nth (1+ k) pts) d (qj:dist2d p1 p2))
      (if (> d 1.0)
        (progn
          (setq e1 (+ el1 (* (/ acc-len total-len) (- el2 el1)))
                e2 (+ el1 (* (/ (+ acc-len d) total-len) (- el2 el1))))
          (setq raw-segs (cons (list sidx "PIPE" id sys w p1 p2 d e1 e2 zone hdl) raw-segs))
          (setq sidx (1+ sidx) acc-len (+ acc-len d))
        )
      )
      (setq k (1+ k))
    )
  )
  (setq raw-segs (reverse raw-segs))

  ;; 2. 收集每条线段上的切分参数 t in [0, 1]
  (setq splits nil)
  (foreach sa raw-segs
    (setq splits (cons (cons (nth 0 sa) '(0.0 1.0)) splits))
  )

  ;; 2a. 线段间 T 形衔接与同标高同系统 X 形交叉切分
  (setq n (length raw-segs) i 0)
  (while (< i n)
    (setq sa (nth i raw-segs) j (1+ i))
    (while (< j n)
      (setq sb (nth j raw-segs))
      (if (or (not *QJ-STRICT-SYS*) (= (nth 3 sa) (nth 3 sb)))
        (progn
          ;; T 型端点投影
          (foreach ep (list (cons (nth 5 sb) (nth 8 sb)) (cons (nth 6 sb) (nth 9 sb)))
            (setq proj (qj:pt-seg-proj (car ep) (nth 5 sa) (nth 6 sa))
                  dist-p (nth 0 proj) tv-p (nth 1 proj))
            (if (and (> tv-p 0.005) (< tv-p 0.995)
                     (<= dist-p (+ (* 0.5 (nth 4 sa)) *QJ-SNAP-TOL*)))
              (setq splits (qj:assoc-set (nth 0 sa) (cons tv-p (qj:assoc-get (nth 0 sa) splits nil)) splits))
            )
          )
          (foreach ep (list (cons (nth 5 sa) (nth 8 sa)) (cons (nth 6 sa) (nth 9 sa)))
            (setq proj (qj:pt-seg-proj (car ep) (nth 5 sb) (nth 6 sb))
                  dist-p (nth 0 proj) tv-p (nth 1 proj))
            (if (and (> tv-p 0.005) (< tv-p 0.995)
                     (<= dist-p (+ (* 0.5 (nth 4 sb)) *QJ-SNAP-TOL*)))
              (setq splits (qj:assoc-set (nth 0 sb) (cons tv-p (qj:assoc-get (nth 0 sb) splits nil)) splits))
            )
          )
          ;; X 型平面交叉 (仅当同标高时切分连通!)
          (setq int-r (qj:seg-seg-int (nth 5 sa) (nth 6 sa) (nth 5 sb) (nth 6 sb) 0.002))
          (if int-r
            (progn
              (setq ea (+ (nth 8 sa) (* (nth 0 int-r) (- (nth 9 sa) (nth 8 sa))))
                    eb (+ (nth 8 sb) (* (nth 1 int-r) (- (nth 9 sb) (nth 8 sb)))))
              (if (<= (abs (- ea eb)) *QJ-EL-TOL*)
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

  ;; 2b. NODE 节点在邻近线段上的投影切分
  (foreach nd (qj:assoc-get "NODES" scene nil)
    (setq npt (nth 3 nd))
    (foreach sa raw-segs
      (setq proj (qj:pt-seg-proj npt (nth 5 sa) (nth 6 sa)))
      (if (and (> (nth 1 proj) 0.005) (< (nth 1 proj) 0.995)
               (<= (nth 0 proj) (+ (* 0.5 (nth 4 sa)) *QJ-SNAP-TOL*)))
        (setq splits (qj:assoc-set (nth 0 sa) (cons (nth 1 proj) (qj:assoc-get (nth 0 sa) splits nil)) splits))
      )
    )
  )

  ;; 2c. 设备在最近路由上的自动投影切分 (确保设备就近垂直上桥/入管!)
  (foreach eq-it (qj:assoc-get "EQS" scene nil)
    (setq eq-pt (nth 3 eq-it))
    (foreach sa raw-segs
      (setq proj (qj:pt-seg-proj eq-pt (nth 5 sa) (nth 6 sa)))
      (if (and (> (nth 1 proj) 0.005) (< (nth 1 proj) 0.995)
               (<= (nth 0 proj) *QJ-ATTACH-TOL*))
        (setq splits (qj:assoc-set (nth 0 sa) (cons (nth 1 proj) (qj:assoc-get (nth 0 sa) splits nil)) splits))
      )
    )
  )

  ;; 3. 切分所有线段，建立图顶点 gnodes 与水平/坡度边 adj
  (setq gnodes nil next-vid 0 adj nil)

  (defun qj:_get-or-add-v (pt el zone / vid)
    (setq vid (qj:graph-intern-node pt el zone gnodes))
    (if (null vid)
      (progn
        (setq vid next-vid next-vid (1+ next-vid))
        (setq gnodes (cons (list vid (qj:pt2d pt) (float el) zone) gnodes))
      )
    )
    vid
  )

  (foreach sa raw-segs
    (setq tlist (qj:merge-sort (qj:assoc-get (nth 0 sa) splits '(0.0 1.0)) '<))
    ;; 去重
    (setq prev-t (car tlist))
    (foreach cur-t (cdr tlist)
      (if (> (- cur-t prev-t) 1e-4)
        (progn
          (setq pa (qj:vadd (nth 5 sa) (qj:vscale (qj:vsub (nth 6 sa) (nth 5 sa)) prev-t))
                pb (qj:vadd (nth 5 sa) (qj:vscale (qj:vsub (nth 6 sa) (nth 5 sa)) cur-t))
                ea (+ (nth 8 sa) (* prev-t (- (nth 9 sa) (nth 8 sa))))
                eb (+ (nth 8 sa) (* cur-t  (- (nth 9 sa) (nth 8 sa))))
                lh (* 0.001 (qj:dist2d pa pb))
                lv (abs (- eb ea)))
          (setq vid1 (qj:_get-or-add-v pa ea (nth 10 sa))
                vid2 (qj:_get-or-add-v pb eb (nth 10 sa)))
          (if (/= vid1 vid2)
            (setq adj (qj:add-edge adj vid1 vid2 (nth 1 sa) (nth 2 sa) (nth 3 sa) lh lv 0.0 (list pa pb)))
          )
          (setq prev-t cur-t)
        )
      )
    )
  )

  ;; 4. 处理同平面同 XY 不同标高的自然端点衔接 (如桥架末端接垂直翻下埋管/变标高桥架)
  (setq gnodes (reverse gnodes))
  (setq n (length gnodes) i 0)
  (while (< i n)
    (setq sa (nth i gnodes) j (1+ i))
    (while (< j n)
      (setq sb (nth j gnodes))
      (if (and (<= (qj:dist2d (nth 1 sa) (nth 1 sb)) *QJ-SNAP-TOL*)
               (> (abs (- (nth 2 sa) (nth 2 sb))) *QJ-EL-TOL*))
        (progn
          ;; 若此处有 DROP/TRANS/RISER 节点，或两顶点之一为路由端点，则建立垂直变标高边
          (setq lv (abs (- (nth 2 sa) (nth 2 sb))))
          (setq adj (qj:add-edge adj (nth 0 sa) (nth 0 sb) "VERT" "VERT" "ALL" 0.0 lv 0.0
                                 (list (nth 1 sa) (nth 1 sb))))
        )
      )
      (setq j (1+ j))
    )
    (setq i (1+ i))
  )

  ;; 5. 处理显式 NODE (竖井跨层传送门 RISER、手孔井 WELL 盘留、DROP/TRANS)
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
    (setq vid1 (qj:_get-or-add-v npt nel1 nzone))
    ;; 若 DROP/TRANS 显式指定了不同起止标高，补充第二标高顶点并直接连通垂直边
    (if (and (member ntype '("DROP" "TRANS")) (> (abs (- nel1 nel2)) *QJ-EL-TOL*))
      (progn
        (setq vid2 (qj:_get-or-add-v npt nel2 nzone))
        (if (/= vid1 vid2)
          (setq adj (qj:add-edge adj vid1 vid2 "VERT"
                                 (if (/= portal "") portal (qj:assoc-get "ID" nkv "NODE"))
                                 nsys 0.0 (abs (- nel1 nel2)) extra (list npt npt)))
        )
      )
    )
    ;; 绑定该节点到同 XY 容差内的所有已有图顶点 (含变标高)
    (foreach gn gnodes
      (if (and (/= (car gn) vid1)
               (<= (qj:dist2d npt (nth 1 gn)) (+ *QJ-SNAP-TOL* 250.0)))
        (setq adj (qj:add-edge adj vid1 (car gn)
                               (if (= ntype "WELL") "WELL" "VERT")
                               (if (/= portal "") portal (qj:assoc-get "ID" nkv "NODE"))
                               nsys
                               (* 0.001 (qj:dist2d npt (nth 1 gn)))
                               (abs (- nel1 (nth 2 gn)))
                               extra
                               (list npt (nth 1 gn))))
      )
    )
    ;; 若为跨层竖井，登记到传送门表
    (if (and (= ntype "RISER") (/= portal ""))
      (setq rlist (cons (list portal vid1 nel1 nsys npt nzone) rlist))
    )
  )

  ;; 5b. 配对所有相同 PORTAL 编号的跨层竖井传送门!
  (setq n (length rlist) i 0)
  (while (< i n)
    (setq ra (nth i rlist) j (1+ i))
    (while (< j n)
      (setq rb (nth j rlist))
      (if (= (nth 0 ra) (nth 0 rb))
        (progn
          (setq lv (abs (- (nth 2 ra) (nth 2 rb))))
          ;; pts 传 nil 表示跨楼层跳跃，绘图层自动拆分为两段独立平面多段线!
          (setq adj (qj:add-edge adj (nth 1 ra) (nth 1 rb) "RISER" (nth 0 ra) (nth 3 ra) 0.0 lv 0.0 nil))
        )
      )
      (setq j (1+ j))
    )
    (setq i (1+ i))
  )

  ;; 6. 挂载所有电气设备 (仅挂接到路由顶点 < route-vid-limit，杜绝设备间跳过桥架/埋管直连!)
  (setq route-vid-limit next-vid eq-vmap nil)
  (foreach eq-it (qj:assoc-get "EQS" scene nil)
    (setq eq-kv   (nth 2 eq-it)
          eq-pt   (nth 3 eq-it)
          eq-tag  (strcase (qj:assoc-get "TAG" eq-kv ""))
          eq-el   (qj:parse-real (qj:assoc-get "EL" eq-kv "0.0") 0.0)
          eq-zone (qj:assoc-get "ZONE" eq-kv "1F"))
    ;; 设备独立顶点 (不与路由直接融合，确保能精确分离出 L_drop 与 L_vert!)
    (setq vid1 next-vid next-vid (1+ next-vid))
    (setq gnodes (append gnodes (list (list vid1 eq-pt eq-el eq-zone))))
    (setq eq-vmap (cons (list eq-tag vid1 eq-it) eq-vmap))

    ;; 仅挂接到真实路由节点 (桥架/埋管/竖井/节点)，避免 EQ<->EQ 旁路直连
    (foreach gn gnodes
      (if (< (car gn) route-vid-limit)
        (progn
          (setq d (qj:dist2d eq-pt (nth 1 gn)))
          (if (<= d *QJ-ATTACH-TOL*)
            (setq adj (qj:add-edge adj vid1 (car gn) "ATTACH"
                                   (strcat "DROP-" eq-tag) "ALL"
                                   (* 0.001 d)
                                   (abs (- eq-el (nth 2 gn)))
                                   0.0
                                   (list eq-pt (nth 1 gn))))
          )
        )
      )
    )
  )

  (list gnodes adj eq-vmap scene)
)

;; 单段加权 Dijkstra 寻路 (start-v -> goal-v)
;; 返回: (list edge-list) 或 nil
(defun qj:dijkstra-single (gnodes adj start-v goal-v cab-sys avoid-ids / dist prev visited cur best-v best-d
                                                                         e-lst ed to-v mode rid sys lh lv ex wcost ndist path u pe)
  (if (= start-v goal-v)
    '()
    (progn
      (setq dist (list (cons start-v 0.0))
            prev nil
            visited nil)
      (setq cur start-v)
      (while (and cur (/= cur goal-v))
        (setq visited (cons cur visited))
        (setq best-d (qj:assoc-get cur dist 1e18))
        (foreach ed (qj:assoc-get cur adj nil)
          (setq to-v (nth 0 ed) mode (nth 1 ed) rid (nth 2 ed) sys (nth 3 ed)
                lh   (nth 4 ed) lv   (nth 5 ed) ex  (nth 6 ed))
          (if (and (not (member to-v visited))
                   (qj:sys-compat-p cab-sys sys)
                   (not (member (strcase rid) avoid-ids)))
            (progn
              (setq wcost (+ (* lh (cond ((= mode "TRAY") 1.0)
                                         ((= mode "PIPE") *QJ-PIPE-WEIGHT*)
                                         ((= mode "ATTACH") *QJ-DROP-WEIGHT*)
                                         (T 1.0)))
                             (* lv 1.05)
                             ex
                             (if (= mode "ATTACH") 0.05 0.0)))
              (setq ndist (+ best-d wcost))
              (if (< ndist (qj:assoc-get to-v dist 1e18))
                (progn
                  (setq dist (qj:assoc-set to-v ndist dist))
                  (setq prev (qj:assoc-set to-v (cons cur ed) prev))
                )
              )
            )
          )
        )
        ;; 选下一个未访问最小距离节点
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
            (setq path (cons (cdr pe) path)
                  u    (car pe))
          )
          path
        )
      )
    )
  )
)

;; 工程长度取整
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

;; 删除已有同编号电缆图元 (更新重算前清理旧路由)
(defun qj:delete-cable-by-id (cid / ss n i e kv cnt)
  (setq cnt 0)
  (setq ss (qj:ssget-curtab (list (list -3 (list *QJ-APP*)))))
  (if ss
    (progn
      (setq n (sslength ss) i 0)
      (while (< i n)
        (setq e (ssname ss i) kv (qj:read-kv e))
        (if (and (= (qj:assoc-get "KIND" kv "") "CABLE")
                 (= (strcase (qj:assoc-get "CID" kv "")) (strcase cid)))
          (progn (entdel e) (setq cnt (1+ cnt)))
        )
        (setq i (1+ i))
      )
    )
  )
  cnt
)

;; 完整路由一条电缆并写入 DWG (支持多段 Via 必经点 / 串联，支持跨楼层无飞线绘制!)
;; 返回: 成功则关联表 (含 LSINGLE/LTOTAL/ENTS 等), 失败返回 nil
(defun qj:route-and-draw-cable (graph cid from-tag to-tag cab-sys spec cnt od via-vlist avoid-ids locked-flag
                                / gnodes adj eq-vmap feq teq fv tv waypoints full-edges i w1 w2 seg-e ok
                                  l-tray l-pipe l-vert l-drop l-well l-term-f l-term-t l-net l-single l-total
                                  rids prev-rid ed mode rid pts chains cur-chain p1 p2
                                  path-str c-ents seg-idx seg-n kv ent fkv tkv)
  (setq gnodes  (nth 0 graph)
        adj     (nth 1 graph)
        eq-vmap (nth 2 graph)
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
        (setq seg-e (qj:dijkstra-single gnodes adj w1 w2 cab-sys avoid-ids))
        (if (null seg-e)
          (setq ok nil)
          (setq full-edges (append full-edges seg-e))
        )
        (setq i (1+ i))
      )
      (if (not ok)
        (progn
          (princ (strcat "\n[无法连通] 电缆 " cid " (" from-tag " -> " to-tag ", 系统=" cab-sys ") 找不到有效路由！"))
          nil
        )
        (progn
          ;; 汇总 2.5D 分段长度并按跨楼层断点组装平面多段线链
          (setq l-tray 0.0 l-pipe 0.0 l-vert 0.0 l-drop 0.0 l-well 0.0
                rids nil prev-rid "" chains nil cur-chain nil)
          (foreach ed full-edges
            (setq mode (nth 1 ed) rid (nth 2 ed) pts (nth 7 ed))
            (cond
              ((= mode "TRAY")   (setq l-tray (+ l-tray (nth 4 ed))))
              ((= mode "PIPE")   (setq l-pipe (+ l-pipe (nth 4 ed))))
              ((= mode "ATTACH") (setq l-drop (+ l-drop (nth 4 ed))))
              ((= mode "WELL")   (setq l-pipe (+ l-pipe (nth 4 ed))))
            )
            (setq l-vert (+ l-vert (nth 5 ed))
                  l-well (+ l-well (nth 6 ed)))
            (if (and (/= rid "") (/= rid "VERT") (/= rid prev-rid)
                     (not (qj:str-find rid "DROP-")))
              (setq rids (cons rid rids) prev-rid rid)
            )
            ;; 组装连续 2D 折线，遇到 RISER 跨层边 (pts = nil) 自动切链避免画跨层飞线!
            (if (null pts)
              (if (>= (length cur-chain) 2)
                (setq chains (cons cur-chain chains) cur-chain nil)
                (setq cur-chain nil)
              )
              (progn
                (setq p1 (car pts) p2 (cadr pts))
                (if (null cur-chain)
                  (setq cur-chain (list p1 p2))
                  (if (< (qj:dist2d (last cur-chain) p1) (+ *QJ-SNAP-TOL* 50.0))
                    (if (> (qj:dist2d (last cur-chain) p2) 1.0)
                      (setq cur-chain (append cur-chain (list p2)))
                    )
                    (progn
                      (if (>= (length cur-chain) 2) (setq chains (cons cur-chain chains)))
                      (setq cur-chain (list p1 p2))
                    )
                  )
                )
              )
            )
          )
          (if (>= (length cur-chain) 2) (setq chains (cons cur-chain chains)))
          (setq chains (reverse chains) rids (reverse rids))

          ;; 端头预留 + 终端头余量 + 波形系数 + 取整
          (setq l-term-f (+ (qj:parse-real (qj:assoc-get "RESERVE" fkv "1.5") 1.5) *QJ-TERM-HEAD*)
                l-term-t (+ (qj:parse-real (qj:assoc-get "RESERVE" tkv "1.5") 1.5) *QJ-TERM-HEAD*)
                l-net    (+ l-tray l-pipe l-vert l-drop l-well l-term-f l-term-t)
                l-single (qj:apply-round (* l-net *QJ-K-WAVE*))
                l-total  (* (float cnt) l-single)
                path-str (qj:join (append (list from-tag) rids (list to-tag)) "->"))

          ;; 清理旧记录并绘制新电缆路由实体 (含完整 XDATA)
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
          (list (cons "CID" cid) (cons "FROM" from-tag) (cons "TO" to-tag)
                (cons "SYS" cab-sys) (cons "SPEC" spec) (cons "CNT" cnt) (cons "OD" od)
                (cons "LTRAY" l-tray) (cons "LPIPE" l-pipe) (cons "LVERT" l-vert)
                (cons "LDROP" l-drop) (cons "LTERM" (+ l-term-f l-term-t))
                (cons "LWELL" l-well) (cons "LSINGLE" l-single) (cons "LTOTAL" l-total)
                (cons "PATH" path-str) (cons "ENTS" (reverse c-ents)))
        )
      )
    )
  )
)

;; 高亮显示指定编号电缆的全部 2.5D 路径段并打印详细分解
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
                    (qj:draw-circle (car pts) (* 1.6 *QJ-SCALE*) "QJ_CHECK" 3
                                    (list (cons "KIND" "TRACE_GFX")))
                    (qj:draw-circle (last pts) (* 1.6 *QJ-SCALE*) "QJ_CHECK" 1
                                    (list (cons "KIND" "TRACE_GFX")))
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
      (princ "\n====================================================================")
      (princ (strcat "\n[路径巡检] 电缆 " (qj:assoc-get "CID" master-kv "")
                     " | " (qj:assoc-get "FROM" master-kv "") " -> " (qj:assoc-get "TO" master-kv "")
                     " | 规格: " (qj:assoc-get "CNT" master-kv "1") "x(" (qj:assoc-get "SPEC" master-kv "") ")"
                     (if (= (qj:assoc-get "LOCKED" master-kv "0") "1") " [已锁定]" "")))
      (princ (strcat "\n  桥架段: " (qj:assoc-get "LTRAY" master-kv "0") " m"
                     " | 埋管段: " (qj:assoc-get "LPIPE" master-kv "0") " m"
                     " | 垂直高差: " (qj:assoc-get "LVERT" master-kv "0") " m"
                     " | 引出段: " (qj:assoc-get "LDROP" master-kv "0") " m"))
      (princ (strcat "\n  端头预留: " (qj:assoc-get "LTERM" master-kv "0") " m"
                     " | 过井盘留: " (qj:assoc-get "LWELL" master-kv "0") " m"
                     " | 波形系数: " (qj:assoc-get "KWAVE" master-kv "1.025")))
      (princ (strcat "\n  >> 单根工程长: " (qj:assoc-get "LSINGLE" master-kv "0") " m"
                     "  |  合计总长: " (qj:assoc-get "LTOTAL" master-kv "0") " m"))
      (princ (strcat "\n  >> 途径路由: " (qj:assoc-get "PATH" master-kv "")))
      (princ "\n====================================================================")
    )
  )
  cnt
)


;;; ============================================================================
;;; 9. CAD 统计表格绘制与 JSON/CSV 导出引擎
;;; ============================================================================

;; 收集所有主电缆记录 (MASTER=1)
(defun qj:collect-master-cables (scene / res it kv)
  (setq res nil)
  (foreach it (qj:assoc-get "CABLES" scene nil)
    (setq kv (nth 2 it))
    (if (= (qj:assoc-get "MASTER" kv "1") "1")
      (setq res (cons kv res))
    )
  )
  (qj:merge-sort res (function (lambda (a b) (< (qj:assoc-get "CID" a "") (qj:assoc-get "CID" b "")))))
)

;; 绘制原生 CAD 线框表格 (全中文安全字型，绝无乱码)
(defun qj:draw-cad-table (ins-pt title headers col-ws rows txt-h / total-w row-h hdr-h cur-y x0 x1 r c cell tx ty)
  (setq total-w 0.0)
  (foreach cw col-ws (setq total-w (+ total-w cw)))
  (setq row-h (* 2.2 txt-h) hdr-h (* 2.8 txt-h) x0 (car ins-pt) cur-y (cadr ins-pt))

  ;; 标题栏
  (qj:draw-lwpoly
    (list (list x0 cur-y) (list (+ x0 total-w) cur-y)
          (list (+ x0 total-w) (- cur-y hdr-h)) (list x0 (- cur-y hdr-h)))
    T (* 0.06 txt-h) "QJ_TABLE" 7 (list (cons "KIND" "TABLE_GFX")))
  (qj:draw-mtext (list (+ x0 (* 0.5 total-w)) (- cur-y (* 0.5 hdr-h)))
                 title (* 1.25 txt-h) 0.0 "QJ_TABLE" 2 5 (list (cons "KIND" "TABLE_GFX")))
  (setq cur-y (- cur-y hdr-h))

  ;; 表头行 + 数据行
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
  ;; 外框左/右封边补全
  (princ (strcat "\n[完成] 已绘制 CAD 表格: " title " (共 " (itoa (length rows)) " 行数据)"))
)

;; 计算每段桥架的电缆填充率映射: 返回 ((tray-id . (cable-cnt used-mm2 cap-mm2 fill-pct)) ...)
(defun qj:calc-tray-fills (scene / cables trays res it kv tid w h cap used cnt ckv rids od n-c)
  (setq cables (qj:collect-master-cables scene)
        trays  (qj:assoc-get "TRAYS" scene nil)
        res    nil)
  (foreach it trays
    (setq kv  (nth 2 it)
          tid (qj:assoc-get "ID" kv "")
          w   (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
          h   (qj:parse-real (qj:assoc-get "H" kv "150") 150.0)
          cap (max 1.0 (* w h))
          used 0.0 cnt 0)
    (foreach ckv cables
      (setq rids (qj:split (qj:assoc-get "RIDS" ckv "") ","))
      (if (member tid rids)
        (progn
          (setq od  (qj:parse-real (qj:assoc-get "OD" ckv "20.0") 20.0)
                n-c (qj:parse-int  (qj:assoc-get "CNT" ckv "1") 1))
          (setq used (+ used (* (float n-c) 0.785398 od od))
                cnt  (+ cnt n-c))
        )
      )
    )
    (setq res (cons (list tid cnt used cap (* 100.0 (/ used cap)) (qj:assoc-get "SYS" kv "P")) res))
  )
  (reverse res)
)

;; 导出 Phase 3 兼容 JSON 快照 + 纯 ASCII 工程 CSV
(defun qj:export-snapshot (/ scene prefix dir base json-path csv-path fp first it kv pts p
                             cables trays pipes nodes eqs)
  (setq scene  (qj:scan-scene)
        dir    (getvar "DWGPREFIX")
        base   (getvar "DWGNAME"))
  (if (or (null dir) (= dir "")) (setq dir "/tmp/"))
  (if (qj:ends-with-ci base ".DWG") (setq base (substr base 1 (- (strlen base) 4))))
  (setq json-path (strcat dir base "_qj_snapshot.json")
        csv-path  (strcat dir base "_qj_cables.csv"))

  ;; 1. 导出 JSON 快照 (供 Phase 3 macOS 伴生面板 CableRouteMac.app 直接读取)
  (setq fp (open json-path "w"))
  (if fp
    (progn
      (write-line "{" fp)
      (write-line (strcat "  \"schema_version\": \"1.0\",") fp)
      (write-line (strcat "  \"plugin_version\": \"" *QJ-VERSION* "\",") fp)
      (write-line (strcat "  \"unit\": \"mm\",") fp)
      (write-line (strcat "  \"k_wave\": " (qj:fmt *QJ-K-WAVE* 3) ",") fp)

      ;; Trays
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
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "1F")) "\"}") fp)
      )
      (write-line "\n  ]," fp)

      ;; Pipes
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
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "1F")) "\"}") fp)
      )
      (write-line "\n  ]," fp)

      ;; Equipment
      (write-line "  \"equipment\": [" fp)
      (setq first T)
      (foreach it (qj:assoc-get "EQS" scene nil)
        (setq kv (nth 2 it) p (nth 3 it))
        (if first (setq first nil) (write-line "," fp))
        (princ (strcat "    {\"tag\":\"" (qj:json-esc (qj:assoc-get "TAG" kv ""))
                       "\",\"eqtype\":\"" (qj:json-esc (qj:assoc-get "EQTYPE" kv "BOX"))
                       "\",\"el\":" (qj:assoc-get "EL" kv "0.00")
                       ",\"reserve\":" (qj:assoc-get "RESERVE" kv "1.50")
                       ",\"x\":" (qj:fmt (car p) 1) ",\"y\":" (qj:fmt (cadr p) 1)
                       ",\"zone\":\"" (qj:json-esc (qj:assoc-get "ZONE" kv "1F")) "\"}") fp)
      )
      (write-line "\n  ]," fp)

      ;; Cables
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
                       ",\"l_tray\":" (qj:assoc-get "LTRAY" kv "0")
                       ",\"l_pipe\":" (qj:assoc-get "LPIPE" kv "0")
                       ",\"l_vert\":" (qj:assoc-get "LVERT" kv "0")
                       ",\"l_drop\":" (qj:assoc-get "LDROP" kv "0")
                       ",\"l_term\":" (qj:assoc-get "LTERM" kv "0")
                       ",\"l_well\":" (qj:assoc-get "LWELL" kv "0")
                       ",\"l_single\":" (qj:assoc-get "LSINGLE" kv "0")
                       ",\"l_total\":" (qj:assoc-get "LTOTAL" kv "0")
                       ",\"path\":\"" (qj:json-esc (qj:assoc-get "PATH" kv "")) "\"}") fp)
      )
      (write-line "\n  ]" fp)
      (write-line "}" fp)
      (close fp)
      (princ (strcat "\n[导出成功] JSON 拓扑快照: " json-path))
    )
  )

  ;; 2. 导出纯 ASCII 工程 CSV (规避 Mac AutoCAD write-line 中文 \U+ 转义)
  (setq fp (open csv-path "w"))
  (if fp
    (progn
      (write-line "CableID,From,To,System,Spec,Count,OD_mm,L_Tray_m,L_Pipe_m,L_Vert_m,L_Drop_m,L_Term_m,L_Well_m,K_Wave,L_Single_m,L_Total_m,Route_Path" fp)
      (foreach kv cables
        (write-line
          (qj:join
            (list (qj:assoc-get "CID" kv "")
                  (qj:assoc-get "FROM" kv "")
                  (qj:assoc-get "TO" kv "")
                  (qj:assoc-get "SYS" kv "")
                  (qj:assoc-get "SPEC" kv "")
                  (qj:assoc-get "CNT" kv "1")
                  (qj:assoc-get "OD" kv "20")
                  (qj:assoc-get "LTRAY" kv "0")
                  (qj:assoc-get "LPIPE" kv "0")
                  (qj:assoc-get "LVERT" kv "0")
                  (qj:assoc-get "LDROP" kv "0")
                  (qj:assoc-get "LTERM" kv "0")
                  (qj:assoc-get "LWELL" kv "0")
                  (qj:assoc-get "KWAVE" kv "1.025")
                  (qj:assoc-get "LSINGLE" kv "0")
                  (qj:assoc-get "LTOTAL" kv "0")
                  (qj:assoc-get "PATH" kv ""))
            ",")
          fp)
      )
      (close fp)
      (princ (strcat "\n[导出成功] 电缆工程量 CSV: " csv-path))
    )
  )
)


;;; ============================================================================
;;; 10. 交互命令定义 (全部以 QJ 开头，零内置别名冲突)
;;; ============================================================================

;; 10.1 QJHELP — 命令行速查帮助
(defun c:QJHELP ()
  (princ "\n=====================================================================")
  (princ (strcat "\n  QJRouteMac (" *QJ-VERSION* ") — macOS AutoCAD 桥架/埋管/自动敷设助手"))
  (princ "\n=====================================================================")
  (princ "\n  [初始化与设置]")
  (princ "\n    QJINIT    初始化标准图层、虚线型与安全字体样式")
  (princ "\n    QJSET     全局工程参数 (比例/字高/容差/自动上桥阈值/波形系数)")
  (princ "\n  [桥架与埋管绘图]")
  (princ "\n    QJTRAY    交互式连续绘制双线桥架 (自动弯通/三通/四通/立交避让)")
  (princ "\n    QJ2TRAY   普通直线/多段线一键转标准双线桥架")
  (princ "\n    QJPIPE    绘制埋管/保护管 (自动按规范弯曲半径倒圆角)")
  (princ "\n    QJ2PIPE   普通直线/多段线一键转智能埋管")
  (princ "\n    QJT2P     桥架引出转埋管至设备 (自动建转接点并算垂直高差)")
  (princ "\n    QJEDIT    修改已有桥架/埋管规格、系统与标高并联动重建")
  (princ "\n    QJREDRAW  拉伸移动桥架中心线后一键重建全图双线与配件")
  (princ "\n    QJLAB     智能批量标注桥架与埋管 (带遮罩置顶)")
  (princ "\n  [设备、竖井与自动敷设]")
  (princ "\n    QJEQ      布置标准电气设备 (柜/箱/逆变器/并网柜/箱变/电机)")
  (princ "\n    QJBIND    无损绑定图纸已有图块/框线为电气设备节点")
  (princ "\n    QJNODE    放置跨层竖井传送门(RISER)/变标高(DROP)/手孔井(WELL)")
  (princ "\n    QJLINK    点选起点->终点设备，2.5D 自动寻路敷设电缆并算量")
  (princ "\n    QJAUTO    一键重算全图所有未锁定电缆路径")
  (princ "\n    QJIMPORT  导入 CSV 电缆清册 (兼容 LVSingleLine.lsp) 并批量敷设")
  (princ "\n    QJTRACE   高亮巡检电缆 2.5D 路径并打印分段算量明细")
  (princ "\n    QJREROUTE 指定必经桥架/埋管重新敷设单条电缆并锁定")
  (princ "\n  [统计、出表与管理]")
  (princ "\n    QJSTAT    命令行即时统计电缆/桥架/埋管工程量及填充率预览")
  (princ "\n    QJTABLE   生成全中文 CAD 统计表 (明细/规格汇总/桥架埋管BOM)")
  (princ "\n    QJEXPORT  导出 JSON 拓扑快照与 CSV 工程量清单")
  (princ "\n    QJHR      一键开关显示/隐藏 QJ_CABLE 电缆路由线")
  (princ "\n    QJCLEAN   按类别清理检查高亮、电缆线、标注或表格")
  (princ "\n=====================================================================")
  (princ)
)

;; 10.2 QJINIT — 初始化环境
(defun c:QJINIT ()
  (qj:begin-tx)
  (qj:init-env)
  (princ (strcat "\n[QJINIT] 已初始化 QJ_* 标准图层与线型，当前安全字体样式: " (qj:resolve-text-style)))
  (qj:end-tx)
  (princ)
)

;; 10.3 QJSET — 全局参数设置
(defun c:QJSET ()
  (if (qj:dlg-set)
    (princ (strcat "\n[QJSET] 已更新全局参数: 比例 1:" (qj:fmt *QJ-SCALE* 0)
                   " | 吸附容差 " (qj:fmt *QJ-SNAP-TOL* 0) "mm"
                   " | 自动上桥 " (qj:fmt *QJ-ATTACH-TOL* 0) "mm"
                   " | 波形系数 " (qj:fmt *QJ-K-WAVE* 3)))
  )
  (princ)
)

;; 辅助: 交互式连续采点 (支持实时预览与精确单步 Undo，绝不重复点)
(defun qj:pick-poly-pts (start-prompt preview-col / pts p cur-p i cont)
  (setq pts nil cont T)
  (setq p (getpoint start-prompt))
  (if p (setq pts (list (qj:pt2d p))) (setq cont nil))
  (while (and pts cont)
    (setq p (last pts))
    (initget "Undo")
    (setq cur-p (getpoint p "\n下一点 [回退(U)] <回车结束>: "))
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
           (setq p (getpoint start-prompt))
           (if p (setq pts (list (qj:pt2d p))) (setq cont nil))
         )
       ))
      (T
       (if (> (qj:dist2d p cur-p) 1.0)
         (progn
           (grdraw p (qj:pt2d cur-p) preview-col 1)
           (setq pts (append pts (list (qj:pt2d cur-p))))
         )
       ))
    )
  )
  (redraw)
  pts
)

;; 10.4 QJTRAY — 交互式连续绘制桥架
(defun c:QJTRAY (/ pts off-d cpts tid kv ent)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-tray)
    (progn
      (princ (strcat "\n[QJTRAY] 当前规格: " *QJ-TRAY-SYS* "-" *QJ-TRAY-TYPE* "-"
                     (qj:fmt *QJ-TRAY-W* 0) "x" (qj:fmt *QJ-TRAY-H* 0)
                     " EL" (qj:fmt-el *QJ-TRAY-EL1*)
                     (if (> (abs (- *QJ-TRAY-EL1* *QJ-TRAY-EL2*)) 0.01)
                       (strcat "->" (qj:fmt-el *QJ-TRAY-EL2*)) "")
                     " | 对齐=" *QJ-TRAY-ALIGN*))
      (setq pts (qj:pick-poly-pts "\n请指定桥架起点: " (qj:sys-color *QJ-TRAY-SYS*)))
      (if (>= (length pts) 2)
        (progn
          ;; 若选择左边线/右边线放线，自动偏移得到中心线
          (setq off-d (cond ((= *QJ-TRAY-ALIGN* "L") (* -0.5 *QJ-TRAY-W*))
                            ((= *QJ-TRAY-ALIGN* "R") (*  0.5 *QJ-TRAY-W*))
                            (T 0.0)))
          (setq cpts (qj:offset-poly-pts pts off-d)
                tid  (qj:next-entity-id "TRAY" "T-"))
          (setq kv (list (cons "KIND" "TRAY")
                         (cons "ID" tid)
                         (cons "SYS" *QJ-TRAY-SYS*)
                         (cons "TTYPE" *QJ-TRAY-TYPE*)
                         (cons "W" (qj:fmt *QJ-TRAY-W* 0))
                         (cons "H" (qj:fmt *QJ-TRAY-H* 0))
                         (cons "EL1" (qj:fmt *QJ-TRAY-EL1* 2))
                         (cons "EL2" (qj:fmt *QJ-TRAY-EL2* 2))
                         (cons "ZONE" *QJ-TRAY-ZONE*)
                         (cons "ALIGN" *QJ-TRAY-ALIGN*)
                         (cons "BEND" *QJ-TRAY-BEND*)))
          (setq ent (qj:draw-lwpoly cpts nil 0.0 "QJ_TRAY_CL" nil kv))
          (qj:rebuild-all-tray-gfx)
          (if (and ent *QJ-TRAY-AUTOLAB*) (qj:make-route-label ent))
          (princ (strcat "\n[完成] 已创建桥架 " tid "，水平长度 " (qj:fmt (* 0.001 (qj:poly-total-len cpts)) 2) " m。"))
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.5 QJ2TRAY — 单线草图一键转双线桥架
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
            (setq tid (qj:next-entity-id "TRAY" "T-"))
            (setq kv (list (cons "KIND" "TRAY")
                           (cons "ID" tid)
                           (cons "SYS" *QJ-TRAY-SYS*)
                           (cons "TTYPE" *QJ-TRAY-TYPE*)
                           (cons "W" (qj:fmt *QJ-TRAY-W* 0))
                           (cons "H" (qj:fmt *QJ-TRAY-H* 0))
                           (cons "EL1" (qj:fmt *QJ-TRAY-EL1* 2))
                           (cons "EL2" (qj:fmt *QJ-TRAY-EL2* 2))
                           (cons "ZONE" *QJ-TRAY-ZONE*)
                           (cons "ALIGN" "C")
                           (cons "BEND" *QJ-TRAY-BEND*)))
            (setq ent (qj:draw-lwpoly pts nil 0.0 "QJ_TRAY_CL" nil kv))
            (entdel e)
            (if (and ent *QJ-TRAY-AUTOLAB*) (qj:make-route-label ent))
            (setq cnt (1+ cnt))
          )
        )
        (setq i (1+ i))
      )
      (qj:rebuild-all-tray-gfx)
      (princ (strcat "\n[完成] 已转换 " (itoa cnt) " 条桥架并自动生成弯通/三通/四通/立交避让！"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.6 QJPIPE — 绘制埋管/保护管 (自动圆角)
(defun c:QJPIPE (/ pts fverts pid kv ent rad lay-lyr)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-pipe)
    (progn
      (setq pts (qj:pick-poly-pts "\n请指定埋管/保护管起点: " 5))
      (if (>= (length pts) 2)
        (progn
          (setq rad    (* *QJ-PIPE-DN* *QJ-PIPE-RK*)
                fverts (qj:fillet-poly-verts pts rad)
                pid    (qj:next-entity-id "PIPE" "P-")
                lay-lyr (qj:lay-pipe-layer *QJ-PIPE-LAY*))
          (setq kv (list (cons "KIND" "PIPE")
                         (cons "ID" pid)
                         (cons "SYS" *QJ-PIPE-SYS*)
                         (cons "MAT" *QJ-PIPE-MAT*)
                         (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                         (cons "CNT" (itoa *QJ-PIPE-CNT*))
                         (cons "LAY" *QJ-PIPE-LAY*)
                         (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2))
                         (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                         (cons "ZONE" *QJ-PIPE-ZONE*)))
          (setq ent (qj:draw-lwpoly fverts nil (* 0.25 *QJ-SCALE*) lay-lyr nil kv))
          (if (and ent *QJ-PIPE-AUTOLAB*) (qj:make-route-label ent))
          (princ (strcat "\n[完成] 已创建埋管 " pid " (" *QJ-PIPE-MAT* (qj:fmt *QJ-PIPE-DN* 0) "-" *QJ-PIPE-LAY*
                         ")，长度 " (qj:fmt (* 0.001 (qj:poly-total-len (qj:get-ent-pts ent))) 2) " m。"))
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.7 QJ2PIPE — 单线一键转埋管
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
                  pid    (qj:next-entity-id "PIPE" "P-"))
            (setq kv (list (cons "KIND" "PIPE")
                           (cons "ID" pid)
                           (cons "SYS" *QJ-PIPE-SYS*)
                           (cons "MAT" *QJ-PIPE-MAT*)
                           (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                           (cons "CNT" (itoa *QJ-PIPE-CNT*))
                           (cons "LAY" *QJ-PIPE-LAY*)
                           (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2))
                           (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                           (cons "ZONE" *QJ-PIPE-ZONE*)))
            (setq ent (qj:draw-lwpoly fverts nil (* 0.25 *QJ-SCALE*) lay-lyr nil kv))
            (entdel e)
            (if (and ent *QJ-PIPE-AUTOLAB*) (qj:make-route-label ent))
            (setq cnt (1+ cnt))
          )
        )
        (setq i (1+ i))
      )
      (princ (strcat "\n[完成] 已转换 " (itoa cnt) " 条埋管路由！"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.8 QJT2P — 桥架引出转埋管至设备 (自动吸附桥架中心线 + 建转接点 + 计垂直高差)
(defun c:QJT2P (/ scene pick-p best-d best-pt best-el best-sys best-zone it kv pts n i proj d el1 el2
                  pipe-pts p fverts pid p-ent rad lay-lyr)
  (qj:begin-tx)
  (qj:init-env)
  (setq scene (qj:scan-scene))
  (if (null (qj:assoc-get "TRAYS" scene nil))
    (princ "\n[提示] 当前图纸尚无桥架，请先运行 QJTRAY 或 QJ2TRAY 绘制桥架。")
    (progn
      (setq pick-p (getpoint "\n请在桥架上点选引出位置: "))
      (if pick-p
        (progn
          (setq best-d 1e18 best-pt nil best-el 3.60 best-sys "P" best-zone "1F")
          (foreach it (qj:assoc-get "TRAYS" scene nil)
            (setq kv (nth 2 it) pts (nth 3 it) n (length pts) i 0
                  el1 (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
                  el2 (qj:parse-real (qj:assoc-get "EL2" kv (qj:fmt el1 2)) el1))
            (while (< i (1- n))
              (setq proj (qj:pt-seg-proj pick-p (nth i pts) (nth (1+ i) pts))
                    d    (nth 0 proj))
              (if (< d best-d)
                (setq best-d d best-pt (nth 2 proj)
                      best-el (+ el1 (* 0.5 (- el2 el1)))
                      best-sys (qj:assoc-get "SYS" kv "P")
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
                    (setq p (getpoint p "\n下一点 <回车结束>: "))
                  )
                  (redraw)
                  (if (>= (length pipe-pts) 2)
                    (progn
                      ;; 创建桥架转埋管节点 TRANS
                      (qj:draw-node-entity best-pt "TRANS" "" best-sys best-el *QJ-PIPE-EL1* 0.0 best-zone)
                      (setq rad (* *QJ-PIPE-DN* *QJ-PIPE-RK*)
                            fverts (qj:fillet-poly-verts pipe-pts rad)
                            pid (qj:next-entity-id "PIPE" "P-")
                            lay-lyr (qj:lay-pipe-layer *QJ-PIPE-LAY*))
                      (setq kv (list (cons "KIND" "PIPE")
                                     (cons "ID" pid)
                                     (cons "SYS" *QJ-PIPE-SYS*)
                                     (cons "MAT" *QJ-PIPE-MAT*)
                                     (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                                     (cons "CNT" (itoa *QJ-PIPE-CNT*))
                                     (cons "LAY" *QJ-PIPE-LAY*)
                                     (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2))
                                     (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                                     (cons "ZONE" *QJ-PIPE-ZONE*)))
                      (setq p-ent (qj:draw-lwpoly fverts nil (* 0.25 *QJ-SCALE*) lay-lyr nil kv))
                      (if (and p-ent *QJ-PIPE-AUTOLAB*) (qj:make-route-label p-ent))
                      (princ (strcat "\n[完成] 桥架转埋管 " pid " 已生成！水平管长 "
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

;; 10.9 QJEQ — 布置标准电气设备 (连续点选自动递增位号)
(defun c:QJEQ (/ p cnt)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-eq)
    (progn
      (setq cnt 0)
      (while (setq p (getpoint (strcat "\n请点选设备 [" *QJ-EQ-TAG* "] 安装位置 <回车结束>: ")))
        (qj:draw-eq-entity (qj:pt2d p) *QJ-EQ-TYPE* *QJ-EQ-TAG* *QJ-EQ-NAME*
                           *QJ-EQ-EL* *QJ-EQ-ENTRY* *QJ-EQ-RES* *QJ-EQ-ZONE*)
        (princ (strcat "\n  已布置设备: " *QJ-EQ-TAG* " (EL" (qj:fmt-el *QJ-EQ-EL*) ", 预留 " (qj:fmt *QJ-EQ-RES* 2) "m)"))
        (setq *QJ-EQ-TAG* (qj:inc-id *QJ-EQ-TAG*) cnt (1+ cnt))
      )
      (princ (strcat "\n[完成] 共布置 " (itoa cnt) " 台电气设备。"))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.10 QJBIND — 无损挂载设备属性到图纸已有图块/闭合框
(defun c:QJBIND (/ sel e ed sub sub-ed att-val kv ctr)
  (qj:begin-tx)
  (qj:init-env)
  (setq sel (entsel "\n请点选图纸中已有的设备图块/矩形/圆: "))
  (if sel
    (progn
      (setq e (car sel) ed (entget e))
      ;; 若为带属性图块，尝试自动吸取首个非空属性值作为默认位号
      (if (and (= (cdr (assoc 0 ed)) "INSERT") (= (cdr (assoc 66 ed)) 1))
        (progn
          (setq sub (entnext e) att-val nil)
          (while (and sub (null att-val))
            (setq sub-ed (entget sub))
            (cond
              ((= (cdr (assoc 0 sub-ed)) "SEQEND") (setq sub nil))
              ((= (cdr (assoc 0 sub-ed)) "ATTRIB")
               (if (/= (qj:trim (cdr (assoc 1 sub-ed))) "")
                 (setq att-val (qj:trim (cdr (assoc 1 sub-ed))))
               )
               (setq sub (entnext sub)))
              (T (setq sub (entnext sub)))
            )
          )
          (if att-val (setq *QJ-EQ-TAG* att-val))
        )
      )
      (if (qj:dlg-eq)
        (progn
          (setq kv (list (cons "KIND" "EQ")
                         (cons "TAG" *QJ-EQ-TAG*)
                         (cons "NAME" *QJ-EQ-NAME*)
                         (cons "EQTYPE" *QJ-EQ-TYPE*)
                         (cons "EL" (qj:fmt *QJ-EQ-EL* 2))
                         (cons "ENTRY" *QJ-EQ-ENTRY*)
                         (cons "RESERVE" (qj:fmt *QJ-EQ-RES* 2))
                         (cons "ZONE" *QJ-EQ-ZONE*)))
          (qj:write-kv e kv)
          (setq ctr (qj:ent-center e))
          (if ctr
            (qj:draw-mtext (list (car ctr) (+ (cadr ctr) (* 1.8 *QJ-TXT-H*)))
                           (strcat "[" *QJ-EQ-TAG* "]") (* 0.9 *QJ-TXT-H*) 0.0 "QJ_ANNO" 2 5
                           (list (cons "KIND" "EQ_LABEL") (cons "PARENT" (qj:ent-handle e))))
          )
          (princ (strcat "\n[完成] 已无损绑定设备 [" *QJ-EQ-TAG* "] (EL" (qj:fmt-el *QJ-EQ-EL*) ")。"))
          (setq *QJ-EQ-TAG* (qj:inc-id *QJ-EQ-TAG*))
        )
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.11 QJNODE — 放置跨层竖井/变标高/手孔井/过线盒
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

;; 辅助: 从用户点选获取设备位号
(defun qj:pick-eq-tag (prompt-str scene / sel e kv tag)
  (setq sel (entsel prompt-str))
  (if sel
    (progn
      (setq e (car sel) kv (qj:read-kv e))
      (cond
        ((= (qj:assoc-get "KIND" kv "") "EQ") (qj:assoc-get "TAG" kv ""))
        ((= (qj:assoc-get "KIND" kv "") "EQ_LABEL")
         ;; 点到了设备标签则通过 PARENT 找到本体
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

;; 辅助: 查找离点 pt 最近的图节点 vid
(defun qj:nearest-graph-v (gnodes pt / best-v best-d gn d)
  (setq best-v nil best-d 1e18)
  (foreach gn gnodes
    (setq d (qj:dist2d pt (nth 1 gn)))
    (if (< d best-d) (setq best-d d best-v (car gn)))
  )
  best-v
)

;; 10.12 QJLINK — 点选起止设备单条自动敷设电缆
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
                (princ "\n正在构建 2.5D 拓扑图并执行自动寻路...")
                (setq graph (qj:build-graph scene) via-v nil)
                (if *QJ-CAB-VIA*
                  (progn
                    (setq via-p (getpoint "\n请在图上点选必经桥架/埋管/节点位置: "))
                    (if via-p (setq via-v (list (qj:nearest-graph-v (nth 0 graph) via-p))))
                  )
                )
                (setq res (qj:route-and-draw-cable
                            graph *QJ-CAB-ID* ftag ttag *QJ-CAB-SYS* *QJ-CAB-SPEC*
                            *QJ-CAB-N* *QJ-CAB-OD* via-v nil (not (null via-v))))
                (if res
                  (progn
                    (if *QJ-CAB-TRACE* (qj:highlight-cable *QJ-CAB-ID*))
                    (setq *QJ-CAB-ID* (qj:inc-id *QJ-CAB-ID*))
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

;; 10.13 QJAUTO — 一键批量重算全图所有未锁定电缆路径
(defun c:QJAUTO (/ scene graph cables ok-cnt skip-cnt fail-cnt kv cid ftag ttag sys spec cnt od res)
  (qj:begin-tx)
  (qj:init-env)
  (setq scene  (qj:scan-scene)
        cables (qj:collect-master-cables scene))
  (if (null cables)
    (princ "\n[提示] 当前图纸暂无已登记电缆，请先用 QJLINK 敷设或 QJIMPORT 导入清册。")
    (progn
      (princ (strcat "\n正在构建 2.5D 拓扑图并重算 " (itoa (length cables)) " 条电缆..."))
      (setq graph (qj:build-graph scene) ok-cnt 0 skip-cnt 0 fail-cnt 0)
      (foreach kv cables
        (if (= (qj:assoc-get "LOCKED" kv "0") "1")
          (setq skip-cnt (1+ skip-cnt))
          (progn
            (setq cid  (qj:assoc-get "CID" kv "")
                  ftag (qj:assoc-get "FROM" kv "")
                  ttag (qj:assoc-get "TO" kv "")
                  sys  (qj:assoc-get "SYS" kv "P")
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

;; 10.14 QJIMPORT — 导入 CSV 电缆清册并批量自动敷设 (原生兼容 LVSingleLine.lsp 导出表!)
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
              ;; 自动识别是否为 LVSingleLine 18列表格式 (含 >=14 列)
              (if (>= (length header) 14) (setq is-lv T))
              (princ (strcat "\n[QJIMPORT] 检测到格式: " (if is-lv "LVSingleLine 一次系统图 CSV" "QJ 标准电缆清册 CSV")))
              (while (setq line (read-line fp))
                (if (/= (qj:trim line) "")
                  (progn
                    (setq cols (qj:split-csv line) row-idx (1+ row-idx))
                    (if is-lv
                      ;; LVSingleLine 列映射: 0=配电屏编号(From), 3=回路编号, 4=回路用途, 5=功能箱编号(To), 12=电缆编号, 13=型号规格
                      (progn
                        (setq ftag (if (> (length cols) 0) (nth 0 cols) "")
                              ttag (if (and (> (length cols) 5) (/= (nth 5 cols) ""))
                                     (nth 5 cols)
                                     (if (> (length cols) 4) (nth 4 cols) ""))
                              cid  (if (and (> (length cols) 12) (/= (nth 12 cols) ""))
                                     (nth 12 cols)
                                     (if (> (length cols) 3) (nth 3 cols) (strcat "W" (qj:pad-int row-idx 2))))
                              spec (if (> (length cols) 13) (nth 13 cols) "ZC-YJV-4x120+1x70")
                              sys  "P"
                              cnt  1)
                        (if (and (/= spec "") (not (qj:str-find (strcase spec) "YJ")) (not (qj:str-find (strcase spec) "BYJ")))
                          (setq spec (strcat "ZC-YJV-0.6/1kV-" spec))
                        )
                        (setq od (qj:lookup-cable-od spec))
                      )
                      ;; 标准 QJ CSV: 0=CableID, 1=From, 2=To, 3=System, 4=Spec, 5=Count, 6=OD
                      (progn
                        (setq cid  (if (> (length cols) 0) (nth 0 cols) (strcat "W" (qj:pad-int row-idx 2)))
                              ftag (if (> (length cols) 1) (nth 1 cols) "")
                              ttag (if (> (length cols) 2) (nth 2 cols) "")
                              sys  (if (and (> (length cols) 3) (/= (nth 3 cols) "")) (strcase (nth 3 cols)) "P")
                              spec (if (and (> (length cols) 4) (/= (nth 4 cols) "")) (nth 4 cols) "ZC-YJV-0.6/1kV-5x16")
                              cnt  (if (> (length cols) 5) (max 1 (qj:parse-int (nth 5 cols) 1)) 1)
                              od   (if (and (> (length cols) 6) (> (qj:parse-real (nth 6 cols) 0.0) 0.0))
                                     (qj:parse-real (nth 6 cols) 20.0)
                                     (qj:lookup-cable-od spec)))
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

;; 10.15 QJTRACE — 高亮巡检电缆 2.5D 路径 (点选电缆或设备; 直接回车清除高亮)
(defun c:QJTRACE (/ sel e kv kind cid tag scene cables hit-cids)
  (qj:begin-tx)
  (setq sel (entsel "\n请点选要巡检的电缆路由线或电气设备 <直接回车清除高亮>: "))
  (if (null sel)
    (progn
      (qj:delete-by-kind "TRACE_GFX")
      (princ "\n[QJTRACE] 已清除高亮路径标记。")
    )
    (progn
      (setq e (car sel) kv (qj:read-kv e) kind (qj:assoc-get "KIND" kv ""))
      (cond
        ((= kind "CABLE")
         (qj:highlight-cable (qj:assoc-get "CID" kv "")))
        ((or (= kind "EQ") (= kind "EQ_LABEL"))
         (if (= kind "EQ_LABEL")
           (setq e (handent (qj:assoc-get "PARENT" kv "")) kv (if e (qj:read-kv e) nil))
         )
         (setq tag (strcase (qj:assoc-get "TAG" kv ""))
               scene (qj:scan-scene)
               cables (qj:collect-master-cables scene)
               hit-cids nil)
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

;; 10.16 QJREROUTE — 为单条电缆指定必经点或禁行段重算并锁定
(defun c:QJREROUTE (/ sel e kv cid ftag ttag sys spec cnt od scene graph opt via-p via-v ban-sel ban-kv avoid-ids res)
  (qj:begin-tx)
  (setq sel (entsel "\n请点选要改道重算的电缆路由线: "))
  (if sel
    (progn
      (setq e (car sel) kv (qj:read-kv e))
      (if (/= (qj:assoc-get "KIND" kv "") "CABLE")
        (princ "\n[提示] 选中的图元不是电缆路由线。")
        (progn
          (setq cid  (qj:assoc-get "CID" kv "")
                ftag (qj:assoc-get "FROM" kv "")
                ttag (qj:assoc-get "TO" kv "")
                sys  (qj:assoc-get "SYS" kv "P")
                spec (qj:assoc-get "SPEC" kv "")
                cnt  (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
                od   (qj:parse-real (qj:assoc-get "OD" kv "20.0") 20.0)
                scene (qj:scan-scene)
                graph (qj:build-graph scene)
                via-v nil avoid-ids nil)
          (initget "Via Avoid Unlock")
          (setq opt (getkword "\n改道方式 [必经点(V)/避开某段(A)/解除锁定并自动重算(U)] <V>: "))
          (if (null opt) (setq opt "Via"))
          (cond
            ((= opt "Via")
             (setq via-p (getpoint "\n请点选必经桥架/埋管/节点位置: "))
             (if via-p (setq via-v (list (qj:nearest-graph-v (nth 0 graph) via-p))))
             (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od via-v nil T)))
            ((= opt "Avoid")
             (setq ban-sel (entsel "\n请点选禁止通行的桥架中心线或埋管: "))
             (if ban-sel
               (progn
                 (setq ban-kv (qj:read-kv (car ban-sel)))
                 (if (= (qj:assoc-get "KIND" ban-kv "") "TRAY_GFX")
                   (setq ban-kv (qj:read-kv (handent (qj:assoc-get "PARENT" ban-kv ""))))
                 )
                 (if (/= (qj:assoc-get "ID" ban-kv "") "")
                   (setq avoid-ids (list (strcase (qj:assoc-get "ID" ban-kv ""))))
                 )
               )
             )
             (setq res (qj:route-and-draw-cable graph cid ftag ttag sys spec cnt od nil avoid-ids T)))
            ((= opt "Unlock")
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

;; 10.17 QJEDIT — 修改已有桥架/埋管规格、系统与标高并联动重建
(defun c:QJEDIT (/ sel e kv kind new-kv ed)
  (qj:begin-tx)
  (setq sel (entsel "\n请点选要修改参数的桥架(中心线或双线)或埋管: "))
  (if sel
    (progn
      (setq e (car sel) kv (qj:read-kv e) kind (qj:assoc-get "KIND" kv ""))
      (if (= kind "TRAY_GFX")
        (setq e (handent (qj:assoc-get "PARENT" kv "")) kv (if e (qj:read-kv e) nil) kind (qj:assoc-get "KIND" kv ""))
      )
      (cond
        ((= kind "TRAY")
         (setq *QJ-TRAY-SYS*   (qj:assoc-get "SYS" kv "P")
               *QJ-TRAY-TYPE*  (qj:assoc-get "TTYPE" kv "CT")
               *QJ-TRAY-W*     (qj:parse-real (qj:assoc-get "W" kv "300") 300.0)
               *QJ-TRAY-H*     (qj:parse-real (qj:assoc-get "H" kv "150") 150.0)
               *QJ-TRAY-EL1*   (qj:parse-real (qj:assoc-get "EL1" kv "3.60") 3.60)
               *QJ-TRAY-EL2*   (qj:parse-real (qj:assoc-get "EL2" kv "3.60") 3.60)
               *QJ-TRAY-ZONE*  (qj:assoc-get "ZONE" kv "1F")
               *QJ-TRAY-BEND*  (qj:assoc-get "BEND" kv "M"))
         (if (qj:dlg-tray)
           (progn
             (setq new-kv (list (cons "KIND" "TRAY")
                                (cons "ID" (qj:assoc-get "ID" kv "T-001"))
                                (cons "SYS" *QJ-TRAY-SYS*)
                                (cons "TTYPE" *QJ-TRAY-TYPE*)
                                (cons "W" (qj:fmt *QJ-TRAY-W* 0))
                                (cons "H" (qj:fmt *QJ-TRAY-H* 0))
                                (cons "EL1" (qj:fmt *QJ-TRAY-EL1* 2))
                                (cons "EL2" (qj:fmt *QJ-TRAY-EL2* 2))
                                (cons "ZONE" *QJ-TRAY-ZONE*)
                                (cons "ALIGN" (qj:assoc-get "ALIGN" kv "C"))
                                (cons "BEND" *QJ-TRAY-BEND*)))
             (qj:write-kv e new-kv)
             (qj:rebuild-all-tray-gfx)
             (princ (strcat "\n[QJEDIT] 已更新桥架 " (qj:assoc-get "ID" kv "") " 并重建双线与配件。"))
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
             (setq new-kv (list (cons "KIND" "PIPE")
                                (cons "ID" (qj:assoc-get "ID" kv "P-001"))
                                (cons "SYS" *QJ-PIPE-SYS*)
                                (cons "MAT" *QJ-PIPE-MAT*)
                                (cons "DN" (qj:fmt *QJ-PIPE-DN* 0))
                                (cons "CNT" (itoa *QJ-PIPE-CNT*))
                                (cons "LAY" *QJ-PIPE-LAY*)
                                (cons "EL1" (qj:fmt *QJ-PIPE-EL1* 2))
                                (cons "EL2" (qj:fmt *QJ-PIPE-EL2* 2))
                                (cons "ZONE" *QJ-PIPE-ZONE*)))
             (qj:write-kv e new-kv)
             ;; 同步更新敷设图层
             (setq ed (entget e))
             (entmod (subst (cons 8 (qj:lay-pipe-layer *QJ-PIPE-LAY*)) (assoc 8 ed) ed))
             (princ (strcat "\n[QJEDIT] 已更新埋管 " (qj:assoc-get "ID" kv "") " 属性与图层。"))
           )
         ))
        (T (princ "\n[提示] 选中的图元不是 QJ 桥架或埋管。"))
      )
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.18 QJREDRAW — 一键重建全图桥架双线与标准配件
(defun c:QJREDRAW (/ cnt)
  (qj:begin-tx)
  (qj:init-env)
  (setq cnt (qj:rebuild-all-tray-gfx))
  (princ (strcat "\n[QJREDRAW] 已根据中心线重建 " (itoa cnt) " 段桥架双线、弯通、三通、四通与立交避让！"))
  (qj:end-tx)
  (princ)
)

;; 10.19 QJLAB — 批量重新生成全图桥架与埋管标注 (遮罩置顶)
(defun c:QJLAB (/ scene it cnt)
  (qj:begin-tx)
  (qj:init-env)
  (qj:delete-by-kind "LABEL")
  (setq scene (qj:scan-scene) cnt 0)
  (foreach it (qj:assoc-get "TRAYS" scene nil)
    (qj:make-route-label (nth 1 it))
    (setq cnt (1+ cnt))
  )
  (foreach it (qj:assoc-get "PIPES" scene nil)
    (qj:make-route-label (nth 1 it))
    (setq cnt (1+ cnt))
  )
  (princ (strcat "\n[QJLAB] 已生成 " (itoa cnt) " 处桥架/埋管遮罩标注。"))
  (qj:end-tx)
  (princ)
)

;; 10.20 QJHR — 一键显隐 QJ_CABLE 电缆路由线图层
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

;; 10.21 QJSTAT — 命令行即时汇总电缆、桥架、埋管工程量与填充率预览
(defun c:QJSTAT (/ scene cables trays pipes spec-map tray-map pipe-map fills
                   kv key prev len-m cnt grand-cab it f lim-pct warn-str)
  (setq scene  (qj:scan-scene)
        cables (qj:collect-master-cables scene)
        trays  (qj:assoc-get "TRAYS" scene nil)
        pipes  (qj:assoc-get "PIPES" scene nil)
        fills  (qj:calc-tray-fills scene))

  (princ "\n========================================================================")
  (princ "\n  QJRouteMac 工程量统计汇总 (1单位=1mm -> 输出单位: m)")
  (princ "\n========================================================================")

  ;; 1. 电缆按型号规格汇总
  (setq spec-map nil grand-cab 0.0)
  (foreach kv cables
    (setq key   (qj:assoc-get "SPEC" kv "未知规格")
          len-m (qj:parse-real (qj:assoc-get "LTOTAL" kv "0") 0.0)
          cnt   (qj:parse-int  (qj:assoc-get "CNT" kv "1") 1)
          prev  (qj:assoc-get key spec-map '(0 . 0.0)))
    (setq spec-map (qj:assoc-set key (cons (+ (car prev) cnt) (+ (cdr prev) len-m)) spec-map)
          grand-cab (+ grand-cab len-m))
  )
  (princ (strcat "\n[1] 电缆统计 (共 " (itoa (length cables)) " 条回路，合计总长 " (qj:fmt grand-cab 1) " m):"))
  (if (null spec-map)
    (princ "\n    (暂无已敷设电缆)")
    (foreach it spec-map
      (princ (strcat "\n    • " (car it) "  |  " (itoa (cadr it)) " 根  |  " (qj:fmt (cddr it) 1) " m"))
    )
  )

  ;; 2. 桥架按规格汇总
  (setq tray-map nil)
  (foreach it trays
    (setq kv    (nth 2 it)
          key   (strcat (qj:assoc-get "SYS" kv "P") "-" (qj:assoc-get "TTYPE" kv "CT") "-"
                        (qj:assoc-get "W" kv "300") "x" (qj:assoc-get "H" kv "150"))
          len-m (* 0.001 (qj:poly-total-len (nth 3 it)))
          prev  (qj:assoc-get key tray-map 0.0))
    (setq tray-map (qj:assoc-set key (+ prev len-m) tray-map))
  )
  (princ (strcat "\n[2] 桥架统计 (共 " (itoa (length trays)) " 条路由段):"))
  (if (null tray-map)
    (princ "\n    (暂无桥架)")
    (foreach it tray-map
      (princ (strcat "\n    • " (car it) "  |  " (qj:fmt (cdr it) 2) " m"))
    )
  )

  ;; 3. 桥架填充率预警预览
  (if fills
    (progn
      (princ "\n[3] 桥架电缆填充率预览 (电力<=40%, 弱电<=50%):")
      (foreach f fills
        (setq lim-pct (if (= (nth 5 f) "C") 50.0 40.0)
              warn-str (if (> (nth 4 f) lim-pct) "  <<< [超载警告! 建议扩容]" ""))
        (if (> (nth 1 f) 0)
          (princ (strcat "\n    • " (nth 0 f) " [" (nth 5 f) "] : " (itoa (nth 1 f)) " 根电缆, 填充率 "
                         (qj:fmt (nth 4 f) 1) "%" warn-str))
        )
      )
    )
  )

  ;; 4. 埋管按管材+管径+敷设方式汇总
  (setq pipe-map nil)
  (foreach it pipes
    (setq kv    (nth 2 it)
          cnt   (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
          key   (strcat (qj:assoc-get "MAT" kv "SC") (qj:assoc-get "DN" kv "50") "-" (qj:assoc-get "LAY" kv "FC"))
          len-m (* (float cnt) 0.001 (qj:poly-total-len (nth 3 it)))
          prev  (qj:assoc-get key pipe-map 0.0))
    (setq pipe-map (qj:assoc-set key (+ prev len-m) pipe-map))
  )
  (princ (strcat "\n[4] 埋管统计 (共 " (itoa (length pipes)) " 条管段，含并行管数折算单管长):"))
  (if (null pipe-map)
    (princ "\n    (暂无埋管)")
    (foreach it pipe-map
      (princ (strcat "\n    • " (car it) "  |  " (qj:fmt (cdr it) 2) " m"))
    )
  )
  (princ "\n========================================================================")
  (princ)
)

;; 10.22 QJTABLE — 绘制全中文 CAD 统计表 (并可选同步导出 JSON+CSV)
(defun c:QJTABLE (/ scene cables trays pipes fills ins-pt rows headers col-ws h
                    kv spec-map tray-map pipe-map it key prev len-m cnt grand-len f-str fill-item)
  (qj:begin-tx)
  (qj:init-env)
  (if (qj:dlg-table)
    (progn
      (setq scene  (qj:scan-scene)
            cables (qj:collect-master-cables scene)
            trays  (qj:assoc-get "TRAYS" scene nil)
            pipes  (qj:assoc-get "PIPES" scene nil)
            fills  (qj:calc-tray-fills scene)
            h      *QJ-TBL-H*)
      (setq ins-pt (getpoint "\n请点选 CAD 统计表左上角插入点: "))
      (if ins-pt
        (cond
          ((= *QJ-TBL-MODE* "DET")
           (setq headers '("电缆编号" "起点设备" "终点设备" "系统" "电缆型号规格" "根数" "桥架(m)" "埋管(m)" "垂直(m)" "预留(m)" "单根长(m)" "总长(m)")
                 col-ws  (list (* 12 h) (* 12 h) (* 12 h) (* 6 h) (* 26 h) (* 6 h) (* 9 h) (* 9 h) (* 9 h) (* 9 h) (* 10 h) (* 10 h))
                 rows nil grand-len 0.0)
           (foreach kv cables
             (setq grand-len (+ grand-len (qj:parse-real (qj:assoc-get "LTOTAL" kv "0") 0.0)))
             (setq rows (cons (list (qj:assoc-get "CID" kv "")
                                    (qj:assoc-get "FROM" kv "")
                                    (qj:assoc-get "TO" kv "")
                                    (qj:assoc-get "SYS" kv "")
                                    (qj:assoc-get "SPEC" kv "")
                                    (qj:assoc-get "CNT" kv "1")
                                    (qj:assoc-get "LTRAY" kv "0")
                                    (qj:assoc-get "LPIPE" kv "0")
                                    (qj:assoc-get "LVERT" kv "0")
                                    (qj:assoc-get "LTERM" kv "0")
                                    (qj:assoc-get "LSINGLE" kv "0")
                                    (qj:assoc-get "LTOTAL" kv "0")) rows))
           )
           (setq rows (append (reverse rows)
                              (list (list "合计" (strcat (itoa (length cables)) " 回路") "" "" "" "" "" "" "" "" "" (qj:fmt grand-len 1)))))
           (qj:draw-cad-table ins-pt "电缆自动敷设清册及 2.5D 长度明细表" headers col-ws rows h))

          ((= *QJ-TBL-MODE* "SUM")
           (setq spec-map nil grand-len 0.0)
           (foreach kv cables
             (setq key   (qj:assoc-get "SPEC" kv "")
                   len-m (qj:parse-real (qj:assoc-get "LTOTAL" kv "0") 0.0)
                   cnt   (qj:parse-int  (qj:assoc-get "CNT" kv "1") 1)
                   prev  (qj:assoc-get key spec-map '(0 . 0.0)))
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
           (setq rows (append (reverse rows)
                              (list (list "合计" "" "" (qj:fmt grand-len 1) ""))))
           (qj:draw-cad-table ins-pt "电缆工程量按型号规格汇总表" headers col-ws rows h))

          ((= *QJ-TBL-MODE* "BOM")
           (setq headers '("类别" "编号/规格" "系统/敷设" "单段/折算长度(m)" "电缆数/填充率")
                 col-ws  (list (* 10 h) (* 24 h) (* 14 h) (* 16 h) (* 18 h))
                 rows nil)
           (foreach it trays
             (setq kv (nth 2 it)
                   key (qj:assoc-get "ID" kv "")
                   len-m (* 0.001 (qj:poly-total-len (nth 3 it)))
                   fill-item (assoc key fills)
                   f-str (if fill-item (strcat (itoa (nth 1 fill-item)) "根 / " (qj:fmt (nth 4 fill-item) 1) "%") "-"))
             (setq rows (cons (list "桥架"
                                    (strcat key " (" (qj:assoc-get "TTYPE" kv "CT") "-" (qj:assoc-get "W" kv "300") "x" (qj:assoc-get "H" kv "150") ")")
                                    (strcat (qj:assoc-get "SYS" kv "P") " EL" (qj:fmt-el (qj:parse-real (qj:assoc-get "EL1" kv "3.6") 3.6)))
                                    (qj:fmt len-m 2)
                                    f-str) rows))
           )
           (foreach it pipes
             (setq kv (nth 2 it)
                   cnt (qj:parse-int (qj:assoc-get "CNT" kv "1") 1)
                   len-m (* (float cnt) 0.001 (qj:poly-total-len (nth 3 it))))
             (setq rows (cons (list "埋管"
                                    (strcat (qj:assoc-get "ID" kv "") " (" (if (> cnt 1) (strcat (itoa cnt) "x") "")
                                            (qj:assoc-get "MAT" kv "SC") (qj:assoc-get "DN" kv "50") ")")
                                    (strcat (qj:assoc-get "SYS" kv "P") " / " (qj:assoc-get "LAY" kv "FC"))
                                    (qj:fmt len-m 2)
                                    "-") rows))
           )
           (qj:draw-cad-table ins-pt "桥架与埋管路由工程量汇总表" headers col-ws (reverse rows) h))
        )
      )
      (if *QJ-TBL-EXP* (qj:export-snapshot))
    )
  )
  (qj:end-tx)
  (princ)
)

;; 10.23 QJEXPORT — 单独导出 JSON 拓扑快照与 CSV 工程量清单
(defun c:QJEXPORT ()
  (qj:export-snapshot)
  (princ)
)

;; 10.24 QJCLEAN — 按类别安全清理 QJ 辅助图元
(defun c:QJCLEAN (/ opt cnt)
  (qj:begin-tx)
  (initget "Trace Cable Label Table All")
  (setq opt (getkword "\n清理类别 [高亮检查(T)/电缆路由线(C)/标注文字(L)/统计表格(B)/全部QJ图元(A)] <T>: "))
  (if (null opt) (setq opt "Trace"))
  (setq cnt 0)
  (cond
    ((= opt "Trace") (setq cnt (qj:delete-by-kind "TRACE_GFX")))
    ((= opt "Cable") (setq cnt (+ (qj:delete-by-kind "CABLE") (qj:delete-by-kind "TRACE_GFX"))))
    ((= opt "Label") (setq cnt (+ (qj:delete-by-kind "LABEL") (qj:delete-by-kind "EQ_LABEL") (qj:delete-by-kind "NODE_LABEL"))))
    ((= opt "Table") (setq cnt (qj:delete-by-kind "TABLE_GFX")))
    ((= opt "All")
     (foreach k '("TRACE_GFX" "CABLE" "LABEL" "EQ_LABEL" "NODE_LABEL" "TABLE_GFX" "TRAY_GFX" "TRAY" "PIPE" "EQ" "EQ_GFX" "NODE")
       (setq cnt (+ cnt (qj:delete-by-kind k)))
     ))
  )
  (princ (strcat "\n[QJCLEAN] 已安全清理 " (itoa cnt) " 个图元。"))
  (qj:end-tx)
  (princ)
)

;; 启动加载横幅提示
(princ (strcat "\n[QJRouteMac " *QJ-VERSION* "] 加载成功！(macOS 纯 AutoLISP 桥架/埋管/自动敷设系统)"))
(princ "\n输入 QJHELP 查看命令速查表；建议首次使用先运行 QJINIT 初始化图层。")
(princ)
