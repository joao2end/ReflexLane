# Runs one scenario.
#   .\scripts\scenario.ps1 -Name harness/smoke_basico           # headless (no window)
#   .\scripts\scenario.ps1 -Name kiting/x -Watch                # renders in background, saves "shot" steps
#   .\scripts\scenario.ps1 -Name kiting/x -Watch -Visible       # opens a visible window (only when the user asks)
param([Parameter(Mandatory = $true)][string]$Name, [switch]$Watch, [switch]$Visible)
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$shots = New-OutDir ("scenarios\" + ($Name -replace '/', '_'))
$log = Join-Path (New-OutDir 'logs') (($Name -replace '/', '_') + '.jsonl')
$a = @()
if (-not $Watch) { $a += '--headless' }
$a += @('--fixed-fps', '60', '--path', $GameDir, 'res://harness/scenario/scenario_player.tscn', '--',
        "--scenario=res://tests/scenarios/$Name.json", "--shots=$shots", "--log-out=$log", '--metricas=off')
$code = if ($Watch -and -not $Visible) { Invoke-Hidden $godot $a } else { Invoke-Tool $godot $a }
Write-Host "Log: $log  Shots: $shots"
exit $code

