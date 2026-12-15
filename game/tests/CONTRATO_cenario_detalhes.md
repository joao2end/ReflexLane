# Contrato: cenario com mais detalhes (D-101, corrigida pela D-103)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-103** (natureza so no Kiting e visivel na camera atual; laterais da estrada saem do Reflexo, que volta a ter so os trilhos), **D-101** (cenario com mais detalhes nos dois modos, MultiMesh, dentro do orcamento, nada bloqueia visao ou caminho), **D-084** (natureza do Ultimate Nature da Quaternius, CC0, FBX em `art/vendor/quaternius/nature/fbx`), D-002 (performance), D-013 (nada de LoL), D-019 (paleta/legibilidade), D-062/D-070/D-074 (terreno modular, mapa do Kiting), D-078 (nevoa), D-085/D-088/D-090/D-091/D-098 (estrada do Reflexo, faixas, trilhos, camera em perspectiva, nevoa so no horizonte). Regra do CLAUDE.md: **assets sao codigo** (modelo importado passa por script versionado).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/arte/test_natureza_pipeline.gd` | Manifesto do pipeline da natureza: script versionado + `.ps1` que o roda, origem em `art/vendor/quaternius/nature/`, licenca CC0, tipos (arvore, arbusto, pedra, grama, flor), cada `.glb` existe, carrega, cabe no orcamento do tipo e bate com o manifesto; `docs/arte.md` com a linha de orcamento. |
| `tests/kiting/test_decoracao_kiting.gd` | Camada `Decoracao3D` do Kiting: dados + gerador, geometria = `DecorationBuilder.build(dados)`, fora de `Arena3D`; quantidade/variedade; escala e giro variados, em pe e no chao; nada sobre ponto andavel; sem colisao; nao tapa a camera; orcamento; montada uma vez e deterministica; legibilidade; **D-103: natureza visivel na camera do jogo** em posicoes tipicas da heroina. |
| `tests/reflexo/test_estrada_sem_laterais.gd` | **D-103**: Reflexo com estrada sem `TerrenoDinamico/Laterais`, sem natureza em nenhum lugar do modo, sem props de decoracao no `TerrenoDinamico` (so os trilhos), sem `reflexo_laterais.json`. Substitui o antigo `test_laterais_estrada.gd` (removido). |
| `tests/_support/decoracao.gd` | Apoio (nao e teste): manifesto, instancias de MultiMesh, triangulos, draw calls, raios, regra de legibilidade. |

Rodar: `.\scripts\test.ps1 -Filter test_natureza_pipeline`, `-Filter test_decoracao_kiting`, `-Filter test_estrada_sem_laterais`. Os testes antigos (`test_mapa_kiting`, `test_nevoa_guerra`, `test_terreno_reflexo*`, `test_nevoa_estrada_d098`) continuam verdes.

## 1. Pipeline da natureza (assets sao codigo)

- Script versionado no repositorio (sugestao: `art/blender/natureza.py`, Blender headless) que importa os FBX escolhidos de `art/vendor/quaternius/nature/fbx/`, otimiza (decimate se passar do orcamento, junta malhas, normaliza escala em metros com a base em y = 0, pode dessaturar/recolorir materiais para a leitura) e exporta `.glb` em **`res://assets/natureza/<nome>.glb`** (com os `.import` do Godot). O texto do script contem `quaternius/nature` e `manifest`.
- Algum `scripts/*.ps1` roda o script (sugestao: `scripts/natureza.ps1`, ou um modo do `assets.ps1`); o texto do `.ps1` contem o nome do arquivo do script.
- Manifesto **`res://assets/natureza/manifest.json`**:
  ```json
  {"script": "art/blender/natureza.py", "source_dir": "art/vendor/quaternius/nature/fbx",
   "license": "CC0 (Quaternius, Ultimate Nature)",
   "models": [{"name": "CommonTree_3", "file": "CommonTree_3.glb", "kind": "arvore",
               "source": "art/vendor/quaternius/nature/fbx/CommonTree_3.fbx",
               "tris": 1584, "materials": 3, "height": 3.4, "budget": {"tris": 2000}}]}
  ```
  - `name` unico; `source` relativo a raiz, comecando por `art/vendor/quaternius/nature/`, `.fbx` existente.
  - `kind` em `arvore | arbusto | pedra | grama | flor | planta` (planta = troncos, plantas, cogumelos etc.).
  - **>= 12 modelos**, com todos os tipos `arvore, arbusto, pedra, grama, flor`, **>= 3 arvores** e **>= 2 pedras**.
- Orcamento de triangulos por tipo (o `.glb` real e o `tris`/`budget.tris` do manifesto): **arvore <= 2.000, arbusto <= 800, pedra <= 200, grama <= 300, flor <= 500, planta <= 800**. Materiais por modelo <= 4. Altura do `.glb` entre 0,05 e 7 m. `tris` do manifesto = triangulos do `.glb` (+-2%).
- `docs/arte.md` ganha na tabela de orcamentos a linha `Natureza (Ultimate Nature, D-101)` com esses limites (o texto `D-101` e `Natureza (Ultimate Nature` aparecem).

## 2. Kiting: camada de decoracao

### Dados
- **`res://data/terreno/decoracao/kiting_futurista.json`**, escrito por um gerador deterministico **`art/terreno/gerar_decoracao_kiting.py`** (o texto do gerador contem `kiting_futurista.json`; mesmo padrao do `gerar_kiting_futurista.py`; edite o script, nao o JSON):
  ```json
  {"id": "kiting_futurista", "layout": "kiting_futurista",
   "items": [{"m": "CommonTree_3", "x": -40.5, "z": 12.25, "y": 0.0, "rot": 37.0, "scale": 1.15}, ...]}
  ```
  `m` = nome de um modelo do manifesto da natureza **ou** id de um modulo da biblioteca `modulos.tres` com tag `decoracao`/`luz` e sem `natureza` (prop futurista: `deco_*`, `luz_*`, novos modulos Kenney). `x`, `z` (m, mundo), `y` opcional (padrao 0), `rot` (graus em Y, qualquer valor), `scale` (uniforme). >= 68 itens.
- Detalhes de chao (placas, fendas, luzes de piso) que ficam **dentro** do mapa jogavel entram como modulos de piso do layout (`Arena3D`, regras do `CONTRATO_mapa_kiting.md`), nao nesta camada.

### Construcao
- **`res://src/core/decoration_builder.gd`** (`DecorationBuilder`), `static func build(parent: Node3D, data: Dictionary, library: TerrainLibrary) -> Node3D`: uma `MultiMeshInstance3D` por modelo (ou por modelo e pedaco, se quiser culling por regiao), malha assada uma vez (como o `TerrainBuilder`), instancias no buffer. O id do modelo fica no nome do no ou na meta `"modelo"`.
- **Monte a MultiMesh pelo `buffer`** (como o `TerrainBuilder`): no headless o servidor de render "dummy" so guarda o buffer e os testes leem os transforms dele (`set_instance_transform` nao aparece).
- O modo Kiting monta **uma vez** no `_ready` um filho **`Decoracao3D`** (Node3D) com `DecorationBuilder.build` a partir dos dados. Os triangulos visiveis de `Decoracao3D` sao **exatamente** os de `DecorationBuilder.build(dados)`. `Decoracao3D` **nao fica dentro de `Arena3D`** (o `Arena3D` continua sendo so o layout).

### Regras verificadas
- **Quantidade**: >= **60** instancias de natureza (modelos do manifesto), >= **8** modelos de natureza distintos cobrindo `arvore, arbusto, pedra, grama, flor`; >= **8** props futuristas; >= **20** instancias com a origem a ate 10 m dos limites do mapa (ou dentro deles: aparecem durante o jogo).
- **Variacao**: escala max/min das instancias de natureza >= **1,3**; >= **8** giros distintos (arredondados a 5 graus); todas em pe (eixo Y . cima >= 0,98); origem com -0,2 <= y <= 2,5.
- **Nada no caminho**: a pegada XZ de cada instancia (caixa da malha transformada) que encosta no mapa nao cobre **nenhum ponto andavel** (`TerrainMap.is_walkable`, amostra de 0,25 m). Dentro do mapa so em ilhas/canteiros nao andaveis (celulas do layout que ja sao obstaculos com colisao na camada 2, regra do `CONTRATO_mapa_kiting.md`).
- **Sem colisao propria**: nenhum `CollisionObject3D` em `Decoracao3D` (o bloqueio vem das celulas do layout).
- **Visao**: de 1 a cada 2 pontos andaveis (grade de 1 m), o raio de `chao + 1 m` ate 8 m na direcao da camera (pitch -55, yaw 45) bate em triangulo da decoracao em **<= 1%** deles. Ou seja: coisas altas so longe dos lados +X/+Z (os de perto da camera).
- **Orcamento** (D-002): `Decoracao3D` <= **64 nos**, 1..**40** `MultiMeshInstance3D`, <= 2 `MeshInstance3D`, <= **48 draw calls** estimados (uma por superficie; quem projeta sombra conta em dobro), <= **150.000 triangulos**, <= 4 luzes, nenhuma com sombra.
- **Montada uma vez / deterministica**: duas partidas, mesma geometria; durante a partida (andar + reinicio de fase) mesmo no, mesmos nos, nenhum processa por frame, buffers iguais.
- **Legibilidade** (D-019): triangulos com centro a ate 6 m dos limites do mapa: material `BaseMaterial3D`; cor efetiva com luminancia <= 0,8 e saturacao <= 0,85; cor saturada (s >= 0,15) com matiz a >= 0,1 (36 graus) do `Palette.TIME_INIMIGO` e do `Palette.DANO` (nada de flor/folha vermelha perto do jogo: troque o modelo, recolora no pipeline ou use longe); emissao (se houver) com energia <= 1,5 (o neon ja aprovado dos `deco_*` e 1,4) e longe do vermelho.
- **Nevoa**: a decoracao e cenario estatico; a nevoa (plano com shader, D-075/D-078) cobre ela como cobre o terreno. Nada a fazer alem de nao desenhar por cima da nevoa (nada de `render_priority` alto nem `no_depth_test`).

### D-103: a natureza aparece na camera do jogo
O D-101 deixou quase toda a natureza fora dos muros (fora do quadro da camera, que fica presa a 8 m das bordas), sob a penumbra ou atras dos muros altos. Agora, alem do que fica fora dos muros, entram **dentro do mapa** arvores baixas, arbustos, pedras, grama e flores em **ilhas e canteiros nao andaveis**: em cima/na beirada dos obstaculos, nos cantos, nas faixas de borda junto aos muros (dentro de `get_map_bounds()`), nas beiradas das rotas. Pode criar celulas novas nao andaveis no layout (`gerar_kiting_futurista.py`) para servir de canteiro, desde que `test_mapa_kiting` e `test_nevoa_guerra` continuem verdes (rotas conectadas, nada bloqueando o caminho dos inimigos).

Teste `test_natureza_aparece_na_camera_do_jogo`. Para cada posicao tipica da heroina (elo bronze; a camera da partida ja centrada nela com `get_camera_controller().snap()`, nevoa atualizada com `get_fog().refresh()`):

| Posicao | (x, z) |
| --- | --- |
| canto da clareira (dentro da clareira, na beirada) | (-13, 13) |
| meio das 4 rotas | (24, 0), (-24, 0), (0, 24), (0, -24) |
| perto das plataformas P1 e P2 | (15, -23), (-15, 21) |

O centro da clareira (0, 0) **nao** e uma posicao medida: a clareira `|x|,|z| <= 15` e travada (D-074) como piso plano e andavel, e o raio de visao da heroina e 12 m, entao nenhuma natureza com nevoa clara cabe ali. No lugar entra um ponto da **beirada da clareira** que a heroina alcanca naturalmente, onde os canteiros a ~16 m ja entram na visao. (-13, 13) foi escolhido por medicao: com os canteiros atuais da D-103 da 11 instancias, 5 tipos e 1 arvore; (8, 8) da 0 e (10, 10) da 1, longe demais dos canteiros.

conta as instancias de natureza (modelos do manifesto) de `Decoracao3D` que:
1. tem a origem **dentro** de `get_map_bounds()` (dentro dos muros);
2. tem o centro da caixa no **quadro da camera do jogo**: o frustum da `Camera3D` do modo na resolucao do projeto (`display/window/size/viewport_width/height`, 1920 x 1080; o headless roda numa janela de 64 px, entao a conta e feita no espaco da camera, igual ao `unproject_position`/`is_position_in_frustum` na tela real), com margem de 3% da meia altura;
3. tem **nevoa clara em parte da pegada**: o menor `FogOfWar.get_density(x, z)` na pegada XZ (grade de 0,5 m) <= **0,5** (dentro ou perto da visao; numa celula bloqueada so a beirada que olha a heroina fica clara, entao em ilha vale a beirada).

Em **cada** posicao: >= **8** instancias, >= **3** tipos (`kind` do manifesto), >= **1** arvore (arvore baixa vale). A medida so vale se a propria heroina cai no quadro (o teste confere). O relatorio do teste (`gut.p`) mostra, por posicao, natureza total / dentro dos muros / no quadro / com nevoa clara.

As regras de antes continuam valendo para tudo o que entrar no mapa: nada sobre ponto andavel, sem colisao propria, nao tapa a visao da camera (<= 1% dos pontos andaveis), legibilidade perto do mapa, orcamento (`<= 48` draw calls, `<= 150.000` triangulos, `<= 40` MultiMesh: mais instancias da mesma MultiMesh nao custam draw call). A nevoa continua com opacidade maxima da D-078 (penumbra clara, silhuetas reconheciveis); nada muda na nevoa.

## 3. Reflexo: sem laterais (D-103)

A D-101 punha vegetacao e estruturas nas laterais da estrada; a D-103 tira tudo isso do Reflexo. A estrada volta a ser so piso + trilhos (D-090):
- Nenhum filho **`Laterais`** em `TerrenoDinamico` (bronze e desafiante, estrada a 3 m/s, depois de 30 quadros); a `Estrada` continua.
- Nenhuma geometria de natureza em **nenhum lugar** do modo (id do modelo do manifesto no nome/meta do no, ou malha vinda de `res://assets/natureza/`).
- Nenhum prop de decoracao da biblioteca (tag `decoracao`/`luz`, sem `natureza`) dentro de `TerrenoDinamico`. O cenario da arena (`Arena3D`) que ja existia antes da D-101 fica como esta.
- `res://data/terreno/decoracao/reflexo_laterais.json` deixa de existir (dados mortos). O codigo da faixa (`_build_sides`, constantes `SIDES_*`) sai do `ReflexoTerrain`.
- Os testes antigos da estrada (`test_terreno_reflexo*`, `test_nevoa_estrada_d098`) continuam verdes.

## 4. Performance (D-002) - passo manual obrigatorio do gerente

Alem dos orcamentos estruturais acima, antes de juntar:
```powershell
.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
```
Os dois precisam dar **PERF OK** com os limites de `scripts/perf-budget.json` (sem mudar o orcamento). Screenshot dos dois modos (`shot.ps1`) visto antes de dizer pronto.

## Fora do escopo
- Reflexo sem estrada (arenas D-061): nada muda.
- Vento/animacao das folhas, LOD por distancia por instancia: opcionais, desde que caibam nos orcamentos acima (shader proprio na natureza tira o material da regra de legibilidade, que exige `BaseMaterial3D`; nao use).

## D-115 (mundo aberto)

O Kiting virou um mundo aberto gerado por semente e montado por blocos ativos. O que mudou neste contrato e nos testes dele esta em `tests/CONTRATO_mundo_aberto.md` (secao "Testes travados ajustados").
