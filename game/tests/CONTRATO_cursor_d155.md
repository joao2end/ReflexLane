# Contrato D-155 · Cursor próprio e marcador do clique no chão

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes.
Decisões: D-155 (este contrato), D-004/D-039/D-053 (clique direito, A + clique esquerdo, alvo mais
próximo do clique), D-117 (relevo: nada assume chão em y = 0), D-137 (paleta do HUD), D-013 (arte
própria, nada copiado do LoL), D-002 (sem alocação por clique nem por quadro), D-102 (pausa),
D-150 (opção salva fora das opções gráficas), M6 (remapeamento de teclas).

Testes:
- `tests/controles/test_cursor_d155.gd` — dados, cursor (texturas, estados, ponto ativo, tamanho,
  cache), cursor no menu, opção nas Opções e `CursorSettings`.
- `tests/controles/test_marcador_clique_d155.gd` — cursor sobre inimigo / A armado / pausa / fim do
  modo, marcador de mover e de atacar com input real, posição e altura no relevo, duração e sumiço,
  substituição, pool, sem interferência, remapeamento, opção desligada.

## O que já existia (main `2388d44`)

Nada de cursor próprio nem marcador de clique: `Player._input` trata o clique direito
(`move_command`: `_pick_target` → `command_attack`, senão `command_move`) e o A + clique esquerdo
(`select` → `command_attack_move`, D-053). Só há o anel de alcance com o A armado (D-131,
`RangeMarker`/`AttackMoveIndicator`). Nenhum `set_custom_mouse_cursor` no projeto.

## Dados — `res://data/cursor_clique.tres`

Script `res://src/core/click_feedback_params.gd` (`class_name ClickFeedbackParams`, `Resource`):

| Campo | Faixa | Leitura |
| --- | --- | --- |
| `cursor_size_1080: int` | 32–64 | lado do cursor (px) numa janela de 1080 px de altura |
| `cursor_min_size: int` | 24–48 | lado mínimo (px), vale em janelas baixas (720 p) |
| `cor_contorno: Color` | ≈ creme #f2ead3 (tol. 0,06) | contorno do cursor e dos marcadores |
| `cor_sombra: Color` | luma ≤ 0,25 | sombra/realce escuro do cursor |
| `cor_mover: Color` | ≈ verde-folha #9fd36b (tol. 0,06) | miolo do cursor padrão e marcador de mover |
| `cor_ataque: Color` | r ≥ 0,75, g ≤ 0,55, b ≤ 0,45 | mira (cursor alvo) e marcador de ataque |
| `marker_duration_s: float` | 0,2–0,8 | vida do marcador |
| `marker_radius_m: float` | 0,25–0,9 | raio inicial do marcador |
| `marker_end_scale: float` | 0,2–0,8 | escala no fim (encolhe) |
| `marker_alpha: float` | 0,5–0,95 | opacidade inicial (translúcido) |
| `marker_lift_m: float` | 0,01–0,1 | folga acima do chão |

## Cursor — `res://src/core/game_cursor.gd` (`class_name GameCursor`, estático)

- `const STATE_DEFAULT := "padrao"`, `const STATE_TARGET := "alvo"`.
- `static func size_for_height(h: int) -> int`: tamanho do lado para a altura da janela;
  `size_for_height(720)` em 24–48, `size_for_height(1080)` em 32–64, não decresce com a altura,
  nunca acima de 128 (o limite do Godot é 256).
- `static func get_texture(state: String, size: int) -> Texture2D`: textura quadrada `size × size`
  desenhada por código a partir dos dados (Image → ImageTexture), **em cache**: a mesma chamada
  devolve o mesmo objeto. Arte própria (D-013):
  - **padrão**: seta com contorno `cor_contorno` e miolo `cor_mover`; cada uma das duas cores cobre
    ≥ 5% dos pixels opacos; nenhum pixel perto de `cor_ataque`.
  - **alvo**: mira (anel/losango com marcas) em `cor_ataque` com contorno creme; `cor_ataque` cobre
    ≥ 10% dos opacos; nenhum pixel perto de `cor_mover`.
  - Em ambos os estados, 4–75% dos pixels são opacos (alfa > 0,5).
- `static func get_hotspot(state, size) -> Vector2`: padrão na ponta da seta (x e y ≤ 20% do lado,
  com pixel opaco a até 2 px); alvo no centro (`size / 2`, ±1 px).
- `static func apply(state: String, window_height: int = -1) -> void`: chama
  `Input.set_custom_mouse_cursor(textura, Input.CURSOR_ARROW, hotspot)` (altura -1 = altura atual
  da janela/viewport); repetir o mesmo estado e tamanho não refaz nada.
- `static func get_applied_state() -> String`, `get_applied_size() -> int`,
  `get_applied_texture() -> Texture2D`: o que foi aplicado por último.
- `static func reset_to_default() -> void`: aplica o padrão.
- **No jogo real**: o menu principal aplica o padrão ao abrir (cursor do jogo visível desde a
  primeira tela; `Input.mouse_mode` continua `MOUSE_MODE_VISIBLE`). O fonte de `game_cursor.gd`
  contém `set_custom_mouse_cursor`.

## Marcadores — `res://src/core/click_feedback.gd` (`class_name ClickFeedback`, `Node3D`)

Criado pelo `KitingMode` (filho dele), exposto por `mode.get_click_feedback()`.

- `const KIND_MOVE := "mover"`, `const KIND_ATTACK := "ataque"`.
- `get_pool() -> Array`: os nós de marcador criados de antemão (2 a 4). Nenhum nó novo por clique.
- `show_move(point: Vector3)`, `show_attack(point: Vector3, target: Node3D = null)`.
- Estado: `is_marker_visible()`, `get_marker_kind()` (`""` sem marcador), `get_marker_position()`
  (global), `get_marker_target()`, `get_marker_time_left()`, `get_marker_scale()` (1 no início →
  `marker_end_scale` no fim), `get_marker_color()` (cor atual, com alfa), `get_active_count()`.
- `get_cursor_state() -> String`: o estado de cursor que o modo pede (o mesmo aplicado no
  `GameCursor` enquanto o modo está em jogo).

### Regras do marcador

1. Vem da **ordem aceita pelo mouse**: o `Player` emite `signal order_marked(kind: String,
   point: Vector3, target: Node3D)` quando aceita um clique direito ou um A + clique, e o
   `ClickFeedback` mostra o marcador. `command_move`/`command_attack` chamados direto (robôs,
   simulação de balanceamento, cenários) **não** mostram marcador. Ordem recusada (pausa, sem chão)
   não mostra.
2. **Mover** (clique direito no chão, inclusive o clique direito que cancela o A): `KIND_MOVE`,
   cor `cor_mover`, no ponto clicado (x, z a ≤ 0,3 m), y = `get_ground_height(x, z)` + 0…0,15 m.
3. **Atacar**: clique direito sobre um inimigo (critério do `_pick_target`) → `KIND_ATTACK`,
   `get_marker_target()` = o inimigo, e a posição **acompanha** o inimigo (x, z a ≤ 0,35 m dele)
   enquanto dura. A + clique: se a D-053 escolheu um inimigo, igual (no inimigo, acompanha); sem
   inimigo vivo, `KIND_ATTACK` no ponto clicado, sem alvo. Cor `cor_ataque`.
4. **Tempo**: aparece no clique com escala ≈ 1 e `time_left` ≈ `marker_duration_s`; encolhe
   (a escala cai) e some sozinho até `marker_duration_s` + 0,25 s.
5. **Um por vez**: clique novo substitui o anterior (posição, tipo e tempo reiniciam);
   `get_active_count() ≤ 1`.
6. **Não tapa nem pega input**: sem `CollisionObject3D`, sem `Control` dentro do `ClickFeedback`;
   todo `GeometryInstance3D` sem sombra; a malha cabe em 2 m de lado; material translúcido.
   O `ClickFeedback` nunca chama `set_input_as_handled`. Sugestão (não testada): material sem teste
   de profundidade ou alinhado à normal, para não sumir dentro de uma encosta.
7. **Custo**: `_process`/`_physics_process` do `ClickFeedback` sem `.new(`, `duplicate(`,
   `create_tween(`, `instantiate(`, `load(`, `preload(`, `Tween`; 20 cliques não aumentam a
   contagem de nós do modo; os marcadores usados são sempre nós do pool.
8. **Opção**: `res://src/core/cursor_settings.gd` (`class_name CursorSettings`, como o
   `MetricsSettings` da D-150): `DEFAULT_PATH = "user://cursor.cfg"`, `set_default_path`,
   `get_default_path`, `shared()`, `reload()`, `save()`, `is_marker_enabled()` (padrão `true`),
   `set_marker_enabled(on)`. Desligada: clique não mostra marcador (lido na hora, sem reabrir o
   modo), mas a ordem vale igual. O cursor próprio não tem opção.
9. **Opções**: `opcoes.gd` ganha `get_marker_toggle() -> CheckButton` (texto com "marcador"),
   começando no valor salvo e gravando ao alternar. Como o toggle de métricas da D-150, ele **não**
   conta como CheckButton público da tela (os testes da D-063/D-139/D-143 contam um por chave de
   `GraphicsSettings`): fica como filho interno de um slot.

### Cursor durante a partida

- Mouse (movimento) sobre um inimigo vivo que o clique direito atacaria → `alvo`; sobre o chão
  longe de inimigos → `padrao`.
- A armado (attack-move esperando o clique) → `alvo`; ao confirmar/cancelar volta ao que o mouse
  está apontando.
- Pausa (D-102) → `padrao`; o modo saindo da árvore → `padrao` (menu e telas ficam no padrão).

### Sem interferência

- Clique direito continua movendo a heroína (com a opção ligada ou desligada).
- Remapear o `attack_move` (ex.: tecla G) leva o marcador junto: G + clique esquerdo mostra o
  marcador de ataque.
- `tests/controles/test_attack_move.gd`, `tests/ui/test_controles_remap.gd` e
  `tests/hud/test_indicador_attack_move.gd` continuam verdes.
