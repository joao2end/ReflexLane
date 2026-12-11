# Contrato: aprimoramentos no modo Reflexo (D-060, D-067, D-068)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita `tests/reflexo/test_aprimoramentos.gd`; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-060** (aprimoramentos: o jogo pausa, efeitos acumulam, tempo pausado não conta para a partida nem para a reação, resultado mostra os escolhidos), **D-067** (as cartas viram melhorias diretas de atributo em 3 categorias: velocidade, recarga e vida), **D-068** (turnos de 30 s; oferta só no fim de cada 1 minuto = a cada 2 turnos; nada no início nem por desvios), D-051 (Reflexo), D-008 (5 minutos, sem contar a escolha), D-013 (nada de LoL), D-002 (dados, sem números soltos), contrato de escala da UI (`CONTRATO_ui_escala.md`). A cadência da D-066 (início + 30 s + 10 desvios) e as cartas especiais (escudo, aviso, corpo, distâncias, Curar) **saíram**.

Rodar: `.\scripts\test.ps1 -Filter test_aprimoramentos` e `.\scripts\test.ps1 -Filter test_bug_aprimoramentos`.

## Dados: `res://data/aprimoramentos.tres` (`AugmentSet`)

| Propriedade | Valor |
| --- | --- |
| `round_seconds` | `30.0` (D-068: duração de um turno) |
| `offer_every_rounds` | `2` (D-068: uma oferta a cada 2 turnos = a cada 1 minuto) |
| `offer_count` | `3` |
| `augments` | **exatamente 9** aprimoramentos (3 categorias × 3 raridades) |

`offer_interval_seconds` e `offer_every_dodges` (D-066) deixam de valer; podem sair do recurso. Nenhuma oferta nasce de desvios.

Cada aprimoramento (`res://src/core/augment.gd`):

| Campo | Regra |
| --- | --- |
| `id` | `"<categoria>_<raridade sem acento>"` (tabela abaixo) |
| `category` | **novo**: `"velocidade"`, `"recarga"` ou `"vida"` |
| `rarity` | `"comum"`, `"rara"` ou `"épica"` |
| `name` | o próprio efeito com o número (tabela). O sinal de menos pode ser `−` (U+2212) ou `-`. |
| `description` | texto curto em português, não vazio, com o mesmo número do título (ex.: `25%`, `2`) |
| `effects` | **um** efeito, exatamente o da tabela |
| `max_stacks` | `>= 2` em todos |

| `id` | `category` | `rarity` | `name` | efeito |
| --- | --- | --- | --- | --- |
| `velocidade_comum` | velocidade | comum | `+15% Velocidade de movimento` | `move_speed` `mul` `1.15` |
| `velocidade_rara` | velocidade | rara | `+25% Velocidade de movimento` | `move_speed` `mul` `1.25` |
| `velocidade_epica` | velocidade | épica | `+35% Velocidade de movimento` | `move_speed` `mul` `1.35` |
| `recarga_comum` | recarga | comum | `−20% Recarga das habilidades` | `cooldown_mult` `mul` `0.8` |
| `recarga_rara` | recarga | rara | `−30% Recarga das habilidades` | `cooldown_mult` `mul` `0.7` |
| `recarga_epica` | recarga | épica | `−40% Recarga das habilidades` | `cooldown_mult` `mul` `0.6` |
| `vida_comum` | vida | comum | `+1 Vida (acertos)` | `max_hits_bonus` `add` `1` |
| `vida_rara` | vida | rara | `+2 Vida (acertos)` | `max_hits_bonus` `add` `2` |
| `vida_epica` | vida | épica | `+3 Vida (acertos)` | `max_hits_bonus` `add` `3` |

## Lista branca de atributos (`stat`) e base

Os atributos antigos continuam na lista branca do `Player` (fora do sorteio, por enquanto); entram dois novos:

| `stat` | Base | O que muda no jogo |
| --- | --- | --- |
| `move_speed` | `player_move_speed` do elo (`elos.tres`) | `current_move_speed()` e a velocidade real de andar |
| `cooldown_mult` | `1.0` | **novo**: multiplica a recarga cheia de **todas** as habilidades Q, W (D-069), E, R, D e F |
| `max_hits_bonus` | `0` | **novo**: acertos extras de vida máxima (só o Reflexo usa) |
| `flash_cooldown`, `flash_distance`, `q_cooldown`, `q_dash_distance`, `heal_amount`, `heal_cooldown`, `heal_speed_bonus`, `heal_speed_seconds` | campo de mesmo nome em `kit_jogavel.tres` | como antes |
| `body_radius` | `Player.BODY_RADIUS` | raio de acerto no Reflexo |
| `shield_hits`, `warn_bonus_seconds` | `0` | como antes |

**Fórmula**: `valor = (base + soma dos add) * produto dos mul` (cada escolha conta uma vez; escolher de novo empilha).

**Recarga (D-067)**: `cooldown_duration(slot)` = recarga base do slot × `get_stat("cooldown_mult")`, onde a base é `get_stat("q_cooldown")` (Q), `kit.e_cooldown` (E), `kit.r_cooldown` (R), `get_stat("flash_cooldown")` (D) e `get_stat("heal_cooldown")` (F). Usar a habilidade põe exatamente esse valor em `cooldown_remaining(slot)`. **D-069**: vale também para o W ativo (Correnteza): base `kit.w_cooldown` (teste em `tests/kit/test_w_correnteza.gd`, contrato `CONTRATO_w_correnteza.md`).

## API do jogador (`res://src/core/player.gd`)

- `get_stat(stat)`, `apply_augment(aug)`, `get_shield_charges()`, `take_hit(...)` com escudo: como antes (D-060).
- **Nunca altera o recurso compartilhado** `res://data/kit_jogavel.tres`.

## Cena do modo (`res://src/modes/reflexo/reflexo_mode.tscn`)

Chaves de `scenario_setup(cfg)`:

| Chave | Valores |
| --- | --- |
| `augments` | `"auto"` (padrão, o que o menu usa): oferta no fim de cada `offer_every_rounds` turnos. `"manual"`: só `open_augment_offer()` (testes). `"off"`: nunca oferece. |
| `seed` | int: semente do sorteio. Mesma semente + mesmas escolhas = mesmas ofertas. |
| `round_seconds` | float: **novo**, sobrescreve `round_seconds` dos dados (só testes). Substitui `augment_interval`. |

Métodos (os de antes continuam: `is_choosing_augment`, `get_augment_offer`, `choose_augment`, `open_augment_offer`, `get_chosen_augments`, `get_augment_stacks`, `get_augment_overlay`):

| Método | Contrato |
| --- | --- |
| `get_round() -> int` | **D-068**: turno atual, começa em `1` |
| `get_round_time_left() -> float` | **D-068**: segundos que faltam no turno (`round_seconds` no começo de cada turno; `0` enquanto a oferta do fim do turno espera a escolha) |
| `get_max_hits() -> int` | **D-067**: limite de acertos = `max_hits` do elo (ou o override) + `roundi(player.get_stat("max_hits_bonus"))` |

### Turnos (D-068)
- Os turnos contam o relógio da partida (`get_clock().elapsed`, que não anda durante a escolha): o turno N vai de `(N-1)·round_seconds` a `N·round_seconds`. Uma partida de 5 min com 30 s tem 10 turnos.
- Fim de um turno **sem** oferta: o próximo turno começa na hora (`get_round()` sobe, `get_round_time_left()` volta a `round_seconds`).
- Fim de um turno **com** oferta: `get_round()` continua N durante a escolha e só vira N+1 depois da escolha.
- O fim do último turno é o fim da partida (`time_up`), sem oferta.
- O relógio pode ser avançado de fora (`get_clock().tick(x)`, usado nos testes): a conferência do fim de turno é feita a cada frame de física comparando o relógio com o próximo limite.
- HUD: um `Label` chamado **`RoundLabel`** dentro do modo (`find_child("RoundLabel", true, false)`), visível, cujo texto contém `Turno N` e os segundos que faltam arredondados para cima (`ceili(get_round_time_left())`; tolerância de 1 s de atraso na atualização). Fonte legível e dentro da tela em 1280x720; não pega mouse.

### Oferta (D-068)
- `augments = "auto"`: **sem oferta no início**. Uma oferta abre quando o relógio chega ao fim de cada `offer_every_rounds` turnos (padrão: 60, 120, 180 e 240 s; tolerância 2 frames de física), desde que a partida não tenha acabado. No máximo 4 ofertas numa partida de 5 min.
- **Desvios não abrem oferta** (nada da D-066).
- `"manual"` e `"off"` nunca abrem sozinhos. `open_augment_offer()` (manual) abre na hora; não muda os turnos.
- `min(offer_count, disponíveis)` aprimoramentos **distintos**, sorteados com a semente; disponível = abaixo de `max_stacks`. Nunca oferece um no máximo; nada disponível: não abre.
- **Categorias distintas (D-067)**: a oferta traz o máximo possível de categorias diferentes — `número de categorias na oferta = min(tamanho da oferta, categorias com algum disponível)`. Com tudo disponível, uma carta de cada categoria.
- Escolha: `choose_augment(i)`, teclas **1/2/3** ou clique na carta (`Button`).

### Pausa durante a escolha (D-060)
Enquanto `is_choosing_augment()`: relógio parado (o turno não anda), habilidades congeladas, lançamento automático parado, jogador congelado, tempo de reação não conta. Não usa `get_tree().paused`.

### Vida (D-067)
- Dano por acerto no Reflexo fixo na partida: `max_hp` inicial do jogador / `max_hits` do elo (como antes).
- Ao escolher um aprimoramento de vida que dá `b` acertos (por qualquer caminho: tecla, clique ou `choose_augment`), no mesmo frame: `get_max_hits()` sobe `b`, `player.max_hp` sobe `b · dano` e `player.hp` sobe `b · dano` (cura o mesmo tanto).
- Logo, `hp / max_hp = (get_max_hits() − acertos) / get_max_hits()`; a barra de vida do herói (`HealthBar.get_fill_ratio()`) mostra essa razão.
- A partida acaba com `max_hits` (estado `"max_hits"`) só quando os acertos chegam a `get_max_hits()`.
- O texto do HUD do modo (`Acertos h/N`) usa `get_max_hits()`.

### Interface das cartas (D-067)
- Camada visível na oferta, **um `Button` por carta**; o texto da carta contém o `name` (o efeito com o número) e a `description`.
- Cada carta tem um descendente chamado **`Icone`** (`TextureRect` com `texture`, ou `Label` com texto não vazio), visível. O conteúdo (textura ou texto) e a cor (`modulate × self_modulate`, vezes a `font_color` se for `Label`) dependem **só da categoria**: iguais na mesma categoria, diferentes entre categorias.
- Legível em 1280x720: cartas e textos dentro da tela, botões ≥ 36 px, fonte ≥ 12 px, cartas sem sobreposição.

### Log (autoload `Log`)

| Evento | Dados |
| --- | --- |
| `augment/offered` | `ids`, `at_s` (`get_clock().elapsed`), `reason` (`"round"` no fim do turno, `"manual"` em `open_augment_offer()`), `round` (int: o turno que terminou; no manual, o turno atual) |
| `augment/chosen` | `id`, `index`, `stacks` |

### Partida nova e resultado
- Partida nova começa sem aprimoramentos, atributos na base, turno 1.
- `get_result()["augments"]` = ids escolhidos na ordem; a tela de resultado mostra o `name` de cada um e cabe em 1280x720 (até 4 ofertas numa partida).

## Testes removidos ou trocados (D-067/D-068)
- Removidos (cartas que saíram do sorteio): Deslize mais longo, Curar que acelera, escudo (jogador e Reflexo), corpo menor, aviso mais longo, cobertura dos exemplos da D-060, magnitudes da D-066, cargas inteiras de escudo.
- Removidos (cadência da D-066): oferta no início, a cada intervalo, no 10º desvio, contador de desvios, `reason` `start`/`time`/`dodges`.
- Trocados: dados (9 entradas, tabela acima), recargas (`cooldown_mult` em Q, E, R, D e F), oferta no início → nenhuma oferta no início; pausa medida numa oferta de fim de turno; ofertas por turno com a semente; resultado com 4 ofertas.
