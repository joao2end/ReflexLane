# Contrato: relevo e realismo do mundo do Kiting (D-117)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-117** (relevo continuo e liso com desnivel de ~8-12 m; declive ate ~28 graus andavel, acima e encosta ingreme/penhasco; rampas naturais largas; garantias de navegacao da D-115 mantidas; rios encaixados que descem; vaus nos trechos rasos e pontes onde o vale e fundo; colocacao por altura/declive/distancia da agua, sem grade, com aglomerados; cor do chao por altura, declive e umidade; unidades, coletaveis, projeteis e camera sobre o chao; colinas nao tapam a visao, penhascos tapam; inicio numa clareira quase plana), D-115 (mundo aberto: API e garantias que este contrato estende), D-107 (gerador semantico, regras de colocacao), D-104 (estilo B), D-078 (nevoa), D-002 (performance).

**Construido em cima da D-115.** Este branch fica em cima dos testes da D-115, ainda sem implementacao (`generate_world` nao existe). Hoje todos os testes daqui ficam vermelhos tambem por isso. Cada teste foi escrito para que, com a D-115 pronta e o mundo plano, ele falhe pelo motivo da D-117 (ex.: "desnivel andavel de 0,00 m < 7,5 m", "PlacementRule sem slope_range", "generate_world sem a chave 'rivers'", "o chao (Chao3D) tem relevo").

**Leituras do testador** (o gerente/usuario pode mudar; ver "Perguntas"):
- **Nenhum teste nem cenario assume chao em y = 0** (D-117, rodada 2), nem no inicio. A clareira de inicio (disco de `start_clear_radius`) e livre, andavel e suave: declive <= `start_max_slope_deg` (dados), em qualquer altura. Toda medida de altura e relativa ao chao no ponto (`get_ground_height`), distancias de posicao sao no plano XZ e "longe do inicio em altura" e relativo ao chao da origem.
- `get_ground_height(x, z)` vale em todo o mundo: chao no andavel, rocha no penhasco, **leito** no rio, **tabuleiro** na ponte, fundo raso no vau. A superficie da agua e `get_water_level`.
- `is_clear` e `find_path` seguem no plano XZ (o `y` dos pontos de entrada e ignorado); os pontos devolvidos por `find_path` tem `y` = altura do chao.
- `reset_to`, `player_pos` e `enemies` do cenario ignoram o `y` e poem a unidade no chao. Comandos com ponto (`command_move`, `command_attack_move`, `cast_q`, `cast_flash`, ...) usam so x e z do ponto.
- O chao visual e geometria de verdade (vertices na altura do chao), nao deslocamento no shader, e leva as mascaras por vertice (abaixo). Assim o teste le o relevo e as mascaras na CPU.
- **O relevo tapa a visao** (D-117, rodada 2): linha de visao 3D do olho dela (chao + `eye_height`) ao alvo (chao + `target_height`); se o chao (topo, crista, penhasco) passa acima da linha, o alvo fica escondido. Obstaculos (rocha, ruina, bosque, mata) continuam como celulas que tapam (`is_cell_blocked`); encosta andavel nao vira celula que tapa (senao o vale visto de cima sumiria). Rio nao tapa.

## Testes

| Arquivo | O que prova | Hoje |
| --- | --- | --- |
| `tests/kiting/test_relevo.gd` | Dados do relevo e das regras; `relief`/`rivers` no mundo; `get_slope_deg`; desnivel andavel e total; chao liso; sem patamares/grade; colinas e vales; declive decide onde se anda; encostas reais e penhascos; penhasco tapa, colina nao (no mapa); caminhos de ponta a ponta sobre o relevo; rampa perto de cada penhasco; rios encaixados e descendo; margens suaves; vaus rasos e pontes no vale fundo; itens assentados e inclinados; itens pelas regras de altura/declive/agua; sem grade, com aglomerados e variacao; cor do chao; determinismo; consultas novas sem alocacao. | vermelho |
| `tests/kiting/test_relevo_jogo.gd` | `Chao3D` com relevo e mascaras; decoracao assentada; heroina no chao em qualquer altura; sobe e desce encosta andando; inimigos e coletaveis no chao; projetil segue o chao e acerta entre alturas diferentes; camera acompanha a altura; colina nao tapa a visao; penhasco tapa. | vermelho |

Rodar: `.\scripts\test.ps1 -Filter relevo`. As sementes sao as da D-115 (7001..7006; jogo: `map_seed` 1001).

## 1. Dados

### `res://data/terreno/semantico/kiting.tres` (`SemanticMapRules`), grupo novo "Relevo"

| Propriedade | Tipo | Regra |
| --- | --- | --- |
| `relief_range` | `Vector2` | `x` em [7; 9], `y` em [11; 13] m: desnivel do mundo andavel fica entre eles (+-0,5) |
| `max_walk_slope_deg` | `float` | [25; 30] (~28): declive maximo andavel |
| `max_cliff_detour` | `float` | [20; 80] m: do pe ao topo de um penhasco, caminho <= reta + isto (rampa perto) |
| `ford_max_depth` | `float` | [0,1; 0,5] m: agua acima do fundo no vau |
| `bank_max_slope_deg` | `float` | [5; 20] e < `max_walk_slope_deg`: margem andavel a <= 3 m da agua |
| `wet_distance` | `float` | [3; 12] m: umidade 1 na agua, 0 a esta distancia |
| `river_min_drop` | `float` | [0,5; 6] m: queda minima da nascente a foz |
| `relief_frequency` | `float` | [0,004; 0,03] 1/m: escala maior do ruido (formas de dezenas de metros) |
| `relief_octaves` | `int` | [3; 6]: escalas do ruido |
| `start_max_slope_deg` | `float` | [2; 8] graus e < `max_walk_slope_deg`: declive maximo da clareira de inicio (substitui "chao 0") |

### `res://data/nevoa.tres` (`FogParams`), propriedades novas

| Propriedade | Tipo | Regra |
| --- | --- | --- |
| `eye_height` | `float` | [1,2; 2,0] m: altura do olho dela acima do chao na linha de visao |
| `target_height` | `float` | [0,2; 1,0] m: altura do ponto-alvo acima do chao |

### `PlacementRule` (`res://src/core/placement_rule.gd`), propriedades novas (todas as regras do `kiting.tres`)

| Propriedade | Tipo | Regra |
| --- | --- | --- |
| `slope_range` | `Vector2` | graus, 0 <= x <= y <= 90 (padrao sugerido (0, 90)) |
| `height_range` | `Vector2` | altura normalizada pelo `relief` do mundo, 0 <= x <= y <= 1 |
| `water_distance` | `Vector2` | m ate a agua, 0 <= x <= y |
| `tilt_max_deg` | `float` | [0; 10] (leve inclinacao; `test_decoracao_kiting` exige eixo Y . cima >= 0,98) |
| `cluster` | `float` | [0; 1]: forca do ruido de densidade (aglomerados) |

Por etiqueta de asset (D-117 item 4): toda regra com `junco` tem `water_distance.y <= 4`; ha regra com `pedra` em `slope_range.x >= 15` **ou** `height_range.x >= 0,6`; toda regra com `arvore` tem `slope_range.y <= 22` e `height_range.y <= 0,85`; toda regra com `flor` tem `slope_range.y <= 10`. Pelo menos uma regra com `tilt_max_deg > 0` e uma com `cluster > 0`.

## 2. Gerador e `TerrainMap`

`SemanticMapGenerator.generate_world(rules, library, seed)` (D-115) ganha chaves:
- `"relief"`: `Vector2(min, max)` da altura do chao no mundo (+-0,5 m das amostras de 1 m).
- `"rivers"`: `Array` de `PackedVector3Array`, um por rio, eixo da nascente a foz, pontos a <= 4 m, `y` = nivel da agua.
- `"items"`: cada item ganha `"tilt"` (graus); `y` de itens e bloqueios com regra = chao no ponto, em [chao - 0,3; chao + 0,05] (pontes ficam de fora).
- `"crossings"`: `a` e `b` com `y` = chao (+-0,1).

`static func ground_color(world: Dictionary, x: float, z: float) -> Color`: cor final do chao (albedo, antes da luz) que o shader do chao reproduz.

`TerrainMap`: `is_visible_from(eye: Vector3, target: Vector3) -> bool` (linha de visao 3D: falso se o chao passa acima do segmento ou se o segmento cruza celula que tapa; sem alocacao, entra na checagem de consultas). `FogOfWar.is_point_visible(x, z)` = dentro do raio **e** `map.is_visible_from(heroina + eye_height acima do chao dela, (x, chao(x, z) + target_height, z))`.

`TerrainMap`: `get_slope_deg(x, z) -> float` (declive do chao em graus; +-2,5 do medido por diferencas de 0,25 m em >= 98 % dos pontos andaveis) e `get_water_level(x, z) -> float` (superficie da agua; nos pontos do eixo do rio = `y` do eixo; fora da agua pode devolver `-INF`). As duas sem alocacao (mesma regra das consultas da D-115: `OBJECT_COUNT` parado, <= 150 ms em 4.000 chamadas, sem `.new(`, `Array(`, `.append(` etc. no corpo).

## 3. Regras medidas (`test_relevo.gd`)

Amostras de 1 m no mundo. Declive medido = diferencas centrais de 0,25 m; "declive pela grade" = diferencas das amostras de 1 m (para penhascos). `max` = `max_walk_slope_deg`.

- **Desnivel**: (max - min) das alturas andaveis em `relief_range` (+-0,5); total (todas as amostras) entre `relief_range.x - 0,5` e `1,6 x relief_range.y`.
- **Liso**: entre pontos andaveis a 0,25 m, |dh| <= 0,25 x tan(max + 2) + 0,01; segunda diferenca |h2 - 2 h1 + h0| <= 0,05 (sem quebras).
- **Sem grade/patamares** (fora do disco de inicio + 2 m): nenhuma faixa de 0,1 m de altura tem > 4 % do chao andavel; dos pontos andaveis com declive pela grade >= 5 graus, <= 2 % tem declive local < 0,5 grau (celula plana num degrau).
- **Colinas e vales**: grade de 4 m longe da borda; maximo local com destaque >= 1 m sobre a media do anel de 16 m: >= 4 colinas; minimo local analogo: >= 3 vales.
- **Declive**: todo ponto andavel (fora de vau/ponte) com declive <= max + 2; >= 3 % do chao andavel com declive >= 10 graus; penhasco (nao andavel, fora da agua, declive pela grade >= max + 10) em >= 0,1 % do interior do mundo.
- **Encosta nao e celula que tapa**: >= 99 % das celulas de encosta andavel (10 graus <= declive <= max - 2, celula toda andavel) com `is_cell_blocked` falso.
- **Linha de visao 3D** (`test_relevo_tapa_a_linha_de_visao`, sementes 7001-7003, pares andaveis a 5-12 m): chao >= 0,3 m acima da linha olho -> alvo: `is_visible_from` falso (>= 5 casos por semente); linha >= 0,3 m acima do chao e sem celula que tapa: verdadeiro (>= 20 casos), incluindo >= 3 casos de vale visto de cima (alvo >= 2 m abaixo).
- **Caminhos sobre o relevo** (sementes 7001, 7002; 8 pares a >= 60 m com desnivel >= `relief_range.x / 2`): `find_path` chega (<= 0,5 m), pontos com `y` = chao (+-0,1), cada trecho amostrado a cada 0,5 m e andavel e nao sobe/desce mais que tan(max + 2) por metro (sem penhasco), comprimento <= 2,5 x reta + 10 m.
- **Rampa perto do penhasco** (3 penhascos por semente, 3 sementes): pe e topo andaveis a 2-6 m do penhasco, desnivel >= 1,5 m: `find_path` do pe ao topo <= reta + `max_cliff_detour`.
- **Rios encaixados**: `rivers` nao vazio; eixo sobre agua (+-1,5 m); `get_water_level` no eixo = `y`; `y` nunca sobe mais de 0,02 m de um ponto ao seguinte; queda total >= `river_min_drop`; leito (`get_ground_height`) >= 0,2 m abaixo da agua fora das travessias; toda amostra andavel a <= 6 m do eixo (fora das travessias) com chao >= agua + 0,1; nivel mediano dos rios abaixo do percentil 35 das alturas andaveis (fundo dos vales).
- **Margens**: pontos andaveis a <= 3 m da agua (fora das travessias) com declive <= `bank_max_slope_deg` + 2.
- **Vaus e pontes**: vau com 0 <= agua - fundo <= `ford_max_depth`; ponte com tabuleiro >= agua + 0,5 e reto de margem a margem (+-0,3 a 1/4, 1/2, 3/4); nas 6 sementes, (margem - agua) media das pontes > a dos vaus + 0,5 m.
- **Itens assentados**: ver secao 2; >= 1 item em chao com |altura| >= 1 m; `tilt` <= `tilt_max_deg` da regra; >= 5 itens com `tilt` > 0,5 por semente.
- **Itens pelas regras**: cada item com regra fica no `slope_range` (+-3 graus), `height_range` (+-0,03) e `water_distance` (+-1,5 m) da regra; por etiqueta: juncos a <= 3 m da agua em media; pedras com declive medio >= o dos itens + 3 graus **ou** altura media >= 0,6; flores com declive medio <= 8; arvores com altura media < 0,75; o mundo tem itens das 4 etiquetas.
- **Sem grade, aglomerados, variacao**: para grades de 0,5/1/2 m, <= 15 % dos itens com x e z na grade (+-0,05); >= 90 % de x distintos (0,01 m); `min_spacing` por regra; regra com >= 10 itens varia escala (cv >= 0,05, se `scale_range` nao e fixo) e giro (>= 5 faixas de 10 graus); a regra com `cluster > 0` mais aglomerada tem indice de dispersao (variancia/media das contagens em quadrados de 8 m dentro do tipo da regra) >= 1,3.
- **Cor do chao** (`ground_color`, semente 7001, amostras andaveis de 2 m): luma <= maior luma dos tipos andaveis + 0,08 (legibilidade D-107); perto da agua (<= 3 m) mais escuro (luma >= 0,01 abaixo) e mais verde (g/(r+g+b) >= 0,005 acima) que longe (>= 15 m); encosta (>= 18 graus) mais perto da cor `rocha` que o plano (<= 4 graus) por >= 0,01; penhasco a <= 0,08 da cor `rocha`; chao plano e seco: 20 % mais alto e 20 % mais baixo com cor media diferente (>= 0,015); grama plana e seca com desvio de luma >= 0,005 (ruido).
- **Determinismo**: mesma semente, mesmas alturas (400 pontos) e mesmos `rivers`; sementes diferentes mudam a altura (> 0,1 m) em >= 50 % dos pontos.

## 4. Jogo (`test_relevo_jogo.gd`, `map_seed` 1001 e seguintes)

Busca robusta (rodada 3): os testes que precisam de geometria (encosta, ponto alto, par heroina/atirador, crista, encosta aberta, vale) procuram ate 110 m da origem e, se a semente da vez nao tiver o caso, tentam as sementes 1001..1005 (`SEARCH_SEEDS`), um modo por vez na arvore. Num mundo plano falham com "nenhum caso ... (mundo plano)".

- **`Chao3D`**: os vertices na janela de 60 m em ponto andavel tem `y` = chao (+-0,12); os vertices vao de min a max com >= 80 % de `relief_range.x`; `ARRAY_COLOR` por vertice com as mascaras **R = (h - relief.x) / (relief.y - relief.x)** (+-0,05), **G = clamp(declive / 45, 0, 1)** (+-0,12), **B = clamp(1 - distancia da agua / `wet_distance`, 0, 1)** (+-0,1); o shader do chao le `COLOR`. Orcamento da D-115 (<= 2 draws, <= 60.000 triangulos) continua.
- **`Decoracao3D`**: cada instancia com origem em [chao - 0,3; chao + 0,05]; alguma em chao com |altura| >= 1 m.
- **Heroina**: `reset_to(Vector3(x, 0, z))` e `player_pos` poem no chao (+-0,1) em pontos com |altura| >= 2 m.
- **Encosta**: reta andavel de 12 m subindo >= 2 m (achada pelo teste): ela sobe e desce com `command_move`, em todo frame no andavel, no chao (+-0,1) e sem variar a altura mais que velocidade/60 x tan(max + 2) + 0,02; chega em 1,6 x o tempo da reta + 1 s.
- **Inimigos**: inimigo do cenario num ponto alto nasce no chao; inimigos da fase 3 em volta dela (num ponto alto) andando 2 s ficam no chao (+-0,15) e algum fica em |y| >= 0,5.
- **Coletaveis**: com ela num ponto alto (>= 3 m), em 1,2 s os itens disponiveis ficam no chao (+-0,05) e algum em |y| >= 0,5.
- **Projeteis**: atirador a 0,8 x `ranged_attack_range`, desnivel >= 1 m, reta livre: a altura de cada projetil sobre o chao fica a +-0,35 m da altura com que saiu e nunca abaixo de 0,05; ela leva o acerto.
- **Camera**: num ponto a >= 3 m de altura, (y da camera - y dela) igual ao do inicio (+-0,5) e o foco (raio central no plano da altura dela) a < 1,5 m dela.
- **Nevoa sobre o relevo** (heroina em pontos andaveis espalhados de 24 a 110 m da origem, alvos a 0,5/0,75/1 x (raio - 2 m) em 16 direcoes, alturas de `nevoa.tres`): crista/topo/penhasco >= 0,3 m acima da linha -> `is_point_visible` falso; linha livre (>= 0,3 m acima do chao, sem celula que tapa) -> verdadeiro; vale visto de cima (alvo >= 2 m abaixo, linha livre) -> verdadeiro. Precisa achar >= 1 caso de cada.

## Testes travados ajustados (D-117)

### Rodada 2 (declive em todo lugar e relevo tapando a visao)

- `test_mundo_aberto.gd`: `test_inicio_livre_e_plano` vira `test_inicio_livre_e_suave`: livre, andavel e declive <= `start_max_slope_deg` + 1 grau de folga de medida (antes: chao 0 +-0,05).
- `test_mundo_aberto_jogo.gd`: `test_rio_nao_tapa_a_visao` so usa pontos com o relevo >= 0,3 m abaixo da linha de visao (alturas de `nevoa.tres`).
- `test_mapa_kiting.gd`: `test_clareira_central_plana_e_livre` (agora `test_clareira_central_suave_e_livre`): o quadrado `|x|, |z| <= 15` continua livre e andavel, com declive <= `start_max_slope_deg` + 1 (antes y = 0).
- `test_camera_kiting.gd`: focos da camera livre no plano do chao da heroina (`_floor_y`), nao em y = 0; `_entry` so exige caminho andavel; pontas na altura do chao.
- `test_nevoa_guerra.gd`: inimigos e projetil postos no chao (`_on_ground`), nao em y = 0.
- `test_monstros_d105.gd`: "gosma no alto no meio do voo" mede altura sobre o chao.
- `test_kit_jogavel.gd`: Flash compara a posicao no plano XZ (o destino fica no chao inclinado).
- `test_animacoes_fx.gd`: altura maxima dos efeitos medida sobre o chao.
- `test_iluminacao_cinematica.gd` / `test_iluminacao_efeitos.gd`: o "chao" da camera (nevoa volumetrica, DoF) e o plano na altura dela, e os pontos da area de jogo ficam na altura do chao.
- `test_relevo.gd` / `test_relevo_jogo.gd`: "colina nao tapa" e "penhasco e celula que tapa" saem; entram a linha de visao 3D (mapa e nevoa) e "encosta nao e celula que tapa"; alturas "diferentes de 0" viram "diferentes da altura do chao do inicio".
- Cenarios `tests/scenarios/kiting/*.json`: cliques com `"ground": [x, z]` (em vez de `world` com y = 0) e posicoes com `op: "approx_xz"`. **Exige do runner** (`harness/scenario/scenario_runner.gd`): `click` com `ground` = ponto `(x, get_ground_height(x, z), z)` da raiz da cena; operador `approx_xz` = distancia em x/z de dois Vector3 <= `tol`. `tests/scenarios/README.md` documenta os dois.

### Rodada 1

- `tests/kiting/test_mundo_aberto.gd`: `test_inicio_livre_e_mundo_plano` vira `test_inicio_livre_e_plano`; sai o bloco "Mundo plano: todo ponto andavel tem chao 0" (contradiz a D-117). A clareira de inicio continua andavel e em y = 0 (+-0,05).
- `tests/kiting/test_mundo_aberto_jogo.gd`: o foco da camera (`_focus`) e medido no plano da altura da heroina, nao em y = 0 (a camera acompanha a altura). Vale para blocos ativos e camera longe/nos cantos.
- `tests/kiting/test_mapa_kiting.gd`: `_nearest_flat` (alvos da camera) aceita ponto andavel em qualquer altura (o "plano" vinha das plataformas da D-074); `_obstacle_crossings` exige A e B na mesma altura (+-0,5 m) em vez de y = 0. Os limites de altura por frame (0,12 m), chao (+-0,15) e a clareira central em y = 0 nao mudaram.
- `tests/kiting/test_nevoa_guerra.gd`: `_flat` dos casos de linha de visao vira so "andavel" (antes andavel e y = 0); o que e medido (celula que tapa esconde o ponto atras) nao mudou.
- `tests/kiting/test_decoracao_kiting.gd`: a faixa de altura da natureza ([-0,2; 2,5] m) passa a ser medida acima do chao no ponto da instancia, nao em y absoluto.
- Nenhum outro limite foi afrouxado. Os orcamentos da D-115 (tempo de geracao, `find_path`, consultas sem alocacao, blocos, triangulos, frame ao cruzar blocos) continuam valendo com o relevo.

## Perguntas para o usuario/gerente

1. (Respondida: inicio suave, com declive leve; nada assume y = 0.) Faixa proposta de `start_max_slope_deg`: [2; 8] graus.
2. Os numeros propostos (desnivel 7-13 m, declive 25-30 graus, 3 % do chao em encosta >= 10 graus, 0,1 % de penhasco, 4 colinas e 3 vales, rampa a <= `max_cliff_detour`) sao proposta do testador sobre a proposta do gerente na D-117.
3. Chao como malha com vertices na altura e mascaras em `COLOR` (CPU) em vez de deslocamento no shader: confirma? A outra opcao nao e testavel na CPU sem uma API de leitura.
4. (Respondida: o relevo tapa.) Alturas propostas: olho em [1,2; 2,0] m, alvo em [0,2; 1,0] m acima do chao.

## Rodada 4: bordas sem degraus, relevo legivel, marcador de alcance (D-117, D-123)

### Dados novos em `kiting.tres` (`SemanticMapRules`)

| Propriedade | Tipo | Regra |
| --- | --- | --- |
| `edge_sharpness` | `float` | [1; 2]: expoente da afiacao dos pesos dos tipos no shader do chao (uniform `edge_sharpness`; era `pow(..., 4)` fixo) |
| `edge_min_width` | `float` | [0,5; 3] m: largura minima da transicao entre tipos (fracao de 0,8 a 0,2) |
| `relief_shade_dir` | `Vector3` | normalizada, `y` em [0,3; 0,9]: direcao do chao para a luz do sombreado embutido no chao |
| `relief_shade_contrast` | `float` | [1,25; 2]: luma media das encostas (>= 12 graus) de frente para `relief_shade_dir` / de costas |
| `relief_height_contrast` | `float` | [1,08; 1,5]: luma media dos 15 % mais altos / 15 % mais baixos (chao plano <= 8 graus e seco, >= `wet_distance` da agua) |
| `min_ground_luma` | `float` | [0,04; 0,1]: >= 99 % do chao andavel com luma de `ground_color` acima disto |

### API nova

- `SemanticMapGenerator.blend_weights(world: Dictionary, x: float, z: float) -> Dictionary` (`{id do tipo: peso}`, soma 1): os pesos de mistura que o shader do chao usa em (x, z), ja com a afiacao (`edge_sharpness`). Sugestao para tirar o degrau: mascaras com pesos reais do campo (ou desfoque de 2-3 texels antes da GPU) e afiacao fraca.
- Shader do chao: uniform `edge_sharpness` = dados; nenhum `pow(..., N)` com N fixo >= 3.
- `ground_color` (contrato de antes) passa a trazer o sombreado do relevo (por `relief_shade_dir` e altura). Assim a leitura do relevo nao depende da luz da cena nem da hora do ciclo dia/noite.
- `Player/RangeMarker` continua `MeshInstance3D` (mudanca minima em `player.gd`/`player.tscn`, liberada pela gerencia). Basta uma das duas: (a) cada vertice do anel no mundo fica em [chao - 0,02; chao + 0,3]; (b) o material do anel desenha sem teste de profundidade (`no_depth_test` / `depth_test_disabled`).

### Testes novos

- `test_relevo.gd::test_dados_das_bordas_e_da_leitura_do_relevo`: faixas acima.
- `test_relevo.gd::test_bordas_entre_tipos_de_chao_sem_degraus`: semente 7001, ate 40 bordas entre agua/trilha/rocha/grama (a >= 8 m uma da outra, >= 10 medidas). 24 linhas paralelas a cada 0,25 m; em cada uma, o ponto onde o peso de A passa o de B (busca de 0,05 m em +-3 m). A borda passa se a segunda diferenca desses pontos e <= 0,2 m e a transicao e >= `edge_min_width`. Pelo menos 90 % das bordas passam (folga para juncao de 3 tipos).
- `test_relevo.gd::test_relevo_legivel_pelo_sombreado_do_chao`: contrastes e luma minima acima, com `ground_color` (independe da luz da cena).
- `test_relevo_jogo.gd::test_shader_do_chao_sem_afiacao_forte_das_mascaras`: uniform `edge_sharpness` = dados; sem `pow` fixo >= 3 no codigo do shader do `Chao3D`.
- `test_relevo_jogo.gd::test_marcador_de_alcance_nao_fica_enterrado_no_relevo`: heroina num ponto onde o chao no raio de alcance varia >= 0,8 m (busca em `SEARCH_SEEDS`); vale a regra do `RangeMarker` acima.

### Ajuste de teste

- `test_monstros_d105.gd::test_projetil_atordoante_parado_atordoa_1s_e_nao_conta_acerto`: o disparo sai do chao no ponto. A posicao esperada usa a direcao no plano XZ (antes a direcao 3D vinha de um ponto em y = 0).

### Decisao registrada pela gerencia

- Canteiros com menos plantas e arvores, por custo (commit `3a1e565`): 70 -> 48 e 12 -> 8. Aceito; os orcamentos da D-115 e da D-107 nao mudam.

## Rodada 6: rebase sobre o main com a D-129 e noite mais clara

### D-129 + D-117 (sem contradicao)

- `CONTRATO_mundo_aberto.md`: vale a regra da D-129 (todos os blocos montados no carregamento, bloco inativo escondido) **e** o foco da camera da D-117 (raio central no plano da altura da heroina). `Blocos.update_focus(f: Vector2)` recebe o foco ja no plano XZ; o modo calcula esse foco na altura da heroina.
- Orcamentos: valem os da D-129 (draws na tela, nos por pares bloco/modelo). O `Chao3D` continua com <= 2 draws e <= 60.000 triangulos, mesmo se o relevo for dividido por bloco (D-129 item 5: sem interpolacao de fisica tambem no chao).
- Sem custo por frame: a D-129 (troca so de visibilidade) e a base de `OBJECT_COUNT` do main valem sobre o relevo. Os testes da D-117 nao criam nada por frame.
- `test_relevo_jogo.gd` conta so as instancias **visiveis** (`Deco.instances`, D-129 item 4) para "decoracao assentada no chao".
- `test_animacoes_fx.gd`: o main tirou `_watch`; o ajuste de altura da D-117 nesse arquivo saiu junto, porque nao ha mais medida de altura la.

### Noite mais clara (D-117, ajuste de 2026-12-17; D-125)

Dados novos em `res://data/dia_noite.tres` (`DayNightParams`), todos em luminancia **linear**:

| Propriedade | Faixa | Regra |
| --- | --- | --- |
| `night_min_ground_luma` | [0,015; 0,05] | na hora mais escura do ciclo, >= 95 % do chao andavel (quadrado de 60 m em volta do inicio, passo 2 m) com albedo(`ground_color`) x (ambiente + luar x max(0, n . l)) >= isto |
| `night_slope_contrast` | [1,15; 1,8] | media das encostas (>= 12 graus) de frente para a lua / de costas, nessa luz |
| `night_marker_contrast` | [3; 10] | luminancia de cada cor de leitura (ALCANCE, TIME_INIMIGO, TIME_ALIADO, DANO; materiais sem sombreamento, D-125) / p95 do chao iluminado |

A hora mais escura e o menor `DN.light_index` do ciclo, em passos de 1 s. A luz vem da cena (Sol, `WorldEnvironment`) depois de `set_match_time`. A luz quente da heroina nao entra na conta (e "fora da luz da heroina").

Teste: `test_relevo_jogo.gd::test_noite_mais_escura_chao_e_encostas_aparecem`. Hoje falha por faltar `night_min_ground_luma` nos dados. Com os dados, o luar atual deixaria o chao em ~0,01 (linear).
