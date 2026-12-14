# Contrato: bugs relatados pelo usuário (rodada 1)

Escrito pelo testador a partir do relato do usuário jogando o build atual (Kiting, Bronze, modelos Quaternius). O implementador **não edita os testes**; se achar que um teste contradiz `docs/decisoes.md`, avisa o gerente.

Testes: `tests/bugs/test_bugs_usuario_1.gd` (GUT, headless) e o cenário de perf `tests/perf/perf_kiting_r.tscn` (renderiza de verdade; roda pelo `perf.ps1`, não pelo GUT).

Decisões: D-004, D-006, D-023, D-024, D-031, D-037, D-038, D-039, D-053, D-002. Backlog M1: "Auto-ataque com alcance, wind-up, projétil".

Todos os testes usam input real (tecla física, cliques convertidos pela câmera, como `tests/controles/test_attack_move.gd`) e medem tempo em frames de física (`Engine.get_physics_frames()`, 60 por segundo).

## Bug 1: o Kiting não avança de fase

### O que a investigação mostrou
- O caminho de morte funciona: com input real (clique direito ou A + clique), os ataques normais matam o inimigo da fase 1, ele sai de `Enemies` (vai para `Dying`), `KitingRun.on_phase_cleared()` roda e a fase 2 começa com 2 inimigos depois de 1 s (testes `test_bug1_passivo_*`, verdes: guarda de regressão).
- Clicar em qualquer ponto do corpo do modelo (até 1,6 m de altura, ±0,35 m de lado) mira o inimigo (verde: guarda).
- Em Bronze, matar o inimigo da fase 1 kitando é fácil: um bot de stutter-step (ataca, recua com clique direito, repete) limpa a fase 1 em ~2–4 s sem levar acerto, com reação de 0 a 0,6 s (verde: guarda). Parada só atirando, ela leva acerto (correto para o modo Kiting, D-006).
- **Causa raiz encontrada**: `kiting_mode.gd::_spawn_phase` cria os inimigos num anel fixo de raio 8 m em volta do **centro da arena** (ângulos 0, 2π/n, …), mas a heroína continua onde terminou a fase anterior (`_phase_player_position = _player.position`), e um reinício (D-037) a devolve exatamente para lá. Kitando, ela naturalmente termina perto do anel; a fase nova nasce com um inimigo a ~1 m dela (ou entre dois inimigos, um de cada lado) e o golpe sai em 0,25 s, sem tempo de reação. Como o reinício repete o mesmo estado, a fase vira um laço de reinícios. Um bot que joga várias fases ficou preso: fase 2 com 7 reinícios seguidos, fase 3 reiniciando a cada 1,8 s, sempre do mesmo jeito, por 100 s.

### Contrato
- Todo inimigo de uma **fase nova** nasce a pelo menos `player.attack_range` da heroína (no chão). Vale também para o reinício da fase (mesmas posições do início da fase). Exceção: as posições explícitas de `scenario_setup.enemies` na fase inicial continuam exatamente como pedidas (testes antigos dependem disso).
- Parada no começo de uma fase, a heroína não pode levar acerto no primeiro 1 s.
- Sugestão (não testada): sortear/girar o anel em volta da heroína, ou escolher no anel os pontos mais longe dela, mantendo D-024 (n inimigos) e a dentro da arena.

## Bug 2: apertar R trava o jogo e volta com o R acabado

### O que a investigação mostrou
- `cast_r()` não mexe em nada de render: só liga o bônus, toca `ability_r` e loga. Headless, o frame da tecla R leva < 1 ms e o bônus dura exatamente `r_duration` em tempo de física (verde: guarda).
- A única troca de estado de render do kit é a invisibilidade (Q durante o R): `UnitModel.set_transparency()` muda `GeometryInstance3D.transparency` de todas as malhas da heroína. Isso tira as malhas do passe opaco e exige variantes de shader/pipeline transparentes (com skinning) que nunca foram usadas antes: compilação no primeiro uso, o candidato mais provável para o engasgo.
- No cenário de perf (RTX 3060, área invisível), R, Q-invisível, Flash e Curar **não** engasgaram: frame máximo 1,8 ms. Pode ser que o cache de shaders desta máquina já estivesse quente (`user://` compartilhado). **O travamento não foi reproduzido aqui.** Observação: com o thread principal travado, a física do Godot não "pula" 6 s (máx. 8 passos por frame); se o R acabou durante a trava, o jogo seguia rodando e só a imagem parou (apresentação/GPU), o que é coerente com compilação de pipeline em segundo plano ou travamento do driver.

### Contrato
- `Player.get_prewarmed_materials() -> Array`: os materiais da invisibilidade (variantes transparentes dos materiais da heroína) já existem depois do `_ready`, antes de qualquer habilidade; pelo menos um é transparente (`BaseMaterial3D.transparency != TRANSPARENCY_DISABLED`). Recomendado: desenhá-los uma vez no início (ex.: uma cópia minúscula/fora da tela por alguns frames) para compilar o pipeline antes da partida.
- A invisibilidade usa esses materiais (override de superfície ou `material_override`); `GeometryInstance3D.transparency` das malhas do `Player/Model` fica 0.
- R sozinho não muda material nem transparência do modelo.
- O efeito do R tem duração em tempo de jogo (`r_duration`).
- Perf: `.\scripts\perf.ps1 -Name kiting_r -Scene res://tests/perf/perf_kiting_r.tscn -Seconds 8` precisa passar no orçamento (`frame_ms_max` ≤ 33 ms, `docs/performance.md`). O cenário aperta R aos 3 s, Q (invisível) aos 4 s, D aos 6 s e F aos 7 s, dentro da janela medida, e loga `perf/key` com o tempo de cada tecla. Para medir o primeiro uso de verdade, rode com o cache de shaders frio.

## Bug 3: a heroína não dispara projétil (e habilidades sem efeito visível)

### Causa raiz
`player.gd::_attack()` aplica o dano, loga `combat/player_attack_landed`, toca `player_attack` e emite `attack_landed` no mesmo frame do disparo; não existe nó de projétil. D-031 (heroína a distância, estilo Vayne) e o backlog M1 pedem projétil.

### Contrato
- Dados: `res://data/kit_jogavel.tres` (`KitParams`) ganha `attack_projectile_speed` (m/s, > `move_speed` da heroína; recomendado ~20 m/s para não estourar as janelas dos testes travados de kit e som) e `e_projectile_speed` (m/s, ≥ 15).
- Nó `PlayerProjectiles` (Node3D) filho da raiz do modo Kiting (separado do `Projectiles` dos inimigos). Pode usar pool: projétil ativo = filho **visível**; projétil ocioso fica escondido. Cada projétil tem pelo menos uma malha visível.
- Cada ataque básico cria **um** projétil ativo, nascendo na heroína (≤ 1,5 m no chão), que anda até o alvo e o **persegue** (ataque básico não erra, como no LoL).
- Dano (`take_damage`, com Q e W inclusos), `attack_landed`, o log `combat/player_attack_landed` e o som `player_attack` acontecem **na chegada**, não no disparo. Tempo de voo ≈ distância / `attack_projectile_speed`.
- Se o alvo morre antes, o projétil some (fica invisível/sai) sem dano, sem `attack_landed` e sem erro.
- Ataque fortalecido pelo Q: projétil visualmente maior (diagonal da AABB visível em escala global > 1,2 × a do normal).
- E (Lança da Maré): `cast_e` dispara um projétil visível em `PlayerProjectiles` que sai da heroína; o empurrão (`knock_back`) só começa na chegada (≈ distância / `e_projectile_speed`) e mantém `e_knockback_distance` e o atordoamento na parede.
- Efeitos em `<modo>/Effects` (Node3D), com malha visível:
  - `RBuff*`: visível enquanto o R está ativo, acompanha a heroína (≤ 0,6 m no chão), some quando o R acaba.
  - `FlashFx*` (D) e `HealFx*` (F): aparecem em até 0,1 s depois do feitiço e ficam visíveis entre 0,1 e 1,5 s.
- Performance (D-002): projéteis e efeitos com pool e materiais compartilhados criados no `_ready`, nada alocado por frame; o cenário de perf acima cobre os primeiros usos.

## Testes e estado esperado hoje

| Teste | Hoje |
| --- | --- |
| `test_bug1_passivo_clique_direito_mata_e_fase_2_comeca_com_2_inimigos` | verde (guarda) |
| `test_bug1_passivo_a_mais_clique_mata_e_fase_2_comeca` | verde (guarda) |
| `test_bug1_clique_direito_em_qualquer_ponto_do_corpo_do_modelo_ataca` | verde (guarda) |
| `test_bug1_bronze_stutter_step_no_pe_limpa_a_fase_1` | verde (guarda) |
| `test_bug1_bronze_stutter_step_clicando_no_corpo_limpa_a_fase_1` | verde (guarda) |
| `test_bug1_fase_2_nao_nasce_inimigo_colado_na_heroina_jogando_de_verdade` | **vermelho**: inimigo a 1,5 m |
| `test_bug1_inicio_de_fase_perto_do_anel_nao_toma_acerto_imediato` | **vermelho**: inimigo a 1,0 m, acerto no 1º segundo |
| `test_bug2_r_bonus_ativo_logo_apos_a_tecla_e_dura_r_duration_em_tempo_de_jogo` | verde (guarda) |
| `test_bug2_r_nao_muda_materiais_nem_transparencia_do_modelo` | verde (guarda) |
| `test_bug2_invisibilidade_usa_materiais_preaquecidos_no_ready` | **vermelho**: falta `get_prewarmed_materials()` |
| `test_bug3_*` (10 testes) | **vermelhos**: faltam `attack_projectile_speed`, `e_projectile_speed`, `PlayerProjectiles`, `Effects` |

## D-105

O E do Kiting virou escudo: `test_bug3_e_dispara_projetil_e_empurra_na_chegada` saiu (nao ha mais projetil nem empurrao da Lanca).
