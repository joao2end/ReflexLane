# Contrato: mapa do Kiting por modulos semanticos, com regras e semente (D-107)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-107** (modular = montagem por modulos semanticos, nao um mapa de quadrados; tipos de terreno com formas organicas; chao misturado num unico material; modulos de assets com etiquetas; regras semanticas; gerador com semente, semente nova por partida; geometria de jogo fixa; agua so fora do andavel ou so visual; montagem uma vez, MultiMesh, orcamento), D-062 (esclarecida pela D-107), D-070/D-074 (mapa do Kiting: rotas, muros, obstaculos, plataformas, rampas, colisao), D-055/D-064 (treino e balanceamento: geometria fixa), D-101/D-103 (natureza no Kiting, visivel na camera, nada em ponto andavel, nada alto do lado da camera; a **lista fixa gerada offline sai**), D-104 (paleta do estilo B: `pedra_chao` #1d2a33, `pedra_bloco` #3a4656, `agua_base` #2fd6c8 etc.), D-078 (nevoa), D-002 (performance).

**Leitura do gerente/testador** (o usuario pode mudar): a geometria de jogo nao muda em nada (andavel, alturas, celulas bloqueadas, colisao de parede iguais as de antes); nenhum item fica em ponto andavel (como D-101/D-103); o chao andavel continua escuro e calmo (todos os tipos que aparecem no chao andavel ficam perto da luminancia da laje), so mudando de tom entre os tipos. **Substituido pela D-125:** o chao e o do estilo A (claro), legivel por contraste de cor (secao "Chao do estilo A").

## Testes

| Arquivo | O que prova | Hoje |
| --- | --- | --- |
| `tests/kiting/test_mapa_semantico.gd` | Dados (tipos de terreno, assets, regras), campo de tipos organico e deterministico, chao misturado (`Chao3D`), regras de colocacao em 20 sementes, afinidades estatisticas, proibicoes, semente por partida, orcamento/tempo/teto de instancias, dados mortos removidos. | vermelho |
| `tests/kiting/test_mapa_semantico_guardas.gd` | Guardas: andavel/alturas/celulas bloqueadas/colisao do Kiting **identicos** ao instantaneo de antes da D-107 (`tests/kiting/fixtures/mapa_kiting_pre_d107.json`); Reflexo sem `Chao3D`/`Decoracao3D`/gerador (D-103). | verde (guarda) |
| `tests/kiting/fixtures/mapa_kiting_pre_d107.json` | Instantaneo do `TerrainMap` do Kiting tirado do `main` antes da D-107 (grade de 0,5 m sobre os limites + 3 m: andavel, altura em cm, colisao da camada 2 a 0,5 m e 1,25 m; celulas bloqueadas). Nao editar. | — |

Rodar: `.\scripts\test.ps1 -Filter test_mapa_semantico` (pega os dois arquivos). Os testes do Kiting (`-Filter kiting`), `test_estilo_b_kiting`, `test_estrada_sem_laterais` e os de perf continuam valendo.

## 1. Dados

Tudo em **`res://data/terreno/semantico/kiting.tres`**, um `SemanticMapRules` (`res://src/core/semantic_map_rules.gd`, `class_name SemanticMapRules`, `extends Resource`). Os testes leem as propriedades pelo nome (`get`):

| Propriedade | Tipo | Regra |
| --- | --- | --- |
| `terrain_types` | `Array[TerrainType]` | pelo menos os 6 ids abaixo, ids unicos |
| `assets` | `Array[AssetModule]` | ids unicos; cada id e um modelo do manifesto da natureza (`res://assets/natureza/manifest.json`) **ou** um modulo de `modulos.tres` (o `DecorationBuilder.model_mesh(id, library)` devolve malha com superficie) |
| `rules` | `Array[PlacementRule]` | ids unicos; pelo menos 1 regra por tipo de terreno |
| `map_seed` | `int` | **-1** (padrao) = semente nova a cada partida; `>= 0` fixa a semente |
| `max_generation_ms` | `float` | orcamento do `generate` no headless, em (0; **50**] |
| `max_instances` | `int` | teto de itens por mapa, em [60; 2000] |
| `outer_margin` | `float` | metros em volta de `get_map_bounds()` onde o cenario e gerado, em [8; 32] |

`TerrainType` (`res://src/core/terrain_type.gd`): `id: String`, `color: Color` (cor da paleta do estilo B no chao), `walkable: bool` (pode aparecer em ponto andavel), `tags: PackedStringArray`.

Ids obrigatorios e cores (sRGB, `Color` do recurso):

| id | Tipo | Cor |
| --- | --- | --- |
| `laje` | laje de ruina | cinza claro: saturacao <= 0,3, luminancia em [0,45; 0,85] |
| `rocha` | pedra/rocha | cinza claro: saturacao <= 0,3, luminancia em [0,45; 0,85] |
| `agua` | agua rasa/rio | azul: matiz em [0,5; 0,65], saturacao >= 0,4, luminancia em [0,25; 0,7] |
| `grama` | grama | verde: matiz em [0,2; 0,42], saturacao >= 0,25, luminancia em [0,35; 0,75] |
| `trilha` | terra/trilha | terra: matiz em [0,03; 0,15], saturacao em [0,2; 0,6], luminancia em [0,3; 0,7] |
| `clareira` | clareira | verde: matiz em [0,2; 0,42], saturacao >= 0,25, luminancia em [0,35; 0,75] |

> **D-125 (2026-12-18), chao do estilo A:** as cores acima substituem as do estilo B (laje ~ `pedra_chao`, rocha ~ `pedra_bloco`, agua/grama/trilha/clareira escuras), porque a D-125 diz que "o estilo B sai" e o ajuste de 2026-12-18 da D-117 trouxe o chao para grama verde, trilha de terra e pedra clara. Teste: `test_tipos_de_terreno_sao_modulos_de_dados_com_cor_do_estilo_a` (era `..._estilo_b`). Matiz/saturacao em HSV, luminancia = `Color.get_luminance()`.

Todas as cores distintas entre si (RGB >= 0,03), **exceto o par `laje`/`rocha`**: a D-125 pede as duas em cinza claro, e o que separa a laje andavel da rocha bloqueada e o relevo (declive acima de `max_walk_slope_deg`, D-117) e as pedras em cima, nao a cor. Todo tipo com `walkable = true` passa no **contraste de cor do chao claro** (secao abaixo). Tipo com `walkable = false` nunca aparece em ponto andavel. Agua (`agua`) so fica fora do andavel, **ou** (se `walkable = true`) e so visual rasa: a guarda garante que o andavel nao muda.

### Chao do estilo A: contraste de cor (D-125)

Com o chao escuro do estilo B a regra era "chao >= 0,2 de luminancia abaixo dos marcadores". Com o chao claro do estilo A essa regra nao vale mais e vira contraste de cor em OKLab (`tests/_support/chao_estilo_a.gd`, `ChaoA.contrast_problems`), contra `time_aliado`, `time_inimigo`, `alcance` e `dano`:

- distancia OKLab entre a cor do chao e cada marcador **>= 0,10**; **e**
- pelo menos uma separacao: croma do marcador - croma do chao **>= 0,05** (o vermelho inimigo, saturado, se destaca da terra pouco saturada), **ou** matiz OKLab a **>= 60 graus**, **ou** claridade L a **>= 0,2**.

A paleta atual passa com folga (menor distancia: laje x `time_aliado` 0,13; trilha x `time_inimigo` com croma +0,14). Um chao vermelho vivo (0,8; 0,1; 0,1) falha contra `time_inimigo` e `dano`; um chao azul de time, ciano de alcance ou laranja tambem falham. Usam a mesma regra: `test_mapa_semantico` (tipos andaveis), `test_estilo_b_kiting::test_chao_legivel_contra_aneis_e_marcadores` e `test_mapa_kiting::test_chao_legivel_contra_unidades_e_avisos`. O teste da noite (`test_relevo_jogo`) nao mudou.

`AssetModule` (`res://src/core/asset_module.gd`): `id: String`, `tags: PackedStringArray`. Etiquetas obrigatorias no conjunto: `arvore, arbusto, pedra, grama, flor, junco, cristal, ruina, poste_runa` (`ponte` opcional). Junco, cristal, ruina e poste de runa podem precisar de modelo novo: assets sao codigo (script versionado, como o pipeline da natureza ou um modulo Kenney recolorido na biblioteca), no estilo B, dentro do orcamento e das regras de legibilidade/emissao da D-104 (cristais violeta, runas ciano).

`PlacementRule` (`res://src/core/placement_rule.gd`):

| Propriedade | Tipo | Significado |
| --- | --- | --- |
| `id` | `String` | |
| `terrain` | `String` | id do tipo de terreno onde a regra coloca itens |
| `assets` | `PackedStringArray` | ids de `AssetModule` permitidos (lista de permissao) |
| `density` | `float` | itens por 100 m2 do tipo (teto; >= 0) |
| `min_spacing` | `float` | distancia minima (m, > 0) entre itens da mesma regra (tipo Poisson) |
| `scale_range` | `Vector2` | escala uniforme [min, max], 0 < min <= max |
| `yaw_range` | `Vector2` | giro em Y (graus) [min, max]; largura 360 = qualquer |
| `affinity` | `String` | `""`, um id de tipo ou `"andavel"`: todo item fica a <= `affinity_distance` dele |
| `affinity_distance` | `float` | m |
| `avoid` | `String` | `""`, um id de tipo ou `"andavel"`: todo item fica a >= `avoid_distance` dele |
| `avoid_distance` | `float` | m |

"Distancia de um tipo" = distancia do item ao centro da amostra mais perto daquele tipo numa grade de 1 m (`type_at`); "de andavel" = a amostra andavel mais perto numa grade de 0,5 m (`TerrainMap.is_walkable`).

## 2. Gerador e campo de tipos

**`res://src/core/semantic_map_generator.gd`** (`class_name SemanticMapGenerator`):

```gdscript
static func generate(layout: Dictionary, library: TerrainLibrary, rules: SemanticMapRules, seed: int) -> Dictionary
# -> {"seed": int, "field": TerrainField, "items": Array[Dictionary]}
```

Item (o mesmo formato que o `DecorationBuilder.build` desenha, mais 2 campos):
`{"m": <id do AssetModule>, "x", "z", "y", "rot" (graus em Y), "scale", "t": <id do tipo de terreno>, "rule": <id da PlacementRule>}`.

`TerrainField` (objeto do campo; sugestao `res://src/core/terrain_field.gd`):
- `type_at(x: float, z: float) -> String` — id do tipo dominante no ponto.
- `weights_at(x: float, z: float) -> Dictionary` — `{id: peso}`, pesos >= 0 somando 1 (+-0,02); o maior peso e o `type_at`. Ids ausentes valem 0.
- `get_rect() -> Rect2` — area XZ do campo; contem `get_map_bounds().grow(outer_margin)`.

Regras verificadas no campo:
- **Os 6 tipos aparecem** na area do campo (grade de 1 m) em **cada** uma das 20 sementes.
- **Formas organicas, nao celulas**: na grade de 0,5 m sobre os limites + 4 m (3 sementes), entre os pares vizinhos de tipos diferentes (fronteiras), no maximo **45 %** cruzam uma aresta de celula do layout (2 m; uma fronteira de celulas daria 100 %, uma fronteira qualquer ~25 %); pares horizontais e verticais sao cada um >= **20 %** das fronteiras; >= 50 fronteiras.
- **Bordas suaves**: entre vizinhos a 0,5 m, nenhum peso muda mais de **0,5**; `type_at` = maior peso.
- **Andavel**: em toda amostra andavel (grade de 1 m no mapa) o tipo tem `walkable = true`; a laje cobre >= **20 %** do chao andavel; >= 2 tipos com >= 2 % do chao andavel cada.
- **Deterministico**: mesma semente, mesmo campo e mesmos itens (identicos); sementes diferentes, itens diferentes (as 20 listas sao distintas) e o campo muda (>= 5 % das amostras de 1 m entre duas sementes).

## 3. Chao misturado (`Chao3D`)

O chao deixa de ser ladrilhos por celula com emendas retas. O modo Kiting monta **uma vez** um filho **`Chao3D`** (Node3D, **fora** de `Arena3D`):
- 1 ou 2 `MeshInstance3D`, nenhuma `MultiMeshInstance3D`; **um unico `ShaderMaterial`** (a mesma instancia) em todas as superficies (material_override ou da superficie); `cast_shadow` desligado; <= 2 draws; <= **60.000** triangulos; nada processa por frame; o mesmo no depois do reinicio de fase.
- O shader declara `uniform sampler2D type_mask` (mascara de tipos), `uniform vec4 mask_rect` (x0, z0, largura, profundidade em m, contendo `get_map_bounds()`), pelo menos um uniform com `noise` no nome (ruido da borda) e **nao escreve `EMISSION`** (sem neon no chao). Parametros no material: `type_mask` = `Texture2D` com **>= 2 texels por metro** nos dois eixos (>= 4 por celula: mais fina que a celula); `mask_rect`; `type_colors` = array com as cores de `terrain_types`, na mesma ordem (+-0,01).
- **Cobre o chao**: toda amostra andavel (grade de 1 m) tem triangulo de `Chao3D` virado para cima na altura `get_ground_height` (+-0,1): plataformas e rampas incluidas.
- **Sem ladrilhos**: `Arena3D` nao tem mais triangulo virado para cima (n.y >= 0,7) sobre ponto andavel na altura do chao (+-0,15). (`Arena3D` continua sendo exatamente `TerrainBuilder.build(layout)`: muros, ilhas, bordas, lados de plataforma; o layout pode trocar os modulos de piso por modulos sem tampo, desde que a guarda continue verde.)

## 4. Regras semanticas (20 sementes, so dados: `generate`, sem montar nos)

Para cada item de cada semente:
- campos `m, x, z, y, rot, scale, t, rule`; `rule` existe; `t` = `rule.terrain` = `field.type_at(x, z)`; `m` esta em `rule.assets` (lista de permissao); `scale` dentro de `scale_range`; `rot` dentro de `yaw_range`; origem dentro de `field.get_rect()`; `-0,2 <= y <= 2,5`.
- **espacamento**: itens da mesma regra a >= `min_spacing` (-0,001).
- **afinidade/evitacao** da regra (quando definidas) respeitadas.
- **densidade**: itens da regra <= `density` x area do tipo / 100 x 1,25 + 3; toda regra coloca >= 1 item em >= metade das sementes.
- **teto**: itens <= `max_instances`; >= 60 itens de natureza (modelos do manifesto) por semente (D-101).
- **cada ilha** (componente 4-conectado de celulas nao andaveis com centro dentro do mapa) tem >= 1 item com origem na pegada (+0,5 m) (D-103/D-104).

Proibicoes (todas as 20 sementes):
- **nada em ponto andavel**: a pegada XZ (caixa da malha transformada) de item que toca o mapa nao cobre ponto andavel (amostra 0,25 m). Assim nada bloqueia rota nem a visao dos inimigos (a nevoa e a navegacao usam so o `TerrainMap`, que a guarda trava) e nenhum item tem colisao (`test_decoracao_kiting`).
- **nada alto perto da rota**: arvore (etiqueta `arvore`) com topo > 2,5 m fica com a pegada a >= 2 m de qualquer ponto andavel (arvores baixas podem ficar nas ilhas, D-103).
- **nada alto do lado da camera** (4 sementes, montando `DecorationBuilder.build`): de 1 a cada 2 pontos andaveis (grade de 1 m), o raio de `chao + 1 m` ate 8 m na direcao da camera (pitch -55, yaw 45) bate em triangulo da decoracao em <= **1 %** deles.

Afinidades (estatisticas, somando as 20 sementes; "base" = fracao dos pontos nao andaveis da area do campo, grade de 2 m, que cumprem a mesma condicao):
| Etiqueta | Regra |
| --- | --- |
| `junco` | >= 10 itens; >= **80 %** a <= 2,5 m de `agua` |
| `pedra` | fracao a <= 4 m de `agua` >= **1,5 x** a base |
| `arvore` | fracao a <= 8 m de `agua` >= **1,3 x** a base |
| `cristal`, `ruina` | >= 10 itens cada; **100 %** sobre `laje` |
| `flor` | >= **50 %** sobre `clareira` e >= **2 x** a base (fracao de pontos de `clareira`) |
| `poste_runa` | >= 10 itens; >= **80 %** a <= 2,5 m de `trilha` |

## 5. Partida, semente e orcamento

Modo Kiting (`kiting_mode.gd`):
- `get_map_seed() -> int` (semente usada) e `get_terrain_field() -> Object` (o `TerrainField` da partida).
- `scenario_setup` aceita **`"map_seed": int`** (fixa a semente; os testes usam). Sem ele vale `rules.map_seed`; com -1, uma semente nova por partida (duas partidas seguidas dao sementes e decoracao diferentes).
- O modo le `kiting.tres` por `load()`/`preload()` (o mesmo objeto em cache) quando entra na arvore: o teste muda `map_seed` no recurso em cache antes de criar o modo e confere `get_map_seed()`. Nada de copiar o numero para uma constante.
- O `y` de cada item e a altura onde ele assenta (0 fora do mapa, o topo da ilha em cima dela).
- `Decoracao3D` = exatamente `DecorationBuilder.build(SemanticMapGenerator.generate(layout, library, rules, get_map_seed()), library)` (mesmos triangulos). `get_terrain_field().type_at` = o do `generate` com a mesma semente.
- Gera e monta **uma vez** no `_ready` (reinicio de fase nao gera de novo: mesma semente, mesmos nos e buffers; `test_decoracao_kiting` confere os buffers).
- `SemanticMapGenerator.generate` (dados, sem montar nos) cabe em `max_generation_ms` (<= 50 ms) no headless: mediana de 5 sementes, depois de um aquecimento.
- Dados mortos saem: `res://data/terreno/decoracao/kiting_futurista.json` e `art/terreno/gerar_decoracao_kiting.py` deixam de existir e `kiting_mode.gd` nao cita mais `decoracao/kiting_futurista.json`.
- Orcamentos de antes continuam: `Arena3D` (test_mapa_kiting), `Decoracao3D` (test_decoracao_kiting: <= 40 MultiMesh, <= 48 draws, <= 150.000 triangulos), estrutura do estilo B, mais `Chao3D` acima.

## 6. Guardas (`test_mapa_semantico_guardas.gd`, verdes hoje)

- Com `map_seed` fixo, o modo da: `is_walkable` e `get_ground_height` (+-0,02) iguais ao instantaneo em todos os pontos da grade de 0,5 m; colisao da camada 2 (caixas das `CollisionShape3D` de `StaticBody3D` na camada `Player.WALL_LAYER`) cobrindo exatamente os mesmos pontos a 0,5 m e 1,25 m; `TerrainMap.is_cell_blocked` igual em todas as celulas; os mesmos `get_map_bounds()`.
- Reflexo (D-103): nenhum no `Chao3D` ou `Decoracao3D` no modo, e os scripts do Reflexo nao usam o `SemanticMapGenerator`.

## 7. Performance (D-002) — passo manual do gerente

```powershell
.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15   # PERF OK
```
Mais `shot.ps1` do Kiting (antes/depois) antes de dizer pronto.

## Testes travados ajustados (D-107)

- `tests/kiting/test_decoracao_kiting.gd`: sai `test_dados_da_decoracao_existem_e_sao_gerados_por_script` (a lista fixa em JSON acabou; o teste de dados mortos esta em `test_mapa_semantico`). `test_decoracao_vem_dos_dados_pelo_builder` compara com `DecorationBuilder.build(SemanticMapGenerator.generate(..., get_map_seed()))`. `test_montada_uma_vez_e_deterministica` compara duas partidas com o **mesmo `map_seed`** (sem ele a D-107 pede decoracao diferente). As partidas do teste usam `map_seed` fixo (as posicoes da D-103 usam sementes diferentes entre si, para a regra valer para mais de um mapa). Nenhum limite afrouxado.
- `tests/kiting/test_mapa_kiting.gd`: o "terreno visivel" das regras de piso/teto/bloqueio/visibilidade passa a ser `Arena3D` + `Chao3D` (o chao agora e o `Chao3D`); `test_arena_vem_do_layout_pelo_terrain_builder` compara so `Arena3D`; `test_mapa_deterministico` usa o mesmo `map_seed` nas duas partidas; `test_chao_legivel_contra_unidades_e_avisos` tambem confere as cores de `type_colors` do `Chao3D`. Nenhum limite afrouxado.
- `tests/visual/test_estilo_b_kiting.gd`: o chao andavel passa a ser medido pelos tipos de terreno do `Chao3D` (cor do tipo x fracao do chao andavel, pelo `get_terrain_field()`), alem de qualquer tampo que sobrar no `Arena3D`: a **laje** continua ~ `pedra_chao` (RGB <= 0,12); todo tom do chao andavel com luminancia a <= 0,06 da `pedra_chao` e espalhamento <= 0,08 entre os tons grandes (o "placas sutis" vira "tipos sutis"); emissao do chao = shader sem `EMISSION`. O modo do teste usa `map_seed` fixo. **D-125:** a laje ~ `pedra_chao` e os "tipos sutis" sairam; ver `CONTRATO_estilo_b.md`.

## D-115 (mundo aberto)

O Kiting virou um mundo aberto gerado por semente e montado por blocos ativos. O que mudou neste contrato e nos testes dele esta em `tests/CONTRATO_mundo_aberto.md` (secao "Testes travados ajustados").
