# Contrato: modo Controle de Wave

Escrito pelo agente **testador** antes do código (D-018, D-045). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente/usuário.

Decisões cobertas: D-012 (objetivos do modo), D-048 (torres aliada e inimiga na lane), D-050 (objetivo = condição mantida sem interrupção por um tempo), D-027 (6 minions a cada 30 s), D-008 (5 min), D-010 (dificuldade pelo elo), D-009/D-036 (resultado em elo), D-047 (menu/resultado), D-043 (arte das torres: **não testada aqui**, só comportamento).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/wave/test_modo_wave_objetivos.gd` | Funções puras: condição de cada objetivo (tabela de casos e limites), rastreador de tempo sustentado (zera ao quebrar, trava ao cumprir), `EloScore.rate_wave` monotônica, `MatchResult.wave`, dados `res://data/wave_mode.tres`. |
| `tests/wave/test_modo_wave.gd` | Cena: torres (alcance, atiram em minions e no jogador inimigos, log), waves dos dois times, last hit do jogador, laner inimigo do "negar farm", progresso de cada objetivo (cumpre, não cumpre, quebra no meio e zera), fim da partida (cumpriu ou 5 min), tela de resultado, menu "Controle de Wave", Esc. |

Rodar: `.\scripts\test.ps1 -Filter test_modo_wave` (pega os dois arquivos).

## Geometria e termos

- A lane é o plano XZ; distâncias de alcance/zona são **no plano XZ** (ignora `y`).
- `A` = posição da torre aliada, `E` = posição da torre inimiga, `dir` = direção normalizada de `A` para `E` (no XZ). A cena atual tem `A.x < E.x` (o teste confere), mas as funções puras não dependem disso.
- `Ra`, `Re` = alcance da torre aliada / inimiga.
- "Avanço" de um ponto `p` = `(p - A) · dir` (projeção na lane, a partir da torre aliada).
- `M` = ponto médio entre as torres `(A + E) / 2`.
- Minion "vivo" = não morto; mortos saem de `get_minions()` e do snapshot.
- "Dentro do alcance" = distância `<=` alcance. "Fora" = distância `>` alcance.

## Condições dos objetivos (exatas)

Função pura `WaveObjectives.condition(objective, snap, params) -> bool`. Parâmetros vêm de `WaveParams` (dados).

| Objetivo | Condição (verdadeira = o tempo sustentado conta) |
| --- | --- |
| `freeze` (congelar) | Há ≥ 1 minion inimigo vivo **e** todos os inimigos estão **fora** do alcance da torre aliada (dist > `Ra`) **e** o inimigo mais próximo da torre aliada está a dist ≤ `Ra + freeze_zone_depth`. Ou seja: a frente da wave inimiga fica parada numa faixa de `freeze_zone_depth` m logo à frente do alcance da torre aliada, sem bater na torre. |
| `fight` (wave para lutar) | Contando só minions a dist ≤ `fight_zone_half_width` de `M`: `aliados_perto ≥ inimigos_perto + fight_min_advantage` (e `fight_min_advantage ≥ 1`, então pelo menos 1 aliado). Vantagem numérica no meio da lane. |
| `protect` (wave para se proteger) | Há ≥ 1 aliado vivo **e** o jogador está a dist ≤ `protect_radius` do aliado mais próximo **e** avanço(jogador) ≤ maior avanço entre os aliados (a wave fica entre o jogador e o inimigo) **e** nenhum minion inimigo está dentro do alcance da torre aliada (dist ≤ `Ra`). |
| `deny` (negar farm) | Proxy: existe o **laner inimigo** (boneco que dá last hit nos nossos minions) vivo **e** há ≥ 1 aliado vivo **e** todo aliado vivo está a dist > `deny_radius` do laner (ele não alcança nenhum minion para farmar). |
| `recall` (wave para voltar à base) | Quantidade de aliados vivos a dist ≤ `Re` da torre inimiga ≥ `recall_min_minions` (a wave grande "bateu" na torre inimiga). |

Objetivo desconhecido → `false`.

### Snapshot (`snap: Dictionary`)
`allied_tower: Vector3`, `enemy_tower: Vector3`, `allied_tower_range: float`, `enemy_tower_range: float`, `player: Vector3`, `allied: Array` (Vector3 dos aliados vivos), `enemy: Array` (Vector3 dos inimigos vivos), `laner: Variant` (Vector3 do laner inimigo vivo, ou `null` se não existe/morreu).

### Tempo sustentado (D-050): `res://src/modes/wave/objective_tracker.gd`
- `new(hold_seconds: float)`, `tick(delta: float, ok: bool)`, `held: float`, `progress() -> float` (= `clamp(held / hold_seconds, 0, 1)`), `is_met() -> bool`, sinal `met` (uma vez).
- `ok == true` soma `delta` a `held`; ao chegar em `hold_seconds` fica cumprido.
- `ok == false` antes de cumprir **zera** `held` (precisa ser contínuo).
- Depois de cumprido fica travado: `is_met()` continua `true` e `progress()` = 1, mesmo se a condição quebrar.

## Dados: `res://data/wave_mode.tres` (`WaveParams`, script `res://src/modes/wave/wave_params.gd`)
Campos (números de balanceamento ficam só aqui):
- `wave_size: int = 6`, `wave_interval: float = 30.0` (D-027).
- `tower_range`, `tower_attack_interval`, `tower_damage_minion`, `tower_damage_player` (> 0).
- `freeze_hold_seconds`, `fight_hold_seconds`, `protect_hold_seconds`, `deny_hold_seconds`, `recall_hold_seconds` (0 < x < 300) e `hold_seconds_for(objective: String) -> float`.
- `freeze_zone_depth`, `fight_zone_half_width`, `protect_radius`, `deny_radius` (> 0), `fight_min_advantage: int` (≥ 1), `recall_min_minions: int` (≥ 1).

`res://src/modes/wave/wave_objectives.gd`: `const OBJECTIVES = ["freeze", "fight", "protect", "deny", "recall"]`, `const DISPLAY_NAMES = {"freeze": "Congelar", "fight": "Lutar", "protect": "Proteger", "deny": "Negar farm", "recall": "Voltar à base"}`, `static func condition(...)`.

## Cena: `res://src/modes/wave/wave_mode.tscn`

### `scenario_setup(cfg)` (antes de entrar na árvore)
- `elo` (padrão `"bronze"`), `objective` (padrão `"freeze"`; desconhecido vira `"freeze"`).
- `first_wave_delay` (s, padrão a critério), `waves_enabled: bool` (padrão `true`; `false` = nenhuma wave automática).
- Knobs de teste: `minions_ai: bool` (padrão `true`; `false` = minions e laner ficam parados e não atacam), `towers_active: bool` (padrão `true`; `false` = torres não atiram), `hold_seconds: float` (substitui o tempo do objetivo escolhido).

### Métodos da raiz
- `get_elo()`, `get_player()` (o `Player` com os parâmetros do elo, D-010), `get_objective() -> String`, `objective_hold_seconds() -> float` (dados, ou o knob), `objective_progress() -> float` (0..1), `is_objective_met() -> bool`, `objective_condition() -> bool` (= `WaveObjectives.condition(get_objective(), snapshot(), get_params())` agora), `snapshot() -> Dictionary` (formato acima), `get_params()` (o `WaveParams` em uso).
- `get_towers() -> Array` (2 torres), `get_minions(team: String) -> Array` (`"ally"` / `"enemy"`, só vivos), `spawn_minion(team: String, pos: Vector3) -> Node3D` (põe um minion do time na posição; usado pelos testes), `get_enemy_laner() -> Node3D` (existe no objetivo `deny`; `null` nos outros).
- `get_cs() -> int` (last hits do jogador, `CsCounter`), `get_clock()` (`MatchClock`), `is_match_over()`.
- Navegação como no `CONTRATO_menu_resultado.md`: `scene_requested`, `auto_navigate`, `back_to_menu()`, Esc volta ao menu, `get_result()`, `get_result_screen()`.
- O progresso avança no `_physics_process` com o `delta` da física e para quando a partida acaba.

### Torre (cada item de `get_towers()`, Node3D)
- `team: String` (`"ally"` / `"enemy"`), `attack_range: float` (= `params.tower_range`).
- Atira (um tiro a cada `tower_attack_interval`) em minion do outro time ou no jogador (só a torre **inimiga** atira no jogador) dentro do alcance. Nunca atira no próprio time nem fora do alcance.
- Tiro no minion: `take_damage(tower_damage_minion, false)` (não dá CS). Tiro no jogador: `Player.take_hit(tower_damage_player, ...)`.
- Log `tower/shot` com `{"team": <time da torre>, "target": "minion" | "player"}`.
- Torres não são destruídas neste modo (ver dúvidas).

### Minions
- `Unit` (como `minion.gd`), com `team: String`. Waves automáticas: `wave_size` aliados e `wave_size` inimigos a cada `wave_interval` s, a primeira em `first_wave_delay`. Log `wave/spawned` com `{"team": ...}`.
- Com `minions_ai`: aliados andam no sentido `A → E`, inimigos `E → A`, lutam entre si e param no alcance da torre adversária.
- Last hit do jogador (`Player.command_attack`) conta CS; morte por torre/minion não conta.

### Laner inimigo (objetivo `deny`)
- `get_enemy_laner()`: Node3D com `cs: int`. Com `minions_ai`, anda até o aliado vivo mais próximo e dá o último golpe (cada kill dele soma `cs`). Com `minions_ai = false`, fica parado.

### Fim e resultado
- Objetivo cumprido → partida acaba na hora: log `wave/objective_met` (uma vez) e `match/ended` (uma vez). 5 min sem cumprir (D-008) → acaba com `met = false`.
- `MatchResult.wave(elo_played, objective, met: bool, seconds: float) -> Dictionary`: `mode = "wave"`, `elo_played`, `objective`, `met`, `seconds`, `rating = EloScore.rate_wave(1 if met else 0, 1, seconds)`.
- `EloScore.rate_wave(objectives_met: int, objectives_total: int, seconds: float) -> String`: 0 cumpridos (ou total ≤ 0) = ferro; todos cumpridos em ~0 s = desafiante; nunca piora com mais objetivos cumpridos; nunca piora com menos tempo; qualquer objetivo cumprido > ferro. Entradas fora do domínio limitadas (met > total conta como total, tempo negativo como 0). Valores intermediários a critério do implementador (constantes nomeadas).
- Tela de resultado (`resultado.tscn`) para `mode = "wave"`: mostra o nome de exibição do elo, o nome de exibição do objetivo, "cumprido" ou "não cumprido", e o tempo `m:ss`. "Jogar de novo" repete modo, elo e objetivo.

## Menu e Flow
- `Flow.MODE_SCENES["wave"] = "res://src/modes/wave/wave_mode.tscn"`.
- `Flow.build_mode(mode, elo, opts: Dictionary = {})`: `opts` é mesclado no `scenario_setup` (ex.: `{"objective": "recall"}`); 2 argumentos continuam valendo.
- Menu: botão **"Controle de Wave"** → `select_mode("wave")`. `select_objective(o)` / `get_objective()` (padrão `"freeze"`, desconhecido ignorado), um botão por objetivo com o nome de exibição. `start()` no modo wave passa `{"objective": get_objective()}`.
