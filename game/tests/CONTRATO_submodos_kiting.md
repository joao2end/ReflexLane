# Contrato: submodos do Kiting - Misto, Range, Melee e Survivor (D-096)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018). Constroi sobre `CONTRATO_duracao_kiting.md` (D-094: `select_duration`/`get_duration`, `duration_s`, `MatchResult.kiting(..., duration_s)`, `KitingRun.new(elo, fase, duration_s)`), `CONTRATO_menu_resultado.md`, `CONTRATO_progressao_historico.md`, `CONTRATO_balanceamento.md` e `CONTRATO_mapa_kiting.md`. Onde este contrato nao fala, vale o que ja estava.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/submodos/test_submodos_kiting.gd` | Menu (escolha, botoes, persistencia, duracao/elo escondidos no Survivor, repasse ao Flow), `ProgressStore` (`kiting_submode`), `KitingRun.enemy_types_for_phase` por submodo (Misto identico ao de hoje), modo (so atiradores no Range, so corpo a corpo no Melee, inclusive no reinicio), `MatchResult.kiting` com `submode`, resultado/historico/"Jogar de novo"/"Proximo elo" mantendo o submodo. |
| `tests/submodos/test_survivor.gd` | Dados `data/survivor.tres` (curva monotona ate um teto, independente do elo), `KitingRun` do Survivor, modo Survivor (inimigos sem parar, fora da visao, em ponto andavel, velocidade/proporcao de atiradores/limite pela curva, sem reinicio de fase, fim so na morte), `MatchResult.survivor`, recorde no `ProgressStore`, tela de resultado e historico. |
| `tests/balanceamento/test_balanceamento_range.gd` | Bot tipico no Range: faixa 40-80% no proprio elo, +2 vence menos, escada monotona, perfeito vence no Desafiante; Misto explicito == padrao. |
| `tests/balanceamento/test_balanceamento_melee.gd` | O mesmo para o Melee. |
| `tests/_support/balanceamento_submodo.gd` | Apoio dos dois acima (nao e teste). |

## Submodos

Ids (string): `"misto"` (padrao), `"range"`, `"melee"`, `"survivor"`. Id desconhecido = ignorado (menu, store) ou `"misto"` (modo).

## API

- **Menu** (`src/ui/menu.gd`): `const SUBMODES = ["misto", "range", "melee", "survivor"]`; `select_submode(id: String)` (id fora da lista e ignorado), `get_submode() -> String` (padrao `"misto"`). Botoes `"Misto"`, `"Range"`, `"Melee"`, `"Survivor"` em um `ButtonGroup` proprio, visiveis so com o modo Kiting (invisiveis no Reflexo); o botao escolhido fica marcado. Escolher grava na hora (`ProgressStore.set_kiting_submode`); o menu ao abrir restaura `ProgressStore.new().kiting_submode()`. **Survivor**: os botoes de duracao (`"N min"`) e os botoes de elo ficam invisiveis (Survivor nao tem duracao nem elo); voltar para outro submodo mostra de novo. Escolher submodo nao muda elo, duracao nem historico.
- `start()` com Kiting passa ao `Flow.build_mode` o extra `{"submode": id}` junto com `{"duration_s": minutos * 60.0}` (Misto/Range/Melee); no Survivor passa `{"submode": "survivor"}` **sem** `duration_s`. O Reflexo nao recebe `submode`.
- **ProgressStore**: `kiting_submode() -> String` (padrao `"misto"`; ausente, corrompido, id invalido ou tipo errado = `"misto"`), `set_kiting_submode(id: String) -> bool` (false e nada muda fora da lista; grava). Chave `"kiting_submode"` no JSON. `survivor_best() -> Dictionary` = `{"seconds": float, "kills": int}` (`{"seconds": 0.0, "kills": 0}` sem recorde ou save invalido). Chave `"survivor_best"` no JSON (`{"seconds", "kills"}`). `append(resultado_survivor)` grava o registro **e** atualiza o recorde quando `seconds` e maior que o recorde (empate em segundos: vale o de mais abates). Todas as chaves (`kiting_minutes`, `kiting_submode`, `survivor_best`, `highest_elo`, `history`) sobrevivem a `append`/`unlock_elo`/`save`/`set_*`.
- **Registros sem elo**: `append` (e a leitura do arquivo em `reload`) aceita um resultado do Kiting com `submode == "survivor"` sem `"rating"` (o registro nao tem `rating`, ou tem `""`). Continua recusando resultado sem `mode` e o resultado `{"mode": "kiting"}` sem `rating` e sem submodo Survivor (teste travado do historico). `rating_indices(mode)` ignora registros sem `rating` (o grafico de evolucao do elo nao recebe partidas do Survivor). `record_match` de um Survivor nunca promove elo.
- **KitingRun**: `KitingRun.new(elo, start_phase = 1, duration_s = 300.0, submode = "misto")`; propriedade `submode`. `static enemy_types_for_phase(p: int, submode: String = "misto") -> Array[String]`: Misto = exatamente o de hoje (`RANGED_PER_PHASE` = [0, 0, 1, 1, 2], corpo a corpo primeiro), Range = n vezes `"ranged"`, Melee = n vezes `"melee"`. Survivor: `const STATE_DEAD = "dead"`; o relogio nao tem fim (`tick` nunca leva a `time_up`, `clock.elapsed` = segundos sobrevividos); `on_player_hit` conta o acerto mas **nao** reinicia a fase (sem `phase_restarted`, `phase_restarts` fica 0); `on_player_died()` termina com `"dead"` (sinal `ended("dead")` uma vez). Fora do Survivor `on_player_died` nao faz nada.
- **Modo Kiting** (`kiting_mode.gd`): `scenario_setup` aceita `"submode"` (padrao `"misto"`; invalido = `"misto"`); `get_submode() -> String`. Range/Melee/Misto: fases, duracao (D-094), elo e reinicio de fase como hoje, com os tipos de `enemy_types_for_phase(fase, submode)` (inclusive no reinicio). O resultado leva `"submode"`.
- **Modo Survivor** (mesma cena, `submode = "survivor"`):
  - Dificuldade **independente do elo**: unidades configuradas com `Difficulty.params(SurvivorParams.base_elo)` qualquer que seja o `elo` recebido; `duration_s` ignorado.
  - `get_survivor_params() -> SurvivorParams` (o recurso `res://data/survivor.tres`); `get_survivor_level() -> Dictionary` = `params.at(get_run().clock.elapsed)`; `get_kills() -> int` (inimigos mortos pela heroina).
  - Comeca sem fases; o primeiro inimigo surge ate `at(0).spawn_interval_s` segundos depois do inicio; depois, um a cada `spawn_interval_s` do nivel atual, sem parar, enquanto houver menos de `max_alive` vivos.
  - Cada inimigo surge num ponto **andavel** do mapa (`is_walkable`, dentro de `get_map_bounds()`), a uma distancia no chao da heroina **maior que o raio de visao** (`get_fog().vision_radius`, D-075/D-078) - nunca aparece dentro da visao.
  - Ao surgir, o inimigo tem `move_speed = base.enemy_move_speed * enemy_speed_mult` do nivel daquele instante (`base` = `Difficulty.params(base_elo)`).
  - Tipo: deterministico, sem sorteio. Com acumulador `a` (comeca em 0): a cada surgimento `a += shooter_share` do nivel; se `a >= 1`, surge atirador (`"ranged"`) e `a -= 1`; senao corpo a corpo. Logo, em `n` surgimentos com proporcao constante `s`, o numero de atiradores fica em `[floor(n*s) - 1, ceil(n*s) + 1]`.
  - Acerto tomado tira vida normalmente (sem reinicio de fase, sem voltar posicoes, inimigos continuam onde estao). Quando `get_player().hp <= 0`, a partida acaba: `get_run().state == "dead"`, `get_result() = MatchResult.survivor(segundos, abates)`, gravado com `ProgressStore.record_match` e tela de resultado aberta (como hoje).
  - Armas e aprimoramentos do mapa (D-093) valem em todos os submodos (ver "Pendente").
- **SurvivorParams** (`res://src/core/survivor_params.gd`, `class_name SurvivorParams`, estende `Resource`; dados em `res://data/survivor.tres`):
  - `base_elo: String` (um de `Rules.ELOS`);
  - `times: PackedFloat32Array` (segundos, comeca em 0, estritamente crescente; ultimo ponto = teto, entre 60 e 900 s);
  - `spawn_interval_s`, `enemy_speed_mult`, `shooter_share: PackedFloat32Array` e `max_alive: PackedInt32Array`, do mesmo tamanho de `times`;
  - `at(t: float) -> Dictionary` com `spawn_interval_s`, `enemy_speed_mult`, `shooter_share` (float, interpolacao linear entre pontos) e `max_alive` (int, `floor` da interpolacao); antes de 0 = primeiro ponto, depois do ultimo = ultimo ponto (teto).
  - Regras: intervalo > 0 e nao crescente; multiplicador >= 1 e nao decrescente; proporcao em [0, 1] e nao decrescente; `max_alive` >= 1 e nao decrescente; no teto, as quatro estritamente mais dificeis que em 0 (intervalo menor, mais rapidos, mais atiradores, mais vivos); proporcao no teto >= 0,25; e o corpo a corpo no teto continua mais lento que a heroina (`base.enemy_move_speed * mult_teto < base.player_move_speed`), para o kiting continuar possivel.
- **MatchResult**: `kiting(elo_played, state, phases_cleared, restarts, seconds, duration_s = 300.0, submode = "misto")` acrescenta `"submode"` (a nota nao depende do submodo). `survivor(seconds: float, kills: int) -> Dictionary` = `{"mode": "kiting", "submode": "survivor", "state": "dead", "seconds", "kills"}` **sem** `rating`, `elo_played` e `duration_s`.
- **Tela de resultado**: Survivor mostra o nome "Survivor", o tempo sobrevivido (`m:ss`, legenda com "sobreviv"), os abates (legenda "Abates") e o recorde (legenda "Recorde", `m:ss` do maior entre o recorde salvo e esta partida); "Novo recorde" quando `seconds` desta partida >= recorde salvo (e > 0). Nao mostra elo ("Seu elo", "jogado no elo") nem o botao "Proximo elo". "Jogar de novo" abre de novo o Survivor. Range/Melee: igual ao Kiting de hoje, com o nome do submodo visivel ("Range"/"Melee"); "Jogar de novo" e "Proximo elo" mantem o submodo (e a duracao, D-094).
- **Historico**: na aba Kiting, cada linha do Range/Melee mostra o nome do submodo; cada linha do Survivor mostra "Survivor", o tempo (`m:ss`) e `"N abates"` (sem elo). A aba Kiting mostra o recorde do Survivor (`m:ss`, com "Recorde") quando existe. Registro antigo sem `submode` = Misto.

## Balanceamento (Range e Melee)

`BalanceRunner.run_kiting(parent, elo, reaction_ms, accuracy, seed, submode = "misto")`: o 6o argumento vai em `scenario_setup({"elo": elo, "submode": submode})`; o resultado ganha `"submode"` (lido do modo ao fim). Sem o argumento, nada muda (os testes travados do Misto continuam iguais). O bot continua sem saber elo nem submodo.

Regras iguais as do Misto (`CONTRATO_balanceamento.md`): bot tipico vence o proprio elo em 40-80%; vence menos dois elos acima (Ferro ate Mestre); o bot tipico de Ouro nunca vence mais subindo a escada. Mais: o bot perfeito vence o Desafiante (sementes 1 e 2), e Misto explicito da exatamente o mesmo resultado que o padrao.

**Custo (decisao do testador, documentada):** para caber no tempo, cada submodo usa **5 sementes** (1..5) em vez de 10. Com 5 sementes a faixa 40-80% aceita 2, 3 ou 4 vitorias. Cerca de 130 partidas por submodo; teto de **400 s** por arquivo e media < 2,5 s por partida. Os dois arquivos rodam separados (`-Filter test_balanceamento_range`, `-Filter test_balanceamento_melee`), podendo rodar em paralelo.

**O implementador pode** ajustar dados para Range/Melee passarem (ex.: multiplicadores por submodo num recurso de dados, como `data/kiting_submodos.tres`), mas nao pode mudar os numeros do Misto (os testes travados do Misto precisam continuar verdes), a tabela de reacao, a precisao, o jitter, a faixa, as sementes nem o bot.

## Pendente

- **Coletaveis (D-093) em todos os submodos**: nao existe contrato travado dos coletaveis no `main` (nenhum `CONTRATO_` nem teste da D-093). O teste `test_coletaveis_d093_em_todos_os_submodos` fica `pending` e deve ser escrito contra a API da D-093 quando ela for travada.

## Testes travados alterados

Nenhum. A D-096 nao contradiz nenhum teste travado: o Misto e o Kiting de hoje (guardado aqui), os novos argumentos tem padrao, e a recusa de `{"mode": "kiting"}` sem `rating` continua valendo.

## D-105

Misto: fases 1-2 identicas; as fases 3-5 vem de `phase_types` (com Gosmento e Atordoador de uma fase alta em diante). Range: so inimigos de distancia (`ranged`, `goo`, `stunner`), fase 1 = um atirador. Melee igual. Survivor: `goo_share`/`stunner_share` na curva. Testes alterados e motivo em `CONTRATO_monstros_escudo.md`.
