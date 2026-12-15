# Contrato: Gosmento, Atordoador e o E do Kiting como escudo (D-105)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018, D-045). O implementador nao edita os testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-105** (Gosmento, Atordoador, E = escudo no Kiting), D-010/D-029/D-055 (dados por elo, nunca mais facil subindo, escape com a reacao tipica do elo), D-021 (log), D-023/D-025/D-037 (acerto reinicia a fase, todo dano conta, reinicio volta tudo), D-030/D-082 (atirador), D-034/D-058/D-081/D-087 (som), D-044 (barra), D-067 (carta de Recarga), D-073 (projeteis com nucleo e rastro), D-075 (nevoa), D-080 (ataques no tempo da batida), D-093 (coletaveis, aprimoramento de recarga), D-096 (submodos), D-099 (E do Reflexo continua a Investida), D-102 (pausa), D-002 (pool, pre-aquecimento).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kiting/test_monstros_d105.gd` | Dados do Gosmento e do Atordoador em todo elo (faixas, nunca mais facil, escape com a reacao do elo); gosma telegrafada (marca no ponto de queda, arco, queda no tempo), poca (raio, duracao, lentidao, dano por tique, ~1 s depois de sair, nao acumula entre pocas, multiplica com o W), no Misto o 1o tique reinicia a fase; projetil atordoante (lento, reto, atordoa 1 s, nao conta acerto), heroina atordoada (nao anda, nao ataca, nao usa habilidade; ordens de movimento/ataque retomam depois, habilidades sao descartadas); escape de verdade (ferro e desafiante); IA dos dois (anda ate o alcance, telegrafa, solta); setup com os tipos; reinicio e pausa; logs e sons; pools; visuais distintos e pre-aquecidos. |
| `tests/kit/test_escudo_e.gd` | E do Kiting = escudo: dados, `cast_e` sem alvo, tecla E, recarga (carta e aprimoramento valem), bloqueia tiro do atirador, projetil atordoante (varios) e a gosma que cairia nela; nao bloqueia corpo a corpo, nao remove poca nem protege dela; visual e HUD "Escudo da Maré"; reinicio derruba; Reflexo continua a Investida (guarda D-099). |
| `tests/submodos/test_composicao_d105.gd` | Composicao das fases em dados: Misto fases 1-2 inalteradas e os novos tipos "de uma fase alta em diante"; Range inclui os novos tipos (fase 1 = 1 atirador); Melee so corpo a corpo; o modo cria esses tipos (e o reinicio tambem); Survivor introduz os novos tipos pela curva (0 no inicio, > 0 no teto). |
| `tests/visual/test_projeteis_vfx_d105.gd` | D-073 nos projeteis novos: nucleo emissivo + rastro do atordoante e da gosma, impacto do atordoante, cor do atordoante distinta do tiro de fogo. |

Rodar: `.\scripts\test.ps1 -Filter test_monstros_d105`, `-Filter test_escudo_e`, `-Filter test_composicao_d105`, `-Filter test_projeteis_vfx_d105`, e a suite inteira (balanceamento incluido).

## Tipos de inimigo

- `KitingRun.ENEMY_GOO = "goo"` (Gosmento) e `KitingRun.ENEMY_STUNNER = "stunner"` (Atordoador), alem de `"melee"` e `"ranged"`.
- `scenario_setup` aceita `{"pos": [x, y, z], "type": "goo" | "stunner"}` em `enemies` (como o atirador). `enemy_type` da instancia e o tipo. `enemies_passive` vale para eles (nao andam, nao telegrafam, nao lancam).
- Os dois estendem `KitingEnemy` (aparecem em `get_enemies()`/`Enemies`, `take_damage`, `died`, `is_winding_up()`, filho `Telegraph` (Node3D) visivel **so** durante a telegrafia). Vida, dano de toque e velocidade de andar usam `enemy_*`.
- IA (como o atirador): anda ate ficar a no maximo o proprio alcance da heroina (`goo_attack_range` / `stun_attack_range`), para e telegrafa (com ela parada, a telegrafia comeca a uma distancia entre `0,75 x alcance` e `alcance + 0,1`), depois solta mirando **a posicao dela no instante da soltura**. Nao comeca ataque com ela invisivel; o inicio do ataque cai na grade da batida (D-080), como os outros.
- Visual distinto (D-105): cada um dos 4 tipos tem uma "assinatura" visual diferente (conjunto de malhas do modelo e/ou cor do `material_overlay`), nenhum igual ao corpo a corpo nem ao atirador.

## Dados (`EloParams`, `res://data/elos.tres`, todos os elos)

Gosmento: `goo_attack_range`, `goo_windup`, `goo_flight_seconds` (soltura -> queda, fixo, nao depende da distancia), `goo_attack_cooldown`, `goo_puddle_radius`, `goo_puddle_seconds`, `goo_slow` (fracao tirada da velocidade), `goo_tick_damage`, `goo_tick_interval`, `goo_linger_seconds`.
Atordoador: `stun_attack_range`, `stun_windup`, `stun_projectile_speed`, `stun_projectile_radius`, `stun_attack_cooldown`, `stun_seconds`.

| Regra | |
| --- | --- |
| todos > 0 | |
| `goo_slow` | em [0,30; 0,50] (≈40%) |
| `goo_linger_seconds` | em [0,7; 1,3] (≈1 s) |
| `goo_puddle_seconds` | em [2; 8] ("alguns segundos") |
| `goo_puddle_radius` | em [0,8; 2,5] m |
| `goo_tick_interval` | em [0,2; 1,0] s |
| alcances | `> KitingEnemy.ATTACK_RANGE` e `<= vision_radius - 3` (ele fica visivel ao atacar, D-075/D-082) |
| `stun_seconds` | **= 1,0** (D-105) |
| `stun_projectile_speed` | `<` `ranged_projectile_speed` do mesmo elo (mais lento) |
| `stun_windup` | `>= max(0,4; ranged_windup)` do mesmo elo (bem telegrafado) |
| **escape da gosma** (Misto e Range: `KitingSubmodes.params(elo, sub)`) | `goo_flight_seconds >= reacao(elo) + (goo_puddle_radius + Player.BODY_RADIUS + 0,1) / player_move_speed` |
| **escape do atordoante** (idem) | `(stun_attack_range / stun_projectile_speed - reacao(elo)) x player_move_speed >= stun_projectile_radius + Player.BODY_RADIUS + 0,1` |
| nunca mais facil subindo (Ferro -> Desafiante) | gosma: `flight`, `windup`, `cooldown`, `tick_interval` nao sobem; `radius`, `puddle_seconds`, `slow`, `tick_damage`, `linger` nao descem. Atordoante: `windup`, `cooldown` nao sobem; `speed`, `radius` nao descem |

`reacao(elo)` = `BalanceRunner.TYPICAL_REACTION_MS[elo] / 1000` (D-055).

## Modo Kiting: API nova

| Metodo | Contrato |
| --- | --- |
| `get_params() -> EloParams` | os numeros em uso (com os multiplicadores do submodo; no Survivor, os do `base_elo`) |
| `fire_goo(from: Vector3, to: Vector3, by := "test") -> Node3D` | lanca uma gosma de `from` que cai em `to` depois de `goo_flight_seconds` (o mesmo caminho que o Gosmento usa) |
| `fire_stun(from: Vector3, to: Vector3, by := "test") -> Node3D` | dispara um projetil atordoante de `from` na direcao de `to` (o mesmo que o Atordoador usa) |
| `spawn_puddle(at: Vector3, seconds := -1.0, by := "test") -> Node3D` | cria uma poca em `at` (`seconds < 0` = `goo_puddle_seconds`) |
| `get_goo_throws() -> Array` | gosmas em voo |
| `get_puddles() -> Array` | pocas ativas |
| `get_projectiles() -> Array` | continua: projeteis retos em voo, agora tiros de fogo **e** atordoantes; cada um tem `kind: String` = `"fire"` (atirador) ou `"stun"` |

Gosma em voo (Node3D): `get_landing_point() -> Vector3`, `get_time_left() -> float`, `get_mark() -> Node3D`. Poca (Node3D): `radius: float`, `get_time_left() -> float`.

Tudo isso anda no `_physics_process` do modo (como os projeteis hoje), para o `BalanceRunner` continuar funcionando; pausado (D-102), nada anda.

### Gosma e poca

- Soltura: no mesmo quadro, `get_goo_throws()` ganha a gosma, a **marca** (`get_mark()`, visivel, com geometria visivel) fica em `to` (± 0,15 m) com a largura da poca (AABB global no chao entre `1,6 r` e `2,6 r`, `r = goo_puddle_radius`). Log `combat/goo_thrown` `{"by", "to": [x, z], "flight_s"}`; som `goo_throw`.
- Voo em arco: no meio do voo a gosma esta a `>= 0,5 m` do chao e perto do ponto medio (± 1 m no chao). Visual de projetil D-073 (grupo `projectile_vfx`, `get_team() == "enemy"`, nucleo e rastro).
- Queda em `goo_flight_seconds` (± 2 quadros): a gosma sai de `get_goo_throws()`, a marca some, nasce uma poca em `to` (`radius == goo_puddle_radius`, visivel). Log `combat/goo_landed` `{"by", "x", "z"}`; som `goo_splat`.
- A poca dura `goo_puddle_seconds` (± 2 quadros, `get_time_left()` desce no passo fixo) e some: log `combat/puddle_end`.
- **Dentro** = distancia no chao heroina-centro da poca `<= radius + Player.BODY_RADIUS`.
- Efeito ("gosmada"): ao tocar, em ate 2 quadros `current_move_speed()` vira `x (1 - goo_slow)` (`is_slowed()` verdadeiro), multiplicando com W, Curar, aprimoramentos e piso; **nao acumula** entre pocas sobrepostas (um so fator, um so relogio de tiques). Enquanto dentro, e ate `goo_linger_seconds` depois de sair: lentidao e um tique de `goo_tick_damage` a cada `goo_tick_interval` (o 1o tique `goo_tick_interval` depois de tocar; ± 2 quadros). Cada tique e `Player.take_hit(goo_tick_damage, by, "ability")` (D-025) e loga `combat/goo_tick`. Passado o `goo_linger_seconds` depois de sair, lentidao e tiques acabam (mesmo com a poca ainda la).
- **Misto/Range/Melee**: o 1o tique e um acerto e reinicia a fase (D-023); o reinicio tira as gosmas, as pocas e a gosmada.
- **Survivor**: os tiques so tiram vida.
- Nevoa: marca e poca sempre desenhadas (aviso no chao, como no Reflexo; a regra de escape depende de ver).

### Projetil atordoante e atordoamento

- Soltura: entra em `get_projectiles()` com `kind == "stun"`, visivel; voa reto a `stun_projectile_speed` (sem perseguir); some depois de `1,5 x stun_attack_range` (log `combat/stun_missed`). Log `combat/stun_fired` `{"by"}`; som `stun_shot`. Acerta como o tiro de fogo (distancia no chao `<= stun_projectile_radius + Player.BODY_RADIUS`, nao com ela invulneravel).
- Acerto: o projetil some (volta ao pool), `Player.apply_stun(stun_seconds)`; log `combat/stun_hit` `{"by"}` e `combat/player_stunned` `{"seconds"}`; som `player_stunned`; impacto D-073 no ponto. **Nao e dano**: nao chama `take_hit`, nao emite `hit_taken`, nao conta em `hits_taken` e **nao reinicia a fase** (decisao do testador: D-025 conta dano; o atordoamento so vale se a fase nao recomecar).
- `Player.apply_stun(seconds)`, `is_stunned()`, `get_stun_left()`, sinal `stunned(seconds)`. Um novo atordoamento renova para `max(restante, novo)`.
- Atordoada: nao anda (posicao fixa), nao ataca (nenhum dano, nenhum disparo), `cast_q/w/e/r/flash/heal` nao fazem nada (sem recarga, sem log). **Ordens** (decisao do testador, como no LoL): `command_move`/`command_attack`/attack-move dados antes ou durante o atordoamento ficam guardados (a ultima vence) e sao cumpridos quando ele acaba; habilidades pedidas durante o atordoamento sao **descartadas** (nao saem depois).
- Visual: `<modo>/Effects/StunFx*` visivel enquanto dura (a ate 0,6 m dela no chao), escondido depois; sem criar nos (pool).
- Reinicio de fase (D-037) tira o atordoamento.

### Escudo (E do Kiting)

- Dados em `res://data/kit_jogavel.tres`: `e_shield_seconds` (em [1,5; 2,5], ≈2), `e_shield_cooldown` (em [6; 10], ≈8, maior que a duracao). Os campos da Lanca (`e_range`, `e_knockback_*`, `e_stun_seconds`, `e_cooldown`, `e_projectile_speed`) podem sair: nenhum teste os le mais.
- `cast_e(target: Node3D = null)` sem `e_dash_enabled`: levanta o escudo (o alvo e ignorado; nao empurra ninguem). Recarga `cooldown_duration("e") = e_shield_cooldown x cooldown_mult (D-067) x aprimoramento de recarga (D-093)`. Em recarga ou atordoada, nada. Log `combat/ability` `{"slot": "e", "kind": "shield"}`; som `ability_e`; sinal `ability_cast("e")`. Fim: log `combat/e_shield_end`.
- `is_e_shield_up() -> bool`, `get_e_shield_left() -> float`.
- Tecla E (`ability_e`) no Kiting: escudo, sem precisar de alvo sob o cursor.
- Bloqueia **todo projetil de monstro que a atingiria** enquanto dura (nao gasta ao bloquear): tiro de fogo e atordoante (o projetil some no pool; sem `take_hit`, sem atordoar; log `combat/projectile_blocked` `{"by", "kind"}`) e a gosma que **cairia nela** (queda com o escudo de pe e ela a ate `goo_puddle_radius + BODY_RADIUS` do ponto: sem poca; log `combat/goo_blocked`). Som `e_shield_block` por bloqueio.
- Nao bloqueia corpo a corpo; nao remove pocas e nao protege delas.
- Visual (bolha d'agua): `<modo>/Effects/EShield*` visivel enquanto dura e acompanhando a heroina (a ate 0,6 m), escondido depois; sem criar nos; materiais pre-aquecidos.
- HUD: slot E do Kiting com o nome **"Escudo da Maré"** (e recarga como os outros); o Reflexo continua "Investida".
- Reinicio de fase (D-037): escudo cai e a recarga zera.
- Reflexo: o E continua a Investida (D-099) — nada muda.

## Composicao das fases (dados) e Survivor

- `res://data/kiting_submodos.tres` (`KitingSubmodes`) ganha `phase_types: Dictionary` = `{"misto": [5 listas], "range": [5 listas]}` (lista `i` = tipos da fase `i + 1`). `KitingRun.enemy_types_for_phase(p, sub)` devolve exatamente `phase_types[sub][p - 1]` para Misto e Range; Melee = n x `"melee"`.
- Misto: fase 1 = `["melee"]`, fase 2 = `["melee", "melee"]` (guarda). Fases 3-5: n inimigos, pelo menos um `"melee"` e um `"ranged"` (D-030). `"goo"` e `"stunner"` aparecem cada um **de uma fase k >= 3 em diante** (em todas as fases de k ate 5).
- Range: n inimigos, nenhum corpo a corpo, pelo menos um `"ranged"`; fase 1 = `["ranged"]` (guarda); `"goo"` e `"stunner"` de uma fase k >= 2 em diante.
- O modo cria esses tipos (inclusive no reinicio). Deterministico.
- Survivor (`SurvivorParams`, `data/survivor.tres`): `goo_share` e `stunner_share` (`PackedFloat32Array`, mesmo tamanho de `times`); `at(t)` devolve tambem essas chaves (interpolacao linear). Em 0 valem 0; nao descem; no teto cada uma `>= 0,1`; `shooter_share + goo_share + stunner_share <= 0,9` em todo ponto. Surgimento deterministico: um acumulador por tipo (`ranged`, depois `goo`, depois `stunner`); a cada surgimento todos somam a sua proporcao; o primeiro (nessa ordem) que chegar a 1 vira o tipo e perde 1; senao corpo a corpo. Os novos usam `enemy_move_speed x enemy_speed_mult`, como os outros.

## Logs e sons (resumo)

`combat/`: `goo_thrown`, `goo_landed`, `goo_tick`, `puddle_end`, `goo_blocked`, `stun_fired`, `stun_hit`, `stun_missed`, `player_stunned`, `projectile_blocked`, `ability` (`kind: "shield"`), `e_shield_end`.
Sons novos em `res://data/sons.tres`: `goo_throw`, `goo_splat`, `stun_shot`, `player_stunned`, `e_shield_block` (arquivos em `assets/sons/` com credito, entre 50 ms e 2 s, volume na faixa, ja cobrados pelos testes de som existentes). O escudo toca `ability_e` ao levantar (o arquivo pode ser refeito como bolha d'agua, afinado como os outros sons da heroina).

## Performance (D-002)

- Gosmas, pocas, projeteis atordoantes, `StunFx` e `EShield` em pool: repetir nao cria nos novos (os mesmos objetos voltam).
- Materiais dos visuais novos (marca, gosma, poca, atordoante, telegrafias, `StunFx`, `EShield`) em `get_prewarm_list()` do modo ou `Player.get_prewarmed_materials()` (ou visiveis desde o primeiro quadro).
- O gerente roda o perf do mapa do Kiting antes de juntar.

## Balanceamento (bots)

Os testes travados de `tests/balanceamento/` (Misto 10 sementes, Range e Melee 5) continuam iguais e precisam passar com os novos tipos onde eles aparecem, dentro do orcamento de tempo de cada arquivo. O implementador pode: ajustar `elos.tres`, `kiting_submodos.tres` (multiplicadores e `phase_types`, respeitando as regras acima) e `survivor.tres`; e ensinar o `KitingBot` a **ver** as ameacas novas so pela API publica (`get_goo_throws()` com `get_landing_point()`/`get_time_left()`, `get_puddles()` com `radius`, `kind` dos projeteis, `Player.is_stunned()`), sem conhecer elo nem submodo e **sem usar habilidades** (`cast_e` continua proibido no bot). Nao pode mudar a tabela de reacao, precisao, jitter, faixas, sementes nem o runner.

## Testes travados alterados (D-105 contradiz)

| Arquivo | Mudanca | Por que |
| --- | --- | --- |
| `tests/kit/test_kit_jogavel.gd` | campos `e_knockback_distance`/`e_stun_seconds`/`e_cooldown` -> `e_shield_seconds`/`e_shield_cooldown`; sairam `test_e_empurra_sem_parede_e_nao_atordoa` e `test_e_contra_parede_atordoa` | o E do Kiting nao empurra mais (escudo); cobertura nova em `test_escudo_e.gd` |
| `tests/bugs/test_bugs_usuario_1.gd` | saiu `test_bug3_e_dispara_projetil_e_empurra_na_chegada` | nao existe mais projetil/empurrao da Lanca |
| `tests/kiting/test_mapa_kiting.gd` | sairam `test_e_atordoa_contra_a_parede_da_borda` e `test_e_atordoa_contra_obstaculo_do_mapa` | idem (as paredes continuam colidindo; so o atordoar na parede saiu) |
| `tests/kit/test_e_dash_reflexo.gd` | `e_cooldown` -> `e_shield_cooldown`; `test_kiting_e_continua_lanca` -> `test_kiting_e_e_escudo_e_nao_dash` | no Kiting o E e o escudo (sem alvo ele gasta e levanta o escudo); o dash continua so no Reflexo |
| `tests/reflexo/test_aprimoramentos.gd` | `e_cooldown` -> `e_shield_cooldown` na checagem "kit em memoria intacto" | campo da Lanca pode sair |
| `tests/_support/projeteis_vfx.gd`, `tests/visual/test_projeteis_vfx.gd`, `tests/visual/test_projeteis_impacto.gd` | tipo `hero_e` (Lanca) trocado por `kiting_stun` (projetil atordoante); tipo `kiting_goo` novo | a Lanca nao existe mais; os projeteis novos entram na D-073 |
| `tests/perf/test_projeteis_preaquecimento.gd` | so o comentario (o `cast_e` agora levanta o escudo) | |
| `tests/submodos/test_submodos_kiting.gd` | Misto: fases 1-2 identicas, 3-5 vem de `enemy_types_for_phase`; Range: so tipos de distancia (`ranged`/`goo`/`stunner`), nao mais so `ranged` | D-105: os novos entram no Misto e no Range |
| `tests/kiting/test_inimigo_atirador.gd` | `test_composicao_das_fases` aceita `goo`/`stunner` | idem |

Os testes de som que chamam `cast_e(alvo)` no Kiting (`test_sfx`, `test_sfx_cobertura`, `test_som_habilidades_audivel`) e o `test_q_reseta_ataque` continuam validos sem mudanca: `cast_e(alvo)` levanta o escudo, toca `ability_e` e entra em recarga.

## Leituras do testador (a confirmar pelo gerente)

1. Atordoante nao e dano: nao conta acerto nem reinicia a fase (senao o atordoamento nunca teria efeito fora do Survivor).
2. Ordens de movimento/ataque dadas atordoada sao cumpridas quando o atordoamento acaba (como no LoL); habilidades sao descartadas.
3. Tique da poca = acerto `"ability"` (D-025): no Misto/Range, pisar na poca reinicia a fase no 1o tique (`goo_tick_interval` depois de tocar).
4. Escudo bloqueia a gosma que cairia nela (sem poca), nao remove poca existente nem protege dela; nao gasta ao bloquear.
5. Marca e poca sempre visiveis, mesmo na penumbra.
6. Ids `"goo"`/`"stunner"`; nomes na tela "Gosmento"/"Atordoador" (nenhum teste fixa).
7. Nome do E do Kiting "Escudo da Maré"; o rotulo do E na tela de controles (`controles.gd`, hoje "Lança da Maré") deve acompanhar (nenhum teste fixa).
