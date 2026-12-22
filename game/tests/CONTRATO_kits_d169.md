# Contrato D-169 · Cada armadura troca o kit inteiro de habilidades

Refina a D-116/D-159. Cada armadura define Q, W, E, R e a passiva, com nomes, ícones, efeitos
visuais e sons próprios. O **Traje da Maré** fica exatamente com o kit de hoje (D-031/D-069/D-105,
`kit_jogavel.tres`, código atual do `Player`). **D Flash e F Curar** (D-032) são iguais em todas.

Testes (travados):

| Arquivo | O que cobre |
| --- | --- |
| `tests/_support/kits_d169.gd` | apoio: nomes, ids, faixas dos números, helpers (não é teste) |
| `tests/arsenal/test_kits_d169.gd` | tudo que é comum: Traje intacto, D/F iguais, nomes/ícones distintos, ícones com arquivo próprio, números em dados, descrição cita o kit, HUD por armadura, efeitos próprios em pool e pré-aquecidos, `set_armor` troca o kit |
| `tests/arsenal/test_kit_vento_d169.gd` | Vento |
| `tests/arsenal/test_kit_pedra_d169.gd` | Pedra |
| `tests/arsenal/test_kit_relampago_d169.gd` | Relâmpago |
| `tests/visual/kits_d169.tscn` (+ `.gd`) | checagem renderizada (`shot.ps1`), imprime `D169 KITS OK/FAIL` |

Todos os testes D-169 e a cena renderizada jogam no submodo **Survivor** (D-170: só ele vai existir),
com inimigos colocados pelo cenário (`enemies`, `enemies_passive`); `kits_d169.gd` sobrescreve
`armored()` para isso.

Testes antigos atualizados no mesmo commit (afirmavam o kit da D-116): `tests/arsenal/test_armadura_vento.gd`,
`test_armadura_pedra.gd`, `test_armadura_relampago.gd` ficam só com o que não depende do kit (HUD pelos
dados, Flash, Q que desloca no Vento/Relâmpago, sem Ressaca, detalhe na cor). O "Q que desloca" sai
para a Pedra (o Q dela agora é a Muralha).

## Arquitetura proposta (o implementador pode refinar, mas os testes só usam a API abaixo)

- `src/core/hero_armor.gd` vira um **despachante fino** (ou é substituído): `HeroArmor.create(player, def)`
  escolhe a classe do kit pela armadura (por id, ou por um campo novo `ArmorDef.kit_script`):
  - `src/core/kits/armor_kit.gd` (`class_name ArmorKit`, base): `cast_q(point)`, `cast_w(point)`,
    `cast_e(point)`, `cast_r(point)`, `tick(delta)`, `reset()`, `filter_hit(amount, source, kind)`,
    `speed_mult()`, `passes_through_units()`, `on_attack_landed(target)`, `on_attack_fired()`,
    `base_cooldown(slot)`, `build_vfx(parent)` (monta o pool uma vez), `get_vfx_nodes()`.
  - `src/core/kits/kit_vento.gd`, `kit_pedra.gd`, `kit_relampago.gd`.
  - O Traje continua no `Player` (sem kit de armadura), sem mudança de comportamento.
- Objetos de kit (redemoinho, tornado, muralha, aviso/queda da avalanche, rastro do salto, raio da
  corrente, raios da tempestade, brilho da sobrecarga, anel do tremor, pele de pedra, rajada, passo
  do vento) são **montados uma vez no `set_armor`** (pool, D-002), escondidos, e só mostrados/movidos no
  uso. Nada criado por quadro nem no uso.
- Cada nó de efeito fica no grupo **`kit_vfx`**, com `set_meta("ability_id", <id do ícone>)`, dentro da
  árvore do modo; visível só enquanto o efeito está ativo. Os materiais desses nós entram na
  `get_prewarm_list()` do modo ou em `Player.get_prewarmed_materials()` (D-160).
- Sons: um `Sfx` por habilidade (`ability_<id>` ou equivalente); não testado aqui.
- O robô de balanceamento (`src/sim/balance_runner.gd`) precisa usar os kits novos; as suítes
  `test_balanceamento_arsenal_*` continuam valendo (balanceamento por robôs refeito por armadura).
- A descrição de cada armadura (`ArmorDef.description`, D-168) passa a falar do kit novo, citando os
  nomes de Q/W/E/R e só números que existem nos `params`.

## API exigida

`Player`:

- `cast_q(point: Vector3)`, `cast_w(point: Variant = null)`, `cast_e(target: Variant = null)`,
  `cast_r(point: Variant = null)`. Ponto `null` (como no teste D-160 e no Traje) = mira na direção
  em que ela olha (`get_facing()`), à distância do alcance da habilidade. O teclado passa o cursor no
  chão para Q, W, E e R (`_aim_point`).
- Todo lançamento: `ability_cast(slot)` e log `combat/ability` com `{"slot": "q|w|e|r", "ability": <id do ícone>}`.
- `cooldown_duration(slot)` de Q/W/E/R = `params.<slot>_cooldown` da armadura (multiplicadores
  de recarga dos itens continuam valendo por cima, como hoje). Uma carga só (sem as 2 cargas da D-116).
- `current_move_speed()` inclui os multiplicadores dos kits (Passo do Vento, Corrente de Ar, Pele de Pedra).
- `passes_through_units()` (Vento E), `get_passive_stacks() -> int` (Vento; 0 nas outras),
  `get_e_charges() -> int` (Relâmpago Sobrecarga; 0 nas outras).
- `set_armor(def)` em partida troca o kit inteiro (HUD incluído, como hoje).
- Continuam: `cast_flash`, `cast_heal`, `take_hit`, `get_hits_taken`, `hp`, `attack_damage()`.

`Unit` (já existe): `knock_back(dest, seconds, stun)`, `apply_slow(factor, s)`, `is_slowed()`,
`get_slow_factor()`, `stun(s)`, `is_stunned()`, `take_damage(amount, true)` / sinal `damaged`.

Logs novos (`combat/...`): `wall_block` (tiro parado pela Muralha), `overload_stun` `{"seconds"}` (ataque
da Sobrecarga que atordoou), `storm_bolt` (cada raio da Tempestade), `charge_discharge` (descarga da Carga).

## Nomes, ícones e números

Ícones novos em `res://data/icones_habilidades.tres`, cada um com arquivo próprio em
`assets/ui/icones/` (SVG original do projeto, D-121; legível em 64 px, paleta B, distinto dos outros).
Ids reaproveitados: `rajada`, `muralha`, `tempestade` (o desenho pode ser refeito para a habilidade nova).
Os ids antigos que ninguém mais usa (`vendaval`, `esquiva`, `ventania`, `investida`, `couraca`,
`espelho_pedra`, `centelha`, `corrente_eletrica`, `para_raios`) podem sair dos dados.

Números: os da decisão são **exatos**; os escolhidos pelo testador ficam numa **faixa** (valor
proposto entre parênteses), para o balanceamento por robôs ajustar dentro dela. Dano dos kits é sempre
`attack_damage() × <..._mult>` (escala com arma, nível e itens, como o kit de hoje).

### Armadura do Vento (`armadura_vento`) — mobilidade e controle de distância

| Slot | Nome / ícone | Comportamento | params |
| --- | --- | --- | --- |
| Q | Rajada / `rajada` | avanço de `q_distance` em `q_seconds` até o cursor; ao chegar, todo inimigo vivo a até `q_push_radius` dela é empurrado `q_push_distance` para longe dela (`knock_back`, `q_push_seconds`) | `q_cooldown` 3–10 (6), `q_distance` 2–4 (3), `q_seconds` 0,1–0,4 (0,2), `q_push_radius` 1,5–3,5 (2,5), `q_push_distance` 1,5–4 (2,5), `q_push_seconds` 0,1–0,5 (0,25) |
| W | Redemoinho / `redemoinho` | área de raio `w_radius` centrada no cursor (no máximo `w_range` dela); quem está dentro é puxado para o centro (até `w_pull_distance`, em `w_pull_seconds`) e fica lento: fator **0,6** por **2 s** | `w_cooldown` 8–18 (12), `w_range` 4–10 (7), `w_radius` 2–4 (3), `w_pull_seconds` 0,2–1 (0,5), `w_pull_distance` 0,8–3 (1,5), `w_slow_factor` **0,6**, `w_slow_seconds` **2** |
| E | Passo do Vento / `passo_vento` | por **2 s** atravessa unidades (`passes_through_units`, a separação D-059 a ignora) e anda **+30%**; não é imune | `e_cooldown` 8–20 (14), `e_seconds` **2**, `e_speed_mult` **1,3** |
| R | Tornado / `tornado` | nasce nela e anda em linha reta na direção do cursor a `r_speed` por **4 s**; cada inimigo a até `r_radius` do tornado leva `attack_damage × r_damage_mult` e é arremessado `r_knock_distance` para longe do tornado (uma vez por inimigo por lançamento) | `r_cooldown` 40–90 (60), `r_seconds` **4**, `r_speed` 2,5–6 (4), `r_radius` 1–2,5 (1,5), `r_knock_distance` 2–5 (3), `r_knock_seconds` 0,2–0,6 (0,4), `r_damage_mult` 0,5–3 (1,5) |
| passiva | Corrente de Ar | a cada `passive_stack_seconds` andando sem atacar ganha 1 pilha (até `passive_max_stacks`), cada uma `+passive_speed_per_stack` de velocidade (soma ≤ +30%); disparar um ataque básico zera; ficar parada `passive_idle_reset_seconds` zera | `passive_stack_seconds` 0,5–2 (1), `passive_speed_per_stack` 0,02–0,08 (0,05), `passive_max_stacks` 3–6 (4), `passive_idle_reset_seconds` 0,2–1,5 (0,5) |

### Armadura de Pedra (`armadura_pedra`) — resistência e bloqueio

| Slot | Nome / ícone | Comportamento | params |
| --- | --- | --- | --- |
| Q | Muralha / `muralha` | parede de **4 m** × `q_thickness`, centrada no cursor (no máximo `q_range` dela), perpendicular à direção dela até o cursor, por **3 s**. Bloqueia o movimento dos inimigos (não atravessam; podem contornar pelas pontas) e os projéteis dos monstros (somem ao tocar; log `wall_block`). Não desloca a heroína; a heroína pode atravessar (leitura do testador, não testada) | `q_cooldown` 8–18 (12), `q_range` 4–8 (6), `q_length` **4**, `q_thickness` 0,5–1,2 (0,8), `q_seconds` **3** |
| W | Pele de Pedra / `pele_pedra` | por **3 s** recebe **50%** do dano e anda **−20%** | `w_cooldown` 10–20 (14), `w_seconds` **3**, `w_damage_taken_mult` **0,5**, `w_speed_mult` **0,8** |
| E | Tremor / `tremor` | todo inimigo vivo a até **3 m** dela fica atordoado **1 s** | `e_cooldown` 6–16 (10), `e_radius` **3**, `e_stun_seconds` **1** |
| R | Avalanche / `avalanche` | área de raio `r_radius` no cursor (no máximo `r_range` dela), com aviso visível no chão por **1 s**; depois um golpe só: `attack_damage × r_damage_mult` e lentidão `r_slow_factor` por `r_slow_seconds` em quem está dentro | `r_cooldown` 45–100 (70), `r_range` 5–10 (8), `r_radius` 3–5 (4), `r_delay` **1**, `r_damage_mult` 2,5–6 (4), `r_slow_factor` 0,4–0,7 (0,5), `r_slow_seconds` 1–3 (2) |
| passiva | Firmeza | não é empurrada: na separação (D-059) ela é imóvel (como no avanço do Q de hoje) e qualquer empurrão nela é ignorado; parada há `passive_still_seconds` recebe `passive_still_damage_mult` do dano (multiplica com a W) | `passive_still_seconds` 0,2–1 (0,5), `passive_still_damage_mult` 0,6–0,9 (0,8) |

### Armadura do Relâmpago (`armadura_relampago`) — dano rápido em vários alvos

| Slot | Nome / ícone | Comportamento | params |
| --- | --- | --- | --- |
| Q | Salto Relâmpago / `salto_relampago` | teleporte instantâneo até o cursor (no máximo `q_distance`); deixa um rastro reto da origem ao destino por `q_trail_seconds`; quem está a até `q_trail_width` do rastro leva `attack_damage × q_trail_damage_mult` a cada `q_trail_tick` | `q_cooldown` 5–12 (8), `q_distance` 4–6 (5), `q_trail_seconds` 1–3 (2), `q_trail_width` 0,6–1,5 (1), `q_trail_tick` 0,25–1 (0,5), `q_trail_damage_mult` 0,2–1 (0,5) |
| W | Corrente / `corrente` | raio instantâneo no inimigo vivo e visível mais perto do cursor (até `w_range` dela) que salta para o inimigo mais perto ainda não atingido, até `w_chain_radius`, num total de **4** inimigos; `attack_damage × w_damage_mult` em cada | `w_cooldown` 6–14 (9), `w_range` 5–10 (8), `w_chain_count` **4**, `w_chain_radius` 3–5 (4), `w_damage_mult` 0,6–2 (1,2) |
| E | Sobrecarga / `sobrecarga` | os próximos **3** ataques básicos que acertam atordoam o alvo **0,5 s** (log `overload_stun` `{"seconds"}`); as cargas somem em `e_expire_seconds` sem uso | `e_cooldown` 8–20 (14), `e_charges` **3**, `e_stun_seconds` **0,5**, `e_expire_seconds` 4–12 (8) |
| R | Tempestade / `tempestade` | por **6 s**, a cada **0,5 s** um raio cai em **um** inimigo vivo visível (névoa D-075; o atingido há mais tempo primeiro), `attack_damage × r_bolt_damage_mult`; sem inimigo visível o raio não sai (log `storm_bolt` por raio) | `r_cooldown` 45–100 (70), `r_seconds` **6**, `r_interval` **0,5**, `r_bolt_damage_mult` 0,4–1,5 (0,8) |
| passiva | Carga | a cada **3** acertos de ataque básico (em qualquer alvo, a contagem não zera ao trocar de alvo), descarga em volta do alvo atingido: todo outro inimigo vivo a até `passive_radius` leva `attack_damage × passive_damage_mult` (log `charge_discharge`). Só ataques básicos contam | `passive_hits` **3**, `passive_radius` 1,5–3,5 (2,5), `passive_damage_mult` 0,3–1 (0,6) |

## Checagem renderizada

```powershell
.\scripts\shot.ps1 -Name d169_kits -Scene res://tests/visual/kits_d169.tscn -Resolution 1920x1080 -Frames 2400
```

Para cada armadura nova lança Q, W, E, R mirando em (4, 0, 0), congela o modo e mede o efeito por
diferença de capturas (com e sem os nós `kit_vfx` da habilidade). Cada efeito tem que aparecer e cobrir
≥ 1500 px (1080p). Recortes em `out/d169/<armadura>_<slot>.png`, relatório `out/d169/kits.json`, imprime
`D169 KITS OK` ou `D169 KITS FAIL: ...` e sai com 0/1. Os recortes são para o gerente/usuário olharem
(silhueta e cor distintas por armadura; sem neon, paleta do estilo).

## Leituras do testador (dúvidas para o usuário)

1. Os números entre parênteses são propostas do testador; a decisão só fixa os que estão em negrito.
2. Muralha: bloqueia a heroína? Lido como **não** (ela atravessa a própria parede); não testado.
3. "Não é empurrada" (Firmeza): hoje o único empurrão na heroína é a separação entre corpos (D-059);
   lido como "imóvel na separação". Não há outro empurrão no jogo para testar.
4. Tempestade: lido como **um** raio por vez (12 no total), no inimigo visível atingido há mais tempo.
5. Carga: lido como contagem **global** (qualquer alvo), diferente da passiva antiga (mesmo alvo seguido).
6. Pedra fica sem "Q que desloca" (D-116 pedia duas ferramentas de desvio): Flash + Muralha.
7. Missão "Bloqueie 30 projéteis com o E" (`e_blocks`): só o E do Traje bloqueia agora; a Muralha
   não conta para ela (não testado; decisão do gerente se deve contar).
