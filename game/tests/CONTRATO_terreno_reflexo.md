# Contrato: terreno dinamico do Reflexo (D-079)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-079** (no Reflexo o terreno muda a cada turno de 30 s com aviso: rampas, buracos, piso molhado, piso pegajoso; buraco = um acerto e volta ao piso mais proximo; nunca bloqueia todas as rotas de fuga de um perigo ativo; valores em dados por elo), **D-068** (turnos de 30 s), **D-055** (reacao tipica por elo), D-064 (perigos escapaveis andando), D-010 (dados por elo, elo alto nunca mais facil), D-061/D-062 (arena modular), D-069 (W), D-067 (cartas de velocidade), D-025 (acerto), D-021 (log estruturado), D-002 (pool, sem alocacao por frame, perf).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_terreno_reflexo.gd` | Dados por elo e globais (monotonia, aviso >= reacao, materiais legiveis); chave `terrain` (padrao `"off"`; menu e "Jogar de novo" ligam `"auto"`); `"off"` nao muda nada; mudancas so na virada do turno, com aviso, na quantidade e nos tipos do elo (saco embaralhado); log estruturado; determinismo com `seed`; posicionamento (dentro da arena, sem sobrepor, longe do jogador, rotas de fuga livres); pool de nos; sem alocacao por frame; visual de aviso e de cada tipo com o material dos dados; cenario de perf. |
| `tests/reflexo/test_terreno_reflexo_piso.gd` | Comportamento no piso: rampa (altura do chao, subir/descer, subir com o jogador em cima, voltar ao fim do turno); buraco (aviso antes, parado = 1 acerto `terrain` e volta ao piso mais proximo, robo com a reacao do elo escapa, entrar andando/Flash = 1 acerto por entrada, fecha no fim do turno); molhado (desliza ao parar e ao virar, modelo de inercia dos dados); pegajoso (fator de velocidade multiplicando W, cartas e lentidao). |
| `tests/perf/perf_terreno_reflexo.tscn` (+ `.gd`) | Cenario de perf (nao e teste GUT): Reflexo em desafiante com `terrain: "auto"`, turnos curtos, perigos automaticos e a heroina andando pela arena por cima dos pisos. |

Rodar: `.\scripts\test.ps1 -Filter test_terreno_reflexo` (pega os dois arquivos). Os testes antigos do Reflexo continuam verdes sem mudanca porque o padrao do `scenario_setup` e `terrain: "off"`.

## Dados: `res://data/terreno_reflexo.tres`

Recurso (script `res://src/core/terreno_reflexo_table.gd`, classe sugerida `TerrenoReflexoTable`) com `entries: Array` = um recurso por elo de `Rules.ELOS` (script `res://src/core/terreno_reflexo_params.gd`, classe sugerida `TerrenoReflexoParams`).

### Por elo (`entries`)

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `elo` | id do elo | todo elo de `Rules.ELOS` tem uma entrada |
| `changes_per_turn` (int) | mudancas de terreno por turno | 1..4; nao desce com o elo; desafiante > ferro |
| `warn_seconds` | segundos de aviso antes de a mudanca valer | > 0; nao sobe com o elo; desafiante < ferro; **regra do buraco** (abaixo) |
| `types` (PackedStringArray) | tipos que podem sair | nao vazio, sem repeticao, so ids de `TYPES`; o conjunto de um elo contem o do elo anterior; desafiante tem os 4 |

**Regra do buraco** (D-055, aviso >= reacao): para todo elo, quem esta no centro de um buraco no aviso sai andando antes de ele abrir:
`player_move_speed(elo) * (warn_seconds - reacao(elo)) * 0,85 >= hole_size / 2 + Player.BODY_RADIUS`.

### Globais (na tabela)

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `safe_radius` | nenhuma mudanca automatica nasce a menos disso do jogador (centro a borda do `outer`) no aviso | 2,5..8 |
| `escape_path_min` | comprimento de cada rota de fuga (m) | >= a distancia de escape de todo perigo registrado (`Perigos.need`, todo elo); <= 12 |
| `hole_size` | lado do buraco quadrado (m) | 2..6 |
| `wet_size`, `sticky_size` | lado do piso molhado / pegajoso (m) | 2..8 |
| `ramp_size` | lado do plato da rampa (m) | 2..8 |
| `ramp_length` | largura da rampa em volta do plato (m) | 1..4; `ramp_size + 2 * ramp_length <= 10` |
| `ramp_height` | altura do plato (m) | 0,3..1,5; `ramp_height / ramp_length <= 0,5` |
| `ramp_rise_seconds` | tempo para subir (e para descer) | `>= ramp_height / (0,12 * 60)` e <= 2 |
| `wet_inertia` | fracao da diferenca de velocidade que **sobra depois de 1 s** no molhado | `tau = -1 / ln(wet_inertia)` entre 0,25 e 1,0 s |
| `sticky_factor` | multiplicador da velocidade no pegajoso | 0,3..0,85 |
| `warn_material` | material do aviso (todos os tipos) | `BaseMaterial3D` translucido (transparencia ligada, alfa < 1) |
| `wet_material` | piso molhado | azul (matiz 180..250 graus, saturacao >= 0,3), brilhante (`roughness <= 0,2`) |
| `sticky_material` | piso pegajoso | gosma verde (matiz 75..165) ou roxa (260..320), saturacao >= 0,3, fosca (`roughness >= 0,5`) |
| `hole_material` | fundo do buraco | escuro (luminancia <= 0,08) |
| `hole_rim_material` | borda do buraco | emissiva (`emission_enabled`, energia >= 1), cor da emissao a >= 90 graus de matiz do vermelho |
| `ramp_material` | placas elevadas da rampa | `BaseMaterial3D` |

Os albedos de molhado, pegajoso, buraco e rampa ficam a >= 0,2 de distancia RGB entre si.

## Tipos: `res://src/modes/reflexo/reflexo_terrain.gd`

Script (classe sugerida `ReflexoTerrain`) com `const TYPES = ["rampa", "buraco", "molhado", "pegajoso"]`. E o no que cuida do terreno dinamico, filho **`TerrenoDinamico`** (Node3D) do modo. As funcoes chamadas por frame dele (nome comecando com `_process`, `_physics_process`, `tick`, `_tick`, `update`, `_update`, `advance`, `_advance`) nao alocam (mesma regra de `test_projeteis_sem_alocacao.gd`: sem `.new(`, `.duplicate(`, `.instantiate(`, `load(`, construtor de Array/Packed*Array, `.append(`, `.push_back(`, `.push_front(`, `.insert(`, `.resize(`, `= []`, `= {}`).

Geometria (XZ, y ignorado): cada mudanca e um quadrado alinhado aos eixos.
- `rect`: a area do tipo (lado `hole_size`, `wet_size`, `sticky_size`; na rampa, o plato de lado `ramp_size`).
- `outer`: a pegada inteira (`rect` nos outros tipos; na rampa, `rect` crescido de `ramp_length` dos 4 lados).
- "Estar em cima" = o **centro** do jogador dentro do `rect` (na rampa, do `outer`).

## Modo (`reflexo_mode.gd`)

- `scenario_setup` ganha a chave **`terrain`**: `"auto"` (muda sozinho a cada turno), `"manual"` (so `add_terrain`) ou `"off"` (nada muda). **Padrao `"off"`** — os testes e cenarios antigos continuam iguais.
- O jogo de verdade liga: `menu.start()` com o modo Reflexo e a tela de resultado (`play_again()`) de uma partida do Reflexo constroem o modo com `terrain: "auto"` (ex.: passando `{"terrain": "auto"}` como `extra` de `Flow.build_mode`). `Flow.build_mode("reflexo", elo)` sem `extra` continua `"off"`.
- `get_terrain_setting() -> String`.
- `add_terrain(type: String, center: Vector3, size: float = -1.0) -> int`: cria agora uma mudanca do tipo (aviso neste frame), quadrada, centrada em `center` (y ignorado), de lado `size` (`<= 0` = lado dos dados). Devolve o id (>= 0). Devolve `-1` com `terrain: "off"`, tipo desconhecido ou partida encerrada. Ignora `safe_radius` (os testes poem buracos em cima do jogador).
- `get_terrain_patches() -> Array`: um Dictionary por mudanca viva: `id`, `type`, `state` (`"warning"`, `"active"`, `"ending"` — so a rampa descendo), `rect: Rect2`, `outer: Rect2` (Rect2 no plano XZ: `position = (x min, z min)`), `height: float` (altura atual do plato da rampa; 0 nos outros), `node: Node3D` (o no visual, dentro de `TerrenoDinamico`). Terminada, sai da lista.
- `get_floor_type(x: float, z: float) -> String`: `"normal"`, `"rampa"`, `"buraco"`, `"molhado"` ou `"pegajoso"` (so mudancas ativas — e a rampa descendo; durante o aviso o piso ainda e `"normal"`).
- `get_ground_height(x: float, z: float) -> float`: 0 no piso; na rampa, a altura do plato dentro do `rect` e interpolada linearmente na faixa (0 na borda do `outer`, altura na borda do `rect`; a distancia de Chebyshev ate o `rect` decide).
- `is_walkable(x: float, z: float) -> bool`: dentro da arena (`|x|, |z| < 18`) e fora de buraco aberto.

### Tempo (D-068)

- Mudanca vale `warn_seconds` (do elo) depois do aviso (`ceil(warn_seconds * 60)` quadros, +-2). A rampa sobe de 0 a `ramp_height` em `ramp_rise_seconds` a partir dai.
- `"auto"`: o turno 1 e o terreno original. Em cada virada de turno (o quadro do log `reflexo/round` do turno `r >= 2`, +-1) as mudancas do turno anterior terminam e nascem **exatamente** `changes_per_turn` mudancas novas (aviso no mesmo quadro). Tipos sorteados de um **saco embaralhado** dos `types` do elo (cada tipo uma vez por saco; saco vazio = novo saco). RNG pela chave `seed` (mesma seed + jogador parado = mesma sequencia de tipos e retangulos).
- Toda mudanca (automatica ou `add_terrain`) termina na proxima virada de turno: buraco fecha, pisos somem, a rampa desce em `ramp_rise_seconds` (estado `"ending"`) e entao sai.

### Posicionamento automatico (nunca bloquear todas as rotas)

No quadro do aviso, com o jogador em `P` (chao):
- `outer` inteiro dentro da arena (`|x|, |z| <= 18`); os `outer` das mudancas do mesmo turno nao se sobrepoem.
- Distancia de `P` ao `outer` de cada mudanca nova `>= safe_radius` (nada nasce em cima do jogador).
- **Rotas de fuga**: das 8 direcoes (0, 45, ..., 315 graus), contam as "da arena" (o ponto `P + dir * escape_path_min` fica com `|x|, |z| <= 18 - BODY_RADIUS`). Uma rota esta livre se o segmento `P -> P + dir * escape_path_min` passa a mais de `BODY_RADIUS` do `outer` de todo buraco e todo pegajoso vivo (aviso ou ativo). Rotas livres `>= min(4, rotas da arena)`.

### Rampa (`"rampa"`)

- O jogador (vivo, em qualquer estado de movimento) fica na altura do chao: `global_position.y = get_ground_height(x, z)` (+-0,05) em todo quadro, inclusive enquanto a rampa sobe/desce com ele em cima, sem variar mais de 0,12 m por quadro. Andar por cima da rampa de um lado ao outro sobe ate o plato e desce ao chao. Rampa nao bloqueia (sem penhasco: a faixa liga o chao ao plato pelos 4 lados).

### Buraco (`"buraco"`)

- Antes de `warn_seconds` nada acontece (sem acerto, piso `"normal"`).
- **Acerto**: o centro do jogador dentro do `rect` de um buraco aberto (andando, parado em cima quando abre, Flash, Q, empurrao) = **um** acerto: `hit` +1 (conta para `max_hits`), `player.take_hit(dano, "reflexo_buraco", "terrain")` (sinal `hit_taken` com `kind = "terrain"`), log `reflexo/hit` com `id` (da mudanca), `type = "buraco"`, `kind = "terrain"` e `respawn: [x, z]`.
- **Volta ao piso**: no mesmo quadro o jogador vai para o ponto andavel mais proximo de onde caiu, a `>= BODY_RADIUS` do `rect` (tolerancia 0,01), a no maximo `distancia ate a borda + BODY_RADIUS + 0,3` dele, e **para** (o comando de movimento pendente e cancelado). Um acerto por entrada: entrar de novo = outro acerto.
- Fecha na virada do turno: depois disso andar por ali nao acerta.

### Piso molhado (`"molhado"`)

Com o centro do jogador no `rect` ativo, a velocidade no chao segue, em cada quadro de fisica:
`v = v_desejada + (v - v_desejada) * pow(wet_inertia, delta)` e a posicao anda `v * delta` (`v_desejada` = direcao do comando x `current_move_speed()`, ou zero parado/depois de `stop()`). Fora do molhado, `v = v_desejada` (como hoje).
- Parar (`stop()`) andando a `V`: desliza `V * tau` (+-35%), `>= 0,5 m` e `>= 3 x` o deslize no piso normal `+ 0,3 m`; fica parado em ate `2 + 5 * tau` s.
- Virar (comando para tras andando a `V`): continua indo para frente (ate 2,5 s depois ja voltou) `>= 0,8 * 0,307 * V * tau` (e >= 0,15 m) antes de voltar; no piso normal, no maximo um quadro de passo.

### Piso pegajoso (`"pegajoso"`)

- Com o centro do jogador no `rect` ativo, `current_move_speed()` = velocidade sem o pegajoso x `sticky_factor` (multiplica junto com o W, as cartas de velocidade e a lentidao da bolha), e o `command_move` anda de fato nessa velocidade. Saiu, volta ao normal.

### Visual (dados, nao pixels)

- `TerrenoDinamico` guarda **nos reutilizados** (pool): o numero de nos dentro dele nao cresce de um turno para outro (`"auto"`), e fica <= 64.
- Aviso: o `node` da mudanca fica visivel com uma `MeshInstance3D` visivel usando `warn_material` (por `material_override`, override de superficie ou material da malha) cuja caixa no mundo (XZ) cobre o `outer` (>= 90% de cada lado, centro a <= 0,25 m).
- Ativa: `MeshInstance3D` visivel com o material do tipo (`wet_material`, `sticky_material`, `hole_material` + outra com `hole_rim_material`, `ramp_material`) cobrindo o `rect` (rampa: o `outer`) do mesmo jeito; a da rampa tem o topo da caixa no mundo na altura do plato (+-0,1) depois de subir.
- Sem alocacao por frame: com mudancas ativas e o jogador andando no molhado/pegajoso, `Performance.OBJECT_COUNT` nao muda em 60 quadros sem virada de turno.

### Log (D-021)

| Evento | Dados |
| --- | --- |
| `reflexo/terrain_warn` | `id`, `type`, `rect: [x, z, w, d]`, `outer: [x, z, w, d]`, `warn_s` (= `warn_seconds`), `round` (turno), `player: [x, z]` |
| `reflexo/terrain_active` | `id`, `type` |
| `reflexo/terrain_end` | `id`, `type` (na virada do turno) |
| `reflexo/hit` (buraco) | `id`, `type = "buraco"`, `kind = "terrain"`, `respawn: [x, z]` |

## Performance (D-002)

- `perf_efeitos_reflexo` continua PERF OK (ele usa `Flow.build_mode` sem `extra`, terreno desligado).
- Cenario novo, rodado pelo gerente antes de juntar (limites de `scripts/perf-budget.json`):
  ```powershell
  .\scripts\perf.ps1 -Name terreno_reflexo -Scene res://tests/perf/perf_terreno_reflexo.tscn -Seconds 15
  ```
