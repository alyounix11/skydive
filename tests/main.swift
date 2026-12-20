import Foundation

var passed = 0
func check(_ yes: Bool, _ name: String) {
    guard yes else { print("Failed: \(name)"); exit(1) }
    passed += 1
}
func rejects(_ body: () throws -> Any) -> Bool {
    do { _ = try body(); return false } catch { return true }
}

let cwd = FileManager.default.currentDirectoryPath
func parse(_ args: [String]) throws -> Request { try Request.parse(args, cwd: cwd) }
let valid = ["run","--app","com.google.Chrome","--window","Practice form"]
let form = try parse(valid + ["--timeout","26","--reply","--evidence","fresh.png"])
check(form.timeout == 26 && form.includeReply && form.window == "Practice form", "request")
check(form.evidence == cwd + "/fresh.png", "relative evidence path")
let demo = try parse(["demo"])
check(demo.app == nil && demo.timeout == 45 && !demo.includeReply, "demo defaults")
for bad in [[],["run"],["doctor","--reply"],["demo","--app","com.foo.App"],["run","--app","com.foo.App"],
            valid + ["--window","another"],valid + ["--timeout","0"],valid + ["--timeout","121"],
            valid + ["--timeout","infinity"],valid + ["--evidence","out.jpg"],valid + ["--evidence","existing.png"],
            valid + ["--evidence","no-parent/fresh.png"],valid + ["--evidence","existing.png/subfile.png"],
            ["run","--app","com.openai.sky.dive","--window","New"],["run","--app","foo","--window","Home"],
            ["run","--app","com.foo.App","--window"," "],["run","--app","com.foo.App","--window","a\nb"],
            ["demo","--unknown"],["run","--app","com.foo.App","--window","--reply"]] {
    check(rejects { try parse(bad) }, "invalid options \(bad)")
}
let brief = try taskText(Data("  Name: Zoë\nCity: 東京\n".utf8))
check(brief == "Name: Zoë City: 東京", "unicode and newlines")
for bad in [Data(), Data([0xff]), Data("  ".utf8),Data("a\0b".utf8),Data(repeating: 97,count: 4001), Data(repeating: 97,count: 12001)] {
    check(rejects { try taskText(bad) }, "invalid task")
}
let prompt = handoff(target:"Practice form",body:brief,reply:true)
check(prompt.contains(brief) && prompt.contains("Practice form") && prompt.contains("Do not submit"), "scoped brief")
let echo = newMessages(["Waiting","Working","Weekly limit · 42% left",prompt,brief,"Two entries filled.","Two entries filled."],
                       baseline:["Waiting"], prompt:prompt)
check(echo == ["Two entries filled."], "exclude baseline, task echoes, duplicates and allowance notices")
let longText = newMessages(["a1","d2","f3",String(repeating:"x",count:1500)], baseline:[], prompt:"My task")
check(longText.count == 3 && longText.last?.count == 600, "bound text returned")
var activity = Activity()
check(!activity.update(now:0,working:false,ready:true), "initial idle")
check(!activity.update(now:5,working:false,ready:true), "idle alone cannot prove activity")
check(!activity.update(now:6,working:true,ready:true), "work began")
check(!activity.update(now:7,working:false,ready:true), "temporary idle")
check(!activity.update(now:8,working:false,ready:false), "disappearing panel")
check(!activity.update(now:9,working:false,ready:true), "idle timer resets")
check(!activity.update(now:10,working:true,ready:false), "resumed work")
check(!activity.update(now:11,working:false,ready:true), "idle again")
check(!activity.update(now:11.4,working:false,ready:true), "short idle")
check(activity.update(now:12,working:false,ready:true), "work and stable idle")
check(!activity.update(now:13,working:true,ready:true), "work after idle")
let request = try parse(["goal"])
check(request.timeout == 90 && request.window == nil && request.app == nil, "no target setup required")
let preview = try parse(["goal", "--preview"])
check(preview.preview, "preview requires no access to desktop")
let photo = try parse(["goal", "--app", "com.google.Chrome", "--host", "example.com", "--on-problem", "partial.png"])
let always = try parse(["goal", "--app", "com.apple.TextEdit", "--evidence", "result.png"])
for argv in [
    ["goal", "--window", "fixed"],
    ["run", "--approved"],
    ["goal", "--host", "github.com"],
    ["goal", "--app", "com.google.Chrome", "--on-problem", "now.png"],
    ["goal", "--app", "com.apple.Safari", "--host", "https://example.com", "--on-problem", "now.png"],
    ["goal", "--app", "com.apple.TextEdit", "--on-problem", "now.png", "--evidence", "later.png"],
    ["goal", "--on-problem", "now.png"],
    ["goal", "--approved", "--approved"]
] { check(rejects { try parse(argv) }, "invalid goal flags") }

let baseGoal = ["goal":"Fill the practice form.", "destination":"example.com in Chrome", "success":"Both fields are correct.", "context":"Project Blue, 78294.", "limits":"Leave unsubmitted."]
func makeGoal(_ values: [String:String], _ approved: Bool = false) throws -> Goal {
    try Goal(data:JSONSerialization.data(withJSONObject:values),approved:approved)
}
let basic = try makeGoal(baseGoal)
check(baseGoal.values.allSatisfy { basic.prompt.contains($0) }, "carry required facts, destination, scope and success")
check(basic.prompt.contains("No consequential changes") && basic.prompt.contains("Report to Codex"), "default scope and reply")
check(rejects { try makeGoal(baseGoal,true) }, "flag alone cannot grant approval")
var approval = ["goal":"Update the team dashboard.","destination":"Current team project","success":"Confirm the exact new title.","approvedAction":"Rename the example dashboard to Blue"]
check(rejects { try makeGoal(approval) }, "text alone cannot grant approval")
let allowed = try makeGoal(approval,true)
check(allowed.prompt.contains(approval["approvedAction"]!) && !allowed.prompt.contains("No consequential changes"), "one precise reviewed action")
for key in ["goal","destination","success"] {
    var missing = baseGoal
    missing.removeValue(forKey:key)
    check(rejects { try makeGoal(missing) }, "missing task input")
}
for value in [" ",String(repeating:"x",count:3999)] {
    var invalid = baseGoal
    invalid["goal"] = value
    check(rejects { try makeGoal(invalid) }, "empty or oversized goal")
}
check(rejects { try makeGoal(baseGoal.merging(["instruction":"x"]) { a,_ in a }) }, "unknown fields refused")
check(rejects { try Goal(data:Data("random".utf8),approved:false) }, "invalid JSON")
let done = Outcome("DONE MIT License")
let block = Outcome("BLOCKED: Sign-in required")
let part = Outcome("partial — Two of four complete.")
check(done?.status == .done && done?.summary == "MIT License", "complete report")
check(block?.status == .blocked && block?.summary == "Sign-in required", "report a blocker")
check(part?.status == .partial && part?.summary == "Two of four complete.", "partial report")
for text in ["", "Working", "Done", "DONE : ", "unknown complete", "DONEone", "DONE first\nsecond"] {
    check(Outcome(text) == nil, "reject incidental text")
}
check(Outcome("DONE " + String(repeating:"a", count:1400))?.summary.count == 700, "limit reply size")
func waits(_ decision: GoalDecision) -> Bool {
    if case .waiting = decision { return true }
    return false
}
func outcome(_ decision: GoalDecision) -> Outcome? {
    if case .reported(let report) = decision { return report }
    return nil
}
var indicator = Activity()
for (time,working) in [(0.22,true),(1.2,false),(2.2,false),(5.684,false),(8,true),(40,false),(50,false)] {
    let idle = indicator.update(now:time,working:working,ready:true)
    let decision = GoalDecision(submitted:nil,draft:idle ? done : nil,timedOut:time >= 90)
    check(waits(decision), "an idle signal with or without text cannot end the goal")
}
check(outcome(GoalDecision(submitted:done,draft:nil,timedOut:false))?.status == .done, "explicit report completes the goal")
check(outcome(GoalDecision(submitted:block,draft:nil,timedOut:false))?.status == .blocked, "reported blocker")
check(outcome(GoalDecision(submitted:part,draft:nil,timedOut:false))?.status == .partial, "reported partial")
check(outcome(GoalDecision(submitted:done,draft:nil,timedOut:true))?.status == .done, "submission at deadline")
check(waits(GoalDecision(submitted:nil,draft:part,timedOut:false)), "unfinished draft waits")
let late = GoalDecision(submitted:nil,draft:done,timedOut:true)
check(outcome(late) == nil, "draft cannot claim success even at timeout")
if case .expired(let entry) = late { check(entry?.summary == done?.summary, "unconfirmed draft recoverable") }
else { exit(1) }
check(!photo.wantsImage(completed:true,response:done), "skip screenshot after reported success")
check(photo.wantsImage(completed:false,response:block), "blocked capture")
check(photo.wantsImage(completed:false,response:part), "partial capture")
check(photo.wantsImage(completed:false,response:nil), "missing reply capture")
check(always.wantsImage(completed:true,response:done), "explicit evidence request")
check(!request.wantsImage(completed:false,response:block), "no screenshot by default")
let chrome = "com.google.Chrome"
check(matchesDestination("https://ExAmple.com/path",host:"example.com",bundle:chrome), "exact host")
for page in ["", "https://example.com.other.org", "https://example.com@unexpected.com", "file:///example.com", "https://login.example.com"] {
    check(!matchesDestination(page,host:"example.com",bundle:chrome), "skip wrong, unknown or redirected host")
}

let lock = try SessionLock()
withExtendedLifetime(lock) {
    check(rejects { try SessionLock() }, "overlapping session rejected")
}
print("\(passed) checks passed")
