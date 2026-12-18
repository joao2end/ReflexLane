# Contrato: tremor e vinheta vermelha ao receber dano (D-148, emenda a D-143)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes. Decisões: D-148 (tremor só ao receber dano + vinheta), D-143 (flash e hit-stop ao acertar seguem), D-002 (sem alocação por golpe/quadro), D-063 (opção gráfica `camera_shake`).

Teste novo: `tests/kiting/test_dano_d148.gd`. Alterado: `tests/kiting/test_impacto_d143.gd` (o tremor ao acertar virou "acertar não treme"; os testes de tremor disparados por acerto, `test_tremor_nao_acumula_em_multiplos_acertos` e `test_desligar_no_meio_do_tremor_zera_na_hora`, foram movidos para cá disparados por dano; `test_cancel_shake_zera` agora dispara o tremor com `shake()` direto).

## O que muda em relação à D-143
- **Acertar/atacar não treme a câmera** (ataque básico, projétil ou habilidade da heroína, `take_damage(x, true)` em qualquer inimigo): `is_shaking()` falso, `get_shake_offset() == Vector2.ZERO`, `h_offset/v_offset == 0`, vinheta apagada.
- Flash branco no inimigo atingido e hit-stop seguem exatamente como na D-143 (o hit-stop continua ao acertar).
- `CameraFollow` mantém a mesma API e regras (`shake`, `is_shaking`, `get_shake_offset`, `cancel_shake`; desloca só `h_offset/v_offset`; com a opção desligada `shake()` não faz nada e desligar no meio zera na mesma chamada).

## Gatilho: a heroína recebe dano
- Todo golpe que tira vida dela passa por `Player.take_hit(amount, source, kind)` e emite `hit_taken(amount, kind)` (corpo a corpo `auto`, `projectile`, chefe, gosma `ability`). Esse golpe dispara tremor + vinheta, no mesmo quadro ou no quadro de renderização seguinte.
- Não dispara nada: `amount <= 0`, golpe ignorado por invulnerabilidade (`grant_invulnerability`), golpe absorvido por escudo (`hit_blocked`).
- Funciona no modo real (`kiting_mode.tscn`), nas fases (onde o golpe reinicia a fase: o reinício não pode cancelar o tremor/vinheta já disparados) e no Survivor.
- Intensidade: `t = clamp(amount / (player.max_hp * damage_full_fraction), 0, 1)`.
  - Tremor: `camera.shake(lerp(shake_amplitude, shake_amplitude_max, t), shake_seconds, shake_frequency_hz)`; `|offset| <= shake_amplitude_max` sempre; golpes seguidos não somam; para `shake_seconds` depois do último golpe.
  - Vinheta: opacidade de pico `lerp(vignette_alpha_min, vignette_alpha_max, t)` (tolerância 0,03), nunca acima de `vignette_alpha_max`; golpes seguidos não somam (um golpe novo pode reiniciar com o maior pico); some (opacidade exatamente 0) até `vignette_seconds` (tempo de parede) depois do último golpe, decaindo (no meio do tempo está entre 0 e o pico).

## Dados (`res://data/impacto.tres`, `ImpactParams`): campos novos
| Campo | Tipo | Faixa / regra |
| --- | --- | --- |
| `shake_amplitude_max` | float (m) | de 1,5 x `shake_amplitude` a 0,4 (teto do tremor de dano) |
| `damage_full_fraction` | float | 0,05 a 0,5 (fração da vida máxima que leva ao teto) |
| `vignette_seconds` | float | 0,15 a 0,6 |
| `vignette_color` | Color | vermelha: r >= 0,6, g e b <= 0,3 |
| `vignette_alpha_min` | float | 0,2 a 0,6 (golpe leve) |
| `vignette_alpha_max` | float | de `vignette_alpha_min + 0,1` a 0,9 (teto) |

Os campos da D-143 (`shake_seconds`, `shake_amplitude` = tremor do golpe mínimo, `shake_frequency_hz`, flash e hit-stop) continuam nas mesmas faixas. Zerar os campos de vinheta/tremor desliga o efeito.

## Vinheta
- `KitingMode.get_damage_vignette() -> Control`: nó da vinheta, descendente do modo, criado na montagem (não por golpe).
- `get_alpha() -> float`: opacidade atual de pico (cantos), 0 em repouso.
- `alpha_at(uv: Vector2) -> float`: opacidade atual no ponto normalizado da tela (`uv` em [0,1]²); é o que a vinheta desenha (shader/textura usam os mesmos números). Regras: 0 em todo ponto em repouso; nunca acima de `get_alpha()`; **0 em todo o quadrado central `uv` em [0,3; 0,7]²**; cantos >= 90% de `get_alpha()`; bordas (meio de cada lado, 2% para dentro) > 0; não decresce do centro para o canto.
- Cor `vignette_color`. Ocupa a tela inteira (`get_global_rect()` igual ao retângulo do viewport, tolerância 1,5 px), `mouse_filter = MOUSE_FILTER_IGNORE`.
- Fica dentro de um `CanvasLayer` cujo `layer` é **menor** que o de `get_hud()` e de todo outro `CanvasLayer` do modo (barra do chefe, itens etc.): por cima do mundo 3D, por baixo do HUD.
- A opção "Tremor de câmera" (`camera_shake`) **não** desliga a vinheta.

## Só apresentação e performance
- `BalanceRunner.run_kiting(...)` com e sem tremor/vinheta de dano (dados zerados) devolve dicionários idênticos.
- 30 golpes repetidos não aumentam `Performance.OBJECT_NODE_COUNT`; o `_process` do script da vinheta (se houver) sem `.new(`, `duplicate(`, `create_tween(`, `instantiate(`, `load(`, `preload(`, `Tween`.

## Dúvidas para o usuário
- Gosma (dano contínuo em ticks) dispara tremor/vinheta a cada tick; se incomodar, dá para limitar por recarga (o contrato hoje não exige).
- O contrato não verifica pixels (headless); a aparência final da vinheta é conferida na captura pelo verificador.
