# Contrato: arsenal do Kiting — armadura + armas liberadas por missões (D-116)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-116** (kit = 1 armadura + até 2 armas liberadas; montagem antes da partida; troca com 1 e 2; missões salvas entre partidas; armas deixam de ser coletáveis (refinado pela D-127: podem cair no mapa, só as já liberadas); aprimoramentos continuam; nomes, arte e efeitos originais, D-013), D-031/D-038/D-056/D-069/D-105 (kit de hoje = Traje da Maré), D-093 (armas e aprimoramentos), D-096 (submodos), D-054 (save), D-055/D-029 (balanceamento por bots), D-036 (fases), D-023/D-037 (reinício de fase), D-115 (mundo aberto: nada aqui depende do layout do mapa; inimigos sempre pelo `scenario_setup`).

Plano aprovado (D-116, documento "Plano do Kiting: missões, armas e armaduras") é a fonte da verdade.

## Etapas e testes

A implementação pode entrar por etapas. Cada etapa só precisa dos testes dela (e das anteriores) verdes.

| Etapa | Arquivo | O que prova |
| --- | --- | --- |
| A | `tests/arsenal/test_arsenal_dados.gd` | `data/arsenal.tres`: 7 armas, 4 armaduras, 10 missões, padrões, ações `weapon_1`/`weapon_2`. |
| A | `tests/arsenal/test_missoes_progresso.gd` | `ProgressStore`: contadores, missões, liberações, melhoria, montagem salva, formato 2, migração de saves antigos. |
| A | `tests/arsenal/test_missoes_partida.gd` | A partida conta missões (qualquer submodo), toast, gravação na hora/no fim/ao sair, resultado leva a montagem. |
| A | `tests/arsenal/test_montagem.gd` | Tela de montagem, regras de escolha, menu `Jogar` → montagem → Kiting, `start()`/`Jogar de novo` com a montagem. |
| A | `tests/arsenal/test_troca_de_arma.gd` | Teclas 1 e 2, HUD das armas, reinício de fase, armas fora do mapa. |
| A | `tests/arsenal/test_armadura_traje.gd` | Guarda: Traje da Maré == kit de hoje. |
| B | `tests/arsenal/test_armas_novas.gd` | Disco Bumerangue, Orbe Ricochete (+1 com a melhoria), Lança de Geada; lentidão dos inimigos. |
| C | `tests/arsenal/test_armadura_vento.gd` | Armadura do Vento (usa a lentidão de inimigos da etapa B no rastro do R). |
| C | `tests/arsenal/test_armadura_pedra.gd` | Armadura de Pedra. |
| C | `tests/arsenal/test_armadura_relampago.gd` | Armadura do Relâmpago. |
| D | `tests/balanceamento/test_balanceamento_arsenal_{traje,vento,pedra,relampago}.gd` | Cada armadura × cada arma pelos bots, por elo. |
| — | `tests/_support/arsenal.gd`, `tests/_support/balanceamento_arsenal.gd` | Apoio (não são testes). |

Rodar: `.\scripts\test.ps1 -Dir res://tests/arsenal/` (A–C) e `.\scripts\test.ps1 -Filter test_balanceamento_arsenal_vento` (D, um arquivo por vez; podem rodar em paralelo).

## Dados: `res://data/arsenal.tres`

Recurso com o script `res://src/core/arsenal.gd` (sugestão `class_name Arsenal`):

| Campo | Regra |
| --- | --- |
| `weapons` | as 7 armas, nesta ordem: `jato_agua`, `arco_longo`, `besta_rapida`, `canhao_mare`, `disco_bumerangue`, `orbe_ricochete`, `lanca_geada` |
| `armors` | as 4 armaduras, nesta ordem: `traje_mare`, `armadura_vento`, `armadura_pedra`, `armadura_relampago` |
| `missions` | as 10 missões da tabela abaixo, nesta ordem |
| `default_armor` / `default_weapon` | `"traje_mare"` / `"jato_agua"` |
| `max_weapons` | `2` |
| `near_miss_distance` | `1.0` (m, centro do projétil ao centro dela) |
| `toast_seconds` | em `[2, 6]` |
| `get_weapon(id)`, `get_armor(id)`, `get_mission(id)` | o item com esse id ou `null` |

### Arma (sugestão `res://src/core/weapon_def.gd`)

Campos: `id`, `name` (único; `jato_agua` = "Jato d'Água", `arco_longo` = "Arco Longo", `besta_rapida` = "Besta Rápida", `canhao_mare` = "Canhão da Maré"), `icon` (`Texture2D` ou texto), `color`, `range_mult`, `attack_speed_mult`, `damage_mult`, `projectile_speed_mult`, `aoe_radius`, `pierce` (bool), `returns` (bool), `pierce_width` (m), `bounces` (int), `bounce_radius` (m), `bounce_damage_mult`, `bounce_bonus_per_level` (int), `slow_factor` (multiplicador de velocidade do alvo; 1 = nada), `slow_seconds`.

| id | Regra (tolerâncias nos testes) |
| --- | --- |
| `jato_agua` | tudo 1 / 0 (a arma padrão de hoje) |
| `arco_longo` | alcance 1,4; vel. de ataque 0,85; dano 1,0 (D-093) |
| `besta_rapida` | alcance 1,0; vel. de ataque 1,5; dano 0,7 (D-093) |
| `canhao_mare` | vel. de ataque 0,8; dano 1,4; projétil `[0,4, 0,8]`; área `[1,5, 3,0]` m (D-093) |
| `disco_bumerangue` | `pierce` e `returns`; `pierce_width` `[0,3, 1,2]`; alcance `[0,8, 1,3]`; dano `[0,5, 1,0]`; vel. de ataque `[0,6, 1,1]` |
| `orbe_ricochete` | `bounces = 3`; `bounce_bonus_per_level = 1`; `bounce_radius` `[3, 6]`; `bounce_damage_mult` `[0,5, 0,85]`; dano `[0,7, 1,1]` |
| `lanca_geada` | dano `[0,85, 1,15]`; `slow_factor = 0,7`; `slow_seconds = 1,5` |

Os campos que a arma não usa ficam neutros (`pierce=false`, `bounces=0`, `slow_factor=1`, `aoe_radius=0`).

### Armadura (sugestão `res://src/core/armor_def.gd`)

Campos: `id`, `name` (único; `traje_mare` = "Traje da Maré"), `color` (distância RGB ≥ 0,25 entre quaisquer duas), `slot_names` (`Dictionary` com `q`, `w`, `e`, `r`, `passive`, todos não vazios), `params` (`Dictionary` de números, chaves abaixo), `kit` (`KitParams`; o Traje aponta para `res://data/kit_jogavel.tres`, as outras podem deixar `null`).

Traje da Maré: `slot_names` = Deslize, Correnteza, Escudo da Maré, Hora da Cheia, Ressaca; `params` pode ficar vazio (os números são os do `kit_jogavel.tres`).

`params` de cada armadura nova (os testes conferem com tolerância; o resto é livre):

| Armadura | Chaves |
| --- | --- |
| `armadura_vento` | `q_distance` 4,0; `q_charges` 2; `q_charge_seconds` [2, 8]; `q_seconds` [0,15, 0,5]; `w_speed_mult` 1,6; `w_seconds` 2,5; `w_cooldown` [6, 16]; `e_immune_seconds` 0,4; `e_step_distance` [1, 2,5]; `e_cooldown` [4, 12]; `r_seconds` 6; `r_cooldown_mult` 0,5; `r_trail_slow_factor` [0,5, 0,85]; `r_trail_seconds` [1, 4]; `r_trail_width` [0,6, 2]; `r_cooldown` [30, 60]; `passive_cdr_seconds` 1,0 |
| `armadura_pedra` | `q_charge_distance` [1,5, 3]; `q_push_distance` [2, 4]; `q_push_width` [0,8, 2]; `q_cooldown` [3, 10]; `w_damage_taken_mult` 0,6; `w_seconds` 3; `w_cooldown` [8, 18]; `e_reflect_seconds` 3; `e_reflect_damage_mult` [0,25, 2]; `e_cooldown` [6, 14]; `r_seconds` 8; `r_hp_mult` 1,2; `r_cooldown` [30, 70]; `passive_hit_cooldown` 20 |
| `armadura_relampago` | `q_blink_distance` 3,0; `q_cooldown` [3, 10]; `w_seconds` 4; `w_chain_count` 2; `w_chain_radius` [3, 6]; `w_chain_damage_mult` [0,3, 1]; `w_cooldown` [8, 18]; `e_shield_seconds` 2; `e_bolt_damage_mult` [0,3, 2]; `e_cooldown` [6, 14]; `r_seconds` 6; `r_stun_seconds` 0,3; `r_cooldown` [30, 70]; `passive_hits` 3; `passive_aoe_radius` [1,5, 4]; `passive_aoe_damage_mult` [0,3, 1,5] |

Toda armadura mantém o **D Flash** e o **F Curar** com os números do `kit_jogavel.tres`, e o Q dela desloca a heroína (≥ 1,5 m): duas ferramentas de desvio (D-116).

### Missões (`res://src/core/mission_def.gd`)

Campos: `id`, `name` (único), `description`, `stat`, `target`, `reward`, `reward_kind` (`"arma"`, `"armadura"` ou `"melhoria"`).

| # | id | stat | target | reward | kind |
| --- | --- | --- | --- | --- | --- |
| 1 | `abates_50` | `kills` | 50 | `arco_longo` | arma |
| 2 | `fase_3` | `phase_won_any` | 3 | `besta_rapida` | arma |
| 3 | `quase_40` | `near_misses` | 40 | `armadura_vento` | armadura |
| 4 | `bloqueios_30` | `e_blocks` | 30 | `canhao_mare` | arma |
| 5 | `survivor_3min` | `survivor_seconds` | 180 | `armadura_pedra` | armadura |
| 6 | `fase_sem_acerto` | `flawless_phases` | 1 | `disco_bumerangue` | arma |
| 7 | `abates_300` | `kills` | 300 | `armadura_relampago` | armadura |
| 8 | `melee_fase_5` | `phase_won_melee` | 5 | `orbe_ricochete` | arma |
| 9 | `range_fase_5` | `phase_won_range` | 5 | `orbe_ricochete` | melhoria (+1 ricochete) |
| 10 | `survivor_6min` | `survivor_seconds` | 360 | `lanca_geada` | arma |

Contadores: **soma** `kills`, `near_misses`, `e_blocks`, `flawless_phases`; **máximo** `phase_won_any`, `phase_won_misto`, `phase_won_range`, `phase_won_melee`, `survivor_seconds`. Uma missão está feita quando o contador chega ao alvo.

### Mapa e teclas

- `res://data/coletaveis_kiting.tres`: **D-127 (refina)** `items` tem os 3 aprimoramentos (`velocidade`, `recarga`, `ataque`) e, se o implementador quiser, itens `kind = "arma"` só com ids das 7 armas do arsenal; as armas só caem no mapa se já estiverem liberadas pelas missões (com o save novo, nenhuma além da padrão). Antes (D-116 original): só os 3 aprimoramentos, nenhuma arma no mapa. `default_weapon_name` deixa de ser exigido (o nome vem do arsenal). Detalhes em `CONTRATO_coletaveis_kiting.md`, seção D-127.
- `Rules.KEY_ACTIONS`: `"weapon_1": KEY_1`, `"weapon_2": KEY_2`, e as ações no Input Map (`project.godot`); remapeáveis como as outras (`KeyBindings`).

## ProgressStore (`src/core/progress_store.gd`)

Formato do save passa para **2**: chaves novas `"missions": {"stats": {<stat>: número}, "done": [ids]}` e `"loadout": {"armor": id, "weapons": [ids]}`; todas as chaves antigas continuam e sobrevivem a qualquer gravação.

| Método | Contrato |
| --- | --- |
| `add_mission_stats(delta: Dictionary) -> Array` | soma/máximo por contador (tabela acima), marca as missões que chegaram ao alvo, libera as recompensas, grava, e devolve só os ids **novos**, na ordem das missões |
| `mission_stat(key) -> float` | valor do contador (0 sem dado) |
| `mission_progress(id) -> float` | `min(contador, alvo)` |
| `is_mission_done(id)`, `completed_missions() -> Array` | missões feitas (ids conhecidos) |
| `unlocked_weapons() -> Array`, `unlocked_armors() -> Array`, `is_unlocked(id) -> bool` | padrão (`jato_agua`, `traje_mare`) + recompensas das missões feitas (kind arma/armadura). Id desconhecido = false |
| `weapon_level(id) -> int` | níveis de melhoria (missão 9 → `orbe_ricochete` = 1); a melhoria fica guardada mesmo com a arma ainda travada |
| `loadout() -> Dictionary` | `{"armor", "weapons"}`; padrão `{"traje_mare", ["jato_agua"]}`; salvo inválido/travado = padrão |
| `set_loadout(armor, weapons: Array) -> bool` | recusa (false, nada muda) armadura desconhecida/travada, 0 ou > 2 armas, arma repetida, desconhecida ou travada; aceita e grava (ordem = arma 1, arma 2) |

Leitura (`reload`): contadores não numéricos ou negativos = 0; `done` inválido = vazio; ids desconhecidos ignorados; **contador ≥ alvo marca a missão como feita** (sem toast).

**Migração** (save sem `missions`, formato 1): tudo o que existia continua (maior elo, duração, submodo, recorde, histórico) e o histórico dá crédito retroativo do que ele prova: `phase_won_<submodo>` e `phase_won_any` pelo maior `stats.phases_cleared` dos registros do Kiting (registro sem `submode` = Misto), `survivor_seconds` pelo `survivor_best`, `kills` pela soma de `stats.kills` dos registros do Survivor. As missões cobertas ficam feitas (sem toast). Gravar converte para o formato 2.

## Montagem e Flow

- **Tela** `res://src/ui/montagem.tscn` (script `montagem.gd`), navegável como as outras (D-047): sinal `scene_requested(next)`, `auto_navigate`.
  - `setup(cfg)`: `{"elo", "submode", "duration_s"}` vindos do menu (Survivor sem `duration_s`). Abre com `ProgressStore.new().loadout()`.
  - `get_armor() -> String`, `select_armor(id) -> bool` (false para travada/desconhecida).
  - `get_weapons() -> Array` (ordem de escolha), `toggle_weapon(id) -> bool`: tira se está escolhida e sobra outra (nunca fica vazia); põe se está liberada e há menos de 2; senão false.
  - Um `Button` por armadura e por arma, com o nome no texto; travados visíveis e `disabled`; o item travado mostra o nome da missão que o libera (no texto, no `tooltip_text` ou na tela). Apertar o botão = `select_armor`/`toggle_weapon`.
  - `confirm() -> Node`: grava `set_loadout`, monta o Kiting com `Flow.build_mode` (elo, submodo, duração do `setup` + `armor`, `weapons`, `weapon_levels`), emite `scene_requested` uma vez e devolve o nó. Botão **"Começar"**.
  - `back()`: volta ao menu. Botão **"Voltar"**.
- **Menu**: o botão **"Jogar"** chama `open_loadout()`, que emite a montagem com as escolhas do menu (elo, submodo, duração). `start()` continua existindo e abre o Kiting direto com a montagem salva (os testes travados do menu/duração/submodos usam `start()`).
- **Resultado**: o resultado do Kiting leva `"armor"` e `"weapons"`; "Jogar de novo" e "Próximo elo" repetem a mesma montagem.

## Modo Kiting (`kiting_mode.gd`)

`scenario_setup` aceita:

| Chave | Regra |
| --- | --- |
| `armor` | id; ausente ou desconhecido = `traje_mare` |
| `weapons` | Array de ids; desconhecidos saem; no máximo os 2 primeiros; vazio/ausente = `["jato_agua"]` |
| `weapon_levels` | `Dictionary` id → nível (ex.: `{"orbe_ricochete": 1}`); ausente = `{}` |

O modo **não** confere liberação (cenários, testes e bots podem usar qualquer combinação) e **não** lê a montagem salva sozinho (sem chaves = Traje + Jato, determinístico).

Métodos novos: `get_armor_id()`, `get_weapon_ids() -> Array`, `get_weapon_levels() -> Dictionary`, `get_match_mission_stats() -> Dictionary` (contadores desta partida, chaves da tabela), `get_mission_toast() -> Control`, `fire_shot(from: Vector3, to: Vector3, by := "test") -> Node3D` (um tiro de fogo como o do atirador, para testes, igual ao `fire_stun`).

### Missões na partida

- Conta em qualquer submodo: `kills` (inimigo morto pela heroína, `by_player`), `near_misses`, `e_blocks` (cada projétil bloqueado pelo E de qualquer armadura, inclusive refletido), `phase_won_any`/`phase_won_<submodo>` (ao vencer a fase n), `flawless_phases` (fase vencida sem nenhum `hit_taken` desde que ela começou pela primeira vez; reinício não zera), `survivor_seconds` (tempo do Survivor, ao vivo).
- **Quase-acerto**: projétil de monstro (fogo ou atordoante) que acaba sem acertar nem ser bloqueado e cuja menor distância no chão ao centro dela foi ≤ `near_miss_distance`. Log `combat/near_miss {by, distance}`.
- A missão completa **na hora** (contador salvo + desta partida ≥ alvo): log `mission/completed {id, reward}`, toast, e a conclusão/liberação gravadas no save na hora.
- **Toast** (`get_mission_toast()`, um `Control` no HUD): visível com o nome da missão e o nome da recompensa por `toast_seconds`, depois some; várias missões juntas entram em fila (uma por vez).
- Os contadores da partida vão para o save no fim da partida, ao voltar ao menu e quando o modo sai da árvore (sem gravar a cada abate, D-002).

## Heroína (`player.gd`)

| Método | Contrato |
| --- | --- |
| `set_armor(armor)` / `get_armor_id()` | armadura (`null` = Traje) |
| `set_weapons(defs: Array)` / `get_weapon_ids()` | as armas da montagem; a arma 1 vai para a mão |
| `select_weapon(slot: int)` / `get_weapon_slot()` | troca (slot 0 ou 1) na hora, sem recarga, sem mexer no tempo do ataque; slot inexistente ou o da mão = nada. Log `weapon/switch {from, to, slot}` |
| `get_weapon_id()` | id da arma na mão (`"jato_agua"` padrão; antes `"padrao"`) |
| `equip_weapon(def)` | continua (D-093): `null` = Jato d'Água |
| `get_attack_bounces()` | `bounces + nível × bounce_bonus_per_level` da arma na mão |
| `cast_e(target: Variant = null)` | o argumento pode ser um ponto (`Vector3`, direção do passo da esquiva do Vento) |
| `get_q_charges()`, `passes_through_units()`, `is_immune()` | Vento |

Teclas: `weapon_1`/`weapon_2` chamam `select_weapon(0/1)`. Reinício de fase: a montagem e a arma na mão continuam; aprimoramentos acabam (D-037).

HUD: `WeaponLabel` (nome da arma na mão, acompanha a troca) e `WeaponSlots` (`Control`) com o nome de cada arma da montagem e a tecla (`1`, `2`); com uma arma, sem o `2`. A barra de habilidades mostra os `slot_names` da armadura (e "Flash"). Detalhe visual: nó **`ArmorDetail`** descendente da heroína com material (albedo ou emissão) da `color` da armadura (distância RGB < 0,1).

### Traje da Maré (guarda)

Sem montagem ou com `traje_mare` + `jato_agua`: recargas, dano, alcance, intervalo, velocidade, projétil e área idênticos; `kit` = `kit_jogavel.tres`; Q 2,5 m fortalece; W +40%; E escudo; R +30; Ressaca no 3º acerto; os nomes de hoje na barra. Os testes travados de `tests/kit/`, `tests/hud/` e `tests/kiting/` continuam valendo.

### Armas novas (etapa B)

- **Disco Bumerangue**: o disco sai na direção do alvo até `get_attack_range()` e volta até ela; todo inimigo vivo a até `pierce_width` (+ corpo) da linha leva `attack_damage()` na ida e de novo na volta (no máximo uma vez por trecho); além do alcance, nada.
- **Orbe Ricochete**: acerta o alvo e salta para o inimigo vivo mais próximo ainda não atingido a até `bounce_radius` (centro a centro) do último atingido, até `get_attack_bounces()` saltos; o salto k causa `attack_damage() × bounce_damage_mult^k`.
- **Lança de Geada**: no acerto, `apply_slow(slow_factor, slow_seconds)` no alvo (renova, não acumula).
- **Inimigos** (`Unit`/`KitingEnemy`): `apply_slow(factor, seconds)`, `is_slowed()`, `get_slow_factor()` (1 sem lentidão); a velocidade real de andar é `move_speed × fator`.

### Armaduras novas (etapa C)

- **Vento** — Q: deslize de `q_distance` em `q_seconds`, 2 cargas (`get_q_charges()`; cada uma volta em `q_charge_seconds`; `cooldown_remaining("q")` = 0 com carga, senão o tempo até a próxima). W: velocidade × `w_speed_mult` por `w_seconds` e `passes_through_units()` (a separação não a empurra nem empurra inimigos). E: `is_immune()` por `e_immune_seconds` (ignora acertos, projéteis, atordoamento e lentidão) e passo de `e_step_distance` para o ponto. R (Ventania): `cooldown_duration` de q/w/e/d/f × `r_cooldown_mult` por `r_seconds`, e rastro: inimigo a até `r_trail_width` de onde ela passou há menos de `r_trail_seconds` fica com `apply_slow(r_trail_slow_factor, …)`. Passiva: cada quase-acerto tira `passive_cdr_seconds` de todas as recargas em andamento.
- **Pedra** — Q: investida de `q_charge_distance`; quem está à frente, a até `q_push_width` da linha, é empurrado `q_push_distance` (`knock_back`); quem está atrás ou ao lado, não. W: dano recebido × `w_damage_taken_mult` por `w_seconds` (a vida e o `hit_taken` usam o valor reduzido). E: escudo por `e_reflect_seconds` (`is_e_shield_up()`); cada projétil bloqueado volta pelo caminho e causa `attack_damage() × e_reflect_damage_mult` no primeiro inimigo que tocar (log `combat/projectile_reflected`; conta como `e_blocks`). R (Muralha): por `r_seconds` ignora atordoamento, lentidão e gosma; `max_hp` e `hp` × `r_hp_mult`, voltando ao fim (vida limitada ao máximo). Passiva: ignora um acerto (sem vida, sem contar, sem reiniciar a fase; log `combat/hit_ignored`) e só volta `passive_hit_cooldown` s depois.
- **Relâmpago** — Q: teleporte instantâneo de `q_blink_distance` que fortalece o próximo ataque; se esse ataque acertar, a recarga do Q zera. W: por `w_seconds` cada ataque encadeia em até `w_chain_count` outros inimigos a até `w_chain_radius` do alvo, com `attack_damage() × w_chain_damage_mult`. E: escudo de `e_shield_seconds`; cada bloqueio dispara um raio em quem atirou (para `fire_shot` de teste: o inimigo vivo mais perto do ponto de saída, a até 1,5 m) com `attack_damage() × e_bolt_damage_mult` (log `combat/e_bolt`; conta como `e_blocks`). R (Tempestade): por `r_seconds` cada acerto atordoa o alvo `r_stun_seconds`. Passiva: no `passive_hits`-ésimo acerto seguido no mesmo alvo, todo inimigo vivo a até `passive_aoe_radius` do alvo leva `attack_damage() × passive_aoe_damage_mult` (um evento de dano separado).
- Fora do Traje não há Ressaca (o 3º acerto é igual ao 1º).

## Balanceamento (etapa D)

`BalanceRunner.run_kiting_loadout(parent, elo, reaction_ms, accuracy, seed, submode, armor, weapon) -> Dictionary`: como `run_kiting` (mesmas chaves) + `"armor"` e `"weapon"`; joga com `{"armor": armor, "weapons": [weapon]}` no `scenario_setup`. `run_kiting` não muda (assinatura travada). O bot continua o mesmo e não conhece a montagem.

Por armadura (um arquivo cada) e para cada uma das 7 armas, no Misto, com a tabela de reação/precisão do `CONTRATO_balanceamento.md`, 3 sementes:
- **possível**: em Ferro, Ouro e Desafiante, o bot típico daquele elo vence o próprio elo em ≥ 1 de 3; e o bot perfeito vence o Desafiante (semente 1);
- **não trivial**: somando os 3 elos, o bot típico não vence as 9; e o bot típico de Ferro e o de Ouro não vencem as 3 dois elos acima (Prata, Esmeralda);
- guarda (arquivo do Traje): `run_kiting_loadout(..., "traje_mare", "jato_agua")` dá exatamente a mesma partida que `run_kiting` (sementes 1 e 2, Ouro);
- teto de 400 s por arquivo (~115 partidas).

O implementador pode ajustar números de armas/armaduras dentro das tolerâncias para passar; não pode mudar a tabela de reação, a precisão, as sementes, o bot nem os números do Misto padrão.

## Testes travados alterados

| Arquivo | Mudança | Por quê |
| --- | --- | --- |
| `tests/kiting/test_coletaveis_kiting.gd` | `DEFAULT_WEAPON` `"padrao"` → `"jato_agua"`; armas lidas do `arsenal.tres` (`_weapon`, e `_item` encaminha ids de arma); `test_dados_existem…` exige só os 3 aprimoramentos; `default_weapon_name` deixa de ser exigido; `test_dados_armas_da_d093` sem `kind`; `test_arma_troca_ao_pegar_outra_e_loga` → `test_arma_troca_com_equip_weapon_e_loga` (sem coleta); `test_reinicio_de_fase_volta_a_arma_padrao…` → `test_reinicio_de_fase_mantem_a_arma…`; som, névoa e visual usam aprimoramentos | D-116: armas não são mais coletáveis, a arma padrão é o Jato d'Água do arsenal e vem da montagem |
| `tests/kiting/test_coletaveis_kiting.gd` (D-127) | `test_dados_existem…`: em vez de "só os 3 aprimoramentos", os 3 aprimoramentos estão nos dados e o que sobra é `kind = "arma"` com id do arsenal; faixa de `respawn_seconds` `[15, 60]` → `[60, 120]`; `test_modo_monta_os_itens_dos_dados` espera os pontos dos dados sem os de arma (save novo: só o padrão liberado) | D-127: as armas podem cair no mapa se liberadas; o reaparecimento passa a 60 s ou mais; a D-116 dizia "o mapa só tem os 3 aprimoramentos" |
| `tests/arsenal/test_troca_de_arma.gd` (D-127) | `test_coletaveis_do_mapa_sao_so_aprimoramentos` → `test_coletaveis_do_mapa_so_tem_armas_do_arsenal_e_os_aprimoramentos`: não exige mais "nenhuma arma", exige os 3 aprimoramentos e que toda arma seja do arsenal; `test_passar_pelos_itens_nunca_troca_a_arma` não muda (com o save novo nenhuma arma cai) | D-127 (refina a D-116): armas liberadas podem cair |
| `tests/ui/test_menu.gd` | `test_botao_jogar_carrega_kiting_com_o_elo`: `Jogar` abre a montagem e `Começar` abre o Kiting com o elo | D-116: a tela de montagem vem antes da partida |

Os números das armas da D-093 continuam os mesmos (só mudaram de arquivo).

## Leituras do testador (a confirmar pelo gerente)

1. Reinício de fase **mantém** a arma na mão (a D-093 voltava à padrão); aprimoramentos acabam.
2. "Vencer a fase 3" = limpar a fase 3 ou uma posterior (contador de máximo); começar numa fase alta pelo cenário vale.
3. "Fase sem levar acerto" = sem `hit_taken` desde o primeiro início daquela fase (acerto bloqueado/ignorado não conta); Survivor não tem fases.
4. A melhoria do Orbe (missão 9) fica guardada mesmo antes da missão 8 liberar o Orbe.
5. Migração com crédito retroativo do histórico (fases por submodo, recorde e abates do Survivor); quase-acertos, bloqueios e fases sem acerto não existiam no save e começam em 0.
6. O Canhão mantém −20% de velocidade de ataque da D-093 (o plano só cita projétil lento, área e +40%).
7. Todas as armaduras mantêm também o F Curar (o plano só cita o D Flash).
8. O bot de balanceamento não usa habilidades (como hoje): as armaduras só pesam pela passiva e pelos números; se o usuário quiser que o bot use Q/W/E/R, isso é uma mudança no bot com outro contrato.
9. `menu.start()` continua abrindo o Kiting direto (com a montagem salva); só o botão "Jogar" passa pela montagem.
10. Os números sem valor no plano (recargas, distâncias da Pedra, raios do Relâmpago etc.) são propostas do testador com faixa larga; o implementador escolhe dentro da faixa.

## Nota (2026-12-18): testes ajustados por decisões posteriores
- **D-137 (HUD limpo)**: o nome da habilidade saiu da tela e fica no `Label` escondido do slot. `check_hud_names` (`tests/_support/arsenal.gd`, usado pelos testes de HUD do Vento, da Pedra e do Relâmpago) e `test_hud_do_traje_com_os_nomes_de_hoje` passam a conferir o texto dos Labels do slot (visíveis ou não, via `slot_label_text`) e o `get_ability_id()` igual ao `slot_icons` da armadura, sem exigir visibilidade. O D continua "Flash".
- **D-138 (formações)**: `test_inimigo_lento_anda_mais_devagar_de_verdade` tira o inimigo único da formação (`leave_formation()` e `_formation = null` no modo) para ele perseguir e a razão lento/normal valer 70%; a mensagem usa `%%` (o `%` solto quebrava a formatação).
