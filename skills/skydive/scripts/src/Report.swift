import AppKit

private final class ReplyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

// The visible local field is the whole return path. No clipboard, files or network.
final class ReportBox: NSObject {
    private let panel: ReplyPanel
    private let field = NSTextField()
    private(set) var submitted: Outcome?
    var pending: Outcome? { submitted ?? Outcome(field.stringValue) }

    override init() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let area = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 960, height: 640)
        let frame = NSRect(x:area.maxX - 418, y:area.minY + 16, width:402, height:92)
        panel = ReplyPanel(contentRect: frame, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        super.init()
        panel.title = "Report to Codex"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none
        let view = NSView(frame:NSRect(origin:.zero, size:frame.size))
        view.wantsLayer = true
        view.layer?.cornerRadius = 14
        view.layer?.backgroundColor = NSColor(srgbRed:0.09,green:0.16,blue:0.24,alpha:1).cgColor
        let title = NSTextField(labelWithString:"Report to Codex")
        title.font = .boldSystemFont(ofSize:16)
        title.textColor = .white
        title.frame = NSRect(x:14,y:57,width:200,height:22)
        let hint = NSTextField(labelWithString:"Local only  ·  Return ↩")
        hint.textColor = NSColor(white:0.9,alpha:1)
        hint.alignment = .right
        hint.frame = NSRect(x:215,y:58,width:172,height:18)
        field.frame = NSRect(x:13,y:13,width:376,height:34)
        field.font = .systemFont(ofSize:15)
        field.bezelStyle = .roundedBezel
        field.usesSingleLineMode = true
        field.placeholderString = "DONE result   /   BLOCKED reason   /   PARTIAL"
        field.setAccessibilityLabel("Report to Codex")
        field.cell?.sendsActionOnEndEditing = false
        field.target = self
        field.action = #selector(finish)
        field.isAutomaticTextCompletionEnabled = false
        view.addSubview(title)
        view.addSubview(hint)
        view.addSubview(field)
        panel.contentView = view
    }

    func show() { panel.orderFrontRegardless() }
    func close() { panel.orderOut(nil) }
    @objc private func finish() {
        if let answer = Outcome(field.stringValue), submitted == nil {
            submitted = answer
            panel.orderOut(nil)
        }
    }
}
