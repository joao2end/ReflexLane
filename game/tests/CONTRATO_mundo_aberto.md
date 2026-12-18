# Contrato: Kiting em mundo aberto (D-115)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-115** (mundo aberto continuo, ~250 x 250 m, gerado a cada partida pelo gerador semantico com semente, agora tambem a geometria de jogo; regioes laje/grama/trilha/rio/rocha/clareira/floresta; rios so se cruzam por vaus e pontes; afloramentos, ruinas e bosques bloqueiam; bordas naturais sem muro quadrado; area andavel conectada, sem becos estreitos nem bolsoes sem saida, sempre com espaco para desviar; inimigos surgem em volta da heroina fora da visao e vem ate ela; fases, submodos, Survivor e coletaveis continuam, perto dela; camera LoL; blocos com ativacao por distancia e instancias em lote; balanceamento por bots refeito), D-107 (gerador semantico, semente, tipos, regras de colocacao: ampliada), D-070/D-074 (arena fechada: substituidas), D-086 (camera LoL), D-093/D-096 (coletaveis e submodos), D-075/D-078 (nevoa), D-104 (estilo B), D-105 (E e escudo: paredes nao servem mais ao E), D-055 (alvos do balanceamento), D-002 (performance).

**Leituras do testador** (o gerente/usuario pode mudar; ver "Perguntas"):
- O rio da D-115 e o tipo de terreno `agua` que ja existe (D-107). Entra o tipo novo `floresta`.
- A heroina comeca na origem (0, 0), no meio de uma clareira de inicio livre (raio em dados) que contem o quadrado antigo `|x|, |z| <= 15`: os cenarios e testes antigos (inimigos em +-10/12,5) continuam valendo.
- O mundo e plano para o jogo: todo ponto andavel tem altura de chao 0 (+-0,05). As plataformas e rampas da D-074 saem. **Substituida pela D-117** (relevo): nenhum ponto assume y = 0, nem o inicio (clareira suave); ver `CONTRATO_relevo.md`.
- Rio nao tapa a visao (nevoa): so rocha, ruina, bosque, penhasco e mata fechada tapam.
- As paredes deixam de ter colisao obrigatoria (o E virou escudo na D-105); o caminho continua sendo so o `TerrainMap`.
- Item coletavel disponivel que fica longe demais da heroina e recolocado perto dela.

## Testes

| Arquivo | O que prova | Hoje |
| --- | --- | --- |
| `tests/kiting/test_mundo_aberto.gd` | Dados do mundo; `generate_world` por semente (tipos, rios com vaus/pontes, obstaculos, bordas naturais irregulares, inicio livre, determinismo); garantias de navegacao em 6 sementes (um componente, largura minima, sem bolsoes, rota de fuga, caminho em tempo limitado, consultas sem alocacao); tempo de geracao. | vermelho |
| `tests/kiting/test_mundo_aberto_jogo.gd` | O modo no mundo: semente -> mundo, sem layout fixo; blocos ativos por distancia da camera, so a geometria dos blocos ativos, orcamentos ao atravessar o mundo, sem alocacao por frame; inimigos em anel fora da visao, alcancaveis, que chegam nela (fases e Survivor), longe da origem tambem; submodos; coletaveis espalhados perto dela, respawn e recolocacao; camera sem limite de arena; nevoa no mundo inteiro (janela que segue a heroina; rio nao tapa); separacao so em ponto andavel. | vermelho |
| `tests/balanceamento/test_balanceamento_mundo_aberto.gd` | O harness de balanceamento no mundo aberto: semente do mapa por partida (deterministica, so 2 mapas fixos via `map_seeds`), bot sem arena fixa, Survivor no runner. As metas de D-055/D-096 continuam nos arquivos de balanceamento de antes, agora rodando no mundo aberto. | vermelho |
| `tests/_support/mundo_aberto.gd` | Apoio (nao e teste): grade andavel, componentes, distancias (chanfro 1/raiz 2), geodesica com fila de baldes. | — |

Rodar: `.\scripts\test.ps1 -Filter mundo_aberto` (os tres arquivos). `-Dir res://tests/kiting/` e `-Filter balanceamento` continuam valendo.

## 1. Dados

### `res://data/terreno/semantico/kiting.tres` (`SemanticMapRules`), grupo novo "Mundo"

| Propriedade | Tipo | Regra |
| --- | --- | --- |
| `world_size` | `Vector2` | cada lado em [230; 270] m; `world_size / chunk_size` inteiro nos dois eixos |
| `chunk_size` | `float` | [16; 64] m |
| `chunk_active_radius` | `float` | [57; 96] m (57 = cobre a janela de teste de 40 m de meio-lado) |
| `border_width` | `float` | [4; 24] m: faixa da borda do mundo sem nenhum ponto andavel |
| `min_corridor_width` | `float` | [2,5; 6] m, medida no espaco dos centros (`is_walkable` ja desconta o corpo) |
| `pocket_neck_width` | `float` | [`min_corridor_width` + 1; 16] m |
| `min_pocket_area` | `float` | [100; 1500] m2 |
| `escape_radius` | `float` | [2,5; 8] m: raio livre de um "ponto aberto" (da para desviar em qualquer direcao) |
| `escape_reach` | `float` | [3; 16] m: distancia maxima (andando) de qualquer ponto ate um ponto aberto |
| `start_clear_radius` | `float` | [21,3; 32] m: disco livre em volta do inicio (contem o quadrado `|x|,|z| <= 15`) |
| `max_world_generation_ms` | `float` | (0; 4000]: orcamento do `generate_world` no headless |
| `max_path_ms` | `float` | (0; 16]: orcamento de um `find_path` atravessando o mundo |

Tipos de terreno: os 6 da D-107 (`agua` = rio) mais **`floresta`** (`TerrainType`): matiz em [0,25; 0,55] ou saturacao < 0,15, V <= 0,4, cor distinta dos outros (RGB >= 0,03); se `walkable = true`, as regras de legibilidade do chao andavel da D-107 (luminancia >= 0,2 abaixo de time/alcance; matiz longe do vermelho se saturada).

### `res://data/kiting_mundo.tres` (novo, `KitingWorldParams`, `res://src/core/kiting_world_params.gd`)

| Propriedade | Tipo | Regra |
| --- | --- | --- |
| `spawn_ring` | `Vector2` | metros **alem** do raio de visao: `x` em [1; 6], `y` em [`x` + 2; 20] |
| `spawn_path_factor` | `float` | [1,2; 3]: caminho ate ela <= fator x distancia reta + 2 m |
| `spawn_min_spread_deg` | `float` | [60; 180]: com 2+ inimigos, o menor arco (visto da heroina) que contem todos tem pelo menos isso |

O modo le o recurso por `load()`/`preload()` (o mesmo objeto em cache): o teste muda o valor no recurso antes de criar o modo.

### `res://data/coletaveis_kiting.tres` (`PickupSet`)

- `spawns`: cada entrada vira so `{"item": id}` (os pontos fixos `x`/`z` saem; um item por entrada, mesma ordem).
- Novos: `scatter_distance: Vector2` (m da heroina: `x` em [4; 15], `y` em [`x` + 6; 40]), `scatter_spacing: float` ([4; 12] m entre itens disponiveis), `recall_distance: float` ([`scatter_distance.y` + 10; 120] m).

## 2. Gerador: `SemanticMapGenerator.generate_world`

```gdscript
static func generate_world(rules: SemanticMapRules, library: TerrainLibrary, seed: int) -> Dictionary
```

Chaves:
- `"seed"` (int), `"start"` (`Vector3.ZERO`).
- `"map"`: o `TerrainMap` do mundo (`bounds` = `Rect2(-world_size/2, world_size)`; `is_walkable`, `get_ground_height`, `is_clear`, `find_path`, `is_cell_blocked(i, j)` = celula que **tapa a visao**, `get_cell_size()`).
- `"field"`: `TerrainField` (`type_at`, `weights_at`, `get_rect()` contendo os `bounds`).
- `"items"`: decoracao (nao bloqueia), formato da D-107 (`m, x, z, y, rot, scale, t, rule`).
- `"blockers"`: visual dos obstaculos e da borda (rocha, ruina, bosque, penhasco, mata), mesmo formato de item (`rule` pode ser `""`).
- `"obstacles"`: `[{"kind": "rocha"|"ruina"|"bosque", "pos": Vector3, "radius": float}]` (afloramentos, ruinas e bosques dentro do mundo).
- `"crossings"`: `[{"kind": "vau"|"ponte", "a": Vector3, "b": Vector3, "width": float}]` (de margem a margem).

`SemanticMapGenerator.generate(layout, ...)` da D-107 continua (API das regras de colocacao; os testes da D-107 usam o layout `kiting_futurista.json` como exemplo). O modo nao usa mais o layout.

### Regras (por semente; sementes 7001..7006, `test_mundo_aberto.gd`)

- **Tamanho**: `map.bounds` = `world_size` centrado na origem.
- **Regioes**: os 7 tipos (`laje, grama, trilha, agua, rocha, clareira, floresta`) aparecem, cada um em >= 0,5 % das amostras de 2 m do mundo.
- **Rios**: agua em >= 1 % do mundo; nenhuma amostra de agua (1 m) andavel, exceto a ate `width/2 + 1` m do segmento `a-b` de uma travessia. >= 2 travessias; cada uma com `a`, `b` e o meio andaveis, `is_clear(a, b)`, o meio sobre `agua`, e `kind` em {vau, ponte}. Nas 6 sementes aparecem os dois tipos.
- **Obstaculos**: >= 15 por semente, >= 1 de cada tipo; o centro de cada um nao e andavel e a celula dele tapa a visao. **Perto do inicio**: >= 3 obstaculos com centro entre `start_clear_radius` e 40 m da origem (o treino comeca com onde kitar em volta).
- **Bordas naturais**: nenhum ponto andavel (grade de 1 m) a menos de `border_width` da borda; na faixa, o tipo e `rocha` (penhasco), `agua` (agua funda) ou `floresta` (mata fechada); por semente >= 2 desses com >= 10 % da faixa cada; nas 6 sementes, os 3. **Sem muro quadrado**: em cada lado, a distancia da borda ate o primeiro ponto andavel (linhas a cada 2 m, ate 60 m para dentro) tem desvio padrao >= 1,5 m e amplitude >= 6 m.
- **Inicio livre**: todo ponto a ate `start_clear_radius` da origem e andavel, com declive <= `start_max_slope_deg` (D-117; era chao 0); nenhum obstaculo nem pegada de item/bloqueio la dentro.
- ~~**Plano**: todo ponto andavel com chao 0 (+-0,05).~~ Saiu com a D-117 (relevo, `CONTRATO_relevo.md`).
- **Deterministico**: mesma semente, mesmo mapa (andavel em 2 m), mesmos itens/bloqueios/obstaculos/travessias; sementes diferentes, >= 10 % das amostras andaveis de 2 m diferentes e obstaculos diferentes (sem layout fixo).
- **Tempo**: mediana de 3 sementes (depois de um aquecimento) <= `max_world_generation_ms`.

## 3. Navegacao (6 sementes, grade de 1 m nos `bounds`, centro de cada metro)

`W` = amostras andaveis. `C(p)` = distancia (chanfro 1/raiz 2, em m) de `p` ate a amostra nao andavel mais perto, menos 0,5 (fora da grade conta como nao andavel). Folga de amostragem `TOL` = 1 m.

1. **Um componente**: o maior componente 4-conexo de `W` tem tudo, salvo ruido de amostragem: nenhum outro componente com >= 3 amostras e no total <= 0,05 % de `W`.
2. **Largura minima** (`w = min_corridor_width`): `Q = {C >= w/2}` (centros de discos de diametro `w` inteiros no andavel). (a) todo `p` de `W` fica a <= `w/2 + TOL` de `Q`; (b) **sem gargalo**: todo `p` de `W` fica a <= `w/2 + TOL` do **maior componente 8-conexo** de `Q` (nada so se alcanca por passagem mais estreita que `w`).
3. **Sem bolsoes pequenos**: `E = {C >= pocket_neck_width/2}`; cada ponto de `W` a <= `pocket_neck_width/2 + TOL` de `E` ganha o componente 8-conexo de `E` mais perto. Todo componente que nao e o maior tem area (pontos que ganhou) >= `min_pocket_area`. Ou seja: nenhuma area aberta pequena atras de uma passagem mais estreita que `pocket_neck_width`.
4. **Rota de fuga**: `O = {C >= escape_radius}`; distancia andando (8 vizinhos, pesos 1 e 1,5) de todo `p` de `W` ate `O` <= `escape_reach + TOL`. Becos compridos e cantos fundos ficam de fora.
5. **Inicio**: a origem esta no maior componente.
6. **Caminho**: 12 pares de pontos de `W` a >= 80 m um do outro: `find_path` devolve o destino (<= 0,5 m), cada trecho (origem -> pontos -> destino) passa em `is_clear`, comprimento <= 2,5 x reta + 10 m; mediana do tempo <= `max_path_ms` e pior <= 3 x `max_path_ms`.
7. **Consultas sem alocacao**: 4.000 chamadas de `is_walkable`, `get_ground_height`, `is_clear` (segmentos de 6 m) e `is_cell_blocked` nao mudam `Performance.OBJECT_COUNT`, levam <= 150 ms no total, e o codigo dessas funcoes em `terrain_map.gd` nao tem `.new(`, `Array(`, `Packed*Array(`, `.append(`, `.duplicate(`, `[]`/`{}` literais.

## 4. Modo (`kiting_mode.gd`)

API nova: `get_terrain_map() -> TerrainMap` (o mesmo do `generate_world` da partida), `get_chunk_size() -> float`, `get_active_chunks() -> Array[Vector2i]`. O bloco `(i, j)` cobre `Rect2(bounds.position + Vector2(i, j) * chunk_size, chunk_size x chunk_size)`, `i, j >= 0`. Mantidos: `get_map_bounds()` (= `map.bounds`), `is_walkable`, `get_ground_height`, `get_map_seed`, `get_terrain_field`, `scenario_setup` com `map_seed`.
`FogOfWar`: `get_fog_window() -> Rect2` (area XZ coberta pela textura da nevoa).

- **Semente -> mundo**: com `map_seed`, `get_terrain_map()` e `get_terrain_field()` batem com `generate_world(rules, library, map_seed)` (andavel e tipo iguais em 400 pontos). `kiting_mode.gd` nao cita mais `kiting_futurista`, `LAYOUT_PATH` nem `load_layout`, e cita `generate_world`.
- **Camadas**: `Chao3D` (chao misturado, como na D-107: 1-2 `MeshInstance3D`, um `ShaderMaterial`, <= 2 draws, <= 60.000 triangulos; a mascara cobre o mundo), `Arena3D` (bloqueios dos blocos ativos) e `Decoracao3D` (itens dos blocos ativos), os tres filhos do modo, montados com `DecorationBuilder` (meta `modelo` nas `MultiMeshInstance3D`). ~~Bloco inativo fica fora da arvore~~ **D-129**: todos os blocos ficam montados desde o carregamento; bloco inativo fica **escondido** (nao desenha), sem criar/liberar nos ao andar (`tests/CONTRATO_blocos_d129.md`).
- **Ativacao por distancia**: `f` = foco da camera ativa (raio central no plano da altura da heroina; era y = 0 antes da D-117). Todo bloco cujo retangulo esta a <= `chunk_active_radius` de `f` esta ativo; nenhum bloco ativo esta a mais de `chunk_active_radius + chunk_size` (folga de histerese). Medido no inicio e depois de levar a heroina (`reset_to`) a 3 pontos longe (>= 70 m) e esperar 2 s.
- **So os blocos ativos**: toda instancia de `Arena3D`/`Decoracao3D` tem origem dentro de um bloco ativo (+2 m); para cada modelo, o numero de instancias em `Decoracao3D` = itens do `generate_world` com origem num bloco ativo, e em `Arena3D` = bloqueios num bloco ativo.
- **Orcamento atravessando o mundo** (inicio + 3 paradas longe): `Arena3D` < 10 `MeshInstance3D`, <= 48 draws **na tela**, <= 120.000 triangulos; `Decoracao3D` <= 48 draws **na tela**, <= 150.000 triangulos; `Chao3D` como acima. Nos (D-129, todos os blocos montados): cada camada <= pares (bloco, modelo) com instancias + blocos do mundo + 1, e `Decoracao3D` <= pares (bloco, modelo) `MultiMeshInstance3D` (uma por modelo por bloco). "Draws na tela" = `Deco.draws_in_view` (superficies, sombra em dobro, so as `GeometryInstance3D` visiveis cuja caixa toca o frustum da camera). Antes da D-129: <= 150/64 nos, <= 40 MultiMesh e <= 48 draws contando toda camada visivel (uma MultiMesh por modelo com so os blocos ativos).
- **Sem custo por frame**: parada (2 s) ou andando dentro dos mesmos blocos (3 s): nenhum no entra/sai de `Arena3D`/`Decoracao3D`, buffers de MultiMesh iguais, nenhum no das camadas processa por frame. Parada, `OBJECT_COUNT` nao muda em 60 frames. Andando 40 m (cruzando blocos), nenhum frame de fisica passa de 33 ms (teto de `perf-budget.json`).
- **Janela de teste**: os testes de mapa antigos (piso, teto, bloqueio visivel, visibilidade, legibilidade, decoracao, estilo B) medem o quadrado `|x|, |z| <= 40` em volta do inicio (todo ativo com a heroina no inicio, porque `chunk_active_radius >= 57`).

## 5. Inimigos

- **Fases** (Misto/Range/Melee, sem `enemies` no cenario): cada inimigo nasce em ponto andavel a `[visao + spawn_ring.x - 0,5; visao + spawn_ring.y + 0,5]` da heroina, fora da visao (`fog.is_point_visible` falso), alcancavel (`find_path` ate ela chega a <= 1,5 m dela; caminho <= `spawn_path_factor` x reta + 2 m); com 2+ inimigos, arco minimo >= `spawn_min_spread_deg`. Vale no inicio e com a heroina comecando longe da origem (`player_pos` andavel a ~60 m). O reinicio de fase (D-023/D-037) continua usando as posicoes registradas.
- **Vem ate ela**: um corpo a corpo ativo chega a `ATTACK_RANGE + 0,3` (ou acerta) da heroina parada e invulneravel em `comprimento do caminho / move_speed + 3 s`.
- **Survivor**: os mesmos anel, visao e alcance para cada surgimento.
- Posicoes `enemies` do cenario continuam sendo usadas como estao (testes antigos).
- **Separacao** (D-059): sem a caixa de 30 x 30 m; empilhados junto de um obstaculo, depois de 1 s todos estao em ponto andavel.

## 6. Submodos e coletaveis

- Misto, Range, Melee e Survivor comecam no mundo aberto (`get_terrain_map().bounds` = mundo) e, em 4 s, tem inimigos vivos em pontos andaveis; nos com fases, os tipos seguem `KitingRun.enemy_types_for_phase`.
- **Coletaveis espalhados perto dela**: no inicio, cada item disponivel fica em ponto andavel com folga de 0,5 m (8 direcoes), a `scatter_distance` da heroina (+-0,5), a >= `scatter_spacing` dos outros, em >= 3 quadrantes em volta dela (com 4+ itens), e no chao.
- **Respawn em volta dela**: com a heroina movida para outro ponto (>= 50 m do anterior), o item coletado reaparece depois do tempo a `scatter_distance` da posicao **atual** dela, com as mesmas regras.
- **Recolocacao**: item disponivel a mais de `recall_distance` da heroina volta para perto dela (regras acima) em ate 1 s.
- Deterministico com a mesma semente de mapa e as mesmas acoes. Pontos fixos dos dados saem (`spawns` sem `x`/`z`).

## 7. Camera e nevoa

- **Camera** (D-086): sem caixa de arena; heroina parada em 2 pontos andaveis a >= 70 m da origem e >= 40 m da borda: em 1,5 s o foco fica a < 1,5 m dela. Perto dos 4 cantos do mundo (ponto andavel mais perto do canto): o foco fica dentro do mundo (`bounds`). Os testes do `test_camera_kiting.gd` continuam.
- **Nevoa no mundo inteiro**: com a heroina a >= 80 m da origem: chao claro em volta dela (densidade <= 0,15 a <= raio - 4 m, nada tapando) e penumbra (>= 0,9) a >= raio + 4 m em 16 direcoes ate 40 m, e em pontos longe da janela (>= 100 m dela); `get_fog_window()` contem o disco de raio `raio + edge_width` em volta dela, textura <= 128 x 128 e cada texel <= 1 m da janela; o desenho da nevoa (1 `MeshInstance3D`) cobre o mundo.
- **Rio nao tapa**: da margem de uma travessia, um ponto de agua a 3-5 m dela, dentro do raio e sem celula que tape a visao na reta, e visivel.

## 8. Balanceamento

- `BalanceRunner.run_kiting(...)` devolve tambem `"map_seed"` (int): mesma semente de partida, mesmo `map_seed`; sementes 1, 2, 3 dao >= 2 mapas diferentes. O mundo de cada `map_seed` pode ficar em cache (o teto de tempo da suite continua o de antes).
- **Mapas fixos no balanceamento** (ruido): o runner joga so em 2 mapas. `BalanceRunner` ganha `var map_seeds: PackedInt32Array` (padrao: 2 sementes de mapa fixas, distintas) e cada partida usa `map_seed = map_seeds[seed % map_seeds.size()]` (a semente da partida continua mandando no bot e nos inimigos, nao escolhe um mapa novo). Assim sementes consecutivas alternam entre os 2 mundos, e `run_kiting`/`run_kiting_loadout` devolvem esse `map_seed`. Os testes nao passam o mapa: so leem o padrao do runner. O implementador escolhe as 2 sementes (as que deixarem o balanceamento estavel).
- `run_kiting(..., "survivor")` funciona e devolve `"kills"`; o bot perfeito sobrevive >= 60 s.
- `kiting_bot.gd` nao tem mais a arena fixa (`ARENA_RADIUS`) e usa o terreno (`is_walkable`).
- As metas de sempre (D-055/D-096: tipico 40-80 % no proprio elo, menos dois acima, escada monotona, perfeito vence tudo, em Misto/Range/Melee) continuam em `test_balanceamento*.gd`, que passam a rodar no mundo aberto: o implementador reajusta os dados ate passar. Nenhuma meta mudou.

## 9. Performance (D-002) — passo manual do gerente

```powershell
.\scripts\perf.ps1 -Name kiting_mapa -Scene res://tests/perf/perf_kiting_mapa.tscn -Seconds 15   # PERF OK
```
O cenario agora atravessa varios blocos (rota de ~37 m por perna). Mais `shot.ps1` do Kiting (inicio, beira de rio com ponte/vau, borda do mundo) antes de dizer pronto.

## Testes travados ajustados (D-115)

- `tests/kiting/test_mapa_semantico_guardas.gd`: saem `test_andavel_alturas_e_colisao_iguais_a_antes_da_d107` e `test_celulas_que_bloqueiam_a_visao_iguais_a_antes_da_d107` (a guarda "geometria de jogo identica ao instantaneo" contradiz a D-115, que gera a geometria por semente); sai o instantaneo `tests/kiting/fixtures/mapa_kiting_pre_d107.json`. Fica a guarda do Reflexo (D-103).
- `tests/kiting/test_mapa_kiting.gd`: a amostragem (`_ensure_geo`) passa de `get_map_bounds()` para a janela `|x|, |z| <= 40` em volta do inicio (o mundo e montado por blocos ativos). Saem: `test_layout_do_kiting_existe_e_e_valido`, `test_decoracao_fica_fora_do_mapa_jogavel`, `test_arena_vem_do_layout_pelo_terrain_builder` (nao ha layout fixo); `test_tem_plataforma_elevada`, `test_heroina_sobe_a_plataforma_pela_rampa_e_nao_pelo_penhasco` (mundo plano); `test_obstaculos_tem_colisao_de_parede`, `test_borda_do_mapa_tem_parede_visivel_onde_esta_a_colisao` (colisao era do E, D-105; borda natural, sem muro); `test_camera_nao_sai_do_mapa` (vai para `test_mundo_aberto_jogo`, nos cantos do mundo). `test_mapa_e_maior_que_a_arena_antiga`: lado em [230; 270] (era [56; 128]). `test_bloqueio_visivel_onde_nao_se_anda`: pontos de agua contam como bloqueio visivel (o rio aparece no chao) e a exigencia de "pelo menos um obstaculo" foi para `test_mundo_aberto` (obstaculos perto do inicio). `test_cenario_de_perf_do_mapa_existe`: sai a exigencia de citar `kiting_futurista`. Nenhum limite afrouxado.
- `tests/kiting/test_mapa_semantico.gd`: sai `test_decoracao_e_campo_da_partida_vem_do_gerador` (agora `generate_world` e blocos ativos, em `test_mundo_aberto_jogo`); `test_chao_cobre_o_andavel_sem_ladrilhos` mede a janela de 40 m. Os testes de dados/regras continuam no layout de exemplo.
- `tests/kiting/test_decoracao_kiting.gd`: sai `test_decoracao_vem_dos_dados_pelo_builder` (vai para `test_mundo_aberto_jogo`); o mapa andavel de referencia passa a ser o do modo (`get_terrain_map()`), nao o do layout; amostragem na janela de 40 m; itens com etiqueta `ponte` podem ficar sobre ponto andavel (sao o caminho por cima do rio); os pontos de vista da D-103 mantem as coordenadas (a ate ~28 m do inicio) e perdem os nomes do layout ("rotas" e "plataformas" acabaram).
- `tests/visual/test_estilo_b_kiting.gd`: saem `test_muros_sao_blocos_de_pedra_chanfrados_com_runa_ciano`, `test_obstaculos_internos_sao_ilhas_de_pedra_baixas` e `test_cada_ilha_tem_plantas_cristal_violeta_e_flores_ciano` (muros e ilhas eram celulas do layout); `_ensure` nao le mais o layout e mede a janela de 40 m. Em `test_emissao_so_em_runas_cristais_e_flores`, "violeta so nas ilhas" vira "violeta fora do chao andavel" (as ilhas eram celulas do layout). O resto (chao, emissao, natureza, luz, vaga-lumes, orcamento) continua igual.
- `tests/kiting/test_nevoa_guerra.gd`: `test_overlay_e_um_desenho_com_textura_pequena_cobrindo_o_mapa` mede o texel pela janela da nevoa (`get_fog_window()`), nao pelo mundo (128 texels nao cobrem 250 m a 1 m); o desenho continua cobrindo o mundo. `_los_cases` usa as celulas do `TerrainMap` do modo que tapam a visao (`is_cell_blocked`), nao "ponto nao andavel" (rio nao tapa). Nenhum limite afrouxado.
- `tests/kiting/test_coletaveis_kiting.gd`: sai `test_pontos_fixos_andaveis_fora_da_clareira_e_espalhados` (pontos fixos acabaram; as regras novas estao em `test_mundo_aberto_jogo`); `test_modo_monta_os_itens_dos_dados` nao compara mais a posicao com `x`/`z` dos dados; as partidas fixam `map_seed` (sem ela cada partida e outro mundo e o determinismo nao se mede).
- `tests/kiting/test_separacao_inimigos.gd`: `test_empilhados_no_canto_nao_saem_da_arena` usa os limites do mundo (`get_map_bounds()`), nao a caixa de 30 x 30 m.
- `tests/perf/perf_kiting_mapa.gd` (cenario, nao teste): rota de ~37 m por perna e 12 s por perna, para atravessar blocos.
