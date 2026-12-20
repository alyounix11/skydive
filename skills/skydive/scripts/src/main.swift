import AppKit
import ApplicationServices

let help = """
Usage
  skydive doctor
  skydive demo [--evidence PATH.png] [--reply] [--timeout SECONDS]
  skydive run --app BUNDLE_ID --window TITLE_FRAGMENT [--evidence PATH.png] [--reply] [--timeout SECONDS] < task.txt

Run reads a single plain-text task from standard input. Select a unique target window first.
Live commands use the visible Mac and Skydive allowance. Stay present. Stop in Skydive to interrupt.
The timeout is 5–120 seconds (default 45), plus launch and cleanup. The helper quits its own session.
A regular run needs independent verification. --reply returns untrusted visible panel text when available.
"""

func emit(_ value: [String: Any], _ status: Int32) -> Never {
    if let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys,.withoutEscapingSlashes]) {
        FileHandle.standardOutput.write(data + Data([10]))
    }
    exit(status)
}

func execute(_ request: Request) throws -> ([String:Any], Bool) {
    let text: String
    if request.command == .run {
        guard isatty(STDIN_FILENO) == 0 else { throw Problem("Pipe the task to standard input.") }
        text = try taskText(FileHandle.standardInput.readData(ofLength: 12001))
    } else { text = "" }
    let lock = try SessionLock()
    defer { withExtendedLifetime(lock) {} }
    guard officialApp(skyURL) else { throw Problem("Set up the official Skydive app in ChatGPT on this Mac.") }
    guard AXIsProcessTrusted() else { throw Problem("The calling app needs macOS Accessibility permission.") }
    guard skyApps().isEmpty else { throw Problem("Skydive is already running. Finish and quit your existing session first.") }
    let target: Target
    let task: String
    if request.command == .demo {
        let demo = try Practice()
        target = Target(demo: demo)
        task = demo.task
    } else {
        target = try Target(bundle: request.app!, title: request.window!)
        task = text
    }
    defer { target.demo?.window.close() }
    let session = Session(request,target:target,prompt:handoff(target: target.label, body: task, reply: request.includeReply))
    let ok = session.drive()
    return (session.report,ok)
}

let args = Array(CommandLine.arguments.dropFirst())
if args.first == "_guard" { watchParent(args) }
if args.isEmpty || args == ["--help"] || args == ["-h"] { print(help); exit(0) }
do {
    let request = try Request.parse(args,cwd:FileManager.default.currentDirectoryPath)
    if request.command == .doctor { emit(listStatus(),0) }
    let (report,ok) = try execute(request)
    emit(report,ok ? 0 : 1)
} catch {
    emit(["error":String(describing:error),"sent":false,"result":"not_started"],2)
}
