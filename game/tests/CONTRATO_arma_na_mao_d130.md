# Contrato: arma na mão em todas as poses e ataque de esticar o cajado (D-130)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-130** (arma na mão, esticar o cajado ao disparar), D-120 (modelo na mão, `hand_r`, `ArmaNaMao`, pool), D-126 (`Boca`, projétil nasce nela), D-128 (teste visual com capturas), D-031/D-072 (tiro no quadro do ataque, sem preparo novo; blend, fases e recuo), D-041/D-042 (heroína Quaternius, clipes da UAL1), D-116 (Disco, Orbe, Lança).

Rodar: `.\scripts\test.ps1 -Filter test_arma_na_mao_d130`.

| Arquivo | O que prova |
| --- | --- |
| `tests/arte/test_arma_na_mao_d130.gd` | dados `grip`; seções 1 a 3 |
| `tests/_support/pose_arma_d130.gd` | medidas (apoio, não é teste) |
| `tests/visual/d130_poses.tscn` (+ `.gd`) | capturas da seção 4 (não é teste GUT) |

## 0. Causa medida (main 68dbe7f, 2026-12-16)

Capturas em `out/shots/d130_<arma>_<pose>_<vista>.png` e medidas da sonda (linhas `D130` da cena de capturas):

1. **O cajado não está na mão.** No `jato_agua`/`padrao` o `offset (0, -0,3, 0)` fica no espaço do osso `hand_r` e era um deslize **ao longo da haste** quando a rotação era `(180, 0, 0)`. Desde que a rotação virou `(100, 0, 0)` (commit ce50673, D-126) a haste corre quase no eixo Z da mão e o offset virou um deslocamento **perpendicular**: a haste passa a **0,28–0,30 m** da mão (distância do osso à superfície), na diagonal por trás do ombro direito, da nuca até atrás das pernas. Centro da arma 0,24 m (parada) a 0,38 m (andando) **atrás** do peito. É o "cajado nas costas".
2. **A mão da arma fica atrás do quadril.** No `idle` (Idle_Loop) a `hand_r` está 0,08–0,10 m atrás do peito e 0,25 m para o lado; no `walk` (Jog_Fwd_Loop) balança até 0,24–0,30 m para trás. Arcos e canhão (que estão na mão, 0,02–0,05 m) ficam com o centro 0,13–0,31 m atrás do peito, o arco inclinado para trás e a boca do canhão para trás e para baixo.
3. **O clipe de ataque estica a outra mão.** `attack` = `Spell_Simple_Shoot`, que estica a **mão esquerda** (`hand_l` 0,62–0,72 m à frente do peito, tronco girado ~50°) e deixa a **direita** (a da arma) 0,30–0,38 m **atrás** do peito em todo o clipe.
4. **No quadro da soltura a pose é a de antes.** `play_attack(S, true)` (D-072) começa o clipe no marcador `hit` com blend de 0,06 s: no quadro do tiro o peso do ataque ainda é ~0 e a pose é a do `idle`/`walk` (medido: `hand_r` −0,08 m na direção do alvo, a mesma da pose parada). A boca do cajado fica 0,11–0,34 m à frente do peito só porque a haste está inclinada, e o tiro sai de perto da cabeça; com arcos e canhão a boca fica **atrás** do peito (−0,13 a −0,28 m).

## 1. Medidas (todas em coordenadas globais, com a pose ATUAL do esqueleto)

Ver `tests/_support/pose_arma_d130.gd`.

- **Pose atual da arma**: `posed(n) = Skeleton3D.global_transform * get_bone_global_pose(hand_r) * (BoneAttachment3D.global_transform⁻¹ * n.global_transform)` (a mesma conta do `HeroFx._muzzle_now`, porque o `BoneAttachment3D` só acompanha o osso quando o esqueleto avisa).
- **Mão** `H` = origem global do osso `hand_r`. **Peito** `C` = origem global do osso `spine_03` (reserva: `spine_02`).
- **Frente** `f` = eixo +Z do nó `Model` da heroína, no chão, unitário (o modelo olha para +Z; `UnitModel.face()` só gira em Y). **Direção do alvo** `a` = (alvo − heroína) no chão, unitário.
- **Empunhadura** `G` = `posed(modelo) * grip` (campo novo `grip` dos dados, abaixo).
- **Superfície** = triângulos das malhas da arma (`Mesh.get_faces()`), posados; distância ponto–triângulo exata.
- **Centro** = centro da caixa (AABB) dos vértices posados da arma. `center_fwd = (centro − C)·f`.
- **Boca** `B` = `posed(modelo) * Boca.position`. `boca_fwd = (B − C)·a`, `hand_aim = (H − C)·a`, `far_weapon_aim` = maior `(v − C)·a` entre os vértices da arma.
- **Eixo longo** = eixo do maior lado da caixa local do `.glb`, levado pela pose.

## 2. Dados: `grip` em `res://data/modelos_itens.tres`

Cada entrada de `weapons` (as 7 da D-116 e `padrao`) ganha **`grip: Vector3`**, o ponto onde a mão segura a arma, no espaço do `.glb` (como o `muzzle` da D-126): dentro da caixa local do modelo com folga de 0,03 m e a pelo menos 0,10 m da `muzzle` (a mão segura, a ponta fica livre). `padrao` = `jato_agua`.

O implementador escolhe como cumprir (sugestão: derivar o `offset` para que `R·S·grip + offset = 0` no espaço do osso, isto é, a empunhadura cai sobre o osso, e ajustar `rotation_deg` por arma); `offset`/`rotation_deg` continuam como ajuste fino. Nada de nó novo na troca de arma (D-120/D-126 continuam).

## 3. Regras

### 3.1 Arma na mão em todas as poses (`test_d130_arma_na_mao_em_todas_as_poses_<id>`)

Kiting com inimigo passivo a 4 m (apoio da D-126), arma equipada, amostras:

- **parada**: 60 quadros depois de `stop()`, 4 amostras a cada 18 quadros;
- **andando**: `command_move(-14, 0, 0)`, 20 quadros de entrada, 15 amostras a cada 4 quadros (cobre um ciclo do `walk`, 0,97 s);
- **correndo**: `cast_w()` e o mesmo trajeto (clipe `run`, D-072).

Em **toda** amostra:

1. `|G − H| ≤ 0,12 m` (empunhadura no osso da mão) **e** distância de `H` à superfície da arma `≤ 0,12 m` (a mão encosta na arma).
2. Não fica atrás do corpo: `center_fwd ≥ −0,10 m` parada; `≥ −0,15 m` andando/correndo.
3. Orientação:
   - Haste (`jato_agua`/`padrao`, `lanca_geada`): `u = normalize(B − G)` com `max(u.y, u·f) ≥ 0,6` (para cima ou para a frente) e `u·f ≥ −0,35` (no máximo ~20° para trás).
   - Arcos (`arco_longo`, `besta_rapida`): eixo longo com `|y| ≥ 0,6` (de pé) e `(B − H)·f ≥ −0,05` (o lado da flecha não aponta para trás).
   - Canhão, Disco, Orbe: só 1 e 2.

### 3.2 Soltura do ataque (`test_d130_soltura_*_<id>`)

Parada 60 quadros, `command_attack(alvo)`; o **quadro da soltura** é o 1º `physics_frame` em que o tiro está visível (`first_shot` da D-126: o tiro nasceu na `Boca` com a pose desse quadro). Nesse quadro:

| | Esticar (`jato_agua`, `disco_bumerangue`, `orbe_ricochete`, `lanca_geada`) | Apontar (`arco_longo`, `besta_rapida`, `canhao_mare`) |
| --- | --- | --- |
| `hand_aim` (mão à frente do peito, rumo ao alvo) | **≥ 0,30 m** | ≥ 0,10 m |
| `boca_fwd` | **≥ 0,45 m** | ≥ 0,25 m |

Em todas: a boca é o ponto mais à frente da arma rumo ao alvo (`boca_fwd ≥ far_weapon_aim − 0,05`) e passa da mão (`boca_fwd ≥ hand_aim + 0,05`); altura da boca acima dos pés em `[0,7; 2,0] m`; o tiro nasce a `≤ 0,15 m` da boca (D-126).

Só no grupo **esticar**, depois da soltura (com `stop()`, sem novo ataque): a mão fica `≥ 0,30 m` à frente por **6 quadros** seguidos (o gesto se lê) e **recolhe** (`hand_aim ≤ 0,25 m`) em até **48 quadros** (0,8 s) da soltura: a "pequena recuperação" da D-130.

`test_d130_soltura_vira_para_o_alvo_atras_dela`: ela anda para +Z, para, e o alvo fica 4,5 m atrás; o 1º tiro sai em **≤ 3 quadros** do comando, a mão estica `≥ 0,30 m` rumo ao alvo e a boca é o ponto mais à frente.

**Por que a pose do quadro da soltura**: o tiro sai no quadro do ataque (D-031) e a D-072 manteve a preparação da heroína em ≤ 1 quadro. A D-072 continua valendo (`blend_seconds(idle|walk, attack)` em `(0; 0,08]`, `attack_strike_seconds() ≤ 1 quadro`, recuo ≥ 0,15 s): como o blend de entrada esconde o clipe no 1º quadro, o braço esticado precisa vir de algo que já vale nesse quadro — por exemplo uma sobreposição procedural no braço direito (`SkeletonModifier3D`/override de pose dos ossos `upperarm_r`/`lowerarm_r`/`hand_r`, aplicada depois do `AnimationPlayer`), ou o clipe de ataque entrar sem esconder o braço. A escolha é do implementador; os testes só medem a pose.

### 3.3 Tempo e latência (não mudam)

Continuam valendo sem mudança, e precisam seguir verdes: `tests/arsenal/test_boca_arma_d126.gd` (`test_tempo_de_ataque_igual_*`: 1º tiro ≤ 3 quadros após o comando, intervalo = `get_attack_interval()` ± 1 quadro; `test_voo_*`), `tests/guardrails/test_animacoes_jogabilidade.gd`, `tests/guardrails/test_projeteis_tempo.gd`, `tests/arte/test_animacoes_ataque.gd` (soltura no quadro do tiro e recuo), `tests/arte/test_animacoes_blend.gd`. Nada de preparação nova antes do tiro.

### 3.4 Clipe proposto

Biblioteca `art/vendor/quaternius/animation_library/UAL1_Standard.glb` (43 clipes), medida com a mão direita em relação ao peito (frente = +Z do modelo):

| Clipe | `hand_r` à frente do peito | Comentário |
| --- | --- | --- |
| `Spell_Simple_Shoot` (o `attack` de hoje) | −0,36 a −0,38 m | estica a **esquerda** (+0,72 m) |
| **`Punch_Cross`** (1,00 s) | sobe de +0,18 a **+0,68 m** em 0,30–0,50 s, volta a +0,18 m em 1,0 s | **proposta**: estocada da mão direita na altura do peito; `events.attack.hit` no quadro de maior extensão (≈ quadro 9–12 a 30 fps) |
| `Pistol_Shoot` (0,63 s) | +0,41 a +0,45 m | as duas mãos à frente (pistola de duas mãos), sem recuperação visível |
| `Punch_Jab` | ≤ +0,18 m | estica a esquerda |
| `Sword_Attack` | golpe em arco | lento (1,53 s) e lateral |

Proposta: `CLIPS["attack"] = "Punch_Cross"` em `art/blender/assets/heroina.py` com o marcador `hit` no pico, mais a sobreposição procedural da seção 3.2 para o quadro da soltura (ou um `Spell_Simple_Shoot` espelhado para o lado direito, se o gerente preferir o gesto de magia). Para parado/andando/correndo, sem clipe da biblioteca que segure uma haste na mão direita, a empunhadura vem dos dados (`grip`, `rotation_deg`) e, se preciso, de uma sobreposição que traga a mão direita para o lado/à frente do quadril e amorteça o balanço para trás do `walk`/`run`.

## 4. Capturas (D-128)

Obrigatório para dar como pronto: rodar a cena de capturas **escondido** e abrir os PNGs (anexar ao aviso de entrega):

```powershell
. .\scripts\_env.ps1
Invoke-Hidden (Get-GodotBin) @('--audio-driver','Dummy','--path',$GameDir,'--resolution','1280x720','res://tests/visual/d130_poses.tscn') 600
```

Gera `out/shots/d130_<arma>_<pose>_<vista>.png` para `arma` ∈ {`jato_agua`, `arco_longo`, `besta_rapida`, `canhao_mare`} (+ as 3 da D-116 quando entrarem), `pose` ∈ {`parada`, `andando`, `soltura`} e `vista` ∈ {`frente`, `lado`, `costas`} (36 imagens; câmera a 2,6 m, altura do peito, com o modo congelado na pose medida), e imprime as medidas da seção 1 de cada pose (`D130 <arma> <pose> ...`). Conferir: a arma na mão em todas, nada cruzando as costas, no `soltura` o braço direito esticado com a ponta à frente, apontando para o alvo. Não usar `shot.ps1` (o Movie Maker grava todo quadro e passa do tempo limite).

## 5. Testes travados que mudaram

Nenhum. Conferido: nenhum teste travado fixa `rotation_deg`/`offset` das armas (a inclinação do cajado de 100° do commit ce50673 é só dado); `test_arma_na_mao_d120` (centro ≤ 1,2 m da mão, caixa 4 × 2,8 × 4 m) e `test_boca_arma_d126` (boca ≤ 2,4 m da mão, tiro ≤ 0,15 m da boca, tempo igual) são mais frouxos que a D-130 e continuam valendo; `test_animacoes_*` (blend de entrada no ataque `(0; 0,08]`, soltura ≤ 1 quadro, recuo ≥ 0,15 s) também, e por isso a seção 3.2 pede a pose no quadro da soltura sem mexer no blend.

## 6. Dúvidas para o gerente

1. **Arcos e canhão** também ganham o gesto de esticar? A D-130 fala do cajado "e das armas de arremesso/mão"; o contrato pede só **apontar** para arcos e canhão (mão ≥ 0,10 m e boca ≥ 0,25 m à frente, boca o ponto mais à frente). Se o gerente quiser o gesto completo nelas, basta mover os ids para `STRETCH_IDS`.
2. **Andando/correndo**: a margem de 0,15 m atrás do peito obriga a amortecer o balanço do braço direito do `Jog_Fwd_Loop`/`Sprint_Loop` (que vai a 0,24–0,30 m para trás). Se o gerente aceitar um balanço maior, sobe `BEHIND_MAX_MOVING`.
3. **Clipe**: `Punch_Cross` (estocada) ou `Spell_Simple_Shoot` espelhado (gesto de magia)? Os testes aceitam os dois.
