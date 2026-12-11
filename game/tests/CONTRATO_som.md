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
| `phase_start` | início de cada fase do Kiting (`kiting/phase_started`), incluindo a fase 1 |
| `phase_cleared` | fase do Kiting limpa (todos os inimigos mortos) |
| `match_end` | fim da partida do Kiting (`kiting/ended`), uma vez |
| `ability_q`, `ability_e`, `ability_r` | `cast_q/cast_e/cast_r` com efeito (em recarga não toca) |
| `flash`, `heal` | `cast_flash` / `cast_heal` com efeito (em recarga não toca) |

Sons de jogo devem passar a posição do evento (jogador/alvo) quando fizer sentido; `phase_*` e `match_end` podem ser sem posição.

## Setup usado pelos testes (já existente)
Kiting: `elo`, `player_pos`, `enemies`, `enemies_passive`, `phase`.

**D-077:** os eventos `last_hit` (Farm) e `tower_shot` (torre do Wave) saíram com os modos: não estão mais nos eventos obrigatórios e não podem continuar mapeados em `sons.tres` (`tests/guardrails/test_remocao_d077.gd`). O arquivo de som em si pode ficar ou sair (se sair, sai também de `CREDITOS.md`).

---

# D-058: sons reais (Kenney CC0) e cobertura maior

Substitui D-046 (sons gerados). Testes novos em `tests/som/test_sfx_cobertura.gd` (os de `test_sfx.gd` continuam valendo sem mudança).

## Eventos novos (todos em `events()`, um `sfx/<evento>` por ocorrência)
| Evento | Quando toca |
| --- | --- |
| `hero_shot` | o projétil do ataque básico do herói **sai** (`HeroFx.fire_attack`). Diferente de `player_attack`, que toca na chegada. Um por projétil: depois que todos chegam, `hero_shot` == número de `combat/player_attack_landed`. O projétil do E não toca `hero_shot`. |
| `q_dash` | início do avanço do Q (`cast_q` com efeito). `ability_q` continua sendo logado no mesmo momento (podem apontar para o mesmo arquivo). Em recarga, nenhum dos dois toca. |
| `enemy_shot` | atirador do Kiting dispara (mesmo momento de `combat/projectile_fired`). |
| `skill_warn` | aviso de habilidade do Reflexo aparece (mesmo momento de `reflexo/warn`). |
| `ui_click` | qualquer `Button` das telas de menu, resultado, histórico e controles é apertado (sinal `pressed`); um por clique. Sugestão: ligar em `UiStyle.button`. |
| `ui_hover` | opcional (não testado). |

## Arquivos reais
- Todo caminho do mapa (`res://data/sons.tres`) fica em `res://assets/sons/`.
- `CREDITOS.md`: a linha que cita cada arquivo mapeado contém `Kenney` + o nome do pacote e `CC0`, e não contém `gerado`.
- Nenhum arquivo mapeado é um dos `.wav` gerados por `art/sons/gerar_sons.py` (o teste compara o MD5 com os 11 arquivos gerados que existiam antes de D-058), mesmo que tenha sido renomeado.
- Cada stream tem duração (`AudioStream.get_length()`) entre 0,05 s e 2,0 s.
- A pasta `game/assets/sons/` inteira (sem contar `.import`) soma menos de 15 MB.
- Os originais baixados ficam em `art/vendor/kenney/` (não testado aqui).

## Volume
- `SfxBank.volume_db` fica entre -20 e 0 dB.
- Opcional: `SfxBank.volumes: Dictionary[String, float]`, ajuste em dB por evento (somado a `volume_db`). Se existir, só tem eventos conhecidos e cada `volume_db + volumes[evento]` fica entre -20 e 0 dB. Sem o dicionário, vale só `volume_db`.

---

# D-080: trilha gerada e heroína afinada

Contrato completo em `tests/CONTRATO_musica.md`. O que muda para o `Sfx` (testes novos em `tests/som/test_heroina_afinada.gd` e `tests/som/test_musica.gd`; `test_sfx.gd` e `test_sfx_cobertura.gd` continuam valendo sem mudança, nada deles contradiz a D-080):
- Todas as vozes do pool tocam no barramento `SFX` (o `default_bus_layout.tres` tem `Master`, `Music`, `SFX`).
- `tuned_events()`: os sons da heroína (`hero_shot`, `player_attack`, `ability_q`, `q_dash`, `ability_w`, `ability_e`, `ability_r`, `flash`, `heal`) tocam com `pitch_scale = 2^(s/12)`, `s` numa nota da escala de `musica.tres`; o log `sfx/<evento>` ganha `semitones` e `pitch_scale`. Os outros eventos ficam em `pitch_scale` 1.
- Volume efetivo de cada som da heroína ≤ `musica.volume_db - 6` e ≤ volume efetivo de `enemy_shot` - 3 (continua ≥ -20 dB, regra da D-058).
- Nada é quantizado no `Sfx`: o som toca e loga na própria chamada de `play()` (mesmo frame do comando).
