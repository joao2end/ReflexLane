# Fails if tests or golden images changed since the tester locked them (tests.lock.json).
. "$PSScriptRoot\_env.ps1"
$lockPath = Join-Path $Root 'tests.lock.json'
if (-not (Test-Path $lockPath)) { Write-Host 'GUARD: no tests.lock.json; the tester must run scripts\tests-lock.ps1' -ForegroundColor Red; exit 1 }
$lock = Get-Content $lockPath -Raw | ConvertFrom-Json
$current = @{}
foreach ($dir in @((Join-Path $GameDir 'tests'), (Join-Path $Root 'golden'))) {
    if (-not (Test-Path $dir)) { continue }
    Get-ChildItem $dir -Recurse -File | Where-Object { $_.Extension -ne '.import' -and $_.Extension -ne '.uid' } | ForEach-Object {
        $current[$_.FullName.Substring($Root.Length + 1).Replace('\', '/')] = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
    }
}
$problems = @()
foreach ($p in $lock.files.PSObject.Properties) {
    if (-not $current.ContainsKey($p.Name)) { $problems += "removed: $($p.Name)" }
    elseif ($current[$p.Name] -ne $p.Value) { $problems += "changed: $($p.Name)" }
}
foreach ($k in $current.Keys) { if (-not $lock.files.PSObject.Properties[$k]) { $problems += "added without lock: $k" } }
if ($problems.Count -gt 0) {
    $problems | ForEach-Object { Write-Host "GUARD: $_" -ForegroundColor Red }
    Write-Host "Tests changed after the lock by $($lock.locked_by). Only the tester agent may change tests and re-lock." -ForegroundColor Red
    exit 1
}
Write-Host "GUARD OK ($($lock.files.PSObject.Properties.Count) files, locked by $($lock.locked_by) at $($lock.locked_at))" -ForegroundColor Green
exit 0
