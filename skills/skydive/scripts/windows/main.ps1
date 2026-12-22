# Windows entry point. Keep this file ASCII: Windows PowerShell 5.1 misreads UTF-8 without a BOM.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
. (Join-Path $PSScriptRoot 'Goal.ps1')
. (Join-Path $PSScriptRoot 'Doctor.ps1')

$help = @'
Usage
  skydive goal --preview [--approved] [--timeout SECONDS] < brief.json
  skydive doctor

Windows support is a first version. It checks readiness and composes the prompt.
It cannot start, control or quit Skydive yet, so goal requires --preview.

Provide JSON strings goal, destination and success. Optional strings: context and limits.
Use approvedAction with --approved only for an explicitly reviewed action.
The timeout is 5-120 seconds (default 90). It is checked but has no effect on a preview.
'@

# The console code page would damage names such as Zoe with an accent, so write UTF-8 bytes directly.
function Write-Utf8([string]$Text) {
    $bytes = (New-Object Text.UTF8Encoding $false).GetBytes($Text + "`n")
    $stream = [Console]::OpenStandardOutput()
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()
}

function Read-Brief {
    if (-not [Console]::IsInputRedirected) { throw 'Pipe the task to standard input.' }
    $stream = [Console]::OpenStandardInput()
    $buffer = New-Object byte[] ($MaxBriefBytes + 4)  # room for a BOM and one excess byte
    $count = 0
    while ($count -lt $buffer.Length) {
        $read = $stream.Read($buffer, $count, $buffer.Length - $count)
        if ($read -eq 0) { break }
        $count += $read
    }
    $brief = New-Object byte[] $count
    [Array]::Copy($buffer, $brief, $count)
    return ,$brief
}

$words = @($args | ForEach-Object { [string]$_ })
if ($words.Count -eq 0 -or ($words.Count -eq 1 -and $words[0] -cin '--help', '-h')) {
    Write-Utf8 $help
    exit 0
}
try {
    $request = Read-Request $words
    if ($request.Command -ceq 'doctor') {
        $result = Get-Readiness
    } else {
        $prompt = New-GoalPrompt (Read-Brief) $request.Approved
        $result = [ordered]@{ prompt = $prompt; result = 'preview'; sent = $false }
    }
    Write-Utf8 (ConvertTo-Json $result -Compress)
    exit 0
} catch {
    Write-Utf8 (ConvertTo-Json ([ordered]@{ error = $_.Exception.Message; result = 'not_started'; sent = $false }) -Compress)
    exit 2
}
