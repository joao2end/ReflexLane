# Builds assets with Blender headless: art/blender/assets/<name>.py -> game/assets/models/<name>.glb
#   .\scripts\assets.ps1                 # all assets
#   .\scripts\assets.ps1 -Asset x -Preview   # one asset + preview PNGs in out/previews
param([string]$Asset = '', [switch]$Preview, [switch]$SaveBlend)
. "$PSScriptRoot\_env.ps1"
$blender = Get-BlenderBin
& "$PSScriptRoot\palette.ps1"

$assetsDir = Join-Path $Root 'art\blender\assets'
$names = if ($Asset) { @($Asset) } else { Get-ChildItem $assetsDir -Filter '*.py' | Where-Object { -not $_.Name.StartsWith('_') } | ForEach-Object { $_.BaseName } }
$outModels = Join-Path $GameDir 'assets\models'
$failed = @()
foreach ($n in $names) {
    $a = @('-b', '--factory-startup', '--python-exit-code', '1', '-P', (Join-Path $Root 'art\blender\build.py'), '--',
           '--asset', $n, '--out', $outModels)
    if ($Preview) { $a += @('--preview', (New-OutDir 'previews')) }
    if ($SaveBlend) { $a += @('--save-blend', (New-OutDir 'blend')) }
    $code = Invoke-Tool $blender $a
    if ($code -ne 0) { $failed += $n }
}
if ($failed.Count -gt 0) { Write-Host "ASSETS FAILED: $($failed -join ', ')" -ForegroundColor Red; exit 1 }
Write-Host "ASSETS OK: $($names -join ', ')" -ForegroundColor Green
exit 0
