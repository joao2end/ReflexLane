# Contrato — D-137: HUD mais moderno e limpo, na estética do estilo A

Decisão: `docs/decisoes.md` D-137 (+ Complemento de 2026-12-18: ícones das habilidades em tons de
verde, combinando com a heroína). Prévia aprovada pelo usuário em 2026-12-18 na versão com ícones
verdes: branch `d137/hud-previa`, commit `fbe5776`
(`game/harness/scenes/d137_hud_previa.gd` + `d137_hud_previa_desenho.gd`). A prévia é só referência
visual: os testes travam o HUD do **jogo real** (`res://src/modes/kiting/kiting_mode.tscn`).

Testes:
- `game/tests/hud/test_hud_d137.gd` (novo, 20 testes)
- `game/tests/_support/hud_d137.gd` (apoio: paleta aprovada, regra do neon, rampa verde, silhueta, contraste)
- Ajustados pela D-137 (o comportamento antigo contradiz a decisão nova):
  - `game/tests/hud/test_icones_barra.gd`: o ícone do slot é a versão **verde** do ícone dos dados
    (mesma silhueta), não mais o mesmo objeto de textura; a recarga é uma varredura radial
    (`Recarga` = `TextureProgressBar`), não mais o `ColorRect` que descia; o nome não aparece no slot.
  - `game/tests/progressao/test_progresso_nivel_d136.gd`: o texto do topo vem do painel `HudTopo`
    (fase, tempo, nível), sem exigir "Acertos".
  - `game/tests/ui/test_ui_escala.gd`: o HUD de habilidades mostra ao menos as 6 teclas (a dica sai
    da tela e os nomes saíram dos slots).

## Paleta em dados

`game/data/hud_tema.tres` — um `Resource` (script sugerido `res://src/ui/hud_theme.gd`,
`class_name HudTheme`) com estas propriedades exportadas (valores da prévia aprovada):

| Propriedade | Tipo | Valor |
| --- | --- | --- |
| `painel` | Color | `#1b2419` (musgo escuro) |
| `painel_alpha` | float | `0.70` |
| `slot` | Color | `#243020` (musgo do slot) |
| `texto` | Color | `#f2ead3` (creme) |
| `texto_suave` | Color | `#c9bf9f` (creme suave) |
| `contorno` | Color | `#a8875c` (terra) |
| `destaque` | Color | `#9fd36b` (folha) |
| `sombra` | Color | `#11141c` |
| `anel_pronto` | Color | `#f2ead3` (creme) |
| `icone_rampa` | Array[Color] | `#4f7f2e`, `#7aad42`, `#b4dc74`, `#eef8d8` (sombra, base, luz, brilho) |
| `raio_canto` | int | >= 8 (px lógicos a 1080) |

As cores do HUD saem desse recurso ("dados, não números soltos"; o `lint.ps1` proíbe `Color(...)` em `game/src`). Legibilidade travada nos
dados: `texto` sobre o painel (com `painel_alpha`) por cima de chão claro `#d8e0c0` e escuro
`#0a0f14` com contraste >= 4.5; `texto_suave` >= 3.0. Nenhuma cor do tema é neon.

## Nós e comportamento (HUD real do Kiting)

Todos os tamanhos em px lógicos (o projeto roda em `canvas_items`/`expand` com base 1920x1080; os
testes montam o modo num `SubViewport` 1920x1080). Nomes procurados com `find_child(nome, true, false)`
dentro do modo.

### Painéis (`HudTopo`, `HudDock`, `HudArma`)
- São `Panel`/`PanelContainer` com `StyleBoxFlat` em `panel`: fundo RGB = `painel` (tolerância 0.06),
  alfa entre 0.62 e 0.78; contorno com largura >= 1 e cor RGB = `contorno` (terra); os 4 cantos com
  raio >= 8.

### Topo — `HudTopo`
- Centralizado (centro x a ±2% do meio), topo a menos de 5% da altura, largura < 45% da tela sem chefe.
- Labels visíveis dentro dele mostram **só o essencial**: `Fase x/y` (y = `KitingRun.LAST_PHASE`), o
  tempo `m:ss` (que anda com a partida) e o nome do nível (`Flow.level_name`). Sem "Acertos",
  "Reinicios" nem separadores `|`.
- Survivor: `HudTopo` com o tempo `m:ss` sobrevivido e sem nome de nível; continua existindo um Label
  que começa com "Survivor" (teste da D-136).
- Chefe (D-134): `get_boss_bar()` passa a ser **descendente** de `HudTopo` e o retângulo do topo
  contém o da barra (o painel cresce para baixo, como na prévia). O nome do chefe aparece no topo.
  Continua valendo o contrato da D-134 (barra no topo, centralizada, > 25% da largura, Range com
  hp/max_hp, aviso "Chefe!" por 1–4 s). O topo com chefe cabe na tela e não encosta no dock.

### Dock — `HudDock`
- Embaixo no centro (centro x a ±2%, base a no máximo 6% da altura da borda de baixo), largura < 40%
  da tela (barra compacta).
- Contém os 6 slots de `get_hud().get_slot("q".."f")` (descendentes e dentro do retângulo).
- `VidaHeroina`: descendente de `HudDock`, visível, acima dos slots; é (ou contém) um `Range` com
  `(value-min)/(max-min) = player.hp / player.max_hp` (segue o hp em até 2 quadros).

### Slots (`AbilitySlot`, API de D-044/D-121 inalterada)
- Quadrados (redondos): lado entre 5,9% e 9,3% da altura da tela (prévia: 54 px a 720 = 81 px a 1080).
- `StyleBoxFlat` em `panel`: os 4 raios >= metade do lado − 1 (círculo); fundo RGB = `slot`, alfa >= 0.85.
- **Anel de pronto creme**: com a habilidade pronta, a borda do `panel` tem largura >= 2 e cor RGB =
  `anel_pronto` (creme) com alfa >= 0.75. Em recarga a borda deixa de ser o anel creme cheio (cor
  longe do creme ou alfa < 0.6); as outras continuam creme.
- `Icone` (TextureRect, como na D-121): a textura (multiplicada por `modulate*self_modulate`) é
  **verde**: >= 90% dos pixels opacos (alfa > 0.5) a até 0.10 (distância RGB) da rampa
  `icone_rampa`, com faixa de luminância >= 0.25 (mantém os detalhes); a silhueta (máscara de alfa)
  tem IoU >= 0.90 com `AbilityIcons.get_texture(id)` dos dados. Vale também depois de
  `set_ability(id, nome, icons)` (troca de kit/armadura, id desconhecido → genérico). Sugestão: o
  mapa de gradiente por luminância da prévia, feito uma vez por id e guardado em cache (o `_process`
  do slot continua sem criar objetos e sem trocar a textura).
- `Recarga`: `TextureProgressBar` irmão do `Icone`, com índice maior (desenha por cima),
  `fill_mode` radial (`FILL_CLOCKWISE`, `FILL_COUNTER_CLOCKWISE` ou
  `FILL_CLOCKWISE_AND_COUNTER_CLOCKWISE`), `mouse_filter` IGNORE; pronta → invisível ou razão 0; em
  recarga → visível, razão = `get_cooldown_ratio()` (±0.05), cobrindo o centro do ícone.
- A tecla (`get_key_label()`, lida do Input Map) aparece num Label visível do slot com
  `font_color` = creme. O nome da habilidade continua num Label do slot (testes antigos o procuram),
  mas **não visível** na partida (menos texto).

### Arma — `HudArma`
- Painel pequeno embaixo à esquerda (centro x < 25% da largura, base a no máximo 6% da borda), sem
  encostar no `HudDock`. `WeaponLabel` (D-116) fica dentro dele, visível, com o nome da arma. A cor do
  item só pode ir num ponto/ícone pequeno.

### Dica de controles
- O nó `ControlsHint` some da tela principal até 8 s de partida (ou não existe). `get_hud().get_controls_hint()`
  continua devolvendo o texto (D-044).

### Regras visuais do HUD inteiro (todos os Controls visíveis das CanvasLayers do modo)
- **Sem neon**: nenhuma borda de `StyleBoxFlat` (`panel`, `background`, `fill`, `normal`) e nenhuma
  superfície >= 48x48 (fundo de StyleBox ou `ColorRect`) com cor neon — ciano/azul elétrico (matiz
  165–220°) ou roxo/magenta (250–330°) com saturação > 0.45 e brilho > 0.55.
- **Texto creme**: todo Label visível com texto tem `font_color` RGB igual a creme ou creme suave; só
  números/rótulos semânticos podem usar `Palette.VIDA`, `Palette.AGUA_ACENTO` (escudo),
  `Palette.TIME_INIMIGO` ou `Palette.DANO`. O aviso "Chefe!" fica fora desta regra (mas não pode ser
  neon). Nenhum texto neon. Contorno de texto (quando `outline_size > 0`) escuro (luminância <= 0.2).
  Vale com arma e aprimoramentos das cores mais saturadas (Canhão da Maré, Velocidade, Recarga).
- **Menos texto**: nenhum Label visível com a linha antiga (`"  |  "`, "Acertos", "Reinicios"),
  exceto a dica de controles nos primeiros segundos.

### Legibilidade (janelas 1280x720 e 1920x1080)
- `HudTopo`, `HudDock`, `HudArma` e os 6 slots dentro da área lógica; os três painéis sem
  sobreposição entre si.
- Todo Label visível do HUD com fonte >= 12 px de tela e dentro da área; slot com >= 40 px de tela.

## O que não muda
- API do HUD: `get_hud()`, `get_slot()`, `get_key_label()`, `is_ready()`, `get_cooldown_text()`,
  `get_cooldown_ratio()`, `get_duration_text()`, `set_ability()`, `get_ability_id()`,
  `get_controls_hint()`; `get_boss_bar()`/`get_boss_banner()`; `WeaponLabel`, `WeaponIcon`,
  `BuffTimers` (D-116/D-120); nada aloca por quadro (D-002).
- Barras de vida sobre as unidades no mundo (D-0xx) não fazem parte deste HUD.

## Leituras do testador (para o gerente confirmar se quiser)
- Tempo do topo: aceita tempo decorrido ou restante, desde que `m:ss` e que ande.
- O escudo da heroína (extensão clara da barra de vida na prévia) e as fichas de status acima do
  dock não são travados (opcionais), só a vida.
- A cor do item da arma/aprimoramento pode aparecer só num ponto ou ícone pequeno (< 48 px).
