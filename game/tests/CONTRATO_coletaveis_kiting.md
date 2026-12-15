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

As armas deixam de ser coletaveis: o mapa so tem os 3 aprimoramentos, as armas (mesmos numeros da D-093) vivem em `res://data/arsenal.tres` e entram pela montagem; a arma padrao e o Jato d'Agua (`"jato_agua"`) e o reinicio de fase mantem a arma na mao. O que mudou nos testes deste contrato esta em `tests/CONTRATO_arsenal_d116.md` (secao "Testes travados alterados").
