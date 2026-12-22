# Read-only readiness check. It never launches Skydive or ChatGPT.
$PackageName = 'OpenAI.Codex'
$PublisherId = '2p2nqsd0c76g0'  # Windows derives this from the package's signing publisher.
$MinimumBuild = 19041

function Get-Readiness {
    $problems = @()
    $build = [Environment]::OSVersion.Version.Build
    if ($build -lt $MinimumBuild) { $problems += "Windows build $MinimumBuild or later is required." }

    $package = $null
    try {
        $package = Get-AppxPackage -Name $PackageName | Where-Object { $_.PublisherId -ceq $PublisherId } |
            Sort-Object { [version]$_.Version } -Descending | Select-Object -First 1
        if (-not $package) { $problems += 'The ChatGPT desktop app was not found for this Windows account.' }
    } catch { $problems += "Could not look up the ChatGPT desktop app: $($_.Exception.Message)" }

    $signed = $false
    if ($package) {
        $exe = Join-Path $package.InstallLocation 'app\resources\skydive\Skydive.exe'
        try {
            if (Test-Path -LiteralPath $exe -PathType Leaf) {
                $signed = (Get-AuthenticodeSignature -LiteralPath $exe).Status -eq 'Valid'
                if (-not $signed) { $problems += 'Skydive.exe does not have a valid signature.' }
            } else { $problems += 'This ChatGPT version does not include Skydive in the expected folder. Update ChatGPT.' }
        } catch { $problems += "Could not check Skydive.exe: $($_.Exception.Message)" }
    }

    $running = @(Get-Process -Name 'Skydive' -ErrorAction SilentlyContinue).Count -gt 0
    return [ordered]@{
        chatgptVersion = $(if ($package) { [string]$package.Version } else { 'unknown' })
        installedAndSigned = $signed
        liveControl = 'not_available_on_windows'
        platform = 'windows'
        problems = $problems
        readyForLaunch = $false
        readyForPreview = $true
        running = $running
        windowsBuild = $build
    }
}
