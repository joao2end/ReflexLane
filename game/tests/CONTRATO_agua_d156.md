# Contrato: água realista nos rios e poços (D-156)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes. Decisões: D-156 (água), D-117 (rios encaixados, vaus, água funda da borda, tinta de umidade), D-149 (claridade de dia e noite), D-151 (camadas do chão: Brown Mud 03, Rocky Terrain 02/03), D-153 (pontes e vaus), D-125 (dia e noite só na iluminação), D-129 (montado no carregamento, pré-aquecido), D-002 (performance).

Testes novos:
- `tests/arte/test_agua_d156.gd` (GUT, headless): dados, mapas de normal, espelho na CPU (`WaterSurface`), material e malha do `Agua3D` no modo real, ordem de desenho, jogabilidade intacta e orçamento.
- `tests/visual/agua_d156.tscn` (+ `.gd`, **não é GUT**: renderiza de verdade). Rodar na área de trabalho invisível:
  `.\scripts\shot.ps1 -Name d156_agua -Scene res://tests/visual/agua_d156.tscn -Frames 2400`
  A cena imprime `D156 AGUA OK` ou `D156 AGUA FAIL: ...`, grava `out/d156/agua.json` (`ok`, `failures`, medidas por horário) e as capturas `out/d156/d156_<horario>.png`. Passa só com `"ok": true`.

## Como a água é desenhada hoje (main `bb2951d`)

Não existe superfície de água. O gerador (`WorldGenerator`) calcula o nível da água por célula (`_water_levels`: rio = nível do ponto do eixo mais perto; borda funda = leito + 0,5 m; vau = rio com fundo a ≈0,18 m) e o expõe em `TerrainMap.get_water_level`; o mundo traz `rivers` (curso de cada rio, pontos a 1 m, `y` = nível, da nascente para a foz), `crossings` (`kind` `ponte`/`vau`, `a`, `b`, `width`), as pedras dos vaus em `items` (`rule` = `vau`) e a grade `wet` (distância à água, 1 m). O que se vê é o `Chao3D` (malha do relevo a cada 2 m, `chao_misturado.gdshader`) no **fundo do leito**, com a cor azul do tipo `agua` (0,24; 0,52; 0,62) misturada à foto pelo `tex_type_tint`, a tinta de umidade (`wet_tint`) e rugosidade ≥ 0,7: um leito azul fosco, parado, sem profundidade, reflexo nem margem. "Poço" neste contrato = água parada: a água funda da borda (`REG_BORDER_WATER`, toda semente tem) e qualquer água fora do curso de um rio.

## Decisão da fonte dos mapas de normal

Gerados por código, não baixados: `NoiseTexture2D` com `seamless = true`, `as_normal_map = true`, `generate_mipmaps = true` (dois ruídos diferentes), ou uma imagem assada a partir de ruído por um script versionado (assets são código), importada como normal map com mipmaps. Motivo: o Poly Haven (fonte de todas as texturas do jogo) não tem água; mapas de água CC0 avulsos vêm em escalas e qualidade desiguais; o ruído não tem emenda, se ajusta em dados (escala, força, semente) e não pesa no download. Se mesmo assim o implementador usar uma imagem de outra fonte CC0, ela vai para `res://assets/texturas/agua/` com `CREDITOS.md` (nome, autor, link, "CC0") — o teste aceita isso também.

## Dados (`res://data/agua.tres`, script `res://src/core/water_params.gd`, `class_name WaterParams`, `static func get_default()` opcional)
| Campo | Tipo | Regra |
| --- | --- | --- |
| `normal_texture_a`, `normal_texture_b` | Texture2D | normal maps sem emenda, 256–2048 px, diferentes entre si (correlação < 0,5) |
| `normal_tile_m` | Vector2 | metros por repetição de A e B, cada um em [1; 16], razão maior/menor ≥ 1,2 |
| `normal_strength` | float | [0,1; 1,5] |
| `river_speed` | Vector2 | m/s das camadas A e B no rio: A em [0,15; 1,2], B em [0,05; 1,0] |
| `cross_angle_deg` | float | ângulo da camada B com o fluxo, [20; 75] |
| `still_speed` | Vector2 | m/s das duas camadas na água parada, cada uma em [0,003; 0,06] |
| `still_angle_deg` | float | ângulo entre as duas camadas paradas, [30; 150] |
| `shallow_color`, `deep_color` | Color (sRGB) | rasa: luma [0,12; 0,45], matiz [0,25; 0,60]; funda: luma ≤ 0,14, matiz [0,40; 0,62], saturação ≥ 0,2; funda pelo menos 0,04 mais escura que a rasa |
| `shallow_opacity` | float | [0,1; 0,5] (o leito aparece) |
| `deep_opacity` | float | [0,8; 1,0] |
| `depth_full_m` | float | profundidade da cor funda cheia, [0,35; 1,2] |
| `roughness` | float | [0,02; 0,25] |
| `specular` | float | [0,1; 0,5] (brilho contido) |
| `fresnel_power` | float | [2; 8] |
| `foam_width_m` | float | largura da espuma na margem, [0,2; 1,5] |
| `foam_strength` | float | [0,1; 0,6] (espuma suave) |
| `stone_foam_m` | float | alcance da espuma em volta das pedras do vau, [0,2; 1,2] |
| `render_priority` | int | ≤ −1 (a água é o primeiro transparente) |

Outros números (cor do fresnel, mistura do leito etc.) também ficam nesse recurso; nomes livres. Nada de número solto no shader.

## Espelho na CPU: `res://src/core/water_surface.gd` (`class_name WaterSurface`, funções estáticas)
- `sample(world: Dictionary, x: float, z: float) -> Dictionary` com `kind` (`"rio"`, `"vau"`, `"parada"` ou `""` no seco), `level` (= `TerrainMap.get_water_level`, ±0,01), `depth` (nível − leito, ≥ 0; ±0,05 de `level − get_ground_height` onde o chão está abaixo da água; debaixo das pontes o chão é o tabuleiro e o teste pula), `flow` (Vector2 unitário no rio e no vau; qualquer coisa na parada) e `speed` (m/s: rio/vau em [0,1; 1,5], parada ≤ 0,06).
  - `vau` no meio das travessias `kind = "vau"`; `rio` nos pontos do eixo de `rivers` a ≥ 4 m de um vau; `parada` na água a ≥ 12 m de todo ponto de eixo de rio; `""` no seco.
  - **Fluxo**: no eixo e a ±1 m de lado, `flow · tangente do curso` ≥ 0,9 (tangente da nascente para a foz) em ≥ 95% das amostras.
- `layer_offsets(params: Resource, s: Dictionary, t: float) -> PackedVector2Array`: deslocamento (m, no plano XZ) das camadas A e B no tempo `t` (o mesmo que o shader soma às coordenadas). Entre `t = 0` e `t = 2`: no rio, A anda na direção do fluxo (cos ≥ 0,966) a [0,05; 1,5] m/s, B a [20°; 75°] do fluxo e ≥ 20° de A, a [0,02; 1,5] m/s; na parada, as duas a (0,002; 0,06] m/s e ≥ 30° entre si.
- `normal_at(params: Resource, s: Dictionary, x: float, z: float, t: float) -> Vector3`: normal da superfície (mundo, Y para cima) somando as duas camadas amostradas nos mapas de normal com os deslocamentos acima. Sempre `y ≥ 0,6`; **o tempo muda a amostra**: média de |n(t=0) − n(t=1,5)| ≥ 0,02 em pontos de rio e de parada.
- `depth_color(params: Resource, depth: float) -> Color`: cor da água (sRGB) e opacidade em `a` antes da luz. Opacidade não diminui com a profundidade, luma não aumenta (folga 0,005); a 0,05 m `a ≤ shallow_opacity + 0,05` e ≤ 0,55; a `depth_full_m` `a ≥ 0,8` e a cor a ±0,03 de `deep_color`.
- `foam(world: Dictionary, params: Resource, x: float, z: float) -> float` sempre em [0; `foam_strength`] (espuma suave): média ≥ máx(0,05; 0,3 × `foam_strength`) na água a ≤ `foam_width_m` do seco; média ≤ 0,02 na água a ≥ 2,5 m do seco e a ≥ 2 m de pedra de vau; média ≥ 0,3 × `foam_strength` na água a ≤ 0,9 m do centro de uma pedra de vau e ≥ 1,2 m do seco (se houver ≥ 10 amostras nas sementes 1001, 7001–7004; senão pendente).

## Leito visível (camadas da D-151 debaixo da água)
`BlendedGround.ground_layer_weights(world, x, z)` na água (sementes 1001 e 7001): média de lama + Rocky Terrain 02 + 03 ≥ 0,55; lama ≥ 0,15; pedregoso (02 + 03) ≥ 0,15; base (Coast Sand Rocks 02) ≤ 0,40. `BlendedGround.ground_color` na água deixa de ser o azul pintado: média de (b − r) ≤ 0,02 (leito de terra/pedra; o azul vem da superfície). A cor do tipo `agua` nos dados continua azul (teste da D-107 em `test_mapa_semantico.gd`) e a tinta de umidade do chão andável continua (mais escuro e mais verde perto da água, `test_relevo.gd`; os vaus são andáveis e entram nessa conta).

## Material e malha no modo real (`kiting_mode.tscn`, sementes 1001 e 7002)
- Um nó **`Agua3D`** (em qualquer lugar sob o modo, visível) com ≥ 1 `MeshInstance3D`; todos com o **mesmo** `ShaderMaterial` em `material_override` (identidade), shader `res://src/core/agua.gdshader`, `cast_shadow` desligado.
- Shader: `shader_type spatial`; usa `TIME` (animação na GPU), escreve `ALBEDO`, `NORMAL_MAP`, `ROUGHNESS` e usa `VIEW` (fresnel); ≤ 4 `uniform sampler*`; ≥ 2 leituras `texture(`; **proibido** `hint_screen_texture`, `hint_depth_texture`, `EMISSION`, `unshaded`, `depth_test_disabled`, `depth_draw_always`, `cull_disabled`.
- Os parâmetros do material ligam `normal_texture_a` e `normal_texture_b` dos dados (mesmo objeto) e `render_priority` = `render_priority` dos dados.
- Se o shader escreve `ALPHA`: a prioridade da água é menor que a de **todo** outro material transparente na árvore do modo (marcador de clique, névoa, barras de vida, contorno das unidades, efeitos) — a água é desenhada logo depois dos opacos e antes de qualquer outro transparente; heroína e inimigos (opacos) ficam por cima/por dentro pelo teste de profundidade.
- **Malha na altura da água**: ≥ 95% dos vértices com água na sua posição ficam a ±0,08 m de `get_water_level`.
- **Cobre a água**: ≥ 97% das amostras de água (grade de 2 m, até 600) ficam sob um triângulo do `Agua3D` (no plano XZ).
- **Não invade o seco**: nenhuma amostra andável a ≥ 2,5 m da água (grade `wet`) fica sob a água.

## Jogabilidade intacta
- Nenhum `CollisionObject3D` sob `Agua3D`; nenhum nó sob ele processando por quadro (`is_processing`/`is_physics_processing` falsos): a animação é do shader.
- `is_walkable` e `get_water_level` do mapa do modo são idênticos aos de um mundo gerado à parte com a mesma semente, numa grade de 1 m em volta dos rios e vaus (a superfície não muda colisão nem regras do gerador). Continuam verdes: `test_relevo.gd`, `test_relevo_jogo.gd` (inclusive a tinta de umidade), `test_mundo_aberto*.gd`, `test_pontes_d153.gd`, `test_terrenos_d151.gd`, `test_chao_textura_d149.gd`.

## Orçamento (D-002)
- `Agua3D`: ≤ 40.000 triângulos no total, ≤ 256 `MeshInstance3D` (um por bloco, se dividido), cada um com 1 superfície.
- Um material só (acima), ≤ 4 samplers, sem leitura da tela, sem sombra, sem script por quadro; entra no pré-aquecimento do carregamento (D-129: visível no `add_child` ou em `get_prewarm_list`).
- Sem regressão nos cenários de perf, dentro de `scripts/perf-budget.json` (`fps_avg_min` 144, `frame_ms_p99_max` 10, `draw_calls_max` 600):
  `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn`
  `.\scripts\perf.ps1 -Name blocos_d129 -Scene res://tests/perf/perf_blocos_d129.tscn`
  `.\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn`

## Renderizado (`agua_d156.tscn`)
Partida real do Kiting com a heroína parada na margem de um vau (primeira semente de 1001, 7001–7004 com água rasa, funda e margem seca a ≤ 11 m dela), relógio da D-125 levado a manhã (1 s), meio-dia (60 s), noite (180 s) e entrada da noite (151 s). Amostras do mundo (grade de 0,5 m a ≤ 11 m da heroína, classificadas pelo `WaterSurface.sample`) projetadas na tela, fora do HUD (8%–80% da altura) e do disco da heroína. Luma Rec. 709 sobre sRGB; "azul" = b / (r + g + b); medianas.
- **Dia** (manhã e meio-dia): funda ≥ 0,03 mais escura que a rasa; funda ≥ 0,02 mais azul que a margem; rasa ≥ 0,01 menos azul que a funda e com detalhe do leito (mediana do desvio 5×5 px ≥ 0,012); água no máximo 0,12 mais clara que a margem; estourados (luma ≥ 0,9) ≤ 1% e claros (≥ 0,7) ≤ 4% da água; espuma: borda (≤ 0,6 m do seco) ≥ 0,02 e ≤ 0,35 mais clara que a água aberta (≥ 2 m do seco).
- **Movimento**: ao meio-dia, duas capturas a 20 quadros de distância com o mesmo horário: diferença média de luma na água ≥ 0,004 e ≥ 2× a da margem.
- **Noite** (180 s): água ≥ 0,02 e no máximo 0,04 mais clara que a margem (sem brilhar); legível: |azul água − azul margem| ≥ 0,015 ou |luma água − luma margem| ≥ 0,015; disco da heroína ≥ 0,15. **Entrada da noite** (151 s): água ≥ 0,012; disco ≥ 0,12.
- Dia ≥ 1,8 × noite na água (reflexo do céu coerente com o horário).
- A checagem da D-149 continua passando: `.\scripts\shot.ps1 -Name d149_claridade -Scene res://tests/visual/chao_d149_claridade.tscn -Frames 2400`.

## Teste visual (D-128)
Depois de verde, abrir `out/d156/d156_*.png` e conferir: rio com cara de água (ondulação andando no sentido do rio, leito aparecendo no raso, fundo escuro), poços parados, linha clara suave na margem e nas pedras do vau, reflexo de dia e noite sem estourar, heroína e inimigos na frente da água, nada piscando ou com costura.
