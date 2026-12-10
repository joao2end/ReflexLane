# Visual regression: renders each case in scripts/visual-cases.json and compares with golden/<name>.png.
#   .\scripts\visual.ps1                  # compare (exit 1 on regression)
#   .\scripts\visual.ps1 -Approve -Case x # accept current render as the new golden (needs the user's ok)
param([switch]$Approve, [string]$Case = '')
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$cfg = Get-Content (Join-Path $PSScriptRoot 'visual-cases.json') -Raw | ConvertFrom-Json
$goldenDir = Join-Path $Root 'golden'
New-Item -ItemType Directory -Force -Path $goldenDir | Out-Null
$diffDir = New-OutDir 'visual'
$failed = @()
foreach ($c in $cfg.cases) {
    if ($Case -and $c.name -ne $Case) { continue }
    $shotArgs = @{ Name = "visual_$($c.name)"; Scene = $c.scene; Frames = [int]$c.frames }
    if ($c.asset) { $shotArgs.Asset = $c.asset }
    if ($c.anim) { $shotArgs.Anim = $c.anim }
    & "$PSScriptRoot\shot.ps1" @shotArgs | Out-Null
    $actual = Join-Path $OutDir "shots\visual_$($c.name).png"
    $golden = Join-Path $goldenDir "$($c.name).png"
    if ($Approve) {
        Copy-Item $actual $golden -Force
        Write-Host "APPROVED golden: $golden" -ForegroundColor Yellow
        continue
    }
    if (-not (Test-Path $golden)) {
        Write-Host "NO GOLDEN for $($c.name): review out\shots\visual_$($c.name).png and approve with -Approve -Case $($c.name)" -ForegroundColor Yellow
        $failed += $c.name
        continue
    }
    $diff = Join-Path $diffDir "$($c.name)_diff.png"
    $code = Invoke-Tool $godot @('--headless', '--path', $GameDir, '-s', 'res://harness/tools/img_diff.gd', '--',
        $actual, $golden, $diff, "$($cfg.max_changed_pct)", "$($cfg.pixel_threshold)")
    if ($code -ne 0) { $failed += $c.name }
}
if ($failed.Count -gt 0) { Write-Host "VISUAL FAILED: $($failed -join ', ') (diffs in out\visual)" -ForegroundColor Red; exit 1 }
Write-Host 'VISUAL OK' -ForegroundColor Green
exit 0
