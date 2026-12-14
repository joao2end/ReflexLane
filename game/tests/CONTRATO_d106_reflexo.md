# Contrato: Reflexo com estrada - E para frente, argolas, R gancho, Espaco pula (D-106)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-106**, **D-108** (pulo do Espaco mais alto e rapido, gravidade propria `space_jump_gravity`) (tudo abaixo vale **so no Reflexo com a estrada ligada**, `terrain` = `"auto"` ou `"manual"`), D-092/D-099 (Investida: distancia, ease-out, atravessa solidos, trilhos), D-085/D-097/D-100 (salto: imunidade no ar, gravidade fixa `jump_gravity`), D-088 (5) (sem empilhar ameacas), D-090 (trilhos), D-091 (camera em perspectiva), D-104 (estilo B: ciano `Palette.AGUA_BASE`), D-067 (carta de Recarga), D-102 (pausa), D-105 (atordoamento `apply_stun`), D-033/D-086 (Espaco centraliza a camera no Kiting e no Reflexo sem estrada), D-021 (log), D-002 (pool).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kit/test_d106_e_para_frente.gd` | E sempre para frente: cursor ate 45 graus segue, alem disso fica em 45, de lado = 45, atras = reto, atras na diagonal = 45 para o lado dele, cursor em cima dela depois de andar para tras = reto; log `dir` = direcao real; tecla E com o cursor atras dela na tela (camera em perspectiva) avanca; guarda da projecao do cursor (inclusive com a camera seguindo com atraso); **regressao** da barreira que chega pela estrada durante o dash (estrada 4,5 e 7 m/s); guardas: estrada desligada segue o cursor (ate para tras), Kiting sem dash |
| `tests/reflexo/test_d106_argolas.gd` | dados das argolas; `add_ring`/`get_rings`; argola anda com a estrada, mesma faixa e altura; some depois do fim e volta ao pool; visivel e emissiva ciano; sem estrada nao ha; no `"manual"` nao nascem sozinhas; no `"auto"`: frequencia minima, nascem no horizonte, altura na faixa, dentro da estrada, nunca em cima de elemento, pool; perigos automaticos nunca caem embaixo de uma argola |
| `tests/kit/test_d106_r_gancho.gd` | dados; flag; puxada (so aproxima, sem teleporte, chega em `r_hook_pull_seconds`), pendurada embaixo da argola, tempo pendurada, queda com gravidade fixa sem degrau; R de novo solta; acompanha a argola que anda; imunidade (buraco embaixo nao conta, pousar no buraco conta; barreira nao empurra; circulo rasteiro vira desvio no ar); escolha (mais proxima a frente; so atras = a de tras); sem argola no alcance nada acontece e nao gasta; tecla R, log, som, recarga, em recarga nao prende; carta de Recarga; linha do gancho em pool; slot R "Gancho"; pausa congela; guardas: estrada desligada e Kiting = Hora da Cheia |
| `tests/kit/test_d106_espaco_pula.gd` | dados; flag; pulo no lugar (pico, tempo no ar da gravidade fixa, arco liso, no lugar); tecla Espaco, log, som; recarga curta; ignorado no ar, pendurada, atordoada; buraco e barreira passam embaixo; circulo rasteiro vira desvio no ar; com estrada nao ha CameraCenter e Espaco nao mexe na camera; guardas: estrada desligada (Espaco centraliza, nao pula) e Kiting (nao pula) |
| `tests/kit/test_e_dash_reflexo.gd` (alterado) | ver "Testes travados alterados" |
| `tests/hud/test_dica_controles_reflexo.gd` (alterado) | ver "Testes travados alterados" |

Rodar: `.\scripts\test.ps1 -Filter test_d106` (e `-Filter test_e_dash_reflexo`, `-Filter test_dica_controles_reflexo`). Os testes andam quadro a quadro de fisica (`tick_frames`), com a estrada `"manual"` (so nascem os elementos de `add_terrain`/`add_ring`), parada (`road_speed: 0`) salvo onde dito. Apoio: `tests/_support/terreno_reflexo.gd` (eixos: `s` ao longo do sentido da estrada `get_road_direction()`, frente/horizonte = `-s`; `c` atravessado).

## Causa do relato "o dash volta para uma posicao anterior" (medido)

- **Projecao do cursor no chao esta certa** com a camera em perspectiva: medido em headless, o ponto sob o mouse bate com o ponto do chao a 1e-6 m (camera parada) e ~4 cm quando a camera ainda esta seguindo de lado (um quadro de atraso). Nao e a causa. `test_tecla_e_segue_o_cursor_projetado_com_a_camera_em_perspectiva` fica de guarda (passa hoje).
- **Causa 1 (design, D-106 resolve):** com a camera atras e acima dela (D-091), o terco de baixo da tela e o chao **atras** dela (ela fica a ~66% da altura da tela). Apontar ali (ou em cima do proprio corpo/pes) e apertar E fazia o dash ir para tras, na direcao da camera. Cursor em cima dela usa `_facing`, que fica para tras depois de andar para tras.
- **Causa 2 (bug):** `ReflexoTerrain.dash_destination` resolve o fim do dash com as barreiras **onde estao no comando**, mas elas andam com a estrada durante os 0,18 s do dash (e ela ignora colisao no dash). Uma barreira que estava logo alem do fim chega em cima do ponto final; no primeiro quadro depois do dash `_road_push` a joga para tras da barreira e a arrasta com a estrada (medido: estrada 4,5 m/s, fim em s = -4,25, no quadro seguinte -3,84 e voltando 0,075 m por quadro; a 7 m/s volta 0,64 m de uma vez). Regra exigida: o fim do dash e resolvido contra os solidos **onde eles estarao no fim do dash** (D-092 "termina logo depois do solido", do lado do horizonte), e ao longo do dash e depois dele `s` nunca aumenta (nunca volta para tras).

## Dados

`res://data/kit_jogavel.tres` (`KitParams`):

| Campo | Faixa testada | Proposta |
| --- | --- | --- |
| `r_hook_range` (m, distancia no chao ate a argola) | 5..12 | 8 |
| `r_hook_pull_seconds` | 0,1..0,45 | 0,25 |
| `r_hook_hang_seconds` | 1,2..1,8 | 1,5 |
| `r_hook_cooldown` | 4..8 | 6 |
| `space_jump_apex` (m) | 2,0..2,4 (D-108) | 2,2 |
| `space_jump_gravity` (m/s2, so o pulo do Espaco e a queda do gancho; D-108) | 25..35 e > 3 x `jump_gravity` | 30 |
| `space_jump_cooldown` | 0,5..1,2 | 0,8 |
| `r_cooldown`, `e_dash_*` | continuam (Hora da Cheia, Investida) | |

`res://data/terreno_reflexo.tres` (`TerrenoReflexoTable`, globais):

| Campo | Faixa testada | Proposta |
| --- | --- | --- |
| `ring_height_min` (m, centro da argola) | 2,5..3,5 | 2,8 |
| `ring_height_max` | `ring_height_min`..5 | 3,4 |
| `ring_interval_max` (s, maior intervalo entre duas argolas no `"auto"`) | 3..12 | 6 |
| `ring_radius` (m, visual) | 0,3..1,2 | 0,6 |

A gravidade do pulo do Espaco **e da queda depois do gancho** e `space_jump_gravity` (D-108): `vy0 = sqrt(2 x space_jump_gravity x space_jump_apex)`, tempo no ar `2 vy0 / g` ~0,77 s (testes: < 0,9 s). A **rampa** continua com `jump_gravity` de `terreno_reflexo.tres` (4,4, D-097/D-100), travada por guarda.

## (1) E para frente (`Player.cast_e_dash`, tecla E)

Com a estrada ligada, a direcao do dash e a frente `f = -get_road_direction()` girada para o lado do cursor por `clamp(angulo(f, cursor - ela), -45, +45)` graus (angulo assinado no chao, positivo para `+c`). Cursor dentro de 45 graus: segue o cursor (+-0,5 grau). Alem de 45 (inclusive de lado e atras na diagonal, ex. 135 graus): 45 para o lado do cursor. Cursor exatamente atras (180) ou em cima dela: reto para frente (nao usa `_facing`). Sempre `s` diminui. Distancia cheia `e_dash_distance` (+-0,05) sem obstaculo; ease-out, recarga, buraco, barreira, trilhos e no ar como na D-092/D-099. O log `combat/ability {slot: "e", kind: "dash", dir}` traz a direcao **real** (inclinada). Trilho: corta so o atravessado (`s` do fim = `-d cos(angulo)`).

Estrada que anda: o fim e resolvido contra as barreiras onde estarao no fim do dash; termina com `rect_dist >= corpo - 0,02` e `s` menor que a frente da barreira no fim (lado do horizonte); `s` nunca aumenta mais que 1 mm entre quadros durante o dash e os 15 quadros seguintes; nao e acerto.

Estrada desligada (`terrain: "off"`): igual a D-092 (segue o cursor em qualquer direcao). Kiting: sem dash.

## (2) Argolas (modo Reflexo, `reflexo_terrain.gd`)

API do modo:
- `add_ring(center: Vector3) -> int`: argola viva agora com o centro em `center` (o `y` e a altura do centro), andando com a estrada; `-1` com a estrada desligada. (As de teste podem ficar em cima de elementos.)
- `get_rings() -> Array` de `Dictionary` `{"id": int, "position": Vector3}` (centro da argola agora) das argolas vivas.

Regras:
- Andam com a estrada como os elementos: por quadro `s += velocidade x dt` (+-0,02 em 30 quadros), `c` e altura iguais. Somem quando o centro passa de `despawn_distance` (saem de `get_rings()`).
- Pool: no `Argolas` (Node3D) dentro de `TerrenoDinamico`; o numero de nos dentro dele nao muda na partida (nem com `add_ring`, nem quando uma some, nem no `"auto"`).
- Visual: cada argola viva tem um `MeshInstance3D` visivel dentro de `Argolas` com o centro do AABB global a <= 0,4 m do centro da argola e um `StandardMaterial3D` com `emission_enabled` e `emission` a `rgb_dist < 0,25` de `Palette.AGUA_BASE` (ciano do estilo B).
- `"manual"`: nenhuma argola nasce sozinha. `"off"`: nenhuma.
- `"auto"`: a primeira nasce ate `first_spawn_seconds + ring_interval_max`, e o intervalo entre nascimentos e <= `ring_interval_max` (+2 quadros); nascem perto da linha de surgimento (centro com `s <= -spawn_distance + 3`), altura em `[ring_height_min, ring_height_max]`, centro dentro da estrada (`|c| <= W/2 - corpo`); em nenhum quadro o ponto do chao embaixo de uma argola fica a menos de `Player.BODY_RADIUS` de qualquer elemento vivo (`get_terrain_patches`, todos os tipos).
- Perigos automaticos (`spawn: "auto"`) nunca caem embaixo de uma argola: no disparo, o `target` do perigo fica a >= `corpo + 0,5` m de onde o chao embaixo de cada argola viva estara no fim do aviso (`warn_seconds - elapsed`). Sugestao: a faixa de uma argola que chega conta como ocupada em `busy_lanes` (D-088 (5)).

## (3) R gancho (`Player`)

- `r_hook_enabled: bool` (padrao `false`); o Reflexo liga **so com a estrada**. Estrada desligada e Kiting: `false`, R = Hora da Cheia (D-038) como hoje.
- `cast_r()` (e a tecla R, acao `ability_r`) com `r_hook_enabled`: escolhe entre as argolas vivas com distancia **no chao** <= `r_hook_range` a mais proxima **a frente** (`s` da argola < `s` dela); sem nenhuma a frente, a mais proxima no alcance. Sem argola no alcance: nada (nao sai do chao, nao anda, `cooldown_remaining("r") == 0`, sem log, sem som, sem Hora da Cheia). Em recarga: nada.
- `is_hooked() -> bool` (da lancada ate soltar: puxada + pendurada), `is_hanging() -> bool` (presa embaixo da argola), `get_hook_ring() -> int` (id ou -1). `is_airborne()` e verdadeiro desde o primeiro quadro da puxada ate pousar.
- Puxada: em ate `frames_of(r_hook_pull_seconds) + 2` quadros fica pendurada; a distancia no chao ate a argola nunca aumenta; nenhum passo de quadro maior que 60% da distancia inicial (sem teleporte).
- Pendurada: o ponto do chao dela fica a < 0,05 m do da argola **a cada quadro** (a argola anda com a estrada e ela vai junto), altura entre `argola.y - 2,3` e `argola.y - 0,8` e >= 0,2. Dura `frames_of(r_hook_hang_seconds)` +-2 quadros, ou ate R de novo (solta no quadro da tecla, sem novo gancho, recarga segue correndo).
- Soltou: `is_hooked() == false`, cai so com a gravidade `space_jump_gravity` (D-108) partindo de velocidade vertical 0 (pousa em `frames_of(sqrt(2 y / g))` +-3 quadros; a queda da altura pendurada leva < 0,6 s), sempre descendo, sem degrau (`|dy| < 1,5 x sqrt(2 g y) x dt + 0,01`). As regras do pouso valem (pousar no buraco = acerto).
- Imunidade enquanto no ar (como o salto, D-085): buraco embaixo nao conta, barreira nao empurra, perigo rasteiro (`ReflexoSkill.GROUNDED`) resolve como desvio com `airborne: true`.
- Recarga: `cooldown_duration("r") = r_hook_cooldown x cooldown_mult` com `r_hook_enabled`; o gancho que prende poe `cooldown_remaining("r")` nesse valor.
- Log (D-021): `combat/ability` `{slot: "r", kind: "hook", ring: id}` (um por gancho); `combat/hook_release` `{ring: id}` (um por soltura, por tempo ou tecla).
- Som: um `Sfx.play` por gancho, evento `ability_r` ou `r_hook` (se `r_hook`, precisa existir em `data/sons.tres` e passar nos testes de som). Contado pelo log `sfx/<evento>`.
- Linha do gancho: `HeroFx.is_hook_line_visible() -> bool`, verdadeiro durante a puxada/pendurada e falso sem gancho e depois de soltar; de um pool (o numero de nos do modo nao muda ao lancar).
- Barra (D-044): no Reflexo com estrada o slot R mostra o nome **"Gancho"** (um `Label` do slot com esse texto) e o canto `AbilitySlot.duration_text(r_hook_cooldown)`; depois de usar: nao pronto, razao 0,9..1.
- Pausa (D-102): pausado, a pendurada nao corre (continua pendurada, parada) e termina depois de retomar.

## (4) Espaco pula (`Player`)

- `space_jump_enabled: bool` (padrao `false`); o Reflexo liga **so com a estrada**.
- `cast_space_jump()` e a tecla Espaco (o evento fisico `KEY_SPACE`; hoje a acao `center_camera`, ou uma acao nova so do pulo, tanto faz para os testes) com `space_jump_enabled`: so no chao, fora do gancho, nao atordoada (`apply_stun`, D-105) e sem recarga, pula no lugar: `Player.jump(vy0 = sqrt(2 g space_jump_apex), g = space_jump_gravity, ...)` ou equivalente (D-108). Pico `space_jump_apex` (+-0,06; ~2,2 m), tempo no ar `frames_of(2 vy0 / g)` +-2 quadros (< 0,9 s), ja sobe no primeiro quadro, arco sem degrau, sem comando nao anda. No ar (pulo, rampa ou queda) e pendurada: ignorado.
- Recarga: `cooldown_remaining("jump")` = `space_jump_cooldown` logo depois do pulo (+-2 quadros) e chega a 0.
- Imunidade igual ao salto da rampa (buraco e barreira passam embaixo sem queda/empurrao; rasteiro vira desvio no ar).
- Log `combat/ability` com `slot: "jump"`; um som por pulo (`space_jump` ou `jump`, precisa existir em `data/sons.tres`).
- Camera: com a estrada nao existe `CameraCenter` (no `CameraCenter`) e segurar Espaco nao mexe na camera. Estrada desligada: o `CameraCenter` continua e segurar Espaco centraliza (`is_centered()`), sem pulo. Kiting: Espaco nao pula (a camera do Kiting segue a D-086).
- Dica do HUD com a estrada (`AbilityHud.get_controls_hint()`): cita `Espaço: pular` e `R: gancho`, continua citando `E: investida` e `Clique direito`, e nao cita `attack-move` nem centralizar.

## Testes travados alterados (contradiziam a D-106)

- `tests/kit/test_e_dash_reflexo.gd`:
  - `test_tecla_e_no_reflexo_faz_o_dash_para_o_cursor`: o cursor estava de lado (`at(m, 0, 1)`); com a D-106 isso vira 45 graus. Agora o cursor fica a 30 graus a frente (dentro do que o cursor controla) e o fim esperado e nessa direcao.
  - `test_recarga_bloqueia_novo_dash`: mirava para tras (`+s`), o que a D-106 proibe; agora mira para frente (`-s`).
  - `test_dash_nao_sai_da_estrada`: o dash para o lado parava no trilho com `s` igual; agora sai a 45 graus: para no trilho com `s = -d cos 45`.
- `tests/hud/test_dica_controles_reflexo.gd`: `test_estrada_sem_espaco_nem_attack_move` virou `test_estrada_sem_centralizar_nem_attack_move` (com a estrada Espaco pula: a dica cita "Espaço: pular" e "R: gancho", e nao cita centralizar nem attack-move).

## Estado dos testes (vermelho antes da implementacao)

- `test_d106_e_para_frente.gd`: 8 vermelhos pelo motivo certo (o dash segue o cursor para os lados/para tras: "saiu 90/135/180 graus"; regressao da barreira: "voltou 0,41 m no quadro 11"); verdes hoje (guardas): cursor a frente, cursor ate 45, log `dir`, projecao do cursor, estrada desligada, Kiting.
- `test_d106_argolas.gd`, `test_d106_r_gancho.gd`, `test_d106_espaco_pula.gd`: vermelhos por falta dos dados (`ring_*`, `r_hook_*`, `space_jump_*`) e da API (`add_ring`, `is_hooked`, `cast_space_jump`...); `test_kiting_espaco_nao_pula` passa (guarda).
- `test_espaco_atordoada_e_ignorado` depende de `Player.apply_stun` (D-105, outra tarefa): sem ele falha por contrato.
- Alterados: `test_dash_nao_sai_da_estrada` vermelho (o dash ainda vai reto para o lado: `s` = 0, queria -3,0); `test_tecla_e_no_reflexo_faz_o_dash_para_o_cursor` (30 graus) e `test_recarga_bloqueia_novo_dash` (para frente) ja passam (continuam validos); `test_estrada_sem_centralizar_nem_attack_move` vermelho (dica sem "Espaço: pular"/"R: gancho").
- Outros vermelhos na rodada (kit, reflexo, hud, guardrails, controles, ui, pausa, bugs: 601 verdes, 70 vermelhos) sao todos da D-105 em andamento (`e_shield_*`, `is_e_shield_up`: `test_escudo_e`, `test_kit_jogavel`, `test_aprimoramentos`, e os pedacos de escudo de `test_e_dash_reflexo`), ja vermelhos no `main`.

## Duvidas para o gerente/usuario

- Pendurada ela anda junto com a argola (que vem com a estrada) - leitura literal de "argolas vem junto com a estrada"; com isso o pouso cai ~(puxada + 1,5 s) x velocidade mais perto da camera. Se a ideia era a argola parar quando ela prende, muda o teste `test_pendurada_acompanha_a_argola_que_vem_com_a_estrada`.
- Cursor atras na diagonal (ex. 135 graus) vira 45 graus para o lado dele (nao reto). Cursor bem atras = reto.
- Alcance do gancho medido no chao (sem contar a altura). Com so argolas atras no alcance, prende na de tras.
- A recarga do pulo nao usa a carta de Recarga (nao testado). Espaco remapeavel: nao testado (o pulo e testado pela tecla fisica Espaco).
- Nome do Espaco no HUD (slot proprio?) nao testado; so a dica.
