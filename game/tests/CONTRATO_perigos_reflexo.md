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

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_perigos_escapaveis.gd` | Tipo registrado sem regra falha; regra de escape para círculo, skillshot, avanço e todo tipo registrado em todos os elos; robô com a reação do elo escapa do pior caso (círculo, skillshot, avanço) em ferro, ouro e desafiante. |
| `tests/reflexo/test_perigo_bolha.gd` | Dados da bolha; registro e regra de escape; warn + visual translúcido + trajeto; parado = acerto `ability` + lentidão medida andando; lentidão passa; não acumula; escudo bloqueia sem lentidão; sair do caminho = desvio sem lentidão; bolha longe só resolve em `to`; robô escapa (ferro, desafiante); pool; sorteio automático com bolha sempre e mirando no jogador; determinismo com seed. |
| `tests/_support/perigos_reflexo.gd` | Tabela de reação (D-055), `RULES` por tipo e cálculo da regra (apoio, não é teste). |

`tests/reflexo/test_modo_reflexo.gd` (`test_auto_mira_no_jogador_e_varia_os_tipos`) aceita o tipo `bolha` no lançamento automático.

Rodar: `.\scripts\test.ps1 -Filter test_perigo` (pega os dois arquivos).
