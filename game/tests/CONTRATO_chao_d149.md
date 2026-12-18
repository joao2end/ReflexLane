# Contrato: chão realista Coast Sand Rocks 02 e claridade de dia (D-149)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes. Decisões: D-149 (textura do chão e claridade), D-117 (relevo e cor do chão, `ground_color` espelha o shader), D-125 (estilo A, dia e noite só na iluminação), D-129 (blocos montados no carregamento), D-002 (performance). Obstáculos (D-119) ficam fora deste contrato.

Testes novos:
- `tests/arte/test_chao_textura_d149.gd` (GUT, headless): arquivos, importação, crédito, dados, material do `Chao3D` e albedo final pelo `ground_color`.
- `tests/visual/chao_d149_claridade.tscn` (+ `.gd`, **não é GUT**: renderiza de verdade). Rodar na área de trabalho invisível:
  `.\scripts\shot.ps1 -Name d149_claridade -Scene res://tests/visual/chao_d149_claridade.tscn -Frames 2400`
  A cena imprime `D149 CLARIDADE OK` ou `D149 CLARIDADE FAIL: ...`, grava `out/d149/claridade.json` (`ok`, `failures`, medidas por horário) e as capturas `out/d149/d149_<horario>.png`. Passa só com `"ok": true`.

## Diagnóstico medido no main `60abef3` (antes da D-149)

Tour da D-125 (`harness/scenes/d125_ciclo.tscn`: semente 1001, fase 3, heroína andando entre inimigos), capturas 1280×720. Luma = Rec. 709 sobre os valores sRGB (0..1), só na área de jogo (linhas de 8% a 80% da altura, sem o HUD). "Claros" = fração com luma ≥ 0,70; "centro" = disco central de raio 20% da altura (heroína).

| Horário (s) | Média | Centro | Claros | Luma ≥ 0,80 | Detalhe (mediana do desvio em blocos 16 px) |
| --- | --- | --- | --- | --- | --- |
| manhã (1) | 0,471 | 0,592 | 0,3% | 0,25% | 0,0076 |
| meio-dia (60) | **0,623** | **0,760** | **40,1%** | 0,54% | 0,0072 |
| entardecer (135) | 0,288 | 0,424 | 0,3% | 0,19% | — |
| noite (180) | 0,231 | 0,484 | 0,4% | 0,30% | 0,0050 |
| amanhecer (225) | 0,320 | 0,452 | 0,3% | 0,19% | — |
| entrada da noite (151, mais escura) | 0,105 | 0,320 | 0,4% | 0,27% | — |

Albedo do chão andável (`SemanticMapGenerator.ground_color`, semente 1001, grade de 3 m): luma média **0,508** (p50 0,518, p99 0,652), saturação HSV média 0,394. A textura crua (`diff`, 2K): luma média 0,265, saturação 0,425, máximo 0,599; desvio do passa-alta em janelas de 2 m a cada 0,125 m ≈0,023; desvio em blocos de 16 px a 16–32 px/m ≈0,042–0,045.

Por que estava claro: albedo do chão ≈2× o de grama real (cores do estilo A clareadas no ajuste da D-117 de 2026-12-18), sombreado do relevo embutido no albedo (até ×1,3, `shade_range`), sol 1,3 + ambiente 1,0 ao meio-dia (`dia_noite.tres`) e exposição 1,25 do ACES com contraste 1,1 (`graficos.tres`). Por que a textura parecia estranha: não há textura; o detalhe é o mesmo ruído de 128 px (`edge_noise`) amostrado a 0,31/m e 0,035/m, que se repete a cada ≈3,2 m e ≈28,6 m como manchas suaves sobre uma cor lisa (detalhe na tela ≈0,007).

## Arquivos e importação
- Copiar de `art/vendor/polyhaven/coast_sand_rocks_02/` para **`res://assets/texturas/chao/`**, com os mesmos nomes: `coast_sand_rocks_02_diff_2k.jpg` (cor), `coast_sand_rocks_02_nor_gl_2k.jpg` (normal, convenção OpenGL, a do Godot), `coast_sand_rocks_02_rough_2k.jpg` (rugosidade). `coast_sand_rocks_02_ao_2k.jpg` é opcional; se for copiado, segue as mesmas regras.
- Cada `.import`: `importer="texture"`, `mipmaps/generate=true`, `compress/mode` = 2 (VRAM Compressed) ou 4 (Basis Universal); o normal com `compress/normal_map=1`, os outros não. Largura carregada de 1024 a 2048.
- Crédito: `res://assets/texturas/chao/CREDITOS.md` (ou `LICENSE.txt`) com "Coast Sand Rocks 02", "Rob Tuytel", "CC0" e "polyhaven.com"; e uma linha em `res://assets/CREDITOS.md` citando "Coast Sand Rocks 02".

## Dados (`res://data/chao_textura.tres`, script `res://src/core/ground_texture_params.gd`)
| Campo | Tipo | Regra |
| --- | --- | --- |
| `albedo_texture` | Texture2D | `res://assets/texturas/chao/coast_sand_rocks_02_diff_2k.jpg` |
| `normal_texture` | Texture2D | `.../coast_sand_rocks_02_nor_gl_2k.jpg` |
| `roughness_texture` | Texture2D | `.../coast_sand_rocks_02_rough_2k.jpg` |
| `ao_texture` | Texture2D ou null | se existir, `.../coast_sand_rocks_02_ao_2k.jpg` |
| `tile_m` | float | metros por repetição, de 12 a 18 (a foto cobre 15 m; 15 recomendado) |
| `normal_strength` | float | de 0,05 a 2 |

Os demais números (gradação do albedo, variação/rotação, escala da mistura grande, força do AO, mistura com as cores dos tipos e com a umidade/rocha) também ficam nesse recurso ou em dados já existentes, sem número solto no shader. Os nomes desses campos são livres.

## Material do chão do mundo
- No modo real (`kiting_mode.tscn`, semente 1001), o `Chao3D` tem `MeshInstance3D` com `material_override` `ShaderMaterial`; os parâmetros do shader ligam as três texturas acima (mesmo `resource_path` dos dados). O código do shader escreve `NORMAL_MAP` e `ROUGHNESS` (normal e rugosidade aplicadas; projeção livre: planar no mundo com tangentes calculadas, triplanar etc.).
- Um material para o chão todo, como hoje (D-123/D-129: os testes de draws, triângulos e blocos do `Chao3D` continuam valendo).

## Albedo final: `ground_color` continua espelhando o shader (D-117)
`SemanticMapGenerator.ground_color(world, x, z)` / `BlendedGround.ground_color` devolvem o albedo final (sRGB) **já com a textura** (amostra na CPU da mesma imagem, com a mesma escala, variação e gradação do shader). Os testes leem o chão por ela:
- **Escurecido e dessaturado** (chão andável, grade de 3 m, sementes 1001 e 7001): luma média em [0,20; 0,36], p99 ≤ 0,50, saturação HSV média em [0,12; 0,38].
- **Textura visível**: em janelas de 2 m amostradas a cada 0,125 m (16 × 16), o passa-alta é a luma menos a média dos 4 vizinhos (tira gradientes de altura, umidade, sombreado e bordas de tipo); a mediana do desvio do passa-alta das janelas fica ≥ 0,011 no chão plano (declive ≤ 6°) e nas rampas/encostas andáveis do relevo (12° a 26°), com ≥ 24 janelas de cada. Hoje: mediana 0,005 (máximo 0,0088); a textura crua dá 0,023 (0,014 escurecida a 60%).
- **Repetição quebrada**: correlação média do passa-alta entre a janela em `p` e em `p + (tile_m, 0)` e `p + (0, tile_m)` < 0,5 (no chão plano) (só repetir a foto dá ≈1). Rotação/espelho por célula, deslocamento por célula, mistura com uma segunda amostra em escala maior, variação por ruído de baixa frequência: qualquer combinação serve.
- **Sem regressão** (testes existentes que continuam valendo): `test_relevo.gd` (luma do chão andável ≤ cor mais clara dos tipos andáveis + 0,08, mais escuro e verde perto da água, encosta puxando para a rocha, **penhasco com a cor de rocha exposta** — as faces laterais do relevo não ganham a grama esticada —, variação com a altura, `min_ground_luma`, sombreado legível de frente/de costas ≥ `relief_shade_contrast`), `test_relevo_jogo.gd` (noite: chão iluminado ≥ `night_min_ground_luma`, marcadores ≥ `night_marker_contrast` × o chão), `test_mapa_semantico.gd` (cores dos tipos do estilo A e contraste com os marcadores). Escurecer o albedo pode exigir subir o luar dentro das faixas desses testes.

## Claridade da cena (renderizada, `chao_d149_claridade.tscn`)
Mesma partida e mesmas medidas do diagnóstico. Limites:
- **Dia** (manhã t = 1 s e meio-dia t = 60 s): média em [0,28; 0,45]; centro ≤ 0,55; claros (luma ≥ 0,70) ≤ 3%; estourados (luma ≥ 0,90) ≤ 0,5%; detalhe (mediana do desvio em blocos de 16 px) ≥ 0,018.
- **Noite** (t = 180 s): média em [0,06; 0,24]; disco da heroína ≥ 0,15.
- **Hora mais escura** (entrada da noite, t = 151 s): média ≥ 0,05; disco da heroína ≥ 0,12.
- Cada média de dia ≥ 1,8 × a média da noite.
- Como chegar lá é livre (albedo, sombreado embutido, sol/ambiente de `dia_noite.tres`, exposição/contraste de `graficos.tres`), desde que os testes da D-125 (`tests/visual/test_dia_noite.gd`: só a iluminação muda com o horário, transições suaves, leitura igual ao meio-dia e à meia-noite), da D-076 e da D-117 continuem verdes.

## Performance (D-002)
- Texturas comprimidas na GPU com mipmaps (acima), um material só no chão.
- Sem regressão nos cenários de perf, dentro de `scripts/perf-budget.json`:
  `.\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn`
  `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn`
  `.\scripts\perf.ps1 -Name blocos_d129 -Scene res://tests/perf/perf_blocos_d129.tscn`
- Nada criado por quadro; a textura entra no pré-aquecimento do carregamento (D-129, sem compilar material ao andar).

## Teste visual (D-128)
Depois de verde, abrir as capturas `out/d149/d149_*.png` (manhã, meio-dia, noite, entrada da noite) e conferir: chão com cara de grama com pedras e musgo, sem padrão repetido visível, sem costuras nas rampas, penhascos sem textura esticada, unidades e marcadores legíveis.
