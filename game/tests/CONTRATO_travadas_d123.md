# Contrato: travadas no surgimento dos inimigos (D-123)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita estes testes; se um teste contradiz `docs/decisoes.md` ou e impossivel, avisa o gerente.

Decisoes: **D-123** (travadas momentaneas no mundo aberto: nenhum quadro acima do orcamento), **D-115** (inimigos surgem em volta da heroina, fora da visao, alcancaveis; regras em `KitingWorldParams`), D-002 (performance; 33 ms = teto de `scripts/perf-budget.json`).

Causa medida (sonda `game/harness/tools/spawn_bench.gd` e sonda do testador): a busca de pontos de surgimento leva centenas de ms perto de rios e das bordas. Na semente 7, com a heroina em (97,5; 79,9), achar 5 pontos de fase leva 190-400 ms; achar 1 ponto do Survivor chega a 18 ms nas posicoes do teste.

## API nova em `KitingMode` (`res://src/modes/kiting/kiting_mode.tscn`)

```gdscript
func find_spawn_points(n: int, hero: Vector3) -> Array[Vector3]   # os n pontos de uma fase em volta de hero
func find_survivor_spawn(hero: Vector3) -> Variant                # um ponto do Survivor (Vector3) ou null
```

Sao **exatamente** a busca que o jogo usa (inicio de fase e cada surgimento do Survivor), nao uma copia. Podem usar o RNG interno do modo.

## Regras de cada ponto devolvido (as de hoje, D-115)

Com `vision` = `get_fog().vision_radius` e `KitingWorldParams` (`res://data/kiting_mundo.tres`):
- andavel (`get_terrain_map().is_walkable`) e com folga: andavel tambem a 0,5 m nas 8 direcoes;
- no anel: distancia no chao ate `hero` em `[vision + spawn_ring.x - 0,5; vision + spawn_ring.y + 0,5]` (isso ja o deixa fora da visao);
- alcancavel: `find_path(p, hero)` chega a <= 1,5 m de `hero` e o comprimento do caminho e <= `spawn_path_factor` x reta + 2 m (mesmas folgas de `test_mundo_aberto_jogo.gd`);
- `find_spawn_points(5, ...)` devolve exatamente 5 pontos; espalhamento "quando houver": no maximo 5 % das posicoes com o menor arco que contem os 5 pontos < `spawn_min_spread_deg` (hoje: 1 de 180).

## Testes (`tests/kiting/test_travadas_d123.gd`)

Sementes 7, 11, 23 (`scenario_setup({"map_seed": s, "enemies_passive": true})`). 60 posicoes da heroina por semente, sorteadas com RNG fixo (`HERO_RNG_SEED + semente`): 30 a ate 6 m de chao nao andavel (rio, borda, obstaculo; onde moram os piores casos) e 30 em qualquer lugar andavel; a heroina cabe no ponto (andavel a 0,6 m nas 4 direcoes). 2 chamadas de aquecimento antes de cronometrar.

| Teste | Exige | Hoje |
| --- | --- | --- |
| `test_busca_de_surgimento_cabe_no_orcamento` | cada `find_spawn_points(5, hero)` <= `MAX_PHASE_SEARCH_MS` = 8 ms e cada `find_survivor_spawn(hero)` <= `MAX_SURVIVOR_SEARCH_MS` = 3 ms (headless). A falha mostra o pior tempo e a posicao. | vermelho: metodos nao existem (com a busca de hoje: 172 / 78 / 93 ms e 18 / 8 / 11 ms) |
| `test_pontos_da_busca_cumprem_as_regras` | todos os pontos das mesmas chamadas cumprem as regras acima; Survivor null em <= 5 % das posicoes. Os caminhos sao medidos fora da cronometragem. | vermelho: metodos nao existem (a busca de hoje passa: e guarda de nao regressao) |
| `test_quadro_da_fase_seguinte_cabe_no_orcamento` | semente 7, heroina em (97,507; 0; 79,945), partida na fase 4; os 4 inimigos morrem (`take_damage(99999, true)`); o teste desliga o `_physics_process` do modo e o chama ele mesmo (delta 1/60) ate a fase 5 comecar (no maximo 240 passos); o passo mais lento <= 33 ms. | vermelho: 149-158 ms |

Rodar: `.\scripts\test.ps1 -Filter test_travadas_d123`.

## Notas para o implementador

- Os limites sao constantes nomeadas no topo do teste. Nenhum teste antigo mudou.
- `test_mundo_aberto_jogo.gd` (anel, visao, alcance, espalhamento das fases e do Survivor) continua valendo.
