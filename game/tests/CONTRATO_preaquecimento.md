# Contrato: pré-aquecimento dos modos (nenhum engasgo no meio da partida)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo testador antes do código (D-018, D-045). O implementador não edita os testes; se um teste parecer contradizer `docs/decisoes.md` ou for impossível, avisa o gerente/usuário.

Problema: o `perf.ps1` em `res://harness/scenes/wave_preview.tscn` mostra frame máximo de 45–95 ms (limite 33 ms, `docs/performance.md` / `scripts/perf-budget.json`), com p99 ~2 ms: um engasgo isolado.

Decisões relacionadas: D-002 (performance primeiro), D-022 (perf em área de trabalho invisível), D-047 (tela de resultado sobre o modo).

## Causa medida (2026-12-10, RTX 3060, área de trabalho invisível)

Log frame a frame (`PERF_SPIKE` / `PERF_MARK` do cenário abaixo e de uma sonda temporária no `wave_preview`):

| Evento | Frame |
| --- | --- |
| primeira wave (primeira instância de Puglin, anéis, barras de vida) | ~2 ms |
| primeiro tiro de torre (primeiro projétil) | ~2 ms |
| primeira morte (animação de morte) | ~2 ms |
| **fim da partida (objetivo cumprido → tela de resultado)** | **41–95 ms** (o frame seguinte ao `is_match_over()` virar true) |

Medindo as partes do `Flow.show_result` isoladas: `load("res://src/ui/resultado.tscn")` ≈ 34 ms na primeira vez, `instantiate` ≈ 0,05 ms, `add_child` ≈ 3 ms; `ProgressStore.record_match` ≈ 1 ms. Com a cena de resultado já carregada, o fim da partida não passa do orçamento. Ou seja: o culpado é carregar recurso no meio do jogo, não o spawn. O `wave_preview` com objetivo "recall" e 8 aliados extras cumpre o objetivo em ~4,3 s, dentro da janela medida — por isso o engasgo aparece lá.

Os spawns (minions, torres, projéteis, anéis, efeitos) hoje não engasgam nesta máquina (os `.glb` já são `preload` nos scripts e os materiais compartilham shader), mas a mesma regra vale para eles: nada que aparece durante a partida pode depender de carregar/compilar algo pela primeira vez.

## Regra

Todo modo (`Flow.MODE_SCENES`: kiting e reflexo; D-077 removeu wave, farm e combos) expõe:

    get_prewarm_list() -> Array

- Pronta **antes do primeiro frame**: chamável logo depois do `add_child` (ao fim do `_ready`), sem nenhum `await`.
- Itens: só `PackedScene` ou `Material` (nada nulo), lista não vazia.
- O modo **segura** esses recursos (referência forte) a partida inteira, para o `load()` posterior sair do cache.
- **Sempre** inclui a `PackedScene` de `res://src/ui/resultado.tscn` (aberta por `Flow.show_result` no fim da partida). Compara-se pelo `resource_path`.
- Inclui toda `PackedScene` instanciada durante a partida e todo `Material` mostrado durante a partida, a menos que já esteja **visível na árvore do modo no instante do `add_child`** (portanto desenhado no frame 1) ou, para materiais, em `Player.get_prewarmed_materials()`.
  - Cenas: todo nó da árvore do modo com `scene_file_path` (ex.: `res://assets/models/puglin.glb`, `imp.glb`, `resultado.tscn`), comparado pelo caminho.
  - Materiais: `material_override`, `material_overlay`, `get_surface_override_material(i)` e `PrimitiveMesh.material` de todo `GeometryInstance3D` **visível**, comparados por **identidade** (o mesmo objeto). Materiais compartilhados em `static var` (anel de time por cor/raio, barra de vida por cor, projétil por cor, marca de stun, telegrafo/tinta do atirador, skills do Reflexo) precisam ser devolvidos como o mesmo objeto que depois vai para a árvore.
- Como o modo garante a compilação do shader/pipeline é livre (ex.: cópias minúsculas desenhadas por alguns frames, como o `Player._build_prewarm`/`HeroFx.build_prewarm`); a medição renderizada é o cenário de perf abaixo.

O que cada teste provoca (headless, `tests/perf/test_preaquecimento.gd`):

| Modo | Partida simulada |
| --- | --- |
| Kiting | começa na fase 2; mata todos → a fase 3 nasce com atirador (tinta, telegrafo, projétil e sombra); stun num inimigo. |
| Reflexo | `spawn: manual`; uma skill de cada tipo (`skillshot`, `circle`, `dash`) até o fim. |

Falta hoje (vermelho): o método não existe em nenhum modo; e aparecem sem pré-aquecimento, por exemplo: Kiting — tinta e telegrafo do atirador, projétil e sombra, marca de stun; Reflexo — materiais de área, preenchimento, borda e projétil; todos — `resultado.tscn`.

Fora do contrato: trocar de cena (voltar ao menu, "jogar de novo"), que é transição e não meio de partida; o primeiro frame de carregamento do modo.

## Como rodar

Testes GUT (headless):

    .\scripts\test.ps1 -Filter test_preaquecimento

Cenário de perf renderizado (área de trabalho invisível; NÃO é teste GUT): o antigo `perf_wave_partida.tscn` saiu com a D-077 (era uma partida de Wave). A medição renderizada do Kiting fica em `tests/perf/perf_efeitos_kiting.tscn` e `perf_kiting_mapa.tscn`:

    .\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn

Passa quando o `perf.ps1` imprime `PERF OK` (frame_ms_max <= 33 ms).
