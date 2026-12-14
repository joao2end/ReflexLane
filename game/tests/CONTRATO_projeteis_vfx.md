# Contrato: projeteis com nucleo emissivo, rastro e impacto (D-073)

Escrito pelo testador antes do codigo (D-018, D-045). O implementador nao edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossivel, avisa o gerente/usuario.

Decisoes: D-073 (projeteis com chama, rastro e particulas), D-002 (performance primeiro), D-019 (paleta), D-013 (efeitos originais), D-023/D-037 (acerto reinicia a fase), contrato do pre-aquecimento (`CONTRATO_preaquecimento.md`).

## Tipos de projetil cobertos

| Tipo (nos testes) | Onde nasce hoje | Dono (`get_team()`) |
| --- | --- | --- |
| `hero_attack` | `HeroFx` (ataque basico, `PlayerProjectiles`) | `hero` |
| `hero_q` | `HeroFx` (ataque fortalecido pelo Q) | `hero` |
| `hero_e` | `HeroFx` (Lanca da Mare) | `hero` |
| `kiting_shot` | `KitingProjectile` (atirador do Kiting) | `enemy` |
| `reflexo_skillshot`, `reflexo_leque` (um visual por dardo), `reflexo_orbe`, `reflexo_bolha` | `ReflexoSkill` | `enemy` |

D-077: os tiros das torres (`tower_enemy`/`tower_ally`, `WaveProjectile`/`TowerShots`) e o cutucao do adversario do Farm sairam com os modos Wave e Farm; os casos de torre foram tirados dos testes. Investida (`dash`), circulo, anel e cone do Reflexo nao sao projeteis (ficam como estao).

## Visual do projetil em voo

Todo projetil em voo tem um `Node3D` no grupo **`projectile_vfx`**, dentro da arvore do modo, **visivel so enquanto voa** (escondido ou fora da arvore quando parado no pool), com:

    get_team() -> String                  # "hero" | "ally" | "enemy"
    get_core() -> GeometryInstance3D      # nucleo emissivo
    get_trail() -> GeometryInstance3D     # MeshInstance3D (malha de rastro) ou GPUParticles3D
    get_trail_points() -> PackedVector3Array  # posicoes de MUNDO do rastro, da mais antiga a mais nova

(a) **Nucleo emissivo** — material efetivo do nucleo (`material_override` > override de superficie > material da malha; em `GPUParticles3D`, override > material da `draw_pass_1`): `BaseMaterial3D` com `emission_enabled`, `emission_energy_multiplier >= 2.0` e cor de emissao com saturacao `>= 0.3` (ou `ShaderMaterial` com os parametros `emission_energy`/`emission_color` nas mesmas condicoes).

(b) **Rastro** — `get_trail()` visivel durante o voo:
- `GPUParticles3D`: `local_coords = false` (as particulas ficam para tras), `emitting = true` durante o voo, `process_material` definido, `amount <= 64`.
- `MeshInstance3D`: malha definida (ex.: `ImmediateMesh`/`ArrayMesh` atualizada a partir dos pontos).
- Em ambos, `get_trail_points()`: depois de 4 frames de voo, pelo menos 2 pontos, no maximo **32**; o mais novo a ate 0,5 m do nucleo; o mais antigo mais longe do nucleo que o mais novo (atras dele); comprimento total <= 5 m. Com particulas, os pontos sao as posicoes de emissao do voo atual (buffer circular).

**Cor por dono** (D-073, paleta D-019): a matiz da emissao do nucleo de todo projetil da heroina fica a **>= 60 graus** da de todo projetil inimigo (atirador, skillshot, leque, orbe). A Bolha fica fora desta regra por enquanto (ver Duvidas).

## Impacto

Todo projetil que **acerta** mostra um impacto: um `Node3D` no grupo **`projectile_impact`**, dentro da arvore do modo (pool do modo, nao do projetil, porque o projetil sai da arvore ao acertar):
- visivel ate **2 frames** depois do acerto, a ate **1,2 m** (no chao) do ponto do acerto (posicao do alvo no instante do acerto);
- brilha: alguma geometria com emissao ou um `GPUParticles3D` (ex.: `one_shot`);
- some em ate **0,6 s** e volta para o pool (continua na arvore, escondido; nao e liberado);
- pool: no maximo **8** nos e a contagem nao cresce entre rodadas iguais de acertos.

Acertos cobertos: ataque basico/fortalecido (`Player.attack_landed`), E (`Player.knockback_applied`), atirador do Kiting (`Player.hit_taken`; o acerto reinicia a fase, D-023/D-037, mas o impacto aparece no ponto do acerto), Reflexo (`Player.hit_taken`). Projetil que erra nao precisa de impacto.

## Pool e reuso (D-002)

- O visual vive com o projetil no pool: reusar o projetil reusa o **mesmo** no `projectile_vfx`.
- No **primeiro frame visivel** de um voo reusado, todo ponto de `get_trail_points()` fica a ate 1,5 m do nucleo, e nenhum perto do fim do voo anterior; particulas voltam a emitir (use `restart()` no lancamento para nao sobrar particula do voo anterior).
- Disparos repetidos nao aumentam a contagem total de nos (`OBJECT_NODE_COUNT`) entre rodadas iguais.

## Sem alocacao por frame

- Nos scripts dos nos de `projectile_vfx` e `projectile_impact`, o rastro e atualizado por uma funcao cujo nome comeca com `tick`, `_tick`, `update`, `_update`, `follow`, `_follow`, `advance`, `_advance`, `_process` ou `_physics_process` (pelo menos uma precisa existir). Essas funcoes nao podem conter `.new(`, `.duplicate(`, `.instantiate(`, `load(` (`preload` pode), construtor `Array(`/`Packed*Array(`, `.append(`, `.push_back(`, `.push_front(`, `.insert(`, `.resize(` nem literais `= []`/`= {}`. Use buffer circular de tamanho fixo criado no `_init`/lancamento.
- Com projeteis em voo, `Performance.OBJECT_COUNT` nao muda em 30 frames.
- **Revisao (rl-verificador)**: conferir no diff que nada aloca por frame em helpers com outros nomes chamados dessas funcoes.

## Pre-aquecimento (sem travada no primeiro uso)

Vale a regra do `CONTRATO_preaquecimento.md`, estendida aos visuais novos. Todo material visto em nos visiveis de `projectile_vfx`/`projectile_impact` (e descendentes) durante a partida — `material_override`, `material_overlay`, override de superficie, materiais de superficie da malha (inclusive `ArrayMesh`/`ImmediateMesh`) e das draw passes de `GPUParticles3D` — precisa estar em `get_prewarm_list()` do modo, em `Player.get_prewarmed_materials()` ou ja visivel na arvore do modo no instante do `add_child` (copias de pre-aquecimento, como `Player`/`HeroFx.build_prewarm` e `Prewarm.attach`).

Todo `process_material` de `GPUParticles3D` visto precisa estar num `GPUParticles3D` **visivel na arvore no instante do `add_child`** (copia minuscula que emite nos primeiros frames): so listar nao compila o shader de particulas, e `Prewarm.attach` hoje so desenha materiais numa esfera.

## Jogabilidade igual

D-073 so muda o visual. Velocidade, ponto de saida, alcance e o frame do acerto continuam os mesmos (dados em `elos.tres`, `kit_jogavel.tres`, `reflexo.tres`). `tests/guardrails/test_projeteis_tempo.gd` (ja verde) confere o frame do acerto (tolerancia de 1 frame) do ataque basico, do atirador e do skillshot; todos os testes existentes de kiting, kit e reflexo continuam verdes.

## Performance

Orcamento de `scripts/perf-budget.json` / `docs/performance.md`. Cenario renderizado novo (nao e teste GUT):

    .\scripts\perf.ps1 -Name projeteis -Scene res://tests/perf/perf_projeteis.tscn -Seconds 12

Reflexo com um projetil a cada 0,3 s (skillshot, leque, orbe, bolha em rodizio), varios em voo e impactos; o primeiro disparo cai dentro da janela medida. Precisa imprimir `PERF OK`. Conferir tambem `perf_efeitos_kiting.tscn`.

## Testes

| Arquivo | O que trava |
| --- | --- |
| `tests/visual/test_projeteis_vfx.gd` | (a) nucleo e (b) rastro de cada tipo; um visual por dardo do leque; cor por dono |
| `tests/visual/test_projeteis_impacto.gd` | (c) impacto de cada tipo; pool de impactos |
| `tests/visual/test_projeteis_pool.gd` | reuso do visual e rastro recomecando no novo ponto; contagem de nos estavel |
| `tests/perf/test_projeteis_preaquecimento.gd` | materiais e shaders de particulas pre-aquecidos (Kiting heroina, Kiting atirador, Reflexo) |
| `tests/perf/test_projeteis_sem_alocacao.gd` | sem alocacao por frame (estrutural e contagem de Objects) |
| `tests/guardrails/test_projeteis_tempo.gd` | frame do acerto igual (guarda, ja verde) |
| `tests/perf/perf_projeteis.tscn` | cenario de perf renderizado |

Apoio: `tests/_support/projeteis_vfx.gd` (montagem de cada tipo, busca dos grupos, checagens).

Rodar: `.\scripts\test.ps1 -Filter projeteis`

## Duvidas para o usuario/gerente

1. **Bolha de Lentidao** e hoje agua/ciano (`AGUA_BASE`/`AGUA_ACENTO`), a mesma familia de cor da heroina, embora seja inimiga. Os testes exigem nucleo emissivo, rastro e impacto nela, mas a deixam fora da regra de cor por dono. Mudar a cor dela (ex.: para vazio/roxo) e decisao do usuario.
2. **Impacto no erro**: o contrato so exige impacto quando o projetil acerta. Um pequeno "apagar" no fim do voo de quem erra fica a criterio do implementador.
3. **Bumerangue** e os outros perigos do D-064 ainda nao implementados entram neste contrato quando existirem (mesma API de `projectile_vfx`).

## D-105

O tipo `hero_e` (Lanca da Mare) saiu: o E do Kiting e um escudo, sem projetil. Entram `kiting_stun` (projetil do Atordoador, `fire_stun`; acerto = sinal `Player.stunned`, com impacto) e `kiting_goo` (gosma do Gosmento em arco, `fire_goo`; nucleo e rastro, sem impacto: a queda vira poca). O atordoante entra na regra de cor por dono e tem cor distinta do tiro de fogo (`tests/visual/test_projeteis_vfx_d105.gd`).
