# How the handoff works

## What the desktop provides

The [Skydive guide](https://learn.chatgpt.com/docs/features/skydive) documents typed and spoken requests, custom instructions and interruption. [OpenAI's technical overview](https://openai.com/index/meet-skydive/) explains the continuous view of the desktop and the difference between action latency and whole-task speed. The [Skydive system card](https://deploymentsafety.openai.com/gpt-6-1-terra/skydive) describes the GPT-6.1 Terra model used at launch.

I checked a Mac with macOS 26.7.3, ChatGPT 26.1215.41732 and Skydive 26.1217.1002610. The desktop host uses the bundle identifier `com.openai.codex`. It includes a Skydive app and provides an installed copy at `~/.codex/skydive/Skydive.app` with identifier `com.openai.sky.dive`. Codex Computer Use is a separate app with a different process. A running shortcut helper can remain when the main Skydive app is closed.

In this build the desktop recognizes `codex://skydive` as a launch link. It opened the composer in a cold-start test. The route provided no prompt, chat ID or result parameter. I found no public send-and-wait interface in the Skydive guide, available Codex tools or the bundled Codex app-server schema, including experimental methods. These are observations for the tested build. The link and Accessibility labels can change.

## What this skill adds

1. The [Codex skill](../skills/skydive/SKILL.md) lets the model in the current chat turn relevant decisions and field values into one short instruction. It can work with Astra or another local Codex model with shell and inspection tools. There is no shared conversation memory or second Codex thread involved.
2. The Swift helper checks the signed installation, local accessibility access, one target window and single-session ownership. It launches the installed app using macOS Launch Services. It neither uses the launch link to carry data nor accesses private service endpoints.
3. The helper looks for a muted, empty, focused **Instructions** text area. It writes the text through Accessibility and reads it back. Only if the draft, process and focus still match does it direct a Return key to that process.
4. The helper watches for **Working** and a stable return to idle. Timeouts, an unexpected prompt, a lost target or ambiguous state lead to an uncertain result. Partial work is possible. A chat should never retry solely because a result was missing.
5. It requests a normal Quit for its own app instance and checks the original process and the running application list. A separate short-lived guard watches the driver and deadline. Forced termination of both processes, an unresponsive app, an OS crash or an app relaunch can defeat cleanup. A new or unrelated session is left alone.
6. The optional screenshot uses ScreenCaptureKit for one matching target window after shutdown. It excludes other app windows, though the entire target window can include sensitive content. The optional panel text is incidental UI evidence. Codex must inspect the original target or screenshot and compare it with the user's request.

## What was verified

The live test used the bundled local WebKit form with random values. The helper observed activity, closed Skydive, read the form's actual values, and saved the [target window](practice.png). Its only accessible text update was a usage banner, which the current parser filters out. The test demonstrates a typed handoff and independent verification on the local page. A real website may have different controls, validation, autosave or restrictions.

The offline suite exercises input validation, evidence paths, overlapping calls, form brief generation, activity transitions and panel filtering. It deliberately leaves the live task out of routine tests. A separate local check selected an external practice window by bundle identifier and title, moved focus, and verified that the intended window remained available for capture. A process-lifetime test also closed a disposable test app when its driver exited early. That interruption check used a local fixture without a live Skydive session.

## Related work

[Skydive Bridge for Codex](https://github.com/1510207073/skydive-bridge) and [Skydive First](https://github.com/21ar/skydive) are independent community projects that also use the Mac interface. This package uses a standalone skill with a local command, a bounded lifetime per task and target-side verification. It has no dependency on either project.

See [OpenAI's Help Center](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows) for the current difference between stopping a task, minimizing the interface, background listening and quitting on a Mac.
