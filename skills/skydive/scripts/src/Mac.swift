import AppKit
import ApplicationServices
import Security

let skyID = "com.openai.sky.dive"
let skyURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/skydive/Skydive.app")
let skyApps = { NSRunningApplication.runningApplications(withBundleIdentifier: skyID) }
var now: Double { ProcessInfo.processInfo.systemUptime }
func pump(_ seconds: TimeInterval) {
    let until = Date().addingTimeInterval(seconds)
    if let app = NSApp {
        while Date() < until, let event = app.nextEvent(matching: .any, until: until, inMode: .default, dequeue: true) {
            app.sendEvent(event)
        }
        app.updateWindows()
    } else {
        RunLoop.current.run(until: until)
    }
}

func officialApp(_ path: URL) -> Bool {
    var code: SecStaticCode?
    var requirement: SecRequirement?
    let rule = #"anchor apple generic and identifier "com.openai.sky.dive" and certificate leaf[subject.OU] = "2DC432GLL2""#
    return SecStaticCodeCreateWithPath(path as CFURL, [], &code) == errSecSuccess
        && SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess
        && SecStaticCodeCheckValidity(code!, [], requirement) == errSecSuccess
}

func sameInstall(_ app: NSRunningApplication) -> Bool {
    app.bundleIdentifier == skyID && app.bundleURL?.resolvingSymlinksInPath().path == skyURL.resolvingSymlinksInPath().path
}

func attr(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var item: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &item) == .success else { return nil }
    return item
}

func axString(_ element: AXUIElement, _ key: String) -> String {
    attr(element, key) as? String ?? ""
}
func axRoot(_ app: NSRunningApplication) -> AXUIElement {
    let root = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(root, 0.6)
    return root
}
func sameElement(_ other: CFTypeRef?, _ element: AXUIElement) -> Bool {
    guard let other else { return false }
    return CFEqual(other, element)
}

struct Panel {
    var inputs = [AXUIElement]()
    var buttons = [String: AXUIElement]()
    var labels = [String]()
    var working = false
    var voice = false
    var interrupted = false
    var editor: AXUIElement? { inputs.count == 1 ? inputs.first : nil }
    var ready: Bool {
        editor != nil && !voice && !interrupted &&
        (buttons["Speak to Skydive"] != nil || buttons["Unmute microphone"] != nil)
    }

    init(_ root: AXUIElement) {
        var stack = attr(root, "AXWindows") as? [AXUIElement] ?? []
        var count = 0
        while let el = stack.popLast(), count < 160 {
            count += 1
            let role = axString(el, "AXRole")
            let desc = axString(el, "AXDescription")
            let title = axString(el, "AXTitle")
            let value = role == "AXStaticText" ? axString(el, "AXValue") : ""
            let tags = [desc, title, value]
            if tags.contains("Working") { working = true }
            if tags.contains("Listening") || tags.contains("Mute microphone") || tags.contains("Starting voice") { voice = true }
            if role == "AXButton" {
                for key in [desc, title] where !key.isEmpty { buttons[key] = el }
                if tags.contains(where: { ["Continue","Allow","Confirm","Resume","Approve","Try again"].contains($0) }) {
                    interrupted = true
                }
            }
            if role == "AXTextArea" && desc == "Instructions" { inputs.append(el) }
            if role == "AXStaticText", let text = [value, desc, title].first(where: { !$0.isEmpty }) { labels.append(text) }
            stack.append(contentsOf: (attr(el, "AXChildren") as? [AXUIElement] ?? []).reversed())
        }
    }

    func press(_ label: String) -> Bool {
        guard let button = buttons[label], attr(button, "AXEnabled") as? Bool == true else { return false }
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
    }
}

func listStatus() -> [String: Any] {
    let ok = officialApp(skyURL)
    let apps = skyApps()
    let trusted = AXIsProcessTrusted()
    return ["installedAndSigned": ok, "skydiveVersion": Bundle(url: skyURL)?.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            "accessibility": trusted, "screenCapture": CGPreflightScreenCaptureAccess(), "running": !apps.isEmpty,
            "readyForLaunch": ok && trusted && apps.isEmpty]
}
