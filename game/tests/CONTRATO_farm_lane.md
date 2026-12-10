# Contrato: Farm como lane de verdade (D-065)

Escrito pelo agente **testador** antes do código (D-018, D-045). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente/usuário.

Decisões cobertas: D-065 (refina D-007 e D-027), D-027 (6 minions a cada 30 s), D-008 (5 min), D-010 (dificuldade pelo elo), D-036 (faixas de CS/min), D-047 (resultado), D-054 (registro de progresso), D-059 (colisão, não testada aqui). Reaproveitar a lane do Controle de Wave (`src/modes/wave/`: `WaveTower`, `WaveLaner`, minions com `team`, projéteis) é o esperado.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/farm/test_farm_lane.gd` | Torres (aliada e inimiga) atiram em minions e a inimiga no jogador; waves dos dois times nascem e lutam; canhão (`cerco`) na 3ª wave inimiga, com mais vida; adversário (farma nossos minions, provoca o jogador, apanha do jogador, não morre de vez, recua para a torre); objetivos (estrutura, CS/min, last hit sob a torre, canhão, vida) com progresso, falha e fim; painel "Objetivos" no HUD; `MatchResult.farm` com objetivos; tela de resultado com ✓/✗; registro de progresso continua. |
| `tests/farm/test_farm_mode.gd`, `tests/farm/test_minion.gd` | **Continuam valendo sem mudança** (API antiga do Farm). |
| `tests/ui/test_resultado.gd`, `tests/ui/test_menu.gd` | Continuam valendo (botão "Farm", `MatchResult.farm` com 4 argumentos, resultado do Farm aos 5 min). |

Rodar: `.\scripts\test.ps1 -Filter test_farm_lane` e `.\scripts\test.ps1 -Dir res://tests/farm/`.

## Geometria
Igual ao `CONTRATO_modo_wave.md`: plano XZ, `A` = torre aliada, `E` = torre inimiga, `dir` = `A → E`, `M` = meio, `Ra`/`Re` = alcances. A torre aliada fica no lado de `x` menor (`A.x < E.x`): os minions inimigos continuam vindo de `+x`, como no Farm antigo. Distâncias no plano XZ; "dentro do alcance" = `<=`.

## Cena: `res://src/modes/farm/farm_mode.tscn` (mesmo caminho)

### `scenario_setup(cfg)` (antes de entrar na árvore)
Chaves antigas, com o mesmo sentido:
- `elo` (padrão `"bronze"`), `first_wave_delay` (s), `wave_damage_enabled: bool` (padrão `true`; `false` = minions e torres não causam dano em minions; os minions continuam andando).

Chaves novas (knobs de teste; padrões = jogo normal):
- `waves_enabled: bool` (padrão `true`; `false` = nenhuma wave automática).
- `wave_interval: float` (s; padrão = dados, 30 s, D-027).
- `minions_ai: bool` (padrão `true`; `false` = minions ficam parados e não atacam).
- `towers_active: bool` (padrão `true`; `false` = torres não atiram).
- `opponent_ai: bool` (padrão `true`; `false` = o adversário fica parado e não ataca nada).
- `tower_last_hits_target: int` (substitui o N do objetivo `last_hit_sob_torre`).

### Métodos da raiz (antigos continuam)
- `get_player()`, `get_minions(team: String = "enemy") -> Array` (só vivos; **sem argumento = minions inimigos**, os que dão CS, como antes), `get_minion_count()` (inimigos vivos), `get_cs()`, `get_clock()`, `is_match_over()`, `get_elo()`, `get_result()`, `get_result_screen()`, `back_to_menu()`, `auto_navigate`, `scene_requested`, Esc (D-047).
- **Novos:** `get_towers() -> Array` (2 torres), `get_opponent() -> Node` (o adversário, nunca `null`), `get_objectives() -> Array` (abaixo), `get_wave_count() -> int` (waves inimigas já nascidas), `spawn_minion(team: String, pos: Vector3, kind: String = "normal") -> Node3D` (põe um minion do time na posição; entra em `get_minions(team)`, conta CS/objetivos como qualquer outro; `kind = "cerco"` cria o canhão).

### Torres (cada item de `get_towers()`, Node3D)
- `team` (`"ally"`/`"enemy"`), `attack_range: float` (> 0), `attack_interval: float` (> 0). Mesmo comportamento da `WaveTower`: tiro no minion do outro time mais próximo dentro do alcance (`take_damage(x, false)`, não dá CS); **só a torre inimiga** atira no jogador, e só quando não há minion aliado no alcance dela (`Player.take_hit`). Nunca no próprio time nem fora do alcance. Indestrutíveis na v1.

### Waves (D-027, D-065)
- A cada `wave_interval`, nasce uma wave aliada (perto de `A`) e uma inimiga (perto de `E`), a primeira em `first_wave_delay`. Cada wave tem 6 minions normais.
- A cada 3ª wave **inimiga** (3ª, 6ª, 9ª...), a wave inclui **um** minion de cerco (`kind == "cerco"`), com `max_hp` maior que o de um minion normal. Nas outras waves inimigas não há cerco. (Se a 3ª wave tem 6 ou 7 minions fica a critério; o teste só exige ≥ 6 e exatamente 1 cerco.)
- Cada minion: `Unit` com `team: String` e `kind: String` (`"normal"` ou `"cerco"`). Com `minions_ai`, aliados andam `A → E`, inimigos `E → A`, lutam entre si (dano progressivo, D-007) e param no alcance da torre adversária.
- Só o último golpe do jogador (`by_player`) em minion **inimigo** conta CS.

### Adversário (`get_opponent()`)
Laner inimigo com IA (pode estender a `WaveLaner`), mas **é um `Unit`** (o jogador pode atacá-lo com `command_attack`).
- Propriedades: `cs: int` (last hits dele em minions **aliados**), `attack_range: float` (alcance do ataque básico / projétil de provocação), `harass_interval: float` (s entre provocações, > 0), `harass_damage: float` (= `Difficulty.params(elo).opponent_harass_damage`, campo novo de `EloParams` em `res://data/elos.tres`, > 0 e nunca menor ao subir de elo, D-010), `retreat_hp_ratio: float` (0 < x < 1).
- Com `opponent_ai`: anda até minions aliados e dá o último golpe (soma `cs`; não conta CS do jogador); quando o jogador está a dist ≤ `attack_range`, provoca com um ataque a cada `harass_interval` (dano via `Player.take_hit(harass_damage, ...)`); não entra no alcance da torre aliada para farmar.
- Apanha do jogador (`take_damage`), mas não morre de vez: se a vida chega a 0, em até 10 s `get_opponent()` devolve um adversário vivo com vida cheia (o mesmo nó ou outro). Abater o adversário não conta CS.
- Com vida abaixo de `retreat_hp_ratio * max_hp`, recua para dentro do alcance da torre inimiga (dist a `E` ≤ `Re`).

### Objetivos: `get_objectives() -> Array[Dictionary]`
Sempre 4 itens, **nesta ordem**, cada um com `id: String`, `name: String` (nome de exibição, não vazio), `progress: float` (0..1), `done: bool`, `failed: bool`. Nunca `done` e `failed` juntos. Um objetivo `done` ou `failed` fica travado. **No fim da partida todo objetivo fica `done` ou `failed`** (exatamente um dos dois).

| `id` | Regra |
| --- | --- |
| `cs_por_minuto` | Meta = `FarmObjectives.cs_per_min_target(elo)`: o piso da faixa do elo jogado na D-036 (bronze 5,0; prata 5,5; ouro 6,3; platina 7,0; esmeralda 7,4; diamante 8,0; mestre 9,0; grão-mestre 10,0; desafiante 11,0; ferro: 5,0, proposta). `progress = clamp(cs_per_min / meta, 0, 1)` com `cs_per_min = get_cs() / (clock.elapsed / 60)` (0 com tempo 0). Só se decide no fim: `done = cs_per_min ≥ meta`, senão `failed`. |
| `last_hit_sob_torre` | Conta (`count: int`) os last hits do jogador em minions inimigos que estavam a dist ≤ `Ra` da torre aliada ao morrer. Meta `target: int` (≥ 1; dados, ou o knob `tower_last_hits_target`). `progress = min(count / target, 1)`; `done` assim que `count ≥ target`; no fim sem atingir, `failed`. O dicionário tem também as chaves `count` e `target`. |
| `canhao` | Todo minion inimigo `cerco` precisa morrer pelo último golpe do jogador. `failed` assim que um cerco inimigo morre por outra coisa (minion, torre, `take_damage(x, false)`). `progress` = cercos inimigos que o jogador abateu / cercos inimigos que já nasceram (0 sem nenhum). No fim sem falha: `done` se o jogador abateu pelo menos 1 cerco (sem nenhum cerco abatido: a critério, ver dúvidas). |
| `vida` | `failed` assim que `player.hp / player.max_hp < FarmObjectives.MIN_HP_RATIO` (= 0,30), por qualquer causa, mesmo que a vida volte depois. No fim sem falha: `done`. `progress` a critério (0..1). |

`res://src/modes/farm/farm_objectives.gd` (`class_name FarmObjectives`): `const IDS = ["cs_por_minuto", "last_hit_sob_torre", "canhao", "vida"]`, `const MIN_HP_RATIO = 0.3`, `static func cs_per_min_target(elo: String) -> float`.

### HUD
Painel visível com o título **"Objetivos"** e o `name` de cada objetivo (Label/RichTextLabel em qualquer lugar da cena do modo), atualizado com o progresso.

### Fim e resultado
- 5 min (D-008) encerra, como antes (`match/ended` uma vez).
- `MatchResult.farm(elo_played, cs, seconds, hp_ratio, objectives: Array = [])`: as chaves antigas sem mudança (o `rating` continua `EloScore.rate`) e mais `objectives` (a lista recebida: `id`, `name`, `done`, `failed`, ...). Chamada com 4 argumentos continua valendo (`objectives = []`).
- O modo monta o resultado com `get_objectives()` do fim, chama `ProgressStore.record_match` (um registro novo em `history("farm")`) e abre `resultado.tscn`.
- Tela de resultado do Farm: além do que já mostra, lista cada objetivo pelo `name`, com **✓** se `done` e **✗** se não. (O teste conta os caracteres ✓ e ✗ no texto visível da tela; não use esses símbolos em outro lugar dessa tela.)

## Menu
O botão **"Farm"** continua (`tests/ui/test_menu.gd`).
