# Test lock (separation of roles). ONLY the tester agent runs this, after writing tests.
# Records a SHA-256 of every file under game/tests and golden/ in tests.lock.json.
# scripts/tests-guard.ps1 fails if anything changed afterwards (e.g. the implementer
# edited a test to make it pass).
param([string]$By = 'rl-testador', [string]$Item = '')
. "$PSScriptRoot\_env.ps1"
$entries = [ordered]@{}
foreach ($dir in @((Join-Path $GameDir 'tests'), (Join-Path $Root 'golden'))) {
    if (-not (Test-Path $dir)) { continue }
    Get-ChildItem $dir -Recurse -File | Where-Object { $_.Extension -ne '.import' -and $_.Extension -ne '.uid' } | Sort-Object FullName | ForEach-Object {
        $rel = $_.FullName.Substring($Root.Length + 1).Replace('\', '/')
        $entries[$rel] = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
    }
}
$lock = [ordered]@{ locked_by = $By; item = $Item; locked_at = (Get-Date).ToString('s'); files = $entries }
$json = $lock | ConvertTo-Json -Depth 4
[IO.File]::WriteAllText((Join-Path $Root 'tests.lock.json'), $json, (New-Object Text.UTF8Encoding $false))
Write-Host "Locked $($entries.Count) test files (by $By)."
