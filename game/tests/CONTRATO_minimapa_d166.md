# Contrato: minimapa no canto da tela (D-166)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-166** (minimapa), D-137 (HUD verde: musgo, creme, terra, sem neon), D-075 (névoa: o que está fora da visão não aparece), D-115/D-117 (mundo aberto ≈256 × 256 m com relevo, água e bloqueios), D-161 (eventos), D-158 fase 3 (baús), D-134 (chefe), D-086 (câmera LoL), D-002 (desempenho: nada criado por quadro).

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/ui/test_minimapa_d166.gd` | dados; chave `minimap` (desligada por padrão, ligada pelo `Flow.play_extra`); nó no HUD; layout (canto superior direito, quadrado, dentro da tela, sem cobrir o HUD em 1280×720, 1920×1080 e 1440×900); estilo D-137; mapeamento mundo ↔ minimapa e orientação igual à da tela; terreno montado uma vez; classes do chão; névoa (nunca visto escuro, visto lembrado); marcadores (heroína com direção, inimigos visíveis, chefe, eventos disponíveis, baús fechados conhecidos); retângulo da câmera; frequência dos marcadores ≤ `update_hz`; sem nós nem objetos criados por quadro |
| `tests/_support/minimapa_d166.gd` | apoio (não é teste): caminhos, nomes, faixas, utilidades |
| `tests/visual/minimapa_d166.tscn` (+ `.gd`) | checagem **renderizada** (não é GUT) pelo `shot.ps1` em 1920×1080 |

Rodar:
```powershell
.\scripts\test.ps1 -Filter test_minimapa_d166          # ~3 min
.\scripts\shot.ps1 -Name d166_minimapa -Scene res://tests/visual/minimapa_d166.tscn -Resolution 1920x1080 -Frames 300
# imprime "D166 MINIMAPA OK" / "D166 MINIMAPA FAIL: ..."; saídas em out/d166/ (minimapa.png, minimapa_recorte.png, minimapa.json)
```

Testes travados alterados: **nenhum**.

## 1. Chaves de cenário e onde vive

- Chave `minimap` (bool, **padrão false**): sem ela o modo não cria minimapa visível e `KitingMode.get_minimap()` devolve `null`. As suítes antigas não mudam.
- `Flow.play_extra("kiting", …)` põe `"minimap": true` em todo submodo (Misto, Range, Melee, Survivor), junto de `leveling`, `loot` e `events`.
- Chave `minimap_revealed` (bool, padrão false): a partida começa com o mundo inteiro marcado como visto (para testes e capturas; o jogo real não usa).
- Só o Kiting tem minimapa (é o único modo, D-114).

## 2. Nó e API

`KitingMode.get_minimap() -> Control`: o Control chamado **`Minimapa`** (achável por `find_child("Minimapa")`), dentro de um `CanvasLayer` do HUD do modo (desenhado por cima do mundo). Script sugerido: `src/ui/minimapa.gd` ou `src/modes/kiting/kiting_minimap.gd`.

Coordenadas "do minimapa" = coordenadas locais do Control `Minimapa`, de `(0, 0)` (canto superior esquerdo) a `size`.

| Método | Contrato |
| --- | --- |
| `get_params() -> Resource` | o `MinimapParams` da partida (os dados do §3) |
| `world_to_minimap(pos: Vector3) -> Vector2` | afim no plano (x, z) (y ignorado); o mundo inteiro (`get_map_bounds()`) cabe no quadrado e o ocupa (maior extensão dos 4 cantos ≥ 90% do lado); centro do mundo no centro do quadrado (±2 px); **orientação igual à da tela**: o que sobe na tela sobe no minimapa e o que vai para a direita na tela vai para a direita (com a câmera isométrica de yaw 45°, o mundo quadrado aparece como um losango que toca o meio dos 4 lados) |
| `minimap_to_world(p: Vector2) -> Vector3` | inversa (erro < 0,5 m em x/z; y livre) |
| `get_terrain_texture() -> Texture2D` | imagem do terreno, lado ≤ `image_px`, criada **uma vez por partida** (a mesma instância sempre) |
| `get_build_count() -> int` | quantas vezes a imagem do terreno foi montada nesta partida: **1**, mesmo depois de andar e de muitas atualizações |
| `get_marker_update_count() -> int` | quantas atualizações de marcadores/névoa do minimapa já houve; em 2 s de jogo: ≤ `ceil(2 × update_hz) + 1` e ≥ `floor(update_hz)` |
| `is_explored(pos: Vector3) -> bool` | o ponto já esteve na visão da heroína (névoa da D-075) em alguma atualização desta partida; memória: continua `true` depois que ela sai |
| `get_ground_class(pos: Vector3) -> String` | `"agua"` onde `TerrainMap.get_water_level(x, z) > get_ground_height(x, z) + 0,05` (rio, vau, água funda; a ponte, com o tabuleiro acima da água, é andável); senão `"andavel"` se `is_walkable(x, z)`, senão `"bloqueio"`. Testado longe das bordas entre classes (3 m), então a resolução da imagem pode arredondar as bordas |
| `get_color_at(pos: Vector3) -> Color` | a cor que o minimapa desenha no chão em `pos`, sem marcadores: nunca visto = escuro (luminância < 0,12, `color_unexplored`); visto = a cor da classe (`color_walkable`/`color_water`/`color_blocked`, pode variar com o relevo), sempre mais clara que o nunca visto (+0,05) |
| `get_markers() -> Array` | lista de `Dictionary` `{"kind": String, "pos": Vector2 (minimapa), "world": Vector3}`; `pos = world_to_minimap(world)` (±1,5 px); a heroína tem também `"dir": Vector2` (unitário, direção para onde ela olha, já no espaço do minimapa). Reflete o estado da última atualização (atraso ≤ 1 período de `update_hz`) |
| `get_camera_rect() -> Rect2` | retângulo (coordenadas do minimapa) da área do chão que a câmera mostra: os 4 cantos da tela projetados no chão (plano na altura da heroína) caem nos 4 cantos do retângulo (tolerância max(3 px, 15% do lado)); contém a heroína com a câmera presa; anda com a câmera |

### Marcadores (`kind`)

| kind | Quando aparece |
| --- | --- |
| `heroina` | sempre, exatamente um, com `dir` |
| `inimigo` | inimigo comum vivo **e visível** (o próprio nó está visível no mundo: `is_visible_in_tree()`, que é o que a névoa da D-075 controla); na névoa, morto ou longe: não aparece |
| `chefe` | o chefe (meta `chefe`, D-134) vivo e visível; **não** aparece também como `inimigo`; marcador maior (`boss_px > enemy_px`) |
| `evento` | evento de mapa da D-161 no estado `disponivel` ou `ativo`, **mesmo em área nunca vista** (o jogador precisa achar os eventos; o alerta da D-161 já conta quantos há); `oculto` (mercador de dia), `concluido` e `falhou`: não aparece |
| `bau` | baú (D-158 f3) **fechado** cuja posição já foi vista (`is_explored`); aberto: some; visto uma vez: continua marcado de longe |

## 3. Dados (`res://data/minimapa.tres`)

Script `res://src/core/minimap_params.gd`, `class_name MinimapParams extends Resource`, `static func get_default()`.

| Campo | Faixa travada | Proposta |
| --- | --- | --- |
| `size_px` | [228, 320] (unidades lógicas de 1920×1080; em 1280×720 fica ≥ 152 px de tela) | 256 |
| `margin_px` | [12, 40] (do topo e da direita) | 24 |
| `update_hz` | [4, 10] | 8 |
| `image_px` | [128, 512] (lado da imagem do terreno) | 256 |
| `hero_px`, `enemy_px`, `boss_px`, `event_px`, `chest_px` | [4, 24]; `boss_px > enemy_px` | 12, 6, 12, 10, 9 |
| `color_walkable`, `color_water`, `color_blocked` | distintas entre si (RGB > 0,10), sem neon | tons da paleta: verde-musgo claro, azul-acinzentado, terra/rocha |
| `color_unexplored` | luminância < 0,12 | sombra `#11141c` |
| `color_hero`, `color_enemy`, `color_boss`, `color_event`, `color_chest` | distintas entre si (> 0,10), sem neon (ciano/roxo saturado proibido, D-137) | folha `#9fd36b`, vermelho terroso, laranja-escuro, creme, dourado |
| `color_camera` | sem neon | creme a ~70% |

## 4. Layout e estilo (D-137)

- Canto **superior direito**, **quadrado**, lado = `size_px` (±1,5), a `margin_px` (±2) do topo e da direita, inteiro na tela; testado num `SubViewport` com a área lógica de 1280×720, 1920×1080 e 1440×900 (`canvas_items` + `expand`).
- Não cobre (retângulos sem interseção) nenhum destes, quando visíveis: `HudTopo`, `HudDock`, `HudArma`, `XpBar`, `GoldCounter`, `LootItems` (com 10 itens), `EventAlert`, `BarraChefe`, `AvisoChefe`, `MissaoToast`, `MerchantPanel`, `ControlsHint` (o teste força visíveis a barra e o aviso do chefe, o aviso de missão e o painel do mercador). Atenção: o `MerchantPanel` hoje começa a 24% da altura (≈ 259 px) na direita; com `margin_px + size_px` > 259 ele precisa descer, ou o minimapa se esconder enquanto o painel está aberto.
- Moldura/fundo com `StyleBoxFlat` (`panel`) no musgo `#1b2419` ou slot `#243020` da D-137, contorno e fundo sem neon; texto, se houver, creme.

## 5. Custo (D-002)

- Imagem do terreno montada uma vez por partida (`get_build_count() == 1`), textura reaproveitada.
- Marcadores e a camada de "visto" atualizados a no máximo `update_hz` (≤ 10 Hz), não a cada quadro.
- Nenhum nó criado no minimapa durante a partida (pool de marcadores ou desenho em `_draw`) e nenhum objeto criado por quadro ou por atualização: em 120 quadros, o crescimento de `Performance.OBJECT_COUNT` com o minimapa fica a ≤ 10 do crescimento sem ele.

## 6. Checagem renderizada (`tests/visual/minimapa_d166.tscn`)

Partida real (semente 1001, manhã, chaves do `play_extra` + `minimap`), 2 inimigos a vista, 1 baú fechado a vista. Mede na captura de 1920×1080: canto superior direito e quadrado; desvio de luminância no minimapa > 0,03 (relevo aparece); ponto a 70 m (nunca visto) com luminância ≤ 0,14 e o chão visto perto dela ≥ +0,05; perto de cada marcador de `heroina`, `inimigo`, `evento` e `bau` há pixels da cor dos dados (distância RGB ≤ 0,12, busca de 8 px). Grava `out/d166/minimapa.png`, o recorte ampliado 3× e o JSON. O gerente abre o PNG antes de dar por pronto.

## 7. Leituras do testador (refináveis pelo usuário)

1. **Orientação**: o minimapa gira junto com a câmera (o que é "para cima" na tela é "para cima" no minimapa), então o mundo quadrado aparece como losango e o retângulo da câmera fica alinhado. A alternativa (norte para cima) deixaria a câmera como um losango e as direções do minimapa diferentes das da tela.
2. **Eventos aparecem mesmo nunca vistos** (a decisão fala em "eventos disponíveis" sem "conhecidos", diferente dos baús); o Mercador só aparece quando surge à noite.
3. **"Inimigo visível"** = o nó do inimigo visível no mundo (névoa da D-075, e também a ocultação na sombra da D-141 se ela esconder o nó).
4. **Água**: vau e rio contam como água; ponte como andável.
5. Clique no minimapa (mover a câmera ou a heroína) **não** faz parte da D-166 e não é testado.
6. `minimap_revealed` é chave só de teste/captura.
