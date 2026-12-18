# Contrato: isolamento entre partidas do balanceamento (D-147)

Escrito pelo agente **testador** (D-018, D-045). Base: branch `d138/formacoes` 863d7ea. Só testes; nenhum código de jogo nem dado foi mexido. O implementador não edita o teste; se ele contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Motivo: o implementador viu o resultado de um nível nas suítes de balanceamento mudar sem mudar os dados daquele nível (Misto Difícil e Range Expert depois de reajustar só o Fácil) e suspeitou de estado que vaza entre partidas no mesmo processo (autoload `MusicDirector`, `LightField._current`, cache LRU do `WorldGenerator`, outras `static var`/autoloads, RNG global). O "mesma semente, mesmo resultado" das suítes só compara duas partidas iguais seguidas e não pega isso.

## Teste

`tests/balanceamento/test_isolamento_partidas_d147.gd` (`.\scripts\test.ps1 -Filter test_isolamento_partidas_d147`, ~50 s, teto 120 s).

Usa o mesmo harness das suítes: `BalanceRunner.run_kiting(parent, level, reaction_ms, accuracy, seed, submode)` com o `KitingBot`. Resumo de uma partida (todos os campos comparados exatos, a simulação é determinística pela semente):

| Campo | Fonte |
| --- | --- |
| `won`, `phase`, `restarts`, `hits`, `steps`, `kills`, `map_seed` | resultado de `run_kiting` |
| `seconds` | `run.clock.elapsed` (6 casas) |
| `hp_final`, `player_pos` | `get_player()` do modo no `tree_exiting` do modo (fim da partida) |

| Teste | O que exige |
| --- | --- |
| `test_partida_repetida_depois_de_outras_da_o_mesmo_resumo` | Primeiro do arquivo (processo limpo quando roda sozinho). Partidas-alvo X: **Misto Difícil** (200 ms, 90%, semente 1), **Melee Médio** (300 ms, 90%, semente 2), **Range Expert** (140 ms, 90%, semente 3). Depois 5 partidas diferentes (Range Fácil, Misto Expert com robô perfeito derrubando os chefes, Survivor Médio, Melee Difícil, Misto Fácil; sementes 3–7, os dois mundos). Depois as X de novo, em ordem inversa: resumo idêntico ao da 1ª vez. |
| `test_partida_nao_depende_do_rng_global_nem_da_funcao_de_teste` | Misto Difícil semente 1 de novo, em outra função de teste (o GUT roda quadros do motor entre testes, com os autoloads processando) e com outra semente do RNG global (`seed()` 12345 → 987654321): resumo idêntico ao da 1ª vez. |
| `test_estado_global_reiniciado_no_inicio_de_cada_partida` | Observáveis dos suspeitos, numa partida jogada depois de outra. Uma sonda (nó filho do modo, passo de física depois do modo) lê no 1º passo: `MusicDirector` sem playlist, grade no bpm de `musica.tres` sem deslocamento, `get_match_time()` e `get_grid_time()` = tempo da partida (nada herdado da anterior); `LightField.current()` é a `get_light_field()` desta partida; depois da partida nenhuma `LightField` instalada. O mundo do cache do `WorldGenerator` (semente de mundo da partida 1) tem o mesmo resumo (itens, obstáculos, travessias, bloqueios, `is_walkable` e `find_path` numa grade de pontos) antes e depois das partidas. Não diz como isolar. |
| `test_orcamento_do_arquivo` | Soma das partidas do arquivo < 120 s. |

## Resultado hoje (863d7ea)

**Verde, não vermelho.** O vazamento não se reproduz: as 3 partidas-alvo deram resumo idêntico (todos os 10 campos) antes e depois das outras 5, em outra função de teste e com outra semente global; os suspeitos estão limpos no início de cada partida. Uma sondagem maior (descartada, não commitada) também ficou igual: Misto Difícil e Range Expert sementes 1–8, depois Misto Fácil e Range Fácil 1–8, depois as 16 de novo e Misto Difícil 1–8 numa segunda função de teste — 56 partidas, nenhuma diferença.

Leitura: a mudança observada no Misto Difícil e no Range Expert não vem de ordem de partidas dentro do runner. O commit 863d7ea mexeu também em dados desses níveis (`formacoes.tres`: `submode_tuning` Misto Difícil `ranged_stagger_s` 2,0 e Range Expert `ranged_stagger_s` 4,0), e `kiting_formation.gd` cai para os números do Fácil (`Difficulty.DEFAULT_LEVEL`) quando uma formação não tem `level_mult` do nível. Estado deixado por outros arquivos de teste (playlist/relógio do `MusicDirector` em `tests/som/`) não é coberto aqui: este arquivo roda sozinho.

O teste fica como guarda de regressão: se algum estado passar a vazar entre partidas, ele fica vermelho e diz qual campo mudou e em qual partida.
