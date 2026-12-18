# Contrato: vegetação realista do mundo aberto (D-152)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes. Decisões: **D-152**, D-119 (obstáculos com modelos baixados, MultiMesh por modelo, pegadas fora do andável, cobertura, nada tapa a heroína, limites de draws/triângulos), D-149/D-151 (chão fotográfico do Poly Haven), D-125 (estilo A: nada brilha, dia e noite só na luz), D-117 (vegetação por regras de terreno, relevo), D-107 (regras semânticas e etiquetas), D-129 (blocos montados no carregamento, materiais pré-aquecidos), D-123 (MultiMesh estática sem interpolação física), D-084/D-101/D-103 (natureza no Kiting e visível na câmera), D-002 (performance).

Pedido do usuário: "todos os assets devem ser mais realistas... você pode decidir qual asset deve usar, mas analise qual combina com o estilo do jogo atualmente". Esta frente é só a **vegetação**; pedras/penhascos são da D-154 e pontes/vaus/ruínas da D-153.

## Testes

| Arquivo | O que prova | Hoje (`42c5a36` + este branch) |
| --- | --- | --- |
| `tests/arte/test_vegetacao_d152.gd` (GUT) | Pipeline e manifesto (origem, licença, campos), variedade e origens por tipo, créditos, orçamento por modelo na malha do jogo, materiais com textura fotográfica, alfa das cartas, dados do mundo (`kiting.tres`) só com vegetação realista. | 7 vermelhos |
| `tests/kiting/test_vegetacao_mundo_d152.gd` (GUT) | Cena (sementes 1001 e 7001): nenhum modelo de vegetação low-poly montado; vegetação realista presente (bosques, decoração, grama densa, árvores); sub-orçamento de triângulos e draws da vegetação em 3 paradas; totais travados na 1001; sombra só em árvores e tocos; MultiMesh sem interpolação. | 3 vermelhos |
| `tests/_support/vegetacao_d152.gd` | Apoio (não é teste): manifesto, tipos, tetos, medida do albedo (detalhe, cor, alfa), listas do mundo. | - |

Rodar: `.\scripts\test.ps1 -Filter d152`.

## Escolha dos assets e da técnica (decisão do testador, refinável pelo usuário)

O chão agora é fotográfico (D-149/D-151) e a câmera é isométrica alta, a ~20 m: o que dá "realismo" a essa distância é a **textura** (foto de folha, casca, grama) e o **recorte** das folhas, não a densidade de malha. Os modelos do Poly Haven têm de 3 mil a 1 milhão de triângulos; o mundo desenha ~670 arbustos no `Arena3D` e ~60 árvores, ~100 tufos de grama e ~80 plantas no `Decoracao3D` nos blocos ativos (medido no `42c5a36`, semente 1001). Os limites travados (Arena3D 120 mil e Decoracao3D 150 mil triângulos, 64 e 48 draws na tela) **já estão quase cheios** com a vegetação low-poly (Arena3D 88–119 mil, Decoracao3D 113–150 mil). Um arbusto de 1,5–3 mil triângulos daria 1–2 milhões só de arbustos. Por isso a técnica é a de jogo: **cartas com alfa recortado** com a cor/normal assadas do modelo original, e malha reduzida com normal assada só nos tocos/troncos (poucas instâncias).

| Tipo (`kind`) | Origem (`art/vendor/polyhaven/...`) | Técnica (`technique`) | Teto de tris | Superfícies |
| --- | --- | --- | --- | --- |
| `arvore` (≥ 2) | copa assada de `models/pine_sapling_small` e de `models/fir_sapling` (cada uma em ≥ 1 árvore); tronco com casca `bark_brown_02` ou `knotted_pine_bark` (≥ 1) | `tronco_e_copa` | 700 | ≤ 2 (tronco opaco + copa recortada) |
| `arbusto` (≥ 2) | `models/shrub_03` e `models/shrub_04` (os dois usados) | `cartas` | 96 | 1 |
| `grama` (≥ 2) | atlas assado de `models/grass_medium_02` (o original tem ~1 milhão de tris: só fonte) | `cartas` | 32 | 1 |
| `junco` (≥ 1) | atlas de `models/grass_medium_02` (tufo alto, perto da água) | `cartas` | 32 | 1 |
| `flor` (≥ 1) | erva baixa de clareira: `models/shrub_sorrel_01`, `weed_plant_02` ou `nettle_plant` | `cartas` | 96 | 1 |
| `planta` (≥ 2) | `models/fern_02` (samambaia, obrigatória) e outra de `nettle_plant`/`weed_plant_02`/`shrub_sorrel_01` | `cartas` | 160 | 1 |
| `toco` (≥ 2) | ≥ 2 de `models/tree_stump_01`, `tree_stump_02`, `dead_tree_trunk_02`, `pine_roots` (`moss_wood` opcional) | `malha_reduzida` com normal assada | 400 | 1 |

- **"flor"** continua como etiqueta de colocação (D-107/D-117: travados de `test_mapa_semantico` e `test_relevo` medem flores em clareiras planas): agora é a erva baixa de clareira realista, não flor de desenho.
- **Juncos** (`juncos_rio`, perto da água) deixam `plant_flatTall`/`grass_leafsLarge` (Kenney) e viram cartas de grama alta; modelo próprio (kind `junco`, etiqueta `junco`), separado da grama, para não misturar as estatísticas de colocação.
- Ids com prefixo **`veg_`** (sugestão: `veg_pinheiro_a`, `veg_abeto_a`, `veg_arbusto_a/b`, `veg_grama_a/b`, `veg_junco`, `veg_azedinha`, `veg_samambaia`, `veg_urtiga`, `veg_toco_a/b`, `veg_tronco_caido`); nomes livres desde que tenham o prefixo e o tipo certo no manifesto.
- Tetos maiores pedem decisão (do usuário ou do gerente) junto com os limites travados de cena.

## Pipeline (assets são código)

- `art/blender/vegetacao_realista.py` (Blender 5.2 headless, `--factory-startup`; sugerido `scripts/vegetacao.ps1`, ASCII). Lê os glTF 1K de `art/vendor/polyhaven/models/<id>/` (os arquivos vêm com `_` no fim da extensão — `*.gltf_`, `*.bin_`, `*.jpg_` — para o Godot não importar o vendor: o pipeline copia/renomeia numa pasta temporária) e as texturas de casca/musgo. O texto do script cita cada origem do manifesto (o teste confere).
- **Cartas**: assar (bake do Cycles, ou render ortográfico com alfa) cor, normal e (opcional) rugosidade do original em atlas com alfa, com mipmaps; montar quads cruzados/em leque com as UVs do atlas; normais das cartas puxadas para fora (aparência de volume) se ajudar. **Tronco**: cilindro afinado de poucos lados com a casca fotográfica e normal da casca. **Malha reduzida**: decimate + bake da normal do original (`normal_baked: true` quando a malha cai para menos da metade).
- Exporta `game/assets/vegetacao_realista/<id>.glb` (texturas embutidas ou ao lado), `manifest.json`, `CREDITOS.md`; uma linha/seção "vegetacao_realista" em `game/assets/CREDITOS.md`.
- Determinístico (sem `random` sem semente). O `.blend` é só saída opcional.

### `res://assets/vegetacao_realista/manifest.json`

```json
{ "script": "art/blender/vegetacao_realista.py", "look": "realista", "source_dir": "art/vendor/polyhaven",
  "license": "CC0 (Poly Haven)", "blender": "5.2...",
  "models": [ { "name": "veg_arbusto_a", "file": "veg_arbusto_a.glb", "kind": "arbusto", "technique": "cartas",
               "sources": ["shrub_03"], "authors": ["Rico Cilliers"], "source_tris": 17000, "tris": 64,
               "surfaces": 1, "height": 1.2, "budget": 96, "normal_baked": false } ] }
```

Regras (`test_pipeline_e_manifesto_com_origem_e_licenca`, `test_orcamento_por_modelo_na_malha_do_jogo`): `tris` ≤ `budget` ≤ teto do tipo; `source_tris` ≥ `tris`; `tris` e `surfaces` batem com a malha que o jogo cozinha (`DecorationBuilder.model_mesh`, ±2%); `height` = altura da AABB (±5%); base em y ≥ −0,1; `sources` só das pastas da tabela, com `LICENSE.txt` CC0; créditos com `polyhaven.com/a/<id>` e os autores do `LICENSE.txt` de cada origem.

## Materiais (`test_materiais_com_texturas_fotograficas`, `test_alfa_correto_nas_cartas`)

Cada superfície (na malha cozida do jogo):
- `StandardMaterial3D`/`ORMMaterial3D` (os testes de cor travados — `Deco.effective_color` — amostram `albedo_texture` pelas UVs; `ShaderMaterial` não passa aqui).
- `albedo_texture` com mipmaps; nos texels opacos (α ≥ 0,5, imagem reduzida a 128 px de largura, × `albedo_color`): ≥ 200 texels; **detalhe fotográfico**: desvio da luma ≥ 0,035 e mediana do passa-alta (luma − média dos 4 vizinhos opacos) ≥ 0,006 — cor lisa dá 0; `albedo_color.v` ≥ 0,35 (a tinta só gradua a foto).
- **Cor natural** casando com o chão (D-149: luma 0,20–0,36, saturação 0,12–0,38): luma média 0,05–0,45; saturação da cor média ≤ 0,5 (≤ 0,45 nas cartas de folhagem); folhagem (superfície recortada) com matiz 0,10–0,45 (oliva a verde); nada ciano/violeta saturado.
- `normal_enabled` com `normal_texture` (foto ou assada); fosco: `roughness` ≥ 0,6, `metallic` ≤ 0,15; sem emissão.
- **Alfa**: nunca por mistura (`TRANSPARENCY_ALPHA`/`DEPTH_PRE_PASS`); cartas com `TRANSPARENCY_ALPHA_SCISSOR` (limiar 0,2–0,8) ou `ALPHA_HASH`, `CULL_DISABLED` (duas faces), atlas com canal alfa e ≥ 10% de texels transparentes (α < 0,1) e ≥ 10% opacos (α > 0,9); superfícies opacas com `TRANSPARENCY_DISABLED`. Tipos de carta têm ≥ 1 superfície recortada; árvore com 2 superfícies = 1 opaca (tronco) + 1 recortada (copa); toco sem carta.

## Dados do mundo (`test_dados_do_mundo_usam_a_vegetacao_realista`)

Em `res://data/terreno/semantico/kiting.tres`, nas listas que o gerador do mundo usa (`rules` + `world_rules` + `blocker_models`), ignorando módulos procedurais da biblioteca (o gerador já os descarta, D-119):
- nenhum id de vegetação low-poly: Quaternius com kind `arvore`/`arbusto`/`grama`/`flor`/`planta` (`CommonTree_*`, `PineTree_*`, `Bush_*`, `Grass*`, `Flowers`, `Plant_*`, `TreeStump_Moss`, `WoodLog`...) e Kenney com kind `arbusto`/`toco`/`planta` (`plant_bush*`, `stump_oldTall`, `grass_leafsLarge`, `plant_flatTall`);
- todo asset com etiqueta de vegetação (`arvore`, `arbusto`, `grama`, `junco`, `flor`, `planta`, `toco`) está no manifesto novo, e cada id do manifesto usado tem um `AssetModule` com a etiqueta do seu `kind`;
- os 7 tipos aparecem no mundo; ≥ 2 árvores realistas diferentes;
- `blocker_models.bosque` (≥ 3 modelos) e `borda_floresta` (≥ 2) só com vegetação realista; `canteiro` com ≥ 2 modelos realistas (as pedras do canteiro ficam com a D-154);
- `cast_shadow` só em AssetModule de árvore ou toco.

As pedras que estão em regras de plantas (`Rock_Moss_2`, `Rock_1`, `Rock_5` em `plantas_ilha`, `plantas_rocha`, `pedras_laje`, `canteiro`) não são desta frente.

## Cena (`test_vegetacao_mundo_d152.gd`, sementes 1001 e 7001)

- Nenhuma MultiMesh de vegetação low-poly no `Arena3D`/`Decoracao3D` (todos os blocos montados, visíveis ou não).
- No início (blocos ativos): ≥ 100 instâncias realistas no `Arena3D` e ≥ 100 no `Decoracao3D`, ≥ 120 tufos de grama (cartas baratas: grama mais densa que os ~90–100 tufos de 192 tris de hoje) e ≥ 15 árvores.
- **Orçamento** em 3 paradas (início e dois pontos andáveis a ~80 m, como `test_mundo_aberto_jogo`), só a vegetação realista visível: `Arena3D` ≤ 40 mil triângulos e ≤ 6 draws na tela; `Decoracao3D` ≤ 80 mil triângulos e ≤ 24 draws (sombra conta em dobro). Medido no `42c5a36` com a low-poly: Arena3D 38–58 mil / ≤ 5 draws; Decoracao3D 103–135 mil / ≤ 24 draws. Na semente 1001 os totais travados também (Arena3D ≤ 120 mil / 64 draws; Decoracao3D ≤ 150 mil / 48). O que a vegetação economiza sobra para as rochas da D-154.
- Sombra (`cast_shadow`) só em MultiMesh de árvore/toco; MultiMesh sem interpolação física (D-123).

## Continua valendo (testes travados, sem mudança de limite)

- D-119 `test_obstaculos_modelos.gd`: ≥ 3 modelos por tipo, variedade de escala/giro, pegadas fora do chão andável, cobertura da área bloqueada (≥ 70% cada, 85% média) — arbustos de cartas precisam de AABB que cubra a célula bloqueada (escala no gerador) —, nada alto do lado da câmera, no chão, um MultiMesh por modelo e bloco, ≤ 64/48 draws e 120/150 mil triângulos.
- D-101/D-103 `test_decoracao_kiting.gd`: ≥ 60 instâncias de natureza, ≥ 8 modelos, tipos `arvore`, `arbusto`, `pedra`, `grama`, `flor`, nada em ponto andável, sem colisão, não tapa a câmera, legível (luma ≤ 0,8, saturação ≤ 0,85, longe do vermelho), natureza visível na câmera de vários pontos.
- D-107/D-117 `test_mapa_semantico.gd`, `test_relevo.gd`: etiquetas, árvores longe da rota e nos vales, flores em clareiras planas, juncos perto da água; todo asset achado por `DecorationBuilder.model_mesh`.
- D-125/D-119 `test_estilo_a_obstaculos.gd`, `test_estilo_b_kiting.gd`: nada emissivo, nada ciano/violeta saturado, nenhum material `terreno_*`; orçamento estrutural.
- D-129/D-123: materiais novos no pré-aquecimento (`test_preaquecimento.gd`), blocos montados no carregamento, MultiMesh sem interpolação; `test_mundo_aberto_jogo.gd`.

## Testes antigos alterados (apoio e um teste travado)

- `tests/_support/decoracao.gd`: `nature_models()` passa a juntar o manifesto da Quaternius **e** o da vegetação realista (mesmos campos `name`/`kind`). Sem isso, `test_decoracao_kiting`, `test_mapa_semantico` e `test_estilo_b_kiting` contariam a vegetação nova como "não natureza" e exigiriam os modelos low-poly que a D-152 tira do mundo. Novo `veg_manifest()`.
- `tests/_support/obstaculos.gd`: `source_of`/`path_of` reconhecem `"vegetacao"` (`res://assets/vegetacao_realista/`); `vendor_exists` aceita um modelo realista cujas `sources` são pastas do Poly Haven já baixadas; `ALLOWED` de `bosque`, `borda_floresta` e `canteiro` aceita ids `veg_*`. Sem isso, `test_obstaculos_modelos` (D-119: "só modelos baixados de art/vendor, Kenney ou Quaternius") reprovaria a vegetação nova, que também vem de um pacote já baixado (Poly Haven, CC0). Nada muda para os ids antigos.
- `tests/visual/test_estilo_a_obstaculos.gd::_used_ids`: ganha a chave `"vegetacao"` (antes daria erro de chave com a origem nova). A paleta lisa do estilo A (`manifest_problems_a`) continua só para Kenney/Quaternius; a cor da vegetação realista vem da foto e é auditada aqui (`test_materiais_com_texturas_fotograficas`).

Nenhum limite travado mudou. O menu (`src/ui/menu_fundo.gd`) ainda usa a natureza da Quaternius: fora desta frente (fica para o gerente decidir se entra).

## Performance (D-002)

- MultiMesh por modelo (D-119), 1 superfície por modelo (2 na árvore), sombra só nas árvores/tocos, alfa recortado (sem ordenação nem overdraw de mistura), texturas com mipmaps e compressão, materiais no pré-aquecimento.
- Dentro de `scripts/perf-budget.json`:
  `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn`
  `.\scripts\perf.ps1 -Name blocos_d129 -Scene res://tests/perf/perf_blocos_d129.tscn`
  `.\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn`
- Atlas: 1K por modelo basta (cor+normal+rugosidade); o overdraw de cartas recortadas é o custo a vigiar no perf (copas grandes na frente da câmera).

## Observação para o gerente

Na semente 7001, parada a ~80 m em (74,6; 24), o `Arena3D` do `42c5a36` já desenha 66 draws na tela (> 64), por causa das rochas; o travado `test_mundo_aberto_jogo` só mede a 1001. Por isso o teste novo confere os totais travados só na 1001. A vegetação realista não piora (sub-orçamento de draws próprio).

## Teste visual (D-128)

Depois de verde: `shot.ps1` do mundo aberto (início, bosque, beira de rio) de dia e de noite; conferir folhas recortadas sem cintilar, sem borda de carta visível, cores que casam com o chão fotográfico, árvores com casca e copa de verdade, grama densa, unidades e marcadores legíveis. Fechar o jogo depois.
