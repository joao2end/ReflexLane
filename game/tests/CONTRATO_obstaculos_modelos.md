# Contrato: obstaculos e estruturas do mundo aberto com os modelos baixados (D-119, estilo A)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-119** + **complemento de 2026-12-18** (pedido do usuario numa captura do mundo aberto de dia: sairam os blocos quadrados azul-ardosia com cristais roxos e pontinhos ciano e os blocos com quadrado ciano no topo; tudo vira modelo dos pacotes ja baixados, Quaternius e Kenney, no estilo A), **D-125** (estilo A "Clareira low-poly" o tempo todo, o ciclo de dia e noite so muda a luz; nada de recolorir para o luar, runas ou cristais brilhando), D-115 (mundo aberto, colisao e area andavel vem do gerador), D-117 (relevo; altura do chao por `get_ground_height`; limite do `Arena3D` na tela = 64 draws pelo ajuste de 2026-12-18), D-129 (blocos montados no carregamento, uma MultiMesh por modelo em cada bloco), D-084/D-101 (natureza, MultiMesh por modelo), D-107 (regras semanticas), D-121 (onde se aplica as runas: nada de runa ciano no cenario), D-002 (performance). Escopo: **so o mundo aberto do Kiting**.

O que mudou em relacao a versao do estilo B (D-104, recolor ao luar):
- `tests/visual/test_estilo_b_obstaculos.gd` virou **`tests/visual/test_estilo_a_obstaculos.gd`**: manifesto do Kenney com `"look": "clareira"`, cores do estilo A por familia (antes: folhagem petroleo ao luar, pedra cinza-azulada escura #3a4656), **nenhuma emissao** em modelo nenhum (antes: runa ciano pequena nas estatuas), e a cena do mundo sem brilho, sem material procedural do terreno e sem ciano/violeta saturado (antes: ate 3,5 % de area emissiva em runa/cristal/flor).
- Os **cristais violeta** (`cristal_violeta`), os **juncos** procedurais (recoloridos ao luar) e os **postes de runa** (`poste_runa`) deixam de ser excecao: nada procedural no mundo aberto, nem como detalhe pequeno. O usuario marcou justamente os cristais roxos.
- Os modelos da Quaternius usados no mundo tambem passam ao estilo A (o recolor `luar` da D-104 saiu pela D-125): ver testes travados ajustados abaixo.
- Toda id de modelo do mundo precisa ter origem num pacote ja presente em `art/vendor` (sem download novo).
- `Arena3D` <= 64 draws na tela (era 48; o mesmo limite de `test_mundo_aberto_jogo` depois do ajuste da D-117).

**Leituras do testador** (o gerente/usuario pode mudar):
- O Kenney Nature Kit **nao esta importado** em `game/assets` (so `art/vendor/kenney3d/nature-kit/*.glb`, CRUS: `metallic 1`, `roughness 1`, cores do kit). Entra por um pipeline proprio, igual ao da Quaternius: `art/blender/natureza_kenney.py` -> `game/assets/natureza_kenney/<nome>.glb` + `manifest.json`. A Quaternius completa esta em `art/vendor/quaternius/nature/fbx` (so parte importada em `game/assets/natureza`); importar mais modelos de la vale.
- **Id de modelo** = nome do arquivo sem extensao (`rock_largeA`, `statue_column`, `Rock_1`). `DecorationBuilder.model_mesh(id, library)` acha os dois pacotes.
- "Cobertura" usa a **pegada** do modelo = caixa local da malha cozida (`TerrainBuilder.bake`), girada e escalada como o jogo.
- Os modulos procedurais (`ilha_pedra`, `muro_pedra_baixo`, `ruina_coluna`, `ruina_arco`, `piso_liso`, `piso_fundo`, `cristal_violeta`, `junco`, `poste_runa`) podem ficar na biblioteca para o layout de exemplo da D-107 (`test_mapa_semantico`, que usa `rules`, nao `world_rules`), mas **nao entram no mundo aberto**.
- O chao do relevo (`Chao3D`, encostas, rampas e degraus) continua com o material de terreno do estilo A; o que nao pode e caixa/bloco abstrato como obstaculo ou runa.

## Testes

| Arquivo | O que prova | Hoje |
| --- | --- | --- |
| `tests/kiting/test_obstaculos_modelos.gd` | Dados (tipo -> modelos baixados com origem em `art/vendor`, ruinas decorativas, `world_rules` so com modelos baixados, etiqueta `ponte`); gerador por semente (nada procedural nem na decoracao, variedade, pegadas fora do andavel, cobertura da area bloqueada, altura do chao, travessias); modo (so MultiMesh de modelos baixados, um por modelo em cada bloco, orcamento em 3 sementes, camera). | vermelho (8 regras), 5 guardas verdes |
| `tests/visual/test_estilo_a_obstaculos.gd` | Pipeline e manifesto do Kenney (licenca, origem, `look: clareira`), modelos dos dados importados, cores do estilo A (Kenney e os da Quaternius usados no mundo), fosco, sem emissao; cena do mundo sem brilho, sem material procedural (`terreno_*`) e sem ciano/violeta saturado. | vermelho |
| `tests/_support/obstaculos.gd` | Apoio (nao e teste): listas permitidas por tipo, ids proibidos, regras de cor do estilo A, pegada, mundo por semente. | - |

Rodar: `.\scripts\test.ps1 -Filter obstaculos`.

## 1. Dados (`res://data/terreno/semantico/kiting.tres`, `SemanticMapRules`)

- `blocker_models` (ja existe): para cada chave `rocha`, `ruina`, `bosque`, `borda_rocha`, `borda_floresta`, `canteiro`, uma lista `PackedStringArray` de >= 3 ids **diferentes**, todos baixados (arquivo `.glb` + entrada no manifesto da pasta, com origem em `art/vendor/kenney3d/nature-kit/<id>.glb` ou `art/vendor/quaternius/nature/fbx/<id>.fbx`), nenhum modulo da biblioteca.
- **Novos**: `bridge_models: PackedStringArray` e `ford_models: PackedStringArray` (>= 3 ids cada). `bridge_model`/`ford_model` (um id so) saem (vazios ou removidos).
- Ids permitidos por tipo (regex em `tests/_support/obstaculos.gd`):

> **D-154 (2026-12-18):** `rocha`, `borda_rocha` e as pedras do `canteiro` passam a usar só as rochas escaneadas do Poly Haven (`rr_*`, `res://assets/rochas_realistas`); as linhas abaixo valem para os outros tipos. Ver `tests/CONTRATO_rochas_d154.md`.

| Tipo | Quaternius | Kenney |
| --- | --- | --- |
| `rocha` | `Rock_<n>`, `Rock_Moss_<n>` | `rock_large?`, `rock_tall?`, `stone_*` |
| `ruina` | - | `statue_column`, `statue_columnDamaged`, `statue_obelisk`, `statue_block`, `stone_*` |
| `bosque` | `CommonTree_<n>`, `PineTree_<n>`, `BirchTree_<n>`, `Willow_<n>`, `Bush_<n>`, `BushBerries_<n>`, `TreeStump*`, `WoodLog`, `WoodLog_Moss` | `tree_*`, `plant_bush*`, `stump_*`, `log*` |
| `borda_floresta` | arvores, arbustos e tocos acima | `tree_*`, `plant_bush*`, `stump_*` |
| `borda_rocha` | - | `cliff_*` |
| `canteiro` (cama baixa do inicio) | rochas, arbustos, plantas, flores, grama, toco | `stone_small*`, `rock_small*`, `plant_*`, `stump_*`, `grass*`, `flower_*` |
| ponte (`bridge_models`) | - | `bridge_stone*`, `bridge_wood*`, `bridge_center_*`, `bridge_side_*` |
| vau (`ford_models`) | - | `path_stone*`, `stone_smallFlat?`, `rock_smallFlat?` |

- Regra de decoracao `ruinas` (`world_rules`): `assets` so `statue_*`/`stone_*` baixados, >= 3 ids diferentes.
- **Toda** regra de `world_rules` (cristais, juncos, ruinas, plantas, arvores...): so ids baixados e importados, com origem em `art/vendor`. Saem `cristal_violeta`, `junco`, `poste_runa`, `ruina_coluna`, `ruina_arco` e qualquer modulo da biblioteca. As regras podem trocar os ids (ex.: juncos -> `grass_leafs`/`plant_flatTall`/`Grass_2`) ou sair.
- Os ids de `bridge_models` e `ford_models` entram em `assets` como `AssetModule` com a etiqueta `ponte`.
- Cada id dos dados: `DecorationBuilder.model_mesh(id, library)` devolve `ArrayMesh` com superficie.

## 2. Pipeline e estilo A dos modelos

`game/assets/natureza_kenney/manifest.json`: `look: "clareira"`, `license` com "CC0" e "Kenney", `source_dir: "art/vendor/kenney3d/nature-kit"`, `models` com >= 18 entradas `{name, file: "<name>.glb", kind, tris, height, colors: [{material, original, final}]}` (mesmo formato do manifesto da Quaternius). Cada modelo: arquivo e origem existem, <= 2000 triangulos, <= 3 materiais. Os dados usam >= 14 modelos do Kenney, todos importados.

`game/assets/natureza/manifest.json` (Quaternius, `art/blender/natureza.py`): tambem `look: "clareira"` (o `luar` da D-104 saiu).

**Cores do estilo A** (`Obs.color_problem_a`), pela familia do nome do material (`fall`/`autumn`/`snow`/`dead` contam como "outro"), auditadas no `final` do manifesto e no `.glb` (albedo a <= 0,03 do `final`):
- Qualquer material: nada de ciano (matiz 0,45-0,56) nem violeta/roxo (0,68-0,86) com saturacao >= 0,35; luminancia <= 0,8; saturacao <= 0,85; com saturacao >= 0,15, matiz a >= 0,1 do vermelho do time inimigo e do dano (as regras de legibilidade de `test_decoracao_kiting`).
- Folhagem (`leaf`, `green`, `grass`, `plant`, `bush`, `moss`): verde natural, matiz 0,17-0,42, saturacao 0,2-0,75, V 0,3-0,8 (o verde-petroleo escuro do luar, V ~0,25, falha).
- Pedra (`stone`, `rock`, `cliff`): cinza claro, saturacao <= 0,2, V 0,45-0,85 (o cinza-azulado escuro do estilo B falha).
- Madeira e terra (`wood`, `bark`, `dirt`, `stump`, `log`, `trunk`): marrom puxado para o amarelo, matiz 0,115-0,17, saturacao 0,15-0,6, V 0,3-0,75.
- Fosco: `metallic` <= 0,15, `roughness` >= 0,6 (o kit vem com 1 e 1). **Sem emissao** em nenhum material.
- Auditoria: >= 6 materiais de pedra e >= 3 de folhagem no manifesto do Kenney. Na Quaternius, todos os modelos do manifesto (test_estilo_b_kiting) e, aqui, os usados pelos dados do mundo.

**Cena** (`Arena3D` + `Decoracao3D`, sementes 1001 e 7001): area emissiva = 0; nenhum material com nome `terreno_*` (os papeis de `TerrainPiece`: runa ciano, cristal violeta, pedra/laje do estilo B); nenhuma cor efetiva ciano/violeta saturada. Em todo o modo, nenhuma `GeometryInstance3D` visivel usa material `terreno_*` (pecas de relevo, rampas, bordas, pontes e vaus inclusive).

## 3. Gerador (`generate_world`, sementes 7001..7004 nos testes de geometria, 7001..7006 na variedade)

- Itens de `blockers` e de `items` com etiqueta `rule` `ponte`/`vau` so com ids baixados da lista do tipo. **Toda a decoracao** (`items`) e modelo baixado: nenhum modulo da biblioteca, nem os ids procedurais acima (sem excecao para cristais ou juncos).
- **Variedade** (6 sementes): modelos diferentes desenhados >= 3 em `rocha`, `ruina`, `bosque`, `borda_rocha`, `ponte`, `vau`; >= 2 em `borda_floresta`, `canteiro`. Em `rocha`, `ruina`, `bosque`, `borda_rocha`, `vau` (>= 12 itens): escala max/min >= 1,3 e giros em >= 6 faixas de 30 graus. Em `rocha`, `ruina`, `bosque`, `borda_rocha`: nenhum modelo passa de 70 % dos itens.
- **Pegada fora do andavel**: nenhum ponto andavel (grade de 0,5 m) dentro da pegada encolhida 0,3 m, para blocos e itens da regra `ruinas`. Pontes e vaus ficam de fora.
- **Cobertura**: para cada obstaculo de `obstacles` (>= 10 medidos por semente), das celulas nao andaveis (grade de 1 m, ate 0,85 do raio) >= 70 % estao sob a pegada de algum modelo (bloco ou item baixado com >= 0,6 m de altura, fora pontes/vaus); media da semente >= 85 %.
- **Chao do terreno (relevo)**: `|y do item - get_ground_height(x, z)|` <= 0,6 m (0,8 m nas travessias), em terreno com declive.
- **Travessias**: cada `crossings` tem modelos da sua etiqueta a ate `largura/2 + 1,5 m` do eixo, sem vao > 3 m (ponte) ou > 2,2 m (vau) ao longo do eixo, inclusive nas pontas.

## 4. Modo (`Arena3D`, `Decoracao3D`, sementes 1001, 7001, 7002)

- `Arena3D` sem `MeshInstance3D`: so `MultiMeshInstance3D` de modelos baixados (meta `modelo`), uma por modelo em cada bloco (D-129); >= 6 modelos diferentes no inicio. `Decoracao3D`: idem, so modelos baixados (nenhum procedural da D-104).
- Orcamento: `Arena3D` <= pares (bloco, modelo) + blocos + 1 nos, **<= 64 draws na tela**, <= 120.000 triangulos; `Decoracao3D` <= pares + blocos + 1 nos, MultiMesh <= pares, <= 48 draws na tela, <= 150.000 triangulos. Perf (passo manual do gerente): `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15` => PERF OK.
- Camera (D-103): de pontos andaveis da janela de 40 m, o raio de 8 m para o lado da camera (+X/+Z) bate em `Arena3D` + `Decoracao3D` em <= 2 % dos pontos.

## Testes travados ajustados (complemento da D-119, 2026-12-18)

- `tests/visual/test_estilo_b_kiting.gd::test_natureza_recolorida_ao_luar` -> **`test_natureza_nas_cores_do_estilo_a`**: exigia `look: "luar"` e folhagem x 0,45-0,7 puxada para petroleo, o que contradiz a D-125 ("nada de recolorir modelos para o luar"). Agora exige `look: "clareira"` e as cores do estilo A acima (mesma auditoria original/final e .glb = manifesto). Exige mudar `art/blender/natureza.py` e reexportar `game/assets/natureza`.
- `tests/kiting/test_decoracao_kiting.gd::test_quantidade_e_variedade_da_natureza_e_dos_props`: exigia >= 8 props procedurais da biblioteca (cristais, postes, ruinas de StonePiece) na decoracao; agora exige **0**. O resto do teste (>= 60 instancias de natureza, >= 8 modelos, tipos) nao muda.
- Revisados e **sem mudanca**: `test_estilo_b_kiting::test_emissao_so_em_runas_cristais_e_flores` (limita, nao exige, a emissao), `test_mapa_semantico` (layout de exemplo da D-107 com `rules`, nao o mundo aberto), `test_mundo_aberto_jogo` (orcamentos iguais), suites do relevo (`relevo`, `d129`).

Pontos de atencao para o implementador (podem exigir ajuste de teste travado, que **so o testador faz**; avisar o gerente):
- `tests/visual/test_iluminacao_cinematica.gd::test_modos_com_tudo_ligado` (`check_neon`) exige alguma emissao acima do limiar do glow (1,0) no Kiting fora das unidades. Medido pelo testador: fora do Arena3D/Decoracao3D os coletaveis (`Pickups/*/Ring`, ate 3,5) ja cumprem isso, entao tirar o brilho do cenario nao quebra esse teste.
- O `ModePrewarm` ainda pre-aquece os materiais `terreno_*` (`TerrainPiece.shared_materials`); o teste da cena ignora esse no (nao e mundo), mas sem uso no mundo aberto eles podem sair do pre-aquecimento.
- `test_decoracao_kiting.test_quantidade_e_variedade...` conta natureza so pelo manifesto da Quaternius (`Deco.nature_models`): se a decoracao migrar para o Kenney, os >= 60/8 continuam contando so a Quaternius.
- `test_mapa_kiting.test_nada_por_cima_de_ponto_andavel` e `test_bloqueio_visivel_onde_nao_se_anda` valem para os modelos novos.
- Bush/BushBerries da Quaternius: a frutinha (`Berry`) original e vermelha (perto do time inimigo) e ao luar era roxa: precisa de cor do estilo A fora do vermelho e do violeta, ou usar outros arbustos. `Flowers` (`Flowers_Cyan`, ciano saturado) idem.

> **Nota (2026-12-18, integracao D-154):** `_support/obstaculos.gd::vendor_exists` passa a aceitar os ids de `realistic_manifest()` (`rr_*`) cuja `source` (ou `sources`) tem `LICENSE.txt` em `art/vendor/polyhaven/models/<source>`, como o contrato da D-154 previa. Os caminhos da D-152 (`veg_*`) e da D-153 (estruturas) nao mudam.
