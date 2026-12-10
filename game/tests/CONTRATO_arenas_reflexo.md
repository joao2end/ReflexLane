# Contrato: arenas futuristas do Reflexo com terreno modular

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-061** (arena futurista no Reflexo, ≥ 2 variações sorteadas por partida), **D-062** (cenários montados por módulos de kits CC0 da Kenney, biblioteca + layout em grade + construtor com MultiMesh), D-002 (performance), D-003 (câmera isométrica fixa), D-019 (paleta; legibilidade do vermelho inimigo), D-051 (modo Reflexo).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/reflexo/test_arenas_reflexo.gd` | Biblioteca de módulos, TerrainBuilder (grade, MultiMesh, determinismo, reuso por tags), layouts do Reflexo, sorteio por semente, arena no modo, piso em y = 0, nada acima do piso / colisão / oclusão da câmera na área de jogo, contraste do aviso vermelho, orçamento de tris/draws/luzes, comando de perf. |
| `tests/guardrails/test_assets.gd` (ajuste) | Aceita o tipo de manifesto `"cenario"` (sem animações obrigatórias, ≤ 20.000 tris, ≤ 6 materiais), para quem exportar cenário/kit pelo pipeline do Blender. Assets existentes continuam verdes. |

Rodar: `.\scripts\test.ps1 -Filter test_arenas_reflexo` e `.\scripts\test.ps1 -Filter test_assets`.

## Assets de origem

`art/vendor/kenney3d/{space-kit,tower-defense-kit,nature-kit,platformer-kit}/*.glb` + `License.txt` (CC0, já no `main`). O Godot só importa o que está dentro de `game/`: copie os `.glb` usados para `res://assets/terreno/` (ex.: `res://assets/terreno/kenney/space-kit/`) e crie ali as **cenas-wrapper** dos módulos (`res://assets/terreno/<modulo>.tscn`). O wrapper pode recolorir com a paleta (material override) e ajustar escala/pivô para caber na célula.

Sugestões de módulos (nomes reais dos kits):
- futurista — piso: `space-kit/terrain.glb`, `platform_large.glb`, `platform_center.glb`; borda: `platform_side.glb`, `platform_corner.glb`, `terrain_side.glb`; parede: `corridor_wall.glb`, `structure.glb`, `structure_closed.glb`; decoração: `barrels_rail.glb`, `rail.glb`, `monorail_trackSupport.glb`.
- natureza/cartoon — `nature-kit/ground_grass.glb`, `ground_pathStraight.glb`, `ground_pathTile.glb`, `platform_grass.glb`; `tower-defense-kit/*-tile-*.glb`.

## Biblioteca: `res://data/terreno/modulos.tres`

Recurso (script sugerido `res://src/core/terrain_library.gd`) com:
- `cell_size: float` (m por célula, ex.: 2.0);
- `modules: Array` de recursos de módulo (script sugerido `res://src/core/terrain_module.gd`) com `id: String` (único), `scene: PackedScene` (caminho começa com `res://assets/terreno/`), `footprint: Vector2i` (células X × Z, ≥ 1), `tags: PackedStringArray`, `walkable: bool`;
- `get_module(id) -> Resource` (null se não existe) e `ids_with_tag(tag) -> PackedStringArray`.

Tags obrigatórias, cada uma com ≥ 1 módulo: `piso`, `parede`, `borda`, `decoracao`, `luz`, `natureza`. Módulo com `piso` é walkable; com `parede` não é.

Orçamento por módulo: ≥ 1 e ≤ **3.000 triângulos** (contados na cena instanciada); luzes do módulo sem sombra.

## Layout: `res://data/terreno/layouts/<id>.json`

```json
{"id": "reflexo_futurista_1", "style": "futurista",
 "cells": [{"m": "<id do modulo>", "x": -9, "z": -9, "rot": 0}, ...]}
```
- `rot` ∈ {0, 90, 180, 270} (graus em torno de Y).
- A célula `(x, z)` de um módulo com footprint `(fx, fz)` cobre `[x·cs, (x+fx)·cs] × [z·cs, (z+fz)·cs]` em XZ (cs = `cell_size`); o topo do piso fica em y = 0.

## Construtor: `res://src/core/terrain_builder.gd` (classe `TerrainBuilder`)

- `static func load_layout(path: String) -> Dictionary` (vazio se falhar).
- `static func build(parent: Node3D, layout: Dictionary, library: Resource) -> Node3D`: cria um Node3D filho de `parent` com o layout montado e o devolve. Módulo desconhecido: aviso e pula, sem quebrar.
- Módulos repetidos viram instâncias de `MultiMeshInstance3D` (100 pisos iguais → < 10 `MeshInstance3D` e ≥ 100 instâncias de MultiMesh).
- Determinístico: o mesmo layout gera a mesma geometria.
- Draw calls estimados (superfícies de MeshInstance3D + superfícies da malha de cada MultiMeshInstance3D) ≤ **40** por arena/layout.
- Reuso: com a mesma biblioteca, um layout pequeno de outro estilo montado só pelas tags (`natureza` + `parede` + `decoracao`) gera geometria com algo acima do piso.

## Reflexo: `res://src/modes/reflexo/reflexo_arenas.gd` (classe `ReflexoArenas`)

- `static func ids() -> PackedStringArray`: ≥ 2 layouts, todos `style = "futurista"`, células diferentes entre si.
- `static func layout_path(id) -> String`: em `res://data/terreno/layouts/`; o `id` do JSON é o mesmo.
- `static func pick(seed: int) -> String`: determinístico; sementes 0..63 sorteiam todas as arenas.
- `static func from_args(args: PackedStringArray) -> String`: lê `--arena=<id>`; `""` se não houver.

Modo (`reflexo_mode.gd`):
- `scenario_setup` ganha as chaves `"seed"` (int: arena = `pick(seed)`) e `"arena"` (id; vence a semente; id desconhecido → aviso e cai numa válida). Sem nenhuma das duas: sorteio (ou `--arena=` da linha de comando via `from_args(OS.get_cmdline_user_args())`).
- `get_arena_id() -> String`.
- A arena é montada pelo TerrainBuilder num filho **`Arena3D`** (Node3D) do modo, um só por partida.
- O plano provisório `Ground` de `Arena.build` (se ficar) não pode disputar y = 0: some ou fica em y < -0.01.

## Área de jogo (quadrado 36 × 36 m centrado na origem; |x|, |z| ≤ 18)

- **Piso**: em uma grade 7 × 7 de pontos (até 95% da borda), sempre existe piso com y em 0 ± 0,05.
- **Nada acima de y = 0,2** dentro da área (vértices e centroides), nem teto/arco cobrindo a área.
- **Câmera** (pitch −55°, yaw 45°, ortográfica): o raio de cada ponto da grade na direção da câmera não bate em nada da arena. Na prática: paredes/estruturas altas nos lados +X/+Z precisam ficar baixas ou longe da área; as altas vão para −X/−Z.
- **Colisão**: nenhum `CollisionShape3D` da arena intersecta a área entre y = 0,05 e 3,05; o jogador anda de (−12, 0, −12) até (12, 0, 12) sem ficar preso.
- Células cujo centro cai dentro da área só usam módulos `walkable`.

## Legibilidade (aviso vermelho)

Para cada triângulo da arena dentro da área, a cor efetiva (albedo × cor de vértice, se usada × texel no UV do centro, se houver textura — o colormap da Kenney conta):
- escura: `luminância(TIME_INIMIGO) − luminância(cor) ≥ 0,2`; ou
- clara: saturação < 0,15 reprova (cinza claro some com o vermelho); com cor, matiz a ≥ 90° (0,25) do vermelho.
- Emissão (neon): cinza passa; com cor, matiz a ≥ 90° do vermelho (sem laranja/âmbar/magenta/vermelho).

## Performance

- Arena montada: ≤ **40.000 triângulos**, ≤ **40 draw calls** estimados, ≤ 4 luzes, nenhuma com sombra (só o sol).
- Cenário de perf documentado, um por arena:
  ```powershell
  .\scripts\perf.ps1 -Name reflexo_<id> -Scene res://src/modes/reflexo/reflexo_mode.tscn -Arena <id>
  ```
  `perf.ps1` ganha o parâmetro `-Arena` e repassa `--arena=<id>`; os limites são os de `scripts/perf-budget.json` (`draw_calls_max`, `frame_ms_p99_max`, `fps_avg_min`...). O teste confere o parâmetro e que o modo chama `from_args`; o gerente roda o perf de cada arena antes de juntar.
