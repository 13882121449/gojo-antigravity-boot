$ErrorActionPreference = 'SilentlyContinue'

$antigravityExe = 'D:\Antigravity\Antigravity.exe'
$splashHtml     = 'd:\Antigravity Project\二次开发插件\gojo-antigravity-boot\gojo-splash-screen.html'
$edgeExe        = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
if (-not (Test-Path $edgeExe)) {
    $edgeExe = 'C:\Program Files\Microsoft\Edge\Application\msedge.exe'
}

$splashUrl  = ([System.Uri]::new($splashHtml)).AbsoluteUri
$profileDir = Join-Path $env:TEMP 'agy_gojo_splash_profile'
if (-not (Test-Path $profileDir)) {
    New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
}

function Get-SplashEdgeProcs {
    Get-CimInstance Win32_Process -Filter "Name='msedge.exe'" |
        Where-Object { $_.CommandLine -like '*agy_gojo_splash_profile*' }
}

# Clean up any stale splash instance before starting
Get-SplashEdgeProcs | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

# Launch isolated borderless fullscreen GPU WebGL splash with auto-play cinema audio
$edgeArgs = @(
    "--user-data-dir=`"$profileDir`"",
    "--app=`"$splashUrl`"",
    '--start-fullscreen',
    '--autoplay-policy=no-user-gesture-required',
    '--no-first-run',
    '--no-default-browser-check',
    '--disable-features=Translate'
)

if ((Test-Path $edgeExe) -and (Test-Path $splashHtml)) {
    Start-Process -FilePath $edgeExe -ArgumentList $edgeArgs | Out-Null
}

# Let Six Eyes + 0.2s Domain play uninterrupted, then start Antigravity during Unlimited Void reveal
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$launchedAgy = $false

while ($sw.Elapsed.TotalSeconds -lt 7.6) {
    $elapsed = $sw.Elapsed.TotalSeconds
    if (-not $launchedAgy -and $elapsed -ge 4.4) {
        if (Test-Path $antigravityExe) {
            Start-Process -FilePath $antigravityExe
        }
        $launchedAgy = $true
    }
    if ($elapsed -ge 1.4) {
        $alive = Get-SplashEdgeProcs
        if (-not $alive) { break }
    }
    Start-Sleep -Milliseconds 150
}

# Ensure Antigravity launches even if user skipped early with Esc
if (-not $launchedAgy -and (Test-Path $antigravityExe)) {
    Start-Process -FilePath $antigravityExe
}

# Safety cleanup: close only our isolated splash profile processes
Get-SplashEdgeProcs | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
