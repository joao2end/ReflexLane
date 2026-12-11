# Contrato: remapear teclas e export para Windows

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Itens do backlog: M6 "remapear teclas" e M6 "Export Windows (`scripts/export.ps1`)". Decisões: D-004 e D-033 (teclas padrão), D-039/D-053 (A = attack-move), D-044 (HUD lê a tecla do Input Map), D-047 (menu, navegação, Esc), D-052 (templates de export autorizados). Constrói sobre `tests/CONTRATO_menu_resultado.md` (navegação `scene_requested`/`auto_navigate`) e reaproveita os utilitários de `tests/_support/progress_test.gd`.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/ui/test_controles_remap.gd` | `KeyBindings`: padrões = D-004/D-033, rebind, conflito resolvido **trocando**, rejeições (mouse, Esc, desconhecida), reset, `apply` no Input Map (só teclado), arquivo `ConfigFile` que persiste entre sessões, arquivo corrompido/inválido = padrão; o menu aplica o save ao abrir; tela de controles (lista, remapear com tecla real, Espaço/Enter, troca visível, Esc cancela/volta, mouse só leitura, "Restaurar padrão", "Voltar"); no Kiting o HUD mostra a tecla nova (D-044) e a habilidade dispara com ela. |
| `tests/guardrails/test_export.gd` | `game/export_presets.cfg` com o preset "Windows Desktop", x86_64, saída `out/export/ReflexLane.exe` (relativa, ignorada pelo git), sem `tests/*` e `addons/gut/*`, nome "Reflex Lane" e versão `x.y.z`, sem segredos; `scripts/export.ps1` existe, é ASCII e exporta headless. |

Os testes nunca tocam no arquivo real de controles: usam `user://test_controles_<aleatório>.cfg` (via `set_default_path`), apagado no `after_each`. O Input Map de todas as ações de `Rules.KEY_ACTIONS` e `Rules.MOUSE_ACTIONS` é salvo no `before_each` e restaurado no `after_each`. Quando o `ProgressStore` (D-054) existe, o save de progresso também vai para um arquivo temporário.

## Decisão de conflito: **trocar** (escolha do testador, reversível)
Remapear a ação X para uma tecla que já é da ação Y dá a Y a tecla antiga de X. Nunca existem duas ações na mesma tecla. Motivo: rejeitar obrigaria o jogador a liberar a tecla antes, em dois passos; trocar é o que a maioria dos jogos faz e mantém todas as ações com tecla.

## `res://src/core/key_bindings.gd` (RefCounted; `class_name KeyBindings` recomendado)

Só ações de teclado (`Rules.KEY_ACTIONS`). Ações de mouse (`Rules.MOUSE_ACTIONS`) são só leitura.

### Estáticos
- `const DEFAULT_PATH: String = "user://controles.cfg"`.
- `static func set_default_path(path: String) -> void` / `static func get_default_path() -> String`: caminho usado por `new()` sem argumento (menu, tela de controles). `set_default_path("")` volta ao `DEFAULT_PATH`.
- `static func defaults() -> Dictionary`: **cópia** de `Rules.KEY_ACTIONS` (ação `String` → `physical_keycode` `int`).
- `static func key_label(keycode: int) -> String`: texto da tecla = `OS.get_keycode_string(keycode)` (ex.: `"Z"`, `"Space"`, `"Enter"`). A tela usa isso; o HUD (D-044) deve mostrar o mesmo texto para letras (`"Q"`, `"Z"`).

### Instância
- `_init(path: String = "")`: `""` = `get_default_path()`. Já lê o arquivo (equivale a `reload()`).
- `get_path() -> String`.
- `reload() -> void`: relê o arquivo. Ausente/corrompido = padrão. Entradas ignoradas (ficam no padrão): ação desconhecida, ação de mouse, valor que não é inteiro, `KEY_NONE`, `KEY_ESCAPE`. Se depois disso **duas ações ficarem na mesma tecla, o arquivo inteiro é descartado** (tudo no padrão).
- `save() -> bool`: grava. Formato `ConfigFile`: seção `[keys]`, chave = nome da ação, valor = `physical_keycode` inteiro. Ex.: `ability_q=90`.
- `get_key(action: String) -> int`: tecla atual; `KEY_NONE` para ação desconhecida ou de mouse.
- `get_bindings() -> Dictionary`: cópia de todas as ações de teclado → tecla (chaves `String`, valores `int`).
- `rebind(action: String, keycode: int) -> bool`: só memória (não grava, não aplica). `false` e nada muda para: ação de mouse, ação desconhecida, `KEY_NONE`, `KEY_ESCAPE` (reservado para voltar ao menu, D-047). Tecla já usada por outra ação → troca. Mesma tecla da própria ação → `true`, nada muda.
- `reset() -> void`: volta tudo para `defaults()` (só memória).
- `apply() -> void`: para cada ação de teclado, remove do Input Map os `InputEventKey` dela e adiciona **um** `InputEventKey` com `physical_keycode` = tecla atual. Não mexe em eventos de mouse.

## Aplicar no início do jogo
- O menu (cena principal, D-047) aplica os controles salvos até o fim do seu `_ready`: `KeyBindings.new().apply()` (caminho padrão). Um autoload pode fazer o mesmo além disso, mas o teste exige que abrir o menu já aplique.

## Menu (`res://src/ui/menu.tscn`), além dos contratos D-047 e D-054
- Botão **"Controles"** → `open_controls() -> Node`: instancia `res://src/ui/controles.tscn`, emite `scene_requested` e devolve o nó.

## Tela de controles: `res://src/ui/controles.tscn`
Raiz (Control) com `scene_requested` e `auto_navigate` (como as outras telas). Usa `KeyBindings.new()` (caminho padrão), lido ao instanciar/entrar na árvore.

- `get_actions() -> Array`: todas as ações de `Rules.KEY_ACTIONS` e `Rules.MOUSE_ACTIONS`.
- `get_binding_text(action: String) -> String`: teclado = `KeyBindings.key_label(tecla atual)`; mouse: `move_command` contém "direito" (ex.: "Clique direito"), `select` contém "esquerdo".
- `get_action_button(action: String) -> Button`: teclado = botão visível e habilitado cujo texto é `get_binding_text(action)` (atualiza depois de remapear); clicar (`pressed`) chama `start_rebind(action)`. Mouse = `null`, desabilitado ou invisível. Cada linha mostra também o nome da ação em português (texto livre).
- `start_rebind(action: String) -> bool`: entra em espera pela tecla; `false` (sem espera) para mouse/desconhecida.
- `is_waiting() -> bool`, `get_waiting_action() -> String` (`""` sem espera), `cancel_rebind()`.
- Em espera, a próxima tecla pressionada (`InputEventKey` com `pressed`, sem eco) é capturada **em `_input`** (antes da GUI, senão Espaço/Enter acionariam o botão focado) e marcada como tratada:
  - `Esc`: cancela a espera; nada muda; **não** sai da tela.
  - outra tecla: `rebind` + `apply` + `save`; atualiza os textos das duas linhas (em caso de troca); encerra a espera. Rebind rejeitado também encerra a espera sem mudar nada.
- Fora da espera, `Esc` = `go_to_menu()` (como nos modos, D-047).
- Botão **"Restaurar padrão"** (aceita "Restaurar padrao") → `reset_defaults()`: `reset` + `apply` + `save`, e atualiza os textos.
- Botão **"Voltar"** (ou "Menu") → `go_to_menu()`: `Flow.build_menu()` e `scene_requested`.

## No jogo (D-044)
- Depois de remapear e aplicar, o slot do HUD (`hud.get_slot("q").get_key_label()`) mostra a tecla nova, e a tecla nova dispara a habilidade (`player.cooldown_remaining("q") > 0`); a tecla antiga não dispara mais. Hoje o `player.gd` já lê `is_action_pressed(&"ability_q")`, então basta o Input Map estar certo.

## Câmera do Kiting (D-086)
- `toggle_camera_lock` (Y) é ação de teclado: padrão em `defaults()`, remapeável, botão na tela. `camera_drag` (botão do meio) é ação de mouse: listada, só leitura, `get_binding_text` contém "meio". Teste: `test_d086_camera_na_tela_de_controles`.

## Export para Windows (D-052)

### `game/export_presets.cfg` (versionado)
- Um `[preset.N]` com `name="Windows Desktop"`, `platform="Windows Desktop"`, `export_filter` válido (ex.: `"all_resources"`), `exclude_filter` contendo `tests/*` e `addons/gut/*` (separados por vírgula; `res://` opcional), `include_filter` sem `tests`, `export_path="../out/export/ReflexLane.exe"` (relativo ao `game/`; `out/` é ignorado pelo git), `script_encryption_key=""`.
- `[preset.N.options]`: `binary_format/architecture="x86_64"`, `application/product_name="Reflex Lane"`, `application/product_version` e `application/file_version` no formato `1.0.0` (ou `1.0.0.0`), `codesign/identity` e `codesign/password` vazios.
- `application/config/name` do `project.godot` continua "Reflex Lane".

### `scripts/export.ps1` (ASCII, PowerShell 5.1)
- Faz dot-source de `_env.ps1` (usa `Get-GodotBin`), cria `out/export/` e roda `Godot --headless --path game --export-release "Windows Desktop" <caminho de out/export/ReflexLane.exe>`. Falha (exit code != 0) se o export falhar ou o `.exe` não existir. Nunca abre janela (D-022). Não baixa templates: se faltarem em `%APPDATA%\Godot\export_templates\4.7.2.stable`, falha com mensagem clara.

### Verificação do .exe de verdade (passo de script do gerente, fora do GUT)
1. `.\scripts\export.ps1` → precisa sair com 0 e gerar `out\export\ReflexLane.exe` (com o `.pck` embutido ou `ReflexLane.pck` ao lado).
2. Rodar o executável sem janela: `& out\export\ReflexLane.exe --headless --quit-after 120` (≈2 s a 60 FPS). Precisa sair com código 0 e sem `SCRIPT ERROR`/`ERROR:` na saída. Isso prova que o jogo exportado carrega a cena principal (menu) e os autoloads sem os testes nem o GUT.
3. Conferir que o pacote não tem os testes: a saída do passo 2 não cita `res://tests/` nem `addons/gut`; opcionalmente listar o `.pck` com `--headless --verbose`.

## Efeito colateral nos testes antigos (avisar o gerente)
Depois desta funcionalidade, `tests/ui/test_menu.gd` e os testes de progressão que instanciam o menu vão aplicar o `user://controles.cfg` real no Input Map (se o jogador tiver remapeado). Isso pode quebrar `tests/guardrails/test_decisoes.gd::test_d004_*` e `test_controles_d033.gd` na máquina do usuário. Ajuste sugerido, a travar pelo gerente: `before_each` com `KeyBindings.set_default_path("user://test_controles_<aleatório>.cfg")` nesses testes, ou o runner de testes apontar o caminho padrão para um arquivo temporário.

## Fora do contrato (decidir com o usuário)
- Conflito: trocar (escolhido) ou rejeitar?
- Permitir remapear os botões do mouse (hoje só leitura)?
- Uma ação pode ter duas teclas (primária/secundária)? Hoje só uma.
- Teclas modificadoras (Shift/Ctrl/Alt) como tecla de ação são permitidas (hoje sim, exceto Esc)?
- Versão inicial do .exe (`1.0.0`?) e se o export deve embutir o `.pck` no `.exe`.
