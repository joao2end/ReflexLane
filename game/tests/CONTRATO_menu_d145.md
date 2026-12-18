# Contrato: menu principal moderno (D-145)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-145** (menu moderno, prévia aprovada em 2026-12-18), D-137 (mesma linguagem visual e paleta do HUD), D-122 (fundo vivo da clareira, Sair), D-136 (dificuldade), D-094 (duração), D-096 (submodos), D-114 (só o Kiting), D-047 (navegação por `scene_requested`), D-058 (`ui_click`).

Referência visual: a prévia aprovada `game/harness/scenes/d145_menu_previa.tscn/.gd` (branch `d145/menu-previa`, commit 033d8ec). Os testes olham o **menu real** (`res://src/ui/menu.tscn`), não a prévia, e travam só o que se vê e se usa: cores, tamanhos, posições na tela, foco pelo teclado e escolhas. Nomes de nós e montagem interna ficam livres.

| Arquivo | O que trava |
| --- | --- |
| `tests/ui/test_menu_d145.gd` | paleta, sem neon, painel, título, Jogar, secundários, seletores segmentados, teclado, legibilidade em 1280×720 e 1920×1080, heroína visível |
| `tests/ui/test_menu_fundo.gd` (alterado) | removida a regra da D-122 "painel 0,8–0,97 atrás do título e de todos os botões" (substituída pela D-145) |
| `tests/ui/test_menu.gd` (alterado) | o botão "Kiting" passa a ser opcional |
| `tests/guardrails/test_remocao_d077.gd` (alterado) | idem: se houver seletor de modo, só o Kiting |

Rodar: `.\scripts\test.ps1 -Filter test_menu_d145` (e `-Filter test_menu`, `-Filter test_ui_escala`, `-Filter test_submodos`, `-Filter test_duracao`, `-Filter test_sair_jogo`, `-Filter test_remocao`, `-Filter test_sfx_cobertura`, que continuam valendo).

## Paleta (a mesma do HUD da D-137)

| Nome | Cor | Uso na prévia |
| --- | --- | --- |
| musgo | `#1b2419` a ~70% | painel de escolhas, chips e botões secundários |
| slot | `#243020` | trilho dos seletores segmentados |
| creme | `#f2ead3` | título, texto principal, anel de foco |
| creme suave | `#c9bf9f` | rótulos de seção, descrições, texto dos segmentos sem escolha |
| terra | `#a8875c` | contornos finos, "Sair" |
| folha | `#9fd36b` | "Jogar" e o segmento escolhido |
| sombra | `#11141c` | sombras de texto e de painel |
| rampa verde da heroína | `#4f7f2e`, `#7aad42`, `#b4dc74`, `#eef8d8` | ícone/emblema, hover/pressed do verde |

A paleta é **compartilhada com a D-137** (outro testador está travando o HUD em paralelo). O implementador pode colocá-la num tema/recurso comum (ex.: `art/palette.json` → `Palette`, ou um `Theme`/recurso em `game/data/` usado pelo HUD e pelo menu); este contrato não cria esse arquivo nem fixa onde ele mora. Lembrete do lint: nada de `Color(...)` literal em `game/src/`.

**Regra de cor dos testes:** toda cor visível do menu (cor de fonte de `Label` e de `Button` nos estados normal/hover/focus/pressed/hover_pressed, sombra e contorno de texto quando desenhados, `StyleBoxFlat` de `PanelContainer`/`Panel` e de botões nos estados normal/hover/pressed/hover_pressed/focus — fundo, borda e sombra —, `ColorRect` e gradientes de `TextureRect`) fica a no máximo **0,06** (distância RGB, alfa ignorado) de uma cor da tabela **ou de uma mistura de duas delas**. Cores com alfa ≤ 0,02 não contam. Isso vale também para o diálogo "Sair do jogo?". Os padrões do tema do Godot (cinza `#dfdfdf` etc.) não passam: todo botão/texto precisa de cor explícita. O fundo 3D (`get_background()`) fica fora.

**Sem neon:** nenhuma dessas cores com matiz entre 160° e 330° (ciano a roxo) e saturação > 0,35 com brilho > 0,35, nem saturação ≥ 0,85 com brilho ≥ 0,85.

## API do menu (já existe; continua igual)

`scene_requested(next)`, `auto_navigate`, `select_mode/get_mode`, `select_submode/get_submode`, `select_duration/get_duration`, `select_level/get_level`, `start()`, `open_history()`, `open_controls()`, `open_options()`, `get_background()`, `get_content_panel()`, `get_quit_dialog()`, `press_quit/confirm_quit/cancel_quit/is_confirming_quit`. As escolhas são salvas na hora e restauradas num menu novo (ProgressStore). Survivor esconde duração e dificuldade (D-096). Jogar segue para a montagem (D-116) e o carregamento como hoje.

## O que cada teste trava (`tests/ui/test_menu_d145.gd`)

| Teste | Trava |
| --- | --- |
| `test_paleta_d145_nos_paineis_textos_e_botoes` | todas as cores visíveis do menu na paleta acima (ou mistura de duas) |
| `test_sem_neon_nem_ciano_roxo` | nenhuma cor ciano/roxo saturada nem neon |
| `test_dialogo_sair_na_paleta` | o diálogo "Sair do jogo?" aberto também na paleta, sem neon |
| `test_painel_de_escolhas_musgo_translucido_com_cantos_suaves` | `get_content_panel()` é `PanelContainer` com `StyleBoxFlat` musgo, alfa em [0,6; 0,8], todos os cantos com raio ≥ 12, borda (se houver) terra; contém os 13 segmentos e o "Jogar" |
| `test_titulo_creme_e_o_maior_texto` | `Label` "REFLEX LANE" creme opaco, o maior texto do menu, fonte ≥ 64 (base 1920×1080); fora do painel ele tem sombra/contorno escuro (alfa ≥ 0,4, luminância ≤ 0,05) |
| `test_jogar_em_destaque` | "Jogar": estilo normal `StyleBoxFlat` folha opaco (alfa ≥ 0,95), raio ≥ 8, texto (normal/foco/hover) com contraste ≥ 4,5 sobre o verde; é o botão mais alto e com a maior fonte; nenhum outro botão tem fundo normal folha com alfa > 0,5 |
| `test_secundarios_discretos_numa_linha_abaixo_do_jogar` | Histórico, Controles, Opções e Sair visíveis, centros na mesma linha (±4 px), abaixo do Jogar, altura × 1,3 ≤ altura do Jogar, mais estreitos e com fonte menor que o Jogar, fundo normal com alfa ≤ 0,75 e nunca folha |
| `test_seletores_segmentados_de_submodo_duracao_e_dificuldade` | cada grupo (Misto/Range/Melee/Survivor; 1/2/3/5/10 min; Fácil/Médio/Difícil/Expert) é de botões de alternar num `ButtonGroup` próprio, numa linha só, mesma altura (±1) e largura (±2), vão entre vizinhos de −1 a 8 px; dentro de um trilho `PanelContainer` próprio (entre o botão e o painel de escolhas) com `StyleBoxFlat` slot ou musgo, raio ≥ 8, altura ≤ segmento + 24; segmento sem escolha com fundo normal alfa ≤ 0,35; estilo `pressed` folha opaco com `font_pressed_color` de contraste ≥ 4,5 |
| `test_seletores_mudam_a_escolha_e_a_mantem` | apertar um segmento muda o getter e deixa só ele marcado; repetir mantém; um menu novo abre com submodo, duração e dificuldade restaurados e marcados |
| `test_escolhas_chegam_ao_modo` | Melee + 3 min + Expert → `start()` emite uma vez e o modo recebe nível e submodo |
| `test_foco_comeca_no_jogar_e_o_teclado_alcanca_todos_os_botoes` | o foco abre no Jogar; com as setas (eventos de teclado reais no viewport) partindo do Jogar alcança-se todo botão visível; todo botão tem `FOCUS_ALL`; esquerda/direita andam entre segmentos vizinhos do mesmo seletor; cima no Jogar vai para a dificuldade, baixo vai para os secundários |
| `test_enter_escolhe_o_segmento_e_o_jogar_inicia` | Enter num segmento escolhe e marca; Enter de novo mantém; Enter no Jogar emite `scene_requested` uma vez |
| `test_foco_visivel_na_paleta` | todo botão tem estilo `focus` `StyleBoxFlat` com borda ≥ 2 px creme ou folha, alfa ≥ 0,8 |
| `test_textos_legiveis_no_painel_e_sobre_a_cena` | no painel: contraste do texto com o painel composto sobre branco e preto ≥ 4,5 para texto creme e ≥ 3,0 para os demais; fora do painel: todo texto e botão tem sombra/contorno escuro ou um fundo escuro próprio (painel ou botão com alfa ≥ 0,5 e luminância ≤ 0,05) |
| `test_legivel_sem_sobreposicao_em_1280x720_e_1920x1080` | no tamanho lógico de cada janela (mesmo modelo de `test_ui_escala`): todo texto e botão dentro da tela, fonte ≥ 12 px e botão ≥ 36 px **na tela**, nenhum texto/botão sobre outro (fora relação pai/filho), e textos/botões/painéis que não cobrem a tela toda terminam até 45% da largura (lado direito livre para a clareira) |
| `test_fundo_da_clareira_com_a_heroina_visivel` | `get_background()` é `menu_fundo.tscn`, sem `ColorRect` opaco de tela cheia por cima; a heroína (`get_hero()`) visível, na frente da câmera, dentro da tela e **não coberta** por texto, botão ou painel em 3 alturas (pés, meio, cabeça) e 4 pontos da órbita, nas duas janelas |

## Avisos para o implementador

- **Tamanhos mínimos:** a prévia usa segmentos de 46 px, secundários de 50 px e dicas de 16 px; em 1280×720 (escala 2/3) isso dá 31/33 px e 10,7 px na tela, abaixo dos mínimos já travados em `test_ui_escala` (botão ≥ 36 px, fonte ≥ 12 px). No menu real use **≥ 54 px de altura** em todo botão e **fonte ≥ 18** em todo texto (base 1920×1080).
- **Sem seletor de modo:** a prévia aprovada não tem o botão "Kiting" (D-114: um modo só). Os testes antigos foram ajustados para aceitar menu sem esse botão; se ele existir, continua sendo o único botão de modo e escolhe o Kiting.
- **Painel de escolhas:** `get_content_panel()` passa a ser o painel musgo das escolhas (não mais um painel opaco atrás de tudo). O título, os secundários e as dicas podem ficar sobre a cena, desde que legíveis pela regra acima (a prévia usa sombra nos textos, chips musgo e um escurecimento suave à esquerda; o escurecimento de tela cheia não conta como bloco, mas não pode ser `ColorRect` opaco).
- **Botões:** todo botão continua tocando `ui_click` uma vez por aperto (D-058, `test_sfx_cobertura` aperta o primeiro botão de alternar do menu, que será um segmento). Se trocar `UiStyle.button` por botões próprios, conecte o som.
- **Textos que outros testes procuram:** "Jogar", "Histórico", "Controles", "Opções", "Sair", "Misto", "Range", "Melee", "Survivor", "1 min"… "10 min", "Fácil", "Médio", "Difícil", "Expert", "REFLEX LANE", e a palavra "dificuldade" visível (rótulo da seção, maiúsculas valem). "Sair" na mesma linha de "Histórico" (`test_sair_jogo`). Nenhum nome de elo.
- **Diálogo Sair:** mesmo comportamento da D-122 (Não com foco, Esc cancela), agora com as cores da paleta.

## Testes travados que mudam

- `tests/ui/test_menu_fundo.gd`: sai `test_titulo_e_botoes_legiveis_sobre_o_fundo` (e as constantes só dele). A D-145 contradiz a regra (alfa 0,8–0,97 e painel atrás do título e de todos os botões); a legibilidade passa para `test_textos_legiveis_no_painel_e_sobre_a_cena` e `test_painel_de_escolhas_musgo_translucido_com_cantos_suaves`.
- `tests/ui/test_menu.gd`: `test_botoes_de_modo` e `test_botao_jogar_carrega_kiting_com_o_nivel` não exigem mais o botão "Kiting" (se existir, ainda é apertado e escolhe o Kiting). O vermelho da D-116 (montagem) continua como estava.
- `tests/guardrails/test_remocao_d077.gd`: `test_menu_oferece_so_o_kiting` só confere o grupo de modos se houver botão "Kiting".
