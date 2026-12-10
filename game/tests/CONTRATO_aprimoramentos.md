# Contrato: aprimoramentos no modo Reflexo (D-060)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita `tests/reflexo/test_aprimoramentos.gd`; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-060** (aprimoramentos: 3 sorteados no início e a cada 60 s, o jogo pausa, efeitos acumulam, tempo pausado não conta para a partida nem para a reação, resultado mostra os escolhidos), D-051 (Reflexo), D-008 (5 minutos, sem contar a escolha), D-013 (nomes originais, nada de LoL), D-032/D-038 (kit: Flash, Deslize, Curar), D-025 (acerto), D-002 (dados, sem números soltos), contrato de escala da UI (`CONTRATO_ui_escala.md`).

Rodar: `.\scripts\test.ps1 -Filter test_aprimoramentos`.

## Dados: `res://data/aprimoramentos.tres`

Recurso com:

| Propriedade | Valor |
| --- | --- |
| `offer_interval_seconds` | `60.0` (D-060) |
| `offer_count` | `3` (D-060) |
| `augments` | Array de recursos (script sugerido `res://src/core/augment.gd`), **≥ 12** |

Cada aprimoramento:

| Campo | Regra |
| --- | --- |
| `id` | String única, não vazia (ex.: `"passo_leve"`) |
| `name` | nome de exibição em português, original, único; **nada de nomes do LoL** (D-013) |
| `description` | texto curto em português, não vazio, dizendo o efeito |
| `rarity` | opcional (String) |
| `effects` | Array não vazio de `{"stat": String, "op": "add" \| "mul", "value": float}` |
| `max_stacks` | int ≥ 1 (pelo menos 3 aprimoramentos com `max_stacks ≥ 2`) |

Regras testadas:
- `stat` está na lista branca (abaixo); `op` é `"add"` ou `"mul"`; `mul` tem `value > 0`.
- **Todo efeito ajuda a desviar**: cooldowns e `body_radius` diminuem (`add < 0` ou `mul < 1`); os outros atributos aumentam (`add > 0` ou `mul > 1`).
- Mesmo empilhado até `max_stacks`, cada atributo continua `> 0` (cooldowns, `body_radius`).
- O conjunto cobre os exemplos de D-060: `move_speed`, `flash_cooldown`, `q_dash_distance`, `shield_hits`, `warn_bonus_seconds`, `q_cooldown`, `heal_speed_bonus` ou `heal_speed_seconds` (Curar que também acelera), `body_radius`.

## Lista branca de atributos (`stat`) e base

| `stat` | Base (sem aprimoramentos) | O que muda no jogo |
| --- | --- | --- |
| `move_speed` | `player_move_speed` do elo (`elos.tres`) | `current_move_speed()` e a velocidade real de andar |
| `flash_cooldown` | `kit.flash_cooldown` | `cooldown_duration("d")`, `cooldown_remaining("d")` logo após o Flash |
| `flash_distance` | `kit.flash_distance` | alcance máximo do Flash |
| `q_cooldown` | `kit.q_cooldown` | `cooldown_duration("q")`, `cooldown_remaining("q")` logo após o Q |
| `q_dash_distance` | `kit.q_dash_distance` | distância percorrida pelo Q |
| `heal_amount` | `kit.heal_amount` | vida curada pelo Curar |
| `heal_cooldown` | `kit.heal_cooldown` | `cooldown_duration("f")` |
| `heal_speed_bonus` | `kit.heal_speed_bonus` | bônus de velocidade do Curar (`current_move_speed()` durante o efeito = `move_speed + heal_speed_bonus`) |
| `heal_speed_seconds` | `kit.heal_speed_seconds` | duração do bônus do Curar |
| `body_radius` | `Player.BODY_RADIUS` (a constante continua existindo) | raio usado nos acertos do Reflexo |
| `shield_hits` | `0` | cargas de escudo concedidas (cada uma absorve um acerto) |
| `warn_bonus_seconds` | `0` | **só o Reflexo usa**: segundos somados ao aviso de toda habilidade lançada depois |

**Fórmula** (efeitos acumulam): `valor = (base + soma dos add) * produto dos mul`, somando todos os efeitos de todos os aprimoramentos aplicados (cada escolha conta uma vez; escolher de novo empilha).

## API do jogador (`res://src/core/player.gd`) — vale para qualquer modo

- `get_stat(stat: String) -> float`: valor atual do atributo da lista branca (base + aprimoramentos). Os métodos de sempre (`current_move_speed`, `cooldown_duration`, `cast_q`, `cast_flash`, `cast_heal`) passam a usar esses valores.
- `apply_augment(aug: Resource)`: aplica uma vez os `effects` de um aprimoramento de `aprimoramentos.tres`. Efeito com `stat` fora da lista branca é ignorado.
- `get_shield_charges() -> int`: cargas de escudo restantes. Cada `add` em `shield_hits` dá cargas na hora; uma carga gasta não volta.
- `take_hit(...)` com carga de escudo: **bloqueia** — gasta uma carga, não conta acerto (`get_hits_taken()` igual), não tira vida, **não** emite `hit_taken`; emite o sinal `hit_blocked(kind: String)` e loga `combat/hit_blocked`.
- **Nunca altera o recurso compartilhado** `res://data/kit_jogavel.tres` (um jogador novo/uma partida nova começa da base).

## Cena do modo (`res://src/modes/reflexo/reflexo_mode.tscn`) — extensão de `CONTRATO_modo_reflexo.md`

Novas chaves em `scenario_setup(cfg)`:

| Chave | Valores |
| --- | --- |
| `augments` | `"auto"` (padrão; o que o menu usa): oferta no início e a cada `offer_interval_seconds` de partida. `"manual"`: só abre oferta por `open_augment_offer()` (testes). `"off"`: nunca oferece. |
| `seed` | int: semente do sorteio das ofertas. Mesma semente + mesmas escolhas = mesmas ofertas. Sem `seed`, aleatória. |
| `augment_interval` | float: sobrescreve `offer_interval_seconds` (só testes). |

Novos métodos:

| Método | Contrato |
| --- | --- |
| `is_choosing_augment() -> bool` | true enquanto uma oferta espera a escolha |
| `get_augment_offer() -> Array` | ids (String) da oferta aberta, na ordem das cartas; `[]` sem oferta |
| `choose_augment(index: int) -> bool` | escolhe a carta `index` (0, 1, 2): aplica no jogador (`apply_augment`), fecha a oferta e retoma o jogo. Índice inválido ou sem oferta: `false` e nada muda |
| `open_augment_offer() -> bool` | abre uma oferta agora (a mesma do tempo); `false` se já há oferta, se `augments = "off"`, se a partida acabou ou se nenhum aprimoramento está disponível |
| `get_chosen_augments() -> Array` | ids escolhidos na ordem (repetidos quando empilha) |
| `get_augment_stacks(id: String) -> int` | quantas vezes `id` foi escolhido |
| `get_augment_overlay() -> Control` | a camada das cartas (dentro do modo) |
| `get_stats()` | ganha a chave `blocked` (int) |

### Oferta
- `min(offer_count, disponíveis)` aprimoramentos **distintos**, sorteados com a semente; disponível = ainda abaixo de `max_stacks`. Nunca oferece aprimoramento no máximo. Nada disponível: não abre oferta (o jogo segue).
- `augments = "auto"`: a primeira oferta abre no início (até 2 frames de física) e as seguintes quando o relógio da partida (`get_clock().elapsed`, que não conta a escolha) chega a cada múltiplo de `offer_interval_seconds` (tolerância testada: 2 frames).
- Escolha: `choose_augment(i)`, teclas **1/2/3** (carta 0/1/2; fora de uma oferta não fazem nada) ou clique na carta (cada carta é um `Button`; `pressed` escolhe).

### Pausa durante a escolha (D-060)
Enquanto `is_choosing_augment()`:
- Relógio da partida parado (`get_clock().elapsed` não anda).
- Habilidades em andamento congeladas: aviso não avança, projétil não anda, nada se resolve; o lançamento automático não lança nada.
- Jogador congelado: não anda, recargas não descem.
- O tempo de reação (D-051) não conta os frames da escolha.
- **Não use `get_tree().paused`**: os testes (GUT) rodam na mesma árvore; a pausa é do modo.

O bônus de aviso (`warn_bonus_seconds`) vale para habilidades lançadas depois da escolha (avisos em andamento não mudam).

### Escudo no Reflexo
Habilidade que acerta o jogador com carga de escudo: resolve como **bloqueio** — `blocked += 1`, não conta `hit` nem `dodged`, não chega perto do `max_hits`, log `reflexo/blocked` com `id`, `type`. Sem carga, acerto normal.

### `body_radius`
O Reflexo usa `player.get_stat("body_radius")` (não mais a constante) nos testes de acerto de linha e de círculo.

### Interface
- `get_augment_overlay()` visível na árvore durante a oferta, com **exatamente um `Button` por carta**; o texto da carta (texto do botão + `Label`s dentro dele) contém o `name` e a `description` do aprimoramento. Fora da oferta, invisível (ou `null`).
- Legível em 1280x720 (mesma conta do `CONTRATO_ui_escala.md`): cartas e textos dentro da tela, botões ≥ 36 px de tela, fonte ≥ 12 px de tela, cartas sem sobreposição.

### Log (autoload `Log`)

| Evento | Dados |
| --- | --- |
| `augment/offered` | `ids` (Array de String, a oferta), `at_s` (float, `get_clock().elapsed`) |
| `augment/chosen` | `id`, `index`, `stacks` (depois da escolha) |
| `reflexo/blocked` | `id`, `type` |
| `combat/hit_blocked` | `kind` (do jogador) |

### Partida nova e resultado
- Partida nova (`Flow.build_mode("reflexo", ...)`, "Jogar de novo") começa sem aprimoramentos e com os atributos na base.
- `get_result()` ganha `augments`: Array dos ids escolhidos (mesma ordem de `get_chosen_augments()`).
- Tela de resultado (`resultado.tscn`) com `mode = "reflexo"` e `augments` não vazio mostra o `name` de cada aprimoramento escolhido (empilhado pode aparecer uma vez com a contagem, ex.: `Passo Leve x2`), dentro da tela em 1280x720.

## Mudanças em testes antigos (D-060)
Como o padrão agora abre uma oferta (e pausa) no início, os testes antigos do Reflexo passam `"augments": "off"`: `tests/reflexo/test_modo_reflexo.gd` (helper `_mode`) e `tests/som/test_sfx_cobertura.gd` (aviso do Reflexo). Nenhuma asserção foi enfraquecida.
