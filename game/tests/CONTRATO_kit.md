# Contrato: kit do personagem jogável (D-031, D-032)

Escrito pelo testador antes do código. O implementador não edita os testes (`tests/kit/test_kit_jogavel.gd`).

## Dados
`res://data/kit_jogavel.tres` (Resource com script `res://src/core/kit_params.gd`). Campos, todos > 0:
`q_dash_distance`, `q_bonus_damage`, `q_cooldown`, `w_hits_to_proc` (= 3), `w_true_damage`, `e_knockback_distance`, `e_stun_seconds`, `e_cooldown`, `r_duration`, `r_bonus_ad`, `r_stealth_seconds`, `r_cooldown`, `flash_distance` (> `q_dash_distance`), `flash_cooldown`, `heal_amount`, `heal_speed_bonus`, `heal_speed_seconds`, `heal_cooldown`. Valores iniciais são chute do implementador; o balanceamento vem depois (D-029).

## Player (`res://src/core/player.gd`)
- `cast_q(point: Vector3)`: rola `q_dash_distance` na direção do ponto (em até ~0,5 s) e deixa o próximo ataque básico com `+q_bonus_damage`. Durante o R, também deixa invisível por `r_stealth_seconds`.
- Passiva inata "Ressaca" (D-069; antes era o W passivo, agora sem tecla): o 3º acerto básico **seguido no mesmo alvo** soma `w_true_damage`; trocar de alvo zera a contagem; depois do 3º a contagem recomeça. O W agora é o ativo "Correnteza": ver `tests/CONTRATO_w_correnteza.md`.
- `cast_e(target: Node3D)`: empurra o alvo `e_knockback_distance` para longe do jogador. Se uma parede (corpo de física na **camada 2**) estiver no caminho, o alvo para nela e fica atordoado `e_stun_seconds` (`target.is_stunned()`).
- `cast_r()`: `attack_damage()` soma `r_bonus_ad` por `r_duration`.
- `cast_flash(point)` (tecla D): teleporte instantâneo até o ponto, limitado a `flash_distance`.
- `cast_heal()` (tecla F): `hp += heal_amount` (limitado a `max_hp`) e `current_move_speed()` soma `heal_speed_bonus` por `heal_speed_seconds`.
- `cooldown_remaining(slot)` com slot em `q`, `w` (D-069), `e`, `r`, `d`, `f`; usar em recarga não faz nada.
- `attack_damage()`, `is_stealthed()`, `has_empowered_attack()`, `current_move_speed()`.
- Teclas: Q, R, D e F (ações `ability_q`, `ability_r`, `spell_d`, `spell_f`) usam as habilidades em direção ao cursor; E no alvo sob o cursor.
- Reinício de fase (D-037): recargas e efeitos (R, invisibilidade, Curar, ataque fortalecido, contagem do W) voltam ao início.

## Alvo (Unit)
- Sinal `damaged(amount, by_player)` uma vez por ataque, com o dano total daquele ataque (bônus do Q e do W incluídos).
- `is_stunned()`; atordoado não anda nem ataca.

## Modo Kiting (setup)
- `enemies_passive: true`: inimigos não andam nem atacam (para testes de habilidade).
- `enemies: [[x,y,z], ...]`: cria exatamente esses inimigos na fase inicial (mesmo que a lista tenha mais inimigos que o número da fase).

## D-105 (E do Kiting = escudo)

O `cast_e` deixou de empurrar: no Kiting o E levanta o **Escudo da Maré** (`e_shield_seconds`, `e_shield_cooldown` no lugar de `e_knockback_distance`/`e_stun_seconds`/`e_cooldown`). Os testes do empurrao sairam de `test_kit_jogavel.gd`; o escudo esta em `tests/kit/test_escudo_e.gd` e em `CONTRATO_monstros_escudo.md`.
