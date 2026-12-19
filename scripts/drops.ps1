# D-163 drop models and symbols: Blender headless runs art/blender/drops.py
#   -> game/assets/itens/{bota_alada_velocidade,adaga_ataque,ampulheta_recarga,livro_tomo,pedestal_quedas}.glb,
#      game/assets/itens_partida/<id>.glb (20 items), game/assets/simbolos/<id>.png (27 symbols)
#      and game/assets/itens/drops_manifest.json.
#   .\scripts\drops.ps1                  # everything
#   .\scripts\drops.ps1 -Only adaga_ataque
#   .\scripts\drops.ps1 -SymbolsOnly
# Needs the Poly Haven photos in art/vendor/polyhaven and (bolsa_de_couro) game/assets/itens/bolsa.glb.
# Afterwards run a headless Godot --import so the new files get their .import files.
param([string]$Only = '', [switch]$SymbolsOnly)
. "$PSScriptRoot\_env.ps1"
$blender = Get-BlenderBin
$a = @('-b', '--factory-startup', '--python-exit-code', '1', '-P', (Join-Path $Root 'art\blender\drops.py'), '--')
if ($Only) { $a += @('--only', $Only) }
if ($SymbolsOnly) { $a += '--symbols-only' }
$ErrorActionPreference = 'Continue'
$code = Invoke-Tool $blender $a
if ($code -ne 0) { Write-Host "DROPS FAILED" -ForegroundColor Red; exit 1 }
Write-Host "DROPS OK" -ForegroundColor Green
exit 0
