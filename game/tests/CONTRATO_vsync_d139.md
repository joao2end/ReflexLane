# Contrato: VSync mailbox e limite de quadros (D-139)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Decisões: D-139 (VSync mailbox + limite de quadros por padrão, opção nas Opções), D-002 (performance), D-063 (opções gráficas, contrato em `CONTRATO_iluminacao_efeitos.md`), D-123 (medição sem VSync).

## Testes

`tests/core/test_vsync_d139.gd` (19 testes, headless; `Engine.max_fps` é restaurado no `after_each`; usa só arquivos `user://test_graficos_*.cfg` temporários). Os testes antigos de contagem de opções (`tests/visual/test_iluminacao_cinematica.gd`, 2 asserts) passaram de 6 para 7 opções por causa da D-139.

## `res://src/core/graphics_settings.gd` (`GraphicsSettings`)

- `const VSYNC: String = "vsync"`, incluída em `KEYS` (agora 7 chaves) e em `defaults()` com `true`. Salva/lida como as outras (`[graficos] vsync=true|false`; valor não booleano = padrão ligado; `set_enabled` emite `changed("vsync", on)`).
- `const FRAME_CAP_FACTOR: int = 2` e `const FRAME_CAP_MIN: int = 120` (constantes nomeadas).
- `static func frame_cap(refresh_hz: float) -> int`: `maxi(FRAME_CAP_MIN, roundi(FRAME_CAP_FACTOR * hz))`; 60 → 120, 75 → 150, 100 → 200, 144 → 288, 240 → 480, 30 → 120, 59.94 → 120; 0, negativo, NAN e INF → 120. Sempre `int`.
- `static func apply_display(enabled: bool, refresh_hz: float) -> void`: ligada → `DisplayServer.window_set_vsync_mode(VSYNC_MAILBOX)` e `Engine.max_fps = frame_cap(refresh_hz)`; desligada → `VSYNC_DISABLED` e `Engine.max_fps = 0`. (Com tela real o teste confere o modo; no headless só `Engine.max_fps`.)
- `static func display_override_by_cmdline(args: PackedStringArray) -> bool`: `true` se algum argumento for exatamente `--disable-vsync`; `false` caso contrário (vazio, `--vsync`, `--disable-vsync-x`...).
- `static func apply_startup(args: PackedStringArray, refresh_hz: float) -> bool`: usa `GraphicsSettings.shared()`. Se `display_override_by_cmdline(args)`: não aplica nada, não conecta nada, devolve `false` (o jogo fica sem VSync e sem limite). Senão: aplica `apply_display(shared().is_enabled(VSYNC), refresh_hz)`, conecta (uma vez só, mesmo se chamada de novo) o sinal `changed` de `shared()` para reaplicar quando a chave for `vsync` (mesmo `refresh_hz`; outras chaves não mexem no limite) e devolve `true`. O jogo chama `apply_startup(OS.get_cmdline_args(), DisplayServer.screen_get_refresh_rate())` na partida (autoload/flow principal; ponto de chamada livre).

## `res://src/ui/opcoes.gd`

- `OPTION_NAMES[GraphicsSettings.VSYNC] == "Sincronia vertical (VSync)"` e `OPTION_HINTS[GraphicsSettings.VSYNC]` com descrição curta, não vazia, até 80 caracteres (ex.: "Sem rasgos na imagem e com limite de quadros").
- `get_toggle("vsync")` devolve um `CheckButton` visível, habilitado, com o texto do rótulo e estado inicial = valor salvo. Alternar grava o arquivo e (com `apply_startup` ativo) muda `Engine.max_fps` na hora.

## `game/project.godot`

- `window/vsync/vsync_mode=3` (mailbox); não pode sobrar `vsync_mode=0`.
