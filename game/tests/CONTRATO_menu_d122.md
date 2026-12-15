# Contrato: tela de carregamento, menu com fundo vivo e botão Sair (D-122)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-122** (carregamento, fundo vivo, Sair), D-002 (performance primeiro), D-102 (pausa; ESC), D-115 (mundo aberto gerado por semente), D-116 (montagem entre o Jogar e a partida), D-047 (navegação por `scene_requested`), D-123 (engasgos do mundo aberto, fora deste contrato).

**Estilo visual (aviso do gerente):** o estilo ativo passou a ser o A (clareira low-poly diurna, ciclo dia/noite só de iluminação). Nenhum teste daqui fixa "luar" nem as cores do estilo B. As cores vêm sempre das constantes ativas de `Palette` (`game/data/palette.gd`, gerada de `art/palette.json`) e o fundo do menu é uma vinheta 3D viva do mundo do jogo, seja qual for o estilo.

| Arquivo | O que prova |
| --- | --- |
| `tests/ui/test_carregamento.gd` | tela de carregamento: barra real e monótona, sem quadro acima de 50 ms, dica em dados, cores da `Palette`, entrega do mundo gerado ao modo, encaixe no `Flow` |
| `tests/ui/test_menu_fundo.gd` | cena de fundo do menu: vinheta 3D leve, determinística, órbita lenta, sem alocação por quadro, painel legível |
| `tests/ui/test_sair_jogo.gd` | botão Sair no menu e "Sair do jogo" na pausa, com confirmação, gancho de saída injetável, Esc cancela |

Rodar: `.\scripts\test.ps1 -Dir res://tests/ui/ -Filter carregamento` (idem `menu_fundo`, `sair_jogo`).

## 1. Onde a tela de carregamento entra (compatível com a D-116)

Regra de ouro: **o que as telas emitem por `scene_requested` não muda.** `menu.start()`, `montagem.confirm()` (D-116) e o "Jogar de novo" do resultado continuam emitindo o **nó do modo Kiting já configurado** (fora da árvore). Por isso os testes travados do menu, da montagem e do resultado ficam como estão. A tela de carregamento entra **na troca de cena**, em `Flow.go_to(from, next)`, quando `auto_navigate` é verdadeiro:

- `Flow.needs_loading(next: Node) -> bool` (estático): verdadeiro para um nó de modo de partida (tem `prepare_step()`); falso para menu, resultado, histórico, opções, controles, montagem e `null`.
- `Flow.wrap_for_loading(next: Node) -> Node` (estático): se `needs_loading(next)`, devolve uma instância de `res://src/ui/carregamento.tscn` já com `setup(next)`; senão devolve o próprio `next`.
- `Flow.go_to(from, next)` passa a trocar a cena por `wrap_for_loading(next)`. Assim, com a D-116 o fluxo é Menu -> Jogar -> Montagem -> Começar -> **Carregamento** -> partida; sem a montagem (hoje) é Menu -> Jogar -> **Carregamento** -> partida; e o "Jogar de novo" também passa por ela.

## 2. Tela de carregamento: `res://src/ui/carregamento.tscn` (script `carregamento.gd`)

| Membro | Contrato |
| --- | --- |
| sinal `scene_requested(next: Node)` | emitido **uma vez**, ao terminar, com o **mesmo nó** recebido em `setup` |
| `auto_navigate: bool` | padrão `true`; com `true` o carregamento chama `Flow.go_to(self, modo)` depois do sinal (esse `go_to` não embrulha de novo: o modo já está preparado, `is_prepared()` verdadeiro, então `needs_loading` dá falso) |
| `setup(mode: Node)` | recebe o modo **fora da árvore** (nunca o coloca na árvore antes de pronto) |
| `get_target() -> Node` | o modo recebido |
| `get_progress_bar() -> ProgressBar` | `min_value = 0`, `max_value = 100`; o valor só sobe (monótono) e termina em 100 |
| `get_progress() -> float` | `get_progress_bar().value / 100`, em `[0, 1]` |
| `is_done() -> bool` | verdadeiro depois da entrega |
| `get_tip_label() -> Label`, `get_tip_text() -> String` | a dica mostrada, sempre uma das dicas de `data/dicas_carregamento.tres` |

- Sozinha (sem ninguém chamando nada), a tela avança nos quadros (`_process`): uma etapa de `prepare_step()` do modo por quadro, no máximo, e a barra vem de `get_prepare_progress()` do modo (progresso real, não temporizador). Se liberada antes da entrega (`free`/`queue_free`), ela **libera também o modo que segurava** (sem vazar).
- **Orçamento de quadro:** durante o carregamento nenhum quadro da thread principal passa de **50 ms** de relógio de parede (do `add_child` da tela ao quadro da entrega, que não conta: é o `_ready` do modo, assunto da D-123). A geração do mundo (hoje ~1 s numa chamada só) tem de ser dividida em etapas ou rodar em `WorkerThread`; o teste mede o quadro, não o método.
- **Dicas em dados:** `res://data/dicas_carregamento.tres`, recurso com `tips: Array[String]` (mínimo 8, únicas, 12 a 140 caracteres cada). Vazio nunca: sem recurso a tela usa uma dica embutida e o teste do recurso falha.
- **Cores:** todo `ColorRect`, `StyleBoxFlat` (fundo e borda da barra), cor de fonte de `Label` e cor de barra vêm de `Palette.ALL` (distância RGB ≤ `Palette.TOLERANCE`, alfa ignorado). Há um `ColorRect` opaco cobrindo a tela inteira (âncoras 0 a 1) como fundo; contraste (WCAG) da dica contra ele ≥ 4,5 e do título ≥ 3,0.

### API do modo (`kiting_mode.gd`) para o carregamento

O modo prepara o mundo **antes** de entrar na árvore e o reaproveita no `_ready`:

| Membro | Contrato |
| --- | --- |
| `prepare_step() -> bool` | faz **uma etapa** limitada e devolve `true` enquanto falta trabalho, `false` quando acabou (ou já estava pronto: nunca regenera). Cada chamada ≤ 40 ms de parede na thread principal. Com `WorkerThread` a chamada só consulta/aplica o resultado. |
| `get_prepare_progress() -> float` | `0` antes da primeira etapa, não decresce, `1.0` só quando `is_prepared()` |
| `is_prepared() -> bool` | mundo e recursos prontos |
| `get_prepare_stage_names() -> Array` | nomes das etapas, **≥ 4**, únicos (ex.: geração do terreno, campo, blocos, recursos) |
| `get_world_generation_count() -> int` | quantas vezes este modo chamou `generate_world`; **1** com carregamento prévio ou sem ele |
| `get_terrain_map()` | já não é nulo depois de pronto, ainda fora da árvore, e é o mesmo objeto depois do `_ready` |

Sem `prepare_step()` antes (cenários, bots, testes antigos), o `_ready` gera o mundo sozinho, como hoje (contagem 1).

## 3. Fundo vivo do menu: `res://src/ui/menu_fundo.tscn` (script `menu_fundo.gd`, raiz `Node3D`)

| Membro | Contrato |
| --- | --- |
| `get_camera() -> Camera3D` | câmera da vinheta, em órbita lenta |
| `get_center() -> Vector3` | ponto central da vinheta |
| `get_orbit_speed() -> float` | rad/s em `(0,005; 0,15]` |
| `advance(delta: float)` | passo da órbita (o `_process` chama isto); raio e altura constantes, olhando para o centro |
| `get_hero() -> Node3D` | a heroína (descendente instanciado de `res://assets/models/heroina.glb`), a até 15 m do centro |
| `get_hero_animation() -> StringName` | `idle` ou `walk`, e o `AnimationPlayer` dela está tocando |
| `get_firefly_count() -> int` | de 12 a 64 vaga-lumes |
| `get_prop_count() -> int` | ≥ 20 peças de cenário (natureza e o que o estilo ativo usar) |
| `get_layout_signature() -> int` | hash do layout; igual entre duas instâncias (semente ou layout fixos, sem `randi()` solto) |

- Tem um `DirectionalLight3D` e um `WorldEnvironment` com `environment`; **nenhuma exigência de cor** (vale o estilo ativo).
- Leve (D-002): `Deco.draws(raiz) ≤ 120` e `Deco.triangle_count(raiz) ≤ 60000` (a heroína sozinha tem ~14 mil), nenhum `CollisionObject3D`, formas em `MultiMesh`/instâncias compartilhadas.
- Sem alocação por quadro: 300 chamadas de `advance` não mudam `OBJECT_COUNT` nem `OBJECT_NODE_COUNT`; 30 quadros reais não mudam o número de nós.

### Menu (`menu.gd`)

- `get_background() -> Node`: a instância de `menu_fundo.tscn` dentro do menu (direta ou num `SubViewport`). O menu não tem mais um `ColorRect` opaco de tela cheia como filho direto (era o fundo antigo).
- `get_content_panel() -> Control`: `PanelContainer` com `StyleBoxFlat` de alfa em `[0,8; 0,97]` atrás do título e de todos os botões visíveis (o retângulo global contém todos). Contraste dos `Label` do painel contra o painel composto sobre o **pior caso** (branco ou preto puro por trás): ≥ 4,5 para texto de alfa 1 e ≥ 3,0 para texto de alfa < 1 (dicas esmaecidas).

## 4. Sair (menu e pausa)

- `Flow.quit_hook: Callable` (variável estática, padrão `Callable()` inválido) e `Flow.request_quit(from: Node)` (estático): se `quit_hook` é válido, chama só ele; senão `from.get_tree().quit()`. Os testes injetam o gancho; nada fecha de verdade.
- **Menu:** botão **"Sair"** na **mesma linha** de Histórico/Controles/Opções (a altura do menu não muda: `test_ui_escala` continua valendo). Apertar abre um diálogo (`get_quit_dialog() -> Control`, oculto de início) com o texto **"Sair do jogo?"** e os botões **"Sim"** e **"Não"**. `press_quit()`, `confirm_quit()`, `cancel_quit()`, `is_confirming_quit()` fazem o mesmo por código. "Sim" chama `Flow.request_quit` uma vez; "Não" fecha sem sair; **Esc** com o diálogo aberto cancela (e só cancela). O diálogo cabe na área visível.
- **Pausa (`pause_menu.gd`):** botão **"Sair do jogo"** no menu principal da pausa (além de Continuar, Opções e Sair para o menu), com o mesmo diálogo "Sair do jogo?" / "Sim" / "Não". `press_exit_game()`, `confirm_exit_game()`, `cancel_exit_game()`, `is_confirming_exit_game()`. Esc no diálogo cancela e a partida **continua pausada**; "Sim" chama `Flow.request_quit`; a confirmação de "Sair para o menu" (`is_confirming_quit()`, D-102) segue como está.

## Testes travados que mudam

Nenhum. O desenho acima mantém `scene_requested` com o nó do modo, então `tests/ui/test_menu.gd` (inclusive o `Jogar -> Começar -> Kiting` da D-116, vermelho até a D-116 sair), `tests/ui/test_resultado.gd`, `tests/arsenal/test_montagem.gd` e `tests/pausa/test_pausa_esc.gd` continuam válidos. `tests/ui/test_ui_escala.gd` só continua verde se o Sair ficar na linha de extras (acima).
