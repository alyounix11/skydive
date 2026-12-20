import AppKit
import ApplicationServices

final class Session {
    let request: Request
    let target: Target?
    let box: ReportBox?
    var reply: Outcome?
    let prompt: String
    var report: [String:Any] = ["sent":false, "observedWorking":false, "result":"not_started", "verified":false]
    var owned: NSRunningApplication?
    var watcher: Process?
    var sent = false
    var cancelled = false
    var signalHandlers = [DispatchSourceSignal]()

    init(_ request: Request, target: Target?, prompt: String) {
        self.request = request
        self.target = target
        self.box = request.command == .goal ? ReportBox() : nil
        self.prompt = prompt
        for number in [SIGINT,SIGTERM,SIGHUP] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { [weak self] in self?.cancelled = true }
            source.resume()
            signalHandlers.append(source)
        }
    }

    func drive() -> Bool {
        let start = now
        var completed = false
        do {
            let app = try launch()
            let baseline = try send(app)
            box?.show()
            try observe(app, baseline: baseline)
            if box != nil {
                completed = reply?.status == .done
                report["result"] = reply.map { "reported_" + $0.status.rawValue } ?? "no_report"
            } else {
                completed = true
                report["result"] = "review_required"
            }
        } catch {
            report["result"] = sent ? "uncertain" : "not_started"
            report["error"] = String(describing:error)
        }

        box?.close()
        if let reply {
            report["workerReport"] = ["status": reply.status.rawValue, "summary": reply.summary, "source": "local_box"]
        }
        if let app = owned {
            let closed = quitOwned(app)
            report["quitVerified"] = closed
            if !closed {
                report["result"] = "shutdown_unconfirmed"
                report["shutdownWarning"] = "Exit was not confirmed. Check Skydive now and use Dock > Quit if needed."
                completed = false
            }
        }
        if sent {
            if let demo = target?.demo {
                let correct = demo.matches()
                report["fieldsMatch"] = correct
                report["expected"] = [demo.project, demo.code]
                if correct && completed {
                    report["result"] = "verified_demo"
                    report["verified"] = true
                } else {
                    completed = false
                    if report["shutdownWarning"] == nil { report["result"] = "uncertain" }
                }
            }
            if let path = request.evidence, request.wantsImage(completed:completed, response:reply) {
                do {
                    if let target {
                        try target.capture(path)
                    } else if let bundle = request.app {
                        let endWindow = try Target(finalWindowOf:bundle, host:request.host)
                        try endWindow.capture(path)
                    } else { throw Problem("Missing evidence app.") }
                    report["evidence"] = path
                } catch { report["evidenceWarning"] = String(describing:error) }
            }
        }
        report["elapsedMs"] = Int(((now - start) * 1000).rounded())
        return completed
    }

    func launch() throws -> NSRunningApplication {
        guard skyApps().isEmpty else { throw Problem("Skydive is already open. Finish and quit that session first.") }
        guard target?.isCurrent != false else { throw Problem("The requested window is no longer selected.") }
        var response: NSRunningApplication?
        var failed = false
        let start = now
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: skyURL, configuration: config) { app, _ in
            response = app
            failed = app == nil
        }
        while response == nil && !failed && now - start < 12 { pump(0.04) }
        guard let app = response, sameInstall(app) else {
            if let app = skyApps().first, sameInstall(app), let opened = app.launchDate,
               Date().timeIntervalSince(opened) <= now - start + 0.1 { owned = app }
            throw Problem("Could not open the installed Skydive app. Check the desktop.")
        }
        guard let launch = app.launchDate, Date().timeIntervalSince(launch) < now - start + 1.0 else {
            throw Problem("Could not establish that this run opened Skydive. Check the desktop.")
        }
        owned = app
        watcher = try startGuard(app, seconds: request.timeout)
        return app
    }

    func check(_ app: NSRunningApplication) throws {
        if cancelled { throw Problem("Handoff cancelled.") }
        if app.isTerminated || skyApps().count != 1 { throw Problem("Skydive closed or changed.") }
        if watcher?.isRunning != true { throw Problem("The shutdown guard stopped.") }
        if target?.isCurrent == false { throw Problem("The target window changed. Inspect it before retrying.") }
    }

    func send(_ app: NSRunningApplication) throws -> Set<String> {
        let root = axRoot(app)
        let deadline = now + 10
        var muted = false
        var readyFrom: Double?
        var triedFocus = false
        while now < deadline {
            pump(0.075)
            try check(app)
            let panel = Panel(root)
            if panel.working || panel.interrupted { throw Problem("Skydive is busy or waiting for user input.") }
            if panel.voice {
                if !muted && panel.press("Mute microphone") {
                    muted = true
                    report["mutedOnOpen"] = true
                }
                readyFrom = nil
                continue
            }
            guard panel.ready, let input = panel.editor else { readyFrom = nil; continue }
            guard (attr(input, "AXValue") as? String) == "" else { throw Problem("The composer is not empty. Left its contents unchanged.") }
            if readyFrom == nil { readyFrom = now }
            guard now - (readyFrom ?? now) > 0.35 else { continue }
            if !app.isActive || !sameElement(attr(root,"AXFocusedUIElement"),input) {
                if !triedFocus {
                    _ = app.activate(options: [])
                    _ = AXUIElementSetAttributeValue(input,kAXFocusedAttribute as CFString,kCFBooleanTrue)
                    triedFocus = true
                }
                continue
            }
            guard AXUIElementSetAttributeValue(input,kAXValueAttribute as CFString,prompt as CFString) == .success else {
                throw Problem("Skydive did not accept a typed draft.")
            }
            pump(0.15)
            try check(app)
            let final = Panel(root)
            guard final.ready, !final.working, let editor = final.editor, CFEqual(editor,input), app.isActive,
                  sameElement(attr(root,"AXFocusedUIElement"),input),
                  attr(input,"AXValue") as? String == prompt else {
                throw Problem("Could not verify the exact text and focus. No Return sent.")
            }
            guard let down = CGEvent(keyboardEventSource:nil, virtualKey:36, keyDown:true),
                  let up = CGEvent(keyboardEventSource:nil, virtualKey:36, keyDown:false) else {
                throw Problem("Could not prepare the targeted Return key.")
            }
            // Never send global input. A single PID receives this single Return.
            down.flags = []; up.flags = []
            down.postToPid(app.processIdentifier)
            up.postToPid(app.processIdentifier)
            sent = true
            report["sent"] = true
            return Set(panel.labels + final.labels)
        }
        throw Problem("An empty, muted English Skydive composer did not become ready. Check setup and focus.")
    }

    func observe(_ app: NSRunningApplication, baseline: Set<String>) throws {
        let root = axRoot(app)
        let start = now
        var activity = Activity()
        var missingFrom: Double?
        var seen: [String] = []
        while true {
            pump(0.11)
            try check(app)
            let expired = now - start >= Double(request.timeout)
            if let box {
                switch GoalDecision(submitted: box.submitted, draft: box.pending, timedOut: expired) {
                case .waiting: break
                case .reported(let message):
                    reply = message
                    return
                case .expired(let draft):
                    report["timedOut"] = true
                    if let draft { report["unconfirmedDraft"] = ["status":draft.status.rawValue, "summary":draft.summary] }
                    return
                }
            } else if expired { throw Problem("Task timed out. Check the target for partial edits.") }
            let panel = Panel(root)
            if panel.voice || panel.interrupted { throw Problem("Stopped for a voice or approval prompt.") }
            if panel.editor == nil && !panel.working {
                if missingFrom == nil { missingFrom = now }
                if now - (missingFrom ?? now) > (box == nil ? 1.2 : 5) { throw Problem("The Skydive panel disappeared.") }
            } else { missingFrom = nil }
            if request.includeReply {
                seen = newMessages(seen + panel.labels, baseline: baseline, prompt: prompt)
                if !seen.isEmpty { report["untrustedPanelText"] = seen }
            }
            let done = activity.update(now: now, working: panel.working, ready: panel.ready)
            if activity.sawWork { report["observedWorking"] = true }
            if box != nil { continue }
            if done { return }
            if !activity.sawWork && now - start > 10 { throw Problem("No work signal observed. Inspect the target before retrying.") }
        }
    }
}
