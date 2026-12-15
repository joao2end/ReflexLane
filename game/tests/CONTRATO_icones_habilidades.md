# Contrato: icones das habilidades na barra (D-121)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita os testes; se algo contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-121** (icone por habilidade na barra, original, paleta B, legivel em 64 px, escurecimento da recarga por cima, armaduras da D-116 usam o mesmo sistema por id em dados), D-044 (barra), D-104 (paleta B), D-116 (armaduras trazem `slot_names`/ids proprios), D-002 (sem alocacao por frame), D-013 (arte original).

Testes: `tests/hud/test_icones_dados.gd` (dados e pixels) e `tests/hud/test_icones_barra.gd` (nos do slot, recarga, troca de kit, alocacao). Rodar: `.\scripts\test.ps1 -Dir res://tests/hud/`.

## Ids de habilidade (kit de hoje, Traje da Mare)

| Slot | id | Nome |
| --- | --- | --- |
| q | `deslize` | Deslize |
| w | `correnteza` | Correnteza |
| e | `escudo_mare` | Escudo da Mare |
| r | `hora_cheia` | Hora da Cheia |
| d | `flash` | Flash |
| f | `curar` | Curar |

O id e da **habilidade**, nao da tecla: uma armadura da D-116 que troca o Q passa outro id (ex.: `rajada`) e ganha outro icone sem mexer no codigo da barra.

## Dados: `res://data/icones_habilidades.tres`

Recurso com o script `res://src/core/ability_icons.gd` (`class_name AbilityIcons`, `extends Resource`):

| Membro | Regra |
| --- | --- |
| `icons: Dictionary` | id (String) -> caminho `res://assets/ui/icones/<arquivo>.svg` ou `.png`. Contem os 6 ids acima; todo caminho existe; arquivos distintos. |
| `fallback: String` | caminho do icone generico (em `res://assets/ui/icones/`, svg ou png); existe. |
| `get_path_for(id: String) -> String` | caminho do id, ou `fallback` se o id e desconhecido/vazio. |
| `get_texture(id: String) -> Texture2D` | textura do id (ou do fallback); **nunca** `null`, sem erro/aviso; a mesma instancia a cada chamada (cache, sem recarregar por frame). |

Texturas: arquivos originais do projeto (SVG ou PNG) em `game/assets/ui/icones/`, sem pacote baixado. Um icone por id mais o generico (precisam de `.import` para o `load` funcionar).

## Imagem de cada icone (medida em 64x64, apos `Image.resize`)

- Cobertura de alfa (pixels com a > 0,1): entre **15% e 85%**.
- Distinto de cada outro icone (inclui o generico): diferenca media absoluta por pixel (RGBA, 0..1) **> 0,04**.
- Paleta B: dos pixels quase opacos (a >= 0,9), ao menos **70%** ficam a <= 0,15 (distancia RGB) de alguma cor de `Palette.ALL` (cores chapadas da paleta; evitar gradientes que fujam dela).

## Slot (`AbilitySlot`) e barra (`AbilityHud`)

- Cada slot tem o filho **`Icone`** (`TextureRect`), com `texture` nao nula (a dos dados), `mouse_filter` IGNORE, visivel, inteiro dentro do slot, sem cobrir o rotulo da tecla nem o do nome.
- `slot.get_ability_id() -> String` (ids da tabela; `AbilityHud.SLOTS` ganha o id como 4o campo).
- `slot.set_ability(id: String, title: String, icons: AbilityIcons = null)`: troca id, nome e icone (`icons` opcional substitui o recurso de dados so naquele slot). Id desconhecido ou vazio -> icone do `fallback`, sem erro.
- Escurecimento da recarga: o `ColorRect` filho **`Recarga`** (o overlay de hoje, so renomeado) fica **depois** de `Icone` na ordem dos irmaos (desenha por cima), com alfa > 0 na cor e intersecta o retangulo do icone. Pronto: `anchor_bottom == 0`. Em recarga: `anchor_bottom == get_cooldown_ratio()`. Ao voltar a ficar pronto, volta a 0.
- Sem alocacao por frame: 300 chamadas sincronas de `slot._process` com a habilidade em recarga nao mudam `Performance.OBJECT_COUNT` e mantem a mesma instancia em `Icone.texture`.
