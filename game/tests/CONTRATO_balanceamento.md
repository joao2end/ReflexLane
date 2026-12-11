# Contrato: balanceamento por simulação (D-029)

Escrito pelo testador antes do código (D-018, D-045). O implementador não edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossível, avisa o gerente/usuário.

Decisões cobertas: D-008, D-010, D-023, D-024, D-027, D-029, D-036, D-054, D-055, D-065.

**Balancear = ajustar os números de `game/data/elos.tres` até `test_balanceamento.gd` passar.** O bot e o runner são instrumentos de medida: não se ajusta o bot para passar o teste; ajustam-se os dados do jogo.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/balanceamento/test_balanceamento.gd` | API do runner e dos bots; honestidade do bot (só API pública, não conhece o elo); runner síncrono, limpo, determinístico, no passo de física do jogo e dentro do orçamento de tempo; propriedades 1–4 abaixo. |

Rodar: `.\scripts\test.ps1 -Filter test_balanceamento` (a suíte inteira precisa levar menos de 15 min de tempo real; ver "Custo").

## Propriedades (o alvo do balanceamento)

Taxa de vitória = fração das partidas de Kiting vencidas (fase 5 vencida antes dos 5 min, D-008/D-024/D-054) com as sementes 1..N.

1. **O jogo sempre é vencível**: o bot perfeito (reação 0 ms, precisão 1.0) vence as 5 fases em **todos** os elos (sementes 1 e 2).
2. **Cada elo pede o reflexo do elo**: o bot com a reação típica do elo (tabela abaixo, precisão 0,9, sementes 1..10)
   - vence o **próprio** elo com taxa entre **40% e 80%** (4 a 8 de 10);
   - vence o elo **dois degraus acima** com taxa **estritamente menor** que a do próprio elo (vale de Ferro até Mestre).
3. **Dificuldade monótona**: o bot típico de Ouro (300 ms) nunca vence mais num elo acima do que no elo de baixo, de Ferro a Desafiante.
4. **Farm como lane (D-065, D-036, D-055)**. Revisto em 2026-12-10: a lane nova (torres, duas waves, adversário) deu ~10,4–11,7 CS/min ao bot em **todos** os elos e com qualquer reação (450 ms em Ferro: 10,4; 140 ms em Desafiante: 11,8), porque nenhum número da lane dependia do elo além da provocação. A intenção continua a mesma; o teste agora exige as alavancas e mede assim:
   - **4a — alavancas por elo em `elos.tres`** (`EloParams`, grupo "Farm"; campos `float`, todos `> 0`, **nunca menores subindo de elo** (D-010), e pelo menos um dos dois novos **maior em Desafiante que em Ferro**):

     | Campo | O que faz na lane |
     | --- | --- |
     | `farm_ally_minion_damage` | dano de cada golpe dos **nossos** minions nos minions inimigos (substitui `minion_damage` de `farm_mode.tres` para o time aliado). Maior = a vida do minion inimigo passa mais rápido pela faixa "cabe no meu ataque" = janela de last hit mais curta, pede reação mais rápida. |
     | `farm_ally_tower_damage_minion` | dano do tiro da **torre aliada** nos minions inimigos (substitui `tower_damage_minion` para a torre aliada). Maior = last hit sob a torre mais difícil. |
     | `opponent_harass_damage` | já existe (provocação do adversário, D-065). |

     O lado inimigo (dano dos minions inimigos e da torre inimiga nos nossos) continua em `farm_mode.tres`. O implementador pode criar **mais** campos `farm_*` em `EloParams` se precisar (ex.: `farm_minion_max_hp`), desde que `tests/farm/` continue passando (ex.: canhão com mais vida que o minion normal).
   - **4b — a lane usa as alavancas**: no modo Farm de Ferro e de Desafiante, `spawn_minion("ally", ...)` nasce com `damage == farm_ally_minion_damage` do elo, e o 1º tiro da torre aliada num minion inimigo no alcance tira exatamente `farm_ally_tower_damage_minion` de vida.
   - **4c — faixa do bot típico**: o bot de last hit com a reação típica do elo (precisão 0,9, **sementes 1..2**) faz, em média, CS/min em `[piso D-036 do próprio elo, piso do elo dois acima)`; no topo, o teto é o **máximo de CS da lane em 5 min**, calculado de `farm_mode.tres` (hoje 10 waves × 6 + 3 canhões = 63 CS = **12,6/min**).
   - **4d — reação importa no Farm**: em Ouro, Diamante e Desafiante, o bot com **2× a reação típica** (600, 400 e 280 ms; mesma precisão, semente 1) faz pelo menos **1,0 CS/min a menos** que o típico na mesma semente.

| Elo | Faixa de CS/min do bot típico (4c) |
| --- | --- |
| Ferro | [0,0; 5,5) |
| Bronze | [5,0; 6,3) |
| Prata | [5,5; 7,0) |
| Ouro | [6,3; 7,4) |
| Platina | [7,0; 8,0) |
| Esmeralda | [7,4; 9,0) |
| Diamante | [8,0; 10,0) |
| Mestre | [9,0; 11,0) |
| Grão-Mestre | [10,0; 12,6] |
| Desafiante | [11,0; 12,6] (máximo da lane: 63 CS em 5 min) |

Como as alavancas só ficam mais duras subindo de elo, a faixa baixa de Ferro só sai se a reação pesar de verdade: com a janela de Ferro, 450 ms perde boa parte dos last hits, e com a janela (mais curta) de Desafiante, 140 ms ainda pega quase todos. É exatamente o que o treino quer medir.

Extra: em Desafiante, um bot de 1000 ms vence **menos** que o típico (a reação importa), e o perfeito vence pelo menos tanto quanto o típico.

### Tabela de reação típica (proposta do gerente, ainda não decisão do usuário)

| Elo | Reação média (ms) |
| --- | --- |
| Ferro | 450 |
| Bronze | 400 |
| Prata | 350 |
| Ouro | 300 |
| Platina | 260 |
| Esmeralda | 230 |
| Diamante | 200 |
| Mestre | 180 |
| Grão-Mestre | 160 |
| Desafiante | 140 |

Precisão típica: **0,9** em todos os elos. Variação da reação: desvio padrão de **20%** da média (`REACTION_JITTER = 0.2`). Os números da faixa (40–80%), das sementes e desta tabela estão no topo do teste e só mudam com o ok do gerente/usuário.

## API

Tudo em `res://src/sim/` (código de ferramenta, não roda no jogo normal). Nenhum número de balanceamento no código: o runner lê `Difficulty.params(elo)` (via os próprios modos) e nunca altera `elos.tres` nem os recursos carregados.

### `balance_runner.gd` (estende `RefCounted`; `BalanceRunner.new()` sem argumentos)

- `const TYPICAL_REACTION_MS: Dictionary` — a tabela acima (chaves = `Rules.ELOS`).
- `const TYPICAL_ACCURACY: float = 0.9`.
- `run_kiting(parent: Node, elo: String, reaction_ms: float, accuracy: float, seed: int) -> Dictionary`
  - instancia `res://src/modes/kiting/kiting_mode.tscn` com `scenario_setup({"elo": elo})` (fases normais, começando na 1), põe como filho de `parent`, cria um `KitingBot.new(reaction_ms, accuracy, seed)` e simula **de forma síncrona** (sem `await`, sem esperar frames) até a partida acabar (vitória ou tempo esgotado);
  - passo fixo `delta = 1.0 / Engine.physics_ticks_per_second` (o mesmo do jogo; nada de passo grosso); a cada passo: `bot.step(delta)` e depois a física do modo e de todos os nós dele (modo, jogador, inimigos, projéteis). Dica: `propagate_call("_physics_process")` falha quando um acerto reinicia a fase (o modo remove filhos durante a chamada); percorra uma cópia da lista de nós. Os nós do modo não podem rodar a física de novo pelo motor (ex.: `process_mode = DISABLED` enquanto o runner dirige o passo);
  - antes de voltar, **remove o modo de `parent`** e libera; não deixa `Engine.time_scale` alterado;
  - devolve `{"won": bool, "phase": int, "restarts": int, "hits": int, "seconds": float, "steps": int}`: `phase` = fase em que terminou (1–5; vitória ⇒ 5), `seconds` = `KitingRun.clock.elapsed` (≤ 300), `steps` = passos simulados (`seconds ≈ steps / physics_ticks_per_second`).
- `run_farm(parent: Node, elo: String, reaction_ms: float, accuracy: float, seed: int) -> Dictionary`
  - mesmo esquema com `res://src/modes/farm/farm_mode.tscn` (`scenario_setup({"elo": elo})`) e `FarmBot.new(reaction_ms, accuracy, seed)`, até o fim dos 5 min;
  - devolve `{"cs": int, "cs_per_min": float, "seconds": float, "steps": int}` com `cs_per_min = cs / (seconds / 60)`.
- `table_text(parent: Node, seeds: int, elos: PackedStringArray = Rules.ELOS) -> String`
  - roda, para cada elo pedido, o bot típico no próprio elo e dois acima, o bot perfeito e o Farm, e devolve uma tabela de texto com o cabeçalho `elo | reacao_ms | vitoria_propria | vitoria_+2 | vitoria_perfeito | cs_min | meta_cs_min` (uma linha por elo pedido, só os pedidos).
- Determinismo: a mesma chamada com os mesmos argumentos devolve exatamente o mesmo resultado.
- Custo (revisto em 2026-12-10, medido rodando esta suíte pelo GUT na máquina do usuário, com outros Godot headless em paralelo): **291 partidas de Kiting em 528 s** (média 1,81 s, pior 2,90 s) e **24 de Farm em 178 s** (média 7,4 s, pior 8,4 s; são 5 min de física de verdade na lane do D-065, com duas waves, torres e adversário); total **719 s**. O limite antigo de 120 s para a suíte era impossível. Limites atuais:
  - a partida de Kiting de 5 min do bot lento em Desafiante **< 2 s**; média das partidas de Kiting da suíte **< 2,5 s**;
  - toda partida de Farm **< 12 s** (inclusive a mais lenta da suíte);
  - no máximo **26** partidas de Farm pelo runner na suíte (2 sementes × 10 elos + 3 bots lentos + 1 de determinismo = 24, folga de 2); o determinismo compara a partida em cache com uma rodada de novo;
  - suíte inteira **< 900 s** (15 min; ~25% de folga sobre os 719 s medidos). O número de partidas de Kiting vem das sementes fixas do D-055 e não muda aqui; o Farm caiu de 3 para 2 sementes (cada partida já soma ~50–60 last hits).
  O determinismo continua: mesma chamada, mesmo resultado.

### `kiting_bot.gd` e `farm_bot.gd` (estendem `RefCounted`)

- `_init(reaction_ms: float, accuracy: float, seed: int)` — exatamente esses três argumentos, nesses nomes. **O bot não conhece o elo**: a estratégia é a mesma em todos os elos e para qualquer reação.
- Propriedades `reaction_ms`, `accuracy`, `seed`; `const REACTION_JITTER: float = 0.2`.
- `step(delta: float)` — chamado pelo runner a cada passo, antes da física do modo. O runner liga o bot ao modo antes (ex.: `attach(mode)`; nome livre).
- **Reação**: o bot decide com base no que via `r` ms atrás (inimigos, projéteis, telegrafias, vida dos minions); `r` é sorteado com um `RandomNumberGenerator` semeado por `seed`: normal com média `reaction_ms` e desvio `REACTION_JITTER * reaction_ms`, limitado a `[0,5; 1,5] × reaction_ms` (0 ms = vê o presente). A posição do próprio jogador pode ser a atual.
- **Precisão**: cada comando tem probabilidade `1 - accuracy` de se perder (clique errado: não chega ao jogador); o bot tenta de novo numa decisão seguinte. `accuracy = 1` nunca perde.
- **Só API pública do Player**: `command_move`, `command_attack`, `command_attack_move`, `stop`, e leituras (`global_position`, `attack_range`, `move_speed`, `get_enemies()`, `get_projectiles()`, `is_winding_up()`, `hp`, `is_dead()`, `get_minions()`...). Proibido (checado no código-fonte): habilidades (`cast_*`), `take_hit`, `take_damage`, `grant_invulnerability`, `reset_to`, `configure(`, `set_active`, `passive`, `Engine.time_scale`, ler `Difficulty`/`EloParams`/`elos.tres`, citar o nome de um elo, atribuir `position`/`global_position`/`transform`/`hp`/`active` de outro objeto, acessar membro privado alheio (`._algo`).
- **Kiting**: estratégia de stutter-step (atacar quando o ataque está pronto e o alvo está ao alcance, recuar/afastar entre ataques, sair da linha de telegrafias/projéteis vistos). Sem habilidades nesta versão.
- **Farm**: só dá o último golpe: ataca um minion quando, pelo que vê, a vida dele cabe no dano do ataque do jogador; fora isso, se posiciona ao alcance da wave.

### `balance_tool.gd` (estende `SceneTree`)

Ferramenta do implementador para balancear, sem script PowerShell:

```
godot --headless --path game -s res://src/sim/balance_tool.gd -- [sementes=10] [elo ...]
```

Imprime `BalanceRunner.table_text(root, sementes, elos)` e sai com código 0. Nunca abre janela (D-022).

## O que o implementador pode mudar para balancear

- Os valores de `game/data/elos.tres` (respeitando os testes de relação já travados, ex.: `tests/core/test_difficulty.gd`, `tests/kiting/test_inimigo_atirador.gd`).
- Farm: **obrigatório** criar em `elo_params.gd` e preencher em `elos.tres` (os 10 elos) `farm_ally_minion_damage` e `farm_ally_tower_damage_minion`, e fazer a lane (`farm_mode.gd`) usá-los no lugar de `minion_damage` (só nos minions aliados) e `tower_damage_minion` (só na torre aliada). Pode criar outros campos `farm_*` e ajustar `opponent_harass_damage`, sem quebrar `tests/farm/` e sem contrariar D-007/D-027/D-065. O Controle de Wave (`wave_mode.tres`) não muda.
- Não pode: mudar a tabela de reação, a precisão, o jitter, a faixa, as sementes, ou fazer o bot jogar diferente por elo.
