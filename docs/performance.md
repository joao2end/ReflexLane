# Orçamento de performance

Base: D-002 (performance é a prioridade número um).

## Metas (medidas pelo `scripts/perf.ps1`)

| Métrica | Meta | Falha se |
| --- | --- | --- |
| FPS médio (cena de stress, 1080p) | ≥ 240 | < 144 |
| Frame time p99 | ≤ 6,9 ms | > 10 ms |
| Frame time máximo (após aquecimento) | ≤ 16 ms | > 33 ms |
| Latência de input interna p95 | ≤ 1 frame | > 2 frames |
| Draw calls por frame | ≤ 300 | > 600 |

Os limites de falha ficam em `scripts/perf-budget.json`; mude lá e aqui juntos.

**Cena de stress padrão**: 5 inimigos + 3 waves de minions (≈ 20 minions) + efeitos ativos. Antes do jogo existir, a cena `harness/scenes/smoke.tscn --stress=N` simula isso com N agentes em movimento.

## Latência de input

Medimos a **latência interna**: do momento em que o evento de input é processado até o frame em que a ação aparece no estado do jogo (ex.: personagem muda de destino). O código do jogo chama `PerfProbe.mark_input(acao)` ao receber o comando e `PerfProbe.mark_response(acao)` quando o efeito é aplicado. Latência de tela/monitor não é medida (exigiria hardware).

## Configurações do projeto que reduzem latência

- `display/window/vsync/vsync_mode = Disabled` (padrão do harness; o jogador pode ligar).
- `input_devices/buffering/agile_event_flushing = true`.
- Movimento e comandos processados em `_physics_process` a 120 Hz ou em `_process`, decidido no M1 e registrado em `decisoes.md`.

## Regras de código para performance

- Nada de `get_node`/`find_child` em `_process`; cache em `@onready`.
- Pool de objetos para projéteis, minions e números de dano; não instanciar/liberar por frame.
- Tipagem estática em GDScript (mais rápida e pega erros): `var x: float`, funções com tipos de retorno.
- Sinais em vez de polling; `Area3D` só onde precisa.
- Materiais compartilhados; MultiMesh se houver muitos objetos iguais.
- Qualquer otimização que mude comportamento vira decisão registrada.
