# Contrato: itens passivos com raridade, ouro da partida e baús (D-158, fase 3)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-158** (fase 3: itens passivos com raridade, baús pagos com o ouro da partida, chefes e elites soltam baú grátis), D-157 (pilhas e tetos de sanidade), D-133 (itens caem dos inimigos destruídos), D-127 (teto de itens no chão, pool), D-134 (chefe), D-137/D-145 (linguagem visual, `HudTheme`), D-013 (Megabonk só como referência de mecânica: nomes, arte, cores e números próprios), D-002 (pool, nada criado por quadro), D-147 (orçamento das suítes de balanceamento).

**Pedido do usuário (2026-12-19)**: "os itens são dropados ao matar os monstros". Por isso os itens passivos **caem dos monstros** (chance pequena no comum, baú grátis com chance alta na elite, baú grátis garantido no chefe) **e** existem baús espalhados no mapa, pagos com o ouro da partida. A fase 2 (orbes, cartas, tomos) e as quedas da D-157 continuam como estão. A fase 4 (seletor do sorteio) é de outro testador e não entra aqui.

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/progressao/test_itens_dados_d158.gd` | `data/itens_partida.tres`: raridades (nomes, pesos, cores), 20 itens, efeitos e tetos, únicos, liberação pela loja, ouro, elites, baús, preço crescente, pesos com sorte, sorteio exato e frequências |
| `tests/kiting/test_itens_partida_d158.gd` | sem `loot` nada muda; `Flow`; ouro dos monstros (tipo, ímã, coleta automática, pool); itens dos monstros; elites; baú do chefe; baús do mapa; preço sobe; sem ouro / longe não abre; baú grátis; tecla G e clique; raridade mínima; únicos; pilhas máximas; só itens liberados; queda de raridade sem item; determinismo; reinício; partida nova; robô abre sozinho; pressão |
| `tests/kiting/test_itens_efeitos_d158.gd` | regra de acúmulo e tetos; efeito de cada atributo; limites de sanidade somados (D-157 + fase 2 + itens) |
| `tests/hud/test_itens_hud_d158.gd` | `GoldCounter`, `LootItems` (cor da raridade, pilhas, nome), rótulo de preço do baú (preço, "Grátis", `[G]`, cor ao poder pagar) |
| `tests/progressao/test_itens_loja_d158.gd` | 10 itens liberados no começo; missão libera e Pérolas compram; tela da Loja com os itens |
| `tests/balanceamento/test_balanceamento_itens_d158.gd` | `BalanceRunner.loot`: determinismo, curva de itens/ouro/baús, tetos, faixas 35–90%, ordem dos níveis, perfeito vence Expert, orçamento |
| `tests/_support/itens_d158.gd` | apoio (não é teste): tabela dos 20 itens, sorteio de referência |

Rodar:
```powershell
.\scripts\test.ps1 -Filter test_itens_dados_d158
.\scripts\test.ps1 -Filter test_itens_partida_d158
.\scripts\test.ps1 -Filter test_itens_efeitos_d158
.\scripts\test.ps1 -Filter test_itens_hud_d158
.\scripts\test.ps1 -Filter test_itens_loja_d158
.\scripts\test.ps1 -Filter test_balanceamento_itens_d158   # ~200 partidas, ~10 min
```

Testes travados alterados: **nenhum**.

## 1. O que entra

1. **Ouro da partida**: inimigo morto pela heroína solta uma moeda (valor por tipo; elite ×; chefe mais). Coleta de perto com ímã curto, como os orbes da fase 2. Só vale na partida (não é Pérola, não vai ao save).
2. **Itens passivos** (20, quatro raridades): ficam no inventário da partida, acumulam em pilhas com teto por atributo e mudam a heroína na hora.
3. **Fontes**: (a) **queda dos monstros**: comum com chance pequena solta um item no chão; **elite** solta um **baú grátis** com chance alta; **chefe** solta um **baú grátis garantido** com raridade mínima; (b) **baús no mapa**, pagos com ouro, preço que sobe a cada baú pago aberto.
4. **Elites**: com os itens ligados, cada inimigo comum das levas pode nascer elite (mais vida, maior, marcado).
5. **Raridade** sorteada com pesos e melhorada pela **sorte** (itens).
6. **HUD**: contador de ouro, lista dos itens com a cor da raridade; preço em cima de cada baú; abre com **G** ou **clique esquerdo** ao chegar perto.
7. **Desbloqueio**: 10 itens começam liberados; os outros 10 entram na **Loja da fase 1** (missão libera, Pérolas compram).
8. **Pressão**: as pilhas de item entram no poder da heroína (`get_power`), então os inimigos que entram crescem também com os itens.

## 2. Dados (`res://data/itens_partida.tres`)

Script `res://src/core/loot_params.gd`, `class_name LootParams extends Resource`, `static func get_default()`. Item: `res://src/core/passive_item_def.gd`, `class_name PassiveItemDef extends Resource`.

### Raridades

| Campo | Regra | Proposta |
| --- | --- | --- |
| `rarities: PackedStringArray` | `comum, incomum, raro, lendario` (nesta ordem) | — |
| `rarity_names: Dictionary` | Comum, Incomum, Raro, Lendário | — |
| `rarity_weights: Dictionary` | > 0, estritamente decrescentes; comum ≥ 50% do total; lendário 1–4% | 60 / 28 / 10 / 2 |
| `rarity_colors: Dictionary` | opacas, sem neon (`is_neon` da D-137), saturação ≤ 0,65, contraste ≥ 3 sobre o musgo `#1b2419`, nada "puro" (s > 0,8 e v > 0,8), distância RGB ≥ 0,2 entre elas | comum creme suave `#c9bf9f`, incomum folha `#9fd36b`, raro água fosca `#70a8b0`, lendário âmbar `#d9a85a` |

Métodos: `rarity_name(r)`, `rarity_color(r) -> Color`, `get_item(id)` (null se não existe), `item_ids() -> PackedStringArray` (ordem dos dados), `items_of(rarity) -> Array`, `rarity_weights_for(luck) -> Dictionary`, `roll_rarity(rng, luck, min_rarity = "comum") -> String`, `chest_price(opened: int) -> int`.

### `PassiveItemDef`

`id`, `name` (único), `description`, `icon` (texto curto, como os tomos), `rarity`, `effects: Dictionary` (atributo → valor por pilha), `max_stacks: int` (único = 1; os outros 2–6), `unique: bool`, `starts_unlocked: bool`, `unlock_mission: String` (vazio nos liberados), `price: int` (Pérolas; 0 nos liberados).

### Os 20 itens (ids, raridade, únicos, liberação e missão são estruturais; números são proposta, os testes travam faixas e regras)

| # | id | nome | raridade | efeito por pilha | pilhas | único | começa liberado / missão | preço |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | `concha_vital` | Concha Vital | comum | vida +8% | 5 | | sim | — |
| 2 | `botas_de_junco` | Botas de Junco | comum | velocidade +4% | 4 | | sim | — |
| 3 | `pedra_de_amolar` | Pedra de Amolar | comum | dano +5% | 5 | | sim | — |
| 4 | `seiva_de_salgueiro` | Seiva de Salgueiro | comum | cura por abate 2% da vida máx. | 4 | | sim | — |
| 5 | `rede_de_pesca` | Rede de Pesca | comum | coleta (ímã) +20% | 5 | | sim | — |
| 6 | `bolsa_de_couro` | Bolsa de Couro | comum | ouro +15% | 5 | | sim | — |
| 7 | `olho_de_coral` | Olho de Coral | incomum | crítico +5% | 4 | | sim | — |
| 8 | `trevo_do_brejo` | Trevo do Brejo | incomum | sorte +10% | 4 | | sim | — |
| 9 | `corda_tensa` | Corda Tensa | incomum | velocidade de ataque +5% | 3 | | sim | — |
| 10 | `bussola_de_cobre` | Bússola de Cobre | incomum | experiência +10% | 3 | | sim | — |
| 11 | `escama_reativa` | Escama Reativa | incomum | +1 carga de escudo ao subir de nível | 2 | | `sem_dano_10` | 120 |
| 12 | `ampulheta_de_areia` | Ampulheta de Areia | incomum | recarga −5% | 3 | | `misto_fase_5` | 120 |
| 13 | `seixo_saltitante` | Seixo Saltitante | raro | +1 ricochete no ataque | 2 | | `chefes_10` | 200 |
| 14 | `lasca_de_vidro_marinho` | Lasca de Vidro Marinho | raro | dano crítico +0,25× | 3 | | `abates_1000` | 200 |
| 15 | `veu_de_nevoa` | Véu de Névoa | raro | esquiva +4% | 3 | | `survivor_10min` | 200 |
| 16 | `casco_de_tartaruga` | Casco de Tartaruga | raro | 1 carga de escudo no começo de cada fase | 1 | sim | `vencer_medio` | 200 |
| 17 | `lagrima_da_lua` | Lágrima da Lua | lendário | segunda chance (1×/partida) | 1 | sim | `vencer_dificil` | 350 |
| 18 | `tridente_partido` | Tridente Partido | lendário | +1 tiro extra em outro inimigo | 1 | sim | `vencer_expert` | 350 |
| 19 | `coracao_do_rio` | Coração do Rio | lendário | dano, velocidade e ataque +6% | 1 | sim | `chefes_40` | 350 |
| 20 | `concha_dourada` | Concha Dourada | lendário | sorte +20%, ouro +30% | 1 | sim | `vencer_traje_mare` | 350 |

Regras travadas: 20 itens nesta ordem; 6 comuns e 4 lendários; nome, descrição e ícone não vazios; únicos com 1 pilha; cada efeito > 0 e, nos atributos inteiros, inteiro; **um item sozinho nunca passa do teto** (`por pilha × max_stacks ≤ teto`); todo atributo da lista tem algum item; itens liberados sem missão e sem preço; travados com uma missão **de Pérolas** (das 20 novas da fase 1), uma missão por item; preço em [60, 600], não descendo com a raridade.

### Atributos e tetos (`stat_caps: Dictionary`, soma de todos os itens)

| Atributo | Efeito | Faixa do teto | Proposta |
| --- | --- | --- | --- |
| `dano` | `attack_damage()` × (1 + b) | [0,20, 0,40] | 0,35 |
| `velocidade` | `current_move_speed()` × (1 + b) | [0,10, 0,25] | 0,20 |
| `ataque` | `get_attack_interval()` ÷ (1 + b) | [0,10, 0,25] | 0,20 |
| `recarga` | `cooldown_duration()` × (1 − b) | [0,10, 0,20] | 0,15 |
| `vida` | `max_hp` × (1 + b); a vida atual sobe o mesmo tanto | [0,20, 0,60] | 0,40 |
| `cura_abate` | abate da heroína cura b × vida máx. (até o máximo) | [0,03, 0,10] | 0,08 |
| `coleta` | ímã das moedas **e** dos orbes da fase 2 × (1 + b) | [0,5, 1,5] | 1,0 |
| `ouro` | ouro coletado × (1 + b) | [0,5, 1,5] | 1,0 |
| `critico` | chance de crítico = b | [0,15, 0,35] | 0,25 |
| `dano_critico` | multiplicador = `crit_mult_base` + b | [0,3, 1,0] | 0,75 |
| `sorte` | sorte do sorteio de raridade | [0,3, 0,8] | 0,50 |
| `experiencia` | `add_xp` × (1 + b) (multiplica com o tomo) | [0,15, 0,40] | 0,30 |
| `escudo_nivel` | cargas de escudo por subida de nível | [1, 3] | 2 |
| `escudo_fase` | 1 carga no começo de cada fase (e ao pegar) | 1 | 1 |
| `ricochete` | saltos extras do ataque | [1, 3] | 2 |
| `esquiva` | chance de ignorar um acerto | [0,05, 0,15] | 0,12 |
| `segunda_chance` | 1 acerto anulado por partida | 1 | 1 |
| `tiro_extra` | tiros extras por ataque | 1 | 1 |

**Regra de acúmulo**: `get_bonus(stat) = min(teto, Σ por_pilha × pilhas)` sobre todos os itens (soma linear, sem retorno decrescente: o teto e as pilhas máximas seguram). Atributo desconhecido = 0.

Outros números: `crit_mult_base` [1,3, 2,0] (1,5); `bounce_damage_mult` [0,3, 0,8] (0,6; dano dos saltos do item quando a arma não salta); `extra_shot_damage_mult` [0,3, 0,8] (0,5); `second_chance_seconds` [1, 3] (2); `item_shield_max` [2, 4] (3: as cargas de escudo dos itens nunca passam disso).

## 3. Sanidade somada (D-157 + fase 2 + itens)

- Velocidade: `(1 + teto da D-157) × (1 + teto dos itens) < 1,5` (dados: 1,18 × 1,20 = 1,416).
- Recarga: `(1 − teto da D-157) × (1 − teto dos itens) ≥ 0,6` (0,78 × 0,85 = 0,663) e no jogo a recarga nunca fica abaixo de 0,6× a base.
- Dano: `(1 + tomo de dano) × (1 + dano de arma máx.) × (1 + teto dos itens) ≤ 2,7` (1,3 × 1,5 × 1,35 = 2,63).
- **Velocidade de ataque**: queda/tomo (D-157) × carta de cadência (fase 2) × itens passa de 1,5 nos dados (1,25 × 1,2 × 1,2); o `Player` **trava** o fator de progressão em 1,5× (o intervalo nunca fica abaixo de intervalo-base ÷ 1,5).

## 4. Sorteio de raridade

- `rarity_weights_for(luck)`: `w[i] = rarity_weights[rarities[i]] × (1 + max(luck, 0))^i` (i = 0 comum … 3 lendário). Mais sorte sempre aumenta a chance relativa das raridades altas.
- `roll_rarity(rng, luck, min_rarity)`: **um** `rng.randf()` por sorteio; `r = randf() × soma dos pesos das raridades ≥ min_rarity`; percorre de `min_rarity` para lendário subtraindo os pesos e devolve a primeira em que `r < 0` (senão a última). O teste refaz essa conta com a mesma semente e exige o mesmo resultado e o mesmo estado do RNG.
- Na partida a sorte é `get_bonus("sorte")` (só itens: um tomo de sorte mudaria a contagem travada de 7 tomos da fase 2; ver leituras).
- `draw_item(min_rarity)`: sorteia a raridade com o RNG da partida (semeado com a semente do mapa) e escolhe uniforme (`randi_range`) entre os itens **no sorteio** daquela raridade (ordem dos dados). Sem item na raridade sorteada: tenta as de baixo até `min_rarity`, depois as de cima, depois as abaixo de `min_rarity`; sem nenhum, `""`.
- **No sorteio** (`is_in_pool`): liberado (chave `unlocked_items` do cenário, senão `ProgressStore.unlocked_items()`), abaixo de `max_stacks` e, se único, nem no inventário nem **no chão** (reservado).
- Mesma semente e mesmos eventos = mesmos itens.

## 5. Modo (`kiting_mode.gd`)

`scenario_setup`:

| Chave | Padrão | O que faz |
| --- | --- | --- |
| `loot` | `false` | liga tudo desta fase; sem ela nada muda (nenhum nó novo, nenhuma elite, nenhum ouro) |
| `loot_auto_collect` | `false` | moedas e itens do chão entram na hora (testes e robô) |
| `loot_auto_open` | `false` | robô: baús grátis abrem ao surgir; baús pagos abrem (o mais perto primeiro) sempre que o ouro paga, sem andar |
| `unlocked_items` | save | lista de ids liberados (sobrepõe o save) |
| `item_drop_chance`, `elite_chance`, `elite_chest_chance` | dados | sobrepõem os dados (−1 ou ausente = dados) |
| `chest_count` | dados | baús do mapa (−1 ou ausente = dados; 0 = nenhum) |
| `enemies[i].elite` | `false` | o inimigo do cenário nasce elite (só com `loot`) |

`Flow.play_extra("kiting", …)` devolve `"loot": true` em todos os submodos (junto com o `"leveling"` da fase 2).

`get_loot() -> KitingLoot` (nó `Loot`, filho do modo; `null` sem `loot`). Morte de inimigo e de chefe chama o `Loot` junto com `_pickups` e `_leveling`.

**Pressão**: com `loot`, `get_power()` soma `Σ pilhas × pressure_weight_by_rarity[raridade]` (dados do `LootParams`, crescente com a raridade, ≤ 4; proposta 0,5 / 1 / 1,5 / 2,5) multiplicado pelos mesmos `pressure_submode_mult` e `pressure_level_mult` da fase 2. Sem itens o poder não muda.

## 6. `KitingLoot` (`res://src/modes/kiting/kiting_loot.gd`)

| Método | Contrato |
| --- | --- |
| `get_gold() -> int` | `floor` do saldo (o saldo guarda frações) |
| `add_gold(amount)` | soma `amount × (1 + ouro)` |
| `drop_gold(x, z, amount) -> bool` | solta uma moeda (ponto andável, log) |
| `get_coins() -> Array` | `{pos, gold}` no chão |
| `get_coin_pickup_radius()`, `get_magnet_radius()` | `coin_pickup_radius`; `coin_magnet_radius × (1 + coleta)` |
| `get_items() -> Array` | `{id, stacks, rarity, name}` na ordem em que entraram |
| `get_stacks(id) -> int` | |
| `add_item(id, source = "teste") -> bool` | +1 pilha (false: desconhecido, no máximo, único já tido); aplica na hora; log `item_added` |
| `get_bonus(stat) -> float` | regra do §2 |
| `get_luck() -> float` | `get_bonus("sorte")` |
| `is_in_pool(id) -> bool`, `draw_item(min_rarity = "comum") -> String` | §4 |
| `get_item_drops() -> Array` | `{pos, id}` no chão (não somem; pool de `item_drop_max`) |
| `drop_passive(x, z, id) -> bool` | põe um item no chão (testes) |
| `get_chests() -> Array` | `{pos, price, free, open, min_rarity}`; `price` = preço atual nos pagos, 0 nos grátis |
| `get_chest_price() -> int` | `chest_price(get_chests_opened())` |
| `get_chests_opened() -> int` | baús **pagos** abertos |
| `open_chest(i) -> bool` | abre se fechado, heroína a ≤ `chest_open_radius` (chão) e, se pago, `get_gold() ≥ preço` (cobra); sorteia `draw_item(min_rarity)` e põe o item; sem item dá `fallback_gold` (log `chest_empty`). Falta de ouro: log `chest_denied`, nada muda |
| `open_nearest() -> bool` | o bau fechado mais perto dentro do raio (tecla G) |
| `spawn_chest(x, z, free = false, min_rarity = "comum") -> int` | põe um baú (ponto andável) e devolve o índice |
| `get_chest_label(i) -> Label3D` | o rótulo do baú |

Sinais: `item_added(id, stacks)`, `chest_opened(index, item_id)`. Log, categoria `loot`: `gold_dropped`, `gold_collected`, `item_dropped`, `item_added` `{id, rarity, stacks, source}`, `chest_opened` `{index, price, free, item, rarity}`, `chest_denied` `{index, price, gold}`, `chest_empty`, `elite_spawned`, `second_chance`.

**Moedas**: inimigo morto pela heroína solta 1 moeda a ≤ 1,5 m, no chão, com `gold_by_type[tipo]` (elite × `gold_elite_mult`, chefe `gold_boss`). Coleta e ímã como os orbes da fase 2 (`coin_magnet_speed`). Pool `GoldCoins` montado uma vez; com `coin_max` no chão a nova soma na mais antiga. Morte que não é dela: nada (nem item, nem baú).

**Itens no chão**: comum morto pela heroína solta um item sorteado (`draw_item()`) com `item_drop_chance`, a ≤ 1,5 m; a heroína pega a ≤ `item_pickup_radius`; não some.

**Elites**: com `loot`, cada comum das levas (e do Survivor) nasce elite com `elite_chance` (RNG da partida); nunca o chefe nem a escolta. `KitingEnemy.is_elite()`; vida × `elite_hp_mult` (antes da pressão), escala × `elite_scale`, nó `EliteMark`. Morta pela heroína solta baú grátis com `elite_chest_chance` (ponto andável a ≤ 3 m).

**Chefe**: morto pela heroína solta baú grátis garantido (`boss_chest = true`) com `min_rarity = boss_chest_min_rarity` (proposta "incomum") e a moeda de `gold_boss`. A escolha extra da fase 2 continua (`boss_reward = "escolha"`).

**Baús do mapa**: `chest_count` no começo, em pontos andáveis dentro do mapa, a ≥ `chest_min_from_start` do começo e ≥ `chest_min_spacing` entre si, pela semente do mapa (mesma semente, mesmos lugares). Pool `Chests` (baús do mapa + `free_chest_max` grátis). Preço `chest_price(n) = round(chest_base_price × chest_price_mult^n)`; abrir um pago sobe o preço de todos; grátis não cobram nem contam.

**Reinício de fase** mantém ouro, itens, baús e preço (como a D-157); **partida nova** começa do zero; nada vai ao save.

## 7. Efeitos especiais (no `Player`)

- `get_crit_chance()`, `get_crit_mult()`; cada ataque sorteia o crítico (RNG próprio semeado) e o evento `combat/player_attack_landed` ganha `"crit": bool` (com `dmg` já multiplicado).
- `get_attack_bounces()` = saltos da arma + `ricochete`; o dano dos saltos do item usa o `bounce_damage_mult` da arma, ou o dos dados se a arma não salta.
- `get_extra_shots()`; cada ataque dispara também em até N outros inimigos vivos no alcance (os mais perto) com `extra_shot_damage_mult`.
- `get_dodge_chance()`; acerto esquivado: log `combat/hit_dodged`, não conta como acerto, não reinicia.
- Segunda chance: o primeiro acerto que reiniciaria a fase (ou mataria no Survivor) é anulado e dá `second_chance_seconds` de invulnerabilidade; uma vez por partida.
- Escudos: `escudo_nivel` dá cargas a cada `leveled_up` da fase 2; `escudo_fase` garante 1 carga no começo de cada fase e no reinício; as cargas dos itens nunca passam de `item_shield_max`.
- Cura por abate só no abate da heroína; nunca passa da vida máxima.

## 8. HUD (D-137)

- `GoldCounter` (`Control`): número do ouro (`get_gold()`), textos creme, inteiro na tela, sem cobrir `HudDock`, `XpBar` nem a barra do chefe; não fala em Pérolas.
- `LootItems` (`Control`): um `Control` por item com meta `item_id` e `rarity`, desenhando a cor da raridade (`ColorRect`, `TextureRect`, fonte do `Label` ou `StyleBoxFlat` a ≤ 0,06), número de pilhas quando > 1, nome do item e nome da raridade no texto ou na dica; sem neon; sem nós criados por quadro; mesmas regras de posição.
- Baú: `Label3D` com o preço atual (pago) ou "Grátis"; perto (≤ `chest_open_radius`) mostra a tecla atual de `interact` entre colchetes (ex.: "[G] Abrir"); a cor (`modulate`) muda quando o ouro paga (creme/folha) e quando não paga (terra/creme suave); aberto: rótulo escondido.
- Entrada: ação **`interact`** = **G** (`Rules.KEY_ACTIONS["interact"] = KEY_G`, Input Map, remapeável, nome "Interagir" em `controles.gd`); **clique esquerdo** num baú a ≤ `chest_open_radius` o abre (sem atrapalhar o clique de alvo/attack-move fora do baú).

## 9. Loja e save (fase 1 estendida)

- `ProgressStore.unlocked_items() -> Array`: liberados no começo + comprados (ordem dos dados).
- `shop_state(item_id)`: liberado no começo = `"comprada"`; senão `"liberada"` com a `unlock_mission` concluída, `"travada"` antes. `buy(item_id)` como as peças (preço do item). `owned_items()` inclui os itens comprados (depois das peças da loja). `Progression.shop` **não muda** (as 11 peças da fase 1; os itens vêm do `LootParams`); itens não contam como espaço de arma. Save continua formato 3.
- Loja: um `Button` por item **travado no começo** (os 10), com o nome, a raridade (texto ou dica), a missão que libera (travado), o preço (liberado), "Comprada" depois; mesmas regras visuais da fase 1. Os 10 liberados no começo não aparecem.

## 10. Balanceamento (`BalanceRunner`)

- `var loot: bool = false`. Verdadeiro: tudo do `leveling` da fase 2 **mais** `"loot": true, "loot_auto_collect": true, "loot_auto_open": true, "unlocked_items": <os 20>` (pior caso).
- Resultado ganha `"gold_total"` (ouro ganho na partida, antes de gastar), `"items"` (ids, um por pilha, na ordem), `"item_times"` (relógio de cada item), `"chests_opened"` (pagos), `"item_bonus"` (`{stat: bônus}` no fim). Sem `loot`: 0 / [] / [] / 0 / {}.
- Curva (Médio, Misto/Range/Melee, 8 sementes, normalizado para 5 min): itens **[4, 10]**, ouro **[50, 200]**, baús pagos **[1, 5]**; itens no 1º minuto ≤ 2 em média. Estimativa: ≈8 abates/min × ≈1,4 de ouro + chefes ≈ 18 de ouro/min → ≈90 em 5 min → 3 baús (20 + 27 + 36); + ≈4 baús de chefe + ≈1 de elite + ≈1 do chão ≈ 9 itens.
- Tetos: todo `item_bonus` ≤ teto.
- Faixas (como a fase 2): robô típico vence o próprio nível em **35–90%** nos 4 níveis × 3 submodos, o nível acima não é mais fácil, perfeito vence o Expert (2 sementes). Se sair, o implementador mexe nos dados desta fase (números dos itens, chances, preços, `pressure_weight_by_rarity`, pressão da fase 2), nunca nos testes.
- Determinismo; média ≤ 3,0 s por partida, arquivo < 650 s.

## 11. Fora do escopo dos testes (implementador)

- Arte dos baús, moedas, itens no chão e marca de elite (originais, D-013; estilo A, D-125); animação de abrir; aviso curto do item ganho; som de moeda e baú.
- Tela de resultado com os itens da partida (opcional).

## Leituras do testador (a confirmar pelo gerente)

1. **Sorte só por item** nesta fase: um tomo de sorte mudaria o teste travado da fase 2 ("7 tomos") e o sorteio das cartas; fica para uma emenda se o usuário quiser.
2. **Elite solta baú grátis** (chance 50%), não item direto; o comum solta item direto (2%); o chefe, baú grátis garantido acima do comum. É a leitura de "chance pequena, maior em elites/chefes" + "chefes e elites soltam baú grátis" (D-158).
3. Elites só existem com `loot` ligado (sem itens nada muda).
4. Itens no chão e moedas não somem (como os orbes); itens são raros.
5. Preço do baú sobe só com baús **pagos**; o mesmo preço vale para todos os baús fechados.
6. Robô no pior caso: todos os itens liberados, abre baú pago sempre que pode sem andar.
7. Itens começam com as 6 comuns e 4 incomuns liberadas; raros e lendários só pela loja (dá motivo às missões de Pérolas).
8. Cores das raridades: creme, folha, água fosca e âmbar — tons da clareira (D-125/D-137), não o cinza/verde/azul/roxo/laranja saturado comum no gênero.

## Complemento sugerido para `docs/decisoes.md` (para o gerente juntar à D-158)

> Complemento fase 3 (testador, 2026-12-19): ouro da partida cai dos monstros (separado das Pérolas); 20 itens passivos em 4 raridades (Comum, Incomum, Raro, Lendário; cores creme, folha, água fosca, âmbar), com efeitos em dados (`data/itens_partida.tres`), soma linear com teto por atributo e 5 únicos por partida. Correção do usuário ("os itens são dropados ao matar os monstros"): comum solta item com chance pequena, elite (nova, só com itens) solta baú grátis com chance alta, chefe solta baú grátis garantido (incomum ou melhor); baús no mapa pagos com ouro, preço `20 × 1,35ⁿ`, abertos com G ou clique de perto. Sorte (itens) melhora a raridade (`w × (1+sorte)^i`). 10 itens liberados no começo, 10 na loja (missão de Pérolas libera, Pérolas compram). Pressão dos inimigos conta as pilhas de item por raridade. Robôs com itens: 35–90%. Contrato: `game/tests/CONTRATO_progressao_d158_f3.md`.
