# Weapon/item pipeline (D-120): Blender headless runs art/blender/itens.py
#   Medieval Weapons FBX + Fantasy Props MegaKit glTF (Quaternius) + Kenney Tower Defense Kit
#   -> game/assets/armas/*.glb, game/assets/itens/*.glb + game/assets/armas/manifest.json
#   .\scripts\itens.ps1                     # all models
#   .\scripts\itens.ps1 -Only bow_wooden    # one model (keeps the other manifest entries)
# The packs are extracted (not in git) under art/vendor/quaternius/<pack>/pacote; see the LEIA-ME.
# Afterwards run a headless Godot --import so the .glb get their .import files.
param([string]$Only = '')
. "$PSScriptRoot\_env.ps1"
$blender = Get-BlenderBin
$a = @('-b', '--factory-startup', '--python-exit-code', '1', '-P', (Join-Path $Root 'art\blender\itens.py'), '--')
if ($Only) { $a += @('--only', $Only) }
$ErrorActionPreference = 'Continue'
$code = Invoke-Tool $blender $a
if ($code -ne 0) { Write-Host "ITENS FAILED" -ForegroundColor Red; exit 1 }
Write-Host "ITENS OK" -ForegroundColor Green
exit 0
