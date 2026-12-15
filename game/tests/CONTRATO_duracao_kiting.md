# Contrato: duracao do treino do Kiting (D-094)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018). Constroi sobre `CONTRATO_menu_resultado.md`, `CONTRATO_progressao_historico.md` e `CONTRATO_kiting_farm.md`.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/core/test_elo_score_duracao.gd` | `EloScore.rate_kiting` com duracao (tabela, 5 min inalterado, proporcionalidade, bonus 0,6 x duracao); `MatchResult.kiting` registra `duration_s`; Reflexo sem `duration_s`. |
| `tests/duracao/test_duracao_kiting.gd` | `ProgressStore` (kiting_minutes), menu (escolha, persistencia, repasse), Flow/modo/`KitingRun`, fim da partida na duracao, resultado, historico, simulacao de balanceamento em 5 min. |

## API

- **Menu**: `const DURATIONS = [1, 2, 3, 5, 10]`; `select_duration(minutes: int)` (valor fora da lista e ignorado), `get_duration() -> int` (padrao 5). Botoes `"1 min"`, `"2 min"`, `"3 min"`, `"5 min"`, `"10 min"` em um `ButtonGroup` proprio, visiveis so com o modo Kiting escolhido (invisiveis no Reflexo). Escolher grava no save na hora (`ProgressStore.set_kiting_minutes`); o menu ao abrir restaura `ProgressStore.new().kiting_minutes()`. Nao mexe no elo nem no historico. `start()` com Kiting passa `{"duration_s": minutos * 60.0}` ao `Flow.build_mode` (Reflexo nao recebe).
- **ProgressStore**: `kiting_minutes() -> int` (padrao 5; arquivo ausente, corrompido, valor fora da lista ou tipo errado = 5), `set_kiting_minutes(m: int) -> bool` (false e nada muda se fora da lista; grava). Chave `"kiting_minutes"` (int) no JSON do save; `append`/`unlock_elo`/`save` a preservam, e ela nao apaga historico nem maior elo.
- **Modo Kiting**: `scenario_setup` aceita `"duration_s"` (float, padrao `Rules.MAX_MATCH_SECONDS` = 300); `get_duration_s() -> float`; `KitingRun.new(elo, start_phase, duration_s = 300.0)` cria o relogio com essa duracao (`clock.duration`); a partida acaba em `time_up` ao chegar la. O Reflexo ignora `duration_s` (continua 300).
- **MatchResult**: `kiting(elo_played, state, phases_cleared, restarts, seconds, duration_s = 300.0)`; resultado ganha `duration_s`; `rating = EloScore.rate_kiting(phases, restarts, seconds, duration_s)`. `reflexo()` sem `duration_s`. O registro do historico leva `duration_s` em `stats` (ja sai de `append`).
- **Elo (D-094, decisao do gerente)**: `rate_kiting(phases_cleared, restarts, seconds, duration_s = 300.0)`. `k_reinicios = 300 / duration_s` (reinicios por minuto); `k_fases = max(1, 300 / duration_s)` (treino curto sobe a taxa de fases, treino longo nao e penalizado); `fases' = min(fases * k_fases, 5)`; `reinicios' = reinicios * k_reinicios`; `faixa = floor(2 * fases' + eps) - floor(reinicios' + eps) / 2` (divisao inteira) `+ 1` se as 5 fases foram vencidas (valor bruto) em `seconds < min(0.6 * duration_s, 180)`; limitado a escada. Com 300 e identico a D-036. Ex.: 10 min com 5 fases e 2r reinicios == 5 min com 5 fases e r reinicios.
- **Resultado**: um bloco com valor `"N min"` e legenda "Duracao" (Kiting). **Historico**: cada linha do Kiting mostra `"N min"`; registro sem `duration_s` (saves antigos) conta como 5 min.
- **Balanceamento**: `BalanceRunner` nao muda (nao recebe `duration_s`; 5 min).
- **Jogar de novo / Proximo elo** na tela de resultado mantem a `duration_s` do resultado.
