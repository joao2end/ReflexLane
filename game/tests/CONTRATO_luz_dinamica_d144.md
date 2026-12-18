# Contrato: luz dinamica nos efeitos (D-144) e consulta de luz (LightField)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes.
Decisoes: D-144 (luzes que acendem com habilidades e projeteis, pool fixo, entram na D-141), D-141 (inimigos ocultos fora da luz: consome a consulta), D-002 (perf), D-125 (dia e noite, luz da heroina), D-126/D-073 (cor por dono), D-142 (fallback no minimo), D-104 (`LuzHeroina`).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/visual/test_luz_dinamica_d144.gd` | dados, pool pre-aquecido, flash/follow/release, esvanecer, limite com reuso (mais fraca, depois mais antiga), graficos no minimo, `LightField`, integracao no Kiting (habilidades, tiros da heroina e dos inimigos, impacto revela o inimigo). |
| `tests/perf/test_luz_dinamica_sem_alocacao_d144.gd` | funcoes por quadro sem alocar (estrutural) e contagem de Objects/nos constante (dinamico). |
| `tests/_support/luz_dinamica_d144.gd` | apoio (nao e teste). |

Headless: so objetos (`OmniLight3D.visible`, `light_energy`, posicao), nunca pixels. O gerente roda `perf.ps1 -Name efeitos_kiting` antes de juntar (orcamento de `scripts/perf-budget.json`) e faz o teste visual (captura de noite com varias habilidades).

## Dados: `res://data/luz_dinamica.tres`

`DynamicLightParams` (`res://src/core/dynamic_light_params.gd`, `extends Resource`) com `static func get_default() -> DynamicLightParams` (carrega o `.tres`) e `find_kind(id: StringName) -> DynamicLightKind` (null se nao existe).

- `max_lights: int` em 4..8 (pool fixo).
- `min_graphics_max_lights: int` em 0..max_lights/2 (luzes desenhadas no minimo; 0 = nenhuma).
- `min_graphics_energy_scale: float` em (0, 1].
- `sun_weight: float > 0` (peso do sol de dia na consulta).
- `light_height: float` em 0.5..3.0 (altura das luzes sobre o ponto).
- `kinds: Array[DynamicLightKind]` (`res://src/core/dynamic_light_kind.gd`, `extends Resource`): `id: StringName`, `color: Color`, `energy` (0.2..4), `light_range` (1.5..8 m), `hold_seconds`, `fade_seconds` (0.05..0.6), `follow: bool`.

Tipos obrigatorios: `ability_q`, `ability_w`, `ability_e`, `ability_r`, `ability_d`, `ability_f` (habilidades; `hold + fade <= 1.2 s`, `hold > 0`, `follow = false`), `projectile_hero`, `projectile_enemy` (`follow = true`), `impact_hero`, `impact_enemy` (`follow = false`). Matiz heroina x inimigo >= 60 graus (tiro e impacto). As energias das habilidades precisam diferir (maior > 1.1 x menor).

## `DynamicLights` (`res://src/core/dynamic_lights.gd`, `extends Node3D`, `class_name DynamicLights`)

- `static func attach(mode: Node) -> DynamicLights`: cria o no `LuzesDinamicas` filho de `mode` e **todas** as `max_lights` `OmniLight3D` de uma vez (filhas do pool, `visible = false`, `shadow_enabled = false`). Nada e criado depois.
- `get_capacity() -> int` (= `max_lights`), `get_render_capacity() -> int` (= `max_lights`, ou `min_graphics_max_lights` no minimo), `get_lights() -> Array` (as mesmas `OmniLight3D`, sempre), `get_active_count() -> int` (luzes **logicas** acesas, inclusive no esvanecer), `get_visible_count() -> int` (`OmniLight3D` com `visible`).
- `count_kind(kind: StringName) -> int`, `light_for(kind) -> OmniLight3D` (uma acesa daquele tipo ou null).
- `flash(kind: StringName, at: Vector3, color: Color = Color.TRANSPARENT) -> OmniLight3D`: acende no ponto (x, z de `at`; y = `light_height`), cor/energia/alcance dos dados (`color` com alpha > 0 substitui a cor), segura `hold_seconds` firme e esvanece `fade_seconds` ate apagar. Tipo desconhecido: devolve `null`, nada muda, sem erro.
- `follow(kind, target: Node3D) -> OmniLight3D`: igual, mas acompanha `target` a cada `tick`, sem prazo; solta (esvanece) sozinha se o alvo foi liberado ou `is_visible_in_tree()` ficou falso (projetil devolvido ao pool). `release(light: OmniLight3D)` solta manualmente (esvanece em `fade_seconds`).
- `tick(delta: float)`: avanca tempo (chamado do `_physics_process`; os testes chamam direto, com 1/60). Sem alocacao.
- **Pool cheio:** um novo `flash`/`follow` reusa a luz de **menor intensidade atual** (energia x envelope de esvanecer); empate: a **mais antiga**. Nunca recusa, nunca passa de `max_lights`, nunca cria no.
- `light_at(pos: Vector3) -> float`: soma das luzes de efeito acesas em `pos` (distancia no plano XZ; a altura de `pos` e ignorada). Contribuicao: no centro = energia atual da luz, estritamente decrescente com a distancia, 0 em `light_range` ou alem (a curva exata e livre).
- `warm_up()`: acende cada luz por alguns quadros para compilar variantes de shader e devolve tudo apagado (o modo chama na lista de pre-aquecimento, D-002).
- **Graficos no minimo** (`sun_shadows`, `sky`, `dof`, `motion_blur`, `glow`, `volumetric_fog` todas desligadas em `GraphicsSettings.shared()`): no maximo `min_graphics_max_lights` `OmniLight3D` visiveis e energia desenhada x `min_graphics_energy_scale`; reage a `GraphicsSettings.changed` na mesma chamada; ao religar volta ao normal. **A luz logica nao muda**: `get_active_count()` e `light_at` valem igual em qualquer qualidade (a jogabilidade da D-141 nao pode depender dos graficos).

## `LightField` (`res://src/core/light_field.gd`, `extends RefCounted`, `class_name LightField`) — a consulta para a D-141

API estatica (um campo "atual", instalado pelo modo):
- `static func set_current(f: LightField) -> void` (aceita null), `static func current() -> LightField` (null se nao ha), `static func light_at(pos: Vector3) -> float` = `current().sample(pos)`; **sem campo atual devolve 0.0 sem erro**.

Instancia:
- `bind_hero(light: OmniLight3D)` (a `LuzHeroina`), `bind_pool(pool: DynamicLights)`, `bind_day_night(clock: DayNightClock)`.
- `sample(pos) -> float` = `hero_light_at(pos) + effects_light_at(pos) + sun_light()`.
- `hero_light_at(pos)`: contribuicao da luz da heroina (mesma regra de omni: centro = `light_energy`, decresce, 0 em `omni_range`, distancia em XZ); 0 se a luz esta escondida (`visible == false`, de dia) ou com energia 0.
- `effects_light_at(pos)` = `pool.light_at(pos)` (0 sem pool).
- `sun_light()` = `sun_weight x (1 - night_factor)` do relogio (0 sem relogio): de dia vale em todo o mapa; a noite e 0 (a lua nao entra, so a luz da heroina e os efeitos).

Sem alocacao por quadro (a D-141 chama `light_at` por inimigo por quadro). A D-141 so decide limiares (aceso / penumbra / escuro); **o conjunto de luzes e a escala em que ela le o valor sao os desta consulta** e a D-141 pode plugar direto em `LightField.light_at(enemy.global_position)`.

## No Kiting (`kiting_mode.gd`)

- `get_dynamic_lights() -> DynamicLights` e `get_light_field() -> LightField`. O modo cria o pool (filho do modo, depois da `LuzHeroina`), instala o campo (`bind_hero` com a luz de `HeroLight.attach`, `bind_pool`, `bind_day_night`) e chama `LightField.set_current`; ao sair da arvore remove o campo (`set_current(null)` so se ainda for o dele). O pool entra no pre-aquecimento do modo (`warm_up`).
- `Player.ability_cast(slot)` -> `flash(&"ability_<slot>", posicao da heroina)` (q, w, e, r, d, f). No Q a luz fica perto da heroina (<= 6 m); em w/e/r/f a luz ilumina o ponto dela (`effects_light_at(player) > 0`).
- Tiro da heroina (qualquer arma, Q fortalecido): `follow(&"projectile_hero", <visual do projetil>)` durante o voo (luz a <= 1.5 m do nucleo); no acerto, `flash(&"impact_hero", ponto do acerto)`; **o inimigo atingido (e vizinhos dentro do alcance) fica com `effects_light_at > 0` durante o voo final/impacto**. Depois de um tempo tudo apaga (`get_active_count() == 0` ~1.5 s apos o acerto).
- Tiros dos inimigos (atirador, atordoador, gosma): `follow(&"projectile_enemy", ...)` e `impact_enemy` no acerto.
- Nenhuma `OmniLight3D` criada no meio da partida (a contagem na arvore do modo nao muda).

## Decisoes minhas (a confirmar pelo gerente)

1. "Graficos no minimo" nao existe como opcao hoje; defini como as 6 opcoes visuais de `GraphicsSettings` todas desligadas (vsync fora). Se a D-142 definir outro gatilho, trocar `MINIMAL_KEYS` no apoio.
2. Luz logica independente da qualidade grafica (so o desenho reduz): a D-141 nao pode mudar de dificuldade com o grafico.
3. Substituicao no pool cheio: menor intensidade atual, empate = mais antiga.
4. Distancia da consulta em XZ (inimigos andam no chao).
5. Orcamento: `max_lights <= 8`, sem sombra; medicao de FPS fica com o `perf.ps1` do gerente (teste de tempo em headless seria instavel).
