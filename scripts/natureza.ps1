# Nature pipeline (D-084, D-101): Blender headless runs art/blender/natureza.py
#   Ultimate Nature FBX (art/vendor/quaternius/nature/fbx) -> game/assets/natureza/*.glb + manifest.json
#   .\scripts\natureza.ps1              # all models
#   .\scripts\natureza.ps1 -Only Rock_1 # one model (keeps the other manifest entries)
# Afterwards run a headless Godot --import so the .glb get their .import files.
param([string]$Only = '')
. "$PSScriptRoot\_env.ps1"
$blender = Get-BlenderBin
$a = @('-b', '--factory-startup', '--python-exit-code', '1', '-P', (Join-Path $Root 'art\blender\natureza.py'), '--')
if ($Only) { $a += @('--only', $Only) }
# Blender writes warnings to stderr: do not let them stop the script (exit code decides).
$ErrorActionPreference = 'Continue'
$code = Invoke-Tool $blender $a
if ($code -ne 0) { Write-Host "NATUREZA FAILED" -ForegroundColor Red; exit 1 }
Write-Host "NATUREZA OK" -ForegroundColor Green
exit 0
