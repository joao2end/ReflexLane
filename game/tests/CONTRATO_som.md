# Contrato: som da v1 (D-034)

Escrito pelo testador antes do código. O implementador não edita `tests/som/test_sfx.gd`.
Decisões: D-034 (som: ataques, acertos, last hit, início/fim de fase), D-002 (performance: nada de alocação por som), D-021 (log estruturado).

No headless o driver de áudio é dummy, então os testes verificam o **contrato** (mapa de eventos, pool, log), não a saída de áudio.

## Autoload `Sfx`
- `project.godot`: `Sfx="*res://src/core/sfx.gd"` (nó `/root/Sfx`).
- `const POOL_SIZE: int` (1..32). O pool é feito de `AudioStreamPlayer` (som sem posição) e/ou `AudioStreamPlayer3D` (som posicional), **filhos do Sfx, criados uma vez no `_ready`**. `pool_size() -> int` == `POOL_SIZE` == número desses players. Nunca cresce: com o pool cheio, rouba a voz mais antiga. `play()` não cria nós.
- Streams carregados uma vez (no `_ready`/preload), nunca `load()` por `play()`.
- `play(event: String, position: Vector3 = Vector3.INF)`:
  - evento conhecido: toca o stream do evento e faz `Log.event("sfx", event, {...})` (um por chamada, mesmo roubando voz).
  - `position != Vector3.INF`: usa um `AudioStreamPlayer3D` do pool posicionado em `position` (global), com `stream` = o stream do evento.
  - evento desconhecido: não toca, não loga `sfx/<evento>`, faz `Log.warn("sfx", "unknown_event", {"event": event})`.
- `events() -> PackedStringArray`: os eventos mapeados.
- `stream_path(event) -> String`: caminho do arquivo do evento (`""` se desconhecido).

## Dados e arquivos
- Mapa evento → arquivo em `res://data/sons.tres` (recurso de dados; nada de caminhos soltos no código).
- Arquivos em `res://assets/sons/` (`.ogg` ou `.wav`), cada um carrega como `AudioStream`.
- **Licença:** todo som é original (gerado pelo projeto, ex.: script de síntese versionado) ou CC0. `res://assets/sons/CREDITOS.md` cita **cada arquivo** com a origem e a licença, e contém o texto `CC0`. Nada de sons com atribuição obrigatória, não-comercial ou de jogos existentes (D-013). Baixar sons de fora exige o "sim" do usuário (regra do projeto).

## Eventos obrigatórios (todos em `events()`)
| Evento | Quando toca (uma vez por ocorrência) |
| --- | --- |
| `player_attack` | ataque básico do jogador acerta (mesmo momento do log `combat/player_attack_landed`) |
| `player_hit` | jogador leva acerto (mesmo momento de `combat/hit_taken`) |
| `last_hit` | last hit do jogador no Farm (`farm/last_hit`); minion morto por outro não toca |
| `phase_start` | início de cada fase do Kiting (`kiting/phase_started`), incluindo a fase 1 |
| `phase_cleared` | fase do Kiting limpa (todos os inimigos mortos) |
| `match_end` | fim da partida: Kiting (`kiting/ended`) e Farm (`match/ended`), uma vez |
| `ability_q`, `ability_e`, `ability_r` | `cast_q/cast_e/cast_r` com efeito (em recarga não toca) |
| `flash`, `heal` | `cast_flash` / `cast_heal` com efeito (em recarga não toca) |

Sons de jogo devem passar a posição do evento (jogador/alvo) quando fizer sentido; `phase_*` e `match_end` podem ser sem posição.

## Setup usado pelos testes (já existente)
Kiting: `elo`, `player_pos`, `enemies`, `enemies_passive`, `phase`. Farm: `elo`, `first_wave_delay`, `wave_damage_enabled`; `get_clock().tick(s)` para encerrar a partida.
