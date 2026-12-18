# Contrato: feedback de impacto (D-143)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes. Decisões: D-143 (flash, tremor, hit-stop), D-002 (performance, sem alocação por quadro), D-063 (opções gráficas).

Teste novo: `tests/kiting/test_impacto_d143.gd`. Testes antigos alterados (contagem de opções 7 -> 8, por causa da chave `camera_shake`): `tests/core/test_vsync_d139.gd` (2 asserts) e `tests/visual/test_iluminacao_cinematica.gd` (2 asserts, `+ 1` -> `+ 2`).

## Dados: `res://data/impacto.tres` (script `res://src/core/impact_params.gd`, `class_name ImpactParams`)
`static func get_params() -> ImpactParams` devolve sempre a mesma instância de `impacto.tres`. Campos e faixas:

| Campo | Tipo | Faixa / regra |
| --- | --- | --- |
| `flash_seconds` | float | 0,03 a 0,2 |
| `flash_color` | Color | branco (r,g,b >= 0,9) |
| `flash_strength` | float | 0,5 a 1 |
| `shake_seconds` | float | 0,05 a 0,25 |
| `shake_amplitude` | float (m, câmera ortográfica) | 0,01 a 0,3 |
| `shake_frequency_hz` | float | 10 a 60 |
| `hit_stop_frames` | int | 2 a 3 |
| `hit_stop_max_frames` | int | de `hit_stop_frames` a 3 (teto de quadros parados seguidos) |
| `hit_stop_cooldown_frames` | int | >= 2 x `hit_stop_frames` (multi-acertos <= 50% dos quadros parados) |

Zerar `hit_stop_*`, `flash_seconds`, `shake_*` desliga o efeito correspondente (os testes usam isso como linha de base).

## Opção de desligar o tremor
- `GraphicsSettings.CAMERA_SHAKE = "camera_shake"` em `KEYS` (agora 8 chaves) e `defaults()` = `true`; salva em `[graficos] camera_shake=`; `changed("camera_shake", on)`.
- `opcoes.gd`: `OPTION_NAMES[camera_shake]` com "tremor" (ex.: "Tremor de câmera"), `OPTION_HINTS` até 80 caracteres; `get_toggle("camera_shake")` CheckButton, alternar grava e vale na hora.
- Desligar só desliga o tremor: flash e hit-stop continuam.

## Flash (em `Unit`)
- `get_flash_amount() -> float` em [0,1]: 1 (>= 0,99) logo após `take_damage(x>0, true)`, decai com o tempo de parede (`_process`) até 0 em `flash_seconds`; `get_flash_left() -> float` segundos restantes (<= `flash_seconds`).
- Só o inimigo atingido; só quando `by_player == true`; novo acerto reinicia (nunca soma além de 1 nem de `flash_seconds`). Implementação sem alocar por acerto (material/parâmetro compartilhado).

## Tremor (em `CameraFollow`)
- `shake(amplitude: float, seconds: float, frequency_hz: float) -> void`, `is_shaking() -> bool`, `get_shake_offset() -> Vector2`, `cancel_shake() -> void`.
- O deslocamento vai em `Camera3D.h_offset` / `v_offset` (iguais a `get_shake_offset()`), atualizado em `_process`; `position`/foco/seguimento ficam intocados.
- `|offset| <= shake_amplitude` sempre (acertos seguidos não somam); termina em `shake_seconds` após o último acerto, com offsets exatamente 0.
- Com a opção desligada: `shake()` não faz nada. Desligar no meio do tremor zera tudo na mesma chamada (`GraphicsSettings.shared().changed`).

## Hit-stop (`ImpactFeedback`, `res://src/core/impact_feedback.gd`, `class_name ImpactFeedback extends Node`)
- Filho do modo Kiting; `KitingMode.get_impact() -> ImpactFeedback`. Liga-se ao sinal `damaged` dos inimigos (inclusive chefe); `on_enemy_hit(unit, amount, by_player)` é público. Só `by_player and amount > 0` conta.
- Um acerto dispara: flash no `unit`, `camera.shake(...)` com os dados e hit-stop.
- `is_hit_stop_active() -> bool`, `get_hit_stop_frames_left() -> int`: após o acerto vale `hit_stop_frames`, cai 1 por quadro de renderização (`_process`) até 0. Acertos no mesmo quadro ou durante o hit-stop/recarga não estendem nem empilham; nunca > `hit_stop_max_frames` seguidos, <= 50% dos quadros.
- É só apresentação: `Engine.time_scale` fica 1, a árvore não pausa, a física e o relógio da partida (`get_run().clock.elapsed`) andam normalmente. O que para: `get_model().player.speed_scale` do inimigo atingido vai a 0 durante o hit-stop e volta exatamente ao valor anterior. Roda em `_process` (nunca na física), logo no `BalanceRunner` (modo desabilitado, passo manual) não muda nada: `run_kiting(...)` com e sem o feedback, e com tremor ligado/desligado, devolve dicionários idênticos.

## Performance (D-002)
- `ImpactFeedback._process`/`on_enemy_hit` e `CameraFollow._process`/`shake` sem `.new(`, `duplicate(`, `create_tween(`, `instantiate(`, `load(`, `preload(`, `Tween`.
- 30 acertos repetidos não aumentam `Performance.OBJECT_NODE_COUNT`.

## Dúvidas para o usuário
- Se o hit-stop também deve congelar a heroina/partículas (hoje o contrato congela só a animação do inimigo atingido).
- Tremor deslocado via `h_offset/v_offset` desloca o ponto de mira na tela em até a amplitude (<= 0,3 m); o mouse-picking não é compensado.

## Emenda D-148 (2026-12-18)
O tremor de câmera **não** acontece mais ao acertar um inimigo: "Um acerto dispara: flash, `camera.shake(...)` e hit-stop" passa a ser "flash e hit-stop" (o hit-stop continua ao acertar). O tremor agora vem do dano que a heroína recebe, junto com uma vinheta vermelha nas bordas; ver `tests/CONTRATO_dano_d148.md` e `tests/kiting/test_dano_d148.gd`. Em `test_impacto_d143.gd`: `test_tremor_curto_leve_e_nao_mexe_na_camera_da_simulacao` virou `test_acerto_no_inimigo_nao_treme_a_camera`; os testes de tremor disparados por acerto foram para a D-148; `test_cancel_shake_zera` usa `shake()` direto.
