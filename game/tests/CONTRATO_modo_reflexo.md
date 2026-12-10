# Contrato: modo Reflexo (desviar de habilidades)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-051** (modo dinâmico: desviar de habilidades lançadas no jogador; mede desvios, acertos e tempo de reação desde o aviso; não é "clicar quando aparece um sinal"), D-010 (dificuldade fixa por elo, números em dados), D-008 (5 minutos), D-025 (o que conta como acerto), D-032 (Flash), D-047 (menu e tela de resultado), D-002 (performance: pool, sem vazar nós).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_modo_reflexo.gd` | Dados por elo; cena e API do modo; casos determinísticos de desvio/acerto; tempo de reação com tolerância de 1 frame de física; lançamento automático no ritmo do elo; fim aos 5 min ou após N acertos; resultado; menu "Reflexo"; sem vazamento de nós. |
| `tests/reflexo/test_modo_reflexo_score.gd` | `EloScore.rate_reflexo` (função pura, monotônica, extremos) e `MatchResult.reflexo`. |

Rodar: `.\scripts\test.ps1 -Filter test_modo_reflexo` (pega os dois arquivos).

## Dados: `res://data/reflexo.tres`

Recurso com a propriedade `entries` (Array): um recurso por elo de `Rules.ELOS` (script sugerido `res://src/core/reflexo_params.gd`; o contêiner, `res://src/core/reflexo_table.gd`). Campos de cada entrada (números > 0):

| Campo | Significado |
| --- | --- |
| `elo` | id do elo (`"ferro"` … `"desafiante"`) |
| `spawn_interval` | segundos entre habilidades no lançamento automático |
| `skillshot_warn` | segundos de aviso (linha telegrafada) antes do projétil sair |
| `skillshot_speed` | m/s do projétil |
| `skillshot_width` | largura da linha (m) |
| `circle_warn` | segundos entre o aviso do círculo e a detonação |
| `circle_radius` | raio do círculo (m) |
| `dash_warn` | segundos de aviso antes do avanço sair |
| `dash_speed` | m/s do avanço |
| `dash_width` | largura do avanço (m) |
| `max_hits` | (int) acertos que encerram a partida |

Regras dos dados (testadas; os valores em si são do implementador e se balanceiam depois, D-029):
- Elo mais alto nunca é mais fácil: `spawn_interval` e os três `*_warn` não sobem; `skillshot_speed` e `dash_speed` não descem. Desafiante é estritamente mais difícil que Ferro em cada um desses campos.
- **Toda habilidade é desviável** por um jogador que reage na hora, em todo elo: `velocidade_do_jogador(elo) * skillshot_warn >= skillshot_width/2 + Player.BODY_RADIUS` (idem `dash_*`), e `velocidade * circle_warn >= circle_radius + Player.BODY_RADIUS`. A velocidade do jogador é `player_move_speed` de `res://data/elos.tres`.
- Flash sempre tira do círculo: `kit_jogavel.flash_distance > circle_radius + Player.BODY_RADIUS` em todo elo.

## Cena: `res://src/modes/reflexo/reflexo_mode.tscn`

Raiz com:
- `scenario_setup(cfg: Dictionary)` (chamado **antes** de entrar na árvore). Chaves:
  - `elo` (padrão `"bronze"`): usa `elos.tres` para o jogador e `reflexo.tres` para as habilidades.
  - `spawn`: `"auto"` (padrão; o que o menu usa) lança habilidades sozinho a cada `spawn_interval`; `"manual"` não lança nada sozinho.
  - `player_pos: [x, y, z]` (padrão origem).
  - `spawn_interval: float` — sobrescreve o dado (só testes).
  - `max_hits: int` — sobrescreve o dado (só testes).
  - `skills: [{"type", "from": [x,y,z], "to": [x,y,z], "at": segundos}]` — dispara exatamente essas habilidades, `at` segundos de jogo depois do início.
- `get_player()`: o `Player` (`res://src/core/player.gd`), configurado com o elo; os comandos são os de sempre (`command_move` = clique direito, `cast_flash` = D, `cast_q`).
- `get_params() -> Resource`: a entrada de `reflexo.tres` do elo (com os overrides de `spawn_interval`/`max_hits`, se houver).
- `fire_skill(type: String, from: Vector3, to: Vector3) -> int`: dispara agora uma habilidade e devolve o id (>= 0). Tipo desconhecido ou partida encerrada: não faz nada e devolve `-1`.
- `get_active_skills() -> Array`: os nós (Node3D) das habilidades em andamento (aviso ou trajeto), visíveis na árvore. Resolvida, sai da lista.
- `get_stats() -> Dictionary`: `fired`, `dodged`, `hit` (int), `dodge_rate` (= `dodged / (dodged + hit)`, 0 sem nenhuma), `avg_reaction_ms` (média das reações registradas; `-1` sem nenhuma).
- `get_clock()` (`MatchClock`, D-008), `get_state() -> String`: `"running"`, `"time_up"`, `"max_hits"`.
- Navegação e resultado iguais aos outros modos (`CONTRATO_menu_resultado.md`): `get_elo()`, `back_to_menu()`, Esc, `scene_requested`, `auto_navigate`, `get_result()`, `get_result_screen()`.

### Tipos de habilidade (`type`)

O jogador é um círculo de raio `Player.BODY_RADIUS` no chão (y ignorado). Aviso = o instante do `fire_skill` (ou do lançamento automático): o telegrafo aparece nesse frame.

| `type` | Geometria | Tempo | Tipo de acerto (D-025) |
| --- | --- | --- | --- |
| `"skillshot"` | linha de `from` até `to`, largura `skillshot_width` | aviso `skillshot_warn`; depois um projétil vai de `from` a `to` a `skillshot_speed` e some em `to` | `"projectile"` |
| `"circle"` | círculo de centro `to`, raio `circle_radius` (`from` é só a origem visual) | detona `circle_warn` s depois do aviso | `"ability"` |
| `"dash"` | linha de `from` até `to`, largura `dash_width` | aviso `dash_warn`; depois o avanço vai de `from` a `to` a `dash_speed` | `"ability"` |

- **Acerto**: skillshot/dash acertam se, em algum momento do trajeto, a distância entre a frente do projétil/avanço e o jogador for `<= largura/2 + BODY_RADIUS`. Varra o trecho percorrido no frame (nada de atravessar o jogador em alta velocidade). Círculo acerta se, na detonação, `distância(centro, jogador) <= circle_radius + BODY_RADIUS`.
- Cada habilidade se resolve **uma vez**: acertou (para no jogador) ou foi desviada (terminou o trajeto / detonou sem acertar).
- Acerto chama `player.take_hit(dano, origem, kind)` com `kind` da tabela (aparece no sinal `hit_taken` e no log `combat/hit_taken`). O modo não dá invulnerabilidade ao jogador.
- No lançamento automático, a habilidade **mira no jogador**: no aviso, a posição do jogador está dentro da área (linha: distância ao segmento `<= largura/2`; círculo: distância ao centro `<= circle_radius`). Os `from` vêm de pontos variados ao redor da arena e os três tipos aparecem.

### Tempo de reação

- Por habilidade desviada: tempo **de jogo** (frames de física, não relógio de parede — os testes rodam com `--fixed-fps`) entre o aviso e o **primeiro comando de movimento** do jogador emitido depois do aviso e antes da resolução: `command_move`, `cast_flash` ou `cast_q`. Tolerância testada: 1 frame de física.
- Desvio sem comando depois do aviso (ex.: já estava fora): conta como desvio, `reaction_ms = -1`, e não entra na média.
- Acerto não registra reação.

### Log (autoload `Log`)

| Evento | Dados |
| --- | --- |
| `reflexo/warn` | `id`, `type`, `from: [x, z]`, `to: [x, z]`, `warn_s` (= o `*_warn` do tipo) |
| `reflexo/dodge` | `id`, `type`, `reaction_ms` (float; `-1` sem comando) |
| `reflexo/hit` | `id`, `type`, `kind` |

### Fim da partida

- `get_clock()` chega a `Rules.MAX_MATCH_SECONDS` → estado `"time_up"`; ou `hit` chega a `max_hits` → `"max_hits"`.
- Ao fim: não lança mais nada (`fire_skill` devolve `-1`), `get_result()` = `MatchResult.reflexo(...)` e a tela `resultado.tscn` aparece como nos outros modos.
- Performance (D-002): habilidades resolvidas não deixam nós para trás (pool ou liberar); o número de nós da cena não cresce com a quantidade de habilidades já resolvidas.

## Pontuação

### `EloScore.rate_reflexo(dodged: int, hit: int, avg_reaction_ms: float) -> String` (`res://src/core/elo_score.gd`)
Devolve um elo de `Rules.ELOS`. Constantes nomeadas, sem números soltos. Regras testadas:
- Mais taxa de desvio nunca piora (mesma reação). Reação mais rápida nunca piora (mesma taxa).
- `avg_reaction_ms < 0` (sem amostra) vale como a reação mais lenta.
- Extremos: nenhum desvio (taxa 0, inclusive 0 habilidades) = `"ferro"`; 100% de desvio com reação média de 150 ms = `"desafiante"`.
- Os dois importam: 100% de desvio com 1500 ms não é Desafiante; 50% de desvio com 150 ms não é Desafiante.

### `MatchResult.reflexo(elo_played: String, state: String, dodged: int, hit: int, avg_reaction_ms: float, seconds: float) -> Dictionary` (`res://src/core/match_result.gd`)
Chaves: `mode = "reflexo"`, `elo_played`, `state`, `seconds`, `dodged`, `hit`, `dodge_rate` (0 sem habilidades), `avg_reaction_ms`, `rating = EloScore.rate_reflexo(dodged, hit, avg_reaction_ms)`.

## Menu e tela de resultado (extensão de `CONTRATO_menu_resultado.md`)
- `Flow.MODE_SCENES["reflexo"] = "res://src/modes/reflexo/reflexo_mode.tscn"`; `Flow.build_mode("reflexo", elo)` funciona.
- Menu: `select_mode("reflexo")` aceito; botão `"Reflexo"` chama `select_mode("reflexo")`; "Jogar" carrega o modo com o elo.
- Tela de resultado com `mode = "reflexo"` mostra: nome de exibição do elo, a taxa de desvio em porcentagem inteira (`75%`), e a reação média como inteiro seguido de `ms` (`240 ms` ou `240ms`). "Jogar de novo" reabre o Reflexo com o mesmo elo.
