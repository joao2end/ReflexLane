# Contrato: armas e aprimoramentos coletaveis no Kiting (D-093)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita `tests/kiting/test_coletaveis_kiting.gd`; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-093** (itens coletaveis em pontos fixos fora da clareira central; armas, uma por vez; aprimoramentos de 20 s que renovam; reaparecem; giram/brilham; so aparecem quando visiveis; icone e som; simulacao de balanceamento sem itens; Reflexo sem itens), D-074 (mapa explorável), D-075/D-078 (nevoa: o que esta fora da visao nao e desenhado), D-067 (recarga das cartas, `cooldown_mult`), D-069 (W), D-023/D-037 (reinicio de fase), D-055/D-029 (balanceamento por bots), D-002 (performance), D-044 (HUD).

Rodar: `.\scripts\test.ps1 -Filter test_coletaveis_kiting`.

## Dados: `res://data/coletaveis_kiting.tres`

Recurso com o script `res://src/core/pickup_set.gd` (sugestao `class_name PickupSet`):

| Campo | Regra |
| --- | --- |
| `items` | exatamente 6 itens (`res://src/core/pickup_item.gd`, sugestao `class_name PickupItem`), ids abaixo |
| `spawns` | `Array` de `Dictionary` `{"item": <id>, "x": float, "z": float}`: pontos fixos do mapa |
| `respawn_seconds` | segundos ate o item coletado reaparecer, em `[15, 60]` |
| `pickup_radius` | distancia no chao (m) heroina–item que coleta, em `[0,8, 2,0]` |
| `buff_seconds` | `20.0` (D-093) |
| `default_weapon_name` | nome da arma padrao (HUD), nao vazio e diferente dos itens |
| `get_item(id) -> Resource` | o item com esse id (ou null) |

Os percentuais sao os mesmos em todo elo (numeros da D-093). Campos extras por elo podem existir, mas nao sao exigidos.

### Item (`pickup_item.gd`)

Todos: `id`, `kind` (`"arma"` ou `"aprimoramento"`), `name` (nao vazio, unico), `icon` (`Texture2D` ou texto nao vazio), `color` (`Color`), `sound` (evento que existe em `res://data/sons.tres`; armas e aprimoramentos usam sons diferentes; arquivos novos precisam de credito em `CREDITOS.md`, testes de som existentes).

Armas (`kind = "arma"`): `range_mult`, `attack_speed_mult`, `damage_mult`, `projectile_speed_mult`, `aoe_radius`.

| id | range_mult | attack_speed_mult | damage_mult | projectile_speed_mult | aoe_radius |
| --- | --- | --- | --- | --- | --- |
| `arco_longo` | 1,4 | 0,85 | 1,0 | 1,0 | 0 |
| `besta_rapida` | 1,0 | 1,5 | 0,7 | 1,0 | 0 |
| `canhao_mare` | 1,0 | 0,8 | 1,4 | em `[0,4, 0,8]` | em `[1,5, 3,0]` m |

Aprimoramentos (`kind = "aprimoramento"`): `buff_stat`, `buff_mult`.

| id | buff_stat | buff_mult |
| --- | --- | --- |
| `velocidade` | `move_speed` | 1,25 |
| `recarga` | `cooldown_mult` | 0,7 |
| `ataque` | `attack_speed` | 1,3 |

### Pontos (`spawns`)
- Entre 6 e 24 pontos; cada um dos 6 ids aparece em pelo menos um.
- Fora da clareira central: `max(|x|, |z|) >= 15 + pickup_radius`.
- Dentro de `get_map_bounds()` com 1 m de folga; andavel no centro e a 0,5 m em 8 direcoes (nao encosta em obstaculo/parede).
- Pelo menos 4 m entre dois pontos; pelo menos 3 quadrantes do mapa com item.
- A heroina, saindo de (0, 0) com `command_move` ate o ponto, chega e coleta em `(3·d + 12)/move_speed + 3 s`.

## Modo Kiting (`kiting_mode.gd`)

`scenario_setup`:

| Chave | Valores |
| --- | --- |
| `pickups` | bool, padrao `true`. `false`: nada e montado (`get_pickups()` devolve `null`, nenhum no `Pickups`, nenhum log `pickup`). |
| `pickup_respawn_seconds` | float, so testes: substitui `respawn_seconds` |

- `get_pickups() -> Node`: no **`Pickups`**, filho direto do modo (fora do `Arena3D`: a geometria do mapa continua igual ao layout, CONTRATO_mapa_kiting.md), script `res://src/modes/kiting/kiting_pickups.gd`. Um item por ponto, na ordem de `spawns`:
  - `get_count() -> int`, `get_item_id(i) -> String`, `get_point(i) -> Vector3` (x, z do dado; y = `get_ground_height`), `is_available(i) -> bool` (comeca `true`), `get_respawn_left(i) -> float` (0 quando disponivel), `get_visual(i) -> Node3D` (descendente de `Pickups`).
- **Coleta**: a cada frame de fisica, item disponivel com a heroina (ativa, partida rodando) a distancia no chao `<= pickup_radius` e coletado em ate 2 frames. Fora do raio, nada. Coletar: aplica o item na heroina, esconde o visual, poe `get_respawn_left(i) = respawn_seconds` (ou o override), toca `Sfx.play(item.sound)` uma vez e loga.
- **Reaparecimento**: o tempo desce com o passo fixo de fisica; em `respawn_seconds` (+2 frames) o item volta disponivel e loga. Se a heroina estiver em cima, e coletado de novo (e assim que se renova um aprimoramento parado em cima).
- Deterministico: mesmos pontos e mesmo frame de reaparecimento em duas partidas.
- Reinicio de fase (D-023/D-037): a heroina volta com a **arma padrao** e sem aprimoramentos ativos. A disponibilidade dos itens no mapa nao e reiniciada. Ao vencer uma fase a arma continua.

### Log (categoria `pickup`)

| Evento | Dados |
| --- | --- |
| `collected` | `id`, `kind`, `index`, `x`, `z` |
| `respawned` | `id`, `index` |
| `weapon_change` | `from`, `to` (ids; `"padrao"` = arma padrao). Pegar a mesma arma que ja esta na mao nao loga. |
| `buff_start` | `id`, `seconds` (a cada coleta, inclusive renovacao) |
| `buff_end` | `id` (quando o tempo acaba; renovar nao encerra) |

## Heroina (`player.gd`)

`attack_range`, `attack_cooldown`, `base_attack_damage` e `move_speed` continuam sendo os valores **base** do elo (nao mudam com itens). Novos metodos:

| Metodo | Contrato |
| --- | --- |
| `equip_weapon(item)` | equipa a arma (`null` = padrao); substitui a anterior |
| `get_weapon_id() -> String` | id da arma; `"padrao"` sem arma |
| `start_buff(item, seconds)` | liga/renova o aprimoramento por `seconds` (renovar so volta o tempo para `seconds`; o efeito nunca acumula) |
| `get_buff_time_left(id) -> float` | segundos restantes (0 = inativo) |
| `get_attack_range()` | `attack_range × range_mult` |
| `get_attack_interval()` | `attack_cooldown / (attack_speed_mult × (1,3 se "ataque" ativo))` |
| `attack_damage()` | `(base_attack_damage + bonus do R) × damage_mult` (bonus do Q e verdadeiro do W somam fora) |
| `get_attack_projectile_speed()` | `kit.attack_projectile_speed × projectile_speed_mult` |
| `get_attack_aoe_radius()` | `aoe_radius` da arma (0 sem area) |
| `current_move_speed()` | a formula atual (D-069) × 1,25 com `velocidade` ativo |
| `cooldown_duration(slot)` | a formula atual (base × `cooldown_mult`, D-067) × 0,7 com `recarga` ativo, nos 6 slots |

Comportamento real (medido em frames de fisica): ataca de `get_attack_range()` sem andar; o ataque poe `attack_cooldown_remaining() = get_attack_interval()` e o proximo sai nesse tempo; o 1o acerto tira `attack_damage()` de vida; o projetil do canhao demora mais a chegar; no acerto do canhao, todo inimigo vivo a ate `aoe_radius` (no chao) do alvo leva o mesmo dano, quem esta fora nao; as outras armas so acertam o alvo. Velocidade de andar e recargas reais seguem as formulas.

## Visual, nevoa e HUD

- Cada item tem pelo menos um desenho emissivo (`BaseMaterial3D` com `emission_enabled` ou `ShaderMaterial`); dois ids diferentes tem forma (classe/tamanho do mesh) ou cor de emissao (distancia RGB >= 0,15) diferentes. Visivel, o visual gira ou flutua (a transformacao global de algum desenho muda em 20 frames).
- Nevoa (D-075/D-078): visual de item fora da visao (`FogOfWar.is_point_visible`) nao e desenhado; dentro da visao e disponivel, e desenhado; coletado, nunca. Fora da visao pode nem animar (economia, D-075).
- Pre-aquecimento: materiais e cenas dos itens entram em `get_prewarm_list()` (o teste existente `test_preaquecimento.gd` cobra isso).
- HUD (no modo, achados por `find_child`): `WeaponLabel` (`Label`, visivel, texto contem o `name` da arma ou `default_weapon_name`); `WeaponIcon` (`TextureRect` com textura ou `Label` com texto; conteudo diferente para cada uma das 4 armas); `BuffTimers` (`Control`) com um `Label` visivel por aprimoramento ativo, cujo texto contem o `name` dele e os segundos restantes (`ceili`, tolerancia de 1 s); acabou, o label some.

## Performance (D-002)

- Itens em pool: coletar e reaparecer nao cria nem apaga nos sob `Pickups` (os mesmos objetos).
- As funcoes por frame de `kiting_pickups.gd` (`_process`, `_physics_process`, `tick*`, `update*`, `refresh*`) nao alocam (mesma regex de `test_nevoa_guerra.gd`).
- O gerente roda o perf do mapa antes de juntar (precisa continuar PERF OK):
  ```powershell
  .\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
  ```

## Balanceamento e Reflexo

- `BalanceRunner._start` cria o Kiting com `"pickups": false` (a tabela de balanceamento validada nao muda; os testes de `tests/balanceamento/` continuam iguais e verdes). O `KitingBot` nao conhece itens.
- O Reflexo nao tem itens (nenhum no `Pickups`, nenhum log `pickup`); a heroina la fica com a arma padrao.

## Leituras do testador (a confirmar pelo gerente)

- Aprimoramentos tambem acabam no reinicio de fase (D-037: tudo volta ao inicio da fase); a decisao so fala da arma.
- `attack_speed` e multiplicador de velocidade de ataque: intervalo = base / produto dos multiplicadores (+50% => intervalo / 1,5).
- O aprimoramento de recarga multiplica com as cartas (`cooldown_mult`) e com a recarga base; nao muda recargas ja em andamento.
- "Aparecem no minimapa da nevoa so quando visiveis": nao ha minimapa; lido como "escondidos pela nevoa fora da visao".

## D-115 (mundo aberto)

O Kiting virou um mundo aberto gerado por semente e montado por blocos ativos. O que mudou neste contrato e nos testes dele esta em `tests/CONTRATO_mundo_aberto.md` (secao "Testes travados ajustados").

## D-116 (armadura + armas por missoes)

As armas deixam de ser coletaveis (**refinado pela D-127**, secao no fim: podem cair no mapa, so as ja liberadas): o mapa so tem os 3 aprimoramentos, as armas (mesmos numeros da D-093) vivem em `res://data/arsenal.tres` e entram pela montagem; a arma padrao e o Jato d'Agua (`"jato_agua"`) e o reinicio de fase mantem a arma na mao. O que mudou nos testes deste contrato esta em `tests/CONTRATO_arsenal_d116.md` (secao "Testes travados alterados").


## D-127 (menos itens, arma no chao com o modelo da mao, armas so se liberadas)

Escrito pelo testador antes do codigo (D-018). Testes: `tests/kiting/test_coletaveis_d127.gd` (novo) e os ajustes de `test_coletaveis_kiting.gd` e `tests/arsenal/test_troca_de_arma.gd` (tabela em `CONTRATO_arsenal_d116.md`, "Testes travados alterados"). Decisao: **D-127** (refina D-093/D-116/D-120).

Rodar: `.\scripts\test.ps1 -Filter test_coletaveis_d127`.

### 1. Menos itens
- `PickupSet.max_items` (int, dados): teto de itens ao mesmo tempo no mapa, em `[1, 6]` (antes: 12 pontos; no maximo metade).
- `spawns` tem no maximo `max_items` pontos (e portanto no maximo 6). Os 3 aprimoramentos aparecem em pelo menos um ponto. Pontos de arma entram na mesma lista (um ponto de arma so ganha vida se a arma estiver liberada, abaixo).
- `KitingPickups.get_count()` nunca passa de `max_items`, com qualquer conjunto de armas liberadas; os 3 aprimoramentos ficam sempre no mapa (as armas nao os tiram).
- `respawn_seconds >= 60` (a faixa antiga `[15, 60]` do teste de dados passa a `[60, 120]`). Coletar com o tempo dos dados: `get_respawn_left(i)` ~ `respawn_seconds` (>= 60).
- D-115 continua: os itens ficam espalhados perto dela (`scatter_distance`, `scatter_spacing` entre dois itens, em chao andavel); recall e reaparecimento em volta dela seguem as regras de `CONTRATO_mundo_aberto.md` (os testes de `test_mundo_aberto_jogo.gd` ficam como estao, e passam com 6 itens).

### 2. Armas no mapa so se liberadas (concilia D-127 com D-116)
- `scenario_setup` ganha **`unlocked_weapons`** (`Array` de ids de arma). Ausente = as armas liberadas do save (`ProgressStore.unlocked_weapons()`, D-116); com o save novo so o padrao (`jato_agua`). Com a chave, vale a lista dada (o modo nao confere com o save). So testes e cenarios usam a chave; o jogo real nao passa.
- `items`/`spawns` de `coletaveis_kiting.tres` podem ter itens `kind = "arma"`, so com ids das 7 armas do arsenal (`jato_agua`, `arco_longo`, `besta_rapida`, `canhao_mare`, `disco_bumerangue`, `orbe_ricochete`, `lanca_geada`). O modo so monta (`get_count`, `get_item_id`, ...) os pontos de arma **cuja arma esta liberada**; ponto de arma travada nao existe no mapa. O padrao nao precisa cair no mapa (pode, se o implementador quiser).
- Com o save novo: nenhuma arma que nao seja a padrao no mapa; sobram os aprimoramentos (o teste `test_modo_monta_os_itens_dos_dados` filtra os pontos de arma dos dados).
- Com `unlocked_weapons = [jato_agua, arco_longo, canhao_mare]`: so esses ids de arma no mapa (nenhuma Besta, Disco, Orbe ou Lanca) e pelo menos um dos dois novos cai. Com todas liberadas: pelo menos uma arma cai, sempre `get_count() <= max_items`.
- Pegar uma arma do mapa troca a arma da mao (`get_weapon_id()` = a pegada, log `pickup/weapon_change` com `to`, mao mostrando o modelo dela, D-120). Passar pelos itens com o save novo nunca troca a arma (`test_passar_pelos_itens_nunca_troca_a_arma`, D-116).
- `equip_weapon` recebe o que a D-116 definir (hoje `PickupItem`, depois a definicao do arsenal); isso e do implementador, os testes so olham o id e o log.

### 3. Arma no chao = modelo da mao
Para cada item de arma no mapa, `get_visual(i)` tem um no com meta **`modelo`** = o mesmo caminho `res://` que `ItemModels.get_weapon(id).scene` (`modelos_itens.tres`) da para a mao:
- o no tem malhas importadas (`ArrayMesh`), nunca `PrimitiveMesh`, nunca e o `Ring` nem o `Halo`, e e uma instancia propria (nao o no da mao: nao e descendente da heroina); ele usa a **mesma malha** (`Mesh`, mesmo recurso) que o filho `arma = id` do `ArmaNaMao` (as duas cenas vem do mesmo `.glb`);
- `Ring` (toro emissivo) e `Halo` continuam; o modelo continua girando/flutuando e so desenhado a vista (D-075/D-078, regras gerais dos itens);
- tamanho no chao: maior lado entre 0,3 m e 1,6 m (a lanca e o cajado tem 2,2 m na mao: no chao `scale` reduzida; o chao nao herda a pegada da mao, `offset`/`rotation_deg` da mao nao se aplicam);
- pool (D-002): coletar e reaparecer a arma nao cria nem apaga nos sob `Pickups`, e o no do modelo e o mesmo (`get_instance_id` igual); nada de `instantiate`/`load` em tempo de jogo (a regra de nao alocar por frame e os testes de pool da D-093 valem tambem para as armas).
- Os aprimoramentos seguem como na D-120 (`CONTRATO_modelos_d120.md`).

### Leituras do testador (a confirmar pelo gerente)
1. Com o save novo, nenhuma arma no mapa (o padrao nao cai, ou cairia sem efeito). "Nenhuma outra arma" da leitura do gerente fica na forma estrita: nenhuma arma que nao seja a padrao.
2. `max_items` e o teto de itens vivos (`get_count()`), nao um numero de pontos exigido: com o save novo podem ser so os 3 aprimoramentos (ou mais pontos deles, ate o teto).
3. Pegar arma do mapa troca "a arma da mao" (nao o slot): a relacao com o slot 1/2 da montagem fica para a implementacao da D-116 (teste so confere `get_weapon_id()` e o modelo da mao).
4. `unlocked_weapons` e o nome da chave de teste (a D-116 pode ligar o save pelo `ProgressStore`; o padrao sem chave le o save).


## D-133 (itens caem dos inimigos destruidos)

Escrito pelo testador antes do codigo (D-018). Decisao: **D-133** (substitui o espalhamento da D-093/D-115 e o reaparecimento por tempo da D-127; mantem da D-127 o teto <= 6, "so armas liberadas" e "modelo no chao = modelo da mao"). Testes: `tests/kiting/test_drops_d133.gd` (novo); ajustados `test_coletaveis_kiting.gd`, `test_coletaveis_d127.gd`, `test_mundo_aberto_jogo.gd`, `test_mundo_aberto.gd`, `tests/arsenal/test_troca_de_arma.gd` (tabela no fim). Rodar: `.\scripts\test.ps1 -Filter test_drops_d133`.

**O que as secoes acima dizem sobre pontos fixos (`spawns`), espalhamento, `respawn_seconds`, `get_respawn_left`, `respawned`, recall e `scatter_*` esta SUBSTITUIDO por esta secao.**

### 1. Nada surge sozinho
Nenhum item no chao no inicio, nenhum espalhado, nenhum reaparecimento por tempo, nenhum recall ao andar. `get_pickups()` continua existindo com `pickups = true` (o no `Pickups` fica vazio); com `pickups = false` nada e montado (o `BalanceRunner` continua passando `"pickups": false`: os bots nunca veem itens e o balanceamento nao muda).

### 2. Dados (`coletaveis_kiting.tres`, `PickupSet`)
| Campo | Regra |
| --- | --- |
| `max_items` | int em `[4, 6]` (D-127: teto de itens no chao ao mesmo tempo) |
| `drop_chance` | float em `[0.05, 0.35]` (baixa) |
| `drop_chance_by_type` | `Dictionary` tipo-de-inimigo -> chance em `[0, 0.5]`; chaves entre `melee`, `ranged`, `goo`, `stunner`; pode ser vazio; tipo ausente usa `drop_chance` |
| `lifetime_seconds` | float em `[15, 30]` |
| `blink_seconds` | float em `[2, 4]`, menor que `lifetime_seconds` |
| `items` | os 3 aprimoramentos **e** as 6 armas que nao sao a padrao (`arco_longo`, `besta_rapida`, `canhao_mare`, `disco_bumerangue`, `orbe_ricochete`, `lanca_geada`), para qualquer arma liberada poder cair |
| `spawns` | existe e fica **vazio** |
| removidos | `respawn_seconds`, `scatter_distance`, `scatter_spacing`, `recall_distance` nao existem mais |

`pickup_radius` e `buff_seconds` seguem como estavam.

### 3. Queda (`KitingPickups`, chamada pelo modo na morte do inimigo)
- Quando um inimigo morre **pela heroina** (`died(by_player = true)`), sorteia-se com a chance do tipo dele (`drop_chance_by_type[tipo]`, senao `drop_chance`). Morte que nao e da heroina nao solta (leitura do testador).
- O item aparece onde o inimigo morreu, **ajustado** a um ponto andavel com folga de 0,4 m em 8 direcoes, dentro do mapa, alcancavel a pe (`TerrainMap.find_path` chega no ponto). Inimigo sobre ponto nao andavel: o item cai no ponto andavel mais proximo (ate 4 m). Num ponto andavel com folga o item fica a no maximo 1,5 m de onde morreu.
- Tipo do item: sorteado entre os 3 aprimoramentos e as armas **liberadas** (D-127/D-116) que nao sao a padrao (o teste tambem aceita a padrao). Com o save novo so caem aprimoramentos. Armas travadas nunca caem.
- Deterministico: mesma semente de mapa, mesmas mortes na mesma ordem = mesmos ids nos mesmos pontos (RNG proprio, semeado com a semente do mapa).
- Coleta, aplicacao, som, logs `collected`/`weapon_change`/`buff_start`/`buff_end` e HUD: como nas secoes anteriores. Pegar a arma do chao troca a arma da mao (D-127).

### 4. Teto e vida
- No maximo `max_items` itens disponiveis ao mesmo tempo; com o chao cheio, a morte nao solta nada (nenhum `dropped`). Coletar ou expirar libera a vaga e o proximo drop volta.
- Cada item some sozinho depois de `lifetime_seconds` (+2 quadros): `is_available(i)` falso, visual escondido, log `pickup/expired`. Nada reaparece.
- **Pisca** nos ultimos `blink_seconds`: antes disso o visual (a vista da heroina) nunca some; depois, alterna visivel/escondido com pelo menos 2 ciclos, escondido em 20-70% dos quadros e nunca mais de 20 quadros seguidos (leitura mantida). Piscando ainda e coletavel.

### 5. API de teste e de inspecao (`KitingPickups`, `scenario_setup`)
- `get_count()` = tamanho do pool = `max_items`; `is_available(i)` = a vaga i tem item no chao; `get_active_count()` = quantas vagas ocupadas; `get_item_id(i)`, `get_point(i)`, `get_visual(i)` (descendente de `Pickups`, escondido com a vaga vazia), `get_lifetime_left(i)` (s; 0 vaga livre). `get_respawn_left` sai.
- `drop_item(item_id: String, x: float, z: float) -> int`: solta esse item no ponto (com o mesmo ajuste andavel), sem sorteio de chance; devolve a vaga ou **-1** se o id e desconhecido, a arma nao esta liberada ou o chao esta cheio. Mesmo caminho do drop real (loga `dropped`). Serve a testes e cenarios.
- `scenario_setup`: `pickup_drop_chance` (float >= 0, so testes: substitui `drop_chance` e `drop_chance_by_type`), `pickup_lifetime_seconds` (float, so testes: substitui `lifetime_seconds`), `unlocked_weapons` (como na D-127). `pickup_respawn_seconds` sai.

### 6. Log (categoria `pickup`)
| Evento | Dados |
| --- | --- |
| `dropped` | `id`, `kind`, `index`, `x`, `z` (o ponto ja ajustado) |
| `expired` | `id`, `index` |
| `collected`, `weapon_change`, `buff_start`, `buff_end` | como antes |
| `respawned`, `recalled` | **nao existem mais** |

### 7. Impulso ao cair
Ao cair, a peca (`Piece`, filho do visual) da um pequeno pulo: nos primeiros 40 quadros sua altura sobre o chao passa de 1,35 m (acima do flutuar normal 1,1 +- 0,15) e nao de 2,2 m; o visual **nao** sai do ponto (so vertical, desvio <= 0,05 m); apos ~1 s o flutuar volta a ficar entre 0,85 e 1,35 m. O pulo nao muda `get_point`.

### 8. Pool (D-002)
O pool (`max_items` vagas, cada uma com o modelo/forma de cada item que pode ocupa-la, como o implementador preferir) e montado uma vez. Cair, coletar e expirar nao criam nem apagam nos sob `Pickups` (o mesmo conjunto de `instance_id`), nem objetos novos por drop. As funcoes `drop*`, `_drop*`, `on_enemy*`, `_on_enemy*`, `_expire*` e `_snap*` de `kiting_pickups.gd` nao usam `.new(`, `.instantiate(`, `.duplicate(`, `load(`, `add_child(`, `queue_free(` (o teste exige ao menos 2 funcoes com esses prefixos). A regra de nao alocar por frame (D-093) continua. O codigo de `kiting_pickups.gd` nao menciona mais reaparecimento, recall nem espalhamento (fora de comentarios).

### 9. Balanceamento e bots
`BalanceRunner._start` segue com `"pickups": false` (teste existente `test_balance_runner_desliga_os_itens`); matar inimigo com `pickups = false` nao cria no nem evento `pickup` (teste novo). O `KitingBot` continua sem conhecer itens.

### Testes travados alterados (por que)
| Arquivo / teste | O que mudou | Por que |
| --- | --- | --- |
| `test_coletaveis_kiting.gd` `_mode` | nova chave so de teste `seed_items` solta os 3 aprimoramentos com `drop_item` e vida longa; `_data()` nao exige mais `respawn_seconds`/`spawns` | nada existe no mapa no inicio (D-133); os testes de coleta/visual/HUD continuam, agora com itens soltos de proposito |
| `test_dados_existem_com_raio_respawn_e_duracao` -> `..._raio_e_duracao` | sai a faixa de `respawn_seconds` | campo removido |
| `test_modo_monta_os_itens_dos_dados` -> `test_modo_monta_o_pool_e_comeca_vazio` | pool de `max_items` vagas, todas vazias | sem pontos fixos |
| `test_item_coletado_some_e_reaparece_depois_do_tempo` -> `..._some_e_nao_reaparece` | espera 70 s e confere que nada volta | sem respawn por tempo |
| `test_respawn_padrao_usa_os_dados` -> `test_sem_reaparecimento_nos_dados_nem_no_modo` | campo e codigo de respawn/recall/scatter sumiram | D-133 |
| `test_aprimoramento_dura_20s_e_pegar_de_novo_renova...` | "pegar de novo" = outro item igual cai (`drop_item`) em vez de reaparecer em cima da heroina | sem respawn |
| `test_deterministico` -> `test_coleta_deterministica_do_mesmo_item` | o determinismo do reaparecimento morreu; o da queda esta em `test_drops_d133.gd` | D-133 |
| nevoa / visual / pool / som / alcanca (`seed_items`) | usam itens soltos; a nevoa solta mais um item longe da heroina; o pool solta de novo em vez de esperar o respawn | idem |
| `test_coletaveis_d127.gd` | saem `teto`, `save novo`, `armas liberadas`, `tudo liberado`, `60 s`, `espalhamento` (viram os testes de queda do `test_drops_d133.gd`, com o mesmo conteudo: teto, so liberadas, aprimoramentos sempre); `max_items` no maximo 6 e armas do arsenal nos `items` ficam; modelo da arma no chao, anel/brilho, pool e "pegar troca a arma" ficam, com a arma solta por `drop_item` | a regra "so liberadas / teto / modelo = mao" continua; a forma de ela aparecer mudou |
| `test_mundo_aberto_jogo.gd` 3 testes de espalhar/reaparecer/recall -> `test_coletaveis_nao_sao_espalhados_nem_chamados_no_mundo_aberto` | nada espalhado, nada chamado ao andar longe | D-133 substitui D-115 nos coletaveis |
| `test_mundo_aberto.gd` `test_dados_dos_coletaveis_espalhados` -> `..._sem_espalhamento` | campos `scatter_*`, `recall_distance`, `respawn_seconds` somem, `spawns` vazio | idem |
| `tests/arsenal/test_troca_de_arma.gd` | `spawns` vazio; "passar pelos itens" solta os aprimoramentos com `drop_item` | sem pontos fixos |

### Leituras do testador (a confirmar pelo gerente)
1. So morte causada pela heroina solta item (`by_player`).
2. A arma padrao nao precisa cair; se cair, e aceita pelos testes.
3. `max_items` em `[4, 6]` (o minimo 4 permite os 3 aprimoramentos mais uma arma).
4. A forma de "piscar" e esconder o visual (observavel por `is_visible_in_tree()`); outra forma (transparencia) exigiria mudar o teste.
5. Alcancavel = `TerrainMap.find_path` chega ao ponto; nao ha prova de conectividade alem disso (o gerador ja garante area andavel conectada, D-115).
6. Itens de `items` das armas novas (disco, orbe, lanca) precisam de entrada nos dados para poderem cair; o modelo/forma delas e do implementador (D-120 ja mapeia os modelos).

## D-157 (melhorias permanentes na partida)

Os 3 aprimoramentos (`velocidade`, `ataque`, `recarga`) deixam de durar 20 s: cada coleta soma uma pilha permanente na partida, com retorno decrescente e teto por atributo; os chefes soltam melhorias garantidas; reiniciar a fase mantém as pilhas. **O que este contrato diz sobre `buff_seconds`, `start_buff`, `get_buff_time_left`, renovação, `buff_start`/`buff_end` e `BuffTimers` está SUBSTITUÍDO** por `tests/CONTRATO_melhorias_d157.md` (inclui a tabela dos testes travados deste arquivo que mudaram).

## Complemento D-157/D-133 (gerente, 2026-12-18): testes que esperavam itens no início

`tests/kiting/test_itens_modelos_d120.gd` (3 testes) e `tests/kiting/test_relevo_jogo.gd` (`test_coletaveis_ficam_no_chao_longe_da_origem`) esperavam os aprimoramentos espalhados no mapa no início, o que contradiz a D-133 (itens só caem de inimigos). Agora o cenário solta os itens com `drop_item` (vida longa via `pickup_lifetime_seconds`) e só então confere modelo, anel, brilho, giro e altura do chão. O de relevo solta no ponto alto achado, com a heroína na origem.
