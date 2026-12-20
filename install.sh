#!/bin/bash
# Copy one self-contained skill, build locally and run the non-interactive check.
set -eu
umask 077
root="$(cd "$(dirname "$0")" && pwd)"
skills="${CODEX_HOME:-$HOME/.codex}/skills"
dest="$skills/skydive"
if [ "$#" -ne 0 ]; then echo "Usage: ./install.sh" >&2; exit 2; fi
if [ "$(uname -s)" != Darwin ] || [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 26 ]; then
    echo "This skill requires macOS 26 or later." >&2; exit 2
fi
if [ -e "$dest" ] || [ -L "$dest" ] || [ -e "$HOME/.agents/skills/skydive" ]; then
    echo "A skydive skill already exists. Left it unchanged. Move the old installation aside before installing." >&2
    exit 1
fi
mkdir -p "$skills"
temp="$(mktemp -d "$skills/.skydive-install.XXXXXXXX")"
trap 'rm -rf "$temp"' EXIT
mkdir -p "$temp/agents" "$temp/scripts/src"
cp "$root/skills/skydive/SKILL.md" "$temp/"
cp "$root/skills/skydive/agents/openai.yaml" "$temp/agents/"
cp "$root/skills/skydive/scripts/skydive" "$temp/scripts/"
cp "$root/skills/skydive/scripts/src/"*.swift "$temp/scripts/src/"
chmod +x "$temp/scripts/skydive"
"$temp/scripts/skydive" doctor
mv -n "$temp" "$dest"
if [ -d "$temp" ]; then echo "Install destination changed. Check the skill folder." >&2; exit 1; fi
trap - EXIT
printf 'Installed %s\n' "$dest"
echo 'Open a local Codex chat and ask “Use $skydive to check readiness.”'
