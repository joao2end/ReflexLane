# D-162: pre-renders the Loja/Montagem thumbnails (game/assets/miniaturas/<id>.png + manifest.json)
# from the 3D models, with the real renderer on an invisible desktop (D-022), then imports them.
#   .\scripts\miniaturas.ps1            # every piece
#   .\scripts\miniaturas.ps1 -Only arco_longo
param(
    [string]$Only = ''
)
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$outDir = Join-Path $GameDir 'assets\miniaturas'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# Import first: new models (e.g. game/assets/itens/passivos/*.glb) must load in the generator.
$imp = @('--headless', '--path', $GameDir, '--import')
$code = Invoke-Tool $godot $imp

$user = @('--metricas=off', "--saida=$outDir")
if ($Only) { $user += "--so=$Only" }
$a = @('--audio-driver', 'Dummy', '--path', $GameDir, '--resolution', '256x256',
       'res://harness/miniaturas/gerar_miniaturas.tscn', '--') + $user
$code = Invoke-Hidden $godot $a 600
if ($code -ne 0) { Write-Host "Generator failed ($code)" -ForegroundColor Red; exit $code }

# Import (creates the .import files), then turn mipmaps on (clean at 64 px) and import again.
$code = Invoke-Tool $godot $imp
$changed = $false
Get-ChildItem $outDir -Filter '*.png.import' | ForEach-Object {
    $txt = [IO.File]::ReadAllText($_.FullName)
    if ($txt -match 'mipmaps/generate=false') {
        [IO.File]::WriteAllText($_.FullName, ($txt -replace 'mipmaps/generate=false', 'mipmaps/generate=true'))
        $changed = $true
    }
}
if ($changed) { $code = Invoke-Tool $godot $imp }
Write-Host "Thumbnails: $outDir"
exit $code
