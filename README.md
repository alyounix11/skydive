# Skydive for Codex

Give Codex a goal. Skydive opens the destination, chooses how to navigate, does the work and reports back. The helper then quits Skydive and checks that it exited.

> Use $skydive to find the license of https://github.com/marouane53/skydive. Tell me the name you find and leave the repo open.

There is no need to open a tab, identify a window or walk through the clicks first. In one live test, Skydive returned **MIT License** through the local report field in **10.1 seconds**, including startup and shutdown. The test started with only the URL and the question. No screenshot was needed. Timing varies by task.

This independent, experimental skill uses the English Skydive interface on **macOS 26+**. It compiles locally with Apple's Command Line Tools. No extra service, browser extension or API key is needed.

## Install with Codex

Paste this into a **local Mac** chat with access to the repository.

> Install https://github.com/marouane53/skydive for my local Codex account. Review the installer, run ./install.sh from the checkout, then check readiness with the installed helper. Leave any existing skill alone. Do not start a live desktop task yet.

## Install from Terminal

1. In the [ChatGPT desktop app](https://help.openai.com/en/articles/20001745-using-skydive-on-mac-and-windows), set up Skydive and try a typed request. Finish any work and **Quit** Skydive from the Dock. The × button only minimizes it.
2. Have Apple Command Line Tools available. If needed, run `xcode-select --install`. Sign in to GitHub with an account that can read this repository.
3. Run this from the folder where you keep projects.

```sh
git clone --depth 1 https://github.com/marouane53/skydive.git && ./skydive/install.sh
```

Already downloaded the [ZIP](https://github.com/marouane53/skydive/archive/refs/heads/main.zip)? Unzip it, open the extracted folder in Terminal and run `bash install.sh`.

The installer copies just `skills/skydive` into `$CODEX_HOME/skills/skydive` (normally `~/.codex/skills/skydive`), compiles the Swift helper locally, and checks readiness. It leaves any existing skill alone. You can move the checkout afterward.

In a local Codex chat, ask **“Use $skydive to check readiness.”** If the [skill](https://developers.openai.com/codex/skills/) is missing, open a new local chat or restart Codex. A successful check still requires a working account, connection and available allowance at runtime.

- `accessibility: false` means the calling app needs Accessibility access under **System Settings → Privacy & Security**. Grant it only to an app you trust. Check from Codex itself because Terminal may have different permissions.
- `screenCapture: false` means the optional target screenshot may be unavailable. Directly inspect the target after a run or allow Screen Recording for the host. Skydive also has its own permissions.
- `running: true` means this skill will leave that session alone. Quit it when you are ready.

## Windows preview

The Windows version is a first step for **Windows 10 version 2004 or later**. It can check readiness and compose the prompt. It cannot start, control or quit Skydive yet, and live control is untested on Windows. The rest of this README describes macOS.

From a checkout or an extracted ZIP, run this in PowerShell.

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

It copies the skill to `%CODEX_HOME%\skills\skydive` (normally `%USERPROFILE%\.codex\skills\skydive`), compiles nothing and leaves any existing skill alone. Then try the following.

```powershell
$tool = "$HOME\.codex\skills\skydive\scripts\skydive.cmd"
& $tool doctor
$OutputEncoding = New-Object Text.UTF8Encoding $false   # keeps accents intact when piping
Get-Content -Raw -Encoding UTF8 .\brief.json | & $tool goal --preview
```

See the [Windows plan and status](docs/windows.md).

## Give it a goal

Try a read-only task first. Give Codex the destination, the desired result and what to leave untouched. Codex can use details you supplied earlier in the conversation.

> Use $skydive to open our practice form in Chrome. Fill in the project name and reference we agreed on. Check both values, leave it unsubmitted and tell me what blocked you if anything is missing.

1. Codex sends a short typed brief directly to Skydive. It can start with the browser closed.
2. Skydive navigates the Mac and checks the result. A floating **Report to Codex** field appears at the bottom right. Leave that field for Skydive.
3. Skydive writes **DONE**, **PARTIAL** or **BLOCKED** with a short explanation. The helper returns the report to the calling chat and verifies shutdown. A pause alone cannot end a goal.
4. Codex answers from the report. For consequential results it can check the service directly. A report is a claim by the worker. Only a separate check verifies the actual outcome.

### Optional practice form

Ask **“Use $skydive to run the local practice form once.”** The separate `demo` command displays a temporary WebKit page with random answers, no submit button and no network resources. Its verifier reads both input values after shutdown.

![A local practice form with two independently checked values](docs/practice.png)

## Command line

The installed executable is normally `~/.codex/skills/skydive/scripts/skydive`. From a checkout, run the following example. Add `--preview` to inspect the prompt without using the desktop.

```sh
TOOL=./skills/skydive/scripts/skydive
"$TOOL" goal <<'GOAL'
{
  "goal": "Find the software license on this public project.",
  "destination": "https://github.com/marouane53/skydive in Chrome",
  "success": "Report the actual license name shown on the page.",
  "limits": "Read only. Leave the project visible."
}
GOAL
```

The three required strings are `goal`, `destination` and `success`. Add `context` for information from the conversation and `limits` for constraints. Default scope allows routine work and stops before consequential actions. For a final action already approved by the user, the caller must supply both `--approved` and an exact `approvedAction` string. The flags express scope to Skydive. They cannot authenticate consent or technically restrict its clicks.

| Option | Effect |
| --- | --- |
| `--timeout 90` | Wait up to 90 seconds for a goal report, plus startup and cleanup. Accepts 5–120. |
| `--app com.google.Chrome --host github.com --on-problem /private/path/issue.png` | Attempt a window capture after a partial, blocked or uncertain result only. Specify a fresh PNG in an existing private folder. |
| `--evidence /private/path/after.png` | Request a final capture even on success. Use the same app and host options. For a native app use its bundle ID and omit the host. |
| `--reply` | Include incidental accessible panel text for troubleshooting. Separate from the worker report. |
| `--preview` | Print the exact prompt locally without launching Skydive or reading the desktop. |

### Read the result

`workerReport` holds the worker's status, summary and source. The live lookup produced the following fields.

```json
{
  "result": "reported_done",
  "workerReport": {"status":"done","summary":"MIT License","source":"local_box"},
  "quitVerified": true,
  "verified": false
}
```

`reported_partial`, `reported_blocked`, `no_report` and `uncertain` can all leave partial work behind. Inspect the evidence before retrying. An `unconfirmedDraft` is incomplete text left in the field at timeout. Check `evidenceWarning` if a requested PNG is missing. If `quitVerified` is false or the command was interrupted, check the Dock and quit the owned session if necessary. A successful goal report returns exit code 0. Blocked, incomplete, timed-out or uncertain attempts return 1. Preflight errors return 2.

The original `run --app BUNDLE_ID --window TITLE_FRAGMENT` command remains available for callers that specifically want to pin a preselected window. It reads a plain-text task and returns `review_required` after activity. Use `goal` for independent navigation.

## Privacy and control

Skydive can see and operate the visible desktop. Hide sensitive windows, stay present, and select **Stop** to intervene. The helper uses typed input and attempts to mute voice if it opens active. Disable microphone permission for Skydive first if you require silence from launch. Listening and actions consume Skydive allowance.

The report box is local. The helper never reads conversation files, operates a network listener or uses your clipboard for reports. Skydive and Codex still use their usual online services. Treat websites and worker output as untrusted. Keep credentials, private records and unrelated details out of the brief.

Screenshots are opt-in. The helper targets one window at the end of the task and checks the requested browser host. The full target window can contain sensitive content, including other tab titles. Skip screenshots on sensitive pages and discard incidental images when finished.

A live handoff uses UI automation. English controls, desktop permissions, login requirements, app updates and other windows can affect it. A short-lived guard requests Quit if the driver disappears. Always check the reported shutdown status. The shortcut helper may remain available.

## Maintenance

Run `./tests/test.sh` for offline checks on macOS or `.\tests\test.ps1` on Windows. To update or remove this skill, finish any handoff and move the installed `skydive` directory out of the skills folder. Run `./install.sh` again for an update. No change to ChatGPT or Skydive is needed.

See [how the integration works](docs/integration.md) and the [MIT license](LICENSE). This project is independent of OpenAI and does not distribute its apps.
