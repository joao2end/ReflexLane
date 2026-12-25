# Contrato D-171: cinco tomos novos (Sobrevivencia)

Testes: `tests/kiting/test_melhorias_d171.gd`. Decisoes: D-171, D-158 (fases 2 e 4), D-163, D-168, D-170.

## Dados (`res://data/nivel_partida.tres`, `LevelingParams.tomes`)
Cinco `PickupItem` kind `tomo`, `stack_decay = 1.0` (cada escolha vale o mesmo). `tome_ids()` passa a ter 12.

| id | nome | icon | buff_stat | stack_bonus | stack_cap | pilhas ate o teto |
| --- | --- | --- | --- | --- | --- | --- |
| multiplicacao | Multiplicação | MUL | projectile_count | 1 | 3 | 3 |
| volume | Volume | VOL | projectile_size | 0,15 | 0,60 | 4 |
| impeto | Ímpeto | IMP | projectile_speed | 0,15 | 0,60 | 4 |
| sanguessuga | Sanguessuga | SAN | lifesteal | 0,03 | 0,12 | 4 |
| couraca | Couraça | COU | damage_reduction | 0,06 | 0,30 | 5 |

Cada um: `color` na paleta, `description` em portugues (<= 120 caracteres) citando o numero de cada escolha e o teto (Multiplicacao: "+1 projétil", "3", sem %).

## Player
`get_projectile_count()` = 1 + bonus de multiplicacao; `get_projectile_size_mult()` = 1 + volume; `get_projectile_hit_radius()` = raio base (> 0, dado do kit) x tamanho; `get_attack_projectile_speed()` x (1 + impeto); `get_lifesteal()`; `get_damage_taken_mult()` = 1 - couraca (aplicado em `take_hit`, qualquer kind).

## Efeitos
- Multiplicacao: os projeteis saem no mesmo ataque, abertos em leque (nao ficam no mesmo ponto), todos chegam ao alvo (`attack_landed` a cada um).
- Volume: escala do no do projetil em voo x(1 + bonus).
- Impeto: velocidade medida em voo x(1 + bonus).
- Sanguessuga: cura bonus x dano causado (sinal `damaged` do inimigo), nunca acima de `max_hp`; dano sofrido nao cura.
- Couraca: golpe de 10 tira 10 x (1 - bonus).
- No teto `apply_card` recusa, `is_card_valid` falso, pilhas e bonus nao passam (nem por `add_upgrade`).

## Sorteio, chefe, seletor
- Entram nas cartas de subida de nivel; a carta traz nome e texto (novos: texto da `description`/total seguinte; Multiplicacao "+1", sem %), `level` = pilha + 1.
- A escolha extra do chefe sai do mesmo sorteio.
- `selector_off` com `tomo:<id>` os tira; o Seletor lista 12 tomos, minimo 3 ligados.
- Visual (D-163): `modelos_itens.tres` `tomes` ganha as 5 entradas (livro_tomo, `color` distinta, `symbol` em `assets/simbolos/<id>.png` >= 64 px, forma distinta).

## Duvidas
1. Baus dao itens passivos e as quedas de monstro/chefe sao as 3 melhorias da D-157; os tomos proprios so vem das cartas. Testado: escolha do chefe. Baus/quedas diretas ficam a decidir.
2. Dano de cada projetil extra (cheio vs. reduzido) nao testado.
3. Testes antigos que contam 7 tomos (test_nivel_partida_d158, TOMES de seletor_d158) vao conflitar; precisam de emenda travada.

## Decisoes do gerente (acrescentadas)
- Os tomos novos vem so das cartas de subida de nivel e da escolha extra do chefe (sem queda no chao nem bau).
- `LevelingParams.extra_projectile_damage = 0.6` (dados): cada projetil extra da Multiplicacao causa 60% do dano; o principal, 100%.
- Volume: o raio de acerto e real; o projetil acerta inimigo a ate `get_projectile_hit_radius()` (distancia centro a centro no chao) do seu caminho. Teste: inimigo a 1,3x o raio base e atingido com +60%, nao sem Volume.
- Emendados (D-171) os testes antigos de 7 tomos: `TOMES` em `_support/seletor_d158.gd` e `_support/drops_d163.gd`, `test_nivel_partida_d158.gd`, `test_seletor_store_d158.gd`, `test_seletor_d158.gd`.
