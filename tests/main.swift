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
let lock = try SessionLock()
withExtendedLifetime(lock) {
    check(rejects { try SessionLock() }, "overlapping session rejected")
}
print("\(passed) checks passed")
