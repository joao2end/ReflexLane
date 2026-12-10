# Full verification gate. Run before marking any backlog item done.
#   .\scripts\check.ps1            # guard + lint + tests + visual + perf
#   .\scripts\check.ps1 -Fast      # guard + lint + tests (no window needed)
param([switch]$Fast, [switch]$SkipGuard)
. "$PSScriptRoot\_env.ps1"
$steps = @()
if (-not $SkipGuard) { $steps += @{ n = 'guard'; s = 'tests-guard.ps1'; a = @{} } }
$steps += @{ n = 'lint'; s = 'lint.ps1'; a = @{} }
$steps += @{ n = 'tests'; s = 'test.ps1'; a = @{} }
if (-not $Fast) {
    $steps += @{ n = 'visual'; s = 'visual.ps1'; a = @{} }
    $steps += @{ n = 'perf'; s = 'perf.ps1'; a = @{} }
}
$results = @()
foreach ($st in $steps) {
    Write-Host "=== $($st.n) ===" -ForegroundColor Cyan
    $p = $st.a
    & (Join-Path $PSScriptRoot $st.s) @p
    $results += [pscustomobject]@{ step = $st.n; ok = ($LASTEXITCODE -eq 0) }
}
$report = Join-Path (New-OutDir 'check') 'last.json'
$results | ConvertTo-Json | Set-Content -Encoding UTF8 $report
Write-Host ''
$results | ForEach-Object { Write-Host ("{0,-8} {1}" -f $_.step, $(if ($_.ok) { 'OK' } else { 'FAIL' })) -ForegroundColor $(if ($_.ok) { 'Green' } else { 'Red' }) }
if ($results.ok -contains $false) { exit 1 }
exit 0
