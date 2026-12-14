# Contrato: Reflexo como pista montada inteira que a heroina percorre (D-113)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-113** (muda D-085/D-091/D-097: a estrada deixa de se mover sozinha; redireciona D-109/D-110/D-112). Continuam: D-088 (padroes, faixas, saida garantida), D-090 (trilhos), D-095 (lancadores), D-098 (nevoa so no horizonte), D-106/D-108/D-111 (E para frente, R gancho, Espaco pula), D-109 (curva de degraus, movimento realista, reacoes fisicas), D-110 (regras dos projeteis), D-112 (5 faixas de 4,5 m), D-068 (turnos de 30 s e cartas), D-080 (batida), D-055/D-064 (escapavel), D-002 (pool, culling, sem alocacao), D-021 (log).

**Escopo:** so o Reflexo com a estrada `"auto"` e as levas ligadas (o jogo do menu e "Jogar de novo"). `"manual"`, `"auto"` com `"waves": false` e `"off"` sao harness de teste/legado e **nao** mudam (ver "Testes travados"); o Kiting nao muda.

## Medida do bug (main com "Registra D-113", headless)

Partida de verdade (`Flow.play_extra("reflexo")`, seed 7) com um robo que da ordens de andar para a frente (cliques na tela a frente dela, ou a faixa mais livre 5 m adiante) e desvia:

| | bronze | ouro | desafiante |
| --- | --- | --- | --- |
| progresso maximo em 75 s | 30,3 m | 30,2 m | 29,9 m |
| quadros com ordem adiante sem movimento (sem obstaculo encostado) | 3502/4118 (85%) | 3252/4122 | 2843/3787 |
| chao andavel na tela (16x9 pontos) leva 1 / leva 3 | 0,10 / **0,00** | 0,10 / **0,00** | 0,10 / **0,00** |
| barreiras+buracos levas 1 / 2 / 3 | 0 / 0 / 2 | 0 / 0 / 2 | 0 / 0 / 2 |
| projeteis levas 1-2 | 0 | 0 | 0 |

Causa medida:
- **"Travada no comeco da tela":** com a estrada correndo, a posicao dela vive numa janela fixa do mundo, `s` em `[-(spawn_distance - corpo), ARENA_HALF - corpo]` = `[-29,6, 17,6]`. Andando a 5 m/s para a frente ela chega ao limite da frente (a linha onde os elementos nascem, o "comeco" da pista na tela) em ~5-6 s da leva 1 e fica presa ali: toda ordem para a frente da 0 m (`_guard_player` a devolve ao limite). A camera a segue, entao na tela ela fica parada no terco de baixo enquanto nada anda. Nos elos altos os elementos nascem em cima dela: no desafiante, leva 4, 113 de 150 quadros em tropeco (D-109) e 10 m para tras, 100% das ordens sem movimento.
- **"Area muito reduzida na 3a fase":** consequencia do mesmo limite. Presa em `s = -29,6`, o que a camera mostra a frente e alem da linha de surgimento: nevoa do horizonte (D-098, presa ao mundo) e chao que `is_walkable` da como nao andavel (fora do quadrado antigo de 36 m, `|z| >= 18`, inclusive o ponto onde ela esta). A area andavel na tela cai de 0,43 (parada perto do inicio) para 0,00 da leva 2 em diante. As faixas livres na altura dela nao eram o problema (sempre >= 4 de 5).
- **"Quase nenhum desafio":** levas 1-2 no degrau 0-1 trazem so pisos molhados (estreia de um tipo por vez, `mix` 1-2), 0 barreiras/buracos; projeteis so da leva 3; ferro/bronze/prata/ouro nem tem `buraco` nos tipos.

## Dados

### `res://data/pista_reflexo.tres` (novo, classe `PistaReflexo`, script `res://src/core/pista_reflexo.gd`)

| Campo | Regra testada | Proposta |
| --- | --- | --- |
| `pace` (m/s, ritmo que dimensiona a pista) | 2,5..4,0 | 3,2 |
| `lead_in` (m livres antes do trecho 1) | 4..12 | 8 |
| `tide_speed` (m/s por trecho; indice 0 = trecho 1; depois do fim vale o ultimo) | >= 3 valores, cada um em 0,8..0,6 x menor `player_move_speed`, `<= pace`, nunca cai | 1,2 1,4 1,6 1,8 2,0 2,2 2,4 2,6 |
| `tide_start_gap` (m atras dela no inicio) | 6..14 | 10 |
| `tide_push` (m para a frente ao encostar) | 2..5 | 3 |
| `tide_hit_cooldown` (s entre dois acertos da mare) | 0,5..2 | 1 |
| `min_barriers`, `min_holes`, `min_hazards` (por trecho) | >= 3 valores; `[0]` barreira >= 1, buraco >= 1, projetil = 0; `min_hazards[1] >= 1`, `[2] >= 1`; `min_barriers[2] + min_holes[2] >= 1`; barreiras+buracos nunca caem | barreiras 3 4 4 5 5 6; buracos 1 2 2 3 3 3; projeteis 0 3 4 5 6 6 |
| `active_ahead` / `active_behind` (m de pista ativa a frente/atras dela) | `>= spawn_distance` / 4..20 | 34 / 8 |
| `min_free_lanes` | = 2 | 2 |

Outros dados:
- `levas_reflexo.tres`: `hazard_first_wave = 2` (D-113 (4): o 2o trecho traz o primeiro projetil; antes 3).
- `terreno_reflexo.tres`: todo elo tem `barreira` e `buraco` em `types` (D-113 (4): o trecho 1 ja tem buracos; hoje ferro..ouro nao tem buraco).
- Os testes de comportamento usam a **proposta** quando o dado nao existe (`PISTA_PROPOSAL` em `tests/_support/pista_d113.gd`); `test_d113_dados_da_pista` cobra a falta.

## Geometria e API

- Eixos: `s` ao longo de `ROAD_DIRECTION` (para a camera), `c` atravessado. **Progresso** = `get_track_origin() - s` (m andados pela pista; frente = maior). Sem `wave_start`, a origem e o `s` do ponto de partida dela.
- Trechos: o trecho `n` vai de `lead_in + (n-1) x (L + B)` a esse valor `+ L`, com `L = wave_seconds x pace` e `B = breather_seconds x pace`; entre trechos, um respiro de `B` m sem elementos; nada no `lead_in`. Comprimento da pista `>= duracao da partida (get_clock().duration) x pace`, com trechos suficientes para cobrir isso.
- Estrada: 5 faixas de 4,5 m (22,5 m) em toda a pista (D-112), trilhos nas bordas; `get_road_speed() = 0` e `get_road_offset()` constante (a estrada nao corre sozinha).

Metodos novos do modo (contrato):
- `get_track() -> Array` de `{id, type, rect: Rect2 (mundo, fixo), section: int, needs: String ("" sem), pattern_seq: int}`: **todos** os elementos da pista montada, inclusive os desativados pelo culling.
- `get_track_rings() -> Array` de `{id, position: Vector3}`: as argolas paradas da pista.
- `get_track_length() -> float`, `get_section_count() -> int`, `get_section_range(n) -> Vector2` (progresso inicio/fim das ameacas do trecho `n`), `get_track_origin() -> float` (`s` do progresso 0), `get_progress() -> float` (dela), `get_tide_progress() -> float` (frente da mare).
- `get_terrain_patches()` devolve so os elementos ativos (perto dela), com os mesmos `id` e `rect` do `get_track()`. `is_walkable(x, z)` vale em toda a pista (sem o quadrado antigo de 36 m).
- `get_wave()`/`is_breather()`/`get_wave_level()` pela posicao dela: no trecho `n`, `n`/falso; no respiro antes do trecho `n` (e no `lead_in`, `n = 1`), `n`/verdadeiro; `0` so antes do primeiro quadro.
- Chave de teste `"wave_start": n` (ja existia): ela comeca no inicio do respiro antes do trecho `n` (progresso `range(n).x - B`), a mare `tide_start_gap` atras; a pista e a mesma da semente. `"hazard_start"` (D-110) continua.
- Com `"off"`, `"manual"` ou `"waves": false`: `get_track()` vazio e a mare parada.

Log (D-021, `reflexo`):
- `track` uma vez no inicio: `{seed, length, sections, elements}` (`elements` = tamanho de `get_track()`).
- `wave` quando ela cruza o inicio do trecho `n` (campos da D-109/D-110 continuam: `wave, level, ..., hazard_level, hazard_new, hazard_types, hazard_mix, max_in_air, min_interval`); `breather {next_wave}` quando ela cruza o fim do trecho.
- `terrain_spawn` (se logado ao ativar um elemento) traz `wave` = o trecho dele.
- Acerto da mare: `hit` com `type: "mare"` (conta nos acertos da partida, como o terreno).

## Regras testadas (`tests/reflexo/test_d113_pista.gd`)

1. **Pista montada** (`pista_montada_inteira_no_inicio`, `elementos_parados_e_estrada_nao_corre`, `mesma_seed_mesma_pista`): `get_track()` cheio no 2o quadro; comprimento e trechos como acima; cada elemento dentro do seu trecho e da estrada; um log `track`; 2 s depois a mesma pista (ids e retangulos); parada 3 s: estrada com velocidade 0, offset constante, elementos ativos parados e iguais aos da pista, ela nao se move (< 1 mm). Mesma semente = mesma pista (tipo, trecho, retangulo relativo a origem, `needs`, argolas); outra semente muda.
2. **Dificuldade ao longo da distancia** (`dificuldade_sobe_ao_longo_da_pista`): o trecho `n` usa o degrau `min(n - 1, ultimo)` da curva da D-109 (a pista e montada antes de qualquer acerto); minimos de barreiras/buracos por trecho; faixas bloqueadas por linha `<= min(max_blocked do degrau, lane_count - 1, max_blocked_lanes do elo)` fora dos trechos de habilidade; tipos (sem rampa) `<= max(mix, 2)` (o trecho 1 tem barreira e buraco por D-113 mesmo com `mix` 1); trechos de habilidade `<= skills` e pelo menos um com `skills >= 1`; o ultimo trecho conferido (6) tem mais bloqueios que o 1; do trecho 2 em diante a estreia de um tipo vem sozinha no seu primeiro padrao.
3. **Area larga** (`area_larga_em_toda_a_pista`): 5 x 4,5 m; varrendo a pista a cada 0,25 m, `>= 2` faixas livres fora das paredes de habilidade; parede `investida` so barreiras com profundidade + 2 corpos `<= e_dash_distance`; `pulo` cabe no ar do Espaco **andando** (`2 sqrt(2 apex / g) x velocidade dela`); `gancho` tem argola parada alem da parede a `[corpo + 0,3, r_hook_range - 1]` m.
4. **Pool e culling** (`pool_e_culling`): andando 40 s no desafiante com projeteis, todo elemento ativo esta na janela `[-active_behind - 1, +active_ahead + 1]` m em volta dela; ativos `<` pista inteira e `<= 52`; nos do `TerrenoDinamico` e `OBJECT_COUNT` (+8) nao crescem depois de 8 s.
5. **Ela anda** (`ela_anda_e_a_camera_segue`, `comandos_de_movimento_sempre_movem`, `e_nunca_para_tras`): no comeco e no trecho 4 (`wave_start` 4): o ponto de partida e andavel; ordem de andar 5 m a frente move no quadro seguinte e chega (+-5 cm); a camera a segue (mesma distancia atras +-0,3 m, mesma altura na tela +-0,03, terco de baixo). No trecho 4 cada comando move: botao direito e Q e D (Flash) > 0,5 m, E > 0,8 `e_dash_distance` para a frente, Espaco pula. E com o cursor para frente, lados ou tras nunca reduz o progresso (1 mm).
6. **Mare** (`mare_avanca_e_empurra_para_frente`, `mare_nunca_prende_contra_obstaculo`): comeca `tide_start_gap` atras (+-0,2); so avanca; em toda janela de 1 s avanca `>= tide_speed` do trecho atual - 0,05; parada, a mare a alcanca: `hit` `"mare"`, empurrao total `>= 0,8 tide_push` para a frente, nunca para tras, no maximo um acerto por `tide_hit_cooldown`, conta em `get_stats().hit`, depois ela fica a frente da mare. Parada colada atras de uma barreira do trecho 1: empurrada, nunca dentro de bloqueio, na estrada, a frente da mare, e anda de lado em seguida.
7. **Projeteis desenhados enquanto ela anda** (`projeteis_pela_posicao_dela_ouro/_desafiante`, `projeteis_no_degrau_mais_alto`, `parada_no_trecho_os_projeteis_seguem_pelo_tempo`): com o robo andando ate o fim do trecho 5 (4 no degrau mais alto): nenhum lancamento com ela no `lead_in`, num respiro ou fora de trecho; o primeiro trecho com projeteis e o 2; regras da D-110 por trecho (tipo liberado no log `wave`, no ar `<= max_in_air`, intervalo `>= min_interval`, na batida `<= 1 quadro`); o plano (`hazard_level`, `hazard_new`, `max_in_air`) segue `expected_plan` da D-110 com `F = 2`; a mira nunca a mais de 2 m atras dela e nunca a menos de corpo + 0,3 m de um bloqueio da pista (o "mesmo lugar e momento" com obstaculos parados); sempre existe ponto livre com projeteis no ar (sem o limite de arena antigo); o robo toma `<= 2` projeteis por trecho; o trecho 2 so com `hazard_order[0]`. Parada no respiro antes do trecho 2: nenhum projetil em 2 s; parada dentro do trecho 2: `>= 2` em 8 s (pelo tempo), so do primeiro tipo.
8. **Levas como trechos** (`leva_e_respiro_pela_posicao_dela`, `turnos_e_cartas_continuam`): no comeco o aviso "Leva 1"; parada 1 s no `lead_in`, sem log `wave`; andando: `wave 1` no quadro em que ela cruza o inicio do trecho 1 e `breather` (next_wave 2) no fim dele (+-2 quadros de passo + 0,3 m); `get_wave/is_breather` batem com a posicao; aviso "Leva 2" no respiro e sem aviso no meio do trecho. Turnos pelo tempo, oferta no fim do turno 2 (`augments: "auto"`); durante a escolha a mare e ela parados; depois da carta a mare volta a andar.
9. **Argolas e rampas paradas** (`argolas_paradas_na_pista_e_gancho`, `rampa_parada_e_salto`): pelo menos uma argola por trecho (1..6), nunca sobre um bloqueio (fora de parede de habilidade); parada (so balanco < 0,5 m); 3 m atras de uma argola do trecho 2, R prende. Andando pela rampa da pista ela salta (log `jump`).
10. **Guardas** (`guarda_estrada_desligada_manual_e_waves_false_sem_pista`): `"off"`, `"manual"` e `"waves": false` sem pista e sem mare; Kiting sem `TerrenoDinamico`.

## Testes do bug (`tests/reflexo/test_d113_bug_travada.gd`)

Partida de verdade (`Flow.play_extra`), seed 7, bronze/ouro/desafiante, `augments: "off"`, robo andador (`walk_tick` em `tests/_support/pista_d113.gd`: mira 6 m adiante na faixa mais livre, desvia de lado, usa E/Espaco/R na parede de habilidade, foge dos projeteis vistos depois da reacao do elo), ate o fim do trecho 3 ou 75 s.
- `test_d113_bug_andar_para_frente_nunca_trava`: no maximo 1% dos quadros com ordem de andar (alvo a >= 1 m, ela no chao, sem dash/tropeco/queda/gancho, fora do piso molhado) sem movimento (< 10% do passo cheio) sem um bloqueio encostado no caminho; e ela chega ao fim do trecho 3 (`get_section_range(3).y`, ou a proposta sem a API).
- `test_d113_bug_area_reduzida_na_leva_3`: no trecho/leva 3, chao andavel na tela (16x9 pontos de uma tela 16:9: na estrada, `is_walkable`, nevoa < 0,5) em media `>= 0,30` e nunca `< 0,15`; `>= 2` faixas livres na altura dela fora das paredes de habilidade; o chao onde ela esta (fora de bloqueio) e andavel.
- `test_d113_bug_tres_primeiras_fases_tem_desafio`: trechos 1-3 com os minimos de barreiras/buracos/projeteis; trecho 1 com barreira e buraco; trecho 2 com projetil; trecho 3 com terreno e projetil (projeteis contados com ela dentro do trecho).

Esses tres continuam valendo depois da D-113 (medem pela posicao dela e pela API da pista, com o fallback de log/proposta no main antigo).

## Testes travados alterados ou retirados

Mantidos sem mudanca (harness/legado, escopo acima): todos os testes com `"manual"` (com ou sem `road_speed`), os da agenda continua com `"waves": false` (`test_terreno_reflexo*.gd`, `test_perigos_origem.gd`, `test_d106_argolas.gd`, `test_nevoa_estrada_d098.gd` "manual"), `kit/*`, `test_d109_movimento/obstaculos`, `test_d112` camera/trilhos/padroes/dados/guardas. `test_nevoa_estrada_d098::test_estrada_auto_sem_nevoa_ate_a_linha_de_surgimento` segue valendo no comeco da pista (ela parada na origem).

Alterados:
- `tests/reflexo/test_d109_levas.gd`
  - `test_dados_das_levas`: `hazard_first_wave` 3 -> **2** (D-113 (4)).
  - `test_auto_liga_as_levas_por_padrao` e `test_menu_e_jogar_de_novo_tem_levas`: antes de esperar a leva 1 ela anda 14 m para a frente (novo `_walk_into_first_section`): a leva comeca pela posicao, nao pelo tempo. `terrain_spawn` traz `wave >= 1` (o trecho do elemento) em vez de `== 1`.
- `tests/reflexo/test_d110_projeteis.gd` `test_d110_dados_dos_projeteis`: `hazard_first_wave` 3 -> **2**.
- `tests/_support/levas_d109.gd`: proposta `hazard_first_wave` 3 -> 2 (so usada sem o dado).
- `tests/pausa/test_pausa_esc.gd`: o que "anda sozinho" no Reflexo e `get_road_offset() + get_tide_progress()` (novo `_road`); a pre-condicao compara com o valor no inicio (`road0`) em vez de `> 0`; "a estrada voltou a andar" usa `_road`. Com a estrada parada da D-113 a mare e o que anda.

Retirados (funcao apagada, linha `## Retirado pela D-113` no lugar), todos medem levas/linhas pelo **tempo** com a heroina parada e a estrada trazendo os elementos, o que a D-113 elimina:
- `test_d109_levas.gd`: `test_leva_respiro_e_nada_chega_no_respiro` (-> `leva_e_respiro_pela_posicao_dela`), `test_perigos_so_a_partir_da_leva_3_e_nunca_no_respiro` (-> `projeteis_pela_posicao_dela_*`), `test_leva_segue_a_curva_do_degrau` (velocidade da estrada por leva; -> `dificuldade_sobe_ao_longo_da_pista` e a mare por trecho), `test_estreia_sozinha_e_numa_leva_mais_calma` (-> estreia sozinha em `dificuldade_sobe_ao_longo_da_pista`), `test_acerto_baixa_um_degrau_na_leva_seguinte` (o terreno e montado antes; o degrau dos projeteis com acerto segue no `expected_plan`), `test_levas_altas_nunca_fecham_fora_dos_trechos_de_habilidade` e `test_trechos_de_habilidade_aparecem_e_tem_saida_pela_habilidade` (-> `area_larga_em_toda_a_pista`), `test_levas_deterministicas_com_seed` (-> `mesma_seed_mesma_pista`), `test_turnos_e_cartas_continuam_com_as_levas` (-> `turnos_e_cartas_continuam`).
- `test_d110_projeteis.gd`: `primeira_leva_com_projeteis_tem_um_tipo_e_um_no_ar`, `progressao_e_limites_por_leva_ouro/_desafiante`, `rota_livre_no_degrau_mais_alto`, `deterministico_com_seed`, `projeteis_nao_alocam_por_quadro` (-> `projeteis_pela_posicao_dela_*`, `projeteis_no_degrau_mais_alto`, `pool_e_culling`). O determinismo dos disparos com o robo andando nao foi portado (depende do robo); a pista e deterministica.
- `test_d112_estrada_larga.gd`: `linhas_deixam_faixa_livre_no_degrau_mais_alto_ferro/_desafiante` (-> `area_larga_em_toda_a_pista` e teto por elo em `dificuldade_sobe_ao_longo_da_pista`), `robo_de_escape_na_estrada_larga` (-> `projeteis_no_degrau_mais_alto`).

## Estado (vermelho antes da implementacao)

Rodada headless de `tests/reflexo` (403 testes): 378 verdes, 25 vermelhos, todos da D-113: os 3 do bug (motivos na tabela acima: 85% das ordens sem movimento, 30 m de 139 m, area 0,00, `is_walkable` falso onde ela esta, trechos 1-2 sem barreira/buraco/projetil), os 20 de `test_d113_pista.gd` (falta `pista_reflexo.tres`; modo sem `get_track()`), e `test_dados_das_levas`/`test_d110_dados_dos_projeteis` (`hazard_first_wave` 3, esperado 2). Verdes: `test_d113_guarda_*`, os D-109 alterados (`auto_liga`, `menu`). `tests/pausa` 19/19 e `tests/perf` 14/14 verdes.

Os caminhos dos testes da pista depois da checagem do contrato nao rodam no main (sem a API); o implementador deve avisar se algum calculo do teste estiver errado em vez de contornar.

## Duvidas para o gerente/usuario

1. Buracos no trecho 1 em **todo** elo (D-113 (4)) obrigam a colocar `buraco` nos tipos de ferro..ouro (D-088 dava buraco so de platina para cima). Li a decisao ao pe da letra.
2. O trecho 1 com barreira + buraco contraria `steps[0].mix = 1` da D-109 (um tipo por leva no comeco). O teste aceita `max(mix, 2)` tipos por trecho e mantem o dado da D-109; estreia sozinha so do trecho 2 em diante.
3. Projeteis a partir do trecho 2 (`hazard_first_wave = 2`), como a D-113 diz; muda a D-109/D-110 (3a leva).
4. Pista montada antes: "acerto baixa um degrau" (D-109) nao vale mais para o terreno; continua para os projeteis (degrau H da D-110).
5. `"manual"` com `road_speed` e `"waves": false` continuam como harness de teste com a estrada correndo (empurrao/esmagamento da barreira, agenda continua da D-088). Retira-los obriga a reescrever ~150 testes de mecanica; proponho manter ate uma limpeza separada.
6. Parada dentro de um trecho com projeteis, eles continuam vindo pelo tempo ("pela posicao e pelo tempo"); parada no respiro nao vem nada.
7. A mare encosta = 1 acerto + `tide_push` para a frente, com `tide_hit_cooldown`; ela nunca para tras, e o empurrao contra uma barreira a leva para o lado livre mais perto a frente da mare.
8. Comprimento da pista = duracao da partida x `pace` (3,2 m/s proposto, ~1 km em 5 min); com o culling so ~40 m ficam ativos.
