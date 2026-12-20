import AppKit

final class SessionLock {
    private let fd: Int32
    init() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("codex-skydive-\(getuid()).lock")
        fd = open(path.path, O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0, flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            throw Problem("Another handoff may be active. Could not obtain the local lock.")
        }
    }
    deinit { close(fd) }
}

func quitOwned(_ app: NSRunningApplication) -> Bool {
    guard sameInstall(app) else { return false }
    if !app.isTerminated {
        let panel = Panel(axRoot(app))
        if panel.working || panel.voice { _ = panel.press("Stop Skydive") }
        _ = app.terminate()
    }
    let end = now + 4
    while !app.isTerminated && now < end { pump(0.06) }
    pump(0.3)
    return app.isTerminated && skyApps().isEmpty && kill(app.processIdentifier, 0) == -1 && errno == ESRCH
}

// A short-lived second copy watches only our newly opened instance. If the driver
// dies or stalls it requests a regular Quit. Never force-quit a replacement.
func watchParent(_ args: [String]) -> Never {
    guard args.count == 4, let parent = pid_t(args[1]), parent == getppid(),
          let pid = pid_t(args[2]), let duration = Int(args[3]), (10...165).contains(duration),
          let app = NSRunningApplication(processIdentifier: pid), sameInstall(app), officialApp(skyURL) else { exit(2) }
    _ = setsid()
    signal(SIGINT, SIG_IGN)
    signal(SIGTERM, SIG_IGN)
    let end = now + Double(duration)
    while !app.isTerminated && getppid() == parent && now < end { pump(0.15) }
    if !app.isTerminated { _ = quitOwned(app) }
    exit(0)
}

func startGuard(_ app: NSRunningApplication, seconds: Int) throws -> Process {
    let child = Process()
    child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    child.arguments = ["_guard", String(getpid()), String(app.processIdentifier), String(seconds + 22)]
    child.standardInput = FileHandle.nullDevice
    child.standardOutput = FileHandle.nullDevice
    child.standardError = FileHandle.nullDevice
    do { try child.run() } catch { throw Problem("Could not start the shutdown guard.") }
    return child
}
