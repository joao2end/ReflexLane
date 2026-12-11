# Contrato: cenario com mais detalhes (D-101)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-101** (cenario com mais detalhes nos dois modos, MultiMesh, dentro do orcamento, nada bloqueia visao ou caminho), **D-084** (natureza do Ultimate Nature da Quaternius, CC0, FBX em `art/vendor/quaternius/nature/fbx`), D-002 (performance), D-013 (nada de LoL), D-019 (paleta/legibilidade), D-062/D-070/D-074 (terreno modular, mapa do Kiting), D-078 (nevoa), D-085/D-088/D-090/D-091/D-098 (estrada do Reflexo, faixas, trilhos, camera em perspectiva, nevoa so no horizonte). Regra do CLAUDE.md: **assets sao codigo** (modelo importado passa por script versionado).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/arte/test_natureza_pipeline.gd` | Manifesto do pipeline da natureza: script versionado + `.ps1` que o roda, origem em `art/vendor/quaternius/nature/`, licenca CC0, tipos (arvore, arbusto, pedra, grama, flor), cada `.glb` existe, carrega, cabe no orcamento do tipo e bate com o manifesto; `docs/arte.md` com a linha de orcamento. |
| `tests/kiting/test_decoracao_kiting.gd` | Camada `Decoracao3D` do Kiting: dados + gerador, geometria = `DecorationBuilder.build(dados)`, fora de `Arena3D`; quantidade/variedade; escala e giro variados, em pe e no chao; nada sobre ponto andavel; sem colisao; nao tapa a camera; orcamento; montada uma vez e deterministica; legibilidade. |
| `tests/reflexo/test_laterais_estrada.gd` | Faixa `TerrenoDinamico/Laterais` do Reflexo com estrada: dados; cobertura dos dois lados entre o nascimento e a camera; nada nas faixas/trilhos (3 e 5 faixas); anda junto com a estrada sem surgir na frente da camera; pool fixo (buffers nunca reescritos); deterministica; nao cobre a estrada na tela; orcamento; legibilidade. |
| `tests/_support/decoracao.gd` | Apoio (nao e teste): manifesto, instancias de MultiMesh, triangulos, draw calls, raios, regra de legibilidade. |

Rodar: `.\scripts\test.ps1 -Filter test_natureza_pipeline`, `-Filter test_decoracao_kiting`, `-Filter test_laterais_estrada`. Os testes antigos (`test_mapa_kiting`, `test_nevoa_guerra`, `test_terreno_reflexo*`, `test_nevoa_estrada_d098`) continuam verdes.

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

## 3. Reflexo: laterais da estrada

### Dados
- **`res://data/terreno/decoracao/reflexo_laterais.json`**: uma faixa que se repete a cada `period` metros ao longo da estrada:
  ```json
  {"id": "reflexo_laterais", "period": 24.0,
   "items": [{"m": "PineTree_2", "side": -1, "s": 3.5, "d": 2.0, "rot": 120.0, "scale": 1.1}, ...]}
  ```
  `period` >= 8 m; `m` como no Kiting; `side` -1 ou 1; `s` em [0, period); `d` >= 0 = distancia (m) alem da borda de fora dos trilhos (meia estrada + 0,42); itens nos dois lados.

### Construcao
- Com a estrada ligada, `ReflexoTerrain` monta **uma vez** (no `setup`) o filho **`Laterais`** (Node3D, em `TerrenoDinamico/Laterais`): a faixa repetida o bastante para cobrir de bem antes do nascimento (s <= -spawn_distance - 10) ate atras da camera (s >= hero_line + 9 + period), em MultiMesh (pode usar o `DecorationBuilder`). A posicao atravessada depende da meia estrada do elo (3 a 5 faixas).
- A cada quadro so o **transform** de `Laterais` (ou de seus filhos) anda: deslocamento = `fposmod(road_offset, period)` no sentido da estrada (com a mesma correcao de quadro desenhado da malha da estrada, se quiser). Como a faixa e periodica, a volta de `period` e invisivel. **Nenhum buffer de MultiMesh e reescrito** durante a partida, nenhum no e criado.

### Regras verificadas
- **Cobertura** (elo ouro, estrada a 3 m/s, heroina em (0, 0, 0)): entre o nascimento (s = -spawn_distance) e a camera (s = hero_line + 9), em cada lado: >= **12** instancias, >= **2** estruturas futuristas (postes de luz, placas: modulos da biblioteca), >= **4** modelos de natureza, variacao de escala >= 1,2, nenhum trecho > **6 m** sem nada; origem com -0,2 <= y <= 1,0.
- **Fora das faixas**: para bronze (3 faixas) e desafiante (5 faixas), todos os 8 cantos da caixa de cada instancia ficam do mesmo lado e a |c| >= meia estrada + 0,42 (alem dos trilhos).
- **Anda com a estrada**: em 30 e em 47 quadros a estrada anda `delta`; toda instancia dentro da janela [nascimento, camera] no fim tem uma igual (mesmo modelo, mesmo c +-0,05, mesma escala) no comeco a `delta` metros atras (+- um passo da estrada + 0,05). Nada surge ou some dentro da vista; o parallax e o da perspectiva (mesma velocidade do piso).
- **Pool fixo**: em 120 quadros, mesmos nos e buffers de MultiMesh identicos.
- **Deterministica**: duas partidas, mesmo conjunto (modelo, c, escala).
- **Nao tapa a estrada**: com a camera da estrada (D-091), a soma das areas de tela em que o casco convexo dos cantos projetados de cada instancia (entre s = -spawn_distance - 10 e a camera) cobre o trapezio da estrada (de -meia estrada a +meia estrada, entre a linha da heroina e a de nascimento) e <= **1%** da area do trapezio, para 3 e 5 faixas. Perto da estrada so coisas baixas; arvores altas mais longe.
- **Orcamento** (elo desafiante): `Laterais` <= **24 nos**, 1..**16** `MultiMeshInstance3D`, nenhum `MeshInstance3D`, <= **24 draw calls** estimados (sombra conta em dobro), <= **80.000 triangulos** na faixa inteira, nenhuma `Light3D` (postes brilham por emissao), nenhum `CollisionObject3D`.
- **Legibilidade**: mesma regra do Kiting em todos os triangulos de `Laterais` (emissao <= 1,0: o brilho dos perigos e dos trilhos continua sendo o destaque, D-088).
- A nevoa da estrada (D-098) continua so alem do nascimento; as laterais la longe ficam no degrade como o resto.

## 4. Performance (D-002) - passo manual obrigatorio do gerente

Alem dos orcamentos estruturais acima, antes de juntar:
```powershell
.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15
.\scripts\perf.ps1 -Name terreno_reflexo -Scene res://tests/perf/perf_terreno_reflexo.tscn -Seconds 15
```
Os dois precisam dar **PERF OK** com os limites de `scripts/perf-budget.json` (sem mudar o orcamento). Screenshot dos dois modos (`shot.ps1`) visto antes de dizer pronto.

## Fora do escopo
- Reflexo sem estrada (arenas D-061): nada muda.
- Vento/animacao das folhas, LOD por distancia por instancia: opcionais, desde que caibam nos orcamentos acima (shader proprio na natureza tira o material da regra de legibilidade, que exige `BaseMaterial3D`; nao use).
