# Contrato: escala da interface (janelas de 1280x720 para cima)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo testador antes do código (D-018). O implementador não edita `tests/ui/test_ui_escala.gd`.

Bug do usuário: a UI foi montada para 1920x1080; em 1280x720 o menu sai da tela (os botões "Histórico" e "Controles" ficam abaixo da borda; com 5 modos e as linhas de Objetivo/Exercício fica ainda mais alto e largo).

**Objetivo:** toda tela cabe e continua legível em qualquer janela 16:9 de 1280x720 para cima e em 16:10 1440x900.

## Abordagem escolhida (contrato)

A UI escala com a janela pelo stretch do Godot, com base 1920x1080:

| Configuração (`project.godot`) | Valor |
| --- | --- |
| `display/window/size/viewport_width` | `1920` |
| `display/window/size/viewport_height` | `1080` |
| `display/window/stretch/mode` | `"canvas_items"` |
| `display/window/stretch/aspect` | `"expand"` (preferido) ou `"keep"` |
| `display/window/stretch/scale` | `1` (padrão) |

Em runtime a janela raiz fica com `content_scale_mode == CANVAS_ITEMS` e `content_scale_size == (1920, 1080)`.

Com isso, 1280x720 vira uma área lógica de 1920x1080 em escala 2/3; 1440x900 vira 1920x1200 em escala 0,75 (com `expand`).

## Exigências de cada tela, em cada janela

Janelas: 1280x720, 1366x768, 1600x900, 1920x1080, 2560x1440 e 1440x900.

Para todo `Button` e `Label` visível (com texto) da tela:

1. O retângulo global fica **dentro da área visível** (folga de 1 px lógico). Nada de cortar, nada de rolar.
2. Botão com **altura ≥ 36 px de tela** (altura lógica × escala).
3. Texto com **fonte ≥ 12 px de tela** (`get_theme_font_size("font_size")` × escala).
4. Botões **não se sobrepõem**.

Telas conferidas:

| Tela | Estados |
| --- | --- |
| Menu (`res://src/ui/menu.tscn`) | `select_mode()` de cada modo: kiting e reflexo (D-077). Os botões "Histórico" e "Controles" precisam estar visíveis. |
| Resultado (`res://src/ui/resultado.tscn`) | `setup()` com um resultado de cada modo (Kiting vencido abaixo do topo, então com "Próximo elo"; textos mais longos: Grão-Mestre, "Voltar à base", "R + Q + ataque"). |
| Histórico (`res://src/ui/historico.tscn`) | Save isolado com 12 partidas por modo (lista cheia de 10 linhas), cada modo selecionado. |
| Controles (`res://src/ui/controles.tscn`) | Estado inicial. |
| HUD de habilidades no Kiting | `get_hud()` do modo Kiting (barra Q W E R D F + dica de teclas). |

## Como o teste mede (headless)

O headless não redimensiona a janela de verdade. Para cada janela, o teste calcula o tamanho lógico e a escala a partir das configurações de `display/window/stretch` do projeto (mesma conta do `Window` do Godot: `disabled` = a própria janela em escala 1; `canvas_items`/`viewport` com `keep`/`expand`/`keep_width`/`keep_height`), monta a tela dentro de um `SubViewport` com aquele tamanho lógico, espera alguns frames e confere os retângulos. Por isso as telas precisam se ajustar ao retângulo do seu viewport (âncoras full rect/containers), como já fazem.

## Notas para o implementador

- Hoje (stretch `disabled`) falham: guardrail, janela raiz, menu (1280x720, 1366x768, 1440x900), histórico (até 1600x900 e 1440x900), controles (1280x720). Resultado e HUD já passam em escala 1.
- Ligar o `canvas_items` sozinho deve resolver quase tudo (em 1920x1080 lógico menu, histórico e controles já cabem), **mas** a dica de teclas do HUD (`AbilityHud.HINT_FONT_SIZE = 16`) vira 10,7 px em 1280x720: precisa de fonte lógica ≥ 18. Confira também outros textos do HUD e da UI abaixo de 18 px lógicos.
