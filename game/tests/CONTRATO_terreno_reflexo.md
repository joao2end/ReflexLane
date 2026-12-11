# Contrato: estrada do Reflexo (D-085, substitui rampas/plato e a mudanca por turno da D-079)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-085** (o piso corre como uma estrada num sentido fixo, velocidade por elo; buracos, molhado, pegajoso, barreiras e rampas nascem no horizonte e vem com a estrada; ver chegar e o aviso; a heroina nao e arrastada; rampa = salto, no ar imune a chao/buracos/pisos/rasteiros, controle reduzido; valores em dados), **D-079** (o que continua: buraco = um acerto e volta ao piso; molhado e pegajoso; nunca fechar todas as rotas; dados por elo), **D-055** (reacao tipica por elo), D-068 (turnos de 30 s), D-064 (perigos escapaveis), D-010 (elo alto nunca mais facil), D-069 (W), D-067 (cartas), D-025 (acerto), D-021 (log), D-002 (pool, sem alocacao por frame, perf). Pedido do usuario via gerente: rampa visivelmente maior e mais ingreme (topo >= 1,2 m, >= 25 graus, comprimento 2..4 m, largura >= 3 m, pico do salto >= altura da rampa).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_terreno_reflexo.gd` | Dados por elo e globais (velocidade, agenda, tipos, regra de ver chegar, salto passa um bloqueio, rampa grande/ingreme, materiais); `ReflexoSkill.GROUNDED`; chave `terrain` (padrao `"off"`; menu e "Jogar de novo" = `"auto"`); `"off"` nao muda nada; estrada (deslocamento = velocidade x dt, chave `road_speed`, sentido fixo vindo do fundo da tela, visual pelo shader); elementos (andam com a estrada, somem na borda de perto, nascem no horizonte na agenda do elo, saco embaralhado, determinismo com `seed`, corredor livre em todo quadro, sem sobreposicao); pool; sem alocacao por frame; visual de cada tipo (rampa com o topo na altura dos dados, barreira solida); a rampa sobe para tras. |
| `tests/reflexo/test_terreno_reflexo_piso.gd` | Heroina parada nao e arrastada; buraco (em cima = 1 acerto, chegando pela estrada, robo com a reacao do elo escapa vendo chegar, entrar andando = 1 por entrada, Flash); molhado (desliza ao parar, demora a virar); pegajoso (fator x W x cartas x lentidao); barreira (empurra, prensada na borda = 1 acerto, bloqueia quem anda contra); rampa e salto (sobe a rampa, salta no topo, arco ate `jump_apex`, `jump_seconds` no ar, nao sai do lugar sem comando, controle `air_control`, passa por cima de buraco e barreira, pousar no buraco = acerto, rasteiro no ar = desvio com `airborne: true`, voador no ar = acerto). |
| `tests/perf/perf_terreno_reflexo.tscn` (+ `.gd`) | Cenario de perf (nao e teste GUT): desafiante com `terrain: "auto"`, turnos curtos, perigos automaticos, a heroina andando. Precisa continuar PERF OK. |

Rodar: `.\scripts\test.ps1 -Filter test_terreno_reflexo` (pega os dois arquivos). Os testes antigos do Reflexo continuam iguais porque o padrao do `scenario_setup` e `terrain: "off"`.

## Dados: `res://data/terreno_reflexo.tres`

Recurso `TerrenoReflexoTable` (`res://src/core/terreno_reflexo_table.gd`) com `entries` = um `TerrenoReflexoParams` por elo de `Rules.ELOS`. Os campos da D-079 que nao valem mais (`changes_per_turn`, `warn_seconds`, `warn_material`, `safe_radius`, `escape_path_min`, `ramp_size`, `ramp_rise_seconds`) podem sair.

### Por elo (`entries`)

| Campo | Regras testadas |
| --- | --- |
| `elo` | todo elo tem entrada |
| `road_speed` (m/s) | 2..12; nao desce com o elo; desafiante > ferro |
| `spawn_interval` (s entre elementos no turno 1) | 0,4..6; nao sobe com o elo; desafiante < ferro |
| `types` (PackedStringArray) | so ids de `TYPES`, sem repeticao; **todo elo tem `"rampa"`**; contem os tipos do elo anterior; desafiante tem os 5 |

### Globais

| Campo | Regras testadas |
| --- | --- |
| `spawn_distance` | centro do elemento nasce em `s = -spawn_distance` (ver eixos); `>= 18 + maior meia-profundidade`; `<= 40` |
| `despawn_distance` | o elemento some quando a borda de tras (`s` minimo) passa disso; `>= 18 + meia-profundidade + corpo`; `<= 40` |
| `first_spawn_seconds` | primeiro elemento do `"auto"` (desde o log `reflexo/started`); 0..5 |
| `turn_interval_factor`, `min_spawn_interval` | intervalo no turno `r` = `max(spawn_interval * factor^(r-1), min_spawn_interval)`; factor 0,8..1; minimo 0,3..`spawn_interval` do desafiante |
| `escape_gap_min` | corredor livre minimo (m) para o centro da heroina; `3 * corpo`..6 |
| `hole_size`, `wet_size`, `sticky_size` | lado (quadrado): 2..6, 2..8, 2..8 |
| `barrier_width` (atravessada), `barrier_depth` (ao longo), `barrier_height` | 2..8; 0,4..2; `>= 0,8` e `< jump_apex` |
| `ramp_width` (atravessada), `ramp_length` (ao longo), `ramp_height` (topo) | largura 3..8; comprimento 2..4; altura 1,2..3; `altura / comprimento >= 0,47` (>= 25 graus) |
| `jump_seconds`, `jump_apex`, `air_control` | 0,4..1,5 s; `ramp_height <= jump_apex <= 4`; 0,2..0,8 |
| `wet_inertia`, `sticky_factor` | como na D-079 (`tau = -1/ln` entre 0,25 e 1 s; fator 0,3..0,85) |
| `road_tile_length` | periodo do padrao do piso (m), 1..10 |
| `road_material` | `ShaderMaterial` com o uniform `road_offset` |
| `wet_material`, `sticky_material`, `hole_material`, `hole_rim_material` | como na D-079 (azul brilhante; verde/roxo fosco; escuro; borda emissiva longe do vermelho) |
| `barrier_material` | `BaseMaterial3D` opaco, emissivo (energia >= 1), brilho a >= 30 graus de matiz do vermelho |
| `ramp_material` | `BaseMaterial3D` |

Albedos de molhado, pegajoso, buraco, barreira e rampa a >= 0,2 de distancia RGB entre si.

Regras de seguranca (todo elo):
- **Ver chegar (D-055)**: `lead = (spawn_distance - maior meia-profundidade - 18) / road_speed`; `velocidade_heroina * (lead - reacao) * 0,85 >= maior meia-largura de bloqueio + corpo` (heroina na borda de longe da arena sai de lado a tempo).
- **Salto util**: `road_speed * jump_seconds >= max(hole_size, barrier_depth) + 2 * corpo + 0,5`.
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
- `is_walkable(x, z)`: dentro da arena (`|x|, |z| < 18`) e fora de buraco e de barreira.

### Movimento e agenda

- Todo elemento anda exatamente `road_speed * delta * sentido` por quadro (nada atravessado). Some (log `terrain_end`, sai da lista, no volta ao pool) quando a borda de tras passa `despawn_distance`.
- `"auto"`: primeiro elemento `first_spawn_seconds` depois do inicio; depois um a cada intervalo do turno (acima), +-1 quadro dentro do mesmo turno. Cada um nasce com o centro em `s = -spawn_distance` (+-0,05) e `c` tal que fica dentro da largura da estrada (`|c| <= 18` nas bordas). Tipos de um **saco embaralhado** dos `types` do elo. RNG pela `seed` (mesma seed + heroina parada = mesmos tipos, retangulos e quadros).
- **Nunca fechar todos os caminhos**: em todo quadro, as faixas atravessadas dos bloqueios vivos (`buraco`, `barreira`), crescidas de `BODY_RADIUS` dos dois lados, deixam dentro de `[-18 + corpo, 18 - corpo]` um intervalo livre `>= escape_gap_min`. Elementos vivos nunca se sobrepoem. (Rampa, molhado e pegajoso nao bloqueiam.)

### A heroina na estrada

- **Nao e arrastada**: parada, a posicao no chao dela nao muda (< 1 mm) com molhado/pegajoso/rampa passando por baixo. So o comando do jogador (e o empurrao da barreira) a move.
- **Buraco**: centro dentro do `rect` de um buraco, no chao = **um** acerto: `hit` +1, `take_hit(dano, "reflexo_buraco", "terrain")`, log `reflexo/hit` com `id`, `type = "buraco"`, `kind = "terrain"`, `rect: [x, z, w, d]` (do buraco no quadro) e `respawn: [x, z]`. No mesmo quadro ela vai para o ponto andavel mais proximo a `>= BODY_RADIUS` do `rect` que **nao** esteja no caminho do buraco (frente dele: `s > frente` com `c` na faixa do buraco +- corpo): lados ou atras; a no maximo (distancia ate essa borda + corpo + 0,3); e **para** (comando cancelado). Um acerto por entrada.
- **Molhado / pegajoso**: mesmo modelo da D-079 (inercia `wet_inertia`; `current_move_speed() x sticky_factor`), so no chao.
- **Barreira** (decisao do testador): solida. O corpo nunca entra nela (`rect_dist >= corpo`), nem andando contra. Se a barreira chega nela, empurra no sentido da estrada: `s` dela = frente da barreira + corpo (+-0,05), `c` igual; empurrar nao e acerto. Se o empurrao a levaria alem da borda (`s > 18 - corpo`), ela e **prensada**: um acerto (`reflexo/hit` `type = "barreira"`, `kind = "terrain"`, `id`, `rect`, `respawn`) e vai para o ponto andavel mais proximo ao lado da barreira (fora dela); um acerto so.
- **Rampa e salto**: com o centro dentro do `rect` da rampa (no chao) ela fica na superficie (`y = get_ground_height` +-0,05). Quando o centro sai do `rect` estando na rampa (passou pelo topo; qualquer borda menos a da frente), ela **salta**: `Player.is_airborne() == true`, log `reflexo/jump` (`id` da rampa, `pos: [x, z]`, `seconds`). Fica no ar `jump_seconds` (+-2 quadros), `y > 0` em todo quadro no ar, arco com pico `>= jump_apex`; pousa com `y = 0`, `is_airborne() == false`, log `reflexo/land` (`pos`, `floor` = piso no pouso). No ar anda `current_move_speed() x air_control` na direcao do comando (+-5%); sem comando, nao sai do lugar.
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
| `reflexo/terrain_spawn` | `id`, `type`, `rect: [x, z, w, d]`, `round` |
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
