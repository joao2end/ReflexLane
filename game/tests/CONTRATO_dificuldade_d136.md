# Contrato: dificuldade por nível no lugar dos elos (D-136)

Escrito pelo agente **testador** antes do código (D-018). Base: `main` 36eda2a (depois do chefe D-134). Substitui, no que contradiz, as partes de elo de `CONTRATO_menu_resultado.md`, `CONTRATO_progressao_historico.md`, `CONTRATO_balanceamento.md`, `CONTRATO_submodos_kiting.md` e `CONTRATO_duracao_kiting.md`.

## Decisões deste contrato (o usuário pode reverter)

1. **Ids dos níveis** (estáveis, sem acento, usados em save, código e dados): `facil`, `medio`, `dificil`, `expert`. Nomes na tela: **Fácil, Médio, Difícil, Expert**.
2. **Números idênticos**: cada nível usa uma linha de `game/data/elos.tres`: Fácil = bronze, Médio = ouro, Difícil = diamante, Expert = desafiante (incluindo os campos do chefe D-134 e `show_range_markers`: só o Expert esconde os marcadores). Nos submodos Range/Melee valem os multiplicadores da mesma coluna de `kiting_submodos.tres`. Fixture dourada: `tests/_support/niveis_d136.gd` (copiada dos `.tres` de hoje).
3. **`elos.tres` e `Rules.ELOS` ficam**, como *tabela de calibração interna* (10 linhas; os multiplicadores dos submodos são indexados por ela, e testes de arsenal/chefe/monstros ainda leem as linhas). Nada disso aparece para o jogador. A chave `"elo"` do `scenario_setup` continua aceita só para harness e testes antigos (escolhe a linha de calibração; `get_level()` devolve o nível equivalente). **`"level"` vence `"elo"`.**
4. **Mapeamento dos 10 elos antigos → nível** (histórico antigo, registro com `elo_played`): ferro, bronze, prata → `facil`; ouro, platina → `medio`; esmeralda, diamante, mestre → `dificil`; grao_mestre, desafiante → `expert`. Elo desconhecido → `""`.
5. **Nível padrão do menu**: `facil` (era bronze). Sem progressão: o menu lembra a última escolha no save (`kiting_level`), como a duração e o submodo. O `highest_elo` de um save antigo é lido e ignorado (não pula o menu para nível nenhum) e não é mais gravado.
6. **O resultado deixa de ter nota**: sai `rating`, sai `elo_played`, entra `level_played`. Some o botão "Próximo elo", a promoção (D-054), o `EloScore` e o gráfico "Evolução da nota" do histórico (`historico_chart.gd` removido; a lista das últimas partidas fica).
7. **Survivor**: continua independente do nível (D-096), sem seletor de nível no menu; `survivor.tres` troca `base_elo = "ouro"` por `base_level = "medio"` (mesmos números). O resultado e a linha de histórico do Survivor não têm nível. HUD do Survivor continua sem nível.
8. Histórico antigo mostra o nível equivalente; registros antigos **não são reescritos** no arquivo (ficam com `elo_played`/`rating`).

## API exigida (nomes que os testes usam)

### Dados
- `res://src/core/difficulty_level.gd`: `class_name DifficultyLevel extends Resource` com `@export id: String`, `display_name: String`, `source_elo: String` (linha de `elos.tres`).
- `res://src/core/difficulty_levels.gd`: `class_name DifficultyLevels extends Resource` com `@export entries: Array[DifficultyLevel]`.
- `res://data/dificuldades.tres` (4 entradas, nesta ordem: facil, medio, dificil, expert).
- `survivor.tres` / `SurvivorParams`: `base_level` (no lugar de `base_elo`).

### `Difficulty` (todas `static`)
- `const DEFAULT_LEVEL = "facil"`; `levels() -> PackedStringArray`; `has_level(id) -> bool`; `level_index(id) -> int` (-1 se não é nível); `level_name(id) -> String` ("" se desconhecido); `source_elo(level) -> String`; `level_params(level) -> EloParams` (null se desconhecido; o mesmo recurso da linha de origem); `level_of_elo(elo) -> String` (mapeamento acima; "" se desconhecido).
- `Difficulty.params(elo)` continua (linhas de calibração). Nome de elo **não** é nível: `has_level("bronze") == false`.
- `KitingSubmodes.level_params(level, submode) -> EloParams` (Misto = o nível puro; Range/Melee = nível × multiplicador da coluna do elo de origem; null para nível desconhecido). `KitingSubmodes.params(elo, submode)` continua.

### `MatchResult` / `ProgressStore` / `Flow`
- `MatchResult.kiting(level, state, phases_cleared, restarts, seconds, duration_s = Rules.MAX_MATCH_SECONDS, submode = "misto")` → `{"mode", "submode", "level_played", "seconds", "duration_s", "state", "phases_cleared", "restarts"}` (sem `rating`, sem `elo_played`). `MatchResult.survivor(...)` igual a hoje. `EloScore.KITING_BASE_SECONDS` some: use `Rules.MAX_MATCH_SECONDS`.
- `ProgressStore`: `kiting_level() -> String` (padrão `facil`; valor inválido no arquivo = padrão), `set_kiting_level(id) -> bool` (false e nada muda se não é nível; chave `kiting_level` no JSON), `level_of(rec: Dictionary) -> String` (`level_played` válido; senão `Difficulty.level_of_elo(elo_played)`; Survivor/sem dado = ""). Removidos: `highest_elo`, `unlock_elo`, `next_elo`, `rating_indices`. `RECORD_KEYS = ["mode", "level_played"]`. `record_match(result)` só grava o histórico.
- Validade de um registro/resultado: tem `mode` **e** (`level_played` **ou** `rating` antigo **ou** é Survivor). `{"mode":"kiting"}` sozinho e `{"level_played":"medio"}` sem modo são recusados; registros antigos com `rating` continuam válidos (inclusive os do Reflexo removido).
- `Flow.level_name(level) -> String` (no lugar de `elo_name`); `Flow.ELO_NAMES` sai. `Flow.build_mode(mode, level, extra)` passa `{"level": level}` ao `scenario_setup`.

### Telas
- **Menu**: `select_level(id)` / `get_level()` (no lugar de `select_elo`/`get_elo`); id inválido (inclusive nome de elo) é ignorado; 4 botões com os nomes acima; título da seção "Dificuldade"; nenhum nome de elo nem a palavra "elo" no texto visível; a seção some no Survivor (como hoje). Abre em `kiting_level()` do save. Escolher grava `kiting_level`.
- **Resultado** (`resultado.gd`): `get_level()` = nível jogado; sem `get_rating`, `get_next_elo`, `next_elo`; só os botões "Jogar de novo" e "Menu"; mostra "Dificuldade ..." (nome do nível) no lugar de "jogado no elo X" e **sem** o bloco "Seu elo". Mantém título (Vitória!...), fases, reinícios, duração, tempo. "Jogar de novo" repete modo, **nível**, duração e submodo.
- **Histórico**: sem gráfico e sem `get_series()`; a linha mostra o submodo/estatísticas e "jogado em <nível>" (nível equivalente para registros antigos); o texto da coluna da nota (antes o nome do elo) deixa de existir. Nenhum nome de elo.
- **Modo Kiting**: `scenario_setup {"level": id}` (padrão `facil`; inválido → `facil`), `get_level()` (no lugar de `get_elo()`), `get_params()` = números do nível (× submodo). `KitingRun.level` no lugar de `KitingRun.elo` (o 1º argumento de `KitingRun.new` é o id do nível). Log `kiting/started` leva `level`.
- **HUD do topo** (`_update_hud`): onde havia o elo, mostra o nome do nível ("Kiting  Médio  |  Fase 1/5  |  Acertos 0 ..."). Survivor sem nível. Aviso da pausa (`pause_menu.gd` `TEXT_CONFIRM_BODY`) sem a palavra "elo" (ex.: "A partida será abandonada e não conta para o histórico.").

### `BalanceRunner` / ferramenta
- `const LEVEL_REACTION_MS = {facil: 400, medio: 300, dificil: 200, expert: 140}` (= elos de origem) e `TYPICAL_ACCURACY`. `TYPICAL_REACTION_MS` (por linha de calibração) continua para os testes de arsenal/chefe/monstros.
- `run_kiting(parent, level, reaction_ms, accuracy, seed, submode = "misto")` (o 2º argumento se chama `level`; aceita também ids de linha de calibração, que testes de arsenal ainda usam); `HARDER_STEPS = 1`; `table_text(parent, seeds, levels = Difficulty.levels())` com colunas `nivel | reacao_ms | vitoria_propria | vitoria_+1 | vitoria_perfeito`. `balance_tool.gd` recebe níveis. O bot não cita nenhum nível nem elo.

## Testes novos / reescritos

| Arquivo | O que cobre |
| --- | --- |
| `tests/core/test_dificuldade_d136.gd` (novo) | dados, API de `Difficulty`/`KitingSubmodes`, números = fixture dourada, mapeamento dos 10 elos, Survivor `base_level` |
| `tests/progressao/test_progresso_nivel_d136.gd` (novo) | `MatchResult`, save (`kiting_level`, `level_of`, save antigo), `Flow`, modo (`level`/`elo` legado), HUD, pausa, menu |
| `tests/guardrails/test_remocao_elos_d136.gd` (novo) | `EloScore`/gráfico removidos, UI sem `Rules.ELOS`/`elo_name`/..., `elos.tres` continua com 10 linhas, `KitingRun.level` |
| `tests/progressao/test_historico.gd` (reescrito) | store e tela de histórico sem nota; save antigo exibido como nível |
| `tests/ui/test_menu.gd`, `tests/ui/test_resultado.gd` (reescritos) | menu por nível, resultado sem elo |
| `tests/balanceamento/test_balanceamento.gd` (Misto), `test_balanceamento_range.gd`, `test_balanceamento_melee.gd`, `tests/_support/balanceamento_submodo.gd`, `test_balanceamento_chefe.gd`, `test_balanceamento_mundo_aberto.gd` (reescritos) | 4 níveis: bot perfeito vence os 4 (Misto) / o Expert (Range, Melee, chefe), bot típico do nível vence o próprio nível em 40-80%, vence menos o nível acima, escada monótona com o bot do Médio |
| ajustes de API em `test_submodos_kiting`, `test_survivor`, `test_chefe_survivor_d134`, `test_duracao_kiting`, `test_montagem`, `test_missoes_progresso`, `test_remocao_d077`, `test_ui_escala`, `test_pausa_esc`, `_support/progress_test.gd` | `get_level`/`select_level`/`level_played`, sem `highest_elo`/`unlock_elo`/`rating_indices`/`next_elo` |

**Orçamento de tempo:** as suítes de balanceamento passam de 10 elos para 4 níveis (menos partidas que hoje); os tetos de tempo (`MATCH_WALL_SECONDS_MAX`, médias, `SUITE_WALL_SECONDS_MAX`) ficam iguais.

## Testes obsoletos removidos (contradizem a D-136)

- `tests/core/test_elo_score_duracao.gd` e `tests/core/test_elo_score_tabela.gd` (nota de elo por fases/reinícios/tempo; o `EloScore` sai).
- `tests/progressao/test_progressao.gd` (promoção por elo, "Próximo elo", `highest_elo` no menu, D-054).
- Trechos removidos dentro de outros testes: gráfico/`get_series`/`rating_indices` do histórico, `highest_elo`/`unlock_elo` do save, `EloScore.rate_kiting` em `test_remocao_d077` e `test_resultado`, nome "Grão-Mestre" na tela.
- Mantidos sem mudança (calibração interna): `tests/core/test_difficulty.gd`, `tests/guardrails/test_decisoes.gd`, testes de arsenal e de chefe que leem as linhas de `elos.tres` por `Rules.ELOS`.

## Para o implementador

- Os testes `test_survivor.gd` e `test_chefe_survivor_d134.gd` chamam `Difficulty.level_params(...)` direto e só compilam depois da API existir.
- Também ainda a limpar fora de `game/tests/`: `harness/scenes/historico_preview.gd`, `harness/scenes/d125_ciclo.gd`, `src/sim/balance_tool.gd`, docs (`docs/design.md`) e os textos "elo" em comentários.
- Riscos de balanceamento: com 5 sementes (Range/Melee), "o nível acima vence menos" é estrito; se o ruído empatar, reajuste os dados da linha de origem, não o teste.
- Testes de arsenal (`test_montagem`, `test_missoes_progresso` etc.) já estavam vermelhos na base por falta da D-116; aqui só foram atualizados para a nova API.

## Emendas (pedido do gerente, depois do implementador)

- **Histórico sem `get_series()`**: `test_remocao_d077` e `test_survivor` não exigem mais `get_series`; conferem as linhas de `get_entries()` e o texto.
- **Save antigo na `test_remocao_d077`**: o nível vem de `elo_played` (prata = Fácil), não de `rating`.
- **Melee Difícil e Expert reajustáveis**: no Melee, `enemy_move_speed`, `enemy_attack_windup` e `enemy_attack_cooldown` das colunas Difícil (diamante) e Expert (desafiante) deixam de ser travados na fixture; o teste exige só a ordem: velocidade do inimigo Expert >= Difícil e windup Expert <= Difícil. O resto (inclusive `player_move_speed` do Melee e tudo de Range/Misto) segue travado.
- **Balanceamento de Range/Melee com 8 sementes** (antes 5; faixa de 40-80% = 4 a 6 vitórias). Orçamento de arquivo continua 400 s.

- **Ajuste pelo relevo da D-117 (commit 46f8925)**: a fixture dourada `niveis_d136.gd` acompanha os dados rebalanceados (Expert `enemy_move_speed` 3.75; Range `ranged_attack_cooldown` Fácil 1.47 e Médio 1.5675; Melee Fácil `enemy_move_speed` 1.7803 e `enemy_attack_windup` 1.2748; Melee Difícil 1.575 e 1.4379). Motivo: ajuste pelo relevo da D-117, aprovado pela gerência. O Melee Expert `enemy_move_speed` fica em 1.4386 (a mudança para 1.1509 não foi aceita).
## Emenda D-147 (gerente, com as formações da D-138)

- **Fácil reajustável por submodo**: os números do Fácil (linha do nível e multiplicadores de Range/Melee da coluna dele) saem da fixture dourada. Em `test_dificuldade_d136.gd`, o Fácil é pulado em `test_numeros_dos_niveis_iguais_aos_da_fixture_dourada`, `test_nivel_igual_a_linha_de_calibracao_em_todos_os_campos`, `test_numeros_do_chefe_por_nivel_vem_dos_dados` e nos multiplicadores de `test_submodos_aplicam_os_multiplicadores_do_elo_de_origem` (o Misto continua = nível puro em todos os níveis; `source_elo` do Fácil continua `bronze`).
- Novo `test_facil_mais_facil_que_medio_em_todo_submodo` (Misto, Range, Melee, números de `KitingSubmodes.level_params`):
  - nunca mais difícil que o Médio: `player_max_hp`, `player_attack_damage`, `player_attack_range`, `enemy_attack_cooldown` (Fácil ≥ Médio); `enemy_max_hp`, `enemy_attack_damage`, `boss_hp_mult`, `boss_speed_mult` (Fácil ≤ Médio); `boss_windup_mult` (Fácil ≥ Médio);
  - estritamente mais fácil: `player_max_hp` (>) e `enemy_attack_damage` (<);
  - `enemy_move_speed < player_move_speed` (D-055) e marcadores de alcance visíveis (D-011);
  - limites sensatos: todo número da fixture e dos multiplicadores > 0 e entre 0,5× e 2× o mesmo número do Médio no mesmo submodo.
- Continua valendo `test_inimigos_nunca_ficam_mais_fracos_subindo_de_nivel` (ordem entre os 4 níveis). Médio, Difícil e Expert seguem travados (Melee Difícil/Expert com a emenda acima).
- **Orçamento de tempo** das suítes de balanceamento: média por partida 2,5 → 3,0 s (`KITING_MEAN_WALL_SECONDS_MAX` em `test_balanceamento.gd`, `MEAN_WALL_SECONDS_MAX` em `_support/balanceamento_submodo.gd`, `test_balanceamento_chefe.gd`, `test_balanceamento_formacoes_d138.gd`) e partida única 2,0 → 2,4 s (`MATCH_WALL_SECONDS_MAX`). `SUITE_WALL_SECONDS_MAX` (700 s) e `FILE_WALL_SECONDS_MAX` (400 s) não mudam.

## Emenda D-147, todos os níveis (gerente, 2026-12-18)

Com as formações da D-138, o Melee ficou fácil demais em todos os níveis (robô vence 88–100%), o Misto Médio difícil (30%) e o Range Difícil difícil (13%). Os números da D-136 passam a ser reajustáveis em **todos** os níveis (Fácil, Médio, Difícil, Expert) e submodos (Misto, Range, Melee), contanto que a ordem Fácil < Médio < Difícil < Expert se mantenha. Substitui as travas de valor das emendas anteriores (Melee Difícil/Expert, relevo da D-117, Fácil da D-147).

- **Deixa de ser travado**: os valores exatos dos níveis e dos multiplicadores de Range/Melee (`test_numeros_dos_niveis_iguais_aos_da_fixture_dourada`, `test_submodos_aplicam_os_multiplicadores_do_elo_de_origem` na parte dos multiplicadores, `test_numeros_do_chefe_por_nivel_vem_dos_dados`) e a igualdade campo a campo entre o nível e a linha de calibração (`test_nivel_igual_a_linha_de_calibracao_em_todos_os_campos`). `tests/_support/niveis_d136.gd` vira **referência** (números de c4e255a), não trava.
- **Travas estruturais que ficam**: ids, nomes na tela e ordem dos níveis; `source_elo` (bronze, ouro, diamante, desafiante) e `Difficulty.params(<elo de origem>)` existindo; todos os campos da referência existem em `level_params`; Misto = nível puro; `level_params` de Range/Melee existe; nome de elo não é nível; mapeamento dos 10 elos; Survivor `base_level = medio`.
- **`test_nivel_acima_nunca_mais_facil_em_todo_submodo`** (pares Fácil→Médio, Médio→Difícil, Difícil→Expert, em Misto, Range e Melee, números de `KitingSubmodes.level_params`):
  - não sobem no nível acima: `player_max_hp`, `player_attack_damage`, `player_attack_range`; `enemy_attack_cooldown`, `enemy_attack_windup`, `ranged_attack_cooldown`, `ranged_windup`, `goo_attack_cooldown`, `goo_windup`, `stun_attack_cooldown`, `stun_windup`; `boss_windup_mult`;
  - não descem no nível acima: `enemy_max_hp`, `enemy_attack_damage`, `enemy_move_speed`, `boss_hp_mult`, `boss_speed_mult`;
  - estritamente mais difícil em pelo menos um campo central (`player_max_hp`, `player_attack_damage`, `enemy_max_hp`, `enemy_attack_damage`, `enemy_move_speed`, `enemy_attack_cooldown`);
  - **exceções conhecidas** nos dados de hoje (`ORDER_EXCEPTIONS`, só a ordem é relaxada, os limites valem): Range `ranged_attack_cooldown` Médio (2,665) > Fácil (2,646); Range `goo_attack_cooldown` e `stun_attack_cooldown` Expert (1,80 e 2,10) > Difícil (1,358 e 1,533); Melee `enemy_attack_windup` Difícil (0,359) > Médio (0,246). O reajuste deve corrigi-las; o testador tira cada uma da lista quando os dados estiverem na ordem.
- **`test_niveis_escapaveis_e_com_numeros_sensatos`**: em todo nível e submodo, `enemy_move_speed < player_move_speed` (D-055) e cada número > 0 e entre 0,5× e 2× o valor de referência do mesmo nível e submodo.
- **`test_marcadores_de_alcance_so_somem_no_expert`** agora em todos os submodos (D-011).
- **Não mudam**: `test_inimigos_nunca_ficam_mais_fracos_subindo_de_nivel` (Misto), as faixas de 40–80% e as checagens de monotonia das suítes de balanceamento, `tests/core/test_difficulty.gd` e `tests/kiting/test_chefe_d134.gd` (nenhum dos dois trava valor exato de nível). Atenção para o reajuste: `test_difficulty` exige ordem nas 10 linhas de `elos.tres`, então mexer na linha de um nível (Misto) a prende entre as linhas vizinhas (ex.: ouro entre prata e platina); e `test_chefe_d134` exige `boss_hp_mult` 4–6, `boss_speed_mult` 1,15–1,35 e `boss_windup_mult` 0,7–0,95 em toda linha e submodo, e hoje todos os níveis estão na borda fácil (4,0; 1,15; 0,95), então o chefe só pode ficar mais difícil.
