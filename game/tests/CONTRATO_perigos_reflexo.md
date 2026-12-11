# Contrato: perigos do modo Reflexo (D-064)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente. Estende `CONTRATO_modo_reflexo.md` (D-051) e vale para todo perigo novo da lista de D-064 (um por vez).

Decisões: **D-064** (todo perigo escapável só andando com a reação típica do elo; novos tipos um por vez), **D-055** (reação típica por elo), D-051, D-010 (números em dados), D-025 (tipo de acerto), D-060 (escudo, aviso extra), D-002 (pool).

## Moldura: cada perigo = id + campos + regra de escape + testes

| Item | Onde |
| --- | --- |
| id do tipo | `ReflexoSkill.TYPES` (`res://src/modes/reflexo/reflexo_skill.gd`); `fire_skill(id, from, to)` aceita; log `reflexo/warn` com `type = id` |
| campos por elo | `res://data/reflexo.tres` (`ReflexoParams`), prefixados com o id; números > 0 |
| regra de escape | entrada em `RULES` de `tests/_support/perigos_reflexo.gd` (o **testador** adiciona ao registrar um tipo novo; tipo registrado sem regra falha) |
| testes | `tests/reflexo/test_perigos_escapaveis.gd` (regra para todos) + `tests/reflexo/test_perigo_<id>.gd` (comportamento) |

## Regra de escape (bug "círculo grande demais")

Para **todo elo** e **todo tipo registrado**:

```
velocidade_do_jogador(elo) * (tempo_disponivel - reacao(elo)) * 0.85 >= distancia_de_escape
```

- `reacao(elo)` (D-055): ferro 0,45 s · bronze 0,40 · prata 0,35 · ouro 0,30 · platina 0,26 · esmeralda 0,23 · diamante 0,20 · mestre 0,18 · grão-mestre 0,16 · desafiante 0,14.
- `velocidade_do_jogador` = `player_move_speed` de `elos.tres` (sem aprimoramentos).
- `distancia_de_escape` = raio de contato + `Player.BODY_RADIUS`, no **pior caso** que a mira automática permite: jogador no centro (linha centrada nele, círculo com centro nele — `CIRCLE_OFFSET_FRACTION` permite deslocamento 0).
- `tempo_disponivel` = segundos entre o aviso e o primeiro instante em que o perigo pode encostar:
  - quem detona no lugar (círculo): o aviso;
  - quem viaja (skillshot, avanço, bolha): `aviso + max(SPAWN_DISTANCE - distancia_de_escape, 0) / velocidade`, porque a mira automática lança a `SPAWN_DISTANCE` (constante de `reflexo_mode.gd`) do jogador e o contato começa quando a frente chega a `distancia_de_escape` dele.

| tipo | aviso | raio de contato | velocidade |
| --- | --- | --- | --- |
| `skillshot` | `skillshot_warn` | `skillshot_width / 2` | `skillshot_speed` |
| `dash` | `dash_warn` | `dash_width / 2` | `dash_speed` |
| `circle` | `circle_warn` | `circle_radius` | — (detona no lugar) |
| `bolha` | `bolha_warn` | `bolha_radius` | `bolha_speed` |
| `leque` | `leque_warn` | `leque_width / 2` (de **um** disparo; ver regra da brecha) | `leque_speed` |
| `orbe` | `orbe_warn` | `orbe_radius` | `orbe_speed` |
| `anel` | `anel_warn` **+ `anel_expand_seconds`** (campo `extra` em `RULES`) | `anel_max_radius` | — (detona no lugar; a borda cresce) |
| `cone` | `cone_warn` | fórmula própria (`"need": "cone"`; ver Perigo 5) | — (detona no lugar) |
| `bumerangue` | `bumerangue_warn` | `bumerangue_width / 2` (ida; a volta tem regra complementar, ver Perigo 6) | `bumerangue_speed` |

Robô de ponta a ponta (sem a folga de 15%): dispara o perigo no pior caso, espera `ceil(reacao * 60)` frames de física e anda reto para longe (perpendicular). Precisa **desviar** em ferro, ouro e desafiante, para círculo, skillshot, avanço e bolha.

Com os dados atuais o círculo falha (mestre, grão-mestre e desafiante; o robô do desafiante toma o acerto): o implementador ajusta `circle_radius` e/ou `circle_warn` em `reflexo.tres` (D-064: "o círculo atual fica menor/com mais aviso"), mantendo as regras de `CONTRATO_modo_reflexo.md` (avisos não sobem com o elo, Flash tira do círculo).

## Perigo 1: Bolha de Lentidão (`"bolha"`)

Campos por elo (`reflexo.tres`):

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `bolha_warn` | segundos de aviso (bolha parada em `from`) | > 0; não sobe com o elo |
| `bolha_speed` | m/s da bolha flutuando | > 0; não desce com o elo; `< skillshot_speed / 2` (devagar) |
| `bolha_radius` | raio da bolha (m) | > 0; regra de escape |
| `bolha_slow_factor` | multiplicador da velocidade do jogador | 0 < f < 1 |
| `bolha_slow_seconds` | duração da lentidão | > 0 |

Comportamento:
- `fire_skill("bolha", from, to)`: aviso no mesmo frame (log `reflexo/warn` com `type = "bolha"`, `warn_s = bolha_warn`). Visual: uma esfera (`MeshInstance3D` com `SphereMesh`) **visível e translúcida** (material com transparência), de raio `bolha_radius` (escala × raio da malha), parada em `from` durante o aviso; depois flutua em linha reta de `from` até `to` a `bolha_speed` (posição testada com tolerância de 0,3 m). Pode ter um telegrafo do caminho no chão.
- **Acerto**: em algum momento do trajeto (varrendo o trecho do frame), distância entre o centro da bolha e o jogador `<= bolha_radius + BODY_RADIUS`. A bolha estoura (sai de `get_active_skills`), conta como **acerto**: `hit` +1 (conta para `max_hits`), log `reflexo/hit` com `type = "bolha"`, `kind = "ability"` (D-025), `player.take_hit(..., "ability")` — **e** deixa o jogador lento.
- **Lentidão**: por `bolha_slow_seconds`, `player.current_move_speed()` = velocidade normal × `bolha_slow_factor` e o `command_move` anda de fato nessa velocidade (medido pelo deslocamento). Depois volta ao normal. Outra bolha durante a lentidão **renova** a duração, não multiplica (fator, nunca fator²). Sugestão: modificador temporário no sistema de atributos do `Player` (`move_speed`), sem gravar no kit compartilhado.
- **Escudo** (D-060): carga de escudo absorve a bolha (`blocked` +1, não é acerto) e **não** deixa lento.
- **Desvio**: o centro chega a `to` sem encostar → `dodged` +1, log `reflexo/dodge` com `type = "bolha"` e a reação (primeiro comando depois do aviso). Não resolve antes de chegar a `to`.
- **Lançamento automático**: a bolha entra **sempre** no sorteio (sem esperar N segundos): o saco embaralhado tem todos os tipos de `ReflexoSkill.TYPES`, então cada bloco de 4 lançamentos tem skillshot, circle, dash e bolha uma vez cada. Bolha automática: sai a pelo menos `SPAWN_DISTANCE` do jogador e o caminho passa por ele (distância jogador–segmento `<= bolha_radius`), como as linhas.
- **Determinístico**: com a chave `seed` do `scenario_setup`, a sequência de lançamentos automáticos (tipo, `from`, `to`) é a mesma em duas partidas com a mesma seed e o jogador parado.
- **Pool** (D-002): bolhas resolvidas voltam ao pool; o número de nós do modo não cresce com bolhas já resolvidas.

## Perigo 2: Leque de Disparos (`"leque"`)

Campos por elo (`reflexo.tres`):

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `leque_warn` | segundos de aviso (N linhas no chão) | > 0; não sobe com o elo |
| `leque_speed` | m/s de cada disparo | > 0; não desce com o elo; `>= skillshot_speed` (rápido) |
| `leque_width` | largura de cada disparo (m) | > 0; `< skillshot_width` (fino); regra de escape e da brecha |
| `leque_count` | número de disparos N | inteiro de 3 a 5 |
| `leque_spread_deg` | abertura total do leque (graus) | > 0 e < 180; regra da brecha |

Geometria: da mesma origem `from` saem N disparos; o disparo `i` (0..N-1) sai no ângulo `-spread/2 + spread * i / (N-1)` em relação à direção central `from -> to` (igualmente espaçados, simétricos; com N ímpar há um disparo central mirando em `to`). Cada disparo percorre `|to - from|` na sua direção. Apoio: `Perigos.leque_angles(elo)`.

**Regra da brecha** (o corpo cabe entre dois disparos), para todo elo, na distância do jogador na mira automática (`R = SPAWN_DISTANCE`):

```
2 * R * sin(passo / 2) - leque_width >= 2 * BODY_RADIUS * 1,2      (passo = spread / (N - 1))
```

(`Perigos.leque_gap(elo, R)`, `Perigos.LEQUE_GAP_FACTOR = 1,2`.) O lado esquerdo é a largura livre entre as bordas de dois disparos vizinhos, medida na bissetriz a `R` da origem: quem está no meio da brecha fica a `>= leque_width/2 + 1,2 * corpo` de cada eixo.

**Regra de escape** (entrada `leque` em `RULES`): pior caso = jogador **em cima de um disparo** (o central, na mira automática) a `SPAWN_DISTANCE` da origem. Ele escapa andando de lado até sair do corredor desse disparo — `leque_width/2 + corpo` — entrando na brecha vizinha (que, pela regra da brecha, o comporta sem encostar no outro disparo), ou para fora do leque se estiver no disparo da ponta. Mesma fórmula das linhas: `tempo_disponivel = leque_warn + max(SPAWN_DISTANCE - distancia_de_escape, 0) / leque_speed`. O teste genérico `test_todo_tipo_registrado_escapavel_andando` cobre o leque por essa entrada assim que ele estiver em `ReflexoSkill.TYPES`; `test_leque_escapavel_andando_com_reacao_do_elo` (em `test_perigos_escapaveis.gd`) exige o registro e a regra já.

Comportamento:
- `fire_skill("leque", from, to)`: **um** perigo (um id, `fired` +1, uma entrada em `get_active_skills`). Aviso no mesmo frame: log `reflexo/warn` com `type = "leque"`, `from`, `to` (direção central), `warn_s = leque_warn` e **`count = leque_count`**. Visual: N linhas de telegrafo no chão, uma ao longo de cada disparo — `MeshInstance3D` com `BoxMesh` e material translúcido, eixo comprido paralelo ao disparo e centro sobre o corredor dele (`<= leque_width/2` do eixo); nenhuma linha fora dos disparos.
- Depois do aviso cada disparo viaja como um skillshot (frente varrendo o trecho do frame). **Acerto**: algum disparo encosta (distância do trecho varrido ao jogador `<= leque_width/2 + corpo`) → o leque inteiro resolve **uma vez**: `hit` +1, um log `reflexo/hit` com `type = "leque"`, `kind = "projectile"` (D-025), um `take_hit(..., "projectile")`, e sai de `get_active_skills`. Disparos sobrepostos em cima do jogador (perto da origem) continuam valendo **um** acerto.
- **Desvio**: todos os disparos chegam ao fim sem encostar → `dodged` +1, log `reflexo/dodge` com `type = "leque"` e a reação. Não resolve antes do fim do trajeto. Parado no meio da brecha = desvio; passo de lado para a brecha = desvio; do disparo da ponta, andar para fora do leque = desvio.
- Escudo (D-060): igual aos outros (absorve o acerto) — não há teste específico.
- **Lançamento automático**: o saco embaralhado tem todos os tipos de `ReflexoSkill.TYPES` (agora 5): cada bloco de N lançamentos tem cada tipo uma vez. Leque automático: `from` a pelo menos `SPAWN_DISTANCE` do jogador e a direção central passando por ele (distância jogador–segmento `from-to` `<= leque_width/2`).
- **Determinístico** com `seed` (inclui o leque na sequência). **Pool** (D-002): leques resolvidos voltam ao pool; o número de nós não cresce.

## Perigo 3: Orbe Pesado (`"orbe"`)

Um orbe largo, lento e bem visível que sai da borda e atravessa a posição do jogador em linha reta. Difícil de contornar por ser largo, mas lento e com aviso claro.

Campos por elo (`reflexo.tres`):

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `orbe_warn` | segundos de aviso (orbe parado em `from`, corredor no chão) | > 0; não sobe com o elo; `>= bolha_warn` (aviso claro) |
| `orbe_speed` | m/s do orbe | > 0; não desce com o elo; `< skillshot_speed / 2` (lento) |
| `orbe_radius` | raio do orbe (m) | > 0; `>= 1,5 × bolha_radius` (largo); regra de escape |
| `orbe_knockback` | metros que o acerto empurra o jogador | `>= 0` (0 = sem empurrão); `<= 2,0` e `<= orbe_radius` ("um pouco") |

**Regra de escape** (entrada `orbe` em `RULES`): pior caso = caminho centrado no jogador, a `SPAWN_DISTANCE`. Ele anda de lado `orbe_radius + corpo` antes de a frente chegar; mesma fórmula de quem viaja: `tempo_disponivel = orbe_warn + max(SPAWN_DISTANCE - distancia_de_escape, 0) / orbe_speed`. Coberto por `test_todo_tipo_registrado_escapavel_andando` e por `test_orbe_escapavel_andando_com_reacao_do_elo` (em `test_perigos_escapaveis.gd` e em `test_perigo_orbe.gd`).

Comportamento:
- `fire_skill("orbe", from, to)`: **um** perigo (um id, `fired` +1, uma entrada em `get_active_skills`). Aviso no mesmo frame: log `reflexo/warn` com `type = "orbe"`, `from`, `to`, `warn_s = orbe_warn`.
- **Visual**: uma esfera (`MeshInstance3D` com `SphereMesh`) **visível e translúcida** (material com transparência), de raio ≈ `orbe_radius` (escala × raio da malha; a maior esfera translúcida do nó é o orbe), parada em `from` durante o aviso, com cor **distinta do vermelho inimigo** das linhas (distância RGB de `albedo_color` a `Palette.TIME_INIMIGO` `>= 0,25`). Aviso claro: o telegrafo no chão tem um corredor (`BoxMesh` translúcido) paralelo a `from -> to` com largura `>= 0,9 × 2 × orbe_radius`. Depois do aviso o orbe viaja em linha reta de `from` até `to` a `orbe_speed` (posição testada com tolerância de 0,3 m).
- **Acerto**: em algum momento do trajeto (varrendo o trecho do frame), distância centro do orbe–jogador `<= orbe_radius + BODY_RADIUS`. Resolve **uma vez**: `hit` +1, um log `reflexo/hit` com `type = "orbe"`, `kind = "projectile"` (D-025), um `take_hit(..., "projectile")`, e sai de `get_active_skills`.
- **Empurrão**: no acerto o jogador é empurrado `orbe_knockback` metros na direção de viagem do orbe (`(to - from).normalized()`, no chão), em no máximo 15 frames de física (instantâneo ou curto); tolerância 0,2 m. Não conta como comando do jogador (reação). Sugestão: limitar à arena.
- **Escudo** (D-060): carga de escudo absorve o orbe (`blocked` +1, não é acerto) e **não** empurra.
- **Desvio**: o centro chega a `to` sem encostar → `dodged` +1, log `reflexo/dodge` com `type = "orbe"` e a reação. Não resolve antes de chegar a `to`. Andar de lado `orbe_radius + corpo` = desvio.
- **Lançamento automático**: o saco embaralhado tem todos os tipos de `ReflexoSkill.TYPES` (agora 6): cada bloco de N lançamentos tem cada tipo uma vez. Orbe automático: `from` a pelo menos `SPAWN_DISTANCE` do jogador e o caminho passando por ele (distância jogador–segmento `<= orbe_radius`).
- **Determinístico** com `seed` (inclui o orbe na sequência). **Pool** (D-002): orbes resolvidos voltam ao pool; o número de nós não cresce.

## Perigo 4: Anel em Expansão (`"anel"`)

Um anel aparece num ponto; o aviso mostra o centro e o raio final. Depois a borda cresce do centro até o raio final. Só a **borda** machuca: dá para escapar ficando longe o bastante (fora do raio final) ou pulando para dentro da área já varrida (Flash por cima da faixa).

Campos por elo (`reflexo.tres`):

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `anel_warn` | segundos de aviso (nada cresce) | > 0; não sobe com o elo; regra de saída do centro |
| `anel_max_radius` | raio final da borda (m) | > 0; `> circle_radius`; regra de escape |
| `anel_expand_seconds` | segundos para a borda ir de 0 ao raio final | > 0; não sobe com o elo |
| `anel_width` | largura da faixa da borda (m) | > 0; `<= 0,25 × anel_max_radius` (fina) |

Geometria (centro = `to` do `fire_skill`; `from` só enfeita, como no círculo):
- Frente da borda `t` s depois do aviso: `R(t) = anel_max_radius × clamp((t - anel_warn) / anel_expand_seconds, 0, 1)` (apoio: `Perigos.anel_front`). Faixa = raios `[R - anel_width, R]`.
- **Acerto**: o corpo do jogador (distância `d` do centro no chão, raio `corpo`) encosta na faixa, varrendo a frente no quadro: existe `R` em `[R_antes, R_agora]` com `d - corpo <= R` e `R - anel_width <= d + corpo`. Usa a posição do jogador no quadro (não varre o caminho dele). Resolve **uma vez**: `hit` +1, um log `reflexo/hit` com `type = "anel"`, `kind = "ability"` (D-025), um `take_hit(..., "ability")`, e sai de `get_active_skills`. Nada resolve durante o aviso.
- Instante: parado a `r` do centro, o acerto sai `ceil((anel_warn + max(r - corpo, 0) / (anel_max_radius / anel_expand_seconds)) × 60)` quadros depois do quadro do aviso, ± 2. No **centro** (`r = 0 < corpo`) o acerto sai no primeiro quadro da expansão. Corpo encostando no raio final (`d = anel_max_radius + corpo/2`) também é acerto (no fim).
- **Seguro**: fora do raio final (`d - corpo > anel_max_radius`) ou dentro do disco já varrido (`d + corpo < R - anel_width`). Flash do jogador de `0,9 × anel_max_radius` para o centro quando a frente está a 0,3 m de encostar = desvio.
- **Desvio**: a frente chega a `anel_max_radius` sem encostar → `dodged` +1, log `reflexo/dodge` com `type = "anel"` e a reação. Não resolve antes disso.

**Regra de escape** (entrada `anel` em `RULES`, com `"extra": "anel_expand_seconds"`, que `Perigos.available` soma ao tempo): pior caso = jogador no centro. Andando reto para fora ele precisa passar de `anel_max_radius + corpo` antes de a frente chegar ao raio final:

```
velocidade * (anel_warn + anel_expand_seconds - reacao) * 0,85 >= anel_max_radius + corpo
```

Regra complementar (sair de cima do centro antes de a borda nascer): `velocidade * (anel_warn - reacao) * 0,85 >= corpo` (`Perigos.anel_start_budget`). Como a distância frente–jogador é linear no tempo depois que os dois começam a andar, valer no começo da expansão e no raio final basta, e o centro é o pior ponto de partida. Robô: anel centrado nele, espera `ceil(reacao × 60)` quadros e anda reto para fora → desvio em ferro, ouro e desafiante.

Comportamento:
- `fire_skill("anel", from, to)`: **um** perigo (um id, `fired` +1). Aviso no mesmo frame: log `reflexo/warn` com `type = "anel"`, `from`, `to` (centro), `warn_s = anel_warn` e **`radius = anel_max_radius`**.
- **Visual**: durante o aviso, um círculo no chão do raio final (`MeshInstance3D` com `TorusMesh` — raio externo — ou `CylinderMesh`, raio no mundo ≈ `anel_max_radius` ± 5% + 0,05 m, centro em `to` ± 0,15 m). Durante a expansão, um aro (`TorusMesh`) visível e **translúcido**, **vermelho inimigo** (distância RGB de `albedo_color` a `Palette.TIME_INIMIGO` `<= 0,35`), centrado em `to`, cujo raio externo no mundo (`basis.x.length() × outer_radius`) acompanha a frente (no meio da expansão ≈ `anel_max_radius / 2`, tolerância 0,2 m + 2 quadros da frente) e cresce.
- **Lançamento automático**: o saco embaralhado tem todos os tipos de `ReflexoSkill.TYPES` (agora 7): cada bloco de N lançamentos tem cada tipo uma vez. Anel automático: o jogador fica dentro do raio final no aviso (distância centro–jogador `<= anel_max_radius`).
- **Determinístico** com `seed` (inclui o anel). **Pool** (D-002): anéis resolvidos voltam ao pool; o número de nós não cresce.
- Escudo (D-060): igual aos outros — sem teste específico.

## Perigo 5: Varredura em Cone (`"cone"`)

Uma cunha (setor circular) sai de um vértice e mira no jogador. O aviso mostra a cunha no chão, que se enche do vértice até o alcance; no fim do aviso a varredura bate **de uma vez** (instantânea, como o círculo, mas em cunha).

Campos por elo (`reflexo.tres`):

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `cone_warn` | segundos de aviso até a batida | > 0; não sobe com o elo; regra de escape |
| `cone_range` | alcance da cunha a partir do vértice (m) | > 0; `> CONE_ORIGIN_DISTANCE`; regra de escape |
| `cone_angle_deg` | abertura **total** (graus); meia abertura de cada lado do eixo | > 0 e `<= 120`; regra de escape |

Constante nova em `reflexo_mode.gd`: **`CONE_ORIGIN_DISTANCE`** (> 0) = distância do vértice ao jogador na mira automática.

Geometria: vértice = `from` do `fire_skill`; eixo = direção `from -> to` (`to` só dá a direção); cunha = pontos do chão a `<= cone_range` do vértice e a `<= cone_angle_deg / 2` do eixo. Apoio: `Perigos.cone_distance(p, vertice, eixo, meia, alcance)` (0 = dentro).

- **Acerto**: no quadro da batida (o primeiro em que o aviso acabou, como o círculo), o corpo do jogador encosta na cunha: distância do centro dele à cunha `<= corpo`. Vale encostar pela borda lateral ou pelo alcance. Resolve **uma vez**: `hit` +1, um log `reflexo/hit` com `type = "cone"`, `kind = "ability"` (D-025), um `take_hit(..., "ability")`, e sai de `get_active_skills`. Instante: `ceil(cone_warn × 60)` quadros depois do quadro do aviso, ± 2. Nada resolve durante o aviso.
- **Desvio**: no quadro da batida o corpo está inteiro fora (fora da abertura, além do alcance ou atrás do vértice) → `dodged` +1, log `reflexo/dodge` com `type = "cone"` e a reação. Andar para fora da borda antes da batida = desvio.

**Regra de escape** (entrada `cone` em `RULES`, com `"need": "cone"`, fórmula própria em `Perigos.cone_need`): só o aviso conta (detona no lugar). Pior caso = jogador **no eixo** a `d = CONE_ORIGIN_DISTANCE` do vértice. Distância de escape = a menor entre:

```
de lado (perpendicular ao eixo):   d * tan(meia) + corpo / cos(meia)
para trás (além do alcance):       cone_range - d + corpo
velocidade * (cone_warn - reacao) * 0,85 >= min(das duas)
```

(`corpo / cos(meia)`: andando perpendicular ao eixo, a distância à reta da borda cresce `cos(meia)` por metro.) Fora do eixo as duas distâncias são menores, então o eixo é o pior caso. Robô: no eixo a `d`, espera `ceil(reacao × 60)` quadros e anda reto pelo caminho mais curto (`Perigos.cone_escape_sideways`) → desvio em ferro, ouro e desafiante.

Comportamento:
- `fire_skill("cone", from, to)`: **um** perigo (um id, `fired` +1). Aviso no mesmo frame: log `reflexo/warn` com `type = "cone"`, `from` (vértice), `to`, `warn_s = cone_warn`, **`angle_deg = cone_angle_deg`** e **`range = cone_range`**.
- **Visual**: durante o aviso, uma malha da cunha no chão (ex.: `ArrayMesh` em leque de triângulos; qualquer malha cujos vértices, lidos por `Mesh.surface_get_arrays`, fiquem dentro da cunha com folga de 0,2 m), **translúcida** e **vermelho inimigo** (distância RGB de `albedo_color` a `Palette.TIME_INIMIGO` `<= 0,35`), que vai do vértice até o alcance (`>= 95%` de `cone_range`) e cobre a abertura toda (± 4°). Preenchimento: outra malha dentro da cunha cujo alcance (maior distância dos vértices no mundo ao vértice da cunha) **cresce** do vértice para o alcance durante o aviso (entre 25% e 80% do aviso cresce `>= 0,1 m`; por escala ou malha nova a cada quadro, sem alocar).
- **Lançamento automático**: o saco embaralhado tem todos os tipos de `ReflexoSkill.TYPES` (agora 8): cada bloco de N lançamentos tem cada tipo uma vez. Cone automático: vértice a `CONE_ORIGIN_DISTANCE` (± 0,05 m) do jogador no aviso e o jogador (centro) dentro da cunha.
- **Determinístico** com `seed` (inclui o cone). **Pool** (D-002): cones resolvidos voltam ao pool; o número de nós não cresce.
- Escudo (D-060): igual aos outros — sem teste específico.

## Perigo 6: Bumerangue (`"bumerangue"`)

Um projétil sai de `from`, vai em linha reta até a **ponta**, a `bumerangue_range` de `from` na direção `from -> to` (`to` só dá a direção), e **volta pelo mesmo caminho** até `from` — duas passagens pela mesma linha, na mesma velocidade. O aviso mostra a linha inteira antes do lançamento, e ela continua visível até o projétil voltar (o aviso da volta).

Campos por elo (`reflexo.tres`):

| Campo | Significado | Regras testadas |
| --- | --- | --- |
| `bumerangue_warn` | segundos de aviso (linha inteira no chão, nada se move) | > 0; não sobe com o elo; regra de escape |
| `bumerangue_speed` | m/s do projétil (ida e volta) | > 0; não desce com o elo; regra de escape e da volta |
| `bumerangue_range` | distância de `from` à ponta (m) | > 0; `>= SPAWN_DISTANCE + bumerangue_width/2 + corpo` (na mira automática a ida passa inteira pelo jogador); regra da volta |
| `bumerangue_width` | largura do projétil/linha (m) | > 0; regra de escape |

Geometria (apoio: `Perigos.bumerangue_tip`): `dir = (to - from).normalized()`, `ponta = from + dir × bumerangue_range`. Com `t` = segundos depois do aviso e `T = bumerangue_range / bumerangue_speed`:
- ida (`0 <= t <= T`): centro em `from + dir × speed × t`;
- volta (`T <= t <= 2T`): centro em `ponta - dir × speed × (t - T)`;
- em `t = 2T` o projétil está de volta em `from` e o perigo termina.

- **Acerto**: na ida **ou** na volta, o trecho varrido pelo centro no quadro fica a `<= bumerangue_width/2 + corpo` do jogador. Resolve **uma vez**: `hit` +1, um log `reflexo/hit` com `type = "bumerangue"`, `kind = "projectile"` (D-025), **`pass = "ida"` ou `"volta"`**, um `take_hit(..., "projectile")`, e sai de `get_active_skills` (a volta não acerta de novo quem já foi acertado na ida). Instante: parado na linha a `x` de `from`, a ida acerta `ceil((warn + (x - need)/speed) × 60)` quadros depois do aviso (± 2); quem entra na linha (a `x` de `from`) depois de a ida passar toma o acerto da volta em `ceil((warn + (2 × range - x - need)/speed) × 60)` (± 2). `need = bumerangue_width/2 + corpo`.
- **Desvio**: o projétil volta a `from` sem encostar → `dodged` +1, log `reflexo/dodge` com `type = "bumerangue"` e a reação. **Não resolve antes da volta terminar** (nem na ponta). Andar de lado e ficar fora = desvio; na linha além da ponta (`> range + need`) = desvio.
- Nada resolve durante o aviso. Escudo (D-060): igual aos outros — sem teste específico.

**Regra de escape** (entrada `bumerangue` em `RULES`): a ida é igual à de quem viaja — pior caso = linha centrada no jogador a `SPAWN_DISTANCE`; `tempo_disponivel = bumerangue_warn + max(SPAWN_DISTANCE - need, 0) / bumerangue_speed`. Coberta por `test_todo_tipo_registrado_escapavel_andando` e `test_bumerangue_escapavel_andando_com_reacao_do_elo`.

**Regra da volta** (`Perigos.bumerangue_return_budget`): quem está na linha a `d = SPAWN_DISTANCE` de `from` logo depois de a ida passar (entrou de volta, foi empurrado) ainda sai de lado antes da volta. A ida libera o ponto quando o centro passa de `d + need`; a volta encosta quando o centro, vindo da ponta, chega a `d + need`:

```
folga_da_volta = 2 × (bumerangue_range - d - need) / bumerangue_speed        (Perigos.bumerangue_return_gap)
velocidade × (folga_da_volta - reacao) × 0,85 >= need
```

Robô: linha centrada nele a `SPAWN_DISTANCE`, espera `ceil(reacao × 60)` quadros e anda reto de lado → desvio (das duas passagens) em ferro, ouro e desafiante.

Comportamento:
- `fire_skill("bumerangue", from, to)`: **um** perigo (um id, `fired` +1, uma entrada em `get_active_skills`). Aviso no mesmo frame: log `reflexo/warn` com `type = "bumerangue"`, `from`, `to` (o alvo passado), `warn_s = bumerangue_warn`, **`range = bumerangue_range`** e **`tip = [x, z]`** da ponta.
- **Visual**: no aviso e **até o projétil voltar** (na ida e na volta), uma faixa translúcida no chão (`MeshInstance3D` com `BoxMesh`, material com transparência) paralela à linha, de comprimento `>= 95%` de `bumerangue_range`, largura `>= 90%` de `bumerangue_width`, centro perto do meio entre `from` e a ponta (± 10% do alcance + 0,3 m). Projétil: malha visível (`MeshInstance3D`) voando a `>= 0,3 m` do chão, na posição da geometria acima (tolerância 0,3 m + 2 quadros), medida no meio da ida e no meio da volta.
- **Lançamento automático**: o saco embaralhado tem todos os tipos de `ReflexoSkill.TYPES` (agora 9): cada bloco de N lançamentos tem cada tipo uma vez. Bumerangue automático: `from` a pelo menos `SPAWN_DISTANCE` do jogador e a linha `from -> ponta` passando por ele (distância jogador–segmento `<= bumerangue_width/2`; a ponta logada a `bumerangue_range` de `from`).
- **Determinístico** com `seed` (inclui o bumerangue). **Pool** (D-002): bumerangues resolvidos voltam ao pool; o número de nós não cresce.

As janelas dos testes de lançamento automático (`test_auto_inclui_*`) crescem com o número de tipos: `(1,5 + 0,2 × 3 × |TYPES|)` s.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_perigos_escapaveis.gd` | Tipo registrado sem regra falha; regra de escape para círculo, skillshot, avanço e todo tipo registrado em todos os elos; robô com a reação do elo escapa do pior caso (círculo, skillshot, avanço) em ferro, ouro e desafiante. |
| `tests/reflexo/test_perigo_bolha.gd` | Dados da bolha; registro e regra de escape; warn + visual translúcido + trajeto; parado = acerto `ability` + lentidão medida andando; lentidão passa; não acumula; escudo bloqueia sem lentidão; sair do caminho = desvio sem lentidão; bolha longe só resolve em `to`; robô escapa (ferro, desafiante); pool; sorteio automático com bolha sempre e mirando no jogador; determinismo com seed. |
| `tests/reflexo/test_perigo_leque.gd` | Dados do leque (N de 3 a 5, fino, rápido, monotônico); regra da brecha; registro e regra de escape; warn com `count` + N linhas de telegrafo; parado no disparo central = 1 acerto `projectile`; disparos sobrepostos = 1 acerto; passo para a brecha, parado na brecha e sair pela ponta = desvio; só resolve no fim; robô escapa (ferro, desafiante); pool; saco automático com o leque e mirando no jogador; determinismo com seed. |
| `tests/reflexo/test_perigo_orbe.gd` | Dados do orbe (largo, lento, aviso claro, empurrão pequeno, monotônico); registro e regra de escape; warn + esfera translúcida do raio do orbe, cor distinta do vermelho inimigo, corredor largo no chão + trajeto; parado = 1 acerto `projectile` + empurrão `orbe_knockback` na direção do orbe; escudo bloqueia sem empurrão; andar de lado = desvio; só resolve em `to`; robô escapa (ferro, desafiante); pool; saco automático com o orbe e mirando no jogador; determinismo com seed. |
| `tests/reflexo/test_perigo_anel.gd` | Dados do anel (fino, maior que o círculo, monotônico); registro, regra de escape e de saída do centro; warn com `radius` + círculo do raio final + aro vermelho translúcido crescendo; parado dentro do raio final = 1 acerto `ability` na hora em que a frente chega (±2 quadros), inclusive no centro e com o corpo encostando no raio final; fora do raio final = desvio só no fim; Flash para dentro do disco varrido = desvio; robô escapa (ferro, ouro, desafiante); pool; saco automático com o anel cercando o jogador; determinismo com seed. |
| `tests/reflexo/test_perigo_cone.gd` | Dados do cone (abertura `<= 120`, alcance passa do jogador na mira automática, aviso monotônico); registro, `CONE_ORIGIN_DISTANCE` e regra de escape; warn com `angle_deg`/`range` + cunha translúcida vermelha do vértice ao alcance que se enche; parado dentro (eixo, perto da borda) e corpo encostando na borda ou no alcance = 1 acerto `ability` no quadro da batida (±2); fora da abertura (dos dois lados), além do alcance e atrás do vértice = desvio só na batida; andar para fora da borda = desvio; robô escapa (ferro, ouro, desafiante); pool; saco automático com o cone pegando o jogador a `CONE_ORIGIN_DISTANCE`; determinismo com seed. |
| `tests/reflexo/test_perigo_bumerangue.gd` | Dados do bumerangue (alcance passa do jogador na mira automática, monotônico); registro, regra de escape da ida e da volta; warn com `range`/`tip` + faixa da linha inteira visível do aviso até a volta + projétil na ida e na volta (`to` só dá a direção); parado na linha = 1 acerto `projectile` na ida (`pass = "ida"`, ±2 quadros) e nada na volta; alcance vem dos dados; além da ponta = desvio; desviou da ida e voltou para a linha = acerto na volta (`pass = "volta"`, ±2 quadros); andar de lado = desvio só quando volta a `from`; robô escapa (ferro, ouro, desafiante); pool; saco automático com a linha passando pelo jogador; determinismo com seed. |
| `tests/reflexo/test_perigos_origem.gd` | **D-095** (estrada ligada): grupos viaja/céu; terreno off sem origem (guarda); warn com `origin`; viajantes saem de lançador no horizonte (alto da tela/fora) e chegam a `from` no fim do aviso, sem teleporte; área cai do céu em arco e pousa na batida; marca no chão no quadro do lançamento; impacto no mesmo quadro com e sem estrada; automático vindo do horizonte com os avisos dos dados; `Lancadores` em pool pré-aquecido; sem alocação com portadores voando. Seção "D-095". |
| `tests/_support/perigos_reflexo.gd` | Tabela de reação (D-055), `RULES` por tipo e cálculo da regra (apoio, não é teste). |

`tests/reflexo/test_modo_reflexo.gd` (`test_auto_mira_no_jogador_e_varia_os_tipos`) aceita os tipos `bolha`, `leque`, `orbe`, `anel`, `cone` e `bumerangue` no lançamento automático (cone: jogador dentro do alcance e da meia abertura; bumerangue: segmento `from -> tip` do warn passando pelo jogador). `test_perigo_bolha.gd` (`test_auto_inclui_a_bolha_sempre_e_mira_no_jogador`) usa blocos do tamanho de `ReflexoSkill.TYPES` (o saco cresce a cada tipo novo).

Rodar: `.\scripts\test.ps1 -Filter test_perigo` (pega os arquivos `test_perigo_*`, `test_perigos_escapaveis` e `test_perigos_origem`).

## D-095: origem visível (lançadores fora da tela)

Decisão **D-095**: com a estrada ligada, os perigos deixam de surgir do nada. Quem viaja pela pista sai de um lançador no horizonte; quem atinge área cai do céu num arco até a marca no chão. O aviso no chão continua, sincronizado com o voo; tempos de aviso e de impacto **não mudam** (D-055/D-064). Lançadores e projéteis em pool. Qualidade visual (aparência do lançador, "mais discreto") não é testável: os testes fixam só geometria e tempo.

Testes: `tests/reflexo/test_perigos_origem.gd` (entra no filtro `test_perigo`). Passo de física exato (`await get_tree().physics_frame`).

### Grupos (todo tipo de `ReflexoSkill.TYPES` em exatamente um)

| Grupo | Tipos | Origem |
| --- | --- | --- |
| viaja pela estrada | `skillshot`, `dash`, `bolha`, `leque`, `orbe`, `bumerangue` | lançador no horizonte, à frente |
| cai do céu | `circle`, `anel`, `cone` (= os rasteiros: `GROUNDED[t] == true`) | acima e fora da vista |

Tipo novo precisa entrar num grupo (e a regra "cai do céu = rasteiro" vale).

### API (`reflexo_mode.gd`)

- `get_hazard_origin(id) -> Vector3`: ponto de lançamento do perigo `id` (mundo, com altura). `Vector3(INF, INF, INF)` com o terreno `"off"` ou id desconhecido.
- `get_hazard_carrier(id) -> Node3D`: o **portador** (projétil visível que sai da origem). Válido e visível (`is_visible_in_tree`, com alguma `GeometryInstance3D` visível nele ou embaixo) do quadro do aviso até: quem viaja, o primeiro quadro sem aviso; quem cai do céu, o quadro do pouso. Depois pode sumir/voltar ao pool (`null` ou escondido). `null` com o terreno `"off"`.
- Nó **`Lancadores`** (Node3D, descendente do modo), criado no `_ready` só com a estrada ligada: todos os lançadores e portadores ficam dentro dele.
- Vale para todo `fire_skill` com a estrada ligada (manual e automático).

### Quem viaja (lançador no horizonte)

Com `spawn_distance` (global de `terreno_reflexo.tres`), `s`/`c` da estrada (`CONTRATO_terreno_reflexo.md`) e a `Camera3D` ativa no quadro do aviso:
- **Onde**: `-spawn_distance - 90 <= s(origem) <= -spawn_distance` (além da linha de nascimento dos elementos, sem ficar infinitamente longe); `|c(origem)| <= meia largura da estrada + 6 m`; na tela, a origem fica na **borda de cima** (`y <= 8%` da altura) ou fora da imagem (acima/atrás). Medido (headless, câmera da D-091, heroína em `s = 0`): o chão em `s = -30` projeta a ~17% da altura, em `s = -60` a ~6%; `s = -30` a 4 m de altura já fica a ~7%. O lançador precisa ficar mais longe ou elevado.
- **Chegada pela estrada**: `(from - origem)` no chão faz no máximo 40° com o sentido da estrada (vem do horizonte para a câmera).
- **Voo de aproximação** (durante o aviso): no quadro do aviso o portador está na origem (±0,3 m) e visível; a cada quadro a distância no chão até `from` nunca cresce (±0,01 m); passo por quadro `<= 3 × (distância inicial / quadros do aviso) + 0,5 m` (sem teleporte); no primeiro quadro sem aviso está a `<= 1,0 m` de `from` (no chão) e aparece na tela. Pode chegar antes e esperar. Nada resolve (acerto/desvio) durante esse voo. Dali o perigo segue exatamente como hoje (de `from` até `to`, mesma velocidade).
- **Automático** (estrada ligada): o caminho `from -> to` faz no máximo 40° com o sentido da estrada (o laser vem da frente, do horizonte; o leque pela direção central; o bumerangue na ida). `from` continua a `>= SPAWN_DISTANCE` (−0,05) do ponto mirado (`aim`), então a regra de escape dos viajantes não muda. Com as faixas da D-088/D-090 a fuga de lado (atravessada) cabe na estrada (`test_perigo_automatico_escapa_dentro_da_estrada` continua); a regra de não empilhar (D-088 item 5) e o `aim` continuam iguais.

### Quem cai do céu

Ponto de pouso (a marca): `to` (centro) para `circle` e `anel`; `from` (vértice) para `cone`.
- **Onde**: origem a `>= 6 m` de altura, **fora da imagem** da câmera no quadro do aviso, e a `>= 3 m` (no chão) do ponto de pouso.
- **Voo**: no quadro do aviso o portador está na origem (±0,3 m) e visível. Quadro a quadro a altura **nunca sobe** e a distância no chão até o pouso **nunca cresce** (±0,01 m). **Arco**: no meio do voo (metade dos quadros até o pouso) a altura fica `>= 0,3 m` acima da corda (`altura_inicial × distância_no_chão_agora / distância_no_chão_inicial`), como uma queda balística.
- **Pouso na batida**: o primeiro quadro com o centro do portador a `<= 0,35 m` de altura é o quadro da batida (o primeiro sem aviso: círculo e cone batem, o anel começa a crescer) ±1, a `<= 0,35 m` (no chão) do ponto de pouso; 3 quadros antes de pousar ele aparece na tela.

### Aviso no chão sincronizado

- No **mesmo quadro** do lançamento (`fire_skill`), o nó do perigo tem a marca no chão visível (alguma `MeshInstance3D` visível com o centro a `<= 0,2 m` de altura) e o portador está visível. A marca pode ficar mais discreta (não testado).

### Tempos inalterados (D-055/D-064)

- `warn_s` de todo aviso automático com a estrada = o campo de aviso do tipo em `reflexo.tres` (cartas desligadas; ±0,001).
- Heroína parada no caminho, mesmo lançamento manual com o terreno `"off"` e com a estrada (`road_speed = 0`): o acerto sai no mesmo quadro depois do aviso (±1) para todo tipo. Os testes de escape (`test_perigos_escapaveis.gd`, `test_perigo_*.gd`) rodam com o terreno `"off"` e não mudam.

### Pool, pré-aquecimento, alocação (D-002)

- `Lancadores` nasce cheio no `_ready` (mais de 1 nó, no máximo 96 contando ele) e o número de nós dentro dele **não muda** durante a partida automática (desafiante, ~14 s, pelo menos um bloco de tipos lançado): nada criado no primeiro uso.
- Todo material das `MeshInstance3D` dentro de `Lancadores` está em `get_prewarm_list()`.
- Com os pools já usados (uma rodada de todos os tipos resolvida), lançar todos os tipos de novo e deixá-los voar 60 quadros não aumenta `OBJECT_NODE_COUNT` (igualdade estrita) nem `OBJECT_COUNT` além de +2: o som do perigo (`Sfx.play`, ex.: estouro do anel) cria um `AudioStreamPlayback` (não é nó; o mesmo +1 ocorre com o terreno `"off"`), então os portadores são pegos pelos nós e pela folga de 2 objetos.

### Log (D-021)

| Evento | Dados novos |
| --- | --- |
| `reflexo/warn` (estrada ligada) | `origin: [x, y, z]` = `get_hazard_origin(id)` (±0,01). Com o terreno `"off"` o warn fica como hoje (sem `origin`). |

### Guarda: terreno `"off"`

Sem nó `Lancadores`, warn sem `origin`, `get_hazard_origin = INF`, `get_hazard_carrier = null`; os perigos continuam iguais (testes antigos).

### Estado dos testes (vermelho antes da implementação)

| Teste | Hoje |
| --- | --- |
| `test_tipos_do_ceu_sao_os_rasteiros` | verde (guarda: tipo novo precisa declarar o grupo) |
| `test_impacto_no_mesmo_quadro_com_e_sem_estrada` | verde (guarda: o lançador não pode mudar o tempo de reação) |
| `test_estrada_desligada_sem_origem_nem_lancadores` | vermelho: falta `get_hazard_origin`/`get_hazard_carrier` (o resto do "off" já vale) |
| `test_warn_loga_a_origem_com_a_estrada` | vermelho: falta a API e o `origin` no warn |
| `test_viajantes_saem_do_horizonte_e_chegam_a_from_no_fim_do_aviso` | vermelho: falta a API (sem lançador nem portador) |
| `test_area_cai_do_ceu_em_arco_e_pousa_na_batida` | vermelho: falta a API (sem portador do céu) |
| `test_auto_origem_coerente_e_tempos_dos_dados` | vermelho: falta a API; depois, a mira automática hoje usa direção aleatória (precisa vir do horizonte) e o warn não tem `origin` |
| `test_lancadores_em_pool_e_pre_aquecidos` | vermelho: falta a API e o nó `Lancadores` |
| `test_sem_alocacao_com_portadores_voando` | vermelho: falta a API (sem portadores) |

### Dúvidas para o gerente/usuário (D-095)

- Leitura do testador: o portador é lançado **no aviso** (não antes), para manter os tempos; quem viaja voa rápido do horizonte até `from` durante o aviso, junto com a marca no chão. Se o usuário quiser o projétil saindo antes do aviso, os tempos de reação mudam e é outra decisão.
- Cone: o portador pousa no **vértice** da cunha (de onde a varredura sai).
- "Aviso mais discreto" (D-095) não é testável aqui: só a presença e a sincronia da marca.
