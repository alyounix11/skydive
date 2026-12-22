# No Skydive launch, screen interaction, network access or real skill installation.
# Keep this file ASCII. Non-ASCII test text is built from code points.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$root = Split-Path -Parent $PSScriptRoot
$windows = Join-Path $root 'skills/skydive/scripts/windows'
. (Join-Path $windows 'Goal.ps1')
. (Join-Path $windows 'Doctor.ps1')

$script:passed = 0
function Check([bool]$Yes, [string]$Name) {
    if (-not $Yes) { throw "Failed: $Name" }
    $script:passed++
}
function Rejects([scriptblock]$Body, [string]$Pattern = '.') {
    try { [void](& $Body) } catch { return $_.Exception.Message -match $Pattern }
    return $false
}
function Bytes([string]$Text) { return ,[Text.Encoding]::UTF8.GetBytes($Text) }
function Brief([hashtable]$Values) { return ,(Bytes (ConvertTo-Json $Values -Compress)) }

# Options
$request = Read-Request 'goal', '--preview'
Check ($request.Preview -and -not $request.Approved -and $request.Timeout -eq 90) 'goal defaults'
Check ((Read-Request 'goal', '--timeout', '26', '--approved', '--preview').Timeout -eq 26) 'timeout'
Check ((Read-Request 'doctor').Command -ceq 'doctor') 'doctor'
Check (Rejects { Read-Request 'goal' } 'cannot control Skydive yet') 'live goal refused'
foreach ($name in 'run', 'demo') { Check (Rejects { Read-Request $name } 'not available on Windows') "$name refused" }
foreach ($bad in @('Goal', '--preview'), @('_guard'), @('doctor', '--preview'), @('goal', '--preview', '--preview'),
                 @('goal', '--preview', '--unknown'), @('goal', '--preview', '--timeout'), @('goal', '--preview', '--timeout', '4'),
                 @('goal', '--preview', '--timeout', '121'), @('goal', '--preview', '--timeout', 'infinity'),
                 @('goal', '--preview', '--app', 'com.google.Chrome'), @('goal', '--preview', '--evidence', 'new.png')) {
    Check (Rejects { Read-Request $bad }) "invalid options $bad"
}

# Brief validation
$zoe = 'Zo' + [char]0xEB
$tokyo = [string][char]0x6771 + [char]0x4EAC
Check ((ConvertTo-TaskText "  Name: $zoe`r`n`nCity: $tokyo`n") -ceq "Name: $zoe City: $tokyo") 'unicode and newlines'
foreach ($bad in '', '  ', "a`0b", "a`tb", ('a' + [char]0x202E + 'b'), ('a' * 4001)) {
    Check (Rejects { ConvertTo-TaskText $bad } '1-4000') 'invalid task text'
}
$base = @{ goal = 'Fill the practice form.'; destination = 'example.com in Chrome'; success = 'Both fields are correct.'
           context = 'Project Blue, 78294.'; limits = 'Leave unsubmitted.' }
$prompt = New-GoalPrompt (Brief $base) $false
foreach ($value in $base.Values) { Check $prompt.Contains($value) 'carry every supplied fact' }
Check ($prompt.Contains('No consequential changes') -and $prompt.Contains('Report to Codex')) 'default scope and reply'
Check (Rejects { New-GoalPrompt (Brief $base) $true } 'requires both') 'flag alone cannot grant approval'
$approval = $base.Clone()
$approval.approvedAction = 'Rename the example dashboard to Blue'
Check (Rejects { New-GoalPrompt (Brief $approval) $false } 'requires both') 'text alone cannot grant approval'
$allowed = New-GoalPrompt (Brief $approval) $true
Check ($allowed.Contains($approval.approvedAction) -and -not $allowed.Contains('No consequential changes')) 'one reviewed action'
foreach ($key in 'goal', 'destination', 'success') {
    $missing = $base.Clone()
    $missing.Remove($key)
    Check (Rejects { New-GoalPrompt (Brief $missing) $false } 'are required') "missing $key"
}
$long = $base.Clone()
$long.goal = 'x' * 3999
Check (Rejects { New-GoalPrompt (Brief $long) $false } '4000-character') 'oversized prompt'

$json = '{"goal":"g","destination":"d","success":"s"}'
Check ((New-GoalPrompt ([byte[]](0xEF, 0xBB, 0xBF) + (Bytes $json)) $false).StartsWith('Goal: g Open d yourself.')) 'BOM accepted'
$escaped = New-GoalPrompt (Bytes '{"goal":"a \"b\" C:\\new \/ Zo\u00eb\nnext","destination":"2026-12-22T00:00:00Z","success":"s"}') $false
Check ($escaped.StartsWith("Goal: a `"b`" C:\new / $zoe next Open 2026-12-22T00:00:00Z yourself.")) 'escapes and date-like text'
foreach ($bad in '', 'random', '{}', '[]', 'null', "$json x", '{"goal":"g","destination":"d","success":1}',
                 '{"goal":"g","destination":"d","success":null}', '{"goal":"g","destination":"d","success":"s",}',
                 "{'goal':'g','destination':'d','success':'s'}", '{"Goal":"g","destination":"d","success":"s"}',
                 '{"goal":"g","goal":"h","destination":"d","success":"s"}', '{"goal":"g","destination":"d","success":"s","instruction":"x"}',
                 '{"goal":"g","destination":"d","success":"\ud800"}', '{"goal":"g","destination":"d","success":"\x"}',
                 ('{"goal":"' + 'x' * 12000 + '","destination":"d","success":"s"}')) {
    Check (Rejects { New-GoalPrompt (Bytes $bad) $false } 'Supply a JSON object') 'malformed brief'
}
Check (Rejects { New-GoalPrompt ([byte[]](0x7B, 0xFF, 0x7D)) $false } 'Supply a JSON object') 'invalid UTF-8'

# The composed wording must stay the same as the macOS helper's.
$swift = [IO.File]::ReadAllText((Join-Path $root 'skills/skydive/scripts/src/Goal.swift'))
$template = [regex]::Matches($swift, '(?m)^\s*(?:parts\.append\(|if let \w+ = fields\["\w+"\] \{ parts\.append\()?"(.+?)"\)?,?(?: \})?\r?$') | ForEach-Object { $_.Groups[1].Value }
Check (@($template).Count -eq 9) 'found every macOS prompt sentence'
foreach ($set in @($base, $false), @($approval, $true)) {
    $composed = New-GoalPrompt (Brief $set[0]) $set[1]
    $expected = foreach ($line in $template) {
        if ($line -match '\\\(action\)' -and -not $set[1]) { continue }
        if ($line -match '^No consequential' -and $set[1]) { continue }
        [regex]::Replace($line, '\\\((\w+)\)', { param($m)
            $name = $m.Groups[1].Value
            if ($name -ceq 'action') { $name = 'approvedAction' }
            $set[0][$name] })
    }
    Check ($composed -ceq ($expected -join ' ')) 'same prompt as macOS'
}

# Readiness, with the system lookups replaced
$script:packages = @()
$script:signature = 'Valid'
$script:processes = @()
$scratch = Join-Path ([IO.Path]::GetTempPath()) ('skydive tests ' + [Guid]::NewGuid().ToString('N'))
function Get-AppxPackage { param($Name) $script:packages }
function Get-AuthenticodeSignature { param($LiteralPath) [pscustomobject]@{ Status = $script:signature } }
function Get-Process { param($Name, $ErrorAction) $script:processes }
function New-Package([string]$Version, [string]$Publisher, [string]$Location) {
    [pscustomobject]@{ Version = $Version; PublisherId = $Publisher; InstallLocation = $Location }
}
try {
    $app = Join-Path $scratch 'app'
    $exe = Join-Path $app 'app\resources\skydive\Skydive.exe'
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $exe))
    [IO.File]::WriteAllText($exe, '')

    $none = Get-Readiness
    Check (-not $none.installedAndSigned -and $none.chatgptVersion -ceq 'unknown' -and -not $none.running) 'missing app'
    $script:packages = @(New-Package '99.0.0.0' 'someoneelse00' $app)
    Check (-not (Get-Readiness).installedAndSigned) 'another publisher rejected'
    $script:packages = @((New-Package '26.9.0.0' $PublisherId $scratch), (New-Package '26.10.0.0' $PublisherId $app))
    $script:processes = @('one')
    $good = Get-Readiness
    Check ($good.installedAndSigned -and $good.chatgptVersion -ceq '26.10.0.0' -and $good.running) 'newest signed install'
    Check (-not $good.readyForLaunch -and $good.liveControl -ceq 'not_available_on_windows') 'never claims live control'
    $script:signature = 'HashMismatch'
    Check (-not (Get-Readiness).installedAndSigned) 'bad signature'
    $script:packages = @(New-Package '26.10.0.0' $PublisherId $scratch)
    Check (@((Get-Readiness).problems -match 'does not include Skydive').Count -eq 1) 'older app without Skydive'
    function Get-AppxPackage { param($Name) throw 'service unavailable' }
    Check (@((Get-Readiness).problems -match 'Could not look up').Count -eq 1) 'failed lookup is reported as such'
    Remove-Item Function:Get-AppxPackage, Function:Get-AuthenticodeSignature, Function:Get-Process

    if ($env:OS -ne 'Windows_NT') {
        Write-Output "$script:passed checks passed. Skipped the launcher and installer checks, which need Windows."
        exit 0
    }

    # The real launcher, with raw bytes on standard input
    function Invoke-Tool([string]$Launcher, [string]$Arguments, [byte[]]$InputBytes) {
        $info = New-Object Diagnostics.ProcessStartInfo $env:ComSpec, "/d /s /c `"`"$Launcher`" $Arguments`""
        $info.UseShellExecute = $false
        $info.RedirectStandardInput = $true
        $info.RedirectStandardOutput = $true
        $info.StandardOutputEncoding = New-Object Text.UTF8Encoding $false
        $process = [Diagnostics.Process]::Start($info)
        try {
            $process.StandardInput.BaseStream.Write($InputBytes, 0, $InputBytes.Length)
            $process.StandardInput.Close()
        } catch [IO.IOException] { }  # the tool may exit without reading a brief it does not need
        $output = $process.StandardOutput.ReadToEnd()
        $process.WaitForExit()
        return [pscustomobject]@{ Code = $process.ExitCode; Text = $output }
    }
    $tool = Join-Path $root 'skills\skydive\scripts\skydive.cmd'
    $brief = Bytes "{`"goal`":`"Find the license for $zoe in $tokyo.`",`"destination`":`"a public repository`",`"success`":`"Report the name.`"}"
    $preview = Invoke-Tool $tool 'goal --preview' $brief
    Check ($preview.Code -eq 0) "preview exit code: $($preview.Text)"
    $parsed = ConvertFrom-Json $preview.Text
    Check ($parsed.sent -eq $false -and $parsed.result -ceq 'preview' -and $parsed.prompt.Contains("$zoe in $tokyo")) 'preview keeps unicode'
    foreach ($arguments in 'goal', 'goal --preview --approved', 'run', 'demo', 'doctor --timeout 100') {
        $refused = Invoke-Tool $tool $arguments $brief
        Check ($refused.Code -eq 2 -and (ConvertFrom-Json $refused.Text).result -ceq 'not_started') "refused: $arguments"
    }
    Check ((Invoke-Tool $tool 'goal --preview' (Bytes '{}')).Code -eq 2) 'empty brief'
    Check ((Invoke-Tool $tool '--help' (Bytes '')).Text.Contains('skydive goal --preview')) 'help'
    $doctor = Invoke-Tool $tool 'doctor' (Bytes '')
    Check ($doctor.Code -eq 0 -and (ConvertFrom-Json $doctor.Text).readyForLaunch -eq $false) "doctor: $($doctor.Text)"

    # The real installer, pointed at a scratch profile
    $saved = $env:CODEX_HOME, $env:USERPROFILE
    $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $savedModules = $env:PSModulePath
    function Install([string[]]$Extra = @()) {
        $env:PSModulePath = $null
        try { & $powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'install.ps1') @Extra | Out-Host }
        finally { $env:PSModulePath = $savedModules }
        return $LASTEXITCODE
    }
    try {
        $env:USERPROFILE = Join-Path $scratch 'profile'
        $env:CODEX_HOME = Join-Path $scratch 'codex home'
        $skills = Join-Path $env:CODEX_HOME 'skills'
        Check ((Install 'extra') -eq 2 -and -not (Test-Path $env:CODEX_HOME)) 'installer rejects arguments'
        Check ((Install) -eq 0) 'install'
        $installed = Invoke-Tool (Join-Path $skills 'skydive\scripts\skydive.cmd') 'goal --preview' $brief
        Check ($installed.Code -eq 0 -and $installed.Text -ceq $preview.Text) 'installed copy works'
        Check (Test-Path (Join-Path $skills 'skydive\agents\openai.yaml')) 'agent file installed'
        [IO.File]::WriteAllText((Join-Path $skills 'skydive\marker'), 'mine')
        Check ((Install) -eq 1 -and (Test-Path (Join-Path $skills 'skydive\marker'))) 'existing skill left alone'
        Check (@(Get-ChildItem -LiteralPath $skills -Force).Count -eq 1) 'no temporary folders left'
        $env:CODEX_HOME = Join-Path $scratch 'second'
        [void][IO.Directory]::CreateDirectory((Join-Path $env:USERPROFILE '.agents\skills\skydive'))
        Check ((Install) -eq 1 -and -not (Test-Path $env:CODEX_HOME)) 'skill in .agents respected'
    } finally { $env:CODEX_HOME, $env:USERPROFILE = $saved }
    Write-Output "$script:passed checks passed"
} finally {
    if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
}
# The last installer check expects a refusal. Do not pass its exit code on as this script's result.
exit 0
