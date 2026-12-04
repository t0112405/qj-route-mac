import Cocoa
import Carbon
import ApplicationServices

// ============================================================================
// QJToolbar.app (v1.2.2) — AutoCAD for Mac 常驻悬浮置顶命令面板 (Native Swift NSPanel)
// 优化特性:
//   - 顶部「常用 | 更多」双页签切换，窗口高度恒定紧凑，绝不向下冲出屏幕/掉入 Dock
//   - 窗口尺寸与位置四边自动钳位在 NSScreen.visibleFrame 可见区域内
//   - 修复按钮悬停叠加黑点 Bug (使用只读 rawTitle 渲染，高对比度浅/深色自适应)
//   - 主界面集成「显隐电缆(QJHR)」「打断桥架(QJSPLIT)」「查标高尺寸(QJINFO)」
//   - 临时切换英文输入源投递 ESC+ESC+命令+回车，彻底防中文输入法拦截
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
    static func checkAccessibility(prompt: Bool) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let opts = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(opts)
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
        guard checkAccessibility(prompt: true) else {
            statusHandler("请先在「系统设置→隐私与安全性→辅助功能」勾选 QJToolbar")
            return
        }
        guard let cad = findAutoCAD() else {
            statusHandler("未检测到运行中的 AutoCAD for Mac")
            return
        }

        cad.activate(options: [.activateAllWindows])
        statusHandler("已发送: \(command)")

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
            let prevSource = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue()
            let asciiSource = TISCopyCurrentASCIICapableKeyboardInputSource()?.takeRetainedValue()
            if let asc = asciiSource {
                TISSelectInputSource(asc)
            }

            let src = CGEventSource(stateID: .hidSystemState)

            // 两次 ESC (等价 ^C^C)
            postKey(src: src, keyCode: 53)
            usleep(22_000)
            postKey(src: src, keyCode: 53)
            usleep(35_000)

            // 逐字符发送纯 ASCII 命令名
            for scalar in command.unicodeScalars {
                var u16 = UniChar(scalar.value)
                if let down = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true),
                   let up = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false) {
                    down.keyboardSetUnicodeString(stringLength: 1, unicodeString: &u16)
                    up.keyboardSetUnicodeString(stringLength: 1, unicodeString: &u16)
                    down.post(tap: .cghidEventTap)
                    up.post(tap: .cghidEventTap)
                }
                usleep(4_000)
            }

            // 回车立即执行
            usleep(20_000)
            postKey(src: src, keyCode: 36)

            // 恢复原输入法
            if let prev = prevSource {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    TISSelectInputSource(prev)
                }
            }
        }
    }

    private static func postKey(src: CGEventSource?, keyCode: CGKeyCode) {
        if let down = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: true),
           let up = CGEvent(keyboardEventSource: src, virtualKey: keyCode, keyDown: false) {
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
    private var tabControl: NSSegmentedControl!
    private var primaryTabView: NSStackView!
    private var moreTabView: NSStackView!
    private var bodyWrapper: NSStackView!
    private var foldBtn: NSButton!
    private var statusLabel: NSTextField!
    private var isFolded = false

    private let posKey = "QJToolbarFrameOrigin"

    private let primarySections: [CmdSection] = [
        CmdSection(title: "① 路由绘制", items: [
            CmdItem(title: "画桥架",   cmd: "QJTRAY",    tip: "连续绘制双线桥架(含100x100，按S换规格)", accent: .systemBlue),
            CmdItem(title: "电缆沟",   cmd: "QJTRENCH",  tip: "连续绘制双线电缆沟(含400x600/600x600)", accent: .systemBlue),
            CmdItem(title: "电缆井",   cmd: "QJWELL",    tip: "布置可改尺寸电缆井(外壁自动连通)", accent: .systemBlue),
            CmdItem(title: "直画埋管", cmd: "QJPIPE",    tip: "直接连续绘制圆角埋管(按S换管径)", accent: .systemTeal),
            CmdItem(title: "极速埋管", cmd: "QJPIPEQ",   tip: "免弹窗沿用上次管径立即开画", accent: .systemTeal),
            CmdItem(title: "桥架转管", cmd: "QJT2P",     tip: "从桥架/电缆沟引出转埋管至设备", accent: .systemTeal),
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
            CmdItem(title: "改规格标高", cmd: "QJEDIT",    tip: "修改桥架/沟/井/埋管规格标高(防误选电缆)", accent: .systemOrange),
            CmdItem(title: "打断桥架",   cmd: "QJSPLIT",   tip: "在交叉点或指定点打断桥架/沟为独立两段", accent: .systemOrange),
            CmdItem(title: "填充热力图", cmd: "QJHEAT",    tip: "桥架与埋管填充率绿/黄/红热力图可视化", accent: .systemRed),
            CmdItem(title: "一键扩容",   cmd: "QJUPGRADE", tip: "自动扩容超载桥架与埋管并同步刷新标注", accent: .systemRed),
            CmdItem(title: "全图体检",   cmd: "QJCHECK",   tip: "全图拓扑断连/系统隔离/超载/弯头限值自检", accent: .systemRed),
        ]),
        CmdSection(title: "④ 出表与协同", items: [
            CmdItem(title: "CAD统计表",  cmd: "QJTABLE",   tip: "生成明细/汇总/路由BOM全中文CAD表格", accent: .systemPurple),
            CmdItem(title: "伴生工作台", cmd: "QJPANEL",   tip: "导出快照并打开macOS伴生工作台与5-Sheet Excel", accent: .systemIndigo),
            CmdItem(title: "一键同步",   cmd: "QJSYNC",    tip: "零弹窗直接将伴生工作台方案写回DWG", accent: .systemIndigo),
            CmdItem(title: "显隐电缆",   cmd: "QJHR",      tip: "一键切换显示/隐藏 QJ_CABLE 电缆层", accent: .systemTeal),
            CmdItem(title: "刷新标注",   cmd: "QJLAB",     tip: "重建全图分段独立标注(含编号+规格+标高)", accent: .systemPurple),
            CmdItem(title: "清理红圈",   cmd: "QJCLEAN",   tip: "清除检查红圈、热力图或辅助标记", accent: .systemGray),
        ]),
    ]

    private let moreSections: [CmdSection] = [
        CmdSection(title: "单线一键转换", items: [
            CmdItem(title: "线转桥架",   cmd: "QJ2TRAY",   tip: "选中普通直线/多段线批量转双线桥架", accent: .systemBlue),
            CmdItem(title: "线转沟道",   cmd: "QJ2TRENCH", tip: "选中普通直线/多段线批量转双线电缆沟", accent: .systemBlue),
            CmdItem(title: "线转埋管",   cmd: "QJ2PIPE",   tip: "选中普通直线/多段线批量转智能埋管", accent: .systemTeal),
            CmdItem(title: "引出转实管", cmd: "QJMATDROP", tip: "将自动生成的虚拟引出段一键转为真实埋管", accent: .systemTeal),
        ]),
        CmdSection(title: "电缆巡检与改道", items: [
            CmdItem(title: "电缆巡检",   cmd: "QJTRACE",   tip: "高亮巡检电缆完整2.5D路径与分段明细", accent: .systemOrange),
            CmdItem(title: "手动改道",   cmd: "QJREROUTE", tip: "指定必经段或禁行段重新敷设并锁定", accent: .systemOrange),
            CmdItem(title: "重建双线",   cmd: "QJREDRAW",  tip: "拉伸移动中心线后一键重建双线与配件", accent: .systemBlue),
            CmdItem(title: "拓扑诊断",   cmd: "QJDIAG",    tip: "命令行输出桥架/井/管/设备挂接明细", accent: .systemGray),
        ]),
        CmdSection(title: "系统与数据导出", items: [
            CmdItem(title: "全局设置",   cmd: "QJSET",     tip: "设置比例/字高/吸附容差/上桥阈值/波形系数", accent: .systemGray),
            CmdItem(title: "图层初始化", cmd: "QJINIT",    tip: "初始化全部 QJ_* 标准图层与线型", accent: .systemGray),
            CmdItem(title: "命令统计",   cmd: "QJSTAT",    tip: "命令行即时汇总全图工程量", accent: .systemPurple),
            CmdItem(title: "导出快照",   cmd: "QJEXPORT",  tip: "导出 v1.2 JSON 拓扑快照与 CSV 清单", accent: .systemIndigo),
        ]),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        let myBid = Bundle.main.bundleIdentifier ?? "com.qjroutemac.toolbar"
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: myBid)
        if running.count > 1 {
            for app in running where app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
                app.activate(options: [])
            }
            NSApp.terminate(nil)
            return
        }

        buildPanel()
        if !CommandDispatcher.checkAccessibility(prompt: false) {
            statusLabel.stringValue = "提示: 首次点击需授权「辅助功能」"
        }
    }

    private func buildPanel() {
        let style: NSWindow.StyleMask = [.titled, .closable, .utilityWindow, .nonactivatingPanel]
        panel = NSPanel(contentRect: NSRect(x: 40, y: 200, width: 244, height: 500),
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
        statusLabel = NSTextField(labelWithString: "就绪 · v1.2.2-Mac (点×关闭)")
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
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = ToolbarAppDelegate()
app.delegate = delegate
app.run()
