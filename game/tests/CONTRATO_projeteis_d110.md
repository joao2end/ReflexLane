# Contrato: projeteis do Reflexo um tipo de cada vez, sem sobrecarregar a estrada (D-110)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-110** (refina D-109 e D-095). Vale **so no Reflexo com a estrada `"auto"` e as levas ligadas** (o padrao do jogo). Com `"waves": false`, `"manual"` ou `"off"` nada muda (agenda continua, saco embaralhado da D-064). Continuam valendo: D-109 (levas, respiro, perigos a partir da leva 3), D-095 (lancadores), D-088 item 5 (sem empilhar), D-080 (batida), D-055/D-064 (escapavel), D-002 (sem alocacao), D-021 (log).

## Medida de hoje (main com "Registra D-110", seed fixa, jogador parado, levas ligadas)

| elo / seed | leva 3 | levas 4-6 |
| --- | --- | --- |
| ouro / 7 | 21 disparos, **9 tipos**, **13 no ar**, um a cada **0,10 s** nos primeiros 1,7 s, 7 pares do mesmo tipo a < 1,2 s | 7-9 disparos, 6-8 tipos, 3-4 no ar, comeco da leva com 3-4 disparos a 0,1 s |
| desafiante / 7 | 48 disparos, 9 tipos, **12 no ar**, 0,10 s entre disparos por 4,3 s, 29 pares do mesmo tipo a < 1,2 s | 18-20 disparos, 8-9 tipos, 7-9 no ar |
| ferro / 3 | 13 disparos, 9 tipos, 12 no ar, 0,10 s entre disparos por 1,3 s | 6-7 disparos, 5-6 tipos, 3-4 no ar |

Causa provavel (leitura do `reflexo_mode.gd`, sem mexer): `_spawn_left` continua descendo enquanto `hazards_open()` recusa (levas 1-2 e respiros); quando a leva 3 abre, o atraso acumulado dispara um perigo em **cada ponto da grade** (0,1 s) ate zerar. O saco da D-064 entrega os 9 tipos de uma vez. O mesmo acontece em menor escala no comeco de cada leva depois do respiro.

## Dados: `res://data/levas_reflexo.tres` (`LevasReflexo`, campos novos)

| Campo | Regras testadas | Proposta |
| --- | --- | --- |
| `hazard_order` (`PackedStringArray`) | >= 2 tipos, todos de `ReflexoSkill.TYPES`, sem repetir; ordem de estreia | `skillshot, circle, dash, orbe, bolha, leque, anel, cone, bumerangue` |
| `hazard_debut_every` (int) | >= 2 (entre duas estreias ha pelo menos uma leva inteira sem estreia) | 2 |
| `hazard_steps` (`Array` de `Dictionary`, >= 4) | ver abaixo | ver abaixo |

Cada degrau `H` de `hazard_steps` tem `max_hazards_in_air` (int), `min_launch_interval` (s) e `hazard_mix` (int, tipos que podem dividir a leva):
- `steps[0]`: `max_hazards_in_air = 1`, `hazard_mix = 1`, `min_launch_interval` em 1,0..1,4;
- todo degrau: `max_hazards_in_air` em 1..3, `min_launch_interval >= 0,6`, `hazard_mix` em 1..tamanho de `hazard_order`;
- com o degrau seguinte: `max_hazards_in_air` e `hazard_mix` nunca caem e sobem no maximo 1; `min_launch_interval` nunca aumenta;
- ultimo degrau: `max_hazards_in_air >= 2`, `hazard_mix >= 2`, intervalo menor que o do primeiro.

Proposta: `{1, 1,2, 1}, {1, 1,1, 1}, {2, 1,0, 2}, {2, 0,9, 2}, {2, 0,8, 3}, {3, 0,7, 3}, {3, 0,6, 4}` (`max_hazards_in_air`, `min_launch_interval`, `hazard_mix`). `hazard_first_wave` continua 3.

## Plano dos projeteis por leva

- `F` = primeira leva com projeteis da partida = `max(hazard_first_wave, wave_start)`.
- **Degrau dos projeteis `H`** (proprio, separado do degrau `level` do terreno da D-109): `H(F) = 0` (ou `hazard_start.level`); depois, com acerto na leva anterior (`hits_prev > 0`, o mesmo do log `wave`) `H = max(H - 1, 0)`; sem acerto e com estreia de projetil na leva, `H` fica (leva mais calma); sem acerto e sem estreia, `H = min(H + 1, ultimo)`.
- **Estreias** (por numero de leva, nao dependem de acerto): a leva `F + j x hazard_debut_every` (j = 0, 1, ...) estreia `hazard_order[j]` enquanto houver tipo. Na leva da estreia **so o tipo novo** e lancado (`hazard_mix` efetivo = 1). Nas outras levas os tipos liberados sao os ja estreados e no maximo `min(hazard_steps[H].hazard_mix, estreados)` deles aparecem na leva (o implementador escolhe quais, com a seed).
- Limites da leva: `max_in_air = hazard_steps[H].max_hazards_in_air`, `min_interval = hazard_steps[H].min_launch_interval`.

### Chave de teste `hazard_start` (`scenario_setup`)
`{"level": L, "debuted": D}`: na leva `F`, `H = L` (limitado ao ultimo degrau) e os `D` primeiros tipos de `hazard_order` ja estao estreados; as estreias continuam com `hazard_order[D]` na leva `F + hazard_debut_every` (nao em `F`), depois a cada `hazard_debut_every`. Sem a chave: `L = 0`, `D = 0`.

## Log (D-021, `reflexo/wave`, campos novos)

`hazard_level` (int, `H`; -1 em leva sem projeteis), `hazard_new` (String, tipo que estreia ou `""`), `hazard_types` (Array de String: na estreia so o tipo novo; senao os ja estreados; vazio sem projeteis), `hazard_mix` (int, 1 na estreia; 0 sem projeteis), `max_in_air` (int; 0 sem projeteis), `min_interval` (float s; 0 sem projeteis). O `reflexo/warn` automatico continua com `t` (tempo da partida) e `aim`.

## Regras dos lancamentos (conferidas no log, com o robo de escape jogando)

"No ar" = do `reflexo/warn` ao `reflexo/hit`/`dodge`/`blocked` do mesmo id (o proprio incluso).
1. Nenhum lancamento antes da leva `F` nem no respiro (o que ja valia na D-109).
2. Tipo do lancamento esta em `hazard_types` da leva; tipos distintos da leva `<= hazard_mix`; na leva da estreia so o tipo novo.
3. A cada lancamento, no ar `<= max_in_air` da leva.
4. Dois lancamentos seguidos (qualquer tipo) a `>= frames_of(min_interval) - 1` quadros; dois do mesmo tipo tambem.
5. Toda leva com projeteis que roda inteira tem **>= 2** disparos (nao vale "nao lancar nada"). Com `hazard_mix >= 2` liberado numa leva de >= 3 disparos, alguma leva da partida mistura >= 2 tipos.
6. **Batida (D-080):** o `t` de todo `warn` automatico esta a `<= 1 quadro` de um ponto da grade (`get_beat_clock().grid_seconds()`): o disparo que o intervalo libera espera o proximo ponto da grade (nunca adianta).
7. **Sem empilhar (D-088 item 5):** nenhum obstaculo (nao rampa) cobrindo a faixa do `aim` chega a `hero_line` entre `t - no_stack_seconds` e `t + warn_s + no_stack_seconds`.
8. **Rota livre (D-055/D-064/D-110):** em todo quadro com perigo vivo existe um ponto da estrada (na altura dela ou 1,5 m adiante/atras, dentro dos trilhos) a `>= corpo + 0,1 m` de fora de todas as zonas dos perigos no ar. Zonas (conservadoras, `tests/_support/projeteis_d110.gd`): o resto do caminho de quem viaja (da frente ate o fim, raio de contato), o disco final do circulo e do anel, a cunha do cone, o caminho todo do bumerangue, cada disparo do leque.
9. **Robo de escape:** so "ve" um perigo `reacao(elo)` s (D-055) depois do aviso e anda ate o ponto livre mais proximo (fora das zonas e dos bloqueios que vem pela estrada); toma **no maximo 2 projeteis por leva** (folga do robo, que e simples e conservador; o terreno nao conta aqui). Calibracao: na agenda continua com 1 disparo a cada 1,2-2,4 s (1-4 no ar) ele toma 0-2 em 30 s; hoje, com as levas, toma ate 15 numa leva.
10. **Deterministico:** mesma seed, mesmas `wave` (campos novos) e mesmos `warn` (tipo e `t` exatos, de/para +-0,15 m: hoje a mira varia ~0,07 m entre duas partidas iguais porque segue a heroina, que o terreno empurra).
11. **Desempenho (D-002):** no degrau mais alto, depois de uma leva de aquecimento, a leva seguinte nao cresce `OBJECT_COUNT` nem os nos do modo. As funcoes por quadro novas seguem os prefixos de `tests/perf/test_d109_sem_alocacao.gd` (que ja varre `reflexo_mode.gd` e `levas_reflexo.gd`).

## Testes (`tests/reflexo/test_d110_projeteis.gd`, apoio `tests/_support/projeteis_d110.gd`)

| Teste | O que prova |
| --- | --- |
| `test_d110_dados_dos_projeteis` | campos e curva em `levas_reflexo.tres` |
| `test_d110_primeira_leva_com_projeteis_tem_um_tipo_e_um_no_ar` | o bug do usuario: leva 3 (ferro, seed 3) so `hazard_order[0]`, 1 no ar, >= 1,2 s entre disparos, log `hazard_new` |
| `test_d110_progressao_e_limites_por_leva_ouro` / `_desafiante` | partida normal ate a leva 7 com o robo: plano no log, regras 1-9 |
| `test_d110_rota_livre_no_degrau_mais_alto` | `hazard_start` no ultimo degrau com todos os tipos, ferro/ouro/desafiante x 2 seeds, levas 3-4: regras 1-9 |
| `test_d110_deterministico_com_seed` | regra 10 |
| `test_d110_projeteis_nao_alocam_por_quadro` | regra 11 |

Rodar: `.\scripts\test.ps1 -Filter test_d110`.

## Estado (vermelho antes da implementacao)

Rodada headless de `tests/reflexo`, `kit`, `hud`, `perf`, `bugs`: todos verdes (376 + 128 + 35 + 14 + 33) menos os 7 da D-110, todos vermelhos pelo motivo certo:
- `dados`: `levas_reflexo.tres` sem `hazard_order`/`hazard_debut_every`/`hazard_steps`.
- `primeira_leva`: leva 3 com os 9 tipos, 12 no ar, 0,10 s entre disparos, log sem `hazard_new`.
- `progressao_*`: log `wave` sem os campos novos; 122 (ouro) / 375 (desafiante) violacoes (tipo nao liberado, no ar acima do maximo, 6 quadros entre disparos); levas misturam 5-9 tipos; o robo toma 3-15 projeteis numa leva.
- `rota_livre_no_degrau_mais_alto`: `hazard_start` ignorado; ate 7 no ar, 6-9 tipos, disparos a 0,1 s no comeco da leva (atraso acumulado), robo toma 4-7 numa leva.
- `deterministico`: log `wave` sem os campos novos.
- `nao_alocam`: `OBJECT_COUNT` cresce na leva medida (rajada passa do pool).
- Verdes hoje (guardas dentro dos testes vermelhos): regra 8 (sempre ha ponto livre, 0 quadros bloqueados), batida (D-080), sem empilhar (D-088).

## Testes travados alterados

Nenhum. Os testes travados que lancam perigos automaticos com a estrada `"auto"` (`test_perigos_origem.gd`, `test_d106_argolas.gd`, `test_terreno_reflexo*.gd`) ja usam `"waves": false` desde a D-109, e a D-110 nao muda essa agenda. `test_d109_levas.gd` (`test_perigos_so_a_partir_da_leva_3_e_nunca_no_respiro`: nada antes da leva 3, algum na leva 3, nada no respiro) continua compativel. `pausa/test_pausa_esc.gd` usa levas mas so mede pausa/relogio.

## Duvidas para o gerente/usuario

- "Pelo menos uma leva inteira" entre estreias: li como `hazard_debut_every >= 2` (a leva da estreia e so do tipo novo e a leva seguinte, sem estreia, e a primeira em que ele se mistura).
- Degrau proprio dos projeteis `H` (comeca em 0 na leva 3, para garantir "1 no ar na primeira leva com projeteis"), com a mesma regra de acerto/estreia da D-109; qualquer acerto (terreno incluso) baixa um degrau.
- Estreias por numero de leva (um acerto nao atrasa a estreia seguinte).
- "Nunca dois do mesmo tipo juntos" testado como intervalo `>= min_launch_interval` tambem entre dois do mesmo tipo (redundante com o intervalo geral; nao exige que dois do mesmo tipo nunca estejam no ar ao mesmo tempo).
- O robo de escape e simples; a folga e de 2 projeteis por leva. A regra 8 (sempre existe ponto livre) ja passa hoje (guarda).
