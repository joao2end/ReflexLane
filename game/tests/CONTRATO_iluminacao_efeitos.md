# Contrato: iluminação com sol e céu, desfoque e motion blur (D-063)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Decisões: D-063 (sol, céu, DoF, motion blur, tela de Opções, padrão ligado), D-002 (performance), D-003 (câmera isométrica ortogonal), D-019 (paleta), D-047 (navegação, Esc volta ao menu).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/visual/test_iluminacao_efeitos.gd` | `GraphicsSettings` (padrões, caminho trocável, persistência, arquivo inválido, `shared()` + sinal `changed`); `MotionBlurEffect` é `CompositorEffect`; nos 5 modos (kiting, farm, combos, reflexo, wave): um único "Sol" com sombra = opção, céu/ambiente/reflexo do céu = opção, DoF = opção com a área de jogo nítida, motion blur no `Compositor` da câmera = opção; tudo junto ligado, tudo desligado pelo arquivo, cada opção sozinha, e mudança em jogo aplicada **na hora** (sem esperar frame); tela de Opções (menu → Opções, 4 `CheckButton`, estado inicial = salvo, alternar grava e aplica num modo aberto, "Voltar" e Esc vão ao menu). |
| `tests/perf/perf_efeitos.gd` + `perf_efeitos_kiting.tscn` / `perf_efeitos_wave.tscn` | Cenários de perf (não são testes GUT) com todos os efeitos ligados num arquivo de opções próprio. |

Headless não renderiza: os testes conferem só os objetos (`DirectionalLight3D`, `Environment`, `CameraAttributesPractical`, `Compositor`/`CompositorEffect`), nunca pixels.

Isolamento: `tests/_support/contract_test.gd` aponta `GraphicsSettings.set_default_path("user://test_graficos_iso_<pid>.cfg")` no `before_each` (como `ProgressStore` e `KeyBindings`), se o script existir. O teste novo usa um `user://test_graficos_<aleatório>.cfg` por teste.

## `res://src/core/graphics_settings.gd` (RefCounted; `class_name GraphicsSettings` recomendado)

Opções (chaves `String`): `sun_shadows`, `sky`, `dof`, `motion_blur`. Todas `true` por padrão.

### Estáticos
- `const DEFAULT_PATH: String = "user://graficos.cfg"`.
- `static func set_default_path(path: String) -> void`: `""` volta ao `DEFAULT_PATH`. **Sempre descarta a instância compartilhada** (mesmo que o caminho seja igual), para a próxima `shared()` ler o arquivo de novo.
- `static func get_default_path() -> String`.
- `static func defaults() -> Dictionary`: cópia de `{"sun_shadows": true, "sky": true, "dof": true, "motion_blur": true}`.
- `static func shared() -> GraphicsSettings`: instância única do caminho padrão (criada na primeira chamada, lida do arquivo). Modos e tela de Opções usam essa.

### Instância
- `signal changed(key: String, enabled: bool)`: emitido por `set_enabled` só quando o valor muda.
- `_init(path: String = "")`: `""` = `get_default_path()`; já lê o arquivo.
- `get_path() -> String`, `reload() -> void`, `save() -> bool`.
- `is_enabled(key: String) -> bool`: chave desconhecida = `false`.
- `set_enabled(key: String, enabled: bool) -> bool`: só memória (não grava); `false` e nada muda para chave desconhecida.
- `get_all() -> Dictionary`: cópia das 4 opções.
- Arquivo: `ConfigFile`, seção `[graficos]`, chave = opção, valor `bool` (ex.: `dof=false`). Arquivo ausente/corrompido = padrão; valores não booleanos e chaves desconhecidas são ignorados (a opção fica no padrão).

## `res://src/core/motion_blur_effect.gd` (`extends CompositorEffect`; `class_name MotionBlurEffect` recomendado)
- `new()` sem argumentos funciona no headless (sem `RenderingDevice`: guardar `rd == null`, nada de erro).
- `var intensity: float` em `(0, 1]`, vinda de dados (ex.: `data/graficos.tres` ou constante nomeada), nunca número solto.
- Usa `enabled` (do `CompositorEffect`) para ligar/desligar. A implementação do shader (velocidade da câmera, motion vectors etc.) é livre; o Godot 4.7 não tem motion blur nativo.

## Ambiente de cada modo (construtor compartilhado)
Um construtor só (ex.: `Arena.build` em `src/core/arena.gd`, ou um script novo chamado por ele) monta e mantém, para **todos** os modos, a partir de `GraphicsSettings.shared()`, e se conecta ao sinal `changed` para aplicar na hora (desconectar ao sair da árvore). Dentro da cena do modo:

- **Sol:** exatamente uma `DirectionalLight3D`, com `name == "Sol"`, `visible`, `light_energy > 0`, `shadow_enabled == is_enabled("sun_shadows")`. Desligar as sombras não apaga o sol.
- **Céu:** exatamente um `WorldEnvironment` com `Environment`.
  - `sky` ligado: `background_mode == BG_SKY`, `sky != null` com `sky_material` `ProceduralSkyMaterial` ou `PhysicalSkyMaterial`, `ambient_light_source == AMBIENT_SOURCE_SKY`, `reflected_light_source == REFLECTION_SOURCE_SKY`.
  - `sky` desligado: `background_mode != BG_SKY`, ambiente e reflexo **não** vêm do céu, e ainda há luz ambiente (`ambient_light_source != AMBIENT_SOURCE_DISABLED`, `ambient_light_energy > 0`; ex.: cor da paleta como hoje).
- **DoF:** `CameraAttributesPractical` em `Camera3D.attributes` da câmera atual do modo (se a câmera não tiver, vale o `WorldEnvironment.camera_attributes`).
  - ligado: `dof_blur_far_enabled`, `0 < dof_blur_amount <= 0.25` (leve), `dof_blur_far_transition >= 0`.
  - **área de jogo nítida**: `dof_blur_far_distance` maior que a profundidade (distância ao longo da direção da câmera) de todos estes pontos: o ponto do chão no centro da tela, um círculo de raio 4 m em volta dele (no chão e a 2 m de altura) e a heroína (`get_player()`, no chão e a 2 m).
  - **o desfoque existe**: `dof_blur_far_distance` menor que a profundidade do chão visto na borda de cima da tela (centro da câmera deslocado `size/2` no eixo "up" da câmera). Na câmera isométrica de hoje (distância 30, pitch -55°), a janela por modo fica entre ~33–35 m e ~35,6 (combos, ortho 16) a ~38,8 m (wave, ortho 25): calcular por câmera, não fixar.
  - desfoque de perto: desligado, ou `dof_blur_near_distance` menor que a menor profundidade da área de jogo.
  - desligado: sem atributos, ou `dof_blur_far_enabled` e `dof_blur_near_enabled` ambos `false`.
- **Motion blur:** `Camera3D.compositor` (um `Compositor`) da câmera atual.
  - ligado: exatamente um efeito cujo script é `res://src/core/motion_blur_effect.gd`, com `enabled == true` e `intensity` em `(0, 1]`.
  - desligado: nenhum desses efeitos com `enabled == true` (pode remover, ou manter com `enabled = false`).
- **Na hora:** `GraphicsSettings.shared().set_enabled(k, v)` muda o modo aberto **na mesma chamada** (o teste confere sem esperar frame).

## Menu (`res://src/ui/menu.tscn`)
- Botão **"Opções"** (aceita "Opcoes"), visível e habilitado → `open_options() -> Node`: instancia `res://src/ui/opcoes.tscn`, emite `scene_requested` e devolve o nó (como `open_controls`).

## Tela de Opções: `res://src/ui/opcoes.tscn`
Raiz `Control` com `signal scene_requested(next: Node)` e `var auto_navigate: bool = true` (como as outras telas).

- Exatamente 4 `CheckButton`, um por opção, visíveis e habilitados; `get_toggle(key: String) -> CheckButton`.
- Textos em português, contendo (sem diferenciar maiúsculas): `sun_shadows` → "sombra"; `sky` → "céu" (ou "ceu"); `dof` → "profundidade"; `motion_blur` → "motion" ou "movimento". Ex.: "Sombras do sol", "Céu", "Desfoque de profundidade", "Motion blur".
- Estado inicial de cada `CheckButton` = `GraphicsSettings.shared()`.
- Alternar (`toggled`, o teste faz `button_pressed = v`) → `shared().set_enabled(key, v)` + `save()`: grava no arquivo e aplica nos modos abertos na hora.
- Botão **"Voltar"** → `go_to_menu()`: `Flow.build_menu()` e `scene_requested` (navega se `auto_navigate`).
- `Esc` (ação `menu_back`) = `go_to_menu()`, como na tela de controles (D-047).

## Perf (D-002) — o gerente roda antes de juntar
Os cenários forçam todas as opções ligadas (`user://perf_graficos.cfg` apagado antes, padrão = tudo ligado) e nunca tocam no save real:

    .\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn
    .\scripts\perf.ps1 -Name efeitos_wave -Scene res://tests/perf/perf_efeitos_wave.tscn

Os dois precisam imprimir `PERF OK` (limites de `scripts/perf-budget.json`: fps médio ≥ 144, p99 ≤ 10 ms, máximo ≤ 33 ms, draw calls ≤ 600). O log mostra `PERF_EFEITOS {…}` com as 4 opções `true`. Para comparar o custo, rode antes/depois `.\scripts\perf.ps1 -Name wave -Scene res://harness/scenes/wave_preview.tscn`. Sombras do sol: mantenha a distância de sombra curta (só a arena) e prefira `SHADOW_ORTHOGONAL`/poucos splits; o motion blur não pode pedir cópias de tela a mais que uma por frame.

## Dúvidas para o usuário
- Intensidade padrão do motion blur e do DoF ("leve") ficam a critério do implementador dentro dos limites acima; ajuste fino depois do screenshot.
