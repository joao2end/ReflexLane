# Contrato: chefe no final de cada fase (D-134)

Escrito pelo agente **testador** antes do codigo (D-018, D-045). O implementador nao edita os testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-134** (chefe), D-023/D-025/D-037 (acerto reinicia a fase, reinicio volta tudo), D-024 (fases), D-029/D-055 (balanceamento por robos, reacao tipica do elo, rota de fuga), D-010 (dados por elo, nunca mais facil subindo), D-034 (sons de fase), D-002 (pool, pre-aquecimento, sem alocar por quadro), D-075 (nevoa), D-096 (submodos), D-105 (tipos de monstro), D-115 (anel de surgimento no mundo aberto), D-021 (log).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kiting/test_chefe_d134.gd` | Dados por elo (faixas, nunca mais facil), tipo/escala/nome em dados; API e pool montado antes do 1o quadro; limpar os comuns chama o chefe sem terminar a fase (Misto, Range, Melee); chefe derrubado termina a fase (sinal, log, som, abate); fase 5 so vence com o chefe; chefe = versao maior do tipo principal (vida, velocidade, telegrafia, meta, ChefeMarca, escala, nome) em cada submodo nas fases 1 e 5; surge fora da visao, andavel e alcancavel; vem ate a heroina; acerto dele reinicia a fase inteira e o mesmo chefe volta do pool; o chefe que surge vem do pool; barra no topo com nome e vida; aviso "Chefe!"; sem alocacao por quadro. |
| `tests/kiting/test_chefe_run_d134.gd` | Regras puras no `KitingRun`: etapa do chefe, fim da fase so com o chefe, reinicio sai da etapa, Survivor sem etapa, `on_phase_cleared` continua. |
| `tests/kiting/test_chefe_fuga_d134.gd` | D-055: chefe corpo a corpo mais lento que a heroina; o `KitingBot` com a reacao tipica de cada elo derruba o chefe de cada tipo de cada submodo sem levar acerto em >= 1 de 3 sementes; o robo perfeito derruba todos sem acerto. |
| `tests/submodos/test_chefe_survivor_d134.gd` | Survivor: um chefe a cada 120 s (dados), numeros do `base_elo`, fora da visao, junto do fluxo normal e fora do `max_alive`, no maximo um vivo, abate conta, proximo so no proximo intervalo, barra. |
| `tests/balanceamento/test_balanceamento_chefe.gd` | As partidas do `BalanceRunner` trazem um chefe por fase (robo perfeito derruba os 5 e vence em Misto/Range/Melee) dentro do orcamento medio por partida; o `KitingBot` nao tem codigo de chefe. |
| `tests/perf/test_preaquecimento.gd` (novo teste) | `test_kiting_preaquece_o_chefe`: materiais e cenas do chefe pre-aquecidos (Misto e Range). |
| `tests/_support/chefe_d134.gd` | Apoio (nao e teste): `is_boss`, `regulars`, `bosses`, `kill_living`, `kill_boss`, `clear_phase`. |

Rodar: `.\scripts\test.ps1 -Filter chefe` (pega todos os arquivos acima menos o pre-aquecimento), `-Filter test_preaquecimento`, e a suite inteira (balanceamento incluido, ~15 min).

## Dados

- **`EloParams`** (`res://data/elos.tres`, todo elo; Range/Melee via os multiplicadores de `kiting_submodos.tres`, como os outros campos): `boss_hp_mult` em [4; 6] (~5x), `boss_speed_mult` em [1,15; 1,35] (~1,25x), `boss_windup_mult` em [0,7; 0,95] (telegrafia/golpe um pouco mais rapido). Valores efetivos `KitingSubmodes.params(elo, sub)` de Misto, Range e Melee dentro das faixas. Nunca mais facil subindo (por submodo): `boss_hp_mult` e `boss_speed_mult` nao descem; `boss_windup_mult` nao sobe.
- **`KitingSubmodes`** (`res://data/kiting_submodos.tres`): `boss_types: Dictionary` = `{"misto": [5], "range": [5], "melee": [5]}` (tipo do chefe de cada fase; cada um e um dos tipos de `enemy_types_for_phase(p, sub)`; Melee so `"melee"`; Range nunca `"melee"`; Misto fase 1 = `"melee"`); `boss_scale: float` em [1,4; 2,2]; `boss_names: Dictionary` tipo -> nome na tela (nao vazio para todo tipo usado).
- **`SurvivorParams`** (`res://data/survivor.tres`): `boss_interval_s` = 120 (D-134); `boss_type` = `"melee"`.
- **Fuga (D-055)**: para todo submodo cujo chefe pode ser `"melee"` (e no Survivor com o `base_elo`), `enemy_move_speed x boss_speed_mult < player_move_speed` em todo elo. Hoje o Melee no Desafiante tem inimigo a 6,23 m/s e heroina a 6,5 m/s: com ~1,25x o chefe ficaria mais rapido. O implementador reajusta os dados do Melee (ex.: `player_move_speed`/`enemy_move_speed` por elo no submodo) mantendo os testes travados do Melee.

## KitingRun (puro)

- `static func boss_type_for_phase(p: int, submode: String) -> String` = `boss_types[sub][p - 1]`.
- `signal boss_called(phase: int)`; `is_boss_stage() -> bool`.
- `on_regulars_cleared()`: rodando, fora do Survivor e fora da etapa: entra na etapa do chefe e emite `boss_called(phase)` uma vez. Nao muda a fase.
- `on_boss_defeated()`: so na etapa: sai dela e termina a fase (mesmo efeito de `on_phase_cleared`: proxima fase ou `won` na 5). Fora da etapa, nada.
- `on_player_hit` (fora do Survivor) sai da etapa antes de `phase_restarted` (a fase inteira recomeca).
- `on_phase_cleared()` continua terminando a fase direto (testes travados de `KitingRun`).

## Modo Kiting

| API | Contrato |
| --- | --- |
| `get_boss() -> Node3D` | o chefe em campo, ou `null` |
| `get_boss_pool() -> Array` | chefes montados ao carregar (antes do 1o quadro, logo depois do `add_child`): pelo menos um por tipo de `boss_types` do submodo (Survivor: o `boss_type`); fora da arvore enquanto nao estao em campo |
| `get_boss_bar() -> Control` | barra grande do chefe |
| `get_boss_banner() -> Control` | aviso "Chefe!" |
| `signal boss_spawned(boss: Node3D)`, `signal boss_defeated(boss: Node3D)` | |

- **Chamada** (Misto/Range/Melee): no mesmo instante em que o ultimo inimigo comum da fase morre (dentro do `take_damage` que o matou), o chefe entra em `get_enemies()` (a mesma lista, no mesmo conteiner `Enemies`), `get_boss()` o devolve, `run.is_boss_stage()` fica verdadeiro, sinal `boss_spawned`, log `boss/spawn` `{"phase", "type", "submode", "x", "z", "hp"}`. A fase **nao** termina: sem `phase_cleared` (som), sem pausa entre fases, sem fase nova, nenhum comum novo enquanto ele vive.
- **Chefe**: um `KitingEnemy` (do tipo de `boss_type_for_phase`, com a IA do tipo), `enemy_type` = esse tipo, meta `"chefe"` = `true` (os comuns nao tem), `boss_name: String` = `boss_names[tipo]`, filho `ChefeMarca` (Node3D com geometria, marca visual propria), modelo (`Model`) `boss_scale` vezes a altura do comum do mesmo tipo (+-15%). Numeros (`p = get_params()`): `max_hp = enemy_max_hp x boss_hp_mult` (surge com vida cheia), `move_speed = enemy_move_speed x boss_speed_mult`, telegrafia x `boss_windup_mult` (`attack_windup` do corpo a corpo; `windup` do atirador/Gosmento/Atordoador = `ranged_windup`/`goo_windup`/`stun_windup` x mult). `enemies_passive` vale para ele. Dano de ataque e alcance = os do tipo.
- **Onde**: no anel de surgimento da D-115 em volta da heroina: distancia no chao `> vision_radius` e `<= vision_radius + spawn_ring.y` (+0,6), ponto andavel, caminho a pe ate ela (`TerrainMap.find_path` chega a <= 1 m). Vem ate ela como os outros.
- **Derrubado**: sai de `get_enemies()`, `get_boss()` = null, sinal `boss_defeated`, log `boss/defeated` `{"phase", "type", "submode", "by_player"}`, conta abate (`get_kills`) quando pela heroina, `run.on_boss_defeated()` -> som `phase_cleared`, pausa entre fases e fase seguinte (ou `won` na 5, com a tela de resultado). A barra some (<= 3 quadros).
- **Acerto do chefe** (golpe, tiro, poca... qualquer dano, D-025): segue a regra da fase (D-023/D-037) e a **fase inteira** recomeca: o chefe sai de campo (volta ao pool, fora da arvore), barra e aviso somem, os comuns da fase voltam (mesmos tipos e posicoes do inicio da fase), a heroina volta ao inicio. Limpando os comuns de novo, o **mesmo** chefe (mesma instancia) volta com vida cheia.
- **HUD**: barra visivel so com chefe em campo, no topo (topo do retangulo < 20% da altura da tela), centralizada (centro entre 25% e 75% da largura), larga (> 25% da largura); tem um `Label` com o `boss_name` e um `Range` (`ProgressBar`/`TextureProgressBar`) com `hp / max_hp` (+-0,02, em ate 2 quadros). Aviso: visivel em ate 2 quadros do surgimento, com o texto "Chefe!", some sozinho entre 1 e 4 s.
- **Survivor**: um chefe quando o relogio da partida passa de cada multiplo de `boss_interval_s` (120, 240, ...), desde que nao haja chefe vivo (no maximo um; pular o relogio nao cria varios). Tipo `boss_type`, numeros do `Difficulty.params(base_elo)` com os mesmos multiplicadores (movimento = `enemy_move_speed x boss_speed_mult`, sem o multiplicador da curva). Fora da visao, andavel (anel). Junto do fluxo normal: nao conta no `max_alive`, nao mexe nos acumuladores de tipo nem no intervalo dos surgimentos. Derrubado: abate, `boss/defeated`, a partida continua. Acerto dele so tira vida (regra do Survivor). Log `boss/spawn` com `"submode": "survivor"` (e `"phase": 0`). Barra e aviso valem.

## Performance (D-002)

- Chefes em pool, montados ao carregar (`get_boss_pool()`); o chefe que surge e um deles, inclusive nas fases seguintes e no reinicio (nenhum `KitingEnemy` novo durante a partida).
- Materiais e cenas do chefe (modelo maior, `ChefeMarca`, telegrafias, barra) em `get_prewarm_list()` ou visiveis antes do 1o quadro (`test_kiting_preaquece_o_chefe`).
- Sem alocar por quadro: nas funcoes `_process*`, `_physics_process*`, `tick*`, `update*`, `follow*`, `advance*` dos scripts do chefe, da barra e do aviso (e bases, fora `addons/`) nada de `.new(`, `.duplicate(`, `.instantiate(`, `load(`, construtor de Array/Packed*Array, `.append(`, `.push_*(`, `.insert(`, `.resize(` nem `[]`/`{}`; e nenhum no novo no modo em 30 quadros com o chefe andando e levando dano.
- O gerente roda o perf do mapa do Kiting antes de juntar.

## Balanceamento (robos)

- Os testes travados de `tests/balanceamento/` (Misto 10 sementes, Range e Melee 5) **nao mudam**: as mesmas metas (40-80% no proprio elo, menos dois acima, escada monotona, perfeito vence) e o mesmo orcamento de tempo por partida/arquivo, agora com os chefes. O implementador reajusta os dados (`elos.tres`, `kiting_submodos.tres`, `survivor.tres`), respeitando as faixas da D-134 acima.
- O `KitingBot` enfrenta o chefe com a logica que ja tem (ele e um inimigo do tipo dele em `get_enemies()`): o codigo do robo nao pode citar "chefe"/"boss". Nao muda a tabela de reacao, a precisao, o jitter, as faixas, as sementes nem o runner.

## Testes travados alterados (D-134 contradiz "a fase acaba quando os comuns morrem")

Todos passam a derrubar o chefe tambem (apoio `tests/_support/chefe_d134.gd`, `clear_phase`/`kill_boss`); o que cada um prova nao muda. Sem chefe (hoje), o apoio se comporta como antes, por isso continuam verdes.

| Arquivo | Mudanca | Por que |
| --- | --- | --- |
| `tests/kiting/test_kiting_mode.gd` | `test_matar_inimigos_da_fase_avanca_para_2_inimigos` usa `clear_phase` | a fase 2 so comeca com o chefe derrubado |
| `tests/kiting/test_inimigo_atirador.gd` | `test_atirador_morre_e_a_fase_avanca` derruba o chefe depois do atirador | idem |
| `tests/submodos/test_submodos_kiting.gd` | `test_modo_melee_proxima_fase_continua_so_corpo_a_corpo` usa `clear_phase` | idem |
| `tests/ui/test_resultado.gd` | `test_kiting_vencido_abre_resultado` e `test_kiting_tempo_esgotado_abre_resultado` usam `clear_phase` | vencer a fase 5 / passar da 1 exige o chefe |
| `tests/_support/progress_test.gd` | `CHEFE`; `win_kiting` usa `clear_phase` | idem (usado pelo historico, progressao, arsenal) |
| `tests/som/test_sfx.gd` | `phase_cleared`/`match_end` depois do chefe | D-034: o som de fase vencida sai quando a fase acaba (chefe) |
| `tests/arsenal/test_missoes_partida.gd` | fases vencidas com `clear_phase` (4 testes) | as missoes de fase contam a fase vencida, que agora exige o chefe |
| `tests/perf/test_preaquecimento.gd` | `test_kiting_preaquece_os_atiradores_da_fase_3` derruba o chefe da fase 2 (o atirador procurado nao pode ser o chefe); teste novo do chefe | idem; D-002 para o chefe |
| `tests/kiting/test_travadas_d123.gd` | `test_quadro_da_fase_seguinte_cabe_no_orcamento`: conta so os comuns mortos, mede o quadro da ultima morte (surgimento do chefe) e o da morte do chefe | a busca do ponto do chefe tambem cabe no orcamento do quadro |
| `tests/bugs/test_bugs_usuario_1.gd` | `_phase2_ready` e `_kite_bot` derrubam o chefe direto | o Bug 1 e sobre matar os comuns com input real; o chefe nao faz parte dele |
| `tests/submodos/test_survivor.gd` | `_collect_spawns` ignora o chefe; `test_respeita_o_limite_de_vivos` conta so os comuns | o chefe do Survivor nao e surgimento da curva e nao ocupa vaga do `max_alive` |

`tests/kiting/test_kiting_run.gd` nao muda: `on_phase_cleared` continua terminando a fase direto.

## Leituras do testador (a confirmar pelo gerente)

1. Reinicio no acerto do chefe = **a fase inteira** (comuns de volta, chefe sai), como proposto; o chefe volta quando os comuns caem de novo.
2. O chefe entra **no mesmo instante** da morte do ultimo comum (sem pausa); o aviso "Chefe!" marca a entrada.
3. Dano e alcance do chefe = os do tipo (D-134 nao pede mais dano).
4. Survivor: chefe do tipo corpo a corpo, sem o multiplicador de velocidade da curva (senao passaria da heroina no teto), fora do `max_alive`, no maximo um vivo; se ainda estiver vivo no proximo multiplo de 120 s, aquele chefe nao vem.
5. Abate do chefe conta como abate (missoes, Survivor). Se o chefe solta item (D-133) nao esta fixado aqui.
6. Sem som proprio do chefe (D-134 nao pede); pode entrar depois.
7. No Melee, a regra de fuga (chefe mais lento que a heroina) exige reajustar os dados do Desafiante e talvez Grao-Mestre/Diamante.
