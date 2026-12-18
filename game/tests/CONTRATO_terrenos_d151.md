# Contrato: terrenos e rochas com texturas do Poly Haven mescladas (D-151)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes. Decisões: **D-151** (emenda a D-149), D-149 (chão realista Coast Sand Rocks 02 e claridade), D-117 (relevo; `ground_color` espelha o shader), D-119 (obstáculos com os modelos baixados, estilo A, MultiMesh por modelo, sem emissão), D-125 (estilo A, dia e noite só na luz), D-129 (blocos montados no carregamento, materiais pré-aquecidos), D-123 (um material no chão), D-002 (performance).

Duas partes, no mesmo trabalho porque dividem shader e arrays de textura:
1. **Rochas** (pedido do usuário: "Essas texturas que passei são das rochas"): Rock Wall 17, Marble Rock 02, Aerial Rocks 01, Aerial Rocks 02 e Defense Wall 02 nas pedras, penhascos e ruínas do mundo e nas faces de rocha do relevo.
2. **Tipos de terreno do chão andável** ("Os tipos de terrenos são esses"): Brown Mud 03, Forest Leaves 02, Rocky Terrain 02, Rocky Terrain 03 e Burned Ground 01 mesclados com a base Coast Sand Rocks 02 da D-149.

Fora daqui: trocar modelos low-poly (árvores, arbustos etc.) e qualquer obstáculo que não seja pedra.

## Testes

| Arquivo | O que prova | Hoje |
| --- | --- | --- |
| `tests/arte/test_terrenos_d151.gd` (GUT) | Chão: arquivos, importação, crédito, dados das camadas, material do `Chao3D` (6 camadas, ≤ 12 samplers), cobertura por camada, bioma, transições suaves, detalhe e claridade por camada. | 9 vermelhos |
| `tests/arte/test_rochas_textura_d151.gd` (GUT) | Rochas: arquivos, importação, crédito, dados, shader das rochas nos modelos de pedra do modo, penhascos do `Chao3D` com as texturas de rocha, mistura pelo mundo, mistura suave numa face, sem esticar, claridade, `ground_color` dos penhascos. | 9 vermelhos |
| `tests/visual/terrenos_d151.tscn` (+ `.gd`, **não é GUT**: renderiza) | Claridade da D-149 nas sementes 1001 e 7001 com as camadas novas; pedras renderizadas com textura e claridade de chão. | vermelho |
| `tests/_support/texturas_d151.gd` | Apoio (não é teste): importação, crédito, texturas ligadas a um material, samplers, passa-alta. | - |

Rodar: `.\scripts\test.ps1 -Filter d151` e
`.\scripts\shot.ps1 -Name d151_1001 -Scene res://tests/visual/terrenos_d151.tscn -Frames 20000` e
`.\scripts\shot.ps1 -Name d151_7001 -Scene res://tests/visual/terrenos_d151.tscn -Frames 20000 -ExtraArgs "--seed=7001"`
(uma semente por execução: o `shot.ps1` corta em 300 s; imprime `D151 TERRENOS OK` ou `D151 TERRENOS FAIL: ...`; relatório em `out/d151/terrenos_<semente>.json`, capturas `out/d151/d151_<semente>_<horario>.png` e `d151_<semente>_rochas.png`; passa só com `"ok": true`).

## Mapeamento final

### Rochas (`res://data/rochas_textura.tres`, camadas nesta ordem)

| # | Textura (escala real) | Onde | Por quê |
| --- | --- | --- | --- |
| 0 | `rock_wall_17` Rock Wall 17 (1,8 m) | laterais das pedras (`rocha`), penhascos (`borda_rocha`, `cliff_*`) e faces de rocha do relevo | parede de rocha natural vista de lado: é o que a câmera vê nas faces verticais |
| 1 | `marble_rock_02` Marble Rock 02 (2 m) | as mesmas laterais, como variação de rocha clara, mesclada com a Rock Wall pelo ruído do mundo e por instância | quebra a monotonia; pedras vizinhas não saem iguais |
| 2 | `aerial_rocks_01` Aerial Rocks 01 (80 m, foto aérea) | topos (normal para cima) das pedras e penhascos | foto de cima: só faz sentido em faces que olham para cima; a câmera isométrica vê muito topo |
| 3 | `aerial_rocks_02` Aerial Rocks 02 (50 m, foto aérea) | topos, mesclada com a 01 | idem, segunda variação |
| 4 | `defense_wall_02` Defense Wall 02 (12 m, pedra lavrada) | ruínas (`ruina`: `statue_*` e os `stone_*` das ruínas); peso 0 em rocha natural | é muro construído; numa pedra natural pareceria tijolo |

Grupos (chaves de `side_weights`/`top_weights`, PackedFloat32Array de 5 pesos na ordem acima): `rocha`, `borda_rocha`, `ruina` (as etiquetas `rule` dos blocos da D-119) e `relevo` (penhascos do `Chao3D`). Pontes de pedra e vaus podem ter grupo próprio (ex.: `ponte` → como `ruina`; `vau` → como `rocha`); grupos fora da lista caem em `rocha`. O mesmo modelo (`stone_largeB`) aparece em `rocha` e em `ruina`: o shader precisa saber o grupo por instância (`INSTANCE_CUSTOM` da MultiMesh, ou uma máscara de mundo das ruínas) sem dividir a MultiMesh por modelo além do que a D-129 já faz.

### Chão andável (`res://data/terrenos_chao.tres`, camadas nesta ordem)

| # | Textura (escala real) | Onde (regras do gerador + ruído de grande escala) | Por quê |
| --- | --- | --- | --- |
| 0 | `coast_sand_rocks_02` (15 m) | base: grama e clareira, o resto do chão (25–65% da área) | D-149, já aprovada |
| 1 | `brown_mud_03` Brown Mud 03 (1,3 m) | partes baixas do relevo, margens e vaus, trilhas úmidas | onde a água escorre e acumula |
| 2 | `forest_leaves_02` Forest Leaves 02 (3 m) | até ≈6 m de bosques e bordas de floresta (folhas caídas) | folhas só caem perto de árvore |
| 3 | `rocky_terrain_02` Rocky Terrain 02 (90 m, aérea) | trilhas (`trilha`) e chão gasto | chão pisado e pedregoso |
| 4 | `rocky_terrain_03` Rocky Terrain 03 (90 m, aérea) | até ≈6 m de afloramentos e penhascos, áreas altas | pedregulho que cai das rochas |
| 5 | `burned_ground_01` Burned Ground 01 (1 m) | manchas raras perto das ruínas e na laje (0,5–6% da área) | marca de evento antigo nas ruínas, sem virar padrão |

**Restrição herdada da D-117 (testes travados de `test_relevo.gd`):** perto da água o chão continua **mais escuro e mais esverdeado** que longe dela. A lama é marrom: ela entra nas partes baixas e margens, mas a umidade (`wet_tint`) continua por cima e a fração dela perto da água não pode tirar o verde (as folhas e o chão queimado, longe da água, ajudam). Penhasco: média RGB a ≤ 0,08 da cor do tipo `rocha` (a textura de rocha precisa ser graduada em torno dessa cor, como a D-149 fez com `albedo_mean`).

## Arquivos, importação e crédito
- Rochas: `res://assets/texturas/rochas/<id>_diff_2k.jpg`, `<id>_nor_gl_2k.jpg`, `<id>_rough_2k.jpg` (AO opcional, `<id>_ao_2k.jpg`), copiados de `art/vendor/polyhaven/<id>/`.
- Chão: `res://assets/texturas/chao/<id>_diff_2k.jpg` (o Forest Leaves vem como `forest_leaves_02_diffuse_2k.jpg`: manter o nome), `<id>_nor_gl_2k.jpg`, `<id>_rough_2k.jpg`, ao lado da Coast Sand Rocks 02.
- Cada `.import`: `importer="texture"`, `mipmaps/generate=true`, `compress/mode` 2 ou 4, normal com `compress/normal_map=1` e os outros não; largura de 1024 a 2048. Se usar `Texture2DArray`, ele é montado a partir dessas texturas importadas (ver abaixo).
- Crédito: `CREDITOS.md` (ou `LICENSE.txt`) em cada pasta com o nome, o autor, `polyhaven.com/a/<id>` e "CC0"; uma linha por textura em `res://assets/CREDITOS.md`. Autores (do `LICENSE.txt` do vendor): Rock Wall 17 = Dimitrios Savva; Marble Rock 02, Rocky Terrain 02 e 03 = Amal Kumar; Aerial Rocks 01 e 02, Defense Wall 02, Brown Mud 03, Forest Leaves 02, Burned Ground 01 = Rob Tuytel.

## Dados

`res://data/terrenos_chao.tres` (script `res://src/core/ground_layers_params.gd`):

| Campo | Regra |
| --- | --- |
| `layer_ids: PackedStringArray` | exatamente as 6 da tabela, nessa ordem |
| `albedo_textures`, `normal_textures`, `roughness_textures: Array[Texture2D]` | 6 cada, apontando para os arquivos importados (a base = os da D-149) |
| `tile_m: PackedFloat32Array` | m por repetição: base = `chao_textura.tres` `tile_m` (12–18); lama 1,04–3,9; folhas 2,4–9; Rocky 02/03 9–90; queimado 0,8–3 |
| `mix_noise_scale: float` | 1/m do ruído que mistura as camadas, de 1/200 a 1/10 (manchas de 10 a 200 m) |

`res://data/rochas_textura.tres` (script `res://src/core/rock_texture_params.gd`):

| Campo | Regra |
| --- | --- |
| `layer_ids` | as 5 da tabela das rochas, nessa ordem |
| `albedo_textures`, `normal_textures`, `roughness_textures` | 5 cada, nos arquivos importados |
| `tile_m` | Rock Wall 1,2–3,6; Marble 1,33–4; Aerial 01 8–80; Aerial 02 5–50; Defense Wall 6–18 |
| `side_weights`, `top_weights: Dictionary` | grupos `rocha`, `borda_rocha`, `ruina`, `relevo` → 5 pesos; Defense Wall = 0 em `rocha`/`borda_rocha`/`relevo` e o maior em `ruina`; laterais naturais com Rock Wall + Marble ≥ 50%; `relevo` com os dois > 0; topos de `rocha`/`borda_rocha` com Aerial 01 + 02 ≥ 50% |
| `mix_noise_scale` | 1/200 a 1/4 por metro |
| `normal_strength` | 0,05 a 2 |
| `roughness_floor` | ≥ 0,6 (fosco, D-119) |

Escala: o critério é a escala real da foto. Fotos de perto ficam perto do real (um pouco maior evita a repetição miúda vista da câmera isométrica). As aéreas (50–90 m) podem descer até 0,1× o real: na escala real dão 23–40 px/m, menos detalhe por metro que as outras.

Os demais números (gradação, contraste, mistura, nitidez da triplanar, umidade) também ficam em dados, nomes livres.

## Funções espelho (CPU, mesma fórmula do shader)
- `BlendedGround.ground_layer_weights(world, x, z) -> PackedFloat32Array`: 6 pesos ≥ 0 somando 1 (±0,01), ordem de `layer_ids`.
- `SemanticMapGenerator.ground_color` / `BlendedGround.ground_color`: albedo final sRGB com todas as camadas **e** a rocha dos penhascos (D-117).
- `RockTexture` (`res://src/core/rock_texture.gd`, estáticas):
  - `layer_weights(group: String, pos: Vector3, nrm: Vector3) -> PackedFloat32Array` (5 pesos, posição e normal no mundo);
  - `albedo(group: String, pos: Vector3, nrm: Vector3) -> Color` (sRGB antes da luz, com textura, gradação e mistura).

## Materiais
- **Chão** (`Chao3D`, semente 1001): um `ShaderMaterial` (D-123/D-129) que liga cor, normal e rugosidade das 6 camadas e Rock Wall 17 + Marble Rock 02 para os penhascos (os outros 3 de rocha podem entrar também); escreve `NORMAL_MAP` e `ROUGHNESS`, não escreve `EMISSION`; **≤ 12 samplers** (hoje 6: máscaras, ruído e os 3 da D-149; um sampler por mapa daria 27).
- **Rochas**: shader **`res://src/core/rocha_textura.gdshader`**. Em `Arena3D` e `Decoracao3D`, toda `MultiMeshInstance3D` com meta `modelo` de pedra (`^(rock_|stone_|cliff_|statue_|Rock_|bridge_(side|center)_stone|path_stone)`) tem as superfícies de pedra (material da família "pedra" da D-119: nome com `stone`, `rock`, `cliff`) com `ShaderMaterial` desse shader e nenhuma superfície de pedra sem ele; o musgo (`Rock_Moss_2`, `rock_largeA`, `rock_tallA`) continua com o material do estilo A; mesmo número de superfícies do modelo (`DecorationBuilder.model_mesh`), sem `next_pass` (sem draw a mais); liga as 15 texturas; escreve `ALBEDO`, `NORMAL_MAP` (ou `NORMAL`) e `ROUGHNESS`; **não escreve `EMISSION`**; ≤ 12 samplers.
- **Texture2DArray** (recomendado): um array de cor, um de normal e um de rugosidade por conjunto (chão: 6 camadas; rochas: 5; o chão pode também amostrar o array das rochas). Para o teste saber o que há em cada camada, o array carrega a meta **`layer_paths`** (`PackedStringArray` com o `resource_path` da textura importada de cada camada, na ordem). Ligar `Texture2D` direto também vale para o teste, mas estoura os samplers.
- Os materiais novos entram no pré-aquecimento do carregamento (D-129: nada compila ao andar).

## Regras medidas

### Chão (`test_terrenos_d151.gd`, sementes 1001 e 7001, chão andável)
- **Cobertura** (média de `ground_layer_weights` na grade de 3 m, as duas sementes juntas): base 25–65%; lama ≥ 3%; folhas ≥ 4%; Rocky 02 ≥ 3%; Rocky 03 ≥ 3%; queimado 0,5–6%; nenhuma camada nova acima de 30%; em cada semente nenhuma camada acima de 70%.
- **Bioma** (peso médio dentro da zona ≥ 2× fora): lama a ≤ 5 m da água (grade `wet` do mundo) ou nos 20% mais baixos do relevo; folhas a ≤ 6 m de blocos `bosque`/`borda_floresta`; Rocky 02 + 03 a ≤ 6 m de blocos `rocha`/`borda_rocha` ou na `trilha` (peso ≥ 0,5); queimado a ≤ 8 m de blocos `ruina` ou na `laje` (peso ≥ 0,5). ≥ 30 amostras dentro e fora.
- **Transição suave** (linhas de passos de 0,5 m em x e z, chão andável com declive ≤ 20°): maior variação de peso de camada p99 ≤ 0,12 e máximo ≤ 0,30 por passo; luma média num disco de 1 m p99 ≤ 0,04 e máximo ≤ 0,08 por passo.
- **Textura e claridade por camada** (onde a camada pesa ≥ 0,7): ≥ 3 janelas de 2 m (16 × 16 a cada 0,125 m) com mediana do desvio do passa-alta ≥ 0,008; luma média em [0,10; 0,40].
- Continuam valendo os travados da D-149 (`test_chao_textura_d149.gd`: luma média do chão em [0,20; 0,36], p99 ≤ 0,50, saturação [0,12; 0,38], detalhe ≥ 0,011 no plano e nas rampas, repetição quebrada a cada `tile_m`) e da D-117 (`test_relevo.gd`, `test_relevo_jogo.gd`, `test_mapa_semantico.gd`).

### Rochas (`test_rochas_textura_d151.gd`)
Superfícies de pedra dos blocos `rocha`, `borda_rocha`, `ruina` das sementes 1001 e 7001 (até 220 instâncias por semente, 24 triângulos maiores de cada, ponderados pela área), grupo = etiqueta `rule`.
- **Mistura pelo mundo** (área de pedra): Rock Wall ≥ 8%, Marble ≥ 8%, Aerial 01 ≥ 5%, Aerial 02 ≥ 5%, Defense Wall ≥ 3%; nenhuma > 55%. Ruínas com Defense Wall ≥ 50%; rocha natural com Defense Wall ≤ 5%.
- **Variedade por instância**: nas laterais das pedras de `rocha` (≥ 40 instâncias), Rock Wall e Marble são, cada um, a camada dominante em ≥ 15% delas.
- **Mistura suave numa face** (normal constante, passos de 0,25 m): variação p99 ≤ 0,1.
- **Sem esticar** (retalhos de 1 m, 16 × 16, em planos de topo, laterais +x/+z/diagonal, inclinados a 45° e virados para baixo, grupos `rocha`, `borda_rocha`, `ruina`, `relevo`): detalhe ≥ 0,01; detalhe ao longo dos dois eixos do retalho com razão 0,5–2; detalhe de cada orientação 0,5–2× o do primeiro plano do grupo. Triplanar em espaço de mundo resolve; UV dos modelos não (os do Kenney/Quaternius não têm UV para foto).
- **Claridade** (albedo): luma média 0,15–0,42, p99 ≤ 0,60, saturação média ≤ 0,25; luma média rocha/chão andável 0,6–1,8.
- **Penhascos do relevo** (declive ≥ 42°, não andável, grade de 4 m): `ground_color` ≈ `RockTexture.albedo("relevo", (x, altura, z), normal do relevo)` (|luma| médio ≤ 0,05) e detalhe nas janelas de 2 m ≥ 0,008 (hoje a cor é lisa).
- Continuam valendo os travados da D-119 (`test_estilo_a_obstaculos.gd`, `test_obstaculos_modelos.gd`): manifestos com as cores do estilo A, fosco, sem emissão, sem material `terreno_*`, ≤ 64 draws do `Arena3D` na tela, MultiMesh por modelo e bloco. A cor do manifesto/`.glb` não muda; a textura vem pelo material no jogo.

### Renderizado (`terrenos_d151.tscn`)
- Para as sementes 1001 e 7001, os limites da D-149 (`chao_d149_claridade.gd`): dia média 0,28–0,45, centro ≤ 0,55, claros ≤ 3%, estourados ≤ 0,5%, detalhe ≥ 0,018; noite 0,06–0,24, disco ≥ 0,15; hora mais escura ≥ 0,05, disco ≥ 0,12; dia ≥ 1,8× a noite. A cena da D-149 (`chao_d149_claridade.tscn`, semente 1001) continua passando.
- Pedras: a heroína parada num ponto andável cercado de pedras (achado pelo gerador), meio-dia, árvore pausada, pedras sem projetar sombra, captura com e sem o `Arena3D`; nos pixels que mudam: ≥ 2% da área de jogo, luma média 0,15–0,45 (hoje 0,51: cinza claro liso), ≥ 6 blocos de 8 px inteiros dentro das pedras com mediana do desvio ≥ 0,02.

Medido no `d6033db` (antes da D-151): claridade dentro da faixa da D-149 nas duas sementes (1001: manhã 0,295, meio-dia 0,349, noite 0,103, entrada da noite 0,086; 7001: 0,288 / 0,341 / 0,100 / 0,083; detalhe de dia ≈0,038), ou seja, essa parte é guarda contra regressão. Pedras: 1001 fração 40%, luma 0,514, detalhe 0,0077; 7001 fração 19%, luma 0,519, detalhe 0,0117 → **vermelho** (cinza claro liso).

## Performance (D-002)
- Texturas comprimidas na GPU com mipmaps; arrays em vez de um sampler por mapa; um material no chão; um shader para as pedras sem superfície nem draw a mais; nada criado por quadro; materiais no pré-aquecimento.
- Dentro de `scripts/perf-budget.json`:
  `.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn`
  `.\scripts\perf.ps1 -Name blocos_d129 -Scene res://tests/perf/perf_blocos_d129.tscn`
  `.\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn`
- Memória de vídeo: 11 conjuntos 2K (cor, normal, rugosidade) comprimidos ≈ 11 × 3 × 5,3 MB ≈ 175 MB com mipmaps em BC; se pesar, os arrays podem usar 1K para as camadas de pouca área (queimado, aéreas), desde que os testes de detalhe passem.

## Testes antigos alterados
- `tests/arte/test_chao_textura_d149.gd::test_chao_do_mundo_usa_a_textura_com_normal_e_rugosidade`: aceitava só `Texture2D` ligado direto. Pela D-151 a Coast Sand Rocks 02 pode chegar como camada de um `Texture2DArray` (meta `layer_paths`); o teste passa a usar `Tex.bound_paths` (as duas formas). As exigências continuam: as três texturas da D-149 no material do chão, `NORMAL_MAP` e `ROUGHNESS`. Nenhum outro teste da D-149 contradiz a D-151 (a base continua na faixa de claridade, detalhe e repetição; "penhasco com cor de rocha" da D-117 continua, com a textura graduada em torno da cor de rocha).

## Teste visual (D-128)
Depois de verde: abrir `out/d151/*.png` (manhã, meio-dia, noite, entrada da noite e rochas, nas duas sementes) e conferir: tipos de chão fazendo sentido (lama no baixo, folhas perto das árvores, pedregoso nas trilhas e rochas, queimado raro), sem borda dura nem padrão repetido; pedras com cara de rocha, sem textura esticada, casando com o chão; ruínas de pedra lavrada; musgo verde; unidades e marcadores legíveis de dia e de noite.

## Ajustes de 2026-12-18
Três testes tinham premissa errada ou contradição; corrigidos sem afrouxar a exigência de fundo:
- `test_penhascos_do_relevo_com_textura_de_rocha_no_ground_color`: a semente 1001 tem só 18 pontos de penhasco na grade de 4 m (independe do código). A grade passa a 2 m e o mínimo de pontos a 12; a cor de rocha (|luma| médio ≤ 0,05) e o detalhe valem em todos os pontos.
- `test_pedras_do_mundo_usam_o_shader_das_rochas`: `rock_largeA` e `rock_tallA` (Kenney) não têm superfície de musgo no `.glb` e saem do mundo com a D-154 (rochas escaneadas). Saem da lista de musgo obrigatório; a regra segue para `Rock_Moss_2` e quem tiver musgo de fato.
- `test_decoracao_kiting::test_decoracao_legivel_perto_da_area_de_jogo`: exigia `BaseMaterial3D` em todo material, mas a D-151 põe o `ShaderMaterial` de `res://src/core/rocha_textura.gdshader` nas pedras de vau/ponte. `Deco.readability_problem` (`tests/_support/decoracao.gd`) aceita esse shader, verificando: sem `EMISSION` (no `.gdshader` e no `.gdshaderinc`), fosco (`METALLIC = 0.0`, `ROUGHNESS` escrito), sem `next_pass`. Claridade e saturação do albedo ficam com `test_rochas_textura_d151` (luma 0,15–0,42, saturação ≤ 0,25). Qualquer outro `ShaderMaterial` continua reprovado.
