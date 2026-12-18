# Deterministic screenshot through Godot Movie Maker (fixed fps).
# Result: out/shots/<Name>.png (last rendered frame).
#   .\scripts\shot.ps1 -Name smoke
#   .\scripts\shot.ps1 -Name calibracao -Asset calibracao -Anim attack -Frames 40
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [string]$Scene = 'res://harness/scenes/smoke.tscn',
    [string]$Asset = '',
    [string]$Anim = '',
    [int]$Frames = 60,
    [string]$Resolution = '1280x720',
    [string[]]$ExtraArgs = @(),
    [switch]$Visible
)
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$dir = New-OutDir 'shots'
$tmp = Join-Path $dir "_$Name"
if (Test-Path $tmp) { Remove-Item -Recurse -Force $tmp }
New-Item -ItemType Directory -Path $tmp | Out-Null

$user = @() + $ExtraArgs + @('--metricas=off')  # D-150: captures never fill the player metrics folder
if ($Asset) { $user += "--asset=res://assets/models/$Asset.glb" }
if ($Anim) { $user += "--anim=$Anim" }

$a = @('--audio-driver', 'Dummy', '--path', $GameDir, '--resolution', $Resolution, '--fixed-fps', '30', '--disable-vsync',
       '--write-movie', (Join-Path $tmp 'frame.png'), '--quit-after', "$Frames", $Scene)
if ($user.Count -gt 0) { $a += '--'; $a += $user }
$code = if ($Visible) { Invoke-Tool $godot $a } else { Invoke-Hidden $godot $a }
$last = Get-ChildItem $tmp -Filter 'frame*.png' | Sort-Object Name | Select-Object -Last 1
if (-not $last) { Write-Host 'No frame written' -ForegroundColor Red; exit 1 }
$final = Join-Path $dir "$Name.png"
Copy-Item $last.FullName $final -Force
Remove-Item -Recurse -Force $tmp
Write-Host "Screenshot: $final"
exit 0

