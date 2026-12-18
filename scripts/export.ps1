# Exports the Windows build (D-052): out/export/ReflexLane.exe with the .pck embedded.
# Headless (D-022). Never downloads export templates: fails if they are missing.
param([string]$Preset = 'Windows Desktop')
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin

$templates = Join-Path $env:APPDATA ("Godot\export_templates\$GodotVersion.stable")
if (-not (Test-Path (Join-Path $templates 'windows_release_x86_64.exe'))) {
    Write-Host "Export templates for Godot $GodotVersion not found in $templates." -ForegroundColor Red
    Write-Host 'Install them (only with the user approval, D-052) and run again.' -ForegroundColor Red
    exit 1
}

# A self-contained Godot (._sc_ next to the exe, as in .tools/godot) looks for templates in
# its own editor_data/export_templates: link the installed ones there (junction, no copy).
$godotDir = Split-Path $godot -Parent
if (Test-Path (Join-Path $godotDir '._sc_')) {
    $scRoot = Join-Path $godotDir 'editor_data\export_templates'
    $scTemplates = Join-Path $scRoot "$GodotVersion.stable"
    if (-not (Test-Path (Join-Path $scTemplates 'windows_release_x86_64.exe'))) {
        New-Item -ItemType Directory -Force -Path $scRoot | Out-Null
        if (Test-Path $scTemplates) { Remove-Item $scTemplates -Force -Recurse }
        New-Item -ItemType Junction -Path $scTemplates -Target $templates | Out-Null
        Write-Host "Linked export templates: $scTemplates -> $templates" -ForegroundColor DarkGray
    }
}

$outDir = New-OutDir 'export'
$exe = Join-Path $outDir 'ReflexLane.exe'
if (Test-Path $exe) { Remove-Item $exe -Force }

# Native stderr must not trip $ErrorActionPreference = 'Stop' from _env.ps1.
$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
# D-150: the short HEAD hash goes into the build (res://build_commit.txt, read by the metrics
# recorder; packed by the preset include_filter, ignored by git).
$commit = "$(& git -C $Root rev-parse --short HEAD 2>$null)".Trim()
if (-not $commit) { $commit = 'dev' }
Set-Content -Path (Join-Path $GameDir 'build_commit.txt') -Value $commit -Encoding ascii -NoNewline
# Make sure resources/class_names are imported before exporting.
Invoke-Tool $godot @('--headless', '--path', $GameDir, '--import') | Out-Null
$code = Invoke-Tool $godot @('--headless', '--path', $GameDir, '--export-release', $Preset, $exe)
$ErrorActionPreference = $prevEap

if ($code -ne 0 -or -not (Test-Path $exe)) {
    Write-Host "EXPORT FAILED (exit $code)" -ForegroundColor Red
    if ($code -eq 0) { $code = 1 }
    exit $code
}
$size = [math]::Round((Get-Item $exe).Length / 1MB, 1)
Write-Host "EXPORT OK: $exe ($size MB) [ReflexLane.exe, pck embedded]" -ForegroundColor Green
# Keep the Start Menu / Desktop / taskbar shortcut pointing at the newest build.
& "$PSScriptRoot\install.ps1"
exit 0
