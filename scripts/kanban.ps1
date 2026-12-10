# Moves (or creates) a card on the Reflex Lane Kanban (GitHub Project, D-057).
# Usage: .\scripts\kanban.ps1 -Title "Nome da tarefa" -Stage Testes [-Body "detalhes"]
# Stages: AFazer | Testes | Implementando | AguardandoDecisao | Feito
# Needs: gh logged in as the project owner with the "project" scope.
param(
    [Parameter(Mandatory = $true)][string]$Title,
    [Parameter(Mandatory = $true)][ValidateSet('AFazer', 'Testes', 'Implementando', 'AguardandoDecisao', 'Feito')][string]$Stage,
    [string]$Body = ''
)
$ErrorActionPreference = 'Stop'
# gh prints UTF-8; read it as UTF-8 so accented titles match.
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$Owner = 'joao2end'
$Number = 2
$ProjectId = 'PVT_kwHODr57w84BvZPr'
$FieldId = 'PVTSSF_lAHODr57w84BvZPrzhtZoB0'
$StatusFieldId = 'PVTSSF_lAHODr57w84BvZPrzhtZn7w'
$StatusOptions = @{
    'AFazer' = 'f75ad846'; 'Testes' = '47fc9ee4'; 'Implementando' = '47fc9ee4';
    'AguardandoDecisao' = 'f75ad846'; 'Feito' = '98236657'
}
$Options = @{
    'AFazer' = 'a8ed676f'; 'Testes' = '385390cd'; 'Implementando' = 'fc654a4c';
    'AguardandoDecisao' = 'ed028a66'; 'Feito' = '20217dbf'
}

$json = gh project item-list $Number --owner $Owner --format json --limit 500 | Out-String
$items = ($json | ConvertFrom-Json).items
$item = $items | Where-Object { $_.title -eq $Title } | Select-Object -First 1
if ($null -eq $item) {
    if (-not $Body) { $Body = $Title }
    $created = gh project item-create $Number --owner $Owner --title $Title --body $Body --format json | Out-String | ConvertFrom-Json
    $id = $created.id
    Write-Host "KANBAN: criado '$Title'"
} else {
    $id = $item.id
}
gh project item-edit --id $id --project-id $ProjectId --field-id $FieldId --single-select-option-id $Options[$Stage] | Out-Null
gh project item-edit --id $id --project-id $ProjectId --field-id $StatusFieldId --single-select-option-id $StatusOptions[$Stage] | Out-Null
Write-Host "KANBAN: '$Title' -> $Stage"
