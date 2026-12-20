#!/bin/bash
# No Skydive launch, screen interaction, network access or real skill installation.
set -eu
root="$(cd "$(dirname "$0")/.." && pwd)"
src="$root/skills/skydive/scripts/src"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/skydive-tests.XXXXXXXX")"
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"
touch existing.png
/usr/bin/xcrun swiftc -swift-version 5 -warnings-as-errors "$src"/{Task,Goal,Mac,Lifecycle}.swift "$root/tests/main.swift" -o checks
./checks
/usr/bin/xcrun swiftc -swift-version 5 -warnings-as-errors "$src"/*.swift -o skydive
./skydive --help >/dev/null
if ./skydive run --app com.example.App --window "Missing" </dev/null >/dev/null; then exit 1; fi
if ./skydive doctor --timeout 100 >/dev/null; then exit 1; fi
brief='{"goal":"Find the displayed project license.","destination":"a public repository","success":"Report the name."}'
printf '%s' "$brief" | ./skydive goal --preview | grep -q '"sent":false'
if printf '%s' "$brief" | ./skydive goal --preview --approved >/dev/null; then exit 1; fi
if printf '{}' | ./skydive goal --preview >/dev/null; then exit 1; fi
echo 'CLI checks passed'
