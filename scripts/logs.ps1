# Reads the structured game log (JSONL).
#   .\scripts\logs.ps1                       # latest session log (user://logs/latest.jsonl)
#   .\scripts\logs.ps1 -Path out\logs\x.jsonl -Cat combat -Level warn -Tail 50
#   .\scripts\logs.ps1 -Follow               # live tail while the game runs
param([string]$Path = '', [string]$Cat = '', [string]$Ev = '', [string]$Level = '', [int]$Tail = 200, [switch]$Follow)
. "$PSScriptRoot\_env.ps1"
if (-not $Path) { $Path = Join-Path $env:APPDATA 'Godot\app_userdata\Reflex Lane\logs\latest.jsonl' }
if (-not (Test-Path $Path)) { Write-Host "No log at $Path"; exit 1 }
$filter = {
    param($line)
    try { $e = $line | ConvertFrom-Json } catch { return }
    if ($Cat -and $e.cat -ne $Cat) { return }
    if ($Ev -and $e.ev -ne $Ev) { return }
    if ($Level -and $e.lvl -ne $Level) { return }
    "{0,8} f{1,-6} {2,-5} {3}/{4} {5}" -f $e.t_ms, $e.frame, $e.lvl, $e.cat, $e.ev, ($e.data | ConvertTo-Json -Compress -Depth 5)
}
if ($Follow) { Get-Content $Path -Tail $Tail -Wait | ForEach-Object { & $filter $_ } }
else { Get-Content $Path -Tail $Tail | ForEach-Object { & $filter $_ } }
