# Contrato: ESC pausa a partida (D-102)

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita `tests/pausa/test_pausa_esc.gd`.

Hoje (antes da D-102): ESC (ação `menu_back`, tecla fixa `KEY_ESCAPE`) em Kiting e Reflexo chama `back_to_menu()` na hora, abandonando a partida (D-047). Isso muda: durante a partida ESC pausa.

## API dos modos (Kiting em todos os submodos, e Reflexo; raiz da cena)

- `is_paused() -> bool`: `false` ao começar e depois do fim da partida.
- `pause()` / `resume()`: idempotentes. `pause()` com a partida já terminada (resultado montado) é ignorado.
- `get_pause_menu() -> Node`: o menu de pausa (descendente do modo, ex.: CanvasLayer acima do HUD, abaixo do resultado). Pode ser `null` antes da primeira pausa; quando existe e não está pausado, não está visível na árvore.
- **A pausa é do modo**, como a escolha de aprimoramento (D-060): `get_tree().paused` continua `false`. O modo não avança: relógio da partida, inimigos, projéteis/perigos, estrada (`get_road_offset()`), spawns, posição da heroina. Ao retomar, tudo continua do mesmo ponto (sem salto de tempo).
- ESC (ação `menu_back`, evento de teclado real) na partida em andamento: pausa (se pausada e sem confirmação: retoma; com a confirmação de saída aberta: cancela a confirmação e volta ao menu de pausa, sem retomar). Depois do fim da partida (tela de resultado) ESC não pausa.
- `back_to_menu()` continua existindo e pedindo o menu (`scene_requested`); é o que a confirmação usa.

## Menu de pausa (o nó de `get_pause_menu()`)

- Botões visíveis (texto, maiúsculas não importam): `Continuar`, `Opções`, `Sair para o menu`.
- `press_continue()`: retoma (igual ESC). `press_options()`: abre a tela de Opções (`res://src/ui/opcoes.tscn`) dentro do modo, partida segue pausada, sem trocar de cena (`scene_requested` não é emitido). `press_quit()`: abre a confirmação (`is_confirming_quit() == true`), segue pausado, não sai. `cancel_quit()`: fecha a confirmação. `confirm_quit()`: só vale com a confirmação aberta; chama `back_to_menu()` do modo (emite `scene_requested` com `menu.tscn` uma vez).
- Sair pela pausa **não** grava resultado (`ProgressStore` sem registro novo, `highest_elo()` igual, `get_result()` vazio, sem tela de resultado).

## Música

D-124: o nivel lido e `MusicDirector.get_music_db()` (musica audivel: playlist, ou o sintetizador de reserva); o abaixamento e `MusicDirector.set_duck_db`. Antes: `MusicDirector.get_player().volume_db`. Com o modo pausado, o nivel fica pelo menos 3 dB abaixo do valor de antes; ao continuar ou sair da partida volta ao valor anterior (±0,5 dB). (Se o jogador não existir, o teste vira `pending`.)

## Guardas (não podem quebrar)

Fim de partida segue igual: resultado gravado uma vez, tela de resultado aberta, uma pausa+retomada antes não atrapalha. `back_to_menu()` direto segue funcionando. Os testes antigos `tests/ui/test_menu.gd` (`test_esc_no_kiting_volta_ao_menu`, `test_esc_no_reflexo_volta_ao_menu`) contradizem a D-102 e devem ser atualizados pelo implementador/gerente (ESC passa a pausar; o caminho "voltar ao menu" é pela confirmação).

## Cobertura

`tests/pausa/test_pausa_esc.gd`, para Kiting misto, Kiting survivor e Reflexo com estrada (`terrain = "auto"`): estado inicial, ESC pausa sem pedir menu, os três botões, congelamento por 60 quadros (relógio, estrada, inimigos/perigos, heroina), retomar por ESC e por Continuar, idempotência, confirmação (pedir/cancelar/ESC), confirmar sem gravar resultado, Opções, música, guardas de fim de partida.

## Decisões do gerente

- ESC durante a escolha de aprimoramento do Reflexo não faz nada: não pausa, a tela de cartas continua (já está congelada).
- ESC dentro das Opções abertas pela pausa fecha as Opções e volta ao menu de pausa (segue pausado, sem sair).
- `tests/ui/test_menu.gd`: `test_esc_no_kiting_volta_ao_menu` e `test_esc_no_reflexo_volta_ao_menu` foram atualizados: ESC pausa e o menu só é pedido por `press_quit()` + `confirm_quit()`.

## Fora do contrato

Pausa durante a contagem de preaquecimento.
