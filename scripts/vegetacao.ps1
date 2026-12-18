# Realistic vegetation (D-152): Blender headless runs art/blender/vegetacao_realista.py
# (Poly Haven models/textures in art/vendor/polyhaven and ambientCG leaf scans in art/vendor/ambientcg,
# already in the repository -> game/assets/vegetacao_realista/*.glb, manifest.json, CREDITOS.md), then
# a headless Godot --import extracts the atlas textures of the glb and this script sets their import
# flags (VRAM compression + mipmaps, normal maps as normal maps) and imports again.
#   .\scripts\vegetacao.ps1                      # all models
#   .\scripts\vegetacao.ps1 -Only veg_grama_a    # one model (keeps the other manifest entries)
param([string]$Only = '')
. "$PSScriptRoot\_env.ps1"
$blender = Get-BlenderBin
$ErrorActionPreference = 'Continue'
$a = @('-b', '--factory-startup', '--python-exit-code', '1', '-P', (Join-Path $Root 'art\blender\vegetacao_realista.py'), '--')
if ($Only) { $a += @('--only', $Only) }
$code = Invoke-Tool $blender $a
if ($code -ne 0) { Write-Host 'VEGETACAO FAILED (blender)' -ForegroundColor Red; exit 1 }
$godot = Get-GodotBin
$dir = Join-Path $GameDir 'assets\vegetacao_realista'
# Godot keeps the textures it already extracted from a glb: drop the old atlases so the new ones are used.
# The glb .import goes too: Godot skips a glb whose bytes did not change and would not extract again.
$pattern = if ($Only) { "${Only}_${Only}_*" } else { 'veg_*_veg_*' }
Get-ChildItem -Path $dir -Filter $pattern | Remove-Item -Force
$glbs = if ($Only) { "$Only.glb.import" } else { 'veg_*.glb.import' }
Get-ChildItem -Path $dir -Filter $glbs | Remove-Item -Force
$code = Invoke-Tool $godot @('--headless', '--path', $GameDir, '--import')
if ($code -ne 0) { Write-Host 'VEGETACAO FAILED (import)' -ForegroundColor Red; exit 1 }
foreach ($f in Get-ChildItem -Path (Join-Path $dir '*') -Include '*.png.import', '*.jpg.import') {
    $normal = if ($f.Name -like '*_normal.*.import') { '1' } else { '0' }
    $text = [IO.File]::ReadAllText($f.FullName)
    $text = $text -replace 'compress/mode=\d', 'compress/mode=2'
    # BC7 (high quality): the grayish wood keeps its hue (BC1 blocks drifted toward red, D-101).
    $text = $text -replace 'compress/high_quality=\w+', 'compress/high_quality=true'
    $text = $text -replace 'compress/normal_map=\d', "compress/normal_map=$normal"
    $text = $text -replace 'mipmaps/generate=\w+', 'mipmaps/generate=true'
    $text = $text -replace 'detect_3d/compress_to=\d', 'detect_3d/compress_to=0'
    [IO.File]::WriteAllText($f.FullName, $text)
}
$code = Invoke-Tool $godot @('--headless', '--path', $GameDir, '--import')
if ($code -ne 0) { Write-Host 'VEGETACAO FAILED (reimport)' -ForegroundColor Red; exit 1 }
Write-Host 'VEGETACAO OK' -ForegroundColor Green
exit 0
