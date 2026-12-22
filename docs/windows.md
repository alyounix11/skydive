# Windows plan and status

The first Windows version checks readiness and composes the exact prompt. **It cannot start, control, read or quit Skydive.** Live control on Windows is unwritten and untested. The macOS helper is unchanged.

## What carries over

| Part | macOS source | Windows |
| --- | --- | --- |
| Brief validation, approval rule, options | `Task.swift`, `Goal.swift` | Ported in `windows/Goal.ps1` |
| Prompt wording | `Goal.swift` | Ported. A test compares it with the Swift source |
| JSON results and exit codes | `main.swift` | Same shape for `goal --preview` and errors |
| Worker report parsing and goal decisions | `Goal.swift` | Rules carry over. Port with the report box, when something can produce a report |

## What needs a Windows replacement

| Part | macOS | Windows candidate | Status |
| --- | --- | --- | --- |
| Installed app check | Code signature and bundle ID | Store package publisher and Authenticode | Done in `doctor` |
| Composer automation | Accessibility API | UI Automation | Later |
| Return key to one process | `CGEvent.postToPid` | No direct equivalent. Needs a verified foreground window or a UI Automation action | Later |
| Report to Codex box | AppKit panel | WinForms or WPF topmost window | Later |
| Quit and shutdown guard | `NSRunningApplication`, second process | Process handle with a normal close request. The effect on the ChatGPT app must be checked first | Later |
| Session lock | `flock` | Named mutex | Later |
| Window screenshot | ScreenCaptureKit | Windows.Graphics.Capture | Later |
| Practice form | WebKit | To be decided | Later |

## Choices in this version

- **PowerShell, no build step.** The launcher uses Windows PowerShell 5.1, which ships with Windows. No SDK is needed.
- **Strict brief parsing.** `ConvertFrom-Json` accepts loose JSON, ignores key case and can turn date-like text into dates, depending on the version. The helper matches a flat object of strings instead. Unlike macOS, it also refuses a repeated key.
- **No live fallback.** `goal` without `--preview`, `run`, `demo` and the capture options stop with exit code 2.

## What `doctor` relies on

It looks for the `OpenAI.Codex` Store package with publisher ID `2p2nqsd0c76g0`, then checks the signature of `app\resources\skydive\Skydive.exe` inside it. OpenAI does not document this layout. It comes from a [public bug report](https://github.com/openai/codex/issues/69290) and can change with an app update. `readyForLaunch` is always `false` on Windows for now.

## Before live control

1. Record the UI Automation names of the composer, Stop and microphone controls on a real Windows PC.
2. Confirm how Skydive quits and whether ChatGPT stays open.
3. Decide how to submit a prompt without sending keys to the wrong window.
4. Port the report parsing, then add the report box, lock and shutdown guard with tests.
