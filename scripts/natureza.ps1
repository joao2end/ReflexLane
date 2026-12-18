# Nature pipelines (D-084, D-101, D-119): Blender headless runs
#   art/blender/natureza.py         Ultimate Nature FBX (art/vendor/quaternius/nature/fbx) -> game/assets/natureza/*.glb
#   art/blender/natureza_kenney.py  Nature Kit GLB (art/vendor/kenney3d/nature-kit)       -> game/assets/natureza_kenney/*.glb
# each with its manifest.json (look "clareira", estilo A of D-125).
#   .\scripts\natureza.ps1                       # both packs, all models
#   .\scripts\natureza.ps1 -Pack kenney          # only the Kenney pack
#   .\scripts\natureza.ps1 -Pack quaternius -Only Rock_1   # one model (keeps the other manifest entries)
# Afterwards run a headless Godot --import so the .glb get their .import files.
param([ValidateSet('all', 'quaternius', 'kenney')][string]$Pack = 'all', [string]$Only = '')
. "$PSScriptRoot\_env.ps1"
$blender = Get-BlenderBin
$scripts = @()
if ($Pack -eq 'all' -or $Pack -eq 'quaternius') { $scripts += 'natureza.py' }
if ($Pack -eq 'all' -or $Pack -eq 'kenney') { $scripts += 'natureza_kenney.py' }
# Blender writes warnings to stderr: do not let them stop the script (exit code decides).
$ErrorActionPreference = 'Continue'
foreach ($s in $scripts) {
    $a = @('-b', '--factory-startup', '--python-exit-code', '1', '-P', (Join-Path $Root "art\blender\$s"), '--')
    if ($Only) { $a += @('--only', $Only) }
    $code = Invoke-Tool $blender $a
    if ($code -ne 0) { Write-Host "NATUREZA FAILED ($s)" -ForegroundColor Red; exit 1 }
}
Write-Host "NATUREZA OK ($($scripts -join ', '))" -ForegroundColor Green
exit 0
