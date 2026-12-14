# Contrato: E do Reflexo vira dash que atravessa obstaculos (D-092, refinado pela D-099)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-099** (dash rapido ease-out, reembolso por desvio por pouco, pose e rastro), **D-092** (so no Reflexo, E = dash para o cursor, distancia e tempo fixos, ignora barreiras/paredes/solidos, buraco no meio nao conta e no fim conta, nao sai da estrada, termina logo depois de um solido, recarga propria em dados, barra e carta de Recarga valem; Kiting continua a Lanca da Mare), D-031 (Lanca da Mare), D-067 (carta de Recarga), D-085/D-090 (estrada, buraco, barreira, trilhos), D-021 (log), D-034/D-087 (som).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kit/test_e_dash_reflexo.gd` | dados; Reflexo liga o dash; distancia e tempo fixos, sem teleporte, para depois; distancia fixa mesmo com o cursor perto; tecla E vai para o cursor; log e som; recarga bloqueia e libera; barra (slot E); carta de Recarga; atravessa barreira; termina logo depois de um solido; buraco no meio nao conta; terminar no buraco conta; nao sai da estrada; estrada desligada (arena); no ar; Kiting inalterado |
| `tests/reflexo/test_aprimoramentos.gd` (alterado) | `_slot_base("e")` no Reflexo passou a ser `e_dash_cooldown` (antes `e_cooldown`), D-092 |
| `tests/bugs/test_bug_aprimoramentos_sem_efeito.gd` (alterado) | idem; e `_kit()` usa `num()` (campo que falta falha o teste em vez de abortar o script com `float(null)`) |

Rodar: `.\scripts\test.ps1 -Filter test_e_dash_reflexo` e `-Filter aprimoramentos`. Os testes andam quadro a quadro de fisica (`await get_tree().physics_frame`), com a estrada `"manual"` parada (`road_speed: 0`) e elementos criados com `add_terrain`. Apoio: `tests/_support/terreno_reflexo.gd`.

## Dados: `res://data/kit_jogavel.tres` (`KitParams`)

| Campo | Regra testada |
| --- | --- |
| `e_dash_distance` (m) | 4..6 (proposta ~5) |
| `e_dash_seconds` (s) | 0,08..0,25 (proposta ~0,15) |
| `e_dash_cooldown` (s) | 3..10 (proposta ~6) |
| `e_cooldown` | continua (Lanca da Mare do Kiting) |

## Player (`res://src/core/player.gd`)

- `e_dash_enabled: bool` (padrao `false`). O modo Reflexo liga (`true`) para a heroina, com a estrada ligada ou desligada; o Kiting deixa `false`.
- `cast_e_dash(point: Vector3)`: com `e_dash_enabled`, ativa e sem recarga do E, avanca **exatamente** `e_dash_distance` no chao na direcao de `point` (a distancia nao depende de onde esta o cursor; com o ponto em cima dela, usa a direcao para onde ela olha), em `e_dash_seconds` (chega em `frames_of(e_dash_seconds)` +-1 quadro), com passos uniformes (passo por quadro `< distancia / quadros x 1,1 + 0,01`). Depois, sem comando, fica parada (< 1 mm). Sem `e_dash_enabled` (Kiting) nao faz nada (nao anda, nao gasta recarga, nao loga).
- `is_e_dashing() -> bool`: verdadeiro durante o dash.
- Recarga: usar o dash poe `cooldown_remaining("e")` = `e_dash_cooldown x cooldown_mult`; `cooldown_duration("e")` = `e_dash_cooldown x cooldown_mult` com `e_dash_enabled` (no Kiting continua `e_cooldown x cooldown_mult`). Em recarga, `cast_e_dash` nao faz nada.
- Tecla E (acao `ability_e`): com `e_dash_enabled`, `cast_e_dash(ponto do chao sob o cursor)`. No Kiting continua a Lanca (alvo sob o cursor; sem alvo nao faz nada).
- Log (D-021): `combat/ability` com `slot: "e"`, `kind: "dash"`, `dir: [x, z]` (unitario, direcao do dash). Um por dash.
- Som: um `Sfx.play` no lancamento, evento `ability_e` ou `e_dash` (se for `e_dash`, ele precisa existir em `data/sons.tres` e passar nos testes de som). Contamos o log `sfx/<evento>`: exatamente 1.

## Dash e o terreno do Reflexo (`reflexo_terrain.gd`)

- **Atravessa solidos**: durante o dash a barreira nao segura, nao empurra para fora e nao e acerto; o corpo passa por dentro dela; ao longo da linha do dash ela nunca anda para tras. Com a barreira no meio do caminho e o fim livre, termina na distancia cheia (+-0,05 m). Depois do dash a barreira nao a empurra (parada < 1 mm).
- **Terminaria dentro de um solido**: o dash termina logo depois dele, do lado de saida, na mesma linha: com o dash indo para `-s` e a barreira com faixa ao longo `[s_min, s_max]`, o centro termina em `s` dentro de `[s_min - corpo - 0,1, s_min - corpo + 0,02]`, `c` igual, `rect_dist >= corpo - 0,02`; nao e acerto. (Vale tambem quando o corpo, e nao so o centro, terminaria sobrepondo o solido.)
- **Buraco**: passar por cima de um buraco durante o dash nao e queda (nenhum `reflexo/hit`, termina do outro lado). Terminar com o centro dentro de um buraco = o acerto normal do buraco (`hit` +1, `reflexo/hit` com `type: "buraco"` e o `id` dele), no fim do dash.
- **Nao sai da estrada (D-090)**: o centro nunca passa `|c| = W/2 - corpo` (+0,02), com `W = get_lane_count() x get_lane_width()`; sem essa API (D-088 ainda nao implementada) o limite e a arena (`|c| <= 18 - corpo`). Indo contra o trilho, para nele (`c >= limite - 0,1`), `s` igual, ponto andavel.
- **Estrada desligada** (`terrain: "off"`): o dash funciona igual (distancia cheia) e nao sai da arena (`|x|, |z| <= 18 - corpo` +0,02).

## No ar (decisao do testador, D-092 nao diz)

O dash **sai no ar**: anda a distancia cheia no chao (nao vezes `air_control`), a altura continua o arco do salto (sem degrau: `|dy|` por quadro `< 1,5 x dt x sqrt(v0^2 + 2 g ramp_height) + 0,01`), nao encerra o salto (continua `is_airborne()` se o salto ainda nao acabou) e o pouso acontece no tempo do salto (o da fisica da D-097, `air_s(estrada)` +-2 quadros desde a decolagem). As regras do pouso continuam (pousar no buraco = acerto). Teste (mudou com a D-097: gravidade fixa `jump_gravity`, sem `jump_seconds`): estrada a 3 m/s, uma rampa de verdade a lanca, dash 3 quadros depois.

## Barra (D-044)

- No Reflexo, o slot `e` da barra comeca pronto; o canto mostra `AbilitySlot.duration_text(e_dash_cooldown)`; depois do dash: nao pronto, numero = `ceil(cooldown_remaining("e"))`, `get_cooldown_ratio()` entre 0,9 e 1.

## Estado dos testes (vermelho antes da implementacao)

Todos os 17 de `test_e_dash_reflexo.gd` estao vermelhos hoje porque faltam os campos `e_dash_*` no kit (e no Kiting tambem `e_dash_enabled`/`cast_e_dash`); os pedacos de guarda do Kiting (E sem alvo nao anda nem gasta, `cooldown_duration("e") = e_cooldown`) ja passam. `test_recarga_vale_para_q_e_r_d_f` e `test_guarda_recarga_menor_em_todos_os_slots_e_nos_casts_reais` ficam vermelhos so no slot `e` (falta `e_dash_cooldown`).

Conferencia do testador (prototipo descartado, nao commitado): um dash ingenuo (igual ao Q, sem tratar o terreno) passa 12 dos 17 e falha exatamente: atravessa a barreira (empurrado para s = -1,70), termina depois do solido (parou em -4,20), buraco no meio (contou queda), trilho e arena (passou para 21 m).

## D-099: refinamento (testes atualizados, ainda sem codigo)

Dados (`kit_jogavel.tres`, `KitParams`):

| Campo | Faixa testada | Proposta |
| --- | --- | --- |
| `e_dash_distance` | 3,5..5 | 4,25 |
| `e_dash_seconds` | 0,12..0,25 | 0,18 |
| `e_dash_cooldown` | 3..6 | 4 |
| `e_dash_graze_refund` (novo, s) | 0,5..1,5 | 1,0 |
| `e_dash_graze_distance` (novo, m) | 0,5..1,5 | 1,0 |

Movimento: **ease-out**. O passo por quadro nunca cresce (tolerancia 0,1 mm), o primeiro passo e >= 1,5x o passo medio (`distancia / quadros`) e o ultimo passo do dash e < 50% do primeiro. Comeca no mesmo quadro de fisica do comando (passo > 0 no 1o quadro depois de `cast_e_dash`), a distancia total e exata (1 cm; so a ponta final e lenta, entao chega a 1 cm entre `n-2` e `n+1` quadros) e termina parada (< 1 mm). Cancela a ordem de mover em andamento (`command_move` antes do dash nao retoma depois).

Reembolso (em `reflexo_mode.gd`, na resolucao do desvio): quando um perigo resolve como desvio (nao acerto) e a distancia do **centro** da heroina a **borda da area** do perigo (circulo: `|centro - alvo| - raio`; linhas/outros: distancia ao eixo menos meia largura) e <= `body + e_dash_graze_distance`, a recarga restante do E cai `e_dash_graze_refund` (min 0, nunca negativa) e loga `combat/e_refund` com `seconds` (reembolso aplicado) e `id` (do perigo). Desvio mais longe nao reembolsa nem loga. Testado so com o circulo (borda a `body + 0,3` m = por pouco; a `body + 3` m = longe). Sem recarga ativa, nada a devolver (sem exigencia de log).

Visual/animacao: `UnitModel.play_dash(seconds)` (novo); durante o dash `UnitModel.current() == &"dash"`, depois deixa de ser. `HeroFx.is_dash_trail_visible() -> bool`: verdadeiro durante o dash e falso sem dash e depois dele (alguns segundos depois); o rastro e de um pool criado de antemao (o numero de nos do modo nao muda ao dar o dash). Som: continua 1 `Sfx.play` por dash (ja testado).

Testes novos/alterados em `test_e_dash_reflexo.gd`: `test_dados_do_dash_no_kit` (faixas novas), `test_dash_anda_a_distancia_fixa_no_tempo_dos_dados` (passo uniforme trocado por distancia exata, chegada `n-2..n+1` e parada), `test_dash_e_ease_out_e_comeca_no_mesmo_quadro`, `test_dash_cancela_a_ordem_de_movimento`, `test_modelo_toca_a_pose_de_dash_so_durante_o_dash`, `test_rastro_do_dash_aparece_so_durante_e_e_em_pool`, `test_desvio_por_pouco_devolve_recarga_e_loga`, `test_desvio_longe_nao_devolve_recarga`, `test_reembolso_nao_deixa_a_recarga_abaixo_de_zero`. Barreira, buraco, trilhos, arena, no ar, barra, carta de Recarga e Kiting seguem como na D-092. Obs.: `test_no_ar_o_dash_sai_e_mantem_o_arco` ja estava vermelho antes (falta `jump_gravity` em `terreno_reflexo.tres`, D-097 ainda nao integrada).

## Duvidas para o gerente/usuario

- Nome do slot E na barra do Reflexo (hoje "Lanca da Mare"): sugestao "Avanco" ou "Arrancada"; nenhum teste fixa.
- Durante o dash ela fica imune a perigos? D-092 nao diz; nenhum teste fixa (hoje os perigos a acertam normalmente).
- Um comando de mover dado antes do dash continua depois dele? Nao testado (o Q continua).
- Visual (rastro) do dash: nao testado.

## D-105

No Kiting o E agora e o escudo (`CONTRATO_monstros_escudo.md`): `cooldown_duration("e")` no Kiting = `e_shield_cooldown x cooldown_mult`; a tecla E sem alvo levanta o escudo (gasta). `test_kiting_e_continua_lanca` virou `test_kiting_e_e_escudo_e_nao_dash`. O dash do Reflexo nao muda.

## D-106

Com a estrada ligada o dash sempre vai para frente (cursor inclina ate 45 graus, nunca para tras) e o fim e resolvido contra as barreiras onde estarao no fim do dash. Contrato completo e testes novos: `CONTRATO_d106_reflexo.md` / `tests/kit/test_d106_e_para_frente.gd`. Alterados aqui: `test_tecla_e_no_reflexo_faz_o_dash_para_o_cursor` (cursor a 30 graus a frente, antes de lado), `test_recarga_bloqueia_novo_dash` (mira para frente, antes para tras), `test_dash_nao_sai_da_estrada` (sai a 45 graus: para no trilho com `s = -d cos 45`, antes `s` igual). Estrada desligada segue como acima.

## Bug: o E ainda volta (relato depois da D-106/D-109)

Relato: "o avanco do personagem no modo de reflexo ainda esta voltando para posicoes anteriores; deve avancar para frente, nao voltar no tempo". Reproduzido pelo caminho de entrada de verdade (tecla E com o mouse num ponto da tela, cliques direitos para andar), com a estrada andando em varios elos/levas e velocidades, quadro a quadro, fisica e modelo interpolado.

**Invariante (estrada ligada):** depois de um E, o `s` dela ao longo da estrada (eixo do mundo, frente = `-s`) nunca termina atras de onde ela estava quando o E foi aceito (`ability_cast("e")`), e durante o dash, o embalo (D-109) e os 15 quadros seguintes ela nao recua mais que 1 mm por nenhum motivo que nao seja um comando novo do jogador. Vale para a posicao de fisica e para a posicao global interpolada do no do modelo (`UnitModel.model`).

Causas medidas (todas reproduzidas pela tecla E):

1. **Limite antigo da arena no fim do dash.** `ReflexoTerrain.dash_destination` prende o fim em `|x|, |z| <= 18 - corpo` (17,6 m). O embalo da D-109 (0,35 m, nao resolvido) e o andar pelo clique direito levam a heroina alem disso; o E seguinte com o cursor a frente e "preso" de volta e vai para TRAS (e o embalo continua para tras). Estrada 3 m/s, E seguidos para frente a partir de 0: o 4o termina em -17,95; o 5o volta para -17,53. Depois de andar ate -20,8: o E volta 3,57 m (fim em -17,25).
2. **Tropeco da barreira retomado depois do dash.** Andando contra uma barreira ela tropeca (`begin_stagger`, 0,6 m em 0,25 s para tras). O E no meio do tropeco nao o cancela: ele fica congelado durante o dash e volta depois (em `_d109_motion` o tropeco vem antes do embalo): 0,45 m para tras em ~12 quadros, com a estrada parada ou andando.
3. **Barreira que chega durante o embalo.** O fim do dash (D-106) e resolvido contra as barreiras onde estarao no fim do DASH, mas o embalo da D-109 nao e resolvido. Uma barreira livre no fim do dash a toca no meio do embalo: `_unblock_player` a joga para o lado da camera e `_road_push` a arrasta (estrada 4,5 m/s: volta 1,7 m; 7 m/s: 2,7 m). Regra (a mesma da D-106): o fim e resolvido contra os solidos onde estarao no fim do dash + embalo, do lado do horizonte.

Descartadas (medido): ordem de mover antes do E nao e retomada (D-099 cancela); interpolacao de fisica do corpo e do modelo e monotona (60 e 144 fps desenhados); camera segue suave, sem voltar; piso molhado/pegajoso no fim nao faz voltar; atordoamento (D-105) nao guarda ordem. Buraco no fim do dash = acerto (D-092), fora do invariante.

Testes: `tests/kit/test_e_dash_nunca_volta.gd` (vermelhos: `test_e_seguidos_para_frente_nunca_voltam`, `test_e_depois_de_andar_bem_para_frente_nao_volta`, `test_e_no_meio_do_tropeco_nao_retoma_o_tropeco`, `test_e_no_meio_do_tropeco_estrada_andando`, `test_barreira_que_chega_durante_o_embalo_nao_joga_para_tras`, `test_barreira_que_chega_durante_o_embalo_estrada_rapida`; guardas verdes: `test_ordem_de_andar_para_tras_antes_do_e_nao_e_retomada`, `test_piso_molhado_ou_pegajoso_no_fim_nao_faz_voltar`). No extremo da frente da estrada o E pode nao avancar (fica onde esta), mas nunca recua.

Duvida para o gerente: um clique direito dado DURANTE o dash num ponto que, no fim do dash, ficou atras dela (cursor parado na tela) faz ela voltar andando. Hoje conta como "comando novo" (como no LoL) e nao e testado.
