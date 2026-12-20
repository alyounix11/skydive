import AppKit
import ScreenCaptureKit
import WebKit

// Local web fixture. The two expected answers live in Swift, outside the page.
final class Practice {
    let window: NSWindow
    let web: WKWebView
    let project = ["Red Pine", "Blue Lake", "Silver Oak", "White Birch", "Green Hill"].randomElement()!
    let code = String(Int.random(in: 10000...99999))
    let name = "Skydive practice form"
    var task: String {
        "Fill exactly two fields on the local form. Project name = \(project). Reference number = \(code). Leave both values visible."
    }
    init() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.finishLaunching()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        web = WKWebView(frame: .zero, configuration: config)
        window = NSWindow(contentRect: NSMakeRect(0,0,760,522), styleMask: [.titled,.closable],
                          backing: .buffered, defer: false)
        window.title = name
        window.isReleasedWhenClosed = false
        window.contentView = web
        window.center()
        window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps: true)
        web.loadHTMLString(Self.form, baseURL: nil)
        let deadline = now + 6
        repeat { pump(0.06) } while web.isLoading && now < deadline
        guard window.isVisible, !web.isLoading else { throw Problem("Could not display the local test form.") }
    }

    func matches() -> Bool {
        var finished = false
        var correct = false
        web.evaluateJavaScript("Array.from(document.querySelectorAll('input'), x => x.value)") { value, _ in
            correct = (value as? [String]) == [self.project, self.code]
            finished = true
        }
        let deadline = now + 2
        while !finished && now < deadline { pump(0.025) }
        if correct {
            web.evaluateJavaScript("document.getElementById('status').textContent = 'Both values verified';document.body.classList.add('verified')")
            pump(0.22)
        }
        return correct
    }

    static let form = """
    <!doctype html><html lang="en"><meta charset="utf-8">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none';style-src 'unsafe-inline';form-action 'none';base-uri 'none'">
    <title>Skydive practice form</title>
    <style>
    * {box-sizing:border-box}
    body {margin:0;font:16px -apple-system,sans-serif;color:#122942;background:#f5f7fa}
    main {margin:0 auto;width:530px;padding:44px 0}
    header {display:flex;align-items:center;gap:9px;font-weight:600;color:#315e8e}
    header span {background:#255486;color:white;border-radius:50%;width:23px;height:23px;text-align:center;line-height:23px}
    h1 {font-size:32px;letter-spacing:-1px;margin:18px 0 8px}
    p {margin:0 0 24px;color:#526682}
    label {font-weight:600;display:block;margin:0 0 18px}
    input {background:#fff;display:block;width:100%;border:1px solid #aab9c9;border-radius:8px;padding:12px 14px;
           font:19px -apple-system,sans-serif;margin:7px 0 0;color:#152843;outline-color:#2162ac}
    footer {display:flex;align-items:center;border-top:1px solid #d6dfea;padding-top:19px;margin-top:27px;font-weight:500}
    #status::before {content:' ';display:inline-block;width:10px;height:10px;border-radius:99px;background:#87a0be;margin-right:9px}
    .verified #status {color:#07644d} .verified #status::before {background:#07845b}
    </style>
    <main><header><span>↓</span> Skydive for Codex</header>
    <h1>Practice form</h1><p>This local page has two fields and no submit button.</p>
    <label>Project name<input autocomplete="off" spellcheck="false"></label>
    <label>Reference number<input autocomplete="off" inputmode="numeric"></label>
    <footer><span id="status">Waiting for verification</span></footer></main></html>
    """
}

struct Target {
    let app: NSRunningApplication
    let window: AXUIElement?
    let match: String
    let demo: Practice?
    private var expectedHost: String?
    private var isFinalCapture = false
    var label: String { demo != nil ? "the visible local Skydive practice form" : "\(app.localizedName ?? "the selected app"), window containing ‘\(match)’" }

    init(demo: Practice) {
        self.demo = demo
        self.app = .current
        self.window = nil
        self.match = demo.name
    }

    init(bundle: String, title: String) throws {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundle)
        guard apps.count == 1, let app = apps.first, app.activationPolicy == .regular else {
            throw Problem("Open exactly one instance of the target app first.")
        }
        let list = attr(axRoot(app), "AXWindows") as? [AXUIElement] ?? []
        let found = list.filter { axString($0, "AXTitle").localizedCaseInsensitiveContains(title) }
        guard found.count == 1, let window = found.first, attr(window, "AXMinimized") as? Bool != true else {
            throw Problem("The target must have one unminimized window matching --window. Select the right tab first.")
        }
        self.app = app
        self.window = window
        self.match = title
        self.demo = nil
        _ = app.activate(options: [])
        _ = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        let limit = now + 2
        repeat { pump(0.05) } while (!app.isActive || !isCurrent) && now < limit
        guard app.isActive, isCurrent else { throw Problem("Could not focus the requested target.") }
    }

    // Goal mode only looks at the destination after the handoff, if evidence was requested.
    // It never opens, raises or selects a tab for the worker.
    init(finalWindowOf bundle: String, host: String?) throws {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundle)
        guard apps.count == 1, let app = apps.first, app.activationPolicy == .regular,
              !app.isHidden, let front = attr(axRoot(app), "AXFocusedWindow"),
              CFGetTypeID(front) == AXUIElementGetTypeID() else {
            throw Problem("No unambiguous final window for the specified app.")
        }
        let win = front as! AXUIElement
        self.app = app
        self.window = win
        self.match = axString(win, "AXTitle")
        self.expectedHost = host
        self.isFinalCapture = true
        self.demo = nil
        guard !match.isEmpty, isCurrent else { throw Problem("Final window or host did not match. Skipped capture.") }
    }

    var isCurrent: Bool {
        if let demo { return demo.window.isVisible && !demo.window.isMiniaturized }
        guard let window, !app.isTerminated, !app.isHidden,
              axString(window,"AXTitle").localizedCaseInsensitiveContains(match),
              attr(window, "AXMinimized") as? Bool != true else { return false }
        if isFinalCapture {
            guard axString(window, "AXTitle") == match,
                  matchesDestination(axString(window, "AXDocument"), host:expectedHost, bundle:app.bundleIdentifier ?? "") else { return false }
        }
        return sameElement(attr(axRoot(app),"AXFocusedWindow"),window)
    }

    // Pin to the chosen process and window, including when another window has the same name.
    func capture(_ path: String) throws {
        // Standalone fixed-window runs can reach ScreenCaptureKit before AppKit initializes.
        if NSApp == nil {
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            app.finishLaunching()
        }
        guard isCurrent, CGPreflightScreenCaptureAccess() else { throw Problem("No target capture. Check the window and Screen Recording permission.") }
        var options: [SCWindow]?
        let pid = app.processIdentifier
        let title = window.map { axString($0, "AXTitle") } ?? match
        let exactID = demo.map { CGWindowID($0.window.windowNumber) }
        let expectedRegion = window.flatMap(windowBounds)

        SCShareableContent.getExcludingDesktopWindows(true, onScreenWindowsOnly: true) { content, _ in
            let found = (content?.windows ?? []).filter {
                $0.owningApplication?.processID == pid &&
                    (exactID != nil ? $0.windowID == exactID : (!$0.frame.isEmpty && windowMatches(name:$0.title, frame:$0.frame, title:title, expected:expectedRegion)))
            }
            DispatchQueue.main.async { options = found }
        }
        let deadline = now + 5
        while options == nil && now < deadline { pump(0.025) }
        guard let options, options.count == 1, let source = options.first, isCurrent else {
            throw Problem("Could not isolate one target window for capture.")
        }
        let filter = SCContentFilter(desktopIndependentWindow: source)
        let config = SCStreamConfiguration()
        let scale = min(2, 1800.0 / max(1, source.frame.width, source.frame.height))
        config.width = max(1, Int(source.frame.width * scale))
        config.height = max(1, Int(source.frame.height * scale))
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        var image: CGImage?
        var finished = false
        SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) { cg, _ in
            DispatchQueue.main.async { image = cg; finished = true }
        }
        while !finished && now < deadline { pump(0.025) }
        guard let image, isCurrent, let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw Problem("Could not capture the target after the task.")
        }
        do {
            try png.write(to: URL(fileURLWithPath: path), options: .withoutOverwriting)
        } catch { throw Problem("Could not write the PNG. Use an existing directory and a fresh filename.") }
    }
}

private func windowBounds(_ win: AXUIElement) -> CGRect? {
    guard let pos = attr(win,"AXPosition"), let size = attr(win,"AXSize"),
          CFGetTypeID(pos) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
    var origin = CGPoint.zero
    var dimensions = CGSize.zero
    guard AXValueGetValue(pos as! AXValue, .cgPoint, &origin),
          AXValueGetValue(size as! AXValue, .cgSize, &dimensions) else { return nil }
    return CGRect(origin:origin,size:dimensions)
}

// Chrome can append group and profile names to the Accessibility title only.
private func windowMatches(name: String?, frame: CGRect, title: String, expected: CGRect?) -> Bool {
    guard let name, !name.isEmpty else { return false }
    if name == title { return true }
    guard title.hasPrefix(name + " - "), let expected else { return false }
    return abs(frame.minX - expected.minX) < 2 && abs(frame.minY - expected.minY) < 2 &&
           abs(frame.width - expected.width) < 2 && abs(frame.height - expected.height) < 2
}
