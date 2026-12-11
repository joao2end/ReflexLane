# Contrato: E do Reflexo vira dash que atravessa obstaculos (D-092)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-092** (so no Reflexo, E = dash para o cursor, distancia e tempo fixos, ignora barreiras/paredes/solidos, buraco no meio nao conta e no fim conta, nao sai da estrada, termina logo depois de um solido, recarga propria em dados, barra e carta de Recarga valem; Kiting continua a Lanca da Mare), D-031 (Lanca da Mare), D-067 (carta de Recarga), D-085/D-090 (estrada, buraco, barreira, trilhos), D-021 (log), D-034/D-087 (som).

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

## Duvidas para o gerente/usuario

- Nome do slot E na barra do Reflexo (hoje "Lanca da Mare"): sugestao "Avanco" ou "Arrancada"; nenhum teste fixa.
- Durante o dash ela fica imune a perigos? D-092 nao diz; nenhum teste fixa (hoje os perigos a acertam normalmente).
- Um comando de mover dado antes do dash continua depois dele? Nao testado (o Q continua).
- Visual (rastro) do dash: nao testado.
