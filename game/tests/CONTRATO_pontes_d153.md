# Contrato: pontes, vaus e ruinas realistas (D-153)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-153** (pedido do usuario em 2026-12-18: "todos os assets devem ser mais realistas... analise qual combina com o estilo do jogo atualmente"), D-119 + complemento (modelos do mundo aberto, MultiMesh por modelo, orcamento travado), D-151 (shader das rochas; Defense Wall 02 nas ruinas), D-149 (chao fotografico), D-125 (estilo A, dia e noite so na luz), D-117/D-129 (relevo; blocos montados no carregamento), D-103 (nada tapa a heroina), D-002 (performance). Fora daqui: vegetacao (D-152) e rochas naturais/penhascos (D-154).

Rodar: `.\scripts\test.ps1 -Filter pontes_d153` (e `-Filter obstaculos` para os ajustes da D-119).

## Leituras do testador (o gerente/usuario pode mudar)

- **Pacote novo gerado por script** (assets sao codigo): `art/blender/estruturas.py` -> `game/assets/estruturas/<id>.glb` + `manifest.json`. Nada de retexturizar os `.glb` do Kenney: as pecas lisas (`bridge_*`, `path_stone*`, `stone_smallFlat*`, `statue_*`) **saem do mundo** (podem continuar importadas em `assets/natureza_kenney`).
- **Ids** (o gerador ja entende `_side_`/`_center_` como familia, `_bridge_families`):
  - pontes: `ponte_center_<familia>` e `ponte_side_<familia>`; familias sugeridas `madeira` (Old Planks 02), `tabuas` (Brown Planks 05) e `pedra` (Mossy Stone Wall). Moss Wood pode entrar nas vigas/postes.
  - vaus: `vau_<varredura>[_n]` (ex.: `vau_stone_01`, `vau_namaqualand_a`, `vau_rock_07`, `vau_rock_09`).
  - ruinas: `ruina_lavrada_coluna`, `ruina_lavrada_coluna_quebrada`, `ruina_lavrada_obelisco`, `ruina_lavrada_muro`, `ruina_lavrada_bloco` (o prefixo evita os ids procedurais proibidos `ruina_coluna`/`ruina_arco`).
- **Tabuas atravessadas** (perpendiculares a travessia, como numa ponte de madeira real), com vao entre elas (pecas soltas na malha), vigas por baixo ao longo da travessia e guarda-corpo de madeira nas duas bordas, tambem nas pecas do meio.
- **Ruinas**: pedra lavrada pelo shader das rochas da D-151 (grupo `ruina`, Defense Wall 02 dominante) **ou** um material com a Defense Wall 02 ligada. Os materiais das ruinas no `.glb` tem "stone" no nome, para os testes da D-151 (`Obs.family`) as contarem como pedra. Cor e detalhe das ruinas ficam com os testes da D-151.
- **Texturas**: as fotos sao copiadas de `art/vendor/polyhaven/` (arquivos `*.jpg_`) para `game/assets/texturas/estruturas/` como `.jpg` importados pelo Godot (mipmaps, VRAM, normal como normal map); os materiais referenciam essas texturas (nao copias embutidas no `.glb`), para o teste saber que foto esta em cada superficie e para compartilhar memoria.
- Cor: media da foto (sRGB) x `albedo_color` do material, antes da luz.

## 1. Pacote e manifesto (`res://assets/estruturas/manifest.json`)

- `script: "art/blender/estruturas.py"` (arquivo existe), `look: "clareira"`, `license` com "CC0" e "Poly Haven".
- `models`: `{name, file: "<name>.glb", kind: "ponte"|"vau"|"ruina", tris, height, textures: [ids de textura], source: [arquivos em art/vendor/polyhaven]}`. `source` nao vazio e todo arquivo existe (origem ja baixada; `Obs.vendor_exists`).
- Ids no padrao acima; `DecorationBuilder.model_mesh(id, library)` acha o modelo (`MODEL_DIRS` com `res://assets/estruturas`).
- Triangulos (malha cozida): ponte 150-900, vau 120-400, ruina 120-360 (mais detalhe que o Kenney, 16-152, mas com ~430 ruinas por mundo). <= 3 superficies por modelo.
- >= 3 modelos de cada tipo; as cinco ruinas acima existem.

## 2. Texturas e credito (`res://assets/texturas/estruturas/`)

- Superficies: `<id>_diff_2k.jpg`, `<id>_nor_gl_2k.jpg`, `<id>_rough_2k.jpg` para cada uma usada entre `old_planks_02`, `brown_planks_05`, `mossy_stone_wall`, `moss_wood`; as tres primeiras sao obrigatorias.
- Varreduras: `<scan>_diff_1k.jpg`, `<scan>_nor_gl_1k.jpg`, `<scan>_arm_1k.jpg` (rugosidade no canal verde) para cada varredura usada.
- Importacao (`Tex.import_problems` da D-151): importer `texture`, mipmaps, compressao 2 (VRAM) ou 4 (Basis), normal com `compress/normal_map=1`, largura 1024-2048.
- `CREDITOS.md` da pasta com nome, autor(es), `polyhaven.com/a/<id>` e "CC0" de cada uma; `assets/CREDITOS.md` cita os nomes.

## 3. Dados (`res://data/terreno/semantico/kiting.tres`)

- `bridge_models`: so pecas `ponte_center_*`/`ponte_side_*` do pacote; cada familia com as duas pecas; >= 1 familia com cada textura de tabuas (Old Planks 02 e Brown Planks 05) e >= 1 de pedra (Mossy Stone Wall). Gerador pode sortear a familia como hoje.
- `ford_models`: >= 3 pedras `vau_*` do pacote, de >= 3 varreduras diferentes.
- `blocker_models["ruina"]` e a regra `ruinas` de `world_rules`: >= 3 ruinas lavradas cada; nenhuma `statue_*`. `stone_*` do Kenney pode continuar misturado nas ruinas.
- Nenhuma peca lisa do Kenney (`bridge_*`, `path_stone*`, `stone_smallFlat*`, `rock_smallFlat*`) nas travessias.
- `AssetModule`: pontes e vaus com etiqueta `ponte` (o teste travado da D-119 e o `test_decoracao_kiting` dependem disso); ruinas lavradas com etiqueta `ruina`.

## 4. Geometria (malha cozida, eixo local X = ao longo da travessia, Z = largura)

Pontes (todas as pecas):
- Encaixe do gerador inalterado (`DECK_TILE` 2 m, `BRIDGE_WIDTH` 6 m, `BRIDGE_DECK_TOP` 0,4 m): comprimento X 1,85-2,3 m, largura Z 5,8-6,6 m.
- Faixa de passagem `|z| <= 2,3`: topo = 0,4 +- 0,05 m (tabuleiro livre, nada acima dele).
- Bordas `|z| >= 2,5`: guarda-corpo de madeira 0,7-0,95 m acima do tabuleiro (pedra: mureta 0,4-0,95 m), nos **dois** lados; nada acima de tabuleiro + 0,95 m (abaixo da altura de visao da heroina, `VIS_H` = 1 m do teste da camera da D-119).

Pontes de madeira: >= 5 tabuas soltas por peca (>= 4 m em Z, <= 0,45 m em X, topo no tabuleiro) e >= 2 vigas (>= 1,6 m em X, abaixo do tabuleiro).

Vaus: origem numa das varreduras (`source` em `art/vendor/polyhaven/models/<scan>/`) com a textura da propria varredura; topo 0,12-0,45 m acima da base; pegada com lado menor >= 0,5 m e maior <= 1,8 m; topo irregular: das faces viradas para cima nos 60 % de cima, no maximo 50 % da area em plano horizontal (normal y >= 0,98; as lajes do Kenney dao 94-100 %).

Ruinas: altura <= 3,2 m; materiais de pedra (nome com "stone" ou o shader das rochas). Coluna >= 1,8 m com base mais larga que o fuste (raio >= 1,1x); coluna quebrada com fratura nos 20 % de cima (desvio da altura das faces viradas para cima >= 0,03 m e no maximo 50 % delas em plano horizontal; a `statue_columnDamaged` do Kenney da 100 %); obelisco que afina (raio no alto <= 0,75x o da base); muro com >= 6 blocos soltos.

## 5. Materiais no mundo (modo Kiting, sementes 1001 e 7002)

Para cada `MultiMeshInstance3D` com meta `modelo` do pacote (material da malha ou `material_override`):
- Pontes e vaus: `BaseMaterial3D` com `albedo_texture` de foto (sem cor lisa), `normal_enabled` + `normal_texture`, textura de rugosidade (ou ORM), `roughness` >= 0,6, `metallic` <= 0,15, sem emissao; liga os tres mapas das texturas do manifesto (pontes) ou da varredura (vaus).
- Ruinas: shader das rochas (`res://src/core/rocha_textura.gdshader`, sem EMISSION) ou a Defense Wall 02 ligada.
- Aparecem pontes, vaus e ruinas do pacote, e as duas texturas de tabuas em alguma ponte.

## 6. Foto, cor e escala

- Pontes e vaus (materiais do `.glb`): albedo e uma foto copiada (arquivo existe); detalhe da foto (desvio do passa-alta da luma a 128 px) >= 0,012.
- Cor media (foto x `albedo_color`): madeira luma 0,12-0,42 e saturacao <= 0,5; pedra (Mossy Stone Wall e varreduras) luma 0,15-0,45 e saturacao <= 0,3; com saturacao >= 0,15, matiz a >= 0,1 do vermelho do time inimigo e do dano (legibilidade D-101/D-119). Faixas na mesma escala do chao (D-149: luma media 0,20-0,36) e das rochas (D-151: 0,15-0,42).
- Sem esticar: com UV, a anisotropia do mapa UV -> mundo fica <= 2 em 95 % da area (85 % nas varreduras); tabuas/Moss Wood com 0,8-4 m por repeticao e Mossy Stone Wall com 1-6 m (mediana ponderada pela area, com `uv1_scale`). Com triplanar: `uv1_world_triplanar` e a mesma faixa de metros por repeticao.

## 7. Travessia e orcamento

- `generate_world` (sementes 7001-7004): cada ponte e feita so de pecas do pacote; as pecas cobrem >= 98 % do eixo de margem a margem e, de lado, toda a largura da travessia (folga 0,1 m). Colisao e area andavel continuam do gerador; o D-119 (`test_pontes_e_vaus_cobrem_a_travessia_com_modelos`, vao <= 3 m / 2,2 m) continua valendo.
- Modo (sementes 1001, 7001, 7002): triangulos das estruturas do pacote visiveis (Arena3D + Decoracao3D) <= 40.000. Os limites travados da D-119 (Arena3D <= 64 draws na tela e <= 120.000 triangulos; Decoracao3D <= 48 draws e <= 150.000) e do `scripts/perf-budget.json` nao mudam. Perf (passo manual do gerente): `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15`.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/arte/test_pontes_d153.gd` | Secoes 1-7 acima. |
| `tests/_support/estruturas_d153.gd` | Apoio (nao e teste): ids, caminhos, pecas soltas da malha, faixas de altura, relevo, esticamento do UV, texturas ligadas, foto e cor. |

## Testes travados ajustados (D-153)

- `tests/_support/obstaculos.gd` (apoio da D-119): `ALLOWED` de `ponte` passa de `bridge_*` para `ponte_(center|side)_*`, `vau` de `path_stone*`/`stone_smallFlat*`/`rock_smallFlat*` para `vau_*` e `ruina` de `statue_*`/`stone_*` para `ruina_lavrada_*`/`stone_*`; `source_of`/`path_of` aceitam o pacote `estruturas` (`res://assets/estruturas`) e `vendor_exists` aceita um modelo dele cuja `source` esta toda em `art/vendor/polyhaven`. Antes, as listas da D-119 so aceitavam as pecas lisas do Kenney, o que contradiz a D-153. Afeta `test_obstaculos_modelos` (dados, ruinas decorativas, nada procedural, travessias) sem mudar nenhum limite.
- `tests/kiting/test_obstaculos_modelos.gd::test_ruinas_decorativas_so_com_estatuas_baixadas`: so a mensagem (cita `ruina_lavrada_*`).
- `tests/visual/test_estilo_a_obstaculos.gd::test_todo_modelo_dos_dados_foi_importado`: exigia >= 14 modelos do Kenney nos dados; pontes, vaus e ruinas saem do Kenney (12 ids), entao conta Kenney + estruturas >= 14. `_used_ids` ganhou a chave `estruturas`.
- Revisados e **sem mudanca**: `test_rochas_textura_d151` (o `STONE_MODEL_RE` so deixa de achar `bridge_*_stone`/`path_stone`; as ruinas lavradas entram na amostragem dela pelo nome "stone" do material ou pelo shader das rochas), `test_decoracao_kiting` (pontes pela etiqueta `ponte`), `test_mundo_aberto`, `test_relevo`, `test_mapa_kiting`.

Pontos de atencao para o implementador:
- `test_estilo_a_obstaculos::test_manifesto_kenney_nas_cores_do_estilo_a` continua auditando o manifesto do Kenney inteiro (inclusive pecas que sairam do mundo); nao precisa reexportar o Kenney.
- A D-151 (outro branch) liga o shader das rochas aos modelos de pedra pelo `STONE_MODEL_RE`; as ruinas lavradas precisam receber esse shader na montagem (ou ter a Defense Wall 02 no proprio material) para as ruinas manterem a Defense Wall dominante.
- Os vaus ficam na agua rasa (`ford_max_depth` 0,3 m): a pedra pode afundar parte da base abaixo de y = 0 no `.glb` se precisar.
