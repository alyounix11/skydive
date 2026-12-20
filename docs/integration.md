# How the handoff works

## What the desktop provides

The [Skydive guide](https://learn.chatgpt.com/docs/features/skydive) documents typed and spoken requests, custom instructions and interruption. [OpenAI's technical overview](https://openai.com/index/meet-skydive/) explains the continuous view of the desktop and the difference between action latency and whole-task speed. The [Skydive system card](https://deploymentsafety.openai.com/gpt-6-1-terra/skydive) describes the GPT-6.1 Terra model used at launch.

I checked a Mac with macOS 26.7.3, ChatGPT 26.1215.41732 and Skydive 26.1217.1002610. The desktop host uses the bundle identifier `com.openai.codex`. It includes a Skydive app and provides an installed copy at `~/.codex/skydive/Skydive.app` with identifier `com.openai.sky.dive`. Codex Computer Use is a separate app with a different process. A running shortcut helper can remain when the main Skydive app is closed.

In this build the desktop recognizes `codex://skydive` as a launch link. It opened the composer in a cold-start test. The route provided no prompt, chat ID or result parameter. I found no public send-and-wait interface in the Skydive guide, available Codex tools or the bundled Codex app-server schema, including experimental methods. These are observations for the tested build. The link and Accessibility labels can change.

## Who does what

1. The [skill](../skills/skydive/SKILL.md) asks the current Codex model to turn relevant facts, earlier decisions and user corrections into one goal. A structured brief names the destination and observable success criterion. No browser plugin, page preview, selected tab or window title is required.
2. The Swift helper checks the signed installation, macOS Accessibility and session ownership. It opens Skydive through Launch Services. After finding a muted, empty and focused **Instructions** field, it writes the brief and reads it back. Only then does it direct Return to the matching process.
3. Skydive opens the destination, chooses how to navigate and performs the task. It can switch applications and tabs. The helper monitors Skydive itself. A changing page title cannot end a goal. It never drives the target app on Skydive's behalf.
4. A floating native panel called **Report to Codex** accepts a single line from Skydive. The helper recognizes `DONE`, `PARTIAL` or `BLOCKED` followed by a short explanation. Return completes the handoff. If Return is missed, the helper waits until the deadline and may return the text as an unconfirmed draft. Blank fields, usage banners, incomplete text and pauses alone cannot signal success. A timeout with no usable line returns `no_report`.
5. The helper requests normal Quit, checks the original process and looks for other instances. A short-lived guard watches the driver and deadline. A new or unrelated session is left alone. An unresponsive app, a relaunch, a system crash or forced termination of both processes can defeat cleanup.
6. Only if requested, the helper attempts a screenshot after shutdown. Goal mode resolves the requested app's final window using macOS Accessibility and ScreenCaptureKit. A web capture needs the exact host. A redirect to another host, a hidden window or an ambiguous match can result in no PNG. An entire window may include other tab titles. Keep sensitive tasks uncaptured.

## Design a useful goal

Name the correct account, object and expected state. Supply relevant data and limits. Omit speculative clicks, screen coordinates and browser setup. A form task might ask for two exact values, preservation of every other field and a report of any validation errors. A read-only lookup might ask for a name and the page where it was found.

Default prompts stop before consequential actions. When the user has approved a specific final action under the applicable instructions, the caller includes `--approved` together with `approvedAction` in the brief. The prompt limits that approval to the specified action once. No approval is saved across tasks. A text instruction cannot enforce the boundary, and a worker report cannot authorize another action. Authentication and new approval requests remain with the user.

## Evidence and tests

The original live practice test filled two randomized values in the [local form](practice.png). The page independently confirmed both answers. Skydive's accessible UI text included a usage banner and no usable reply. This led to the dedicated local report field.

The first goal test returned without a report after 5.7 seconds. Its driver still used the original 0.85-second idle threshold. After removing that completion rule from goal mode, a second live lookup supplied a public repository URL and a license question. Skydive reported **MIT License** through the local field. The helper confirmed shutdown in 10.1 seconds total. The report matched the repository license, and the conditional screenshot was skipped. The driver did not inspect the browser before dispatch.

Offline tests exercise delays, interrupted work, malformed briefs, the approval fields, report parsing and optional screenshot decisions. A local test with a simulated blocker captured the practice window and rejected an unrelated host. A process-lifetime test used a disposable app to check cleanup when the driver disappeared. Routine tests do not start Skydive.

The separate `demo` and legacy `run` modes still use an activity transition to end a fixed-window attempt. The practice page verifies its own inputs. Routine fixed-window results require review.

## Related work

[Skydive Bridge for Codex](https://github.com/1510207073/skydive-bridge) and [Skydive First](https://github.com/21ar/skydive) are independent community projects that also use the Mac interface. This package uses a standalone skill with a local command, a bounded lifetime per task and target-side verification. It has no dependency on either project.

See [OpenAI's Help Center](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows) for the current difference between stopping a task, minimizing the interface, background listening and quitting on a Mac.
