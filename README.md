# Skydive for Codex

Give a local Codex chat a short Mac task. Codex prepares a text brief from the conversation, hands it to the official Skydive app, waits, then checks the target after Skydive quits.

> Use $skydive to fill the open practice form with the project name and reference we agreed on. Leave it unsubmitted, check both fields and tell me when Skydive is off.

This is an independent, experimental skill for macOS 26+. It uses the English Skydive interface through macOS Accessibility. No MCP registration, browser extension, API key, extra server or runtime package is required.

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

## Try one task

Hide private material and stay at your Mac. Ask **“Use $skydive to run the live practice form once and show me the result.”** This uses Skydive allowance and gives Skydive access to the visible desktop. The local WebKit page has two fields, no submit button and no network resources. The helper supplies random answers and reads both input values after Skydive exits.

![A completed local practice form with two independently verified values](docs/practice.png)

In the pictured run, Skydive typed **Silver Oak** and **97360**. Both matched. The helper verified process exit. The measured handoff, including launch, shutdown and capture, took **18.05 seconds** on one Mac. This is a single trial. End-to-end speed varies with the task.

## What comes back

| Signal | Meaning |
| --- | --- |
| `sent` | The helper verified the typed draft in Skydive and sent one targeted Return. |
| `observedWorking` | The helper saw the activity indicator. |
| `quitVerified` | The owned process exited and there was no other Skydive instance at the check. |
| `evidence` | Local path to a PNG of the selected window, if requested and available. |
| `untrustedPanelText` | Optional visible text. Some builds expose only interface labels or no reply. |
| `verified_demo` | The practice page returned both exact values and the session closed. |
| `review_required` | A real task returned to idle and quit. Codex must inspect the evidence or read the target directly. |

A screenshot can miss offscreen fields. The skill asks Codex to inspect the original page when necessary and tell you what it verified. An incomplete, interrupted or timed-out task may already have changed the screen. Check before repeating it.

## Limits and safety

- Use a **short, supervised, reversible task** in a visible, uniquely titled window. Open the destination tab first. The task prompt says to stay in that window and avoid submission. Skydive can still see and control the desktop. Never rely on a prompt to enforce a boundary. Avoid credentials, financial actions, sending, publishing, commitments, sensitive pages and forms that automatically submit.
- Only the brief needs to be passed. Keep private information out of unrelated windows and remember that Codex and Skydive use their normal online services. The helper does not read conversation files, use the clipboard or operate a network listener.
- The helper uses typed input. If Skydive opens listening, it tries to mute it before entering the task. For strict silence, disable the microphone permission for Skydive in macOS before use.
- Select **Stop** in Skydive to interrupt. Stopping does not undo changes. The helper requests Quit on completion, errors or timeout. A temporary guard also requests Quit if the driver disappears. If no result arrives or shutdown is unconfirmed, check the Dock and quit Skydive yourself. The idle shortcut helper may remain available.
- This build supports the standard Mac installation and English controls. Changes in app behavior, language, permissions, the selected window or its title can prevent a handoff. There is no guarantee of a readable Skydive reply.

## Command line

From the repository root, `skills/skydive/scripts/skydive doctor` makes a read-only readiness check. For a live run, supply the app's bundle ID, a unique title fragment and the task on standard input.

```sh
TOOL=./skills/skydive/scripts/skydive
evidence_dir="$(mktemp -d)"
"$TOOL" run --app com.google.Chrome --window "Practice form" \
  --evidence "$evidence_dir/after.png" --reply --timeout 45 <<'TASK'
In the selected Practice form tab, fill Project name with Silver Oak and Reference number with 97360. Leave the fields visible. Do not submit.
TASK
```

The timeout accepts 5–120 seconds for the action, plus startup and cleanup. Omit `--evidence` to skip screenshots. Store evidence privately and delete it when done. The helper returns JSON and exits with 0 for a completed attempt, 1 for an interrupted or uncertain attempt, or 2 for a failed preflight. For ordinary tasks, inspect the result even on exit 0.

## Maintenance

Run `./tests/test.sh` for offline checks. To update or remove this skill, finish any handoff and move the installed `skydive` directory out of the skills folder. Run `./install.sh` again for an update. No change to ChatGPT or Skydive is needed.

See [how the integration works](docs/integration.md) and the [MIT license](LICENSE). This project is independent of OpenAI and does not distribute its apps.
