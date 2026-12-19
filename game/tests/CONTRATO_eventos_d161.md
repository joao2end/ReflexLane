# Contrato: eventos na partida (D-161)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-161** (eventos na partida, os 8 escolhidos pelo usuário em 2026-12-19), D-158 fases 2 e 3 (cartas, tomos, ouro, itens, baús, elites, tecla **G** = `interact`, pressão), D-157 (tetos), D-134 (chefe), D-138/D-146 (formações e escolta), D-141 (ocultação na sombra), D-125 (dia e noite), D-137 (HUD), D-115/D-117 (mundo aberto com relevo, chão andável), D-119/D-149–D-154 (assets realistas, sem neon), D-013 (Megabonk só como referência de mecânica), D-002 (pool, nada criado por quadro), D-147 (orçamento do balanceamento).

**Dependência**: a fase 3 da D-158 (ouro, itens passivos, baús, elites, `interact`) tem testes travados no `main` (`be47af3`) mas ainda **não está implementada**. Estes testes usam a API do `CONTRATO_progressao_d158_f3.md` (`KitingMode.get_loot()`, `KitingLoot.get_gold/add_gold/get_items/get_chests/draw_item/add_item/spawn_chest`, `KitingEnemy.is_elite()`, `Rules.KEY_ACTIONS["interact"]`, chaves `loot`, `item_drop_chance`, `elite_chance`, `elite_chest_chance`, `chest_count`, `unlocked_items`, `loot_auto_collect`, `loot_auto_open`, `BalanceRunner.loot`). A D-161 só fica verde depois da fase 3 no `main`.

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/progressao/test_eventos_dados_d161.gd` | `data/eventos.tres`: os 7 eventos de mapa (ids, nomes, ordem, campos, faixas dos `params`, tecla, teto por tipo), modelos em `res://assets/`, números gerais, preços do mercador, sorteio puro `draw_match(seed)` (determinístico, 4–6, tetos, todos aparecem, frequência da lua cheia e do círculo dourado) |
| `tests/kiting/test_eventos_sorteio_d161.gd` | sem `events` nada muda; padrão desligado; `Flow` liga; eventos = `draw_match(map_seed)`; posições (andável, no chão, ≥ `min_from_start` do começo, ≥ `min_spacing` entre si, dentro do mapa com margem, anel do círculo inteiro andável, alcançável a pé); mesma semente, mesmos lugares; chaves `event_kinds`/`event_positions`/`full_moon`; estado inicial; nós `Evento<i>` com `Model` dos dados, `Marcador` com o nome, sem neon; todos os submodos |
| `tests/kiting/test_eventos_partida_d161.gd` | G ativa perto e longe não; círculo sem tecla; cada evento (ativação, efeito, recompensa, punição); inimigos de evento não seguram a fase; mercador só à noite; painel do mercador; partida nova; robô pela regra fixa |
| `tests/kiting/test_eventos_lua_cheia_d161.gd` | lua cheia só na primeira noite da partida; sem lua cheia a noite é normal; experiência em dobro (na hora e no orbe); mais escondidos na penumbra, normais na luz |
| `tests/hud/test_eventos_hud_d161.gd` | `EventAlert`: perto do evento (nome e `[G]`), mercador aparecendo (mesmo longe, some depois de `alert_seconds`), lua cheia, aviso do começo com quantos eventos; linguagem da D-137 sem cobrir o HUD; marcador some depois de usado |
| `tests/balanceamento/test_balanceamento_eventos_d161.gd` | `BalanceRunner.events`: sem eventos nada muda; determinismo; 4–6 sorteados e o robô usa ≥ 2 em média, na ordem; faixas 35–90%, ordem dos níveis, perfeito vence o Expert; orçamento |
| `tests/_support/eventos_d161.gd` | apoio (não é teste): ids, nomes, teclas, tetos, faixas dos `params` |

Rodar:
```powershell
.\scripts\test.ps1 -Filter test_eventos_dados_d161
.\scripts\test.ps1 -Filter test_eventos_sorteio_d161
.\scripts\test.ps1 -Filter test_eventos_partida_d161
.\scripts\test.ps1 -Filter test_eventos_lua_cheia_d161
.\scripts\test.ps1 -Filter test_eventos_hud_d161
.\scripts\test.ps1 -Filter test_balanceamento_eventos_d161   # ~110 partidas, ~6 min
```

Testes travados alterados: **nenhum**.

## 1. O que entra

Eventos de mapa no mundo aberto do Kiting, na referência do Megabonk (só a mecânica; nomes, arte e números próprios, D-013), ligados com a progressão da D-158:

| # | id | Nome | Ativação | Efeito / recompensa | Punição |
| --- | --- | --- | --- | --- | --- |
| 1 | `circulo_mare` | Círculo da Maré | ficar dentro do anel (sem tecla) | 6 s seguidos dentro → 1 escolha de carta (fase 2). **Dourado** (raro) → 1 item raro ou melhor (fase 3) no lugar da carta | sair zera o progresso; ao começar a carregar chama `summon_units` inimigos |
| 2 | `altar_cobica` | Altar da Cobiça | G | +25 de ouro da partida | inimigos +5% na pressão até o fim da partida |
| 3 | `poco_calmo` | Poço Calmo | G | puxa todos os orbes de experiência do mapa para a heroína | — |
| 4 | `estatua_antiga` | Estátua Antiga | G | 1 escolha de carta + 1 item, sem custo | — |
| 5 | `selo_chefe` | Selo do Chefe | G | o próximo chefe solta 2 baús grátis | o próximo chefe vem mais forte e com escolta maior |
| 6 | `desafio_formacao` | Desafio da Formação | G | surge uma formação de elite (D-138); vencer em 40 s sem levar dano → 1 item raro ou melhor | falhar não pune além do combate |
| 7 | `mercador_nevoa` | Mercador da Névoa | G (só à noite) | vende 3 itens por ouro (fase 3) | — |
| 8 | `lua_cheia` | Noite de Lua Cheia | sorteada; vale na primeira noite da partida | experiência em dobro | inimigos mais escondidos na sombra (D-141) |

Sem a chave `events` nada muda.

## 2. Dados (`res://data/eventos.tres`)

Script `res://src/core/map_events_params.gd`, `class_name MapEventsParams extends Resource`, `static func get_default()`. Evento: `res://src/core/map_event_def.gd`, `class_name MapEventDef extends Resource`.

### `MapEventDef`

`id`, `name`, `description`, `icon` (texto curto), `weight` (> 0, sorteio), `max_per_match`, `needs_interact`, `model_path` (cena/modelo em `res://assets/`, `.glb`/`.tscn`/`.scn`, que existe: assets já baixados ou gerados por script em `art/blender/`), `params: Dictionary`.

| id | `max_per_match` | `needs_interact` | `params` (faixa travada) | Proposta |
| --- | --- | --- | --- | --- |
| `circulo_mare` | 2 | não | `radius` [3, 6] m; `seconds` [4, 10]; `golden_chance` [0,05, 0,30]; `summon_units` [0, 6] | 4 / **6** / 0,15 / 3 |
| `altar_cobica` | 1 | sim | `gold` = 25; `enemy_bonus` = 0,05 | 25 / 0,05 |
| `poco_calmo` | 1 | sim | `pull_seconds` [0,3, 2] | 1,0 |
| `estatua_antiga` | 1 | sim | `cards` = 1; `items` = 1 | 1 / 1 |
| `selo_chefe` | 1 | sim | `boss_hp_mult` [1,2, 2,0]; `boss_damage_mult` [1,0, 1,5]; `extra_escort` [1, 3]; `chests` = 2 | 1,5 / 1,2 / 2 / 2 |
| `desafio_formacao` | 1 | sim | `units` [3, 8]; `seconds` = 40 | 5 / 40 |
| `mercador_nevoa` | 1 | sim | `offers` = 3 | 3 |

Modelos propostos (o teste só exige `res://assets/` e que exista; sem neon): círculo = anel de pedras de vau escaneadas + a água da D-156 (gerado por script); altar = `estruturas/ruina_lavrada_bloco.glb` com detalhes; poço = mureta de pedra (Mossy Stone Wall, D-153) com a água da D-156; estátua = `estruturas/ruina_lavrada_obelisco.glb`/coluna lavrada; selo = laje lavrada (Defense Wall 02) com marca; desafio = estandarte/obelisco quebrado; mercador = carroça/barraca de madeira (Old Planks/Brown Planks) com lanterna de luz quente (sem emissão neon).

### `MapEventsParams`

| Campo | Regra | Proposta |
| --- | --- | --- |
| `events: Array[MapEventDef]` | os 7 de mapa, na ordem da tabela do §1 | — |
| `full_moon: MapEventDef` | `id` `lua_cheia`, nome "Noite de Lua Cheia" | — |
| `min_events`, `max_events` | 4 e 6 | — |
| `min_from_start` | [30, 80] m da posição inicial da heroína | 40 |
| `min_spacing` | [25, 60] m entre eventos | 35 |
| `map_margin` | [5, 20] m das bordas do mapa | 10 |
| `activate_radius` | [1,5, 3,5] m (no chão) | 2,5 |
| `alert_radius` | [12, 30] m e > 3 × `activate_radius` | 20 |
| `alert_seconds` | [2, 5] | 3 |
| `full_moon_chance` | [0,2, 0,6] | 0,35 |
| `full_moon_xp_mult` | 2 | 2 |
| `full_moon_hide_mult` | [0,3, 0,8] | 0,5 |
| `golden_reward_rarity`, `challenge_reward_rarity` | `"raro"` | — |
| `merchant_prices: Dictionary` | ouro por raridade, inteiro, crescente; comum [10, 30], lendário [50, 150] | 15 / 25 / 45 / 80 |
| `auto_first_s`, `auto_gap_s` | [20, 90] s (regra fixa do robô) | 40 / 40 |

Métodos: `get_event(id)` (null se não existe), `map_kinds() -> PackedStringArray`, **`draw_match(seed: int) -> Dictionary`** `{kinds: Array[String], golden: Array[bool], full_moon: bool}` — puro e determinístico: número de eventos uniforme em [`min_events`, `max_events`], tipos por `weight` sem passar `max_per_match`, `golden[i]` só nos círculos com `golden_chance`, `full_moon` com `full_moon_chance`.

## 3. Modo (`kiting_mode.gd`)

`scenario_setup`:

| Chave | Padrão | O que faz |
| --- | --- | --- |
| `events` | `false` | liga tudo desta decisão; sem ela nada muda (nenhum nó, alerta, inimigo ou log `event`) |
| `events_auto` | `false` | robô: ativa cada evento sozinho (§8) |
| `events_auto_first_s`, `events_auto_gap_s` | dados | sobrepõem `auto_first_s`/`auto_gap_s` (testes) |
| `event_kinds` | sorteio | lista de ids que substitui o sorteio (testes); `[]` = sem eventos de mapa |
| `event_positions` | posicionamento | posições `[x, y, z]` dos `event_kinds` (ajustadas ao chão andável mais perto, ≤ 6 m) |
| `full_moon` | sorteio | `true`/`false` força a lua cheia |
| `circle_seconds`, `circle_golden_chance`, `circle_summon_units`, `challenge_seconds` | dados | sobrepõem os `params` (−1 ou ausente = dados) |

`Flow.play_extra("kiting", …)` devolve `"events": true` em todos os submodos (junto com `leveling` e `loot`).

`get_map_events() -> KitingEvents` (nó **`MapEvents`**, filho do modo; `null` sem `events`).

**Pressão**: `get_pressure()` passa a somar `get_enemy_bonus()` dos eventos nos dois componentes (vida e dano): `(base.x + bônus, base.y + bônus)`, também quando a base é `(1, 1)`. Vale para quem entra em campo depois (como a pressão da D-158, `_press`; chefe e escolta com `pressure_boss_share` da diferença). `get_power()` não muda.

## 4. Sorteio e posicionamento

- Sem `event_kinds`: `get_events()` traz os `kinds`/`golden` de `draw_match(get_map_seed())`, na mesma ordem; `is_full_moon_drawn()` = `full_moon` (ou a chave).
- Posição de cada evento, pela semente do mapa (mesma semente e mesmo começo = mesmos lugares): chão andável (`is_walkable`), no chão (altura do relevo ± 1,5 m), a ≥ `min_from_start` da posição inicial da heroína, a ≥ `min_spacing` dos outros eventos, dentro de `get_map_bounds()` encolhido por `map_margin`, alcançável a pé do começo (`TerrainMap.find_path` chega a ≤ 1,5 m); no círculo, 8 pontos do anel (raio `radius`) também andáveis.
- Vale em todos os submodos (Survivor incluído).

## 5. `KitingEvents` (`res://src/modes/kiting/kiting_events.gd`)

| Método | Contrato |
| --- | --- |
| `get_events() -> Array` | `{index, kind, pos: Vector3, golden: bool, state}`; `state` ∈ `oculto` (mercador de dia), `disponivel`, `ativo` (círculo carregando, selo armado, desafio correndo), `concluido`, `falhou` |
| `get_event_node(i) -> Node3D` | `Evento<i>`, filho do `MapEvents`, na posição, com `Model` (instância do `model_path`, `scene_file_path` igual) e `Marcador` (Label3D com o nome + marca no chão), visível enquanto disponível; círculo dourado com meta `dourado` = true |
| `activate(i) -> bool` | evento interativo disponível com a heroína a ≤ `activate_radius` (no chão): aplica e devolve true; senão false e nada muda. Um uso por evento |
| `interact() -> bool` | o evento interativo disponível mais perto dentro do raio (tecla **`interact`** = G, da fase 3; o círculo não usa); no mercador abre a venda |
| `get_circle_progress(i) -> float` | segundos seguidos dentro do anel |
| `is_full_moon_drawn()`, `is_full_moon_active()` | §7 |
| `get_xp_mult() -> float` | `full_moon_xp_mult` com a lua cheia ativa, senão 1 |
| `get_enemy_bonus() -> float` | soma dos altares usados (`enemy_bonus` cada) |
| `is_seal_armed() -> bool` | selo esperando o próximo chefe |
| `get_challenge_left() -> float` | segundos do desafio em andamento; −1 sem desafio |
| `get_offers(i) -> Array` | mercador: `{id, rarity, price, sold}` |
| `buy_offer(i, k) -> bool` | à noite, perto, oferta não vendida e `get_gold() ≥ price`: cobra, `add_item(id, "mercador")`, marca vendida; senão false |
| `get_alert() -> Control` | o `EventAlert` do HUD |

Sinais: `event_activated(index, kind)`, `event_completed(index, kind, reward)`, `event_failed(index, kind)`. Log, categoria **`event`**: `placed` `{index, kind, x, z, golden}`, `activated` `{index, kind, auto}`, `completed` `{index, kind, reward}` (`reward` ∈ `carta`, `item`, `ouro`, `orbes`, `baus`, …), `failed`, `circle_reset`, `challenge_start` `{formation, units}`, `merchant_bought`, `full_moon_start`.

Inimigos chamados por eventos: meta **`evento`** = id do evento; mesma IA, pool e `enemies_passive`; nascem no anel de surgimento em volta da heroína (D-115); estão em `get_enemies()` mas **não seguram a fase** (o chefe é chamado quando caem os comuns da fase); o reinício da fase (D-037) os tira de campo.

## 6. Cada evento

- **Círculo**: dentro do anel (distância no chão ≤ `radius`) o progresso anda com o relógio da partida; sair zera (log `circle_reset`, volta a `disponivel`); ao completar `seconds` seguidos: `concluido` e a recompensa. Normal: 1 escolha de carta da fase 2 (`KitingLeveling` ganha uma escolha pendente e abre o painel, como a do chefe; contrato: `grant_choices(n)` ou equivalente). Dourado: `add_item(draw_item("raro"))`, sem a carta. Ao começar a carregar pela primeira vez chama `summon_units` inimigos (os tipos da fase) com meta `evento`, fora do anel; reentrar não chama de novo.
- **Altar**: `add_gold(gold)` e `get_enemy_bonus()` += `enemy_bonus`; vale até o fim da partida (o reinício não tira).
- **Poço**: todos os orbes do mapa voam até a heroína e são coletados em ≤ `pull_seconds` (+0,5 s); a experiência de todos entra.
- **Estátua**: 1 escolha de carta (como o círculo) e `add_item(draw_item())`; o ouro não muda.
- **Selo**: fica `ativo` e `is_seal_armed()` até o próximo chefe que entra (inclusive o do Survivor): ele surge com `max_hp × boss_hp_mult` e `attack_damage × boss_damage_mult` (sobre o que teria), escolta com `extra_escort` guardas a mais e, derrubado pela heroína, solta `chests` baús grátis no total (no lugar do 1 da fase 3); depois `concluido`. Reinício com o chefe em campo: o selo vale para o mesmo chefe quando ele voltar.
- **Desafio**: surge uma formação (D-138) compatível com o submodo (nunca `escolta`) de `units` inimigos **elite** (fase 3), com meta `evento`, no anel de surgimento; relógio de `seconds` (relógio da partida). Todos derrotados pela heroína antes do fim e sem nenhum acerto nela desde a ativação (esquiva e bloqueio não contam) → `add_item(draw_item("raro"))`, `concluido`. Acerto ou tempo esgotado → `falhou` (log `failed`), sem item, sem tirar ouro, sem mudar a pressão nem o bônus dos inimigos; os inimigos continuam em campo (só o combate) até caírem ou o reinício os tirar; não recomeça.
- **Mercador**: `oculto` (nó escondido, sem interação) fora da noite (`get_day_night().get_phase() != "noite"`); à noite `disponivel`. 3 ofertas pela semente (itens no sorteio da fase 3, distintos), preço `merchant_prices[raridade]`. G perto abre o **`MerchantPanel`** (um `Control` por oferta com meta `offer_index`, nome, raridade e preço); longe (> `activate_radius`) fecha. Não pausa a partida.

## 7. Noite de Lua Cheia

- Sorteada por partida (§2/§4). Vale na **primeira noite da partida**: a fase `noite` do relógio da D-125 que contém o começo da partida ou vem logo depois; as noites seguintes são normais. `is_full_moon_active()` = sorteada e nessa noite. Começo: log `full_moon_start` e alerta "Lua Cheia".
- Experiência: todo ganho de experiência por abate enquanto ativa vale × `full_moon_xp_mult` (coleta automática e valor do orbe).
- Ocultação (D-141): com ela ativa, a visibilidade-alvo de um inimigo fora da zona iluminada vira `min_visibility + (v − min_visibility) × full_moon_hide_mult`; na zona iluminada continua 1 e o piso do aviso de ataque (`telegraph_min_visibility`) continua valendo. Só apresentação: robôs e IA não leem.

## 8. HUD e mundo (D-137)

- **`EventAlert`** (`Control`, `get_alert()`): texto creme (`#f2ead3`/`#c9bf9f`), fundo musgo da D-137, sem neon, inteiro na tela, sem cobrir `HudDock`, `XpBar`, `GoldCounter`, `LootItems` nem a barra do chefe. Aparece (≤ 2 quadros): no começo da partida com quantos eventos o mapa tem; quando o mercador aparece e quando começa a lua cheia (mesmo longe) — estes somem sozinhos em `alert_seconds`; e enquanto a heroína está a ≤ `alert_radius` de um evento disponível, com o nome dele e, no raio de ativação de um interativo, a tecla atual de `interact` entre colchetes ("[G] Ativar"). Evento usado: o alerta de proximidade some.
- **Marcador** no mundo (`Marcador`): visível enquanto o evento está disponível; some quando é usado.
- Modelos e materiais dos eventos: sem neon (albedo e emissão fora do `is_neon` da D-137; emissão ≤ 0,3), estilo A realista (D-125/D-149–D-154).
- Nada criado por quadro: nós dos eventos, inimigos chamados (pool do modo) e alertas montados no carregamento (D-002/D-129).

## 9. Balanceamento (`BalanceRunner`)

- `var events: bool = false`. Verdadeiro: tudo do `loot = true` da fase 3 **mais** `"events": true, "events_auto": true`.
- **Regra fixa do robô** (`events_auto`): o evento `i` da lista (ordem do sorteio) é ativado sozinho, sem andar, quando o relógio passa de `auto_first_s + i × auto_gap_s`; círculo conta como completado ali (com os inimigos chamados), desafio começa ali (o robô luta com a formação), selo arma, mercador espera a noite e compra as ofertas na ordem enquanto o ouro paga; cartas pela `pick_card` da fase 2. Log `activated` com `auto = true`.
- Resultado ganha `"events_drawn"` (ids sorteados, na ordem), `"events"` (ids usados, na ordem) e `"event_times"` (relógio de cada uso). Sem eventos: `[]`, `[]`, `[]`, e o resto igual.
- Curva: 4–6 sorteados por partida; robô típico do Médio usa ≥ 2 eventos por partida em média.
- Faixas (como a fase 3): robô típico vence o próprio nível em **35–90%** nos 4 níveis × 3 submodos, o nível acima não é mais fácil, o perfeito vence o Expert. Se sair, o implementador mexe nos dados desta decisão (números dos `params`, `auto_*`, chances), nunca nos testes.
- Determinismo; média ≤ 3,0 s por partida, arquivo < 650 s.

## 10. Fora do escopo dos testes (implementador)

- Arte final (modelos por script em `art/blender/` a partir dos pacotes já baixados), animação de ativação, som de cada evento, rastro dos orbes puxados pelo poço, visual da lua cheia (cor do luar pode ficar igual).
- Tela de resultado com os eventos usados (opcional).

## Leituras do testador (a confirmar pelo gerente)

1. **Lua cheia fora dos 4–6**: os "eventos de mapa" são os 7 com lugar no mapa; a lua cheia é sorteada à parte (35%) e vale só na primeira noite. Em treinos de 1–2 min a noite não chega e ela não aparece.
2. **Círculo dourado troca a carta pelo item raro** (não dá os dois).
3. **"Enquanto inimigos atacam"** = ao começar a carregar o círculo chama 3 inimigos (uma vez por círculo), além dos que já estão vindo.
4. **Altar**: "+5% mais fortes" = +0,05 somado nos dois componentes da pressão (vida e dano), para quem entra depois (como a pressão da D-158); os que já estão em campo não mudam.
5. **Selo**: "2 baús" = 2 no total (no lugar do 1 da fase 3); vida ×1,5, dano ×1,2, +2 guardas.
6. **Desafio**: os inimigos do desafio não seguram a fase; falhar não tira nada e a formação continua em campo; esquiva (fase 3) não conta como dano.
7. **Mercador**: não pausa; preço fixo por raridade; some de dia mesmo com ofertas por vender.
8. **Robô**: ativa todos os eventos por horário fixo, sem andar até eles (pior caso de ganho e de pressão), como a abertura de baú da fase 3.
9. **Sem minimapa** no jogo: o "marcador no mapa/mundo" é o `Marcador` no mundo + o alerta no HUD.
