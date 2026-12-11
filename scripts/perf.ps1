# Measures performance in a real window and checks scripts/perf-budget.json.
# Report: out/perf/<Name>.json. Exit 1 if any budget is exceeded.
#   .\scripts\perf.ps1 -Name reflexo_<id> -Scene res://src/modes/reflexo/reflexo_mode.tscn -Arena <id>
param(
    [string]$Name = 'smoke',
    [string]$Scene = 'res://harness/scenes/smoke.tscn',
    [int]$Stress = 25,
    [int]$Seconds = 15,
    [string]$Resolution = '1920x1080',
    [string]$Arena = '',
    [switch]$Visible
)
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$dir = New-OutDir 'perf'
$report = Join-Path $dir "$Name.json"
if (Test-Path $report) { Remove-Item $report }

$a = @('--audio-driver', 'Dummy', '--path', $GameDir, '--resolution', $Resolution, '--disable-vsync', $Scene, '--',
       "--perf-out=$report", "--perf-seconds=$Seconds", "--stress=$Stress")
# Reflexo arena (D-061): -Arena <id> passes --arena=<id> to the game.
if ($Arena) { $a += "--arena=$Arena" }
if ($Visible) { Invoke-Tool $godot $a | Out-Null } else { Invoke-Hidden $godot $a | Out-Null }
if (-not (Test-Path $report)) { Write-Host 'No perf report written' -ForegroundColor Red; exit 1 }

$r = Get-Content $report -Raw | ConvertFrom-Json
$b = Get-Content (Join-Path $PSScriptRoot 'perf-budget.json') -Raw | ConvertFrom-Json
$fail = @()
if ($r.fps_avg -lt $b.fps_avg_min) { $fail += "fps_avg $([math]::Round($r.fps_avg,1)) < $($b.fps_avg_min)" }
if ($r.frame_ms_p99 -gt $b.frame_ms_p99_max) { $fail += "frame_ms_p99 $([math]::Round($r.frame_ms_p99,2)) > $($b.frame_ms_p99_max)" }
if ($r.frame_ms_max -gt $b.frame_ms_max_max) { $fail += "frame_ms_max $([math]::Round($r.frame_ms_max,2)) > $($b.frame_ms_max_max)" }
if ($r.draw_calls_max -gt $b.draw_calls_max) { $fail += "draw_calls_max $($r.draw_calls_max) > $($b.draw_calls_max)" }
if ($r.input_latency_samples -gt 0 -and $r.input_latency_frames_p95 -gt $b.input_latency_frames_p95_max) {
    $fail += "input_latency_frames_p95 $($r.input_latency_frames_p95) > $($b.input_latency_frames_p95_max)"
}
Write-Host ("PERF fps_avg={0:N0} p50={1:N2}ms p99={2:N2}ms max={3:N2}ms draws_max={4} latency_p95={5}f" -f `
    $r.fps_avg, $r.frame_ms_p50, $r.frame_ms_p99, $r.frame_ms_max, $r.draw_calls_max, $r.input_latency_frames_p95)
if ($fail.Count -gt 0) { $fail | ForEach-Object { Write-Host "PERF FAIL: $_" -ForegroundColor Red }; exit 1 }
Write-Host 'PERF OK' -ForegroundColor Green
exit 0

