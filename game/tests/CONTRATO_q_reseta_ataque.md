# Contrato: o Q reinicia o ataque básico (D-031, Vayne)

Escrito pelo testador antes do código. O implementador não edita os testes (`tests/kit/test_q_reseta_ataque.gd`).

## Relato do usuário
"Ao usar o q, o tempo de recarga é zerado" — esclarecido pelo usuário: ele quer que o Q (Deslize)
**zere o tempo do ataque básico**, como o Tumble da Vayne no LoL (D-031: o kit copia as mecânicas da Vayne).
Hoje `cast_q` não mexe em `_cooldown_left` (tempo entre ataques básicos), então o ataque fortalecido
depois do Q ainda espera o `attack_cooldown` inteiro. É mecânica faltando, não regressão.

## Player (`res://src/core/player.gd`)
- **Novo:** `attack_cooldown_remaining() -> float`: segundos até o próximo ataque básico poder sair; 0 = pronto.
  Logo depois de um ataque, fica em `(0, attack_cooldown]`.
- `cast_q(point)` que **de fato sai** (Q fora de recarga, jogador ativo) zera o tempo do ataque básico
  (`attack_cooldown_remaining() == 0` logo após a chamada, e pela tecla Q também).
- Consequência: com um alvo no alcance e `command_attack` ativo, o ataque (fortalecido) sai assim que o
  rolamento termina. Medido nos testes: o 2º acerto chega em menos de `0,7 × attack_cooldown` depois do 1º, e em
  menos de `q_dash_seconds + voo do projétil + 0,15 s` depois do Q.
- Sem Q, o próximo ataque espera o `attack_cooldown` inteiro (≥ `0,85 × attack_cooldown` entre acertos).
- **Q em recarga não reinicia nada**: o tempo do ataque básico não muda e o próximo acerto espera o `attack_cooldown`.
- O Q não mexe nas recargas: o próprio Q vai para `q_cooldown` e fica > 0, só diminuindo, até perto do fim;
  E, R, D e F ficam exatamente como estavam.

## Testes (`tests/kit/test_q_reseta_ataque.gd`, modo Kiting, elo ouro, inimigo passivo a 1,5 m)
Vermelhos hoje (mecânica faltando):
- `test_jogador_expoe_o_tempo_restante_do_ataque_basico` — falta `attack_cooldown_remaining()`.
- `test_q_logo_depois_de_um_ataque_zera_o_tempo_do_ataque_basico` — falta o getter / o reinício.
- `test_q_reinicia_o_ataque_o_proximo_sai_assim_que_o_rolamento_termina` — hoje o 2º acerto vem ~0,97 s depois do 1º.
- `test_tecla_q_reinicia_o_ataque_basico` — mesma coisa pela tecla Q real (`Input.parse_input_event`), ~1,02 s.

Guardas (verdes hoje, têm que continuar verdes):
- `test_sem_q_o_proximo_ataque_espera_o_attack_cooldown_inteiro`
- `test_q_em_recarga_nao_reinicia_o_ataque`
- `test_q_nao_mexe_nas_recargas_do_q_e_r_d_f`

O tempo é medido em frames de física (`Engine.get_physics_frames()`; o `test.ps1` roda com `--fixed-fps 60`).
Atenção: `wait_physics_frames(1)` pode avançar mais de um frame de física, por isso os laços contam frames reais.

## Investigação anterior (escopo descartado)
Antes do esclarecimento, conferi o código: a recarga do próprio Q não volta a 0 sozinha (só `reset_kit`, chamado
pelo reinício de fase D-037 em `reset_to`, zera as recargas — por design), o Q não toca nas recargas de E/R/D/F, e o
`AbilitySlot` lê `cooldown_remaining` direto do Player a cada frame. Nenhuma dessas hipóteses era o relato.
