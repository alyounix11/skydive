# Copy one self-contained skill and run the non-interactive check. Nothing is compiled or launched.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

function Stop-Install([string]$Message, [int]$Code) {
    [Console]::Error.WriteLine($Message)
    exit $Code
}

if ($args.Count -ne 0) { Stop-Install 'Usage: .\install.ps1' 2 }
if ($env:OS -ne 'Windows_NT' -or [Environment]::OSVersion.Version.Build -lt 19041) {
    Stop-Install 'This installer requires Windows 10 version 2004 or later. On a Mac, use install.sh.' 2
}
$codexHome = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $env:USERPROFILE '.codex' }
$skills = Join-Path $codexHome 'skills'
$dest = Join-Path $skills 'skydive'
foreach ($existing in $dest, (Join-Path $env:USERPROFILE '.agents\skills\skydive')) {
    # Get-Item also finds a link whose target is missing.
    if (Get-Item -LiteralPath $existing -Force -ErrorAction SilentlyContinue) {
        Stop-Install 'A skydive skill already exists. Left it unchanged. Move the old installation aside before installing.' 1
    }
}

$source = Join-Path $PSScriptRoot 'skills\skydive'
[void][IO.Directory]::CreateDirectory($skills)
$skills = (Get-Item -LiteralPath $skills -Force).FullName
$dest = Join-Path $skills 'skydive'
$temp = Join-Path $skills ('.skydive-install.' + [Guid]::NewGuid().ToString('N'))
try {
    foreach ($folder in 'agents', 'scripts\windows') { [void][IO.Directory]::CreateDirectory((Join-Path $temp $folder)) }
    foreach ($file in 'SKILL.md', 'agents\openai.yaml', 'scripts\skydive.cmd',
                      'scripts\windows\main.ps1', 'scripts\windows\Goal.ps1', 'scripts\windows\Doctor.ps1') {
        Copy-Item -LiteralPath (Join-Path $source $file) -Destination (Join-Path $temp $file)
    }
    & (Join-Path $temp 'scripts\skydive.cmd') doctor
    if ($LASTEXITCODE -ne 0) { throw 'The readiness check did not run.' }
    [IO.Directory]::Move($temp, $dest)  # refuses an existing destination
} catch {
    Stop-Install "Not installed: $($_.Exception.Message)" 1
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Recurse -Force }
}
Write-Output "Installed $dest"
Write-Output 'Windows support can check readiness and preview a prompt. It cannot control Skydive yet.'
Write-Output 'Open a local Codex chat and ask "Use $skydive to check readiness."'
