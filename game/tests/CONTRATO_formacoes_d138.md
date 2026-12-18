# Contrato: formações de inimigos por leva (D-138)

Escrito pelo agente **testador** antes do código (D-018, D-045, D-140). Base: `main` d74db30. Depende da **D-136** (níveis `facil`/`medio`/`dificil`/`expert`, `Difficulty.level_params`, `KitingSubmodes.level_params`, `scenario_setup {"level"}`; ver `CONTRATO_dificuldade_d136.md`), que ainda não está no `main`: alguns testes ficam vermelhos também por isso. O implementador não edita os testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-138** (+ Complemento), D-134 (chefe), D-136 (níveis), D-055/D-064 (sempre escapável, reação típica), D-059 (separação), D-023/D-037 (reinício volta tudo), D-096 (submodos), D-115 (anel de surgimento), D-002 (sem alocar por quadro), D-021 (log).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kiting/test_formacoes_dados_d138.gd` | Dados em `formacoes.tres` (5 formações, chaves de layout/comportamento), API estática, compatibilidade por submodo, papéis (`can_form`/`roles`), plano por fase (simples → combinadas, tier não desce), escolta no chefe e tipo da escolta por submodo, sorteio determinístico do Survivor, escala por nível (nunca mais fácil; = base × multiplicador), **geometria de fuga** (brecha ≥ `min_escape_gap_deg` e rota pela brecha a ≥ `escape_clearance_m` de todos, em vários raios, direções e no cerco fechando até o raio mínimo), forma de cada layout (anel, linha + fila de trás, cunha, dois grupos opostos, escolta em volta do chefe) e **tempo de aviso** de cada ação forte em todo nível/submodo. |
| `tests/kiting/test_formacoes_d138.gd` | Modo real: cada fase entra na formação do plano (log, papéis, slots); `"formation"` no cenário força a formação; fora da visão e andável; reinício volta a mesma formação; passivos parados; cerco fecha devagar, sincronizado, com brecha; melee seguram a formação até o engajamento; ranged atrás da linha e reposicionam quando ela cai; salva da barreira com carga; cunha carrega (brilho crescente, parada) e investe reto e muito rápido; pinça corre em arco e os grupos se encontram; chefe entra com escolta (e ela sai quando ele cai); escolta canaliza círculo que cresce e explode; Survivor em formação sorteada. |
| `tests/perf/test_formacoes_sem_alocacao_d138.gd` | D-002: scripts de formação e dos inimigos em formação sem alocação nas funções por quadro; nenhum nó novo em 60 quadros com cerco e cunha em ação. |
| `tests/balanceamento/test_balanceamento_formacoes_d138.gd` | As partidas do `BalanceRunner` (robô perfeito, nível Médio, 1 semente) entram em formação (cada fase do plano + escolta), o robô vence dentro do orçamento médio por partida, e o `KitingBot` não tem código de formação. Não duplica as suítes de balanceamento. |

Rodar: `.\scripts\test.ps1 -Filter formacoes` (os quatro arquivos). As suítes travadas de balanceamento (`test_balanceamento*.gd`, ~15 min) **precisam continuar passando** com as formações; o gerente as roda em série antes de juntar (D-140).

## Dados — `res://data/formacoes.tres`

### `res://src/core/enemy_formation.gd` — `class_name EnemyFormation extends Resource`

| Campo | Tipo | Regra |
| --- | --- | --- |
| `id` | `String` | `cerco`, `barreira`, `cunha`, `pinca`, `escolta` (sem acento) |
| `tier` | `int` | 1 simples (`cerco`, `pinca`), 2 combinada (`barreira`, `cunha`), 3 chefe (`escolta`) |
| `submodes` | `PackedStringArray` | submodos que aceitam (ver abaixo) |
| `min_units` | `int` | ≥ 1; cabe na fase onde o plano a usa |
| `layout` | `Dictionary` | regras de disposição (chaves abaixo), todas > 0 |
| `behavior` | `Dictionary` | números de comportamento base (chaves abaixo), todos > 0 |
| `level_mult` | `Dictionary` | `nivel -> {chave de behavior: multiplicador}` para os 4 níveis (chave ausente = 1) |

Chaves obrigatórias:

| Formação | `layout` | `behavior` |
| --- | --- | --- |
| cerco | `gap_deg` (largura angular da brecha), `min_radius` (raio onde o anel para de fechar, < 13 m) | `engage_range`, `pace_mult` (< 1, passo lento), `close_rate` (m/s que o raio encolhe) |
| barreira | `spacing` (entre vizinhos da linha), `rank_gap` (fila ranged atrás da linha melee) | `engage_range`, `pace_mult`, `step_distance`, `step_pause_s` (passos curtos), `volley_charge_s` (carga da salva), `volley_window_s` |
| cunha | `spacing`, `wedge_angle_deg` | `engage_range`, `pace_mult`, `charge_seconds`, `dash_speed`, `dash_distance`, `dash_half_width`, `recover_seconds` |
| pinca | `flank_angle_deg`, `spacing` | `engage_range`, `pace_mult`, `arc_speed_mult` (≥ 1, correm em arco) |
| escolta | `radius` (dos guardas ao chefe), `escort_units` (1 a 4) | `engage_range`, `pace_mult`, `channel_seconds` (o círculo cresce), `aoe_radius`, `aoe_cooldown_s` |

**Nunca mais fácil subindo de nível**: `pace_mult`, `close_rate`, `dash_speed`, `arc_speed_mult`, `aoe_radius` não descem; `step_pause_s`, `volley_charge_s`, `charge_seconds`, `channel_seconds`, `aoe_cooldown_s`, `recover_seconds` não sobem. O Expert difere do Fácil em pelo menos um número de cada formação.

### `res://src/core/enemy_formations.gd` — `class_name EnemyFormations extends Resource` (instância em `formacoes.tres`)

| Campo | Regra |
| --- | --- |
| `entries: Array[EnemyFormation]` | as 5, sem repetir |
| `phase_plan: Dictionary` | `"misto"/"range"/"melee" -> 5 ids` (fase 1..5) |
| `boss_formation: String` | `"escolta"` |
| `survivor_pool: PackedStringArray` | ≥ 3 ids, sem `escolta` |
| `survivor_wave_units: int` | 2 a 6: quantos surgimentos seguidos do Survivor formam uma leva |
| `escort_types: Dictionary` | `misto -> "ranged"`, `range -> "ranged"` (nunca melee), `melee -> "melee"` |
| `min_escape_gap_deg: float` | [45; 150] |
| `escape_clearance_m: float` | ≥ 2,45 (alcance do golpe 1,6 + corpos 0,45 + 0,4) |
| `slot_tolerance_m: float` | [0,2; 2]: distância máxima de um inimigo em `hold` ao seu slot |

Compatibilidade (`submodes`): Misto aceita as 5; **Range** só `cerco`, `pinca` (+ `escolta`); **Melee** `cerco`, `pinca`, `cunha` (+ `escolta`), nunca `barreira`; **Survivor** sorteia entre `cerco`, `barreira`, `cunha`, `pinca`.

Plano sugerido (o teste só cobra as regras): Misto `[cerco, pinca, barreira, cunha, barreira]`; Range `[cerco, cerco, pinca, pinca, cerco]`; Melee `[cerco, pinca, cerco, cunha, cunha]`. Regras: id conhecido, nunca `escolta`, compatível com o submodo, `can_form` com os tipos da fase, `min_units` cabe, tier não desce ao longo das fases, fase 1 tier 1, pelo menos 2 formações distintas por submodo, e o Misto termina em tier 2 (combinada).

### API estática (`EnemyFormations`)

```gdscript
static func get_default() -> EnemyFormations                  # em cache
static func ids() -> PackedStringArray
static func get_formation(id: String) -> EnemyFormation        # null se desconhecido
static func allowed_for(submode: String) -> PackedStringArray  # ids cujo `submodes` tem o submodo
static func formation_for_phase(phase: int, submode: String) -> String   # phase_plan[sub][phase-1]
static func can_form(id: String, types: Array) -> bool
static func roles(id: String, types: Array) -> PackedStringArray
static func layout_slots(id: String, types: Array, hero: Vector3, toward: Vector3, radius: float, closing: float = 0.0) -> Array   # Array[Vector3]
static func behavior(id: String, level: String) -> Dictionary  # base x level_mult[level]; {} para nível desconhecido (nome de elo não é nível)
static func survivor_formation(wave_index: int, seed: int) -> String   # determinístico, sempre do survivor_pool
```

- `can_form`: lista vazia nunca forma (fora escolta); `barreira` precisa de ≥ 1 melee **e** ≥ 1 não-melee; `cunha` precisa de ≥ 1 melee (a ponta; sozinha forma); `pinca` precisa de ≥ 2; `cerco` ≥ 1.
- `roles` (um por inimigo, na ordem de `types`): cerco `anel`; barreira melee `guarda`, não-melee `salva`; cunha 1ª melee `ponta`, demais `flanco`; pinça `pinca_a`/`pinca_b` (grupos equilibrados, diferença ≤ 1); escolta `escolta`.
- `layout_slots`: um slot por inimigo, determinístico. `toward` = direção unitária (chão) da heroína para o lado de onde a leva vem; `radius` = distância da âncora (anel de surgimento). Cerco: todos a `radius` dela (`closing` 1 = `min_radius`, interpolado), com a brecha de `gap_deg`. Barreira: melee numa linha perpendicular a `toward`, ranged ≥ `rank_gap` mais longe dela (projeção em `toward`). Cunha: a ponta é a mais próxima dela e os flancos ficam atrás e dos dois lados. Pinça: os dois grupos separados por ≥ 120° vistos dela. Escolta: os guardas a `radius` (layout) do chefe, que fica em `hero + toward × radius` (argumento).
- **Fuga (geométrica)**: para toda formação, tipos de toda fase/submodo que a aceita, `radius` 13 e 16 m, duas direções e `closing` 0 / 0,5 / 1 (o chefe incluído na escolta): o maior setor vazio visto dela ≥ `min_escape_gap_deg`, e a semirreta pelo meio desse setor passa a ≥ `escape_clearance_m` de todos.

### Tempo de aviso (todo nível × submodo que aceita; heroína/inimigo = `KitingSubmodes.level_params(level, sub)`; reação D-136: 400/300/200/140 ms)

- Em formação ninguém anda mais rápido que ela: `pace_mult × enemy_move_speed < player_move_speed`.
- Cerco: `pace_mult < 1`; `close_rate < player_move_speed`.
- Barreira: avanço médio `step / (step / (pace × v_inimigo) + step_pause_s) < player_move_speed`; `volley_charge_s ≥ reação`.
- Cunha: `charge_seconds ≥ reação + (dash_half_width + 0,4) / player_move_speed` (dá para sair da linha andando); `dash_speed ≥ 2 × enemy_move_speed` e `> player_move_speed` (muito rápida).
- Pinça: `arc_speed_mult ≥ 1`.
- Escolta: `channel_seconds ≥ reação + aoe_radius / player_move_speed` (o círculo nasce centrado nela; dá para sair andando).

## Modo Kiting

### Cenário (`scenario_setup`)
- `"formation": id` força a formação da fase inicial (testes e harness), se `can_form` com os tipos; senão é ignorado com aviso.
- `"enemies"` + `"formation"`: as posições dadas viram os slots (a formação é atribuída, os papéis vêm de `roles`).
- `"level"` (D-136) escolhe a escala de `behavior(id, level)`; Survivor usa o `base_level` dele.
- `enemies_passive: true` congela a formação também (nada anda, nada carrega).

### API do modo
| API | Contrato |
| --- | --- |
| `get_formation_id() -> String` | formação da leva atual (`""` sem leva) |
| `get_formation_info() -> Dictionary` | `{"id", "toward": Vector3, "radius": float, "anchor": Vector3, "phase": int}` da leva atual; `layout_slots(id, tipos, posição dela no surgimento, toward, radius)` = slots ideais |
| `signal formation_started(id: String)` | uma vez por leva (fase, reinício, leva do Survivor, escolta do chefe) |

### API do inimigo (`KitingEnemy` e derivados)
| API | Contrato |
| --- | --- |
| `formation_id: String` | `""` fora de formação |
| `formation_role: String` | papel de `roles()` |
| `formation_state: String` | `hold` (no slot, a formação anda junta), `engage` (saiu para atacar), `charge`, `dash`, `recover` (cunha), `channel` (escolta), `reposition` (ranged sem a linha melee) |
| `formation_group: int` | pinça: 0 = `pinca_a`, 1 = `pinca_b`; demais 0 |
| `get_formation_slot() -> Vector3` | slot alvo atual (mundo) |
| `get_formation_telegraph() -> Node3D` | o aviso visual do papel (brilho da ponta, círculo da escolta); `null` se o papel não tem; visível só durante a carga/canalização; montado antes (pool) |
| `get_telegraph_progress() -> float` | 0..1 crescendo durante a carga/canalização; 0 fora |

### Log (`Log.event("formation", ...)`)
- `start` `{"id", "phase", "submode", "units"}` (Survivor: `"phase": 0`, `"submode": "survivor"`).
- `telegraph` `{"id", "action", "x", "z", "seconds"}` antes de cada ação forte; `action` ∈ `dash`, `aoe`, `volley`.
- `action` `{"id", "action", "x", "z"}` (+ `"radius"` na `aoe`, + `"shooters"` na `volley`): sai pelo menos `charge_seconds` / `channel_seconds` / `volley_charge_s` (− 2 quadros) depois do `telegraph`.
- `engage` `{"id", "role"}` quando um melee sai da formação; `broken` `{"id"}` quando a linha melee cai.

### Comportamentos (Complemento da D-138)
- **Entrada**: na fase `p` do submodo `sub`, `formation_for_phase(p, sub)`; a leva nasce nos slots de `layout_slots` ajustados ao chão (≤ 2,5 m do slot ideal), no anel da D-115 (fora da visão, andável, alcançável). O reinício (D-037) volta a mesma formação e as mesmas posições.
- **Cerco**: todos os slots no mesmo raio (±0,05), fechando no máximo `close_rate` (em 1,5 s: encolhe > 0,1 m e ≤ `close_rate × 1,5 + 0,1`), cada um a ≤ `slot_tolerance_m` do slot, estado `hold`, e a brecha dos slots continua ≥ `min_escape_gap_deg`.
- **Melee seguram a formação**: com ela longe, `hold` e a ≤ `slot_tolerance_m` do slot. Ela a ≤ `engage_range` de um melee → em ≤ 0,5 s ele vira `engage` (log `engage` com o papel).
- **Barreira**: ranged (`salva`) atrás da linha (projeção em `toward` ≥ a do melee mais avançado − 0,3 m). Mortos todos os `guarda`, em ≤ 0,5 s log `broken` e os ranged ficam `reposition`. Salva: com ela no alcance dos atiradores, `telegraph volley` → `action volley` (`shooters` ≥ 2) depois de `volley_charge_s`.
- **Cunha**: com ela no `engage_range`, a ponta entra em `charge`: telegrafia visível, `get_telegraph_progress()` crescendo, ponta parada (≤ 0,1 m). Depois de `charge_seconds`, `dash`: velocidade ≥ 0,8 × `dash_speed`, em linha reta (desvio ≤ 0,25 m), percurso ≤ `dash_distance` + 0,5; depois `recover`/`engage`. Fora da carga o brilho some. Acertar a heroína na investida conta como acerto corpo a corpo (D-025).
- **Pinça**: grupos 0/1; em 1,5 s cada centróide se aproxima dela e gira ≥ 10° em volta dela (arco), e a separação angular entre os grupos cai ≥ 10° (eles se encontram).
- **Escolta** (fase do chefe, Misto/Range/Melee): no instante em que o chefe entra (D-134), entram `escort_units` guardas do `escort_types[sub]`, papel `escolta`, a ≤ `radius` + 2,5 m dele, `get_formation_id() == "escolta"`. Com ela perto (≤ `engage_range`), um guarda entra em `channel`: círculo no chão centrado onde ela estava (≤ 1 m), visível, crescendo; explode depois de `channel_seconds` com raio `aoe_radius` (log `action aoe`). Dano dela dentro do círculo = acerto (D-025). **Quando o chefe cai, a escolta sai de campo junto** (não conta abate) e a fase termina como na D-134.
- **Survivor**: os surgimentos vêm em levas de `survivor_wave_units`, cada leva numa formação de `survivor_formation(índice da leva, semente)`; o ritmo (`spawn_interval_s`, `max_alive`) não muda: cada inimigo da leva entra no seu slot quando surge. O chefe do Survivor continua sozinho (sem escolta).

## Performance (D-002)
- Lógica de formação em scripts com `formation`/`formac` no nome dentro de `game/src/` (pelo menos um). Nas funções por quadro (`_process*`, `_physics_process*`, `tick*`, `_tick*`, `update*`, `_update*`, `follow*`, `_follow*`, `advance*`, `_advance*`) desses scripts e da cadeia de scripts dos inimigos: nada de `.new(`, `.duplicate(`, `.instantiate(`, `load(`, construtor de Array/Packed*Array, `.append(`, `.push_*(`, `.insert(`, `.resize(`, `[]`/`{}`.
- Telegrafias (brilho, círculo) montadas ao carregar/surgir, em pool: nenhum nó novo no modo em 60 quadros com o cerco fechando e a cunha carregando/investindo. Materiais delas no `get_prewarm_list()`.
- O gerente roda o perf do mapa do Kiting antes de juntar.

## Balanceamento (D-136/D-055)
- As suítes travadas (`test_balanceamento.gd`, `_range`, `_melee`, `_chefe`, `_mundo_aberto`, `test_chefe_fuga_d134.gd`) **não mudam** e precisam passar com as formações; o implementador reajusta `formacoes.tres` (e, se preciso, os dados dos níveis dentro das regras da D-136), nunca os testes.
- O `KitingBot` não ganha código de formação (não cita `formation`, `formacao`, `cerco`, `barreira`, `cunha`, `pinca`, `escolta`).

## Testes travados alterados (D-138 contradiz)

| Arquivo | Mudança | Por quê |
| --- | --- | --- |
| `tests/kiting/test_chefe_d134.gd` | `test_limpar_os_comuns_chama_o_chefe_e_nao_termina_a_fase`: "só o chefe em campo" e "nenhum comum novo" contam os inimigos **fora da escolta** (`_no_escort`) | D-138: a fase do chefe entra com a escolta em volta dele |
| `tests/kiting/test_mundo_aberto_jogo.gd` | `test_fases_nascem_em_anel_fora_da_visao_alcancaveis`: o arco mínimo `spawn_min_spread_deg` só vale quando a formação da leva é espalhada (`cerco`, `pinca`) ou não há formação | D-138: barreira e cunha entram de um lado só; o resto do teste (anel, visão, andável, caminho) continua valendo para toda formação |

`find_spawn_points` (D-123) não muda: continua a busca de anel espalhado e o orçamento de tempo dela.

## Leituras do testador (a confirmar pelo gerente/usuário)

1. **Fase 1 com 1 inimigo**: o plano usa uma formação simples que forma com 1 (`cerco` de um; `cunha` só com a ponta é tier 2, então fica para depois).
2. **Compatibilidade**: Range = `cerco`, `pinca`; Melee = `cerco`, `pinca`, `cunha`; Survivor = as 4 de leva. A escolta vale nos três submodos de fase; no Melee os guardas são melee (não canalizam área: o "poder de área" é dos guardas ranged).
3. **Escolta sai quando o chefe cai** (sem contar abate) e a fase termina como na D-134; o chefe do Survivor continua sem escolta (o teste travado do Survivor conta o chefe fora do fluxo e do `max_alive`).
4. **"Combinada"** = tier 2 (`barreira`, `cunha`: papéis melee e ranged distintos); o Misto termina em combinada; Range/Melee só precisam não regredir.
5. **Survivor**: leva = `survivor_wave_units` surgimentos seguidos, no ritmo de hoje (não muda `spawn_interval_s` nem `max_alive`).
6. **Fuga**: brecha mínima e folga da rota em dados globais; tempos de aviso ≥ reação do nível + tempo de sair andando (círculo centrado nela; linha da investida com meia largura `dash_half_width`).
7. **Risco de balanceamento**: escolta + chefe deixam a fase do chefe mais difícil; `test_chefe_fuga_d134.gd` (robô típico derruba o chefe sem levar acerto em ≥ 1 de 3 sementes) pode pedir escolta menor nos níveis baixos (`escort_units`, `aoe_radius`, `channel_seconds`).

## Emenda D-147 (gerente)

- O Fácil não fecha a faixa 40–80% só com `formacoes.tres` (Misto 30%, Range 100%, Melee 88%). O implementador pode reajustar os **dados do Fácil** por submodo (linha `bronze` de `elos.tres` / do nível e a coluna do Fácil em `kiting_submodos.tres`), respeitando as invariantes de `test_facil_mais_facil_que_medio_em_todo_submodo` (ver `CONTRATO_dificuldade_d136.md`, emenda D-147). O Médio continua travado como está; Difícil e Expert também.
- O orçamento médio por partida das suítes travadas sobe de 2,5 s para 3,0 s (e o teto de partida única de 2,0 s para 2,4 s); inclui `test_balanceamento_formacoes_d138.gd`. Os tetos por arquivo/suíte ficam iguais.
