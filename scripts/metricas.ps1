# D-150: summary of a performance metrics session written by the game (JSON Lines).
#   .\scripts\metricas.ps1                      # newest session in the player's metrics folder
#   .\scripts\metricas.ps1 -Path <file|folder>  # a given file, or the newest file of a folder
#   .\scripts\metricas.ps1 -Top 20              # more worst moments
#   .\scripts\metricas.ps1 -Json                # one JSON object on stdout (tests, tools)
#   .\scripts\metricas.ps1 -List                # the sessions of the folder
# Contract: game/tests/CONTRATO_metricas_d150.md ("scripts/metricas.ps1").
param(
    [string]$Path = '',
    [int]$Top = 10,
    [switch]$Json,
    [switch]$List
)
$ErrorActionPreference = 'Stop'
$FileRegex = '^\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}(_\d+)?\.jsonl$'
$Components = @('process', 'fisica', 'render_cpu', 'gpu')
$DrawCallsFactor = 1.5

if (-not $Path) { $Path = Join-Path $env:APPDATA 'Godot\app_userdata\Reflex Lane\logs\metricas' }
if (-not (Test-Path -LiteralPath $Path)) {
    Write-Host "Nada encontrado em $Path (o jogo grava ao jogar com a opcao de metricas ligada)."
    exit 1
}

function Get-SessionFiles([string]$dir) {
    @(Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Name -match $FileRegex } | Sort-Object Name)
}

if ((Get-Item -LiteralPath $Path).PSIsContainer) {
    $files = Get-SessionFiles $Path
    if ($List) {
        foreach ($f in $files) { Write-Host ("{0}  {1,10:N0} bytes" -f $f.Name, $f.Length) }
        Write-Host ("{0} sessoes em {1}" -f $files.Count, $Path)
        exit 0
    }
    if ($files.Count -eq 0) { Write-Host "Nenhuma sessao de metricas em $Path"; exit 1 }
    $file = $files[-1].FullName
} else {
    $file = (Get-Item -LiteralPath $Path).FullName
}

# --- read (lines that are not valid JSON, like a last line cut by a crash, are skipped) ---
$header = $null
$fim = $null
$intervals = New-Object System.Collections.ArrayList
$hitches = New-Object System.Collections.ArrayList
foreach ($line in [System.IO.File]::ReadAllLines($file, [System.Text.Encoding]::UTF8)) {
    $t = $line.Trim()
    if ($t -eq '') { continue }
    try { $o = $t | ConvertFrom-Json } catch { continue }
    if ($null -eq $o -or $null -eq $o.tipo) { continue }
    switch ([string]$o.tipo) {
        'sessao' { if ($null -eq $header) { $header = $o } }
        'intervalo' { [void]$intervals.Add($o) }
        'engasgo' { [void]$hitches.Add($o) }
        'fim' { $fim = $o }
    }
}

function Num($v) { if ($null -eq $v) { return 0.0 } return [double]$v }

# --- totals ---
$dur = 0.0; $frames = 0.0; $above33 = 0; $above50 = 0; $hitchCount = 0
$weighted = @{}
foreach ($c in $Components + @('draw_calls')) { $weighted[$c] = 0.0 }
$p99s = New-Object System.Collections.ArrayList
foreach ($iv in $intervals) {
    $q = Num $iv.quadros
    $dur += Num $iv.dur_s
    $frames += $q
    $above33 += [int](Num $iv.acima_33)
    $above50 += [int](Num $iv.acima_50)
    $hitchCount += [int](Num $iv.engasgos)
    [void]$p99s.Add((Num $iv.ft_p99_ms))
    foreach ($c in $Components) { $weighted[$c] += (Num $iv.("{0}_media_ms" -f $c)) * $q }
    $weighted['draw_calls'] += (Num $iv.draw_calls_media) * $q
}
$mean = @{}
foreach ($k in $weighted.Keys) { $mean[$k] = if ($frames -gt 0) { $weighted[$k] / $frames } else { 0.0 } }
$sortedP99 = @($p99s | Sort-Object)
$p99Worst = if ($sortedP99.Count -gt 0) { [double]$sortedP99[-1] } else { 0.0 }
$p99Median = 0.0
if ($sortedP99.Count -gt 0) {
    $idx = [int][math]::Ceiling(0.5 * $sortedP99.Count) - 1
    if ($idx -lt 0) { $idx = 0 }
    $p99Median = [double]$sortedP99[$idx]
}
$fps = if ($dur -gt 0) { $frames / $dur } else { 0.0 }
$perMin = if ($dur -gt 0) { $hitchCount / ($dur / 60.0) } else { 0.0 }

# --- worst moments ---
$worst = New-Object System.Collections.ArrayList
foreach ($h in @($hitches | Sort-Object -Property @{ Expression = { Num $_.ft_ms }; Descending = $true } | Select-Object -First $Top)) {
    $best = $Components[0]; $bestExcess = [double]::NegativeInfinity
    foreach ($c in $Components) {
        $excess = (Num $h.("{0}_ms" -f $c)) - $mean[$c]
        if ($excess -gt $bestExcess) { $bestExcess = $excess; $best = $c }
    }
    $clues = New-Object System.Collections.ArrayList
    if ((Num $h.pipelines) -gt 0) { [void]$clues.Add('compilacao_pipeline') }
    if ($null -ne $h.contadores -and ((Num $h.contadores.chunks_ativados) + (Num $h.contadores.chunks_montados)) -gt 0) {
        [void]$clues.Add('chunks')
    }
    foreach ($ev in @($h.eventos)) { if ($null -ne $ev) { [void]$clues.Add(('evento:{0}' -f $ev.tipo)) } }
    if ((Num $h.draw_calls) -gt $DrawCallsFactor * $mean['draw_calls']) { [void]$clues.Add('draw_calls') }
    [void]$worst.Add([ordered]@{
        t_s = Num $h.t_s; ft_ms = Num $h.ft_ms; maior_componente = $best; pistas = $clues; ctx = $h.ctx
    })
}
$worstIv = New-Object System.Collections.ArrayList
foreach ($iv in @($intervals | Sort-Object -Property @{ Expression = { Num $_.ft_p99_ms }; Descending = $true } | Select-Object -First 5)) {
    [void]$worstIv.Add([ordered]@{ t_s = Num $iv.t_s; ft_p99_ms = Num $iv.ft_p99_ms; ft_max_ms = Num $iv.ft_max_ms; ctx = $iv.ctx })
}

$m = if ($null -ne $header) { $header.maquina } else { $null }
$summary = [ordered]@{
    arquivo = $file
    maquina = [ordered]@{
        cpu = if ($m) { [string]$m.cpu } else { '' }
        gpu = if ($m) { [string]$m.gpu } else { '' }
        nucleos = if ($m) { Num $m.nucleos } else { 0 }
    }
    vsync = if ($header) { [string]$header.vsync } else { '' }
    max_fps = if ($header) { Num $header.max_fps } else { 0 }
    duracao_s = $dur
    quadros = $frames
    fps_media = $fps
    ft_p99_pior_ms = $p99Worst
    ft_p99_mediana_ms = $p99Median
    acima_33 = $above33
    acima_50 = $above50
    engasgos = $hitchCount
    engasgos_por_min = $perMin
    encerrada = ($null -ne $fim)
    piores = $worst
    piores_intervalos = $worstIv
}

if ($Json) {
    $summary | ConvertTo-Json -Depth 8
    exit 0
}

function CtxText($ctx) {
    if ($null -eq $ctx) { return '' }
    return ('fase {0} {1} inimigos {2} hora {3}' -f $ctx.fase, $ctx.submodo, $ctx.inimigos, $ctx.hora_do_dia)
}

Write-Host "Sessao: $file"
if ($header) {
    Write-Host ("Jogo {0} ({1})  Godot {2}  inicio {3}" -f $header.versao, $header.commit, $header.godot, $header.inicio)
    Write-Host ("CPU: {0} ({1} nucleos)  GPU: {2}" -f $summary.maquina.cpu, $summary.maquina.nucleos, $summary.maquina.gpu)
    Write-Host ("VSync: {0}  limite de FPS: {1}" -f $summary.vsync, $summary.max_fps)
}
Write-Host ("Duracao {0:N1} s  quadros {1}  FPS medio {2:N1}" -f $dur, $frames, $fps)
Write-Host ("p99 do quadro: pior {0:N1} ms  mediana {1:N1} ms" -f $p99Worst, $p99Median)
Write-Host ("Quadros acima de 33 ms: {0}  acima de 50 ms: {1}  engasgos: {2} ({3:N1} por minuto)" -f $above33, $above50, $hitchCount, $perMin)
Write-Host ("Media por quadro: process {0:N2} ms  fisica {1:N2} ms  render cpu {2:N2} ms  gpu {3:N2} ms  draw calls {4:N0}" -f `
    $mean['process'], $mean['fisica'], $mean['render_cpu'], $mean['gpu'], $mean['draw_calls'])
if (-not $summary.encerrada) { Write-Host 'Sessao sem linha de fim (jogo fechado de forma abrupta ou ainda aberto).' }
Write-Host ''
Write-Host ("Piores engasgos (ate {0}):" -f $Top)
foreach ($w in $worst) {
    Write-Host ("  t {0,8:N2} s  {1,7:N1} ms  maior: {2,-10}  pistas: {3}  [{4}]" -f $w.t_s, $w.ft_ms, $w.maior_componente, (($w.pistas) -join ','), (CtxText $w.ctx))
}
Write-Host ''
Write-Host 'Piores intervalos (p99):'
foreach ($w in $worstIv) {
    Write-Host ("  t {0,8:N2} s  p99 {1,7:N1} ms  max {2,7:N1} ms  [{3}]" -f $w.t_s, $w.ft_p99_ms, $w.ft_max_ms, (CtxText $w.ctx))
}
exit 0
