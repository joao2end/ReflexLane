# Downloads portable Godot and the GUT addon. Only run with the user's approval.
param([switch]$Force)
. "$PSScriptRoot\_env.ps1"

New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# --- Godot ---
$godotDir = Join-Path $ToolsDir 'godot'
if ($Force -or -not (Test-Path (Join-Path $godotDir "Godot_v$GodotVersion-stable_win64.exe"))) {
    $zip = Join-Path $ToolsDir "godot-$GodotVersion.zip"
    $url = "https://github.com/godotengine/godot/releases/download/$GodotVersion-stable/Godot_v$GodotVersion-stable_win64.exe.zip"
    Write-Host "Downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $zip
    if (Test-Path $godotDir) { Remove-Item -Recurse -Force $godotDir }
    Expand-Archive -Path $zip -DestinationPath $godotDir
    Remove-Item $zip
    # Self-contained mode: editor settings stay inside .tools/godot
    New-Item -ItemType File -Force -Path (Join-Path $godotDir '._sc_') | Out-Null
} else { Write-Host "Godot $GodotVersion already present." }

# --- GUT ---
$gutDest = Join-Path $GameDir 'addons\gut'
if ($Force -or -not (Test-Path $gutDest)) {
    $zip = Join-Path $ToolsDir "gut-$GutVersion.zip"
    $url = "https://github.com/bitwes/Gut/archive/refs/tags/v$GutVersion.zip"
    Write-Host "Downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $zip
    $tmp = Join-Path $ToolsDir 'gut-tmp'
    if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
    Expand-Archive -Path $zip -DestinationPath $tmp
    $src = Get-ChildItem $tmp -Recurse -Directory -Filter 'gut' | Where-Object { $_.Parent.Name -eq 'addons' } | Select-Object -First 1
    if (-not $src) { throw 'addons/gut not found in GUT archive' }
    New-Item -ItemType Directory -Force -Path (Join-Path $GameDir 'addons') | Out-Null
    if (Test-Path $gutDest) { Remove-Item -Recurse -Force $gutDest }
    Copy-Item -Recurse $src.FullName $gutDest
    Remove-Item -Recurse -Force $tmp, $zip
} else { Write-Host "GUT already present." }

$bin = Get-GodotBin
& $bin --version
Write-Host "Setup done. Godot: $bin"
