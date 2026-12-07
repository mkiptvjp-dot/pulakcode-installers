# PulakCode bootstrap: installs latest OpenCode Desktop + CLI, writes opencode.json,
# and creates PulakCode.cmd launcher next to this script.
param(
    [string]$ApiKey = ''
)

$ErrorActionPreference = 'Stop'
$Repo       = 'anomalyco/opencode'
$AppDir     = $PSScriptRoot
$Work       = Join-Path $env:TEMP ('pulakcode-' + [guid]::NewGuid().ToString('N'))
$LogFile    = Join-Path $env:TEMP 'pulakcode-install.log'
$Headers    = @{ 'User-Agent' = 'PulakCode-Installer' }

Start-Transcript -Path $LogFile -Append | Out-Null
New-Item -ItemType Directory -Path $Work -Force | Out-Null

function Warn($msg) { Write-Warning $msg }

try {
    # --- Latest release ----------------------------------------------------
    $release = $null
    try {
        $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $Headers
    } catch {
        Warn "Could not reach GitHub release API: $($_.Exception.Message)"
    }
    $assets = @()
    if ($release) { $assets = $release.assets }

    # --- Desktop (.exe or .msi, x64) ----------------------------------------
    $desktop = $assets | Where-Object { $_.name -match '(?i)(win|windows).*(x64|amd64|x86_64)' -and $_.name -match '\.(exe|msi)$' -and $_.name -notmatch '(?i)cli' } | Select-Object -First 1
    if ($desktop) {
        $dl = Join-Path $Work $desktop.name
        Invoke-WebRequest -Uri $desktop.browser_download_url -OutFile $dl -Headers $Headers
        if ($dl -match '\.msi$') {
            $p = Start-Process msiexec.exe -ArgumentList "/i `"$dl`" /qn /norestart" -Wait -PassThru
        } else {
            $p = Start-Process $dl -ArgumentList '/S' -Wait -PassThru
        }
        if ($p.ExitCode -ne 0) { Warn "OpenCode Desktop installer exited with code $($p.ExitCode)." }
    } else {
        Warn 'No Windows Desktop asset found in latest release.'
    }

    # --- CLI (zip, x64) -----------------------------------------------------
    $cli = $assets | Where-Object { $_.name -match '(?i)(win|windows).*(x64|amd64|x86_64).*\.zip$' } | Select-Object -First 1
    $cliDir = Join-Path $env:USERPROFILE '.opencode\bin'
    if ($cli) {
        $zip = Join-Path $Work $cli.name
        Invoke-WebRequest -Uri $cli.browser_download_url -OutFile $zip -Headers $Headers
        $extract = Join-Path $Work 'cli'
        Expand-Archive -Path $zip -DestinationPath $extract -Force
        $bin = Get-ChildItem -Path $extract -Recurse -Filter 'opencode.exe' | Select-Object -First 1
        if ($bin) {
            New-Item -ItemType Directory -Path $cliDir -Force | Out-Null
            Copy-Item $bin.FullName (Join-Path $cliDir 'opencode.exe') -Force
            $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
            if (($userPath -split ';') -notcontains $cliDir) {
                [Environment]::SetEnvironmentVariable('Path', ($userPath.TrimEnd(';') + ';' + $cliDir), 'User')
            }
        } else { Warn 'opencode.exe not found in CLI archive.' }
    } else {
        Warn 'No Windows CLI asset found in latest release.'
    }

    # --- Locate installed Desktop exe for the launcher ----------------------
    $desktopExe = $null
    foreach ($root in @("$env:LOCALAPPDATA\Programs", $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not $root) { continue }
        $found = Get-ChildItem -Path $root -Filter 'OpenCode*.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue |
                 Where-Object { $_.Name -notmatch '(?i)uninstall' } | Select-Object -First 1
        if ($found) { $desktopExe = $found.FullName; break }
    }

    # --- Launcher used by the Desktop/Start Menu shortcuts ------------------
    $launcher = Join-Path $AppDir 'PulakCode.cmd'
    if ($desktopExe) {
        Set-Content -Path $launcher -Value "@echo off`r`nstart `"`" `"$desktopExe`"" -Encoding ASCII
    } else {
        Warn 'OpenCode Desktop not found; launcher will fall back to the CLI.'
        Set-Content -Path $launcher -Value "@echo off`r`nstart cmd /k opencode" -Encoding ASCII
    }

    # --- opencode.json and auth.json ----------------------------------------
    $ApiKey = $ApiKey.Trim()
    $cfgDir = Join-Path $env:USERPROFILE '.config\opencode'
    $cfgFile = Join-Path $cfgDir 'opencode.json'
    New-Item -ItemType Directory -Path $cfgDir -Force | Out-Null
    if (Test-Path $cfgFile) {
        Copy-Item $cfgFile ($cfgFile + '.bak.' + (Get-Date -Format 'yyyyMMddHHmmss'))
    }
    $options = [ordered]@{ baseURL = 'https://api.pulakai.com/v1' }
    if (-not [string]::IsNullOrWhiteSpace($ApiKey)) {
        $options.apiKey = $ApiKey
    }
    $config = [ordered]@{
        '$schema' = 'https://opencode.ai/config.json'
        provider  = [ordered]@{
            pulakai = [ordered]@{
                npm     = '@ai-sdk/openai-compatible'
                name    = 'PulakAI'
                options = $options
                models  = [ordered]@{ pulakai = [ordered]@{ name = 'PulakAI' } }
            }
        }
        model     = 'pulakai/pulakai'
    }
    $json = $config | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($cfgFile, $json, (New-Object System.Text.UTF8Encoding($false)))

    if (-not [string]::IsNullOrWhiteSpace($ApiKey)) {
        $authDir = Join-Path $env:USERPROFILE '.local\share\opencode'
        $authFile = Join-Path $authDir 'auth.json'
        New-Item -ItemType Directory -Path $authDir -Force | Out-Null
        $auth = [ordered]@{
            pulakai = [ordered]@{
                type = 'api'
                key  = $ApiKey
            }
        } | ConvertTo-Json -Depth 5
        [System.IO.File]::WriteAllText($authFile, $auth, (New-Object System.Text.UTF8Encoding($false)))
    }
    Write-Output "Wrote $cfgFile"
    if (-not [string]::IsNullOrWhiteSpace($ApiKey)) { Write-Output 'Saved PulakAI credentials.' }
}
finally {
    Remove-Item -Path $Work -Recurse -Force -ErrorAction SilentlyContinue
    Stop-Transcript | Out-Null
}
exit 0
