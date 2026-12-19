# Contrato: progressão por nível na partida (D-158, fase 2)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisão: **D-158** (progressão no estilo do Megabonk, só a mecânica; nomes, arte e números próprios; opção completa em 4 fases). A D-158 é registrada em `docs/decisoes.md` no branch da fase 1; este contrato cobre só a **fase 2**: experiência, nível e escolha de cartas. Emenda a D-157 (as três melhorias também vêm de tomos) sem tirar nada da D-133/D-157.

**Correção do usuário (2026-12-19)**: "Os itens são dropados ao matar os monstros." Os monstros continuam soltando itens ao morrer (melhorias da D-157 e armas liberadas da D-127/D-133), e os chefes continuam com a queda garantida da D-157. A experiência entra **além** disso. Nenhum teste travado da D-133/D-157 muda.

Testes:
- `tests/kiting/test_nivel_partida_d158.gd` (novo): dados, orbes e coleta, subida de nível, cartas válidas, efeito de cada carta, pausa, determinismo das cartas, chefe, reinício, partida nova, `Flow`.
- `tests/hud/test_nivel_hud_d158.gd` (novo): barra de experiência, painel das cartas, teclado e mouse, trava ao abrir.
- `tests/balanceamento/test_balanceamento_progressao_d158.gd` (novo): regra fixa do robô, determinismo, curva de níveis e faixas com a progressão ligada.
- Testes travados alterados: **nenhum** (ver §11).

Rodar:
```powershell
.\scripts\test.ps1 -Filter test_nivel_partida_d158
.\scripts\test.ps1 -Filter test_nivel_hud_d158
.\scripts\test.ps1 -Filter test_balanceamento_progressao_d158   # ~175 partidas, ~9 min
```

## 1. O que entra

1. Inimigo morto **pela heroína** solta um **orbe de experiência** onde morreu (valor por tipo; chefe vale mais). Morte que não é dela não solta (como a D-133).
2. A heroína coleta o orbe ao passar perto; dentro de um **ímã curto** o orbe voa até ela.
3. A experiência enche uma **barra no HUD** (linguagem da D-137). Ao encher, ela **sobe de nível**: o jogo **pausa** e mostra **3 cartas**; o jogador escolhe 1 (teclado 1/2/3 ou clique), com uma **trava curta ao abrir** para não escolher por acidente.
4. Cartas: **arma nova** (liberada nas missões e cabendo nos 2 espaços da D-116), **melhoria de arma** (dano, cadência, alcance, com níveis) ou **tomo** de atributo (velocidade de movimento, velocidade de ataque e recarga — os três da D-157 —, mais dano, vida máxima, alcance de coleta e experiência).
5. Os tomos `velocidade`, `ataque` e `recarga` **são a mesma pilha** das melhorias que caem dos monstros (D-157): `add_upgrade` com o mesmo `PickupItem`, a mesma fórmula com retorno decrescente e **o teto da D-157 vale para a soma** (queda + tomo).
6. Chefe morto pela heroína: além da queda garantida da D-157 e do orbe dele, dá **uma escolha extra garantida** (sem gastar experiência). Gancho para a fase 3: `boss_reward = "bau"` troca a escolha por um baú.
7. Reinício de fase mantém nível, experiência e tudo o que foi escolhido (como a D-157); partida nova começa no nível 1.

**Itens de arma do chão (D-127/D-133)**: continuam (correção do usuário). A carta "arma nova" é um segundo caminho: ela **soma** a arma ao segundo espaço da montagem (a mão não muda, troca com 2), enquanto pegar a arma do chão **troca a arma da mão** (D-127). Porquê: o chão é sorte e troca na hora; a carta é escolha planejada que monta o kit de 2 armas da D-116.

## 2. Dados (`res://data/nivel_partida.tres`)

Script `res://src/core/leveling_params.gd`, `class_name LevelingParams extends Resource`, `const PATH := "res://data/nivel_partida.tres"`.

| Campo | Regra | Proposta |
| --- | --- | --- |
| `xp_by_type: Dictionary` | chaves `melee`, `ranged`, `goo`, `stunner` → float em `[1, 10]` | 2 / 2 / 3 / 3 |
| `xp_boss: float` | `[5, 40]` e ≥ 3 × o maior de `xp_by_type` | 12 |
| `xp_base: float` | `[2, 10]` | 4 |
| `xp_step: float` | `[1, 6]` | 2 |
| `func xp_to_next(level: int) -> float` | `xp_base + xp_step × (level − 1)`; estritamente crescente | 4, 6, 8, 10, … |
| `max_level: int` | `[20, 99]`; no máximo não sobe mais | 40 |
| `orb_pickup_radius` (m) | `[0,5, 1,5]` | 0,9 |
| `orb_magnet_radius` (m) | `[2, 5]` e > `orb_pickup_radius` ("ímã curto") | 3,0 |
| `orb_magnet_speed` (m/s) | `[6, 20]` (mais rápido que a heroína) | 12 |
| `orb_max: int` | `[24, 96]` orbes no chão ao mesmo tempo (pool) | 48 |
| `cards_per_level: int` | 3 | 3 |
| `card_weights: Dictionary` | `arma`, `melhoria_arma`, `tomo` → peso > 0 | 1 / 2 / 3 |
| `choice_lock_seconds` | `[0,3, 1,0]` (trava ao abrir, tempo real) | 0,5 |
| `weapon_upgrades: Array[Dictionary]` | `{stat, per_level, max_level}` com `stat` ∈ `dano`, `cadencia`, `alcance` (os três presentes); `per_level` `[0,03, 0,15]`; `max_level` `[2, 6]` | dano 0,10 × 5; cadência 0,05 × 4; alcance 0,06 × 4 |
| `tomes: Array[PickupItem]` | `kind = "tomo"`: `dano` (`buff_stat = "damage"`), `vida` (`"max_hp"`), `coleta` (`"pickup_radius"`), `experiencia` (`"xp_gain"`), com `stack_bonus`, `stack_decay`, `stack_cap` | abaixo |
| `shared_tomes: PackedStringArray` | exatamente `velocidade`, `ataque`, `recarga` (os `PickupItem` de `coletaveis_kiting.tres`, D-157) | — |
| `boss_extra_choices: int` | `[1, 2]` | 1 |
| `boss_reward: String` | `"escolha"` (fase 2); `"bau"` reservado para a fase 3 | `"escolha"` |
| `fallback_heal_frac` | `[0,1, 0,5]` (carta "cura" quando faltam opções válidas) | 0,3 |

Métodos: `get_tome(id) -> PickupItem` (os 4 próprios e os 3 compartilhados, que vêm de `PickupSet.get_item`, o **mesmo recurso**), `tome_ids() -> PackedStringArray` (os 7).

Tomos novos (mesma fórmula da D-157: bônus de n pilhas = `min(teto, b·(1−dⁿ)/(1−d))`; `b ≤ 40%` do teto; 3 pilhas ainda abaixo do teto; `d` em `[0,6, 0,9]`):

| Tomo | `b` | `teto` | Proposta (b / d / teto) |
| --- | --- | --- | --- |
| `dano` | `[0,04, 0,12]` | `[0,15, 0,35]` | 0,08 / 0,8 / 0,30 |
| `vida` | `[0,05, 0,15]` | `[0,20, 0,50]` | 0,10 / 0,8 / 0,40 |
| `coleta` | `[0,10, 0,35]` | `[0,50, 1,50]` | 0,25 / 0,8 / 1,00 |
| `experiencia` | `[0,05, 0,15]` | `[0,15, 0,40]` | 0,10 / 0,8 / 0,30 |

**Tetos combinados (sanidade, D-157)**: `(1 + teto de ataque) × (1 + cadência máxima)` ≤ 1,5 (proposta 1,25 × 1,20 = 1,5); `(1 + teto de dano) × (1 + dano de arma máximo)` ≤ 2,0 (1,3 × 1,5 = 1,95); `1 + alcance máximo` ≤ 1,3 (1,24). Os tetos de velocidade (< 1,5×) e recarga (≥ 0,6×) da D-157 seguem, agora com queda + tomo somados.

Curva proposta (nível alcançado com experiência total acumulada): nv 2 = 4, nv 3 = 10, nv 4 = 18, nv 5 = 28, nv 6 = 40, nv 7 = 54, nv 8 = 70, nv 9 = 88, nv 10 = 108, nv 11 = 130, nv 12 = 154, nv 13 = 180. Estimativa: ≈ 8 abates/min (medição da D-157) × ~2,2 = ~88 xp + ~4 chefes × 12 = ~48 xp em 5 min → ~136 xp → nível 11 (10 subidas).

## 3. Modo (`kiting_mode.gd`)

- `scenario_setup` ganha **`leveling`** (bool, **padrão `false`**): sem a chave nada muda (nenhum orbe, nenhuma subida, `get_leveling()` nulo, nenhum nó novo); por isso as suítes e testes atuais não mudam. O jogo real liga: **`Flow.play_extra("kiting", …)` devolve `"leveling": true`** em todos os submodos (Survivor também).
- **`xp_auto_collect`** (bool, só testes e robô): a experiência de cada morte entra na hora, sem orbe.
- `get_leveling() -> KitingLeveling` (nó `Leveling`, filho do modo; `null` com `leveling = false`).
- Morte de inimigo comum e de chefe chama o `Leveling` junto com `_pickups` (a D-133/D-157 continua igual).

## 4. `KitingLeveling` (`res://src/modes/kiting/kiting_leveling.gd`)

| Método | Contrato |
| --- | --- |
| `get_level() -> int` | começa em 1 |
| `get_xp() -> float` | experiência dentro do nível atual (0 ≤ xp < `get_xp_to_next()`, exceto com subidas pendentes, que já descontam) |
| `get_xp_to_next() -> float` | `xp_to_next(get_level())` |
| `get_total_xp() -> float` | tudo o que entrou na partida |
| `add_xp(amount)` | soma `amount × (1 + bônus do tomo experiência)`; cada limiar cruzado = 1 subida (nível +1, uma escolha pendente). Também é o caminho do orbe coletado |
| `drop_xp(x, z, amount) -> bool` | solta um orbe (mesmo caminho da morte: ponto andável ajustado, log); só testes |
| `get_orbs() -> Array` | orbes no chão: `{pos: Vector3, xp: float}` |
| `get_pickup_radius()`, `get_magnet_radius()` | `orb_pickup_radius`; `orb_magnet_radius × (1 + bônus do tomo coleta)` |
| `is_choosing() -> bool` | painel de escolha aberto |
| `get_cards() -> Array` | as cartas abertas: `{kind, id, stat, level, name}` (abaixo) |
| `get_pending_choices() -> int` | escolhas que faltam, contando a aberta |
| `choose_card(i) -> bool` | escolhe a carta i (API de robô/teste: ignora a trava); aplica, registra, abre a próxima pendente ou retoma o jogo |
| `apply_card(card) -> bool` | aplica o efeito de uma carta válida (sem gastar escolha); `false` e nada muda se inválida. Só testes |
| `is_card_valid(card) -> bool` | regras do §5 |
| `get_picks() -> Array` | chaves das cartas escolhidas, em ordem |
| `get_lock_left() -> float` | segundos de trava que faltam (0 = aceita teclado/clique) |
| `get_weapon_upgrade_level(weapon_id, stat) -> int` | níveis comprados |

Sinais: `leveled_up(level: int)`, `card_chosen(key: String)`. Log, categoria `leveling`: `xp_dropped` `{x, z, xp}`, `xp_collected` `{xp, total}`, `level_up` `{level}`, `choice_open` `{cards: [chaves], boss: bool}`, `card_chosen` `{key}`.

**Carta**: `kind` ∈ `arma`, `melhoria_arma`, `tomo`, `cura`; `id` (arma: id da arma; melhoria_arma: id da arma do kit; tomo: id do tomo; cura: `"cura"`); `stat` (só melhoria_arma); `level` (próximo nível, melhoria_arma e tomo); `name` (texto não vazio). **Chave**: `arma:<id>`, `melhoria_arma:<arma>:<stat>`, `tomo:<id>`, `cura`.

## 5. Cartas válidas

- Sempre `cards_per_level` (3) cartas **distintas** (chaves diferentes) enquanto houver 3 válidas; faltando, completa com `cura` (cura `fallback_heal_frac` da vida máxima).
- **arma**: arma liberada (chave `unlocked_weapons` do cenário, senão `ProgressStore.unlocked_weapons()`), fora do kit (`player.get_weapon_ids()`), e só com o kit abaixo de `Arsenal.max_weapons` (2). Com o save novo (só o padrão) nunca aparece.
- **melhoria_arma**: arma do kit, `stat` dos `weapon_upgrades`, nível atual < `max_level`.
- **tomo**: um dos 7, bônus atual < teto (os 3 compartilhados olham as pilhas da queda também).
- Sorteio por `card_weights` (tipo) e uniforme dentro do tipo, com RNG próprio semeado pela semente do mapa: mesma semente e mesmas escolhas = mesmas cartas. Ao longo de 30 subidas com armas liberadas e espaço no kit, aparecem os três tipos.

## 6. Efeitos

| Carta | Efeito (multiplica com arma, cartas `cooldown_mult`, W e pilhas, como antes) |
| --- | --- |
| `tomo:velocidade/ataque/recarga` | `player.add_upgrade(item)` com o **mesmo** `PickupItem` da D-157: +1 pilha na mesma conta da queda |
| `tomo:dano` | `attack_damage()` × `(1 + bônus)` |
| `tomo:vida` | `max_hp` × `(1 + bônus)`; a vida atual sobe o mesmo tanto |
| `tomo:coleta` | `get_magnet_radius()` × `(1 + bônus)` |
| `tomo:experiencia` | `add_xp` × `(1 + bônus)` |
| `melhoria_arma:<arma>:dano` | com essa arma na mão, `attack_damage()` × `(1 + per_level × níveis)` |
| `…:cadencia` | `get_attack_interval()` ÷ `(1 + per_level × níveis)` |
| `…:alcance` | `get_attack_range()` × `(1 + per_level × níveis)` |
| `arma:<id>` | a arma entra no kit (`get_weapon_ids()`), a mão não muda; `select_weapon(1)` a põe na mão |
| `cura` | `hp += fallback_heal_frac × max_hp` (até o máximo) |

Os tomos novos também aparecem no `UpgradeStacks` (D-157) com meta `upgrade_id` = id do tomo. `player.get_upgrade_stacks(id)`/`get_upgrade_bonus(id)` valem para os 7.

## 7. Orbes

- Morte pela heroína: 1 orbe a ≤ 1,5 m de onde morreu, no chão (altura do relevo ± 1,5 m), com `xp_by_type[tipo]` (chefe: `xp_boss`). Morte que não é dela: nada.
- Coleta: heroína a ≤ `get_pickup_radius()` coleta em ≤ 2 quadros; entre o raio de coleta e `get_magnet_radius()` o orbe voa até ela a `orb_magnet_speed` e é coletado (≤ ímã/velocidade + 0,5 s); fora do ímã fica parado. Não expira.
- Pool (D-002): nó `XpOrbs` (filho do modo) montado uma vez; soltar e coletar orbes não cria nem apaga nós sob ele. Com `orb_max` orbes no chão, o novo valor **soma no orbe mais antigo** (a experiência nunca se perde).
- Reinício de fase: os orbes ficam onde estão.

## 8. Subida, pausa e entrada

- Ao cruzar o limiar: em ≤ 2 quadros `is_choosing()` fica verdadeiro com 3 cartas. Enquanto escolhe, a partida **para**: relógio (`get_run().clock.elapsed`), heroína, inimigos, projéteis e coleta parados. Escolhida a carta, abre a próxima pendente (com nova trava) ou retoma.
- **Trava**: por `choice_lock_seconds` (tempo real, não o relógio da partida) teclado e clique não escolhem. Depois: teclas **1, 2, 3** (e o teclado numérico) escolhem a carta 1, 2, 3; **clique esquerdo** numa carta a escolhe. Clique direito nunca escolhe; ESC nunca escolhe nem fecha o painel. As teclas 1/2 não trocam a arma enquanto o painel está aberto.
- **Chefe**: morto pela heroína soma `boss_extra_choices` escolhas pendentes (abre o painel mesmo sem experiência; log `choice_open` com `boss: true`) e solta o orbe de `xp_boss`; a queda garantida da D-157 continua.

## 9. HUD (D-137)

- `XpBar` (`Control`, achado por `find_child` no modo, só com `leveling`): um `Range` descendente com `value / max_value` = `get_xp() / get_xp_to_next()` (± 0,02) e um `Label` com o número do nível. Textos creme (`#f2ead3`/`#c9bf9f`), preenchimento na paleta da D-137 (folha `#9fd36b`, terra `#a8875c`, creme ou a rampa verde), nada neon; inteira na tela e sem cobrir o `HudDock` nem a barra do chefe.
- `LevelUpPanel` (`Control`): visível só enquanto escolhe; uma carta por `Control` com meta **`card_index`** (0, 1, 2), cada uma com texto do nome (não vazio) e a tecla (`1`, `2`, `3`); textos creme; fundo musgo translúcido; cartas inteiras na tela.

## 10. Balanceamento (`BalanceRunner`)

- `var leveling: bool = false`. Verdadeiro: tudo do `drops = true` da D-157 (itens ligados, coleta automática, só a arma padrão liberada) **mais** `"leveling": true, "xp_auto_collect": true`; depois de cada passo, enquanto `is_choosing()`, o runner chama `choose_card(BalanceRunner.pick_card(get_cards()))` (escolher não gasta tempo de partida).
- **`static func pick_card(cards: Array) -> int`** (regra fixa, sem sorteio): a carta mais alta nesta ordem, empate = menor índice: `tomo:ataque`, `melhoria_arma:*:dano`, `tomo:dano`, `melhoria_arma:*:cadencia`, `tomo:velocidade`, `tomo:recarga`, `melhoria_arma:*:alcance`, `tomo:vida`, `tomo:experiencia`, `tomo:coleta`, `arma:*`, `cura`. (O robô não troca de arma, então arma nova fica por último.)
- Resultado do `run_kiting` ganha `"level"` (1 sem progressão), `"xp_total"` (0), `"level_times"` (s do relógio de cada subida) e `"picks"` (chaves). Sem `leveling` o resto não muda.
- **Curva** (robô típico do Médio, Misto/Range/Melee, 8 sementes): `ritmo = xp_total / minutos jogados`; subidas esperadas aos 5 min (`ritmo × 5` na curva dos dados) com média em **[8, 12]**; subidas no 1º minuto (partidas com ≥ 60 s) com média em **[1, 5]**. Porquê: o pedido do usuário ("ex. 8–12"); cedo o jogador já escolhe algumas vezes, sem virar um painel a cada abate.
- **Tetos**: no fim de cada partida com progressão, o bônus de velocidade, ataque e recarga (queda + tomo) fica ≤ teto da D-157.
- **Faixas** (complemento da D-157: com progressão, robô típico vence o próprio nível em **35–90%**) nos 4 níveis × 3 submodos (8 sementes), o robô de um nível não vence o nível acima mais que o próprio, perfeito vence o Expert nos 3 submodos (2 sementes). Sem progressão as suítes atuais não mudam (40–80% sem itens; 35–90% da D-157 só com quedas). Se sair da faixa, o implementador mexe nos dados da D-158 (curva, valores, tomos), nunca nos testes.
- **Determinismo**: mesma semente → mesmas `picks`, nível, vitória e segundos.
- Orçamento: média ≤ 3,0 s por partida (D-147), arquivo < 650 s.

## 11. Testes travados alterados

Nenhum. A versão anterior deste trabalho (antes da correção do usuário) previa tirar o drop direto das três melhorias; com a correção ("Os itens são dropados ao matar os monstros"), `test_melhorias_d157.gd`, `test_balanceamento_melhorias_d157.gd`, `test_drops_d133.gd`, `test_coletaveis_kiting.gd` e `test_coletaveis_d127.gd` ficam como estão: a queda continua e o tomo só soma na mesma pilha.

## 12. Fora do escopo dos testes (implementador)

- Arte das cartas e do orbe (originais, D-013; estilo A, D-125), som de subida e de coleta, animação do painel.
- ESC durante a escolha pode abrir a pausa (D-102) por cima; voltar retorna ao painel aberto.
- Gancho do baú: `boss_reward = "bau"` só é lido na fase 3.

## Leituras do testador (a confirmar pelo gerente)

1. `leveling` desligado por padrão no `scenario_setup` e ligado pelo `Flow.play_extra`: mantém todas as suítes atuais intactas.
2. A carta "arma" soma ao kit (segundo espaço); o chão troca a mão (D-127). Kit cheio = sem carta de arma.
3. Orbe nunca expira; com o pool cheio o valor soma no mais antigo.
4. O chefe dá escolha extra **e** mantém a queda garantida da D-157 **e** o orbe: se o balanceamento passar do teto, o implementador baixa `xp_boss` antes de mexer na escolha.
5. A curva é medida com coleta automática de orbes e itens (pior caso, como a D-157).

## Complemento sugerido para `docs/decisoes.md` (para o gerente juntar à D-158/D-157)

> Complemento fase 2 (testador, 2026-12-19): experiência por orbes (valor por tipo e chefe em `data/nivel_partida.tres`), barra no HUD e 3 cartas por nível (arma nova, melhoria de arma, tomo), com pausa e trava de 0,5 s. Os tomos de velocidade, ataque e recarga somam na mesma pilha das quedas da D-157, com o mesmo teto para a soma; as quedas da D-133/D-157 continuam (correção do usuário: "Os itens são dropados ao matar os monstros"). Chefe dá uma escolha extra garantida (gancho `boss_reward = "bau"` para a fase 3). Curva proposta `4 + 2·(nível − 1)` xp por nível, ≈ 10 subidas em 5 min no Médio; faixa dos robôs com progressão 35–90%. Contrato: `game/tests/CONTRATO_progressao_d158_f2.md`.
