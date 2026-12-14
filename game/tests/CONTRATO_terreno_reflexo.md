# Contrato: estrada do Reflexo (D-085 + D-088, substitui rampas/plato e a mudanca por turno da D-079)

> **D-088** (melhorias da estrada) esta na secao "D-088" no fim deste arquivo; as linhas marcadas "mudou com a D-088" abaixo foram atualizadas.

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-085** (o piso corre como uma estrada num sentido fixo, velocidade por elo; buracos, molhado, pegajoso, barreiras e rampas nascem no horizonte e vem com a estrada; ver chegar e o aviso; a heroina nao e arrastada; rampa = salto, no ar imune a chao/buracos/pisos/rasteiros, controle reduzido; valores em dados), **D-079** (o que continua: buraco = um acerto e volta ao piso; molhado e pegajoso; nunca fechar todas as rotas; dados por elo), **D-055** (reacao tipica por elo), D-068 (turnos de 30 s), D-064 (perigos escapaveis), D-010 (elo alto nunca mais facil), D-069 (W), D-067 (cartas), D-025 (acerto), D-021 (log), D-002 (pool, sem alocacao por frame, perf). Pedido do usuario via gerente: rampa visivelmente maior e mais ingreme (topo >= 1,2 m, >= 25 graus, comprimento 2..4 m, largura >= 3 m, pico do salto >= altura da rampa).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_terreno_reflexo.gd` | Dados por elo e globais (velocidade, agenda, tipos, regra de ver chegar, salto passa um bloqueio, rampa grande/ingreme, materiais); `ReflexoSkill.GROUNDED`; chave `terrain` (padrao `"off"`; menu e "Jogar de novo" = `"auto"`); `"off"` nao muda nada; estrada (deslocamento = velocidade x dt, chave `road_speed`, sentido fixo vindo do fundo da tela, visual pelo shader); elementos (andam com a estrada, somem na borda de perto, nascem no horizonte na agenda do elo, saco embaralhado, determinismo com `seed`, corredor livre em todo quadro, sem sobreposicao); pool; sem alocacao por frame; visual de cada tipo (rampa com o topo na altura dos dados, barreira solida); a rampa sobe para tras. |
| `tests/reflexo/test_terreno_reflexo_piso.gd` | Heroina parada nao e arrastada; buraco (em cima = 1 acerto, chegando pela estrada, robo com a reacao do elo escapa vendo chegar, entrar andando = 1 por entrada, Flash); molhado (desliza ao parar, demora a virar); pegajoso (fator x W x cartas x lentidao); barreira (empurra, prensada na borda = 1 acerto, bloqueia quem anda contra); rampa e salto (sobe a rampa, salta no topo, arco ate `jump_apex`, tempo no ar da fisica (D-097, antes `jump_seconds`), nao sai do lugar sem comando, controle `air_control`, passa por cima de buraco e barreira, pousar no buraco = acerto, rasteiro no ar = desvio com `airborne: true`, voador no ar = acerto). |
| `tests/reflexo/test_terreno_reflexo_padroes.gd` | **D-088, dados**: curva de velocidade e faixas por elo, campos globais novos, ver chegar no teto, salto alcanca o bloqueio depois da rampa, densidade nao cresce com a velocidade, uniform `lane_count` no shader, biblioteca de padroes (existe, valida, saida garantida, rampa com proposito, introducao so com o tipo novo, cobre cada elo, ver chegar e trocar de faixa cabem na reacao). |
| `tests/reflexo/test_terreno_reflexo_fluxo.gd` | **D-088, em jogo**: velocidade sobe por turno ate o teto, chave `road_speed` fixa a velocidade, acerto desacelera e volta suave, API das faixas e uniform no material, elementos do `"auto"` em faixas inteiras, blocos = padroes da biblioteca, um tipo novo por vez, rampa logo antes de um bloqueio, obstaculos chegam na batida (velocidade fixa e com a curva), perigo automatico nao empilha com obstaculo, mais velocidade = menos bloqueios vivos e chegadas espacadas em tempo; fora da estrada nao e andavel (guardas, andando e de Flash); perigo automatico escapavel dentro da estrada; salto com a estrada lenta ainda alcanca. |
| `tests/reflexo/test_terreno_reflexo_d091.gd` | **D-091**: camera em perspectiva atras/acima da heroina (horizonte visivel, elementos crescem), rolagem lisa por quadro desenhado, rampa e salto sem teleporte nem quadro parado, decolagem sem travada, parada sem comando nao anda (secao "D-091" no fim). |
| `tests/perf/perf_salto_reflexo.tscn` (+ `.gd`) | Cenario de perf da D-091 (nao e GUT): sobe rampas e salta; PERF OK e `PERF_SALTO` por salto. |
| `tests/reflexo/test_terreno_reflexo_salto_fisico.gd` | **Salto fisico** (refina a D-091, secao "Salto fisico" no fim): rampa com a barreira logo atras (padrao D-088) decola, passa e pousa sem empurrao nem acerto; decolagem continua a velocidade vertical da rampa; gravidade constante; sombra sob a heroina em todo quadro desenhado; pose do modelo sem estalo; clipe tocando no ar; clipes do manifesto existem no modelo importado; sem deslocamento de raiz. |
| `harness/scenes/salto_probe.tscn` (+ `.gd`) | Medidor renderizado (nao e GUT, nao e teste): grava por quadro desenhado heroina, ossos do modelo, sombra, camera, piso, rampa e barreira (CSV), com Movie Maker opcional. Uso no cabecalho do `.gd`. |
| `tests/perf/perf_terreno_reflexo.tscn` (+ `.gd`) | Cenario de perf (nao e teste GUT): desafiante com `terrain: "auto"`, turnos curtos, perigos automaticos, a heroina andando. Precisa continuar PERF OK. |
| `tests/reflexo/test_d112_estrada_larga.gd` | **D-112** (secao "D-112" no fim): 5 faixas de 4,5 m em todo elo (dados, API, trilhos, material), ela anda ate um corpo de cada trilho, camera mostra os dois trilhos com a heroina no terco de baixo (1920x1080 e 1280x720), teto de faixas bloqueadas por elo deixa faixa livre, padroes de 5 faixas validos e na reacao, robo de escape da D-110 na estrada larga, guardas Reflexo sem estrada e Kiting. |

Rodar: `.\scripts\test.ps1 -Filter test_terreno_reflexo` (pega os cinco arquivos). Apoio: `tests/_support/terreno_reflexo.gd` e `tests/_support/estrada_d088.gd`. Os testes antigos do Reflexo continuam iguais porque o padrao do `scenario_setup` e `terrain: "off"`.

## Dados: `res://data/terreno_reflexo.tres`

Recurso `TerrenoReflexoTable` (`res://src/core/terreno_reflexo_table.gd`) com `entries` = um `TerrenoReflexoParams` por elo de `Rules.ELOS`. Os campos da D-079 que nao valem mais (`changes_per_turn`, `warn_seconds`, `warn_material`, `safe_radius`, `escape_path_min`, `ramp_size`, `ramp_rise_seconds`) podem sair.

### Por elo (`entries`)

| Campo | Regras testadas |
| --- | --- |
| `elo` | todo elo tem entrada |
| `road_speed` (m/s) | **mudou com a D-088**: velocidade **inicial** (turno 1); 2..12; nao desce com o elo; desafiante > ferro |
| `spawn_interval` (s) | **mudou com a D-088**: intervalo minimo entre **chegadas** de linhas no turno 1; 0,4..6; nao sobe com o elo; desafiante < ferro |
| `types` (PackedStringArray) | so ids de `TYPES`, sem repeticao; **todo elo tem `"rampa"`** e (D-088) pelo menos um bloqueio (`barreira` ou `buraco`) para a rampa ter proposito; contem os tipos do elo anterior; desafiante tem os 5 |
| `road_speed_step`, `road_speed_max`, `lane_count` | D-088 (secao no fim) |

### Globais

| Campo | Regras testadas |
| --- | --- |
| `spawn_distance` | centro do elemento nasce em `s = -spawn_distance` (ver eixos); `>= 18 + maior meia-profundidade`; `<= 40` |
| `despawn_distance` | o elemento some quando a borda de tras (`s` minimo) passa disso; `>= 18 + meia-profundidade + corpo`; `<= 40` |
| `first_spawn_seconds` | primeiro elemento do `"auto"` (desde o log `reflexo/started`); 0..5 |
| `turn_interval_factor`, `min_spawn_interval` | intervalo (entre chegadas, D-088) no turno `r` = `max(spawn_interval * factor^(r-1), min_spawn_interval)`; factor 0,8..1; minimo 0,3..`spawn_interval` do desafiante |
| `escape_gap_min` | corredor livre minimo (m) para o centro da heroina; `3 * corpo`..6 |
| `hole_size`, `wet_size`, `sticky_size` | lado (quadrado): 2..6, 2..8, 2..8 |
| `barrier_width` (atravessada), `barrier_depth` (ao longo), `barrier_height` | 2..8; 0,4..2; `>= 0,8` e `< jump_apex` |
| `ramp_width` (atravessada), `ramp_length` (ao longo), `ramp_height` (topo) | largura 3..8; comprimento 2..4; altura 1,2..3; `altura / comprimento >= 0,47` (>= 25 graus) |
| `jump_gravity` (**D-097**, substitui `jump_seconds`), `jump_apex`, `air_control` | gravidade fixa 2..20 m/s^2; `ramp_height <= jump_apex <= 4` e `jump_apex <=` pico parado de todo elo (secao "Salto fisico"); 0,2..0,8 |
| `wet_inertia`, `sticky_factor` | como na D-079 (`tau = -1/ln` entre 0,25 e 1 s; fator 0,3..0,85) |
| `road_tile_length` | periodo do padrao do piso (m), 1..10 |
| `road_material` | `ShaderMaterial` com o uniform `road_offset` |
| `wet_material`, `sticky_material`, `hole_material`, `hole_rim_material` | como na D-079 (azul brilhante; verde/roxo fosco; escuro; borda emissiva longe do vermelho) |
| `barrier_material` | `BaseMaterial3D` opaco, emissivo (energia >= 1), brilho a >= 30 graus de matiz do vermelho |
| `ramp_material` | `BaseMaterial3D` |

Albedos de molhado, pegajoso, buraco, barreira e rampa a >= 0,2 de distancia RGB entre si.

Regras de seguranca (todo elo):
- **Ver chegar (D-055)**: `lead = (spawn_distance - maior meia-profundidade - 18) / road_speed`; `velocidade_heroina * (lead - reacao) * 0,85 >= maior meia-largura de bloqueio + corpo` (heroina na borda de longe da arena sai de lado a tempo).
- **Salto util** (mudou com a D-097): `road_speed * air_s(road_speed) >= max(hole_size, barrier_depth) + 2 * corpo + 0,5`, com `air_s` o tempo no ar da fisica parada (secao "Salto fisico").
- Um bloqueio sempre deixa corredor: `maior largura de bloqueio + 2 * corpo + escape_gap_min <= 36 - 2 * corpo`.

## Eixos da estrada

- `get_road_direction() -> Vector3`: sentido em que a estrada corre; unitario, no chao, **alinhado a um eixo** (+X, -X, +Z ou -Z), constante, e vindo do fundo da tela para a camera (`dot(sentido, frente da camera no chao) < -0,1`).
- `s` = coordenada ao longo (`ponto . sentido`); `c` = atravessada (`ponto . (-sentido.z, sentido.x)`). O horizonte e `s` negativo; a borda de perto, `s` positivo. A "frente" de um elemento e o lado de `s` maior.
- Retangulos (Rect2 no plano XZ, `position = (x min, z min)`): buraco/molhado/pegajoso quadrados; barreira `barrier_width` atravessada x `barrier_depth` ao longo; rampa `ramp_width` x `ramp_length`.

## Tipos e perigos

- `res://src/modes/reflexo/reflexo_terrain.gd` (`ReflexoTerrain`): `const TYPES = ["buraco", "molhado", "pegajoso", "barreira", "rampa"]`; no **`TerrenoDinamico`** (Node3D) filho do modo. Funcoes por frame (prefixos `_process`, `_physics_process`, `tick`, `_tick`, `update`, `_update`, `advance`, `_advance`) sem alocacao (mesma regex de `test_projeteis_sem_alocacao.gd`).
- `ReflexoSkill.GROUNDED: Dictionary` (tipo -> bool) com **todo** tipo de `ReflexoSkill.TYPES` (tipo novo precisa declarar). Decisao do testador (ajustavel pelo gerente): rasteiros = `circle`, `anel`, `cone`; voadores = `skillshot`, `dash`, `bolha`, `leque`, `orbe`, `bumerangue`. Futuros: `poca` (Poca Persistente), `chuva`, `muralha` seriam rasteiros.

## Modo (`reflexo_mode.gd`)

- `scenario_setup`: `terrain` = `"auto"` (estrada + elementos na agenda), `"manual"` (estrada corre, so `add_terrain` cria) ou `"off"` (**padrao**; nada muda: sem no `Estrada`, `get_road_offset() = 0`, `get_road_speed() = 0`). Chave nova **`road_speed`** (float >= 0) sobrescreve a velocidade do elo (0 = estrada parada, usada nos testes de piso). `seed` e `round_seconds` como antes.
- `menu.start()` do Reflexo e `play_again()` do resultado do Reflexo constroem com `terrain: "auto"`; `Flow.build_mode("reflexo", elo)` sem `extra` continua `"off"`.
- `get_road_offset() -> float`: soma `road_speed * delta` a cada quadro de fisica (so com a partida rodando e sem oferta de carta aberta).
- `get_road_speed() -> float`, `get_road_direction() -> Vector3`, `get_terrain_setting() -> String`.
- `add_terrain(type, center: Vector3, size := -1.0) -> int`: cria **agora** o elemento centrado em `center` (y ignorado), ja valendo, andando com a estrada; `size > 0` troca o lado (quadrados) ou a largura atravessada (barreira/rampa). `-1` com `"off"`, tipo desconhecido ou partida encerrada. Loga `terrain_spawn`.
- `get_terrain_patches() -> Array`: um Dictionary por elemento vivo: `id`, `type`, `rect: Rect2` (posicao atual), `node: Node3D` (visual, dentro de `TerrenoDinamico`).
- `get_floor_type(x, z)`: `"normal"`, `"buraco"`, `"molhado"`, `"pegajoso"`, `"barreira"`, `"rampa"`.
- `get_ground_height(x, z)`: 0; na rampa, a superficie: 0 na frente (`s` maximo) subindo linear ate `ramp_height` atras (`s` minimo).
- `is_walkable(x, z)`: dentro da arena (`|x|, |z| < 18`) e fora de buraco e de barreira; **mudou com a D-088**: com terreno ligado, tambem dentro da estrada (`|c| < lane_count * lane_width / 2`).

### Movimento e agenda

- Todo elemento anda exatamente `road_speed * delta * sentido` por quadro (nada atravessado). Some (log `terrain_end`, sai da lista, no volta ao pool) quando a borda de tras passa `despawn_distance`.
- `"auto"` (**mudou com a D-088**): primeiro elemento entre `first_spawn_seconds` e `first_spawn_seconds + spawn_interval + 0,5 s` depois do inicio (espera a batida). Os elementos vem dos **padroes** da biblioteca (o saco embaralhado saiu), em faixas inteiras, chegando na batida. Os que nao sao rampa nascem com o centro em `s = -spawn_distance` (+- `road_speed_max * dt + 0,05`, para poder acertar a batida); todos nascem inteiros fora da arena (`s` maximo `<= -18`), com a profundidade dos dados e dentro da largura da estrada (`|c| <= W/2`, D-088). RNG pela `seed` (mesma seed + heroina parada = mesmos tipos, retangulos e quadros).
- **Nunca fechar todos os caminhos** (**mudou com a D-088**): em todo quadro, para cada bloqueio vivo (`buraco`, `barreira`), a "parede" dele (bloqueios vivos cuja faixa ao longo encosta na dele crescida de `2 * corpo`), com as faixas atravessadas crescidas de `BODY_RADIUS`, deixa dentro de `[-W/2 + corpo, W/2 - corpo]` (estrada, D-088) um intervalo livre `>= escape_gap_min`, **ou** ha uma rampa viva na frente de um bloqueio dessa parede (folga `0..ramp_follow_max`, faixas dentro das dele). A uniao de todos os bloqueios vivos nao precisa mais deixar corredor (os padroes trocam a faixa livre de uma linha para a outra). Elementos vivos nunca se sobrepoem. (Rampa, molhado e pegajoso nao bloqueiam.)

### A heroina na estrada

- **Nao e arrastada**: parada, a posicao no chao dela nao muda (< 1 mm) com molhado/pegajoso/rampa passando por baixo. So o comando do jogador (e o empurrao da barreira) a move.
- **Buraco**: centro dentro do `rect` de um buraco, no chao = **um** acerto: `hit` +1, `take_hit(dano, "reflexo_buraco", "terrain")`, log `reflexo/hit` com `id`, `type = "buraco"`, `kind = "terrain"`, `rect: [x, z, w, d]` (do buraco no quadro) e `respawn: [x, z]`. No mesmo quadro ela vai para o ponto andavel mais proximo a `>= BODY_RADIUS` do `rect` que **nao** esteja no caminho do buraco (frente dele: `s > frente` com `c` na faixa do buraco +- corpo): lados ou atras; a no maximo (distancia ate essa borda + corpo + 0,3); e **para** (comando cancelado). Um acerto por entrada.
- **Molhado / pegajoso**: mesmo modelo da D-079 (inercia `wet_inertia`; `current_move_speed() x sticky_factor`), so no chao.
- **Barreira** (decisao do testador): solida. O corpo nunca entra nela (`rect_dist >= corpo`), nem andando contra. Se a barreira chega nela, empurra no sentido da estrada: `s` dela = frente da barreira + corpo (+-0,05), `c` igual; empurrar nao e acerto. Se o empurrao a levaria alem da borda (`s > 18 - corpo`), ela e **prensada**: um acerto (`reflexo/hit` `type = "barreira"`, `kind = "terrain"`, `id`, `rect`, `respawn`) e vai para o ponto andavel mais proximo ao lado da barreira (fora dela); um acerto so.
- **Rampa e salto**: com o centro dentro do `rect` da rampa (no chao) ela fica na superficie (`y = get_ground_height` +-0,05). Quando o centro sai do `rect` estando na rampa (passou pelo topo; qualquer borda menos a da frente), ela **salta**: `Player.is_airborne() == true`, log `reflexo/jump` (`id` da rampa, `pos: [x, z]`, `seconds`). Fica no ar o tempo da fisica `air_s(estrada)` (+-2 quadros; **mudou com a D-097**, antes `jump_seconds`), `y > 0` em todo quadro no ar, arco com pico `>= jump_apex` e igual ao da fisica (+-0,05); pousa com `y = 0`, `is_airborne() == false`, log `reflexo/land` (`pos`, `floor` = piso no pouso). No ar anda `current_move_speed() x air_control` na direcao do comando (+-5%); sem comando, nao sai do lugar.
- **No ar** ignora buraco, molhado, pegajoso e barreira (sem empurrao, sem acerto). Pousar dentro de um buraco = o acerto do buraco no quadro do pouso (+-1).
- **Perigos no ar**: um perigo rasteiro (`GROUNDED[type] == true`) que a pegaria resolve como **desvio**: log `reflexo/dodge` com `airborne: true` (nao e acerto). Voadores acertam normalmente.

### Visual

- `Estrada` (MeshInstance3D dentro de `TerrenoDinamico`, so com terreno ligado): cobre a arena (>= 36 x 36, centro a < 0,5 m), material `ShaderMaterial` com o shader de `road_material`; o uniform `road_offset` = `fposmod(get_road_offset(), road_tile_length)` (+-0,01) a cada quadro.
- Cada elemento: `node` visivel com `MeshInstance3D` do material do tipo cobrindo o `rect` (>= 90% de cada lado, centro a <= 0,25 m); buraco com outra malha `hole_rim_material`; rampa com o topo da caixa no mundo `>= ramp_height - 0,05`; barreira `>= barrier_height - 0,05`.
- Pool: nos dentro de `TerrenoDinamico` iguais no turno 3 e no 9 (`"auto"`), <= 64; nos do modo nao crescem.
- Sem alocacao: `Performance.OBJECT_COUNT` constante por 120 quadros com a estrada `"auto"` correndo (nascendo elementos) e a heroina andando.

### Log (D-021)

| Evento | Dados |
| --- | --- |
| `reflexo/terrain_spawn` | `id`, `type`, `rect: [x, z, w, d]`, `round`; no `"auto"` (D-088) tambem `pattern` (id do padrao), `pattern_seq` (numero do bloco, crescente), `row`, `lanes` (mascara) |
| `reflexo/warn` (perigo automatico com terreno ligado, D-088) | campos de sempre + `aim: [x, z]` (ponto mirado) |
| `reflexo/terrain_end` | `id`, `type` |
| `reflexo/jump` | `id`, `pos: [x, z]`, `seconds` |
| `reflexo/land` | `pos: [x, z]`, `floor` |
| `reflexo/hit` (terreno) | `id`, `type` (`"buraco"`/`"barreira"`), `kind = "terrain"`, `rect`, `respawn: [x, z]` |
| `reflexo/dodge` (rasteiro no ar) | campos de sempre + `airborne: true` |

## Performance (D-002)

- `perf_efeitos_reflexo` continua PERF OK (terreno desligado).
- `perf_terreno_reflexo` precisa continuar PERF OK:
  ```powershell
  .\scripts\perf.ps1 -Name terreno_reflexo -Scene res://tests/perf/perf_terreno_reflexo.tscn -Seconds 15
  ```

## Duvidas para o gerente/usuario

- Camera: com o iso atual (ortho 24, yaw 45) a arena 36 x 36 nao cabe inteira na tela; o horizonte pode ficar fora de vista. Os testes so garantem a regra de tempo (ver chegar >= reacao); enquadrar a estrada e decisao visual.
- A agenda acelera por turno (`turn_interval_factor`); se o usuario preferir intervalo fixo, factor = 1 passa.

## D-088: melhorias da mecanica da estrada

Decisao **D-088** (refina a D-085): (1) velocidade em curva; (2) faixas; (3) padroes montados; (4) rampa com proposito; (5) sem empilhar ameacas; (6) obstaculos no ritmo (D-080); (7) densidade casada com a velocidade. Outro agente deixa a estrada mais lenta e o shader mais simples ao mesmo tempo: **nenhum teste fixa os valores** (so faixas e regras entre campos).

### Dados novos

Por elo (`TerrenoReflexoParams`):

| Campo | Regras testadas |
| --- | --- |
| `road_speed` | agora e a velocidade **inicial** (turno 1) |
| `road_speed_step` (m/s por turno) | `0 < step <= 3` |
| `road_speed_max` (teto) | `>= road_speed + step`; `<= 12`; alcancado ate o turno 10 (`road_speed + 9 * step >= max`); nao desce com o elo |
| `lane_count` | inteiro 3..5 |

Globais (`TerrenoReflexoTable`):

| Campo | Regras testadas |
| --- | --- |
| `speed_ease_seconds` | 0,1..2: tempo para chegar a nova velocidade (degrau do turno, descida do acerto), sem tranco |
| `hit_slow_factor` | 0,3..0,9 |
| `hit_slow_seconds` | `> speed_ease_seconds`, `<= 6`: lenta ate esse tempo depois do acerto |
| `hit_recover_seconds` | 0,3..4: volta suave a velocidade do turno |
| `ramp_follow_max` | 0..3 m: folga maxima entre a traseira da rampa e a frente do bloqueio dela |
| `hero_line` | `s` da linha da heroina (chegada dos obstaculos), em `[-9, 9]` |
| `no_stack_seconds` | 0,2..2: janela do "sem empilhar" |
| `lane_width` | 3,5..4,5 m (decisao do gerente: faixas estreitas, troca rapida); `escape_gap_min <= lane_width - 2 * corpo` |

Regras entre campos (todo elo):
- **Corredor dentro da estrada**: `2 * maior meia-largura de bloqueio dos dados + 2 * corpo + escape_gap_min <= lane_count * lane_width - 2 * corpo` (o teste antigo, com a arena de 36 m, continua).
- **Ver chegar no teto** (D-055): a regra antiga com `road_speed_max` no lugar de `road_speed` (o teste antigo, com a inicial, continua).
- **Salto alcanca o bloqueio** (mudou com a D-097): `road_speed * air_s(road_speed) >= ramp_follow_max + max(hole_size, barrier_depth) + 2 * corpo + 0,5`.
- **Densidade**: `velocidade_do_turno(r) * intervalo(r)` (metros entre linhas) nunca diminui de um turno para o seguinte (turnos 1..10). Vivos ao mesmo tempo ~ distancia / (v x intervalo): mais rapido = igual ou menos.

### (1) Curva de velocidade

- Sem a chave `road_speed` (com ela a velocidade e fixa: sem curva e sem desacelerar no acerto; usada nos testes de piso, ritmo e densidade), em `"auto"` e em `"manual"`:
  - o turno 1 comeca em `road_speed`; no turno `r`, a partir de `speed_ease_seconds` depois do inicio do turno, `get_road_speed() = min(road_speed + road_speed_step * (r-1), road_speed_max)` (+-1%); sem acerto nunca desce.
  - **acerto** (qualquer `reflexo/hit`): ate `speed_ease_seconds` depois a velocidade so desce, sem tranco (queda por quadro `<= 2,5 x` a media), ate `v x hit_slow_factor`; fica nisso (+-2% de v) ate `hit_slow_seconds` depois do acerto; entao so sobe, sem tranco (subida por quadro `<= 2,5 x` a media), e `hit_recover_seconds` depois esta de volta a velocidade do turno (+-1%).
  - `get_road_offset()` continua a soma de `get_road_speed() x dt` (a do quadro ou a do anterior, +-0,0001).
  - **Salto com a estrada lenta** (**substituida pela D-097**: com gravidade fixa o tempo no ar nao estica; o teste virou `test_salto_com_a_estrada_desacelerada_segue_a_fisica`: no ar `air_s(velocidade na decolagem)` +-2 quadros). Texto antigo, so historico: enquanto ela esta no ar passa por baixo dela pelo menos `velocidade_do_turno x jump_seconds` de estrada (-0,05 m - 1 quadro): com a estrada desacelerada o tempo no ar cresce na mesma proporcao (no maximo `jump_seconds / hit_slow_factor` + 2 quadros). Sem desaceleracao continua `jump_seconds` (teste de piso). Assim a regra "salto alcanca o bloqueio" (velocidade inicial) vale tambem depois de um acerto.

### (2) Faixas e estrada estreita (decisao do gerente)

- A estrada tem `lane_count` faixas de `lane_width` (global): largura da estrada `W = lane_count x lane_width` (3 faixas ~ 12 m, 5 ~ 20 m), **centrada na arena** (`c` de `-W/2` a `W/2`); ao longo continua a arena (`|s| < 18`). Faixa `i` vai de `c = -W/2 + i * w` a `-W/2 + (i+1) * w` (faixa 0 do lado de `c` negativo). Mascara de faixas: bit `i` = faixa `i`.
- **Fora da estrada nao e andavel**: com terreno ligado, `is_walkable(x, z)` e `false` com `|c| >= W/2` (as guardas das bordas seguram como as paredes do mapa); dentro (`|c| <= W/2 - corpo`) segue as regras de antes. Andando ou de Flash, o centro da heroina nunca passa `|c| = W/2 - corpo` (+0,02). O acerto do buraco e a barreira prensada devolvem a heroina dentro da estrada (ja era "ponto andavel").
- O corredor livre (regra do quadro) e as regras de reacao dos padroes contam so a largura da estrada.
- **Perigos dentro da estrada** (D-055/D-064 continuam): com terreno ligado, todo perigo automatico precisa deixar uma fuga que caiba na estrada. Teste: com a heroina colada na guarda, no quadro do aviso, andando a distancia de escape do perigo (`Perigos.need`: tamanho + corpo, a mesma dos testes de escape) a partir dela numa direcao de fuga (perigo de linha: perpendicular a `from -> to`, um dos dois lados; de area `circle`/`anel`/`cone`: alguma de 16 direcoes), o centro termina com `|c| <= W/2 - corpo` e `|s| <= 18 - corpo`. Se nao caberia, o lancador automatico mira de outro jeito (ex.: linha correndo ao longo da estrada). Os testes de escape antigos (terreno desligado, arena inteira) nao mudam.
- Modo: `get_lane_count() -> int`, `get_lane_width() -> float`, `get_lane_center(i) -> float` (o `c` do centro).
- Visual: o shader de `road_material` tem o uniform `lane_count` e o material da `Estrada` recebe `lane_count = get_lane_count()` (o desenho das linhas e livre).
- Todo elemento do `"auto"` cobre faixas inteiras: atravessado = exatamente `[borda da primeira faixa, borda da ultima]` da mascara do log (+-0,01). (`add_terrain` continua livre: e ferramenta de teste.)

### (3) Padroes montados: `res://data/padroes_reflexo.tres`

- Recurso com `patterns: Array`; cada padrao (Resource ou Dictionary) com `id: String` (unico), `lane_count: int` (3..5; so elos com esse numero de faixas usam), `intro: String` (`""` ou o tipo que o padrao apresenta) e `chunks: Array` de pedacos com `lanes: int` (mascara **contigua**, nao vazia, dentro das faixas), `type: String` (de `TYPES`) e `row: int` (linha `>= 0`; a primeira e 0). A linha `k` chega pelo menos `k` intervalos depois da linha 0 (na batida).
- Validacao de cada padrao: dois pedacos da mesma linha nao dividem faixa; **toda linha com bloqueio tem saida** (faixa sem bloqueio ou faixa com rampa); toda rampa tem na **mesma linha** um bloqueio cobrindo todas as faixas dela; padrao de introducao so tem o tipo `intro` (a introducao de `rampa` pode trazer o bloqueio dela).
- Cobertura: todo elo tem, para o seu `lane_count` e so com tipos do elo, pelo menos um padrao normal e um de introducao para cada um dos seus tipos.
- Reacao (D-055, por elo, padroes usaveis por ele): (a) vindo do horizonte no teto, de qualquer ponto de uma faixa sem saida ate o interior de uma saida (meia corrida entre duas saidas; corrida inteira se encosta na borda; + corpo) cabe em `velocidade_heroina * (lead_no_teto - reacao) * 0,85`; (b) entre duas linhas com bloqueio do mesmo padrao (`k` linhas de distancia = `k x` o menor intervalo do elo nos 10 turnos), de qualquer saida da primeira ate uma saida da segunda (`|faixas| x w + corpo`; 0 se a mesma faixa serve) cabe no mesmo calculo com esse tempo.
- Em jogo (`"auto"`): cada bloco (`pattern_seq`) e um padrao inteiro da biblioteca (mesmos tipos, mascaras e linhas; o ultimo bloco pode estar incompleto), usavel pelo elo. **Um tipo novo por vez**: a primeira vez que um tipo aparece e num bloco cujo padrao tem `intro` = esse tipo e que nao traz outro tipo novo (so a `rampa` pode vir com bloqueios ja vistos). Determinismo pela `seed` (teste antigo).

### (4) Rampa com proposito

- Toda rampa do `"auto"` nasce no **mesmo quadro** de um bloqueio (`barreira`/`buraco`) da mesma linha do mesmo bloco que cobre as faixas dela; a rampa fica na frente (chega antes): `s minimo da rampa - s maximo do bloqueio` em `[0, ramp_follow_max]`.

### (5) Sem empilhar ameacas

- Todo `reflexo/warn` de lancamento automatico (terreno ligado) tem `aim: [x, z]`. Faixa do perigo = faixa de `aim . (-dir.z, dir.x)` (fora da estrada = faixa da borda). Nenhum obstaculo (elemento que nao e rampa) cobrindo essa faixa chega a linha da heroina entre `t - no_stack_seconds` e `t + warn_s + no_stack_seconds` (`t`, `warn_s` do aviso). Como evitar (mirar outra faixa, adiar) e do implementador.

### (6) Ritmo

- **Chegada** de um elemento = o quadro em que a borda da frente (`s` maximo) passa `hero_line`. Todo elemento que nao e rampa chega com `get_music_time()` a no maximo **1 quadro** de um ponto da grade de `get_beat_clock()` (`grid_seconds`). Vale com a velocidade fixa e com a curva (degrau de turno no meio do caminho); elementos que estavam na estrada durante a desaceleracao de um acerto (do acerto ate `speed_ease + hit_slow + hit_recover` depois) ficam de fora. A rampa vem presa ao bloqueio dela (item 4).

### (7) Densidade

- Intervalo em tempo: chegadas de obstaculos (agrupadas por quadro) ficam a `>= intervalo do turno - 1 quadro` uma da outra.
- Mesma seed com a estrada fixa na inicial e no teto: depois de encher a estrada, a media de bloqueios vivos por quadro no teto `<= 1,05 x` a da inicial `+ 0,05`.

### Testes travados alterados pela D-088

Em `test_terreno_reflexo.gd` e `test_terreno_reflexo_piso.gd`, posicoes da heroina e alvos atravessados passaram para `|c| <= NARROW_C` (4 m, dentro da estrada mais estreita, 3 x 3,5 m), e as corridas longas do molhado/pegajoso passaram a ir **ao longo** da estrada (36 m) em vez de atravessadas; a barreira de `test_barreira_bloqueia_quem_anda_contra_ela` usa largura 3 m. Motivo: estrada estreita e fora dela nao andavel (decisao do gerente). As regras testadas nao mudaram.

| Teste | Mudanca | Por que |
| --- | --- | --- |
| `test_auto_some_depois_de_atravessar_a_estrada`, `test_sem_alocacao_com_a_estrada_correndo`, `test_visual_*` | heroina em `c = 4` em vez de 15 / 5 | estrada estreita |
| `test_buraco_robo_com_reacao_do_elo_escapa`, `test_buraco_entrar_andando_conta_um_por_entrada`, `test_buraco_flash_para_dentro_conta`, `test_barreira_bloqueia_quem_anda_contra_ela` (piso) | alvos/inicio em `|c| <= 4`; Flash em `c = 2,5`; barreira de 3 m | estrada estreita |
| `_slide`, `_overshoot`, `_wet_mode`, `test_pegajoso_multiplica_a_velocidade` (piso) | correm ao longo da estrada | 2 s correndo nao cabem atravessados numa estrada de 10,5 m |
| `_auto_run` (apoio) | parametro `extra` (sobrescreve a configuracao) | para fixar `road_speed` |
| `test_auto_nasce_no_horizonte_na_agenda_do_elo` | sairam "largura = dados" e "um a cada intervalo +-1 quadro"; primeiro elemento numa janela; tolerancia do horizonte `road_speed_max * dt + 0,05`; rampa so precisa nascer inteira fora da arena | itens 2, 3, 4 e 6: faixas inteiras, padroes, rampa presa ao bloqueio, chegada na batida |
| `test_auto_some_depois_de_atravessar_a_estrada` | roda com `road_speed` fixo | item 1: com a curva e a desaceleracao, o tempo de viagem deixa de ser distancia / velocidade do elo |
| `test_auto_saco_tem_cada_tipo_uma_vez_por_bloco` | **removido** (trocado por `test_auto_segue_os_padroes_da_biblioteca` e `test_auto_introduz_um_tipo_novo_por_vez`) | item 3: padroes substituem o saco |
| `test_auto_nunca_fecha_todos_os_caminhos` | corredor por "parede" de bloqueios, ou rampa na frente; medido dentro da estrada (`get_lane_count() x get_lane_width()`, ou a arena sem essa API) | itens 2, 3 e 4: os padroes trocam a faixa livre entre linhas; linha toda bloqueada pode ter saida pela rampa; estrada estreita |

### Duvidas para o gerente/usuario (D-088)

- Resolvido pelo gerente: faixas de `lane_width` 3,5..4,5 m, estrada = faixas x largura, fora dela nao andavel; salto com a estrada lenta = mais tempo no ar.
- "Buraco largo" (item 4) foi lido como qualquer buraco ou barreira cobrindo as faixas da rampa.
- Elementos em voo durante a desaceleracao de um acerto podem sair da batida (nao testado).
- Troca de faixa entre o fim de um padrao e o comeco do proximo nao tem regra propria (so o corredor por quadro).

## D-091: estrada em perspectiva, rolagem lisa e salto em arco

Decisao **D-091** (refina a D-085). Feedback do usuario: "ao subir na rampa eu deveria conseguir pular da rampa; hoje ta teleportando e o jogo meio que trava; a movimentacao do terreno nao ta natural, ta travada; nao acompanha a perspectiva do jogador"; e (via gerente) "o personagem esta se movendo sem que eu mova ele".

Testes: `tests/reflexo/test_terreno_reflexo_d091.gd` (entra no filtro `test_terreno_reflexo`). Cenario de perf renderizado (nao e GUT): `tests/perf/perf_salto_reflexo.tscn`.

Outros agentes fazem ao mesmo tempo a mecanica da D-088 e a interpolacao de fisica: os testes medem o comportamento (o que e desenhado, a posicao quadro a quadro), nao a implementacao. Todos usam `road_speed` fixo (a curva da D-088 fica de fora).

### Causas medidas (main `de19a5f`, headless `--fixed-fps 60`, e renderizado numa RTX 3060)

| Sintoma | Medida |
| --- | --- |
| "nao acompanha a perspectiva" | camera com a estrada **ortogonal** (size 28, pitch -40, yaw +18): o nascimento (`s = -spawn_distance`) projeta acima da tela (fora de vista); 2 m no chao medem o mesmo na tela em `s = -30` e em `s = 0` |
| "terreno travado" | `road_offset` e os nos dos elementos andam so no passo de fisica: com 4 quadros desenhados por passo (240 FPS / 60 Hz), passos desenhados `0 / 0,2 / 0 / 0` m (o mesmo tranco do teste da camera do kiting) |
| "teleportando" | entrar na rampa pelo **lado** poe a heroina na altura da rampa no mesmo quadro (+0,75 m de uma vez numa rampa de 1,5 m); pela borda alta de tras, +1,5 m. Subindo pela frente e continuo |
| "trava" no salto | na decolagem a altura fica **1 quadro parada** (dy 0 entre 0,067 e 0,064 m/quadro subindo andando; entre 0,025 e 0,064 parada). Nenhum Object/Resource/Node novo na decolagem (headless); renderizado, o primeiro salto teve quadro maximo de 5,5 ms com mediana 4,7 ms: **nao** e compilacao de shader nesta maquina. A velocidade no chao cai pela metade de um quadro para o outro na decolagem (`air_control` 0,5), o que tambem se le como tranco (nao travado por teste: a D-091 mantem o controle reduzido) |
| "anda sozinha" | parada, sem perigos e sem elementos encostando: **0 mm** de deriva em 25 s (bronze e desafiante, `"auto"`). Com perigos automaticos ela se move sem comando por: empurrao do **Orbe** (D-064, `Player.push`, ~1,4 m em 7 quadros, a cada acerto de orbe), barreira empurrando, volta do buraco e a rampa que passa por baixo (levanta e lanca o salto sem comando). Alem disso o piso corre sob a heroina parada sem animacao de corrida: visualmente ela "desliza" sobre a estrada (esteira). Nao reproduzido como bug de codigo: o teste fica como guarda |

### Dados novos

| Campo (global) | Regras testadas |
| --- | --- |
| `road_camera_fov` | campo de visao vertical (graus) da camera com a estrada, 30..75; a camera usa esse valor (+-0,5) |

### (1) Camera em perspectiva

Com a estrada ligada (`"auto"`/`"manual"`), 30 quadros depois do inicio, a `Camera3D` ativa:
- `projection == PROJECTION_PERSPECTIVE`, `fov = road_camera_fov`;
- fica **atras** da heroina (`s` da camera > `s` dela) e **acima** (`y >= 3 m`), olhando para baixo (`forward.y <= -0,1`) e para a frente da estrada (`dot(forward no chao, -sentido) > 0,7`);
- o ponto de nascimento (`s = -spawn_distance`, `c = 0`, chao) aparece na tela (margem 2%) e no alto (`y <= 40%` da altura); a heroina aparece na metade de baixo e abaixo do horizonte;
- perspectiva: 2 m atravessados no chao em `s = -spawn_distance, -18, -9, 0` medem cada um > 1,05 x o anterior na tela e em `s = 0` >= 2 x o do nascimento;
- guarda: em qualquer ponto andavel da estrada (`|s| = 14`, `|c|` ate a borda - corpo - 0,3) a heroina e o pico do salto (`+ jump_apex`) aparecem na tela (90 quadros depois de chegar). A camera pode seguir a heroina (como seguir e livre).

### (2) Rolagem lisa em todo quadro desenhado

Mesma reproducao do `test_camera_kiting_suave.gd`: `physics_ticks_per_second = 15` com `--fixed-fps 60` (4 quadros desenhados por passo). Medido por `get_tree().process_frame`:
- elemento: `get_global_transform_interpolated()` do `node` (ao longo da estrada);
- piso: `road_offset` do material da `Estrada` + o quanto a malha `Estrada` anda (desenhada) ao longo da estrada; desembrulhado pelo `road_tile_length`.
Cada passo desenhado fica entre 0,4 e 1,6 x `road_speed / 60` e a media a +-25% disso. (Interpolar a posicao dos nos e o uniform a cada quadro desenhado e do implementador; a regra antiga "uniform = fposmod(offset) a cada quadro de fisica" continua.)

### (3) Rampa e salto continuos

Quadro a quadro de fisica (`await get_tree().physics_frame`), com `v` = `current_move_speed()`:
- **sem teleporte**: o passo no chao por quadro `<= max(v antes, v depois) x dt x 1,1 + 0,01`;
- **sem degrau de altura**: `|dy|` por quadro `<= 1,5 x dt x max(sqrt(v0^2 + 2 jump_gravity ramp_height), ramp_height / ramp_length x (v + estrada))` (mudou com a D-097; antes `4 (jump_apex + ramp_height) / jump_seconds`);
- subindo a rampa andando contra a estrada: mais de 5 quadros na superficie (`y = get_ground_height +-0,05`), decola, pousa em `y = 0`; no ar, com o comando ativo, anda pelo menos `0,5 x v x air_control` por quadro;
- **sem quadro parado na decolagem**: `dy` do primeiro quadro no ar `>= 0,5 x dy` do ultimo quadro na rampa (andando e parada com a rampa passando por baixo);
- **entrar na rampa pelo lado** (estrada parada, rampa ao lado, ela anda atravessado para o meio dela) **ou pela borda alta de tras** (andando no sentido da estrada): nenhum teleporte nem degrau de altura. Como resolver (lado/fundo solidos, subir suave, nao subir) e do implementador.
As regras antigas da rampa (salta no topo, pico `>= jump_apex`, `air_control`) continuam; o tempo no ar e o da fisica (D-097).

### (4) Sem travada na decolagem

- De 15 quadros antes ate 12 depois da decolagem: `OBJECT_COUNT`, `OBJECT_RESOURCE_COUNT` e `OBJECT_NODE_COUNT` nao mudam;
- tempo de parede dos quadros da decolagem `<= max(8 ms, 3 x p90 dos quadros antes)` (headless);
- toda `MeshInstance3D` que aparece pela primeira vez depois da decolagem tem os materiais em `get_prewarm_list()` (ou `Player.get_prewarmed_materials()`);
- renderizado: `.\scripts\perf.ps1 -Name salto_reflexo -Scene res://tests/perf/perf_salto_reflexo.tscn -Seconds 15` precisa dar PERF OK; as linhas `PERF_SALTO` (maior quadro nos 10 quadros depois de cada decolagem x mediana) servem para conferir que o primeiro salto nao destoa.

### Parada sem comando

- Sem comando nenhum, estrada correndo na velocidade do elo (platina), um elemento de cada tipo passando a >= 1 corpo + 0,5 m dela de lado: em 6 s a posicao no chao muda `<= 1 mm`, a altura tambem, e nenhum acerto.
- Depois de chegar a um ponto clicado, fica parada (`<= 1 mm` em 3 s) com a estrada correndo.
- Se a estrada deve empurrar a heroina (esteira) ainda esta em conversa com o usuario: nenhum teste trava isso.

### Estado dos testes (vermelho antes da implementacao)

| Teste | Hoje |
| --- | --- |
| `test_dado_road_camera_fov` | vermelho: falta o campo |
| `test_camera_da_estrada_e_perspectiva_atras_e_acima_da_heroina` | vermelho: camera ortogonal |
| `test_horizonte_visivel_no_alto_e_heroina_embaixo` | vermelho: nascimento fora da tela |
| `test_elementos_crescem_ao_se_aproximar` | vermelho: mesmo tamanho perto e longe |
| `test_estrada_e_elementos_andam_lisos_em_cada_quadro_desenhado` | vermelho: passos 0 / 0,2 / 0 / 0 |
| `test_subindo_a_rampa_salta_em_arco_continuo` | vermelho: quadro parado na decolagem |
| `test_parada_a_rampa_a_levanta_e_decola_sem_travar` | vermelho: quadro parado na decolagem |
| `test_entrar_na_rampa_pelo_lado_ou_por_tras_sem_teleporte` | vermelho: +0,75 m (lado) e +1,5 m (tras) num quadro |
| `test_heroina_sempre_na_tela_em_qualquer_ponto_da_estrada` | verde (guarda para a camera nova) |
| `test_decolagem_nao_cria_nada_nem_trava` | verde (guarda) |
| `test_sem_comando_nao_anda_com_a_estrada_correndo`, `test_depois_de_chegar_fica_parada` | verde (guarda; a deriva nao reproduz sem perigos) |

### Duvidas para o gerente/usuario (D-091)

- O empurrao do Orbe (D-064) e a barreira empurrando continuam movendo a heroina sem comando: e o que o usuario sentiu? Se a regra mudar, e outra decisao.
- A heroina parada sobre a estrada correndo parece deslizar (sem animacao); se o usuario quiser que ela "corra no lugar", e decisao visual.
- A queda da velocidade no chao para `air_control` na decolagem e instantanea; uma transicao curta nao quebra `test_salto_controle_reduzido_no_ar` se durar <= 2 quadros.

## Salto fisico: rampa com bloqueio atras, arco continuo e o que e desenhado (refina a D-091)

Relato do usuario depois da D-091 (testes verdes): "O salto permanece com aspecto estranho, parece que esta acontecendo um teleporte. A fisica nao esta fazendo sentido." e "Quando estou subindo na rampa estou ficando travado pois tem um obstaculo logo apos."

Testes: `tests/reflexo/test_terreno_reflexo_salto_fisico.gd` (entra no filtro `test_terreno_reflexo`). Medidor renderizado: `harness/scenes/salto_probe.tscn` (casos `parada`, `andando`, `barreira`, `barreira_andando`; CSV por quadro desenhado e quadros do Movie Maker em `out/salto/<caso>-<fps>/`).

### Causas medidas (main `c8271ea`, renderizado numa RTX 3060, ouro, estrada fixa 3 m/s, interpolacao ligada, 60 e 120 FPS)

| Sintoma | Medida |
| --- | --- |
| "travado subindo a rampa com obstaculo logo apos" / "teleporte" | O padrao da D-088 poe a barreira a `0..ramp_follow_max` (0,2 m) atras da rampa, menos que o corpo (0,4 m). Perto do topo a barreira encosta no corpo e o empurrao da barreira (`_road_push`, e `_unblock_player` andando) a devolve para a rampa (`s` = frente da barreira + corpo): **ela nunca decola**. Fica a 1,30..1,40 m de altura, carregada 13,5 m para tras junto com a barreira (parada: 0,05 m/quadro; andando contra a estrada: idem, com a animacao `walk`), ate ser **prensada** na borda: acerto e queda de 1,35 m + deslocamento lateral num quadro. Os testes da D-091 usavam a rampa sozinha. |
| "a fisica nao faz sentido" (decolagem parada) | Na rampa ela sobe a 1,50 m/s (inclinacao 0,5 x estrada 3 m/s); no 1o quadro no ar sobe a **3,67 m/s (2,45 x)**: o arco e montado para pico `jump_apex` (2,6 m) em `jump_seconds` (1,5 s) e nao nasce da velocidade da rampa. Andando a rampa da 4,0 m/s e o arco sai a 3,74 (continuo). Gravidade do arco constante (6,3 m/s^2). Perfil fisico continuo com `v0 = 1,5 m/s` e 1,5 s no ar: g = 3,3 m/s^2 e pico 1,84 m. |
| sombra "teleportando" | A `SombraSalto` aparece (visible = true) sem reset da interpolacao: no 1o quadro desenhado ela esta na posicao velha (centro da arena, 4,3 m da heroina) e desliza ate os pes em um passo de fisica. |
| corpo "estalando" | O clipe `jump_loop` do manifesto vira `jump` na importacao (o Godot tira o sufixo `_loop`): no ar, passado o `jump_start` (0,3 s), **nenhum clipe toca** (pose parada por 1,2 s). No pouso a cabeca desce 0,27..0,33 m em relacao aos pes **num quadro** de 60 Hz (`jump_land` a 4,3 x + achatamento de 18%) e sobe ~0,1 m/quadro na volta; na decolagem sobe 0,14 m num quadro (esticada de 8% instantanea). |
| nao e causa | Sem deslocamento de raiz (osso `root` sem trilha; quadril < 0,15 m no plano). Camera (segue `s` com suavizacao), piso (malha + uniform) e elementos: lisos em todo quadro desenhado (0,025 m por quadro a 120 FPS, 3 m/s). |

### Regras novas

Todas com estrada fixa (`road_speed` = 3), ouro, heroina parada em `s = 0` (ou andando contra a estrada).

- **Rampa com bloqueio atras** (o par da D-088 item 4: barreira da largura da rampa, frente a `gap` da traseira da rampa, `gap` = 0 e `ramp_follow_max`), parada e andando:
  - antes de decolar a barreira nao a move: parada, passo no chao `<= 1 mm` por quadro; andando, `s` nunca cresce (nunca e empurrada de volta);
  - decola do topo (altura no ultimo quadro na rampa `>= ramp_height - 0,15`);
  - todo quadro com o corpo sobre a barreira (`rect_dist < corpo`): no ar e `y >= barrier_height + 0,2`;
  - pousa fora da barreira (`rect_dist >= corpo`) e nenhum acerto.
  Como resolver (a barreira nao empurra quem esta na rampa, decolar quando o corpo chega ao topo, ou `ramp_follow_max >= corpo` com folga) e do implementador; os testes so medem o comportamento.
- **Espaco para pousar** (dados): em todo padrao usavel pelo elo, uma linha `j > k` com bloqueio nas faixas de uma rampa da linha `k` chega `>= reacao do elo` depois do pouso: `(j - k) x menor intervalo do elo - (ramp_length / road_speed + max(air_s parada, air_s andando)) >= reacao` (D-097: tempo no ar da fisica). Guarda.
- **Decolagem continua**: velocidade vertical do 1o quadro no ar / do ultimo na rampa entre 0,75 e 1,25, parada (rampa a `ramp_height / ramp_length x estrada`) e andando.
- **Gravidade constante**: do 2o quadro no ar ao penultimo, a segunda diferenca de `y` fica a +-5% da mediana (para baixo); o passo do pouso segue o arco (+-50%). (Hoje verde: guarda.)
- **Sombra**: com 4 quadros desenhados por passo de fisica (`physics_ticks_per_second = 15`, `--fixed-fps 60`), em todo quadro desenhado com a `SombraSalto` visivel, a origem interpolada dela fica a `<= 0,25 m` (no chao) da origem interpolada da heroina, desde o primeiro.
- **Pose sem estalo**: altura do osso `Head` menos a altura da heroina muda `<= 0,08 m` por quadro de 60 Hz, de 10 quadros antes da decolagem ate 1 s depois do pouso.
- **Clipe no ar**: no ar, depois de `UnitModel.JUMP_START_SECONDS + 0,15 s`, o `AnimationPlayer` esta tocando um clipe (nao vazio) em todo quadro.
- **Manifesto x modelo importado**: todo nome em `animations` de `heroina.manifest.json` existe no `AnimationPlayer` do modelo importado (renomear o clipe no Blender/manifesto, ou o codigo usar o nome importado e o manifesto dizer o mesmo).
- **Sem deslocamento de raiz** (guarda): durante o salto o quadril do modelo fica a `<= 0,25 m` (no chao) do no da heroina.

### D-097: gravidade fixa e corrida no lugar (decisao do gerente)

D-097 (Aceita): (1) a barreira atras da rampa nunca empurra nem trava quem sobe; decola no topo, passa com folga, padroes com espaco para pousar; (2) velocidade vertical da decolagem = a da subida e **gravidade constante**: o tempo no ar sai da velocidade de entrada; (3) sombra, clipe no ar, sem estalo; (4) corrida no lugar com a estrada correndo.

Dados: novo global **`jump_gravity`** (m/s^2, 2..20). `jump_seconds` deixa de ser usado pelos testes (pode sair dos dados). Apoio (`tests/_support/terreno_reflexo.gd`): `takeoff_vy(estrada, heroina = 0) = ramp_height / ramp_length x (estrada + heroina)`, `air_s(estrada, heroina = 0) = (v0 + sqrt(v0^2 + 2 g ramp_height)) / g`, `air_peak(...) = ramp_height + v0^2 / 2g`. `jump_gravity` NAO entra em `GLOBAL_FIELDS` (para os outros testes mostrarem a causa real enquanto o dado nao existe); sem ele, cada teste que usa a fisica falha com "nao tem a propriedade jump_gravity" e espera 3 s.

Regras novas (`test_terreno_reflexo_salto_fisico.gd`):
- `test_gravidade_fixa_igual_parada_e_andando`: parada e andando (ouro, estrada 3 m/s), a gravidade medida (mediana da segunda diferenca de `y` no ar) = `jump_gravity` +-5% nos dois e igual entre os dois; tempo no ar = `air_s(3, heroina)` +-2 quadros; pico = `air_peak` +-0,05; andando fica mais tempo no ar.
- `test_dados_pico_parado_alcanca_jump_apex_em_todo_elo`: `air_peak(road_speed do elo) >= jump_apex` e `>= barrier_height + 0,2` em todo elo. **O implementador ajusta os dados** (`jump_apex`, rampa, `jump_gravity`) para isso e para as regras de "salto alcanca o bloqueio" (parada, velocidade inicial: com a rampa atual de 0,5 de inclinacao, `g` em torno de 2,5..3 m/s^2 no ferro; ou rampa mais ingreme).
- Corrida no lugar: com a estrada correndo, no chao e sem comando, o clipe e `run` em todo quadro e `idle` nunca toca (`test_estrada_correndo_parada_corre_no_lugar`); a velocidade de reproducao (`AnimationPlayer.get_playing_speed()`) e proporcional a estrada entre 2,5 e 5 m/s (razao 2 +-10%) e `<= 3 x` com a estrada a 12 m/s (`test_corrida_no_lugar_acompanha_a_velocidade_da_estrada`); na rampa continua `run` ate decolar (`test_na_rampa_continua_correndo`); guarda: estrada parada (`road_speed` 0) ou terreno `"off"`, parada = `idle`.

### Testes travados alterados pela D-097 (gravidade fixa)

| Teste | Mudanca | Por que |
| --- | --- | --- |
| `_support/terreno_reflexo.gd` | `GLOBAL_FIELDS` sem `jump_seconds`; `takeoff_vy`, `air_s`, `air_peak` | o tempo no ar sai da fisica |
| `test_terreno_reflexo.gd` `test_salto_passa_por_cima_de_um_bloqueio` | `road_speed x air_s(road_speed)` em vez de `x jump_seconds` | idem |
| `test_terreno_reflexo.gd` `test_dados_rampa_grande_e_ingreme_e_salto` | `jump_gravity` 2..20 no lugar de `jump_seconds` 0,4..1,5 | dado novo |
| `test_terreno_reflexo_padroes.gd` `test_d088_salto_alcanca_o_bloqueio_depois_da_rampa` | `air_s(road_speed)` | idem |
| `test_terreno_reflexo_piso.gd` `test_rampa_salta_no_topo_e_cai_adiante` | no ar `air_s(estrada)` +-2 quadros (log tambem) em vez de `jump_seconds`; pico `>= jump_apex` continua e `= air_peak` +-0,05 | parada, a decolagem continua da 1,5 m/s: com `jump_seconds` e `jump_apex` fixos o arco era um chute de 2,45 x |
| demais de `test_terreno_reflexo_piso.gd` (controle no ar, buraco/barreira por baixo, pousar no buraco, perigos no meio do salto) | esperas e alvos com `air_s(road_speed(m))` | so o tempo |
| `test_terreno_reflexo_fluxo.gd` `test_salto_com_a_estrada_desacelerada_ainda_alcanca` -> `..._segue_a_fisica` | no ar `air_s(velocidade na decolagem)`, sem esticar | gravidade fixa contradiz "o tempo no ar cresce com a estrada lenta" |
| `test_terreno_reflexo_d091.gd` `_vy_max` e esperas | arco `sqrt(v0^2 + 2 g h)`; esperas com `air_s` | idem |
| `kit/test_e_dash_reflexo.gd` `test_no_ar_o_dash_sai_e_mantem_o_arco` | salto de uma rampa de verdade (estrada 3 m/s) em vez de `Player.jump(jump_seconds, ...)`; pouso em `air_s(3)` +-2; degrau `< 1,5 dt sqrt(v0^2 + 2 g h) + 0,01` | a API do salto pode mudar; contrato `CONTRATO_e_dash_reflexo.md` atualizado |

Os testes da D-091 eram fracos, nao errados (o `dy` maximo e "1o quadro no ar `>= 0,5 x` o ultimo na rampa" deixavam passar o chute de 2,45 x): so trocaram `jump_seconds` pela fisica.

### Duvidas para o gerente/usuario

- **Estrada lenta depois de um acerto**: com gravidade fixa, a estrada a `hit_slow_factor` (0,6) lanca mais devagar e o salto e mais curto; passar um buraco (2 m) parada no ferro lento exigiria `g` ~0,9 m/s^2 (flutuante demais). Hoje nenhum teste exige passar o bloqueio com a estrada lenta. Saidas possiveis: nao mandar padrao de rampa durante a lentidao, ou aceitar que parada depois de um acerto o salto nao alcanca (andando alcanca).

### D-100: teto de altura do salto (decisao do gerente)

D-100 (Aceita, refina a D-097): com a rampa a 45 graus e a heroina andando a 5 m/s o salto chegava a ~9 m. Subindo a rampa andando contra a estrada, a velocidade ao longo da rampa e limitada para que a velocidade vertical de decolagem nao passe de um teto em dados; pico entre a altura da rampa + folga sobre a barreira e no maximo ~3,5 m. Fisica continua (vy na decolagem = vy da subida) e gravidade fixa.

Dados novos (globais, `terreno_reflexo.tres`; fora de `GLOBAL_FIELDS`, so o teste de dados cobra a falta):
- `jump_vy_max` (m/s, > 0): teto da velocidade vertical (na rampa e na decolagem).
- `jump_apex_max` (m, `jump_apex <= jump_apex_max <= 3,5`): teto do pico; `ramp_height + jump_vy_max^2 / (2 jump_gravity) <= jump_apex_max`.

Apoio: `takeoff_vy(estrada, heroina) = min(ramp_height / ramp_length x (estrada + heroina), jump_vy_max)` (sem o dado, sem teto); `air_s` e `air_peak` usam esse `takeoff_vy`. `g_opt(campo)` le um dado sem falhar o teste.

Testes (`test_terreno_reflexo_salto_fisico.gd`):
- `test_d100_dados_do_teto_do_salto`: os dois dados existem e cumprem as relacoes acima.
- `test_d100_todo_elo_parado_alcanca_e_andando_nao_passa_do_teto`: todo elo, parada na velocidade inicial: decolagem nao cortada pelo teto, pico `>= jump_apex` e passa a barreira com folga (pico parado inalterado); andando contra a estrada na velocidade maxima do elo: vy `<= jump_vy_max`, pico `<= jump_apex_max` e ainda passa a barreira.
- `test_d100_andando_contra_a_estrada_a_toda_velocidade_respeita_o_teto`: no jogo (ouro, estrada em `road_speed_max`, heroina andando a toda): vy na rampa e no 1o quadro no ar `<= jump_vy_max` (+5%), razao 0,75..1,25 (a subida na rampa tambem e limitada, senao a decolagem e descontinua), pico `<= jump_apex_max` e igual a `air_peak` +-0,05.
- `test_d100_decolagem_parada_nao_e_cortada`: parada a 3 m/s a subida (inclinacao x estrada) fica `<= jump_vy_max` (decolagem parada igual a D-097).

Correcao de teste (rampa com barreira atras, folga 0): com `gap = 0` o corpo (raio 0,4) cobre a pegada da barreira nos ultimos quadros ainda na rampa, ja acima dela (a ~0,3 m do topo). A checagem "sobre a barreira" ignora quadros no chao com `y >= barrier_height` (esta acima, nao por baixo); a intencao fica: nunca empurrada/presa, decola no topo, passa a barreira com folga no ar, pousa alem, sem acerto.

## D-112: estrada mais larga em todos os elos

Decisao **D-112** (refina D-088/D-090), so com a estrada ligada: a estrada tem **sempre 5 faixas de 4,5 m (22,5 m)** em todos os elos (antes 3 a 5 faixas de 4 m, 12 a 20 m). A dificuldade por elo vem de quantas faixas sao bloqueadas ao mesmo tempo, da velocidade e da mistura, nao da largura. A camera da estrada mostra as duas bordas (trilhos) sempre, com a heroina no terco de baixo. Saida garantida (D-055/D-064) igual. Kiting e Reflexo sem estrada nao mudam. Testes: `tests/reflexo/test_d112_estrada_larga.gd` (`.\scripts\test.ps1 -Filter test_d112`); os numeros 5 / 4,5 / 22,5 / 11,25 sao constantes do teste (o que os dados precisam ter).

### Dados
- `terreno_reflexo.tres`: `lane_width = 4,5`; `lane_count = 5` em todo elo; o `road_material` dos dados com `lane_count = 5` e `lane_width = 4,5`. (As faixas antigas dos testes D-088, `lane_count` 3..5 e `lane_width` 3,5..4,5, continuam validas.)
- **Novo por elo (proposta do testador, a confirmar):** `max_blocked_lanes` (`TerrenoReflexoParams`, int 1..4): teto de faixas bloqueadas ao mesmo tempo do elo; nunca menor num elo mais alto (D-010); Ferro < Desafiante. Proposta = o teto de hoje (`lane_count - 1`): Ferro/Bronze/Prata 2, Ouro/Platina/Esmeralda 3, Diamante/Mestre/Grao-Mestre/Desafiante 4. Assim a estrada larga so ganha espaco; a dificuldade por elo continua a mesma.
- Valor efetivo no degrau `L` (log `wave.max_blocked`): `min(steps[L].max_blocked, max_blocked_lanes(e), 4)`. Em todo elo e degrau fica entre 1 e 4 (sempre uma das 5 livre, fora de trecho de habilidade).

### Em jogo
- API: `get_lane_count() = 5`, `get_lane_width() = 4,5`, `get_lane_center(i) = -11,25 + (i + 0,5) x 4,5`, `TerrenoDinamico.half_road() = 11,25`, em todo elo; o no `Guardas` (trilhos) tem a borda de fora a `|x|` entre 11,25 e 12,25 (local da estrada); o material da `Estrada` recebe `lane_count = 5` e `lane_width = 4,5`; `is_walkable` em `c = 11,25 - corpo - 0,1` e nao em `|c| = 11,35`.
- Trilhos: andando contra um trilho (Ferro e Desafiante, estrada parada) ela para com `|c|` em `[11,25 - corpo - 0,05, 11,25 - corpo + 0,01]`, dos dois lados.
- **Camera** (Ferro e Desafiante, estrada parada, `"manual"`): com a heroina em cada ponto de `s` em {`18 - corpo - 0,3` (perto da camera), `0`, `-(spawn_distance - corpo - 0,3)` (limite da frente)} x `c` em {`-(11,25 - corpo)`, `0`, `+(11,25 - corpo)`}, 90 quadros depois de chegar, e projetando com a propria camera (fov, `keep_aspect`, `get_camera_transform()` com os offsets) numa tela de **1920x1080** e de **1280x720**:
  - a heroina (pes) na tela (margem 2%) com `y >= 2/3` da altura (terco de baixo);
  - as duas bordas de fora dos trilhos (`|c| = 11,25 + 0,45`, no chao e a 0,45 m), na linha dela e na linha de surgimento (`s = -spawn_distance`), dentro da tela.
  - A projecao do teste e conferida com `unproject_position` da engine na tela atual (1,5 px). Como a camera faz isso (altura, recuo, inclinacao, fov, quanto segue de lado) e livre; o teste de D-091 (horizonte no terco de cima, heroina na metade de baixo, elementos crescem, pico do salto na tela) continua.
- **Linhas** (levas no degrau mais alto, `wave_start = steps.size()`, `spawn: "manual"`, 2 levas, Ferro e Desafiante): 5 faixas; `max_blocked` do log = valor efetivo acima; toda mascara dentro das 5 faixas; toda linha fora de trecho de habilidade bloqueia `<=` o valor efetivo e `< 5` faixas.
- **Padroes de 5 faixas** (dados): mascaras contiguas dentro das 5 faixas, pedacos sem dividir faixa (a rampa divide com o bloqueio dela), toda linha com bloqueio tem saida, cada trecho de habilidade (`pulo`, `gancho`, `investida`) existe com 5 faixas e fecha exatamente uma linha; todo elo tem introducao de cada tipo dele com 5 faixas e, em cada degrau, um padrao normal com `<=` o valor efetivo de faixas bloqueadas. Reacao (D-055) com faixas de 4,5 m: (a) ver chegar no teto ate a saida e (b) trocar de faixa entre linhas no menor intervalo do elo (turnos e levas), para os padroes que o elo recebe (bloqueio `<= max_blocked_lanes`).
- **Robo de escape** (D-110, `hazard_start` no degrau mais alto, levas 3 e 4, Ferro e Desafiante): joga na estrada de 22,5 m, nenhum quadro sem ponto livre, no maximo 2 projeteis por leva. Os robos travados (D-055 `test_perigos_escapaveis`, `test_terreno_reflexo_piso`, D-110) continuam valendo com a estrada nova.
- **Guardas**: Reflexo `"off"`: camera ortogonal `size 24`, sem `CameraEstrada`, arena inteira andavel (ela anda ate `x = 15`). Kiting: camera ortogonal, sem `CameraEstrada` nem `TerrenoDinamico`.

### Testes travados alterados pela D-112
| Arquivo | Mudanca | Por que |
| --- | --- | --- |
| `tests/_support/levas_d109.gd` (`eff_max_blocked`, usado por `test_leva_segue_a_curva_do_degrau` em `test_d109_levas.gd`) | o teto do elo passa a ser `min(lane_count - 1, max_blocked_lanes)` quando o dado existe (sem ele, igual a antes) | com 5 faixas em todo elo, `lane_count - 1` daria 4 ate no Ferro: o teto por elo vem do dado novo (D-112: dificuldade por faixas bloqueadas) |

Nenhum outro teste travado fixa 3/4 faixas ou faixas de 4 m num elo: todos leem `lane_count`/`lane_width` dos dados ou a API (`get_lane_count() x get_lane_width()`); as faixas de dados da D-088 (3..5, 3,5..4,5) aceitam 5 e 4,5. Comentarios "a menor: 3 x 3,5" em `test_terreno_reflexo.gd`/`_piso.gd` so explicam `NARROW_C = 4` (continua dentro da estrada).

### Estado (vermelho antes da implementacao, main `3153a86`)
- `dados_cinco_faixas_de_4_5_m_em_todo_elo`: `lane_width` 4,0; 3/3/3/4/4/4/5/5/5/5 faixas (12-20 m); material 3 x 4.
- `dados_teto_de_faixas_bloqueadas_por_elo`: falta `max_blocked_lanes`.
- `api_das_faixas_e_trilhos_em_todo_elo`: `get_lane_count` 3-5, largura 4, centros e meia estrada errados, trilhos em `|x|` 6,4-10,4.
- `heroina_anda_ate_o_trilho_dos_dois_lados`: para em `|c|` 5,6 (Ferro) / 9,6 (Desafiante), nao 10,85.
- `camera_..._ferro` / `_desafiante`: heroina em `y` = 0,658 da altura (711 de 1080; precisa 720) em todo ponto; com ela a `|c|` 9,6 o trilho do outro lado sai da tela (x = -72 ou 1992 em 1920).
- `linhas_..._ferro`: estrada de 3 faixas. `robo_de_escape_na_estrada_larga`: meia estrada 6 (Ferro).
- Verdes hoje (guardas): `dados_toda_leva_deixa_uma_faixa_livre`, `linhas_..._desafiante` (ja tem 5 faixas), `padroes_de_5_faixas_validos_e_cobrem_todo_elo`, `padroes_de_5_faixas_cabem_na_reacao_com_faixas_de_4_5_m`, `guarda_reflexo_sem_estrada_nao_muda`, `guarda_kiting_nao_muda`.

### Duvidas para o gerente/usuario (D-112)
- `max_blocked_lanes` por elo e leitura do testador para "a dificuldade por elo vem de quantas faixas sao bloqueadas"; sem ele, todo elo bloquearia ate 4 faixas no degrau mais alto. Os valores propostos mantem a dificuldade de hoje; o gerente pode subir (ex.: Ferro 3).
- "Terco de baixo" lido como os pes dela em `y >= 2/3` da tela; "as duas bordas sempre" como a borda de fora dos trilhos na linha dela e no horizonte (o trecho da estrada atras dela, entre ela e a camera, pode sair pela lateral).
- Resolucoes so 16:9 (as pedidas); telas mais estreitas (4:3) nao sao testadas.
