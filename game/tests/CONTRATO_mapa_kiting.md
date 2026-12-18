# Contrato: mapa futurista e exploravel do Kiting

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-070** (Kiting com o terreno modular futurista; paredes onde o E precisa; chao legivel; decoracao fora da area de jogo; montado uma vez), **D-074** (mapa maior e exploravel: caminhos, clareiras, obstaculos, plataformas elevadas com rampas; camera segue a heroina; inimigos navegam contornando obstaculos; paredes servem ao E; montado uma vez a partir de dados), D-061/D-062 (terreno modular, biblioteca + layout + TerrainBuilder com MultiMesh), D-002 (performance), D-003 (camera isometrica), D-019 (paleta), D-031 (E atordoa na parede), D-023/D-037 (reinicio de fase). Fora do escopo: nevoa de guerra (D-075, tarefa separada).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/kiting/test_mapa_kiting.gd` | Layout e biblioteca (rampa, altura por celula), tamanho do mapa, clareira central, piso cobrindo todo ponto andavel na altura certa, nada por cima do chao, bloqueios visiveis, plataforma + rampa + penhasco, heroina e inimigo contornando obstaculos, colisao de parede nos obstaculos e na borda (coincidindo com o visual), E atordoando na borda e em obstaculo, camera seguindo e presa ao mapa, visibilidade das unidades, legibilidade do chao, geometria = layout, determinismo, orcamento, sem remontagem por frame, cenario de perf. |
| `tests/kiting/test_camera_kiting.gd` | Camera no estilo LoL (D-086): sem enquadramento fixo da clareira, regressao do bug (entrar na clareira), Y trava/solta, edge pan com velocidade em dados, arrastar com o botao do meio, espaco segurado, foco preso ao mapa, acoes no Input Map e remapeaveis. |
| `tests/perf/perf_kiting_mapa.tscn` (+ `.gd`) | Cenario de perf (nao e teste GUT): fase 5, heroina invulneravel atravessando o mapa de canto a canto. |

Rodar: `.\scripts\test.ps1 -Filter test_mapa_kiting` (e `-Filter kiting` para todos os do Kiting, que continuam verdes).

## Dados

### Layout: `res://data/terreno/layouts/kiting_futurista.json`

```json
{"id": "kiting_futurista", "style": "futurista",
 "cells": [{"m": "<id do modulo>", "x": -16, "z": -16, "rot": 0, "y": 0.0}, ...]}
```
- Mesmo formato do contrato `CONTRATO_arenas_reflexo.md`, mais o campo **opcional `"y"`** (m, >= 0, padrao 0): o topo do piso da celula fica em `y` (plataformas elevadas).
- Pelo menos uma celula **andavel com `y >= 0,5`** (plataforma) e pelo menos uma celula de **rampa** (modulo com a tag `rampa`).
- `rot` em {0, 90, 180, 270}; todo `m` existe na biblioteca.
- `>= 4` celulas de decoracao (`decoracao` ou `luz`, sem `piso`/`rampa`) **inteiras fora** de `get_map_bounds()`.
- Toda celula **nao walkable** cujo centro cai dentro de `get_map_bounds()` e um obstaculo de verdade: tem colisao na **camada de fisica 2** (`Player.WALL_LAYER`) no centro da celula, a `y + 0,5`. Nada puramente decorativo bloqueia o caminho.
- O modo referencia o layout pelo id `kiting_futurista` (o texto aparece em `kiting_mode.gd`).

### Biblioteca: `res://data/terreno/modulos.tres`

- Ganha pelo menos um modulo com a tag **`rampa`**, `walkable = true` (cena-wrapper em `res://assets/terreno/`, kit Kenney CC0, como os outros). Os testes do Reflexo continuam valendo (orcamento por modulo etc.).

### TerrainBuilder (`res://src/core/terrain_builder.gd`)

- `build()` respeita o campo `"y"` da celula: um piso com `y = 1,5` tem o topo em 1,5 (+-0,2). Sem `"y"`, nada muda (Reflexo).

## Modo: `res://src/modes/kiting/kiting_mode.gd`

- O terreno e montado **uma vez** no `_ready` pelo `TerrainBuilder` a partir do layout, num filho **`Arena3D`** (Node3D) do modo. Os triangulos visiveis de `Arena3D` (MeshInstance3D + instancias de MultiMesh) sao **exatamente** os de `TerrainBuilder.build(layout)` (tudo que se ve vem dos dados). Colisoes (StaticBody3D/CollisionShape3D) podem ficar dentro de `Arena3D`.
- O plano provisorio `Ground` do `Arena.build`, se ficar, nao pode ficar em y = 0 visivel (mesma regra do Reflexo).
- Novos metodos:
  - `get_map_bounds() -> Rect2` — retangulo XZ (`position` = (x min, z min), `size` = (largura, profundidade)) do espaco jogavel. Cada lado **>= 56 m e <= 128 m** (sugestao: 64 x 64 centrado na origem). Contem o quadrado antigo `|x|, |z| <= 15`.
  - `is_walkable(x: float, z: float) -> bool` — o centro da heroina pode estar ali (dentro dos limites, sobre piso/rampa/plataforma, fora de obstaculos, paredes e faces de penhasco). Pode descontar o raio do corpo.
  - `get_ground_height(x: float, z: float) -> float` — altura do topo do chao andavel no ponto (0 no chao, `y` na plataforma, interpolada na rampa). Fora de ponto andavel o valor e livre.
- Mantidos: `get_player()`, `get_enemies()`, `scenario_setup` (posicoes `[x, y, z]` dos cenarios usam y = 0; a unidade assenta no chao).

### Clareira central (compatibilidade)

O quadrado `|x|, |z| <= 15` continua **plano (y = 0), andavel e sem obstaculos**: os testes e cenarios antigos do Kiting (inimigos em +-10, anel de nascimento ate 12,5 m) continuam valendo. Obstaculos, plataformas e caminhos ficam fora dela.

## Regras verificadas (amostragem de 1 em 1 m, no meio de cada metro)

- **Piso**: todo ponto andavel tem piso visivel na altura `get_ground_height` (+-0,1).
- **Nada por cima**: sobre ponto andavel nada passa de `chao + 0,2` (sem teto, arco ou marquise).
- **Sem bloqueio invisivel**: todo ponto nao andavel dentro do mapa tem geometria visivel com y >= 0,45 a ate 0,75 m (obstaculo ou penhasco). Precisa haver pelo menos um.
- **Plataforma**: >= 9 pontos andaveis com altura >= 0,5.
- **Rampa x penhasco**: escolhe-se um ponto de chao (y = 0) a ate 3 m de um ponto da plataforma com penhasco no meio (degrau > 0,3 m ou trecho nao andavel). A heroina, com `command_move` ate o ponto da plataforma, chega (<= 0,5 m) em `(largura + profundidade)/velocidade + 3 s`, termina na altura da plataforma (+-0,15) e, a cada frame de fisica: esta em ponto andavel, na altura do chao (+-0,15), sem variar mais de **0,12 m de altura por frame** (sobe pela rampa; nunca pelo penhasco). Ou seja: o movimento da heroina usa caminho (pathfinding) e segue a altura do terreno.
- **Obstaculos**: existe uma travessia reta entre dois pontos andaveis em y = 0 (a 2,5–5,5 m de um ponto de obstaculo, nas direcoes X, Z e diagonais) com **>= 3 m bloqueados**. A heroina faz essa travessia (chega, sempre em ponto andavel) em `(3*|AB| + 12)/velocidade + 3 s`.
- **Inimigos navegam**: nas 2 travessias mais bloqueadas, um inimigo corpo a corpo ativo nasce em A e a heroina fica parada em B; ele chega (acerto na heroina, ou a ate `KitingEnemy.ATTACK_RANGE + 0,3`) em `(3*|AB| + 12)/move_speed + 3 s`, sem entrar em ponto nao andavel.
- **Paredes x chao**: nenhum ponto andavel esta dentro de colisao da camada 2 (a `chao + 0,5`).
- **Borda**: nos 4 lados, de um ponto andavel plano a ate 3 m da borda, o raio para fora a 0,5 m de altura bate em colisao da camada 2 em ate 4 m, e a parede **visivel** esta na mesma distancia (+-0,6 m).
- **E na parede** (D-031): inimigo passivo encostado na borda (+X e −Z) e a heroina 2,5 m para dentro: `cast_e` atordoa e o alvo para em ponto andavel. Idem contra um obstaculo do mapa (alvo a 0,8 m do obstaculo, heroina a 3 m). Os testes antigos do E (`test_kit_jogavel.gd`) continuam verdes.
- **Camera** (D-074, ver tambem a secao "Camera (D-086)" abaixo): com a heroina em pontos planos a >= 16 m do centro e a ate `meio-lado − 12 m` dele, depois de 1,5 s o foco da camera (raio para frente da camera no plano da altura da heroina) fica a < 1,5 m dela. Com a heroina nos cantos, o foco fica dentro de `get_map_bounds()`. Angulo isometrico fixo (D-003).
- **Visibilidade**: de 1 a cada 2 pontos andaveis, o raio de `chao + 1 m` ate a camera (pitch −55°, yaw 45°, 8 m) passa livre em >= 95% deles (obstaculos altos so escondem uma faixa fina atras de si; decoracao nao tapa nada).
- **Legibilidade** (D-019, D-125): triangulos de chao (normal com |y| >= 0,7) com centro dentro do mapa e as cores dos tipos do `Chao3D` passam no contraste de cor OKLab do chao claro contra `time_aliado`, `time_inimigo`, `alcance` e `dano` (`tests/_support/chao_estilo_a.gd`; regra em `CONTRATO_mapa_semantico.md`, secao "Chao do estilo A"); superficie que emite e julgada so pela emissao: neon de chao cinza ou a >= 90° do vermelho. Motivo (D-125, 2026-12-18): o chao passou para o estilo A (claro); a regra antiga "escuro ou matiz longe do vermelho" reprovava a trilha de terra, que se separa do vermelho inimigo pela saturacao.
- **Determinismo**: duas partidas dao a mesma geometria e o mesmo mapa andavel/alturas.

## Performance (D-002)

- `Arena3D`: <= **150 nos** no total, < 10 `MeshInstance3D`, >= 1 `MultiMeshInstance3D`, <= **48 draw calls** estimados, <= **120.000 triangulos**, <= 6 luzes, nenhuma com sombra.
- Montado uma vez: durante a partida (andar + reinicio de fase por `take_hit`) `Arena3D` e o mesmo no, os nos dele sao os mesmos, nenhum processa por frame e os buffers de MultiMesh nao mudam.
- Cenario de perf (o gerente roda antes de juntar; limites de `scripts/perf-budget.json`):
  ```powershell
  .\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
  ```
  Usa `get_map_bounds()` e `is_walkable()` para montar a rota; sem eles a heroina fica parada.

## Camera (D-086, substitui o enquadramento fixo da clareira)

Antes (D-074) a camera enquadrava o centro (0, 0) enquanto a heroina estava na clareira central e so a seguia fora dela. Bug do usuario: com a heroina na beira da clareira, clicar para entrar levava a camera ao centro e a deixava fixa, e a heroina saia da tela. Agora a camera funciona como no LoL. Testes: `tests/kiting/test_camera_kiting.gd`; o foco e sempre medido pela `Camera3D` ativa (raio central no plano da altura da heroina).

### Acoes (`Rules` + Input Map do `project.godot`)
- `Rules.KEY_ACTIONS["toggle_camera_lock"] = KEY_Y` (teclado, remapeavel por `KeyBindings`, aparece na tela de controles com botao).
- `Rules.MOUSE_ACTIONS["camera_drag"] = MOUSE_BUTTON_MIDDLE` (mouse, so leitura; `get_binding_text("camera_drag")` contem "meio", ex.: "Botao do meio (arrastar)").
- `center_camera` = Espaco continua (D-033).

### Dados: `res://data/camera_kiting.tres`
- Resource com `edge_pan_speed: float` (m/s, entre 8 e 40) e `edge_pan_margin_px: float` (px da borda que disparam o pan, entre 1 e 40). Pode ter mais campos (taxa de suavizacao, sensibilidade do arrasto).
- O controlador le o valor do recurso carregado por `load()`/`preload()` (o mesmo objeto em cache) quando o modo entra na arvore: o teste muda `edge_pan_speed` no recurso em cache antes de criar o modo e mede a velocidade nova. Nada de copiar o numero para uma constante.

### Modo: `kiting_mode.gd`
- `get_camera_controller() -> Node`: o no que controla a camera (pode continuar sendo o `CameraFollow`, sem a area da clareira).

### Controlador
- `is_locked() -> bool` (comeca `true`), `set_locked(locked: bool)`. A acao `toggle_camera_lock` (Y ou a tecla remapeada, lida do Input Map) alterna.
- `set_pointer_for_test(pos: Vector2, view_size: Vector2)`: a partir dai o edge pan usa `pos` como posicao do mouse numa viewport de `view_size` e ignora o mouse real, ate `clear_pointer_for_test()`. Sem isso usa o mouse real da viewport.
- **Travada**: o foco segue a heroina suavemente em todo o mapa, sem nenhuma vista fixa. Parada (mesmo dentro da clareira, ex.: (12, -12)), depois de 1,5 s o foco fica a < 1,5 m dela. Andando (clique direito real de fora da clareira, >= 17 m em |x| ou |z|, ate 8 m do centro): a cada frame de fisica o foco fica a < 2,5 m dela, nunca anda mais de 0,5 m num frame e ela fica dentro da tela (retangulo da viewport encolhido 10% de cada lado). Mouse na borda nao faz nada.
- **Livre**: o foco nao segue a heroina (anda < 0,3 m com ela andando). Mouse a ate `edge_pan_margin_px` de uma borda desloca o foco a `edge_pan_speed` m/s (+-25%, medido em 24 frames) no eixo do chao que corresponde aquela borda na tela (direita = `basis.x` da camera no plano; cima = `-basis.z` no plano; cos >= 0,95); cantos movem nos dois eixos; mouse longe da borda nao move nada; o angulo da camera nunca muda (D-003). Travar de novo (`set_locked(true)` ou Y) volta a seguir a heroina (< 1,5 m em 1,5 s).
- **Arrastar com o meio** (camera livre): eventos reais `InputEventMouseButton` (meio) + `InputEventMouseMotion` (`relative`, `button_mask` do meio). 10 passos de 20 px para a direita movem o foco >= 1,5 m para a direita da tela; 10 passos de 20 px para baixo (y da tela crescendo) movem >= 1,5 m para baixo da tela; desvio lateral <= 35% do movimento. A camera vai no mesmo sentido do mouse (como no LoL). Soltou o botao, parou.
- **Espaco segurado**: centraliza na heroina enquanto segurado (< 1,5 m em 0,5 s, e < 2,5 m a cada frame com ela andando). Ao soltar, a camera fica onde esta (nao salta de volta para onde estava antes) e o modo nao muda; na camera livre, depois de soltar, ela volta a nao seguir. Na travada, segurar e soltar nao muda nada (continua na heroina, continua travada).
- **Limites**: com o mouse num canto por ate 10 s, o foco nunca sai de `get_map_bounds()` (pode ficar mais para dentro, ex.: a margem `CAMERA_EDGE_MARGIN`), mas chega longe do centro (> 1/4 do lado menor).


## Camera lisa no kiting (bug do usuario: "a camera no modo kiting em alguns momentos esta tremendo")

Testes: `tests/kiting/test_camera_kiting_suave.gd`.

Causa medida: quadro a quadro de fisica o foco e liso (ease exponencial; so inverte quando a heroina inverte; aceleracao <= 0,011 m/frame^2 num kiting com atacar/recuar/atacar andando). O tremor e de **fase**: a heroina e a camera so andam em `_physics_process` (60 Hz) e o projeto nao tem interpolacao de fisica, enquanto o jogo desenha a >= 240 FPS sem vsync (`docs/performance.md`). Em cada ~4 quadros desenhados, 1 move o mapa inteiro de uma vez e 3 repetem a imagem. Antes da D-086 a camera era fixa e so a heroina dava o tranco; agora a tela toda da.

- **Quadros desenhados lisos**: com `--fixed-fps 60` e `Engine.physics_ticks_per_second = 15` (4 quadros desenhados por passo de fisica, a razao de 240 FPS / 60 Hz), com a heroina andando em linha reta e a camera travada ja na velocidade dela, em 24 quadros seguidos o passo desenhado (no chao) de `get_global_transform_interpolated().origin` da `Camera3D` ativa e da heroina fica entre 0,4x e 1,6x o passo medio (nenhum quadro parado, nenhum salto), e a distancia heroina-camera desenhada muda no maximo 0,5x o passo medio da camera por quadro (a heroina nao treme na tela). Caminhos possiveis: ligar `physics/common/physics_interpolation` (e conferir o que mais anda fora da fisica) ou mover a camera e o desenho da heroina no `_process` interpolando entre passos; o teste so mede o que e desenhado.
- **Guarda por frame de fisica** (ja passa): num kiting com inimigos corpo a corpo de verdade, o numero de inversoes de sentido do foco nao passa o numero de inversoes da heroina, e a aceleracao do foco fica <= 0,03 m/frame^2.
- O teste restaura `Engine.physics_ticks_per_second` no `after_each`.

## D-105

O "E na parede" saiu (o E do Kiting virou escudo): `test_e_atordoa_contra_a_parede_da_borda` e `test_e_atordoa_contra_obstaculo_do_mapa` foram removidos. As paredes continuam com colisao (camada `Player.WALL_LAYER`) e os demais testes do mapa nao mudam.

## D-115 (mundo aberto)

O Kiting virou um mundo aberto gerado por semente e montado por blocos ativos. O que mudou neste contrato e nos testes dele esta em `tests/CONTRATO_mundo_aberto.md` (secao "Testes travados ajustados").
