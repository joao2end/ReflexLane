# Contrato: Reflexo em levas, movimento mais realista, habilidades e obstaculos com reacao fisica (D-109)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-109** (tudo abaixo vale **so no Reflexo com a estrada ligada**; o Kiting e o Reflexo com `terrain: "off"` nao mudam, com guardas), D-068 (turnos de 30 s e cartas), D-088 (padroes, faixas, batida, sem empilhar), D-055/D-064 (saida garantida, reacao por elo), D-085/D-097/D-100 (salto da rampa), D-092/D-099/D-106 (Investida para frente), D-106/D-108 (gancho, pulo do Espaco, gravidade `space_jump_gravity`), D-080 (batida), D-002 (pool, sem alocacao por quadro), D-021 (log).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_d109_levas.gd` | dados das levas (curva monotona, respiro, leva 3 com perigos); levas ligadas por padrao no `"auto"` e pelo menu; `"waves": false` volta a agenda continua; log `wave`/`breather`; duracao da leva e do respiro; nada chega nela no respiro; aviso "Leva N"; velocidade, intervalo, faixas bloqueadas e tipos misturados de cada leva pela curva; sem perigo automatico antes da leva 3; tipo novo sozinho e numa leva mais calma; acerto baixa um degrau; nunca fecha todos os caminhos fora dos trechos de habilidade; trechos de habilidade validos e espacados; deterministico com a seed; turnos de 30 s e cartas continuam; guardas `"manual"`/`"off"` sem levas |
| `tests/reflexo/test_d109_movimento.gd` | aceleracao/freada curtas sem atraso de entrada; inclinacao do corpo limitada; passada no ritmo da velocidade relativa ao chao; controle reduzido e embalo no ar; pouso com compressao e poeira do pool; guardas Kiting e estrada desligada (instantaneo, sem inclinacao) |
| `tests/kit/test_d109_habilidades.gd` | gancho em pendulo (angulo limitado, periodo dos dados), soltar mantem o embalo com a gravidade da D-108; investida termina com embalo para frente, nunca para tras, barreira para o embalo; guarda estrada desligada sem embalo |
| `tests/reflexo/test_d109_obstaculos.gd` | molhado: embalo mensuravel; pegajoso: prende e solta aos poucos; barreira: tropeco curto com recuo limitado, nunca para dentro de outra ameaca; buraco: queda visivel antes do acerto/volta |
| `tests/perf/test_d109_sem_alocacao.gd` | funcoes por quadro novas/alteradas de `player.gd`, `reflexo_terrain.gd`, `reflexo_mode.gd` e do script das levas sem alocacao; dinamico: levas + heroina andando, pulando, gancho e investida sem crescer Objects nem nos |

Rodar: `.\scripts\test.ps1 -Filter test_d109`. Apoio: `tests/_support/levas_d109.gd` (sobre `tests/_support/terreno_reflexo.gd`; eixos `s` ao longo do sentido da estrada, frente/horizonte = `-s`, `c` atravessado).

## Dados

### `res://data/levas_reflexo.tres` (novo, classe `LevasReflexo`, script `res://src/core/levas_reflexo.gd`)

| Campo | Faixa testada | Proposta |
| --- | --- | --- |
| `wave_seconds` (s de ameacas de uma leva) | 10..14 | 12 |
| `breather_seconds` (s de respiro entre levas) | 2..3 | 2,5 |
| `hazard_first_wave` (primeira leva com lancadores e perigos aereos) | = 3 | 3 |
| `banner_format` (texto do aviso; `%d` = numero da leva) | contem `"Leva %d"` | `"Leva %d"` |
| `steps` (`Array` de `Dictionary`, um por degrau da curva, >= 6) | ver abaixo | |

Cada degrau `L` (0 = o mais calmo) tem: `speed` (0..1, fracao da faixa de velocidade do elo), `interval` (> 0, multiplica `spawn_interval` do elo), `max_blocked` (int >= 1, faixas bloqueadas ao mesmo tempo), `mix` (int >= 1, tipos de obstaculo misturados na leva, sem contar a rampa), `skills` (int >= 0, trechos que pedem pulo/gancho/investida na leva). Com o degrau seguinte: `speed`, `max_blocked`, `mix`, `skills` nunca diminuem e `interval` nunca aumenta; o ultimo degrau e mais dificil que o primeiro em velocidade e intervalo; `steps[0].skills == 0`, `steps[0].max_blocked == 1`, `steps[0].mix == 1`; algum degrau tem `skills >= 1`.

Valor efetivo para o elo `e` no degrau `L` (o que o log `wave` traz e os testes conferem):
- `speed = road_speed(e) + steps[L].speed x (road_speed_max(e) - road_speed(e))` (m/s, +-0,01);
- `interval = max(spawn_interval(e) x steps[L].interval, min_spawn_interval)`;
- `max_blocked = min(steps[L].max_blocked, lane_count(e) - 1)`;
- `mix = min(steps[L].mix, tipos do elo sem a rampa)`;
- `skills = steps[L].skills`.

### `res://data/terreno_reflexo.tres` (globais novos, `TerrenoReflexoTable`)

| Campo | Faixa testada | Proposta |
| --- | --- | --- |
| `move_accel_seconds` (parada ate a velocidade cheia) | 0,08..0,18 | 0,12 |
| `move_decel_seconds` (velocidade cheia ate parar) | 0,05..0,12 | 0,08 |
| `lean_max_deg` (inclinacao maxima do corpo andando) | 4..15 | 8 |
| `air_steer` (fracao da aceleracao do chao que vale no ar) | 0,15..0,5 | 0,3 |
| `sticky_hold_factor` (fator de velocidade ao pisar no pegajoso) | 0,05..0,4 e < `sticky_factor` | 0,2 |
| `sticky_release_seconds` (tempo para soltar aos poucos) | 0,3..1,2 | 0,6 |
| `barrier_knockback` (m de recuo no tropeco) | 0,3..1,0 | 0,6 |
| `barrier_stagger_seconds` (duracao do tropeco) | 0,15..0,4 | 0,25 |
| `hole_fall_seconds` (queda visivel no buraco antes do acerto) | 0,25..0,6 | 0,4 |
| `hole_fall_depth` (m que ela afunda na queda) | 0,6..2,0 | 1,2 |

`air_control` (0,5) e `wet_inertia` continuam.

### `res://data/kit_jogavel.tres` (`KitParams`, novos)

| Campo | Faixa testada | Proposta |
| --- | --- | --- |
| `r_hook_swing_deg` (amplitude do pendulo) | 10..35 | 25 |
| `r_hook_swing_period` (s, periodo do pendulo) | 1,0..2,8 e <= 2 x `r_hook_hang_seconds` - 0,1 | 2,2 |
| `e_dash_carry_distance` (m de embalo depois da investida) | 0,15..0,6 | 0,35 |
| `e_dash_carry_seconds` (duracao do embalo) | 0,06..0,25 | 0,15 |

## (1) Levas (`"auto"`, estrada ligada)

### Liga/desliga e API
- Chave nova do `scenario_setup`: `"waves"` (bool). Com `terrain: "auto"` o padrao e **ligado** (o jogo de verdade). `"waves": false` mantem a agenda continua da D-088 (velocidade por turno) **so para os testes da maquinaria de linhas** (ver "Testes travados alterados"). Com `"manual"` e `"off"` nao ha levas.
- Chave `"wave_start"` (int >= 1, padrao 1): a partida comeca na leva `n` no degrau `n - 1` (limitado ao ultimo), sem tipos ja vistos (as estreias seguem valendo). So para testes.
- Menu e "Jogar de novo" (que ja ligam `"auto"`) ficam com as levas ligadas.
- Modo: `get_wave() -> int` (leva atual, a seguinte durante o respiro; 0 antes da primeira), `is_breather() -> bool`, `get_wave_level() -> int`.

### Log (D-021, categoria `reflexo`)
- `wave` no inicio de cada leva: `{wave, level, speed, interval, max_blocked, mix, skills, hazards: bool, new_type: String ("" sem estreia), hits_prev: int (acertos na leva anterior, respiro incluso)}`.
- `breather` no inicio de cada respiro: `{next_wave}` (o respiro antes da leva `next_wave`, a partir da 2).
- `terrain_spawn` ganha `wave` (a leva do elemento). Elementos de um padrao de habilidade trazem `needs` (`"pulo"`, `"gancho"` ou `"investida"`).

### Tempo
- Janela da leva `n`: do quadro do log `wave n` ao quadro do log `breather` com `next_wave = n + 1`: `wave_seconds` (+-2 quadros). Respiro: do `breather` ao `wave` seguinte: `breather_seconds` (+-2 quadros).
- Toda chegada de elemento (frente passa `hero_line`) cai numa janela de leva; **nenhuma** no respiro. Nenhum `reflexo/warn` automatico e nenhum `hit`/`dodge` de perigo no respiro (os perigos nao sao lancados tarde demais para resolver dentro da leva).
- Aviso: durante o respiro antes da leva `n` ha um `Label` visivel no modo cujo texto contem `"Leva n"`; fora do respiro nao ha `Label` visivel com `"Leva "`.
- Pausa das cartas (D-068) e ESC (D-102): a leva nao corre (o tempo e o da partida, como a estrada).

### Curva
- Degrau: `L(1) = wave_start - 1`. Depois da leva `n`: com acerto (`hits_prev > 0`) `L(n+1) = max(L(n) - 1, 0)`; sem acerto e com estreia na leva `n+1`, `L(n+1) = L(n)` (leva mais calma que seria); sem acerto e sem estreia, `L(n+1) = min(L(n) + 1, ultimo)`. Logo, sem acerto, o degrau nunca cai (monotono).
- Na leva: velocidade da estrada (depois de `speed_ease_seconds` do inicio da leva, sem acerto) = `speed` do log (+-0,01); linhas seguidas de padrao chegam com `>= interval x (linhas de distancia) - 0,02` s; em cada linha, as faixas com buraco/barreira sao `<= max_blocked` (exceto a linha fechada de um trecho de habilidade); tipos distintos (sem rampa) da leva `<= mix`; `needs` distintos da leva `<= skills`, e numa leva com `skills >= 1` aparece pelo menos um.
- Perigos automaticos (`spawn: "auto"`): nenhum `reflexo/warn` antes do log `wave 3` (`hazard_first_wave`); na leva 3 ha pelo menos um. Lancadores/D-095 e as regras da D-088 (5) e D-106 continuam.
- Estreia (tipo novo, na ordem de `types` do elo, um por leva no maximo, nunca em duas levas seguidas): `new_type` no log; o primeiro padrao do tipo e o de introducao e vem **sozinho** (do primeiro `terrain_spawn` dele ao ultimo `terrain_end` dos elementos dele, todo `terrain_spawn` e do mesmo `pattern_seq` e nao ha `reflexo/warn`); degrau da leva da estreia `<=` degrau da leva anterior.
- Saida garantida (D-055/D-088): o teste `test_auto_nunca_fecha_todos_os_caminhos` vale com as levas, numa leva alta; uma parede que fecha todas as faixas so pode ser de um trecho de habilidade (`needs`), e entao:
  - `"pulo"`: so buracos e barreiras; buraco com profundidade (ao longo) `<= tempo no ar do Espaco x velocidade da estrada`; barreira com `profundidade + 2 x corpo <= tempo acima de barrier_height x velocidade` (fisica do Espaco, D-108);
  - `"investida"`: so barreiras com `profundidade + 2 x corpo <= e_dash_distance`;
  - `"gancho"`: uma argola viva do lado do horizonte da parede, com o centro a `[corpo + 0,3, r_hook_range - 1]` m da borda de la, dentro da estrada;
  - dois trechos da mesma habilidade chegam a `>=` recarga dela + reacao do elo um do outro.
- Biblioteca (`padroes_reflexo.tres`): chave opcional `needs`; para cada `lane_count` (3, 4, 5) ha pelo menos um padrao de cada `needs`; um padrao `needs` tem exatamente uma linha que fecha todas as faixas, com os tipos permitidos acima; as outras linhas seguem a regra de saida da D-088.
- Deterministico: mesma seed, mesmo jogador parado: mesmas sequencias de `wave` (`wave`, `level`, `new_type`) e de `terrain_spawn` (tipo, retangulo, quadro relativo).
- Turnos (D-068) continuam: `get_round()` sobe a cada 30 s, `RoundLabel` mostra "Turno", a oferta abre no fim do turno 2 com `augments: "auto"` e, depois da escolha, as levas continuam (novo log `wave`/`breather`); durante a oferta nenhum elemento anda.

## (2) Movimento (estrada ligada, `"auto"` ou `"manual"`)

- **Sem atraso:** o quadro de fisica seguinte a `command_move` ja anda (> 0) na direcao do comando; o primeiro passo `<= 0,6 x` o passo cheio (`current_move_speed() x dt`).
- **Aceleracao:** chega a `>= 95%` da velocidade cheia em `frames_of(move_accel_seconds) + 1` quadros e nao antes de `frames_of(move_accel_seconds) / 2`; a velocidade por quadro nunca passa de `current_move_speed()` (+1%).
- **Freada:** `stop()` com a velocidade cheia: ainda anda no quadro seguinte (> 0), para (passo < 1 mm) em `frames_of(move_decel_seconds) + 1` quadros, deslize total `<= velocidade x move_decel_seconds x 0,75 + 0,02`. Chegando a um ponto clicado: para nele (+-0,05 m), sem passar mais de 0,05 m.
- **Inclinacao:** `UnitModel.model.rotation.x` (positivo = para frente, como a pose do dash) entre 1 grau e `lean_max_deg` (+0,5) correndo na velocidade cheia; nunca passa de `lean_max_deg + 0,5` andando (sem dash/acerto); parada (0,5 s sem comando, estrada parada) `|rotation.x| <= 0,5` grau.
- **Passada:** andando com a estrada, o clipe e `run` e `AnimationPlayer.speed_scale = UnitModel.road_run_playback(|v_dela - v_estrada|)` (+-0,05), onde `v_estrada = get_road_direction() x get_road_speed()`: para frente (contra a estrada) mais rapido, para tras mais devagar.
- **Ar:** a velocidade no chao vira embalo; no ar a variacao da velocidade horizontal por quadro e `<= air_steer x current_move_speed() / min(move_accel_seconds, move_decel_seconds) x dt x 1,1 + 0,01`; `stop()` logo depois de pular correndo: no ar ela continua (`>= 0,8 x v x move_decel_seconds / (2 x air_steer)` m) em vez de parar; comando para o lado no ar: anda para o lado, devagar. Vale para o pulo do Espaco, a rampa e a queda do gancho.
- **Pouso:** ate 12 quadros depois de pousar de um pulo do Espaco, `UnitModel.landing_weight() > 0,3` (compressao) e o no `PoeiraPouso` (pool do `TerrenoDinamico`) fica visivel; tres pulos seguidos nao criam nos nem Objects.
- **Guardas:** Kiting e Reflexo sem estrada: velocidade cheia no primeiro quadro, para no quadro do `stop()`, `rotation.x` ~0 andando, clipe `walk` a velocidade 1.

## (3) Habilidades

### Gancho em pendulo (R, D-106)
- Pendurada: a distancia do ponto dela (`global_position`) ao centro da argola fica constante (+-0,05) e o angulo com a vertical nunca passa de `r_hook_swing_deg + 1`; o balanco e no plano ao longo da estrada (`c` igual ao da argola +-0,05 com a argola na mesma faixa). Comeca no lado de onde ela veio, a `>= 0,8 x` amplitude; cruza a vertical em `frames_of(r_hook_swing_period / 4)` +-3 quadros e chega ao outro lado (`<= -0,8 x L sin(amplitude)`) se a pendurada durar mais que meio periodo.
- Soltar (R ou fim do tempo): a velocidade horizontal dos 3 primeiros quadros no ar e a do balanco no ultimo quadro pendurada (+-20%, mesmo sentido); a altura segue `y0 + vy0 t - g t^2/2` com `g = space_jump_gravity` e `vy0` a velocidade vertical do balanco (+-0,05 m); ela continua andando no ar (o embalo da secao 2).
- O que ja valia (puxada, imunidade, recarga, log, linha do gancho) continua.

### Investida com embalo (E, D-099/D-106)
- O dash anda `e_dash_distance` em `e_dash_seconds` (ease-out, sai no quadro do comando) e depois ela segue para frente `e_dash_carry_distance` (x0,8..1,1) em `e_dash_carry_seconds` (+2 quadros), com passos que nunca crescem (do inicio do dash ate parar) e o primeiro passo do embalo > 0; depois fica parada.
- Nunca para tras (`s` nunca aumenta mais que 1 mm), trilhos valem; uma barreira logo depois do fim do dash para o embalo no contato (sem entrar nela, sem acerto, sem tropeco).
- Guarda: estrada desligada, sem embalo (como a D-092).

## (4) Obstaculos

- **Molhado (D-079 continua):** com a aceleracao da secao 2, parar no molhado desliza `>= 3x` o que desliza no piso normal; virar no molhado ainda leva `>= 2x` mais para frente que no piso normal.
- **Pegajoso:** pisar andando: nos primeiros `frames_of(0,1)` quadros a velocidade fica `<= sticky_hold_factor x cheia x 1,15 + 0,05`; depois de `sticky_release_seconds + 0,1` s nele, `sticky_factor x cheia` (+-5%), subindo aos poucos (sem degrau maior que 25% da cheia num quadro). Saindo: `0,1` s depois ainda `< 95%` da cheia e chega a `>= 95%` em `sticky_release_seconds + move_accel_seconds + 0,1` s. `current_move_speed()` continua multiplicando cartas, W e lentidao pelo fator do piso em regime.
- **Barreira (andando contra ela):** no contato ela tropeca: e empurrada para longe da barreira pela normal do contato, `barrier_knockback` (x0,7..1,05) em `barrier_stagger_seconds` (+-2 quadros), sem seguir comando nesse tempo (a ordem de andar e cancelada); nunca entra na barreira; nao e acerto; log `reflexo/stagger {id, push: [dx, dz]}` um por batida. O recuo e encurtado para nunca levar o corpo para dentro de um buraco, outra barreira ou para fora da estrada. A estrada trazendo a barreira nela continua empurrando como hoje (D-085, sem tropeco).
- **Buraco:** entrar (andando, flash, fim do dash, pouso) comeca a queda: log `reflexo/fall {id}` no quadro da entrada, ela afunda (`y <= -0,5` em algum quadro, ate `-hole_fall_depth - 0,05`), fica dentro do buraco (centro no retangulo dele crescido do corpo), nao anda nem pula/dash/gancho; o `reflexo/hit` (um so) sai `frames_of(hole_fall_seconds)` (+-2) quadros depois da entrada, e entao valem as regras de volta de hoje (fora do caminho do buraco, ponto andavel mais proximo, parada). `is_airborne()` falso na queda.

## (5) Desempenho

- Funcoes chamadas por quadro (prefixos `_physics_process`, `_process`, `tick`, `_tick`, `update`, `_update`, `advance`, `_advance`, `_player_physics`, `_slide`, `_step`, `_place_on_hook`, `_swing`, `_carry`, `_stagger`, `_fall`, `_wave`, `_lean`) de `player.gd`, `reflexo_terrain.gd`, `reflexo_mode.gd`, `unit_model.gd` e `levas_reflexo.gd`/script das levas sem `.new(`, `.duplicate(`, `load(`, construtores de Array, `.append(` etc. (mesma regex de `test_projeteis_sem_alocacao.gd`). Excecao: chamadas de `Log.event(...)` com dicionario literal (o log ja e assim).
- Dinamico: levas ligadas, 300 quadros com a heroina andando, pulando, no gancho e na investida: `OBJECT_COUNT` e o numero de nos do modo nao crescem.
- Os testes de perf existentes (`tests/perf/*`) continuam.

## Testes travados alterados (contradiziam a D-109)

- `tests/reflexo/test_terreno_reflexo.gd` (`_auto_run` + `test_auto_nunca_fecha_todos_os_caminhos` + `test_pool_nao_cresce_entre_turnos`) e `tests/reflexo/test_terreno_reflexo_fluxo.gd` (`_auto`): testam a maquinaria de linhas/curva por turno da D-088; passam `"waves": false` (a agenda continua so existe com essa chave). O de "nunca fecha" ganha a variante com levas em `test_d109_levas.gd`.
- `tests/reflexo/test_perigos_origem.gd` e `tests/reflexo/test_d106_argolas.gd` (com `spawn: "auto"`): esperam perigos desde o inicio; com levas nao ha perigo antes da leva 3. Passam `"waves": false`.
- `tests/reflexo/test_terreno_reflexo_piso.gd`:
  - `test_molhado_demora_a_virar`: "piso normal vira na hora" (sobra <= 1,5 passo) vira "sobra <= velocidade x move_decel_seconds x 0,75 + 0,05" (freada curta); o molhado continua >= 2x.
  - `test_pegajoso_multiplica_a_velocidade`: o fator nao e mais instantaneo (prende e solta aos poucos): espera `sticky_release_seconds` nele antes de comparar e mede a distancia depois de chegar na velocidade; fora, espera soltar.
  - `test_salto_controle_reduzido_no_ar`: no ar a velocidade de lado nao vai na hora para `v x air_control`; agora: anda para o lado, sobe aos poucos e nunca passa de `v x air_control`.
  - `test_buraco_*`, `test_cair_no_buraco_conta`: o acerto sai depois da queda (`hole_fall_seconds`); as esperas incluem a queda.
- `tests/kit/test_e_dash_reflexo.gd` e `tests/kit/test_d106_e_para_frente.gd`: com a estrada, o fim e `e_dash_distance + e_dash_carry_distance` (o embalo) e "parada" e medido depois do embalo; o dash que termina no buraco conta depois da queda. Sem os dados novos os testes usam embalo 0 (continuam como hoje).
- `tests/kit/test_d106_r_gancho.gd`: `test_gancho_puxa_ate_a_argola_e_pendura`, `test_pendurada_acompanha_a_argola_que_vem_com_a_estrada`, `test_pendurada_a_barreira_nao_empurra` (ponto do chao < 0,05 m da argola) viram "dentro do pendulo" (`<= 2,3 x sin(r_hook_swing_deg) + 0,05`); `test_pendura_o_tempo_dos_dados_e_cai_com_gravidade_fixa`: a queda parte da velocidade vertical do balanco (antes 0) e "so desce" vale depois do pico; `test_pendurada_sobre_buraco_nao_cai_e_pousar_nele_conta`: buraco de 6 m (ela sai com embalo) e espera a queda.

## Dados ausentes nos testes de comportamento

Os testes `test_dados_*` cobram os dados novos. Os testes de comportamento usam o dado quando ele existe e, sem ele, a **proposta** das tabelas acima (`PROPOSAL`/`PROPOSAL_STEPS` em `tests/_support/levas_d109.gd`), para o vermelho mostrar o comportamento que falta. Os testes travados alterados usam `0`/o valor antigo sem o dado (continuam verdes antes da implementacao).

## Estado dos testes (vermelho antes da implementacao)

Rodada headless em reflexo, kit, hud, guardrails, perf, bugs, pausa: todos os testes travados alterados continuam **verdes** hoje; os unicos vermelhos fora da D-109 sao os da D-105 ja vermelhos no `main` (`test_escudo_e`, `test_kit_jogavel`, `test_aprimoramentos`, dados do escudo em `test_e_dash_reflexo`).

D-109 (vermelhos pelo motivo certo):
- levas: falta `levas_reflexo.tres`/`levas_reflexo.gd`, a API `get_wave`/`is_breather`/`get_wave_level` e os padroes `needs`; o menu nao tem levas.
- movimento: 1o passo = passo cheio (velocidade instantanea), `stop()` para seco, sem inclinacao (0 grau), clipe `walk` na estrada, no ar para seco / vai de lado na hora.
- habilidades: sem balanco (offset 0 sob a argola), soltar sem embalo, investida sem embalo.
- obstaculos: pegajoso a 3,0 m/s no 1o quadro (nao prende), barreira sem recuo/stagger, buraco sem queda (`reflexo/fall` ausente, acerto no mesmo quadro).
- perf: falta o script das levas; modo sem `get_wave`.
- Verdes hoje (guardas): `test_sem_levas_no_manual_off_e_com_waves_false`, `test_chega_no_ponto_sem_passar`, `test_guardas_kiting_e_estrada_desligada_continuam_instantaneos`, `test_pouso_comprime_e_levanta_poeira_do_pool`, `test_molhado_desliza_bem_mais_que_o_piso_normal`, `test_embalo_para_na_barreira`, `test_estrada_desligada_investida_sem_embalo`.

Atencao do implementador: a aceleracao vale para toda a estrada ligada (`"manual"` tambem). Outros testes que medem movimento com folga de 1-2 quadros (robos de escape da D-055, rampa andando) podem ficar justos; se algum quebrar so por isso, avisar o gerente (nao afrouxar a regra de escape).

## Duvidas para o gerente/usuario

- "Acerto baixa um degrau": li como `L(n+1) = L(n) - 1` (desce), nao "nao sobe".
- Leva "mais calma" da estreia: nao sobe de degrau (mesma dificuldade da anterior), e estreias nunca em levas seguidas.
- Lancadores/perigos aereos a partir da **leva** 3 (pelo numero da leva, nao pelo degrau).
- O embalo do gancho e so o do balanco (o arrasto da argola com a estrada nao vira embalo, como hoje a queda nao anda com a estrada).
- O tropeco da barreira so quando ela anda contra a barreira; a estrada trazendo a barreira continua empurrando sem tropeco (senao ela tropeca de novo a cada quadro). A ordem de andar e cancelada.
- `"waves": false` mantem a agenda continua so para os testes da D-088; se o gerente preferir apagar a agenda continua, esses testes precisam ser reescritos para as levas.
