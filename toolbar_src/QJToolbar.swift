import Cocoa
import Carbon
import ApplicationServices

// ============================================================================
// QJToolbar.app (v1.2.3) — AutoCAD for Mac 常驻悬浮置顶命令面板 (Native Swift NSPanel)
// 关键升级 (v1.2.3):
//   - LaunchServices 进程树自解耦: 若由 AutoCAD startapp 直接子进程拉起，自动通过
//     NSWorkspace.openApplication 独立重启，彻底消除 macOS TCC 责任链归属 AutoCAD 的坑!
//   - 物理键盘键码 (CGKeyCode) 投递 + 等待 AutoCAD 真正置前，彻底解决中文输入法拦截/丢字
//   - 内置「辅助功能授权引导条 + 1.5s 自动检测 + 一键定位 App」，勾选后无需重启即刻生效
//   - 顶部「常用 | 更多」双页签恒定高度 + 四边可见区防出屏 + 悬停零黑点 + 新增格式刷(QJMATCH)
// ============================================================================

struct CmdItem {
    let title: String
    let cmd: String
    let tip: String
    let accent: NSColor
}

struct CmdSection {
    let title: String
    let items: [CmdItem]
}

final class CommandDispatcher {
    // 标准美式 ANSI 物理键码表 (直接发硬件虚拟键码，不受第三方中文输入法 Unicode 拦截)
    private static let ansiKeyMap: [Character: CGKeyCode] = [
        "a": 0,  "s": 1,  "d": 2,  "f": 3,  "h": 4,  "g": 5,  "z": 6,  "x": 7,
        "c": 8,  "v": 9,  "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16,
        "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25,
        "7": 26, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37,
        "j": 38, "k": 40, "n": 45, "m": 46, " ": 49, "-": 27
    ]

    static func checkAccessibility(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let opts = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(opts)
    }

    static func openAccessibilitySettings() {
        _ = checkAccessibility(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    static func revealAppInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    static func findAutoCAD() -> NSRunningApplication? {
        for app in NSWorkspace.shared.runningApplications {
            let bid = (app.bundleIdentifier ?? "").lowercased()
            let name = (app.localizedName ?? "").lowercased()
            if bid.contains("autodesk.autocad") || name.contains("autocad") {
                return app
            }
        }
        return nil
    }

    static func send(command: String, statusHandler: @escaping (String) -> Void) {
        guard checkAccessibility(prompt: false) else {
            openAccessibilitySettings()
            statusHandler("未获辅助功能授权：请点击上方「打开设置」勾选 QJToolbar")
            return
        }
        guard let cad = findAutoCAD() else {
            statusHandler("未检测到运行中的 AutoCAD for Mac")
            return
        }

        cad.activate(options: [.activateAllWindows])
        statusHandler("正在发送: \(command)...")

        // 等待 AutoCAD 真正成为前台窗口 (最长 400ms，每 25ms 轮询一次)
        waitAndDispatch(cad: cad, command: command, attemptsLeft: 16, statusHandler: statusHandler)
    }

    private static func waitAndDispatch(cad: NSRunningApplication, command: String, attemptsLeft: Int, statusHandler: @escaping (String) -> Void) {
        if !cad.isActive && attemptsLeft > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) {
                waitAndDispatch(cad: cad, command: command, attemptsLeft: attemptsLeft - 1, statusHandler: statusHandler)
            }
            return
        }

        // 切至纯 ASCII 键盘布局后延迟 35ms 投递物理键码，避免任何中文输入法截获
        let prevSource = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
        let asciiSource = TISCopyCurrentASCIICapableKeyboardInputSource()?.takeRetainedValue()
        if let asc = asciiSource {
            TISSelectInputSource(asc)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.035) {
            let src = CGEventSource(stateID: .hidSystemState)

            // 两次 ESC (等价 ^C^C 清空当前命令)
            postKey(src: src, keyCode: 53)
            usleep(28_000)
            postKey(src: src, keyCode: 53)
            usleep(45_000)

            // 逐字符发送物理键码 (AutoCAD 命令不区分大小写，无需 Shift)
            for ch in command.lowercased() {
                if let kc = ansiKeyMap[ch] {
                    postKey(src: src, keyCode: kc)
                } else {
                    for scalar in String(ch).unicodeScalars {
                        var u16 = UniChar(scalar.value)
                        if let down = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true),
                           let up = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false) {
                            down.flags = []
                            up.flags = []
                            down.keyboardSetUnicodeString(stringLength: 1, unicodeString: &u16)
                            up.keyboardSetUnicodeString(stringLength: 1, unicodeString: &u16)
                            down.post(tap: .cghidEventTap)
                            up.post(tap: .cghidEventTap)
                        }
                    }
                }
                usleep(6_000)
            }

            // 回车执行
            usleep(25_000)
            postKey(src: src, keyCode: 36)
            statusHandler("已发送: \(command)")

            // 恢复原输入法
            if let prev = prevSource {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                    TISSelectInputSource(prev)
                }
            }
        }
    }

    private static func postKey(src: CGEventSource?, keyCode: CGKeyCode) {
        if let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true),
           let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false) {
            down.flags = []
            up.flags = []
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
    }
}

final class CommandButton: NSButton {
    let cadCommand: String
    private let rawTitle: String
    private let dotColor: NSColor
    private var hovered = false

    init(item: CmdItem, target: AnyObject?, action: Selector?) {
        self.cadCommand = item.cmd
        self.rawTitle = item.title
        self.dotColor = item.accent
        super.init(frame: .zero)
        self.toolTip = "\(item.tip) [\(item.cmd)]"
        self.target = target
        self.action = action
        self.isBordered = false
        self.wantsLayer = true
        self.alignment = .left
        self.layer?.cornerRadius = 7
        self.layer?.borderWidth = 1
        self.translatesAutoresizingMaskIntoConstraints = false
        updateAppearance()

        let track = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(track)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        updateAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        updateAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    private func updateAppearance() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let txtColor: NSColor = isDark ? .white : NSColor(white: 0.10, alpha: 1.0)
        if hovered {
            layer?.backgroundColor = dotColor.withAlphaComponent(isDark ? 0.30 : 0.16).cgColor
            layer?.borderColor = dotColor.withAlphaComponent(0.85).cgColor
        } else {
            layer?.backgroundColor = (isDark ? NSColor.white.withAlphaComponent(0.08) : NSColor.black.withAlphaComponent(0.04)).cgColor
            layer?.borderColor = (isDark ? NSColor.white.withAlphaComponent(0.14) : NSColor.black.withAlphaComponent(0.10)).cgColor
        }
        let para = NSMutableParagraphStyle()
        para.alignment = .left
        para.lineBreakMode = .byClipping
        let attr = NSMutableAttributedString(string: " ● ", attributes: [
            .foregroundColor: dotColor,
            .font: NSFont.systemFont(ofSize: 9.5, weight: .bold),
            .paragraphStyle: para
        ])
        attr.append(NSAttributedString(string: rawTitle, attributes: [
            .foregroundColor: txtColor,
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .paragraphStyle: para
        ]))
        self.attributedTitle = attr
    }
}

final class ToolbarAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var panel: NSPanel!
    private var rootStack: NSStackView!
    private var authBanner: NSView!
    private var tabControl: NSSegmentedControl!
    private var primaryTabView: NSStackView!
    private var moreTabView: NSStackView!
    private var bodyWrapper: NSStackView!
    private var foldBtn: NSButton!
    private var statusLabel: NSTextField!
    private var authTimer: Timer?
    private var isFolded = false

    private let posKey = "QJToolbarFrameOrigin"

    private let primarySections: [CmdSection] = [
        CmdSection(title: "① 路由绘制", items: [
            CmdItem(title: "画桥架",   cmd: "QJTRAY",    tip: "连续绘制双线桥架(含100x100，按S换规格)", accent: .systemBlue),
            CmdItem(title: "电缆沟",   cmd: "QJTRENCH",  tip: "连续绘制双线电缆沟(含400x600/600x600)", accent: .systemBlue),
            CmdItem(title: "电缆井",   cmd: "QJWELL",    tip: "布置可改尺寸电缆井(外壁自动连通)", accent: .systemBlue),
            CmdItem(title: "直画埋管", cmd: "QJPIPE",    tip: "直接连续绘制圆角埋管(按S换管径)", accent: .systemTeal),
            CmdItem(title: "桥架转管", cmd: "QJT2P",     tip: "从桥架/电缆沟引出转埋管至设备", accent: .systemTeal),
            CmdItem(title: "格式刷",   cmd: "QJMATCH",   tip: "一键将桥架/沟/埋管规格与标高刷给同类路由", accent: .systemTeal),
        ]),
        CmdSection(title: "② 设备与敷设", items: [
            CmdItem(title: "放设备",   cmd: "QJEQ",      tip: "布置12类专属编号电气设备", accent: .systemGreen),
            CmdItem(title: "绑已有块", cmd: "QJBIND",    tip: "无损绑定底图已有图块/矩形", accent: .systemGreen),
            CmdItem(title: "跨层竖井", cmd: "QJNODE",    tip: "放置跨层竖井/变标高/过线盒", accent: .systemGreen),
            CmdItem(title: "自动连线", cmd: "QJLINK",    tip: "点选起止设备2.5D自动敷设电缆", accent: .systemMint),
            CmdItem(title: "全图重算", cmd: "QJAUTO",    tip: "批量重算全图未锁定电缆路径", accent: .systemMint),
            CmdItem(title: "导CSV表",  cmd: "QJIMPORT",  tip: "导入CSV清册(兼容LVSingleLine)批量敷设", accent: .systemMint),
        ]),
        CmdSection(title: "③ 点查与校核", items: [
            CmdItem(title: "查标高尺寸", cmd: "QJINFO",    tip: "分层穿透点查路由/设备/电缆(支持过滤)", accent: .systemOrange),
            CmdItem(title: "改参数标高", cmd: "QJEDIT",    tip: "修改桥架/沟/井/管/设备/竖井规格标高", accent: .systemOrange),
            CmdItem(title: "打断桥架",   cmd: "QJSPLIT",   tip: "在交叉点或指定点打断桥架/沟并自动更新填充率", accent: .systemOrange),
            CmdItem(title: "填充热力图", cmd: "QJHEAT",    tip: "桥架与埋管填充率绿/黄/红热力图可视化", accent: .systemRed),
            CmdItem(title: "一键扩容",   cmd: "QJUPGRADE", tip: "自动扩容超载桥架与埋管并同步刷新标注", accent: .systemRed),
            CmdItem(title: "全图体检",   cmd: "QJCHECK",   tip: "全图拓扑断连/系统隔离/超载/弯头限值自检", accent: .systemRed),
        ]),
        CmdSection(title: "④ 出表与协同", items: [
            CmdItem(title: "CAD统计表",  cmd: "QJTABLE",   tip: "生成明细/汇总/路由BOM全中文CAD表格", accent: .systemPurple),
            CmdItem(title: "伴生工作台", cmd: "QJPANEL",   tip: "导出快照并打开macOS伴生工作台与5-Sheet Excel", accent: .systemIndigo),
            CmdItem(title: "一键同步",   cmd: "QJSYNC",    tip: "零弹窗直接将伴生工作台方案写回DWG", accent: .systemIndigo),
            CmdItem(title: "显隐电缆",   cmd: "QJHR",      tip: "一键切换显示/隐藏 QJ_CABLE 电缆层", accent: .systemTeal),
            CmdItem(title: "刷新标注",   cmd: "QJLAB",     tip: "重建全图防碰撞分段独立标注(批量极速置顶)", accent: .systemPurple),
            CmdItem(title: "清理红圈",   cmd: "QJCLEAN",   tip: "清除检查红圈、热力图或辅助标记", accent: .systemGray),
        ]),
    ]

    private let moreSections: [CmdSection] = [
        CmdSection(title: "单线转换与极速绘制", items: [
            CmdItem(title: "极速埋管",   cmd: "QJPIPEQ",   tip: "免弹窗沿用上次管径立即开画", accent: .systemTeal),
            CmdItem(title: "线转桥架",   cmd: "QJ2TRAY",   tip: "选中普通直线/多段线批量转双线桥架", accent: .systemBlue),
            CmdItem(title: "线转沟道",   cmd: "QJ2TRENCH", tip: "选中普通直线/多段线批量转双线电缆沟", accent: .systemBlue),
            CmdItem(title: "线转埋管",   cmd: "QJ2PIPE",   tip: "选中普通直线/多段线批量转智能埋管", accent: .systemTeal),
            CmdItem(title: "引出转实管", cmd: "QJMATDROP", tip: "将自动生成的虚拟引出段一键转为真实埋管", accent: .systemTeal),
            CmdItem(title: "重建双线",   cmd: "QJREDRAW",  tip: "拉伸移动中心线后一键重建双线与配件", accent: .systemBlue),
        ]),
        CmdSection(title: "电缆巡检与改道", items: [
            CmdItem(title: "电缆巡检",   cmd: "QJTRACE",   tip: "高亮巡检电缆完整2.5D路径与分段明细(含压降)", accent: .systemOrange),
            CmdItem(title: "手动改道",   cmd: "QJREROUTE", tip: "指定必经段或禁行段重新敷设并锁定", accent: .systemOrange),
            CmdItem(title: "拓扑诊断",   cmd: "QJDIAG",    tip: "命令行输出桥架/井/管/设备挂接明细", accent: .systemGray),
        ]),
        CmdSection(title: "工程量统计", items: [
            CmdItem(title: "工程量统计", cmd: "QJSTAT",    tip: "命令行即时汇总全图工程量", accent: .systemPurple),
            CmdItem(title: "工程统计表", cmd: "QJTABLE",   tip: "生成CAD统计表(支持框选局部)并导出快照", accent: .systemPurple),
            CmdItem(title: "导出快照",   cmd: "QJEXPORT",  tip: "导出 v1.2 JSON 拓扑快照(支持整图/框选)", accent: .systemIndigo),
        ]),
        CmdSection(title: "系统与设置", items: [
            CmdItem(title: "全局设置",   cmd: "QJSET",     tip: "设置比例/字高/吸附容差/上桥阈值/波形系数", accent: .systemGray),
            CmdItem(title: "图层初始化", cmd: "QJINIT",    tip: "初始化全部 QJ_* 标准图层与线型", accent: .systemGray),
            CmdItem(title: "命令帮助",   cmd: "QJHELP",    tip: "在命令行打印全部 QJRouteMac 命令清单", accent: .systemGray),
        ]),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        let myBid = Bundle.main.bundleIdentifier ?? "com.qjroutemac.toolbar"
        let myPid = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: myBid)
            .filter { $0.processIdentifier != myPid }

        // 若已有独立实例在运行，直接唤醒已有实例并退出
        if let first = others.first {
            first.activate(options: [])
            NSApp.terminate(nil)
            return
        }

        // 关键修复: 若由 AutoCAD startapp 直接作为子进程拉起 (ppid != 1)，
        // 通过 LaunchServices 重新独立拉起自己并退出子进程，彻底切断 AutoCAD 的 TCC 责任链继承!
        let ppid = getppid()
        if ppid != 1 && !CommandLine.arguments.contains("--ls-launched") {
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.createsNewApplicationInstance = true
            cfg.activates = false
            cfg.arguments = ["--ls-launched"]
            NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: cfg) { _, _ in
                DispatchQueue.main.async {
                    NSApp.terminate(nil)
                }
            }
            return
        }

        buildPanel()
        refreshAuthUI(initial: true)
    }

    private func buildPanel() {
        let style: NSWindow.StyleMask = [.titled, .closable, .utilityWindow, .nonactivatingPanel]
        panel = NSPanel(contentRect: NSRect(x: 40, y: 200, width: 244, height: 520),
                        styleMask: style, backing: .buffered, defer: false)
        panel.title = "QJRouteMac 工具条"
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self

        let visual = NSVisualEffectView(frame: panel.contentView!.bounds)
        visual.material = .sidebar
        visual.blendingMode = .behindWindow
        visual.state = .active
        visual.autoresizingMask = [.width, .height]
        panel.contentView = visual

        rootStack = NSStackView()
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 8
        rootStack.edgeInsets = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        visual.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: visual.topAnchor),
            rootStack.leadingAnchor.constraint(equalTo: visual.leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: visual.trailingAnchor),
        ])

        // 权限引导横幅 (仅在未获辅助功能授权时自动显示，勾选后自动消失!)
        authBanner = buildAuthBanner()
        authBanner.isHidden = true
        rootStack.addArrangedSubview(authBanner)

        // 顶部: 「常用 | 更多」双页签 + 收起按钮 (高度恒定不撑爆屏幕!)
        let headRow = NSStackView()
        headRow.orientation = .horizontal
        headRow.alignment = .centerY
        headRow.spacing = 6
        headRow.translatesAutoresizingMaskIntoConstraints = false

        tabControl = NSSegmentedControl(labels: ["常用", "更多"], trackingMode: .selectOne, target: self, action: #selector(onTabChange))
        tabControl.selectedSegment = 0
        tabControl.controlSize = .small
        tabControl.segmentStyle = .rounded
        tabControl.widthAnchor.constraint(equalToConstant: 146).isActive = true

        foldBtn = NSButton(title: "收起 ▴", target: self, action: #selector(toggleFold))
        foldBtn.bezelStyle = .recessed
        foldBtn.controlSize = .small
        foldBtn.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        foldBtn.widthAnchor.constraint(equalToConstant: 66).isActive = true

        headRow.addArrangedSubview(tabControl)
        headRow.addArrangedSubview(foldBtn)
        rootStack.addArrangedSubview(headRow)

        // 内容容器
        bodyWrapper = NSStackView()
        bodyWrapper.orientation = .vertical
        bodyWrapper.alignment = .leading
        bodyWrapper.spacing = 8
        bodyWrapper.translatesAutoresizingMaskIntoConstraints = false

        primaryTabView = buildSectionsView(primarySections)
        moreTabView = buildSectionsView(moreSections)
        moreTabView.isHidden = true

        bodyWrapper.addArrangedSubview(primaryTabView)
        bodyWrapper.addArrangedSubview(moreTabView)
        rootStack.addArrangedSubview(bodyWrapper)

        // 底部状态行
        statusLabel = NSTextField(labelWithString: "就绪 · v1.2.3-Mac (点×关闭)")
        statusLabel.font = NSFont.systemFont(ofSize: 10.5)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        rootStack.addArrangedSubview(statusLabel)
        statusLabel.widthAnchor.constraint(equalToConstant: 222).isActive = true

        resizeToFit(keepTop: false)
        restorePosition()
        clampToVisibleScreen()
        panel.orderFrontRegardless()
    }

    private func buildAuthBanner() -> NSView {
        let box = NSView()
        box.wantsLayer = true
        box.layer?.cornerRadius = 7
        box.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.16).cgColor
        box.layer?.borderColor = NSColor.systemOrange.withAlphaComponent(0.65).cgColor
        box.layer?.borderWidth = 1
        box.translatesAutoresizingMaskIntoConstraints = false
        box.widthAnchor.constraint(equalToConstant: 224).isActive = true

        let v = NSStackView()
        v.orientation = .vertical
        v.alignment = .leading
        v.spacing = 5
        v.edgeInsets = NSEdgeInsets(top: 6, left: 7, bottom: 6, right: 7)
        v.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: box.topAnchor),
            v.bottomAnchor.constraint(equalTo: box.bottomAnchor),
            v.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            v.trailingAnchor.constraint(equalTo: box.trailingAnchor),
        ])

        let msg = NSTextField(wrappingLabelWithString: "需授权「辅助功能」才能发命令（若曾勾过旧版，请点减号 - 删除后重新添加）")
        msg.font = NSFont.systemFont(ofSize: 10.5, weight: .medium)
        msg.textColor = .labelColor
        msg.preferredMaxLayoutWidth = 208
        v.addArrangedSubview(msg)

        let btnRow = NSStackView()
        btnRow.orientation = .horizontal
        btnRow.spacing = 6
        let openBtn = NSButton(title: "打开设置", target: self, action: #selector(onOpenAuthSettings))
        openBtn.bezelStyle = .rounded
        openBtn.controlSize = .small
        let locateBtn = NSButton(title: "定位App", target: self, action: #selector(onRevealApp))
        locateBtn.bezelStyle = .rounded
        locateBtn.controlSize = .small
        let recheckBtn = NSButton(title: "重测", target: self, action: #selector(onRecheckAuth))
        recheckBtn.bezelStyle = .rounded
        recheckBtn.controlSize = .small
        btnRow.addArrangedSubview(openBtn)
        btnRow.addArrangedSubview(locateBtn)
        btnRow.addArrangedSubview(recheckBtn)
        v.addArrangedSubview(btnRow)
        return box
    }

    private func refreshAuthUI(initial: Bool) {
        let trusted = CommandDispatcher.checkAccessibility(prompt: false)
        let wasHidden = authBanner.isHidden
        authBanner.isHidden = trusted
        if trusted {
            authTimer?.invalidate()
            authTimer = nil
            if !initial || !wasHidden {
                statusLabel.stringValue = "已授权就绪 · v1.2.3-Mac"
                resizeToFit(keepTop: true)
            } else {
                statusLabel.stringValue = "已授权就绪 · v1.2.3-Mac (点×关闭)"
            }
        } else {
            statusLabel.stringValue = "待授权: 请勾选「辅助功能」中 QJToolbar"
            if wasHidden {
                resizeToFit(keepTop: !initial)
            }
            if authTimer == nil {
                authTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
                    self?.refreshAuthUI(initial: false)
                }
            }
        }
    }

    @objc private func onOpenAuthSettings() {
        CommandDispatcher.openAccessibilitySettings()
    }

    @objc private func onRevealApp() {
        CommandDispatcher.revealAppInFinder()
    }

    @objc private func onRecheckAuth() {
        refreshAuthUI(initial: false)
    }

    private func buildSectionsView(_ sections: [CmdSection]) -> NSStackView {
        let box = NSStackView()
        box.orientation = .vertical
        box.alignment = .leading
        box.spacing = 7
        box.translatesAutoresizingMaskIntoConstraints = false
        for sec in sections {
            let lbl = NSTextField(labelWithString: sec.title)
            lbl.font = NSFont.systemFont(ofSize: 11, weight: .bold)
            lbl.textColor = .secondaryLabelColor
            box.addArrangedSubview(lbl)
            box.addArrangedSubview(makeGrid(items: sec.items))
        }
        return box
    }

    private func makeGrid(items: [CmdItem]) -> NSStackView {
        let grid = NSStackView()
        grid.orientation = .vertical
        grid.alignment = .leading
        grid.spacing = 5
        grid.translatesAutoresizingMaskIntoConstraints = false

        var idx = 0
        while idx < items.count {
            let row = NSStackView()
            row.orientation = .horizontal
            row.spacing = 6
            row.translatesAutoresizingMaskIntoConstraints = false
            for col in 0..<2 {
                if idx + col < items.count {
                    let btn = CommandButton(item: items[idx + col], target: self, action: #selector(onCmdClick(_:)))
                    btn.widthAnchor.constraint(equalToConstant: 109).isActive = true
                    btn.heightAnchor.constraint(equalToConstant: 27).isActive = true
                    row.addArrangedSubview(btn)
                }
            }
            grid.addArrangedSubview(row)
            idx += 2
        }
        return grid
    }

    @objc private func onCmdClick(_ sender: CommandButton) {
        if !CommandDispatcher.checkAccessibility(prompt: false) {
            refreshAuthUI(initial: false)
        }
        CommandDispatcher.send(command: sender.cadCommand) { [weak self] msg in
            DispatchQueue.main.async {
                self?.statusLabel.stringValue = msg
            }
        }
    }

    @objc private func onTabChange() {
        let showMore = (tabControl.selectedSegment == 1)
        if isFolded {
            isFolded = false
            bodyWrapper.isHidden = false
            foldBtn.title = "收起 ▴"
        }
        primaryTabView.isHidden = showMore
        moreTabView.isHidden = !showMore
        resizeToFit(keepTop: true)
    }

    @objc private func toggleFold() {
        isFolded.toggle()
        bodyWrapper.isHidden = isFolded
        foldBtn.title = isFolded ? "展开 ▾" : "收起 ▴"
        resizeToFit(keepTop: true)
    }

    private func resizeToFit(keepTop: Bool) {
        rootStack.layoutSubtreeIfNeeded()
        let contentH = max(56, rootStack.fittingSize.height)
        var frame = panel.frame
        let newFrame = panel.frameRect(forContentRect: NSRect(x: 0, y: 0, width: 244, height: contentH))
        if keepTop {
            let oldTop = frame.origin.y + frame.size.height
            frame.origin.y = oldTop - newFrame.size.height
        }
        frame.size = newFrame.size
        panel.setFrame(frame, display: true, animate: true)
        clampToVisibleScreen()
    }

    private func clampToVisibleScreen() {
        guard let scr = (panel.screen ?? NSScreen.main)?.visibleFrame else { return }
        var f = panel.frame
        let pad: CGFloat = 8
        if f.origin.y < scr.minY + pad { f.origin.y = scr.minY + pad }
        if f.maxY > scr.maxY - pad { f.origin.y = scr.maxY - pad - f.height }
        if f.origin.x < scr.minX + pad { f.origin.x = scr.minX + pad }
        if f.maxX > scr.maxX - pad { f.origin.x = scr.maxX - pad - f.width }
        if f.origin != panel.frame.origin {
            panel.setFrameOrigin(f.origin)
        }
    }

    private func restorePosition() {
        if let saved = UserDefaults.standard.string(forKey: posKey) {
            let pt = NSPointFromString(saved)
            if let scr = NSScreen.main?.visibleFrame, scr.contains(NSPoint(x: pt.x + 20, y: pt.y + 20)) {
                panel.setFrameOrigin(pt)
                return
            }
        }
        if let scr = NSScreen.main?.visibleFrame {
            let x = scr.maxX - panel.frame.width - 20
            let y = scr.maxY - panel.frame.height - 50
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    func windowDidMove(_ notification: Notification) {
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: posKey)
    }

    func windowWillClose(_ notification: Notification) {
        authTimer?.invalidate()
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = ToolbarAppDelegate()
app.delegate = delegate
app.run()
