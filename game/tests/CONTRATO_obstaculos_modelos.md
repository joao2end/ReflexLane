# Contrato: obstaculos e estruturas do mundo aberto com os modelos baixados (D-119)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-119** (nada de bloco procedural no mundo aberto: afloramentos, ruinas, bosques, borda, pontes e vaus usam os modelos baixados, CC0, recoloridos ao luar), D-115 (mundo aberto, colisao e area andavel vem do gerador), D-104 (estilo B, recolor ao luar, ciano so como detalhe), D-084/D-101 (natureza Quaternius, MultiMesh por modelo), D-107 (regras semanticas), D-002 (performance). Escopo: **so o mundo aberto do Kiting**. Outra tarefa (D-117, relevo) mexe em `world_generator`/`world_chunks`: os testes de geometria nao supoem chao plano (so XZ, e a altura vem de `get_ground_height`).

**Leituras do testador** (o gerente/usuario pode mudar):
- O Kenney Nature Kit **nao esta importado** em `game/assets` (so `art/vendor/kenney3d/nature-kit/*.glb`, CRUS: `metallic 1`, `roughness 1`, cores vivas). Entra por um pipeline proprio, igual ao da Quaternius: `art/blender/natureza_kenney.py` -> `game/assets/natureza_kenney/<nome>.glb` + `manifest.json`. A pasta e o manifesto da Quaternius (`assets/natureza`) nao mudam.
- **Id de modelo** = nome do arquivo sem `.glb` (`rock_largeA`, `statue_column`, `Rock_1`). Quaternius e Kenney nao colidem de nome. `DecorationBuilder.model_mesh(id, library)` passa a achar os dois (o teste travado `test_assets_com_etiquetas_e_regras_por_tipo` chama `model_mesh` em cada `assets` das regras).
- "Cobertura" usa a **pegada** do modelo = caixa local da malha cozida (`TerrainBuilder.bake`), girada e escalada como o jogo (`DecorationBuilder.item_transform`). Vale para arvore tambem (copa conta), igual ao `test_nada_por_cima_de_ponto_andavel` travado.
- Cristal violeta e junco da agua ficam procedurais (detalhe pequeno / decoracao de rio, fora do escopo "obstaculo"); `ruina_coluna`, `ruina_arco`, `ilha_pedra`, `muro_pedra_baixo`, `piso_liso`, `piso_fundo` saem do mundo aberto (os modulos podem ficar na biblioteca: o layout de exemplo da D-107 usa).
- Orcamento: nada afrouxado. Com ~20 modelos, `Arena3D` <= 48 draws (sombra conta em dobro) exige poucas superficies por modelo (<= 3, juntar materiais no pipeline) e sombra so onde compensa (`BLOCKER_SHADOWS` hoje liga em todos).

## Testes

| Arquivo | O que prova | Hoje |
| --- | --- | --- |
| `tests/kiting/test_obstaculos_modelos.gd` | Dados (mapeamento tipo -> modelos, ruinas decorativas, etiqueta `ponte`); gerador por semente (nada procedural, variedade, pegadas fora do andavel, cobertura da area bloqueada, altura do chao, travessias); modo (so MultiMesh de modelos baixados, um por modelo, orcamento em 3 sementes, camera). | 7 vermelhos, 5 guardas verdes |
| `tests/visual/test_estilo_b_obstaculos.gd` | Pipeline e manifesto do Kenney (licenca, recolor ao luar, fosco sem metal, emissao so em estatuas e pequena) e cena sem brilho fora de runas/cristais. | vermelho |
| `tests/_support/obstaculos.gd` | Apoio (nao e teste): listas permitidas por tipo, pegada, mundo por semente. | — |

Rodar: `.\scripts\test.ps1 -Filter obstaculos`.

## 1. Dados (`res://data/terreno/semantico/kiting.tres`, `SemanticMapRules`)

- `blocker_models` (ja existe): para cada chave `rocha`, `ruina`, `bosque`, `borda_rocha`, `borda_floresta`, `canteiro`, uma lista `PackedStringArray` de >= 3 ids **diferentes**, todos baixados (arquivo `.glb` + entrada no manifesto da pasta), nenhum modulo da biblioteca.
- **Novos**: `bridge_models: PackedStringArray` e `ford_models: PackedStringArray` (>= 3 ids cada). `bridge_model`/`ford_model` (um id so) saem (vazios ou removidos).
- Ids permitidos por tipo (regex, D-119):

| Tipo | Quaternius | Kenney |
| --- | --- | --- |
| `rocha` | `Rock_<n>`, `Rock_Moss_<n>` | `rock_large?`, `rock_tall?`, `stone_*` |
| `ruina` | — | `statue_column`, `statue_columnDamaged`, `statue_obelisk`, `statue_block`, `stone_*` |
| `bosque`, `borda_floresta` | `CommonTree_<n>`, `PineTree_<n>`, `BirchTree_<n>`, `Bush_<n>`, `BushBerries_<n>`, `TreeStump*` | `tree_*`, `plant_bush*`, `stump_*` |
| `borda_rocha` | — | `cliff_*` |
| `canteiro` (cama baixa do inicio) | rochas, arbustos, plantas, flores, grama, toco | `stone_small*`, `rock_small*`, `plant_*`, `stump_*`, `grass*` |
| ponte (`bridge_models`) | — | `bridge_stone*`, `bridge_wood*` |
| vau (`ford_models`) | — | `path_stone*`, `stone_smallFlat?` |

- Regra de decoracao `ruinas` (`world_rules`): `assets` so `statue_*`/`stone_*` baixados, >= 3 ids diferentes (troca `ruina_coluna`/`ruina_arco`).
- Os ids de `bridge_models` e `ford_models` entram em `assets` como `AssetModule` com a etiqueta `ponte` (os testes travados de decoracao isentam esses ids de "nada em ponto andavel").
- Cada id dos dados: `DecorationBuilder.model_mesh(id, library)` devolve `ArrayMesh` com superficie.

## 2. Pipeline e assets do Kenney (`art/blender/natureza_kenney.py`)

`game/assets/natureza_kenney/manifest.json`: `look: "luar"`, `license` com "CC0" e "Kenney", `source_dir: "art/vendor/kenney3d/nature-kit"`, `models` com >= 18 entradas `{name, file: "<name>.glb", kind, tris, height, colors: [{material, original, final}]}` (mesmo formato do manifesto da Quaternius). Cada modelo: arquivo e origem existem, <= 2000 triangulos, <= 3 materiais. Todo id do Kenney usado nos dados esta no manifesto e importado.

**Estilo B (recolor ao luar, reusa as regras do `test_natureza_recolorida_ao_luar` da D-104)**, auditado no manifesto e no `.glb` (albedo do `.glb` a <= 0,03 do `final`; um `final` por material):
- Folhagem (material `leaf*`, `grass*`, `plant*`, `bush*`): valor x [0,45; 0,70] do original e matiz em [0,40; 0,58] (azul-petroleo).
- Pedra (`stone*`, `dirt`, `rock*`): cinza-azulado escuro perto da `pedra_bloco` (#3a4656): matiz [0,5; 0,72], V [0,18; 0,5], saturacao <= 0,35. >= 10 materiais de pedra auditados.
- Resto (madeira etc.): V <= 0,5, saturacao <= 0,45, longe do vermelho do time inimigo.
- Fosco: `metallic` <= 0,15, `roughness` >= 0,6 (o kit vem com 1 e 1).
- Emissao: so nas estatuas (`statue_*`), area emissiva <= 10 % do modelo, familia `agua_base` (runa ciano pequena; pode ser zero). No jogo (`Arena3D` + `Decoracao3D`): area emissiva <= 3,5 %, so runa ciano, cristal violeta ou flor rosa.

## 3. Gerador (`generate_world`, sementes 7001..7004 nos testes de geometria, 7001..7006 na variedade)

- Itens de `blockers` e de `items` com etiqueta `rule` `ponte`/`vau` so com ids baixados da lista do tipo (a etiqueta dos blocos e a chave de `blocker_models`; as das travessias, `ponte` e `vau`). Nada de modulo da biblioteca, nem dos ids procedurais acima. Decoracao do mundo: baixada, ou so `cristal_violeta`/`junco`.
- **Variedade** (6 sementes): modelos diferentes desenhados >= 3 em `rocha`, `ruina`, `bosque`, `borda_rocha`, `ponte`, `vau`; >= 2 em `borda_floresta`, `canteiro`. Em `rocha`, `ruina`, `bosque`, `borda_rocha`, `vau` (>= 12 itens): escala max/min >= 1,3 e giros em >= 6 faixas de 30 graus. Em `rocha`, `ruina`, `bosque`, `borda_rocha`: nenhum modelo passa de 70 % dos itens. (Hoje o `vau` usa escala fixa 0,45.)
- **Pegada fora do andavel**: nenhum ponto andavel (grade de 0,5 m) dentro da pegada encolhida 0,3 m, para blocos e itens da regra `ruinas`. Pontes e vaus ficam de fora (estao sobre as celulas andaveis do cruzamento).
- **Cobertura**: para cada obstaculo de `obstacles` (>= 10 medidos por semente), das celulas nao andaveis (grade de 1 m, ate 0,85 do raio) >= 70 % estao sob a pegada de algum modelo (bloco ou item baixado com >= 0,6 m de altura, fora pontes/vaus); media da semente >= 85 %.
- **Chao do terreno**: `|y do item - get_ground_height(x, z)|` <= 0,6 m (0,8 m nas travessias). Vale em terreno irregular (D-117).
- **Travessias**: cada `crossings` tem modelos da sua etiqueta a ate `largura/2 + 1,5 m` do eixo, sem vao > 3 m (ponte) ou > 2,2 m (vau) ao longo do eixo, inclusive nas pontas.

## 4. Modo (`Arena3D`, `Decoracao3D`, sementes 1001, 7001, 7002)

- `Arena3D` sem `MeshInstance3D`: so `MultiMeshInstance3D`, **um por modelo** (meta `modelo` unica), todos baixados; >= 6 modelos diferentes no inicio. `Decoracao3D`: um por modelo, nenhum id procedural da D-104.
- Orcamento (os de `test_mundo_aberto_jogo`, nada afrouxado): `Arena3D` <= 150 nos, <= 48 draws, <= 120.000 triangulos; `Decoracao3D` <= 64 nos, <= 40 MultiMesh, <= 48 draws, <= 150.000 triangulos. Perf (passo manual do gerente): `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15` => PERF OK.
- Camera (D-103): de pontos andaveis da janela de 40 m, o raio de 8 m para o lado da camera (+X/+Z) bate em `Arena3D` + `Decoracao3D` em <= 2 % dos pontos (altas so longe desse lado).

## Testes travados ajustados (D-119)

Nenhum teste travado precisou mudar de regra: o que a D-115 ja tirou (muros/ilhas do layout) continua fora, e as isencoes de ponte/vau dos testes travados de decoracao funcionam pela etiqueta `ponte` dos dados (secao 1). Guardas que ja passam hoje e **precisam continuar verdes** depois da troca: `test_pegada_dos_modelos_nunca_em_ponto_andavel`, `test_modelos_no_chao_do_terreno`, `test_pontes_e_vaus_cobrem_a_travessia_com_modelos`, `test_orcamento_com_os_modelos_baixados_em_varias_sementes`, `test_estruturas_altas_nao_tapam_a_visao_da_camera`.

Pontos de atencao para o implementador (podem exigir ajuste de teste travado, que **so o testador faz**; avisar o gerente):
- `test_decoracao_kiting.test_quantidade_e_variedade...` exige >= 8 props da biblioteca (tag `decoracao`/`luz`) na janela de 40 m; com `ruina_coluna`/`ruina_arco` fora sobram cristais e juncos.
- `test_mapa_kiting.test_nada_por_cima_de_ponto_andavel` e `test_bloqueio_visivel_onde_nao_se_anda` valem para os modelos novos (copa de arvore sobre ponto andavel; celula bloqueada precisa de algo com topo >= 0,45 m a ate 0,75 m).
