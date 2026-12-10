# Contrato: separação de unidades (ninguém fica em cima de ninguém)

Escrito pelo testador antes do código (D-018, D-045). O implementador não edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossível, avisa o gerente/usuário.

Pedido do usuário: no Kiting os inimigos se empilham ao perseguir o jogador, o que atrapalha a leitura e o foco. Nenhuma unidade pode ficar em cima de outra. Vale também para os minions do Farm e da Wave e para o laner da Wave. Unidades do mesmo time não se empilham; minions de times opostos lutando podem encostar, mas não se sobrepor. Inimigos também não ficam em cima do jogador.

Decisões relacionadas: D-002 (custo), D-006/D-023/D-037 (o Kiting continua igual: parado leva acerto, a fase reinicia), D-030 (elenco), D-048 (Wave).

## Regra

Para toda dupla de unidades **vivas** dos tipos listados abaixo, em **todo frame de física**:

    distância no chão (XZ) >= (r1 + r2) * 0.9

`r` é o `body_radius()` da unidade (`Unit`) ou, para quem não é `Unit`, a constante `BODY_RADIUS` do script (`Player.BODY_RADIUS` = 0.4, `WaveLaner.BODY_RADIUS` = 0.4). O fator 0.9 é a folga de um frame de sobrepasso. Unidades mortas (`is_dead()`) ou fora da árvore não contam.

Duplas cobertas:

| Modo | Duplas |
| --- | --- |
| Kiting | inimigo x inimigo (corpo a corpo e atirador, misturados); jogador x inimigo. |
| Farm | minion x minion; jogador x minion. |
| Wave | aliado x aliado; inimigo x inimigo; aliado x inimigo; laner x minion inimigo (mesmo time); laner x minion aliado; jogador x minion inimigo; jogador x laner. |

Fora do contrato (não testado): jogador x minion aliado na Wave; a parede/torre como obstáculo.

## Restrições

- **O Kiting continua jogável:** os corpo a corpo ainda chegam a `KitingEnemy.ATTACK_RANGE * WINDUP_LEASH` do jogador parado e acertam (os testes antigos de `tests/kiting/` continuam passando).
- **Limites da arena:** a separação nunca empurra um inimigo do Kiting para fora de `|x| <= 15` e `|z| <= 15` (arena 30 x 30), nem com inimigos empilhados no canto.
- **Empilhados no mesmo ponto** (posições idênticas, direção indefinida) se separam em até ~0.5 s e não voltam a se sobrepor.
- **Custo (D-002):** O(n²) por frame com n <= ~20 é aceitável; sem alocação por frame (nada de arrays/dicionários novos a cada frame). Não testado aqui: vale o `perf.ps1`.
- A API pública não muda: os testes usam só `get_enemies()`, `get_player()`, `get_run()` (Kiting), `get_minions()` (Farm), `get_minions(team)`, `spawn_minion()`, `get_enemy_laner()`, `get_towers()` (Wave), `Player.grant_invulnerability()`, `Player.command_move()` e o `scenario_setup` já existente (`enemies` com posições idênticas é válido).

## Testes (`tests/kiting/test_separacao_inimigos.gd`)

| Teste | O que prova | Hoje |
| --- | --- | --- |
| `test_fase5_mista_inimigos_nao_se_sobrepoem_com_jogador_parado` | Fase 5 (3 corpo a corpo + 2 atiradores) vindo em bando de um lado, jogador parado e invulnerável: nenhuma dupla de inimigos se sobrepõe em 4 s; ninguém sai da arena; os corpo a corpo chegam ao alcance de acerto. | vermelho (0.30) |
| `test_inimigos_no_mesmo_ponto_se_separam_em_meio_segundo` | 5 inimigos no mesmo ponto: depois de 0.5 s, nenhuma sobreposição por 2.5 s. | vermelho (0.00) |
| `test_empilhados_no_canto_nao_saem_da_arena` | 4 empilhados no canto (14.5, 14.5) com o jogador em (13, 13): não saem da arena e se separam. | vermelho (0.00) |
| `test_inimigo_nao_fica_em_cima_do_jogador` | O jogador anda através de um grupo de corpo a corpo: nenhum inimigo a menos de (r_e + r_j) * 0.9 dele. | vermelho (0.02) |
| `test_inimigos_parados_em_volta_nao_entram_no_jogador` | Jogador parado cercado por 5: nenhum entra nele. | guarda (passa) |
| `test_corpo_a_corpo_ainda_acerta_jogador_parado` | Regressão: parado diante de 1 corpo a corpo, leva acerto. | guarda (passa) |
| `test_bando_de_corpo_a_corpo_ainda_acerta_jogador_parado` | Regressão: um bando de 5 corpo a corpo ainda acerta o jogador parado. | guarda (passa) |
| `test_farm_minions_nao_se_sobrepoem_marchando_e_na_frente` | Farm: os 6 minions da wave não se sobrepõem marchando nem amontoados na frente (7 s). | guarda (passa) |
| `test_farm_minion_nao_fica_em_cima_do_jogador` | Farm: o jogador anda através da frente da wave sem ficar em cima de um minion. | vermelho (0.67) |
| `test_wave_aliados_no_mesmo_ponto_nao_se_sobrepoem` | Wave: 5 aliados nascidos no mesmo ponto se separam em 0.5 s e não se sobrepõem depois. | guarda (passa: o push-apart atual já cobre) |
| `test_wave_choque_de_waves_e_laner_nao_se_sobrepoem` | Wave (deny, waves ligadas, torres desligadas): todas as duplas da tabela acima por 12 s. | vermelho (0.11, laner x minion aliado) |

Os números de "Hoje" são a menor `distância / (r1 + r2)` vista; o mínimo exigido é 0.90.
