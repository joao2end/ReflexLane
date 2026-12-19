# Contrato: progressão no estilo do Megabonk — fase 1, meta-progressão (D-158)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-158** (progressão em 4 fases; esta é a fase 1: Pérolas, 30 missões, loja, espaços de arma), **D-116** (arsenal, missões, montagem, save formato 2; emendada aqui), D-102 (sair pela pausa não grava resultado), D-136 (níveis), D-096 (submodos; Survivor sem nível), D-134 (chefes), D-137/D-145 (linguagem visual, `HudTheme`), D-047 (navegação `scene_requested`), D-013 (nada de copiar nomes/arte: o Megabonk é só referência de mecânica). A fase 2 (experiência, nível e tomos) tem outro contrato, de outro testador; nada aqui trata dela.

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/progressao/test_progressao_dados_d158.gd` | `data/progressao.tres` (moeda, fórmula, loja, espaços), 30 missões com categorias e Pérolas, contadores novos, balanceamento da moeda |
| `tests/progressao/test_perolas_d158.gd` | `Progression.pearls_for` (casos exatos), saldo no `ProgressStore`, formato 3, saves antigos, Pérolas das missões |
| `tests/progressao/test_loja_store_d158.gd` | missão libera / compra desbloqueia, sem saldo não compra, espaços por missões, montagem respeita espaços, migração da D-116 |
| `tests/ui/test_loja_d158.gd` | tela da Loja (estados, preço, missão, compra, saldo, Voltar), botão Loja no menu, paleta do `HudTheme` |
| `tests/arsenal/test_espacos_arma_d158.gd` | montagem com 1/2/3 espaços, peça liberada e não comprada travada na montagem, modo com até 3 armas, tecla 3, HUD com 3 armas |
| `tests/progressao/test_fim_partida_d158.gd` | Pérolas no fim da partida (tempo, vitória, Survivor), contadores de chefes e vitórias, resultado e tela de resultado, sair não rende |
| `tests/_support/progressao_d158.gd` | apoio (não é teste) |

Rodar: `.\scripts\test.ps1 -Filter d158` e também `-Filter test_missoes`, `-Filter test_montagem`, `-Filter test_arsenal_dados`, `-Filter test_historico`, `-Filter test_menu`, `-Filter test_resultado`, `-Filter test_troca_de_arma`, `-Filter test_controles`, `-Filter test_decisoes`.

## Nomes e números (decisões do testador, refináveis pelo usuário)

- **Moeda**: **Pérolas** (a heroína é de água: Traje da Maré, Jato d'Água). Nada de "moedas de ouro"/"silver" de outro jogo; o ouro da partida da fase 3 é outra moeda.
- **Partida média de referência**: Médio, Misto, 5 min, perdeu no tempo com 3 fases vencidas, 3 chefes e 30 abates (≈8 abates/min da D-157) → **62 Pérolas**.
- **Fórmula** (`Progression.pearls_for(summary) -> int`):
  - não Survivor: `(5 + 6·fases_vencidas + 0,5·abates + 8·chefes + 15·[venceu]) × mult[nível]`, mult = Fácil 0,8 · Médio 1,0 · Difícil 1,3 · Expert 1,6 (nível desconhecido ou vazio = 1,0);
  - Survivor: `(5 + 0,5·abates + 8·chefes + 8·segundos/60) × survivor_mult (1,0)`; fases, vitória e nível ignorados (D-096);
  - números negativos ou ausentes contam como 0; arredonda com `roundi` (meio para longe do zero); resultado ≥ 0.
- **Preços** (proposta; os testes travam faixas): Arco Longo 150, Besta Rápida 150, Canhão da Maré 300, Disco Bumerangue 300, Orbe Ricochete 600, Lança de Geada 600, Armadura do Vento 300, Armadura de Pedra 400, Armadura do Relâmpago 600, 2º espaço 250, 3º espaço 800. Total 4.450 ≈ 72 partidas médias; as missões novas somam ≈1.770 Pérolas, então ≈43 partidas médias compram tudo.
- **Espaços de arma**: começa com **1**; o **2º** é liberado com **5** missões concluídas e o **3º** com **15**, ambos comprados na Loja; máximo 3. Por quê: as 5 missões mais fáceis da D-116 (50 abates, fase 3, 40 quase-acertos, 30 bloqueios, 3 min de Survivor) saem nas primeiras sessões, junto com a 1ª–2ª arma comprada, então o 2º espaço chega quando já há o que pôr nele; 15 é metade do catálogo, o meio do jogo, quando a loja já tem armas suficientes para 3. Com 30 missões, o 3º espaço não depende das missões mais difíceis.
- **Pérolas das missões novas**: Misto fase 5: 60; 10 chefes: 60; 40 chefes: 150; 1.000 abates: 150; 10 fases sem acerto: 120; Survivor 10 min: 150; vencer no Médio/Difícil/Expert: 60/100/180; vencer com cada armadura: 80; vencer com cada arma: 60. (Teste: cada uma entre 0,5 e 3 partidas médias.)

## Dados

### `res://data/progressao.tres` (script `res://src/core/progression.gd`, `class_name Progression`, `extends Resource`)

| Campo | Regra |
| --- | --- |
| `currency_name` | `"Pérolas"` |
| `pearls_per_match` / `pearls_per_phase` / `pearls_per_kill` / `pearls_per_boss` / `pearls_per_survivor_minute` / `pearls_win_bonus` | 5 / 6 / 0,5 / 8 / 8 / 15 |
| `level_mult` | `Dictionary` `{"facil": 0.8, "medio": 1.0, "dificil": 1.3, "expert": 1.6}` (estritamente crescente) |
| `survivor_mult` | 1,0 |
| `slot_missions` | `[5, 15]` (missões concluídas para liberar o 2º e o 3º espaço) |
| `shop` | `Array[ShopItemDef]`, nesta ordem: `arco_longo`, `besta_rapida`, `canhao_mare`, `disco_bumerangue`, `orbe_ricochete`, `lanca_geada`, `armadura_vento`, `armadura_pedra`, `armadura_relampago`, `slot_2`, `slot_3` |
| `get_default()` (static), `get_item(id) -> ShopItemDef` (null se não existe), `pearls_for(summary: Dictionary) -> int` | |

`summary`: `{"submode", "level", "phases_won", "kills", "bosses", "seconds", "won"}`.

### `ShopItemDef` (`res://src/core/shop_item_def.gd`)

`id`, `kind` (`"arma"`, `"armadura"`, `"slot"`), `name` (obrigatório nos espaços, ex.: "2º espaço de arma"; armas e armaduras usam o nome do arsenal), `price` (int), `missions_required` (int; só nos espaços: 5 e 15; 0 nas outras peças). O Jato d'Água e o Traje da Maré não estão à venda (já vêm com a heroína).

### Missões (`res://data/arsenal.tres`, `MissionDef`)

Campos novos: `category` (`abates`, `chefes`, `sem_dano`, `armadura`, `arma`, `dificuldade`, `submodos`) e `reward_pearls` (int ≥ 0). Novo `reward_kind = "perolas"` (com `reward` vazio). As 10 da D-116 continuam **iguais e no começo** (mesmos ids, contadores, alvos e peças; `reward_pearls` 0), com as categorias: abates_50 abates, fase_3 submodos, quase_40 sem_dano, bloqueios_30 sem_dano, survivor_3min submodos, fase_sem_acerto sem_dano, abates_300 abates, melee_fase_5 submodos, range_fase_5 submodos, survivor_6min submodos. Depois, as 20 novas, nesta ordem (todas `reward_kind = "perolas"`):

| # | id | stat | alvo | categoria |
| --- | --- | --- | --- | --- |
| 11 | `misto_fase_5` | `phase_won_misto` | 5 | submodos |
| 12 | `chefes_10` | `bosses` | 10 | chefes |
| 13 | `chefes_40` | `bosses` | 40 | chefes |
| 14 | `abates_1000` | `kills` | 1000 | abates |
| 15 | `sem_dano_10` | `flawless_phases` | 10 | sem_dano |
| 16 | `survivor_10min` | `survivor_seconds` | 600 | submodos |
| 17–19 | `vencer_medio`, `vencer_dificil`, `vencer_expert` | `won_medio`, `won_dificil`, `won_expert` | 1 | dificuldade |
| 20–23 | `vencer_<armadura>` (4 armaduras, ordem do arsenal) | `won_armor_<id>` | 1 | armadura |
| 24–30 | `vencer_<arma>` (7 armas, ordem do arsenal) | `won_weapon_<id>` | 1 | arma |

Nomes e descrições únicos e não vazios (em português, originais). Os alvos das novas não completam nada nos testes travados da D-116 (nenhuma missão nova de 1 chefe, 1 fase etc.).

Contadores novos em `Arsenal.SUM_STATS` (todos de **soma**): `bosses` (chefe derrubado pela heroína, D-134, também o do Survivor), `won_facil`, `won_medio`, `won_dificil`, `won_expert` (partida terminada em `won`, pelo nível jogado), `won_armor_<id>` (armadura da partida), `won_weapon_<id>` (cada arma da montagem da partida). Os da D-116 continuam.

`Arsenal.max_weapons` = **3** (era 2).

## ProgressStore

Formato **3**: chaves novas `"pearls"` (int) e `"owned"` (ids comprados, ordem da loja). **Todo save gravado depois da D-158 é formato 3** (mesmo sem Pérolas), senão seria lido como antigo e migrado de novo. Todas as chaves antigas continuam.

| Método / constante | Contrato |
| --- | --- |
| `pearls() -> int` | saldo (0 sem dado; valor não numérico, negativo ou de outro tipo = 0) |
| `add_pearls(n: int) -> int` | soma `n > 0` (0 e negativo não mudam), grava, devolve o saldo |
| `shop_state(id) -> String` | `"travada"`, `"liberada"` ou `"comprada"`; Jato e Traje = `"comprada"`; id desconhecido = `""`. Arma/armadura: liberada quando a missão que a libera (`Arsenal.mission_unlocking`) está feita. Espaço: liberado quando `completed_missions().size() ≥ missions_required` |
| `buy(id) -> bool` | só se `"liberada"` e `pearls() ≥ price`: tira o preço, marca comprada, grava, true. Senão false e nada muda (travada, comprada, sem saldo, desconhecida, padrão) |
| `owned_items() -> Array` | ids comprados (ordem da loja; inválidos e repetidos saem ao ler) |
| `weapon_slots() -> int` | `1 +` espaços comprados (máximo `max_weapons`) |
| `unlocked_weapons()`, `unlocked_armors()`, `is_unlocked(id)` | **D-158**: padrão + **comprados** (antes: recompensas das missões feitas) |
| `add_mission_stats(delta)` | como na D-116; além disso, cada missão concluída agora com `reward_pearls > 0` credita as Pérolas na hora (uma vez só). Missão marcada na leitura (contador ≥ alvo ao abrir o save) **não** paga |
| `set_loadout(armor, weapons)` | como na D-116, mas recusa mais armas que `weapon_slots()` e peças não compradas |
| `loadout()` | como na D-116; uma lista salva válida maior que os espaços fica com as primeiras `weapon_slots()` armas |
| `weapon_level(id)` | igual: a melhoria (missão 9) continua automática, fora da loja |

**Migração** (save que existe e tem `version` < 3 ou sem `version`): depois da leitura e do crédito retroativo da D-116, toda peça (arma/armadura) de missão feita vira **comprada**, e o **2º espaço** vira comprado (a D-116 dava 2 armas a todos). Pérolas começam em 0. Gravar converte para o formato 3. Save formato 3 não migra de novo. Save que não existe = jogador novo: 1 espaço, nada comprado.

## Loja (`res://src/ui/loja.tscn`, script `loja.gd`)

- Navegável como as outras telas (D-047): sinal `scene_requested(next)`, `auto_navigate`; lê o save padrão (`ProgressStore.new()`).
- API: `get_pearls() -> int`, `item_state(id) -> String` (o mesmo de `shop_state`), `buy(id) -> bool` (o mesmo do store, e atualiza a tela), `back()` (vai ao menu). Botão **"Voltar"**.
- Mostra o saldo com o nome da moeda ("Pérolas" e o número).
- Um `Button` por peça da loja com o **nome** da peça no texto (armas/armaduras: nome do arsenal; espaços: `name` do item):
  - **travada**: `disabled`; mostra a missão que libera (nome da missão no texto, na dica ou na tela); nos espaços, o número de missões exigidas e a palavra "missões" no texto ou na dica (ex.: "5 missões");
  - **liberada**: mostra o preço no texto ou na dica; ativa só com saldo suficiente (sem saldo: `disabled`, preço visível);
  - **comprada**: `disabled`, mostra "Comprada";
  - apertar o botão = `buy(id)`; o saldo e o estado na tela mudam na hora.
- Visual da D-137/D-145: pelo menos um `PanelContainer` com o painel musgo do `HudTheme` (cor `painel`, alfa 0,6–0,8; ex.: `HudTheme.panel_box()`); toda cor de fonte de `Label` (`font_color`) e de `Button` (`font_color` e `font_disabled_color`) a ≤ 0,06 de uma cor do `HudTheme` (painel, slot, texto, texto_suave, contorno, destaque, sombra, rampa dos ícones) ou de uma mistura de duas. Nada de cinza padrão do Godot. Legível em 1280×720 e 1920×1080 (mesmas regras de `test_ui_escala`, não travadas aqui).
- **Menu**: botão **"Loja"** na linha dos secundários (Histórico, Controles, Opções, Sair; mesmo centro vertical ±4 px, discreto como eles, D-145); `open_shop()` emite a Loja. Os testes travados do menu (D-145) continuam valendo com o botão a mais.

## Montagem (`montagem.gd`)

- `get_weapon_slots() -> int` (do save).
- `toggle_weapon(id)`: põe só se a arma está **comprada** (`is_unlocked`) e há menos armas que `get_weapon_slots()`; tira como antes (nunca fica vazia). Com 1 espaço, a segunda arma é recusada (a troca é tirar e pôr).
- Peça liberada e não comprada: botão `disabled` e a tela/botão/dica indica que está na **"Loja"**. Peça travada: continua mostrando a missão (D-116).
- `confirm()` leva até 3 armas ao modo.

## Na partida (`kiting_mode.gd`, `player.gd`, HUD)

- `scenario_setup` `weapons`: no máximo `max_weapons` (3) primeiros ids válidos (antes 2). O modo continua sem conferir compra (cenários, bots).
- Tecla **3**: ação `weapon_3` (`Rules.KEY_ACTIONS["weapon_3"] = KEY_3`, Input Map, remapeável; nome "Arma 3" em `controles.gd`); `select_weapon(2)`. Com 2 armas a tecla 3 não faz nada.
- HUD `WeaponSlots` mostra as 3 armas e a tecla 3.
- Contadores: `bosses` (chefe morto pela heroína), e no fim de partida vencida (`won`) `won_<nível>`, `won_armor_<armadura>` e `won_weapon_<arma>` de cada arma da montagem; gravados com os outros (D-116: `flush` antes do resultado).
- **Fim da partida** (`_on_run_ended`, inclusive Survivor): depois do `flush` das missões, calcula `Progression.pearls_for` com o resumo desta partida (`submode`; `level` jogado; `phases_won` = fases vencidas do resultado; `kills` e `bosses` = contadores desta partida; `seconds` = tempo do resultado; `won`), credita com `add_pearls` e põe no resultado:
  - `"pearls"`: Pérolas da partida (sem as das missões);
  - `"pearls_total"`: saldo depois de tudo (partida + missões);
  - `"missions_done"`: ids das missões concluídas nesta partida (na ordem em que foram concluídas; sem repetir).
- Sair pela pausa / `back_to_menu` antes do fim: sem resultado, **sem Pérolas** (D-102); os contadores continuam gravados (D-116).

## Resultado (`resultado.gd`)

Com `pearls` no resultado: mostra o nome da moeda e o ganho (ex.: "+62 Pérolas", e o saldo `pearls_total`), e o **nome** de cada missão de `missions_done` (seção "Missões concluídas"; vazia = sem a seção ou com um texto curto). Sem as chaves (resultados antigos do histórico/harness) nada quebra.

## Testes travados alterados (D-158)

| Arquivo | Mudança | Por quê |
| --- | --- | --- |
| `tests/arsenal/test_arsenal_dados.gd` | `max_weapons` 2 → 3; `test_dez_missoes_da_d116`: as 10 da D-116 no começo (≥ 10 missões, antes exatamente 10) | D-158: 3 espaços de arma; 30 missões |
| `tests/arsenal/test_missoes_progresso.gd` | herda do apoio da D-158; missão concluída = `shop_state` "liberada" (antes `is_unlocked`); onde precisava de peça desbloqueada, compra (`earn_and_buy`) e compra o 2º espaço; formato gravado 2 → 3 | D-158: missão libera, compra desbloqueia; 1 espaço no começo; formato 3 |
| `tests/arsenal/test_missoes_partida.gd` | `is_unlocked` → `shop_state == "liberada"` (8 lugares) | idem |
| `tests/arsenal/test_montagem.gd` | herda do apoio da D-158; `_unlock` grava um save da D-116 (formato 2), que a migração deixa com as peças desbloqueadas e 2 espaços; `test_modo_corrige_montagem_invalida`: no máximo 3 armas | D-158: migração e `max_weapons` 3 |
| `tests/progressao/test_historico.gd` | `test_arquivo_salvo_e_json_no_formato`: versão 1 → 3 | D-158: todo save novo é formato 3 |

## Leituras do testador (a confirmar pelo gerente)

1. A melhoria do Orbe (missão 9, `reward_kind` "melhoria") continua automática; a loja só vende armas, armaduras e espaços.
2. As 20 missões novas dão Pérolas; as fases 2 e 3 podem passar a apontar algumas delas para tomos/itens.
3. "Vencer" = partida terminada em `won` (as 5 fases); o Survivor não vence. Vencer com uma arma = ela estava na montagem.
4. Missão concluída na leitura do save (migração/correção) não paga Pérolas: só `add_mission_stats` paga.
5. Saves antigos ganham o 2º espaço de graça; Pérolas começam em 0 (não há crédito retroativo de moeda).
6. O 3º espaço pode ser comprado sem o 2º (cada compra soma 1 espaço); na prática o 2º libera antes.
7. Montagem salva maior que os espaços fica com as primeiras armas (em vez de voltar ao padrão).
