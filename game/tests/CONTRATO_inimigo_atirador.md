# Contrato: segundo tipo de inimigo do Kiting, o atirador

Escrito pelo testador antes do código (D-018, D-045). O implementador não edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossível, avisa o gerente/usuário.

Decisões cobertas: D-006, D-010, D-023, D-024, D-025, D-029, D-030 (2 tipos de inimigo), D-037, D-082 (alcance maior do atirador).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kiting/test_inimigo_atirador.gd` | Dados do atirador por elo; composição das fases; setup com tipo; telegrafia (windup); projétil visível que viaja com o tempo; parado leva acerto `projectile` e a fase recomeça; desvio lateral faz errar e o projétil some; reinício remove projéteis; atirador passivo não atira; corpo a corpo continua igual. |
| `tests/kiting/test_alcance_atirador.gd` | D-082: em todo elo `ranged_attack_range` >= 7 m, > `player_attack_range` e <= `vision_radius` - 3; no ouro, o atirador começa a telegrafia com a heroína entre `alcance - 0,5` e `alcance + 0,1` m (e nunca a menos de 6,5 m), não mais perto. |
| `tests/scenarios/kiting/atirador_parado_toma_projetil.json` | Caso de falha com input real: parado diante do atirador leva acerto de projétil e a fase recomeça. |
| `tests/scenarios/kiting/fase_mista_corpo_a_corpo_e_atirador.json` | Setup misto: entrada `[x,y,z]` vira corpo a corpo, entrada `{"pos", "type": "ranged"}` vira atirador. |

## Dados (`res://data/elos.tres`, campos novos de `EloParams`)

Todos > 0, em **todos** os elos (D-010, D-029: os valores são do implementador e se balanceiam depois; os testes só fixam relações):

- `ranged_attack_range` (m): distância de onde o atirador dispara. Precisa ser maior que o alcance do corpo a corpo (`KitingEnemy.ATTACK_RANGE`). **D-082:** em todo elo, `>= 7,0` m, `> player_attack_range` (o alcance do ataque básico da heroína) e `<= vision_radius - 3` (D-075).
- `ranged_projectile_speed` (m/s): velocidade do projétil (finita: o projétil não é instantâneo).
- `ranged_projectile_radius` (m): raio de acerto do projétil.
- `ranged_windup` (s): tempo de telegrafia entre começar o ataque e soltar o projétil.
- `ranged_attack_cooldown` (s): intervalo entre disparos.

Regras entre os números:
- **Desviável**: `player_move_speed * ranged_attack_range / ranged_projectile_speed > ranged_projectile_radius + Player.BODY_RADIUS` (reagindo no instante do disparo feito do alcance máximo, dá tempo de sair da linha).
- Subindo de elo, `ranged_projectile_speed` nunca diminui e `ranged_windup` nunca aumenta (inimigos não ficam mais fracos, D-010).
- Vida, dano e velocidade de andar do atirador usam os campos `enemy_*` já existentes.

## Composição das fases (D-024 continua: fase n tem n inimigos)

- `KitingRun.enemy_types_for_phase(phase: int) -> Array` (estática): lista de `"melee"` / `"ranged"` com tamanho `enemies_for_phase(phase)`, determinística.
- Fases 1 e 2: só `"melee"`. Fases 3, 4 e 5: pelo menos um `"ranged"` **e** pelo menos um `"melee"`.
- A fase normal (sem `enemies` no setup) cria exatamente esses tipos.
- Reinício de fase (D-023, D-037) recria os mesmos tipos nas mesmas posições.

## Setup do modo Kiting (`scenario_setup`)

- `enemies`: cada entrada é `[x, y, z]` (corpo a corpo, como antes) **ou** um dicionário `{"pos": [x, y, z], "type": "melee" | "ranged"}` (`type` ausente = `"melee"`). A ordem da lista é a ordem de `get_enemies()` e dos nomes `Enemies/Enemy0`, `Enemies/Enemy1`, ...
- `enemies_passive: true` vale para os dois tipos: o atirador também não anda, não telegrafa e não atira.

## API

### Raiz do modo (`kiting_mode.tscn`)
- `get_projectiles() -> Array`: projéteis em voo (vazio quando não há nenhum).
- Filho `Projectiles` (Node3D): contêiner dos projéteis em voo.

### Todo inimigo do Kiting (estende `Unit`, aparece em `get_enemies()` e em `Enemies`)
- `enemy_type: String`: `"melee"` (o perseguidor atual, que continua igual) ou `"ranged"`.
- `passive`, `active`, `take_damage(amount, by_player)`, sinal `died` como hoje.

### Atirador (`enemy_type == "ranged"`)
- Anda até ficar a no máximo `ranged_attack_range` do jogador, **para ali e começa a telegrafia** (com o jogador parado, a telegrafia começa com a distância entre `ranged_attack_range - 0,5` e `ranged_attack_range + 0,1`; D-082) e **mantém distância**: com o jogador parado, nunca chega mais perto que 75% do alcance (não vira corpo a corpo).
- Ataque em duas etapas: telegrafia de `ranged_windup` segundos (`is_winding_up() -> bool` verdadeiro e filho `Telegraph` (Node3D) visível só nesse período), depois solta um projétil mirando a posição do jogador.
- Não começa ataque com o jogador invisível (como o corpo a corpo).

### Projétil (Node3D filho de `Projectiles`)
- Visível (`is_visible_in_tree()` e ao menos um `GeometryInstance3D` visível como descendente).
- `hit_radius: float` = `ranged_projectile_radius`.
- Viaja em **linha reta** (sem perseguir o jogador) a `ranged_projectile_speed` a partir do atirador, rumo ao ponto mirado.
- Acerta quando a distância no chão (x, z) até o jogador fica ≤ `hit_radius + Player.BODY_RADIUS`: chama `Player.take_hit(dano, origem, "projectile")` (D-025; `KitingRun.HIT_PROJECTILE`), o que reinicia a fase (D-023), e some.
- Errou: some depois de percorrer no máximo `1,5 × ranged_attack_range`.
- Projétil já disparado continua voando mesmo se o atirador ficar passivo ou morrer.
- Reinício de fase (D-037) remove todos os projéteis em voo (`get_projectiles()` vazio e `Projectiles` sem filhos).

### Log
- `combat/projectile_fired` ao soltar o projétil.
- `combat/projectile_hit` quando acerta o jogador (além do `combat/hit_taken` existente, com `data.kind == "projectile"`).
- `combat/projectile_missed` quando some sem acertar (inclusive por alcance esgotado; não quando é removido por reinício de fase).

## Dúvidas para o usuário (não fixadas nos testes)
1. A mira trava no **início** da telegrafia ou no **disparo**? Os testes só exigem desvio reagindo depois do disparo, que vale nos dois casos.
2. O atirador **recua** quando o jogador se aproxima (kiting reverso) ou só para de avançar? Os testes não exigem recuo.
3. ~~Alcance do atirador em relação ao alcance de ataque do jogador~~: respondida pela D-082 (maior).
4. Quantos atiradores por fase (3, 4, 5)? Os testes só exigem pelo menos um atirador e pelo menos um corpo a corpo.
5. Modelo do atirador (D-040/D-042: inimigo = Imp; o atirador seria a variação de cor do Imp ou outro modelo?). Fora destes testes.

## D-105

As fases 3-5 do Misto podem ter tambem `"goo"` (Gosmento) e `"stunner"` (Atordoador); a composicao vem de `data/kiting_submodos.tres` (`phase_types`). Continua valendo: fases 1-2 so corpo a corpo; fases 3-5 com pelo menos um atirador e um corpo a corpo. Ver `CONTRATO_monstros_escudo.md`.
