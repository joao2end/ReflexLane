# Static guardrails for game code (game/src). Exit 1 on violation.
# Rules (see playbook/godot.md):
#   - no Color literals outside game/data (use Palette)
#   - no raw key checks (use Input Map actions from Rules)
#   - no hardcoded match length / enemy cap (use Rules)
#   - no get_node / find_child inside _process / _physics_process bodies (cache with @onready)
#   - every .gd parses (godot --check-only)
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$src = Join-Path $GameDir 'src'
$violations = @()
if (Test-Path $src) {
    $files = Get-ChildItem $src -Recurse -Filter '*.gd'
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($Root.Length + 1)
        $lines = Get-Content $f.FullName
        $inLoop = $false
        for ($i = 0; $i -lt $lines.Count; $i++) {
            $l = $lines[$i]
            $code = ($l -split '#')[0]
            if ($code -match '\bColor\s*\(' ) { $violations += "${rel}:$($i+1) Color literal; use Palette.*" }
            if ($code -match 'is_key_pressed|KEY_[A-Z]\b|MOUSE_BUTTON_(LEFT|RIGHT)') { $violations += "${rel}:$($i+1) raw key/mouse; use Input Map actions" }
            if ($code -match '\b300(\.0)?\b|\bMAX_ENEMIES\s*=') { $violations += "${rel}:$($i+1) magic number for a decided rule; use Rules.*" }
            if ($code -match '^func\s+_(physics_)?process') { $inLoop = $true; continue }
            if ($code -match '^func\s') { $inLoop = $false }
            if ($inLoop -and $code -match '\b(get_node|find_child|find_children|get_tree\(\)\.get_nodes_in_group)\s*\(') {
                $violations += "${rel}:$($i+1) node lookup inside per-frame function; cache it"
            }
        }
    }
    foreach ($f in $files) {
        $res = 'res://' + $f.FullName.Substring($GameDir.Length + 1).Replace('\', '/')
        & $godot --headless --path $GameDir --check-only -s $res 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { $violations += "$res does not parse (run: godot --check-only -s $res)" }
    }
}
if ($violations.Count -gt 0) { $violations | ForEach-Object { Write-Host "LINT: $_" -ForegroundColor Red }; exit 1 }
Write-Host 'LINT OK' -ForegroundColor Green
exit 0
