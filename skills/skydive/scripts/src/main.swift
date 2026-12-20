import AppKit
import ApplicationServices

let help = """
Usage
  skydive goal [--timeout SECONDS] [--approved] [--preview] < brief.json
      Optional evidence: --app BUNDLE_ID [--host DOMAIN] (--on-problem PATH.png | --evidence PATH.png)
  skydive doctor
  skydive demo [--evidence PATH.png] [--reply] [--timeout SECONDS]
  skydive run --app BUNDLE_ID --window TITLE_FRAGMENT [--evidence PATH.png] [--reply] [--timeout SECONDS] < task.txt

Goal lets Skydive open apps and navigate. Provide JSON strings goal, destination and success.
Optional strings: context and limits. Use approvedAction with --approved only for an explicitly reviewed action.
--preview prints the composed instruction without launching anything. Goal asks for a local report.
Legacy run reads a plain-text task for one already-selected window.
Live commands use the visible Mac and Skydive allowance. Stay present. Stop in Skydive to interrupt.
The timeout is 5–120 seconds (default 90 for goal, 45 otherwise), plus launch and cleanup. The helper quits its own session.
A regular run needs independent verification. --reply returns untrusted visible panel text when available.
"""

func emit(_ value: [String: Any], _ status: Int32) -> Never {
    if let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys,.withoutEscapingSlashes]) {
        FileHandle.standardOutput.write(data + Data([10]))
    }
    exit(status)
}

func execute(_ request: Request) throws -> ([String:Any], Bool) {
    var text = ""
    if request.command == .run || request.command == .goal {
        guard isatty(STDIN_FILENO) == 0 else { throw Problem("Pipe the task to standard input.") }
        let input = FileHandle.standardInput.readData(ofLength: 12001)
        if request.command == .goal {
            text = try Goal(data: input, approved: request.approved).prompt
            if request.preview { return (["result":"preview","sent":false,"prompt":text],true) }
        } else { text = try taskText(input) }
    }
    let lock = try SessionLock()
    defer { withExtendedLifetime(lock) {} }
    guard officialApp(skyURL) else { throw Problem("Set up the official Skydive app in ChatGPT on this Mac.") }
    guard AXIsProcessTrusted() else { throw Problem("The calling app needs macOS Accessibility permission.") }
    guard skyApps().isEmpty else { throw Problem("Skydive is already running. Finish and quit your existing session first.") }
    if request.command == .goal {
        let session = Session(request, target:nil, prompt:text)
        let ok = session.drive()
        return (session.report,ok)
    }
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
