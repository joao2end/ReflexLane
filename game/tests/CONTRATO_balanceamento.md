# Contrato: balanceamento por simulação (D-029)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo testador antes do código (D-018, D-045). O implementador não edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossível, avisa o gerente/usuário.

Decisões cobertas: D-008, D-010, D-023, D-024, D-029, D-036, D-054, D-055, D-077. **D-077 removeu o Farm**: a antiga propriedade 4 (alavancas `farm_*` em `elos.tres`, faixas de CS/min do bot de last hit, testes 4a–4d), o `FarmBot`, `run_farm` e a checagem dos limiares de CS do `EloScore` saíram. O balanceamento agora mede só o Kiting.

**Balancear = ajustar os números de `game/data/elos.tres` até `test_balanceamento.gd` passar.** O bot e o runner são instrumentos de medida: não se ajusta o bot para passar o teste; ajustam-se os dados do jogo.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/balanceamento/test_balanceamento.gd` | API do runner e dos bots; honestidade do bot (só API pública, não conhece o elo); runner síncrono, limpo, determinístico, no passo de física do jogo e dentro do orçamento de tempo; propriedades 1–3 abaixo. |

Rodar: `.\scripts\test.ps1 -Filter test_balanceamento` (a suíte inteira precisa levar menos de 15 min de tempo real; ver "Custo").

## Propriedades (o alvo do balanceamento)

Taxa de vitória = fração das partidas de Kiting vencidas (fase 5 vencida antes dos 5 min, D-008/D-024/D-054) com as sementes 1..N.

1. **O jogo sempre é vencível**: o bot perfeito (reação 0 ms, precisão 1.0) vence as 5 fases em **todos** os elos (sementes 1 e 2).
2. **Cada elo pede o reflexo do elo**: o bot com a reação típica do elo (tabela abaixo, precisão 0,9, sementes 1..10)
   - vence o **próprio** elo com taxa entre **40% e 80%** (4 a 8 de 10);
   - vence o elo **dois degraus acima** com taxa **estritamente menor** que a do próprio elo (vale de Ferro até Mestre).
3. **Dificuldade monótona**: o bot típico de Ouro (300 ms) nunca vence mais num elo acima do que no elo de baixo, de Ferro a Desafiante.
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
- `table_text(parent: Node, seeds: int, elos: PackedStringArray = Rules.ELOS) -> String`
  - roda, para cada elo pedido, o bot típico no próprio elo e dois acima e o bot perfeito, e devolve uma tabela de texto com o cabeçalho `elo | reacao_ms | vitoria_propria | vitoria_+2 | vitoria_perfeito` (D-077: sem as colunas `cs_min`/`meta_cs_min`) (uma linha por elo pedido, só os pedidos).
- Determinismo: a mesma chamada com os mesmos argumentos devolve exatamente o mesmo resultado.
- Custo (revisto com a D-077, 2026-12-10): a última medição na máquina do usuário foi **291 partidas de Kiting em 528 s** (média 1,81 s, pior 2,90 s) mais ~13 s da tabela; as 24 partidas de Farm (178 s) saíram. Limites:
  - a partida de Kiting de 5 min do bot lento em Desafiante **< 2 s**; média das partidas de Kiting da suíte **< 2,5 s**;
  - **nenhuma** partida de Farm (`run_farm` não existe mais);
  - suíte inteira **< 700 s** (~30% de folga sobre os ~540 s esperados).
  O determinismo continua: mesma chamada, mesmo resultado.

### `kiting_bot.gd` (estende `RefCounted`; `farm_bot.gd` saiu com a D-077)

- `_init(reaction_ms: float, accuracy: float, seed: int)` — exatamente esses três argumentos, nesses nomes. **O bot não conhece o elo**: a estratégia é a mesma em todos os elos e para qualquer reação.
- Propriedades `reaction_ms`, `accuracy`, `seed`; `const REACTION_JITTER: float = 0.2`.
- `step(delta: float)` — chamado pelo runner a cada passo, antes da física do modo. O runner liga o bot ao modo antes (ex.: `attach(mode)`; nome livre).
- **Reação**: o bot decide com base no que via `r` ms atrás (inimigos, projéteis, telegrafias); `r` é sorteado com um `RandomNumberGenerator` semeado por `seed`: normal com média `reaction_ms` e desvio `REACTION_JITTER * reaction_ms`, limitado a `[0,5; 1,5] × reaction_ms` (0 ms = vê o presente). A posição do próprio jogador pode ser a atual.
- **Precisão**: cada comando tem probabilidade `1 - accuracy` de se perder (clique errado: não chega ao jogador); o bot tenta de novo numa decisão seguinte. `accuracy = 1` nunca perde.
- **Só API pública do Player**: `command_move`, `command_attack`, `command_attack_move`, `stop`, e leituras (`global_position`, `attack_range`, `move_speed`, `get_enemies()`, `get_projectiles()`, `is_winding_up()`, `hp`, `is_dead()`...). Proibido (checado no código-fonte): habilidades (`cast_*`), `take_hit`, `take_damage`, `grant_invulnerability`, `reset_to`, `configure(`, `set_active`, `passive`, `Engine.time_scale`, ler `Difficulty`/`EloParams`/`elos.tres`, citar o nome de um elo, atribuir `position`/`global_position`/`transform`/`hp`/`active` de outro objeto, acessar membro privado alheio (`._algo`).
- **Kiting**: estratégia de stutter-step (atacar quando o ataque está pronto e o alvo está ao alcance, recuar/afastar entre ataques, sair da linha de telegrafias/projéteis vistos). Sem habilidades nesta versão.

### `balance_tool.gd` (estende `SceneTree`)

Ferramenta do implementador para balancear, sem script PowerShell:

```
godot --headless --path game -s res://src/sim/balance_tool.gd -- [sementes=10] [elo ...]
```

Imprime `BalanceRunner.table_text(root, sementes, elos)` e sai com código 0. Nunca abre janela (D-022).

## O que o implementador pode mudar para balancear

- Os valores de `game/data/elos.tres` (respeitando os testes de relação já travados, ex.: `tests/core/test_difficulty.gd`, `tests/kiting/test_inimigo_atirador.gd`).
- Não pode: mudar a tabela de reação, a precisão, o jitter, a faixa, as sementes, ou fazer o bot jogar diferente por elo.

## D-105

O Misto (fases altas), o Range e o Survivor ganham o Gosmento e o Atordoador. Os testes de balanceamento continuam iguais e precisam passar com eles. O `KitingBot` pode ler as ameacas novas so pela API publica (`get_goo_throws()`, `get_puddles()`, `kind` dos projeteis, `Player.is_stunned()`) e continua sem habilidades (`cast_e` proibido). Detalhes em `CONTRATO_monstros_escudo.md`.
