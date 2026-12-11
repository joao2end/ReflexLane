# Contrato: modo Kiting (v1; a parte do Farm saiu com a D-077)

Escrito pelo agente **testador** antes de existir código (regra do usuário: testes primeiro, por outro agente, confirmados vermelhos, depois implementação por um terceiro agente). O implementador **não edita estes testes** para fazê-los passar; se achar que um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Decisões cobertas: D-003, D-004, D-006, D-008, D-009, D-010, D-011. **D-077** removeu o modo Farm (e a D-007 deixou de valer): `tests/farm/`, `tests/core/test_cs_counter.gd`, `tests/core/test_elo_score.gd` (nota por CS/min) e `tests/scenarios/farm/` foram apagados; a remoção é conferida por `tests/guardrails/test_remocao_d077.gd`.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/core/test_difficulty.gd` | Parâmetros por elo em `res://data/elos.tres`; inimigos nunca ficam mais fracos subindo de elo; jogador nunca fica mais forte; marcadores visíveis em ferro–ouro e escondidos em mestre–desafiante. |
| `tests/core/test_match_clock.gd` | Relógio da partida acaba em exatamente 300 s, sinal `finished` uma vez. |
| `tests/kiting/test_kiting_run.gd` | Fases 1→5 inimigos; acerto = falha; vitória depois da fase de 5; tempo esgotado; sinal `ended`. |
| `tests/kiting/test_kiting_mode.gd` | Cena: câmera isométrica, 1 inimigo na fase 1, inimigo persegue, parado leva acerto, matar inimigos avança fase, marcador por elo. |
| `tests/scenarios/kiting/*.json` | Input real (clique direito move), log de acerto. |

## Arquivos e API esperados

### `res://src/core/`
- `difficulty.gd`: `static func params(elo: String) -> EloParams` (null para elo desconhecido). Lê `res://data/elos.tres`.
- `EloParams` (Resource) com: `player_max_hp`, `player_attack_damage`, `player_attack_range`, `player_move_speed`, `enemy_max_hp`, `enemy_attack_damage`, `enemy_move_speed`, `enemy_attack_cooldown`, `show_range_markers: bool`. D-077: **sem** campos do Farm (`opponent_harass_damage` e qualquer `farm_*` saem de `EloParams` e de `elos.tres`).
- `match_clock.gd`: `tick(delta)`, `elapsed`, `remaining() -> float`, `is_over() -> bool`, sinal `finished`. Duração = `Rules.MAX_MATCH_SECONDS`.
- `elo_score.gd`: `static func rate_kiting(...)` (nota do Kiting; D-036). D-077: sem `rate()` por CS/min e sem `cs_counter.gd`.

### `res://src/modes/kiting/`
- `kiting_run.gd`: `new(elo)`, `static enemies_for_phase(phase) -> int`, `phase`, `hits_taken`, `phase_restarts`, `state` (`running`/`won`/`time_up`), `enemy_count()`, `on_player_hit(kind := "auto")` (`auto`/`projectile`/`ability`, D-025), `on_phase_cleared()`, `tick(delta)`, sinais `phase_restarted(phase)` e `ended(state)`.
- D-023: acerto **reinicia a fase atual** (mesma fase, inimigos voltam ao início da fase), não encerra a partida.
- `kiting_mode.tscn` (raiz): `scenario_setup(cfg)` com `elo`; `get_player()`, `get_enemies() -> Array`, `get_run()`. Filhos: `Player` (com filho `RangeMarker`) e `Enemies` (contêiner dos inimigos). Inimigo tem `take_damage(amount, by_player)`.
- Log: `combat/hit_taken` quando o jogador leva acerto; `kiting/phase_restarted` quando a fase recomeça; `kiting/ended` só ao vencer ou acabar o tempo.

### Comum
- Câmera 3D inclinada (isométrica, D-003). Clique direito no chão move o `Player` (ação `move_command`, D-004).
- Números de balanceamento vêm de `res://data/elos.tres`, nunca soltos no código.

## Controles (D-033)
- Ações no Input Map: `stop` = S, `center_camera` = espaço (segurado); também em `Rules.KEY_ACTIONS`. `tests/guardrails/test_controles_d033.gd`. D-086: também `toggle_camera_lock` = Y e `camera_drag` = botão do meio (ver `CONTRATO_mapa_kiting.md`, seção Câmera D-086).

## Leituras que fiz (respondidas pelo usuário em D-023 a D-028)
1. Acerto no Kiting encerra a partida (`failed`), em vez de só reiniciar a fase.
2. Fase *n* tem *n* inimigos (1→5) e vencer a fase de 5 vence o modo.
3. (Farm, removido pela D-077.)
4. Platina–diamante não têm regra de marcador testada (o design diz "a confirmar").

O cenário `tests/scenarios/kiting/fase1_kite_perfeito_bronze.json` (do harness, `pending`) usa também `Player.get_hits_taken()`, log `combat/player_attack_landed` e setup `phase`, `player_pos`, `enemies`; vale implementar já para ele poder ser ativado.
