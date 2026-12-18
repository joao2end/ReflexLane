# Contrato: métricas de desempenho gravadas pelo jogo (D-150)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: D-150 (este contrato), D-002 (performance), D-021 (log estruturado JSONL), D-022 (harness sem janela), D-123/D-129 (engasgos no mundo aberto), D-139 (VSync e limite de quadros).

Objetivo: o usuário relata "aspecto de travamento". O jogo real, no PC dele, grava métricas que permitem **achar a causa** de cada engasgo: o que o quadro gastou (process, física, render CPU, GPU), o que o jogo estava fazendo (eventos, contadores, contexto) e em que máquina/configuração.

## Testes

| Arquivo | O que trava |
| --- | --- |
| `tests/core/test_metricas_d150.gd` | dados (`metricas.tres`), opção salva, `should_autostart`, nome/rotação dos arquivos, cabeçalho, agregação com tempos injetados, engasgos, contadores/eventos, escrita em lote, limite por arquivo, fechamento, opção desligada, sem alocação e orçamento de tempo |
| `tests/kiting/test_metricas_jogo_d150.gd` | autoload registrado e parado no headless, contexto e eventos do Kiting real, blocos do mundo contados, toggle nas Opções, desligar pela opção fecha a sessão, `--metricas=off` nos scripts do harness, commit no export |
| `tests/core/test_metricas_ps1_d150.gd` | `scripts/metricas.ps1 -Json` sobre um arquivo de exemplo: totais, engasgos por minuto, piores momentos e o que mais pesou |

Todos headless. Arquivos só em pastas `user://test_metricas_d150_<pid>_<usec>_<rand>/` (apagadas no `after_each`); o `user://logs/metricas/` real nunca é tocado pelos testes. `MetricsSettings.set_default_path` aponta para arquivo temporário e volta a `""` no `after_each`.

## Formato: JSON Lines (`.jsonl`)

Escolha: JSONL, não CSV. Motivos: (1) há quatro tipos de linha com campos diferentes (sessão, intervalo, engasgo, fim) e campos aninhados (máquina, contexto, contadores, eventos), que CSV não representa sem várias tabelas; (2) é o formato do log da D-021, lido por `ConvertFrom-Json` no PowerShell 5.1 sem dependências; (3) uma linha por registro sobrevive a um fechamento abrupto (só a última linha pode ficar truncada, e o leitor a ignora). Custo: arquivos maiores que CSV, limitados pela rotação.

- Pasta: `MetricsParams.dir` (padrão `user://logs/metricas`). Nome: hora **local** de início, `AAAA-MM-DD_HH-MM-SS.jsonl` (ex.: `2026-12-18_21-04-09.jsonl`); se já existir, `_2`, `_3`... antes da extensão. Regex dos arquivos de métricas: `^\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}(_\d+)?\.jsonl$`.
- Cada linha é um objeto JSON com `"tipo"`. Ordem: 1 `sessao`, depois `intervalo` e `engasgo` intercalados na ordem do tempo, eventualmente 1 `limite`, e 1 `fim` ao fechar.
- Números em JSON (float/int); tempos em ms com o sufixo `_ms`, segundos com `_s`. `t_s` = tempo da sessão = soma dos `frame_ms` recebidos até aquele ponto / 1000 (não é relógio de parede: com tempos injetados o resultado é determinístico).

### Linha `sessao` (cabeçalho, a primeira, gravada e descarregada em disco no `start_session`)

```
{"tipo":"sessao","formato":1,"versao":"0.x.y","commit":"abc1234|dev","godot":"4.7.2.stable...",
 "inicio":"2026-12-18T21:04:09","so":"Windows 11 ...",
 "maquina":{"cpu":"AMD Ryzen 7 5700X 8-Core Processor","nucleos":16,"memoria_mb":32694,
            "gpu":"<RenderingServer.get_video_adapter_name()>","gpu_fabricante":"...","gpu_tipo":"discreta|integrada|virtual|cpu|outra",
            "gpu_driver":"<OS.get_video_adapter_driver_info() unido por ' '; '' se vazio>","api_video":"<get_video_adapter_api_version()>",
            "renderizador":"forward_plus|mobile|gl_compatibility"},
 "tela":{"resolucao_tela":[w,h],"janela":[w,h],"modo_janela":"janela|minimizada|maximizada|tela_cheia|tela_cheia_exclusiva","hz":60.0,"escala":1.0},
 "vsync":"desligado|ligado|adaptativo|mailbox","max_fps":120,
 "graficos":{<GraphicsSettings.shared().get_all()>},
 "parametros":{"interval_s":1.0,"hitch_min_ms":33.3,"hitch_median_factor":2.5,"slow_frame_ms":33.3,"severe_frame_ms":50.0},
 "args":[<OS.get_cmdline_user_args()>]}
```

- `versao` = `ProjectSettings.get_setting("application/config/version")`, que passa a existir e não é vazia no `project.godot`.
- `commit` = conteúdo (sem espaços) de `res://build_commit.txt` se existir; senão `"dev"`. `scripts/export.ps1` grava o hash curto do `HEAD` nesse arquivo antes de exportar (e o inclui no pacote: filtro de exportação para `build_commit.txt`); o arquivo fica no `.gitignore`.
- No headless, campos de GPU/tela podem vir vazios ou 0, mas **todas as chaves existem** com o tipo indicado (string, número, array de 2 números, dicionário).

### Linha `intervalo` (uma por intervalo fechado)

O intervalo fecha quando a soma dos `frame_ms` desde o último fechamento chega a `interval_s * 1000`. `close_session` fecha também o intervalo parcial (se tiver ≥ 1 quadro).

| Chave | Significado |
| --- | --- |
| `t_s`, `dur_s` | fim do intervalo (tempo da sessão) e duração (soma dos `frame_ms` / 1000) |
| `quadros` | quadros no intervalo |
| `fps` | `quadros / dur_s` |
| `ft_media_ms`, `ft_p50_ms`, `ft_p95_ms`, `ft_p99_ms`, `ft_max_ms` | tempo de quadro; percentil por posição mais próxima: valores ordenados, índice `ceil(p*n)-1` (o mesmo do `PerfProbe`) |
| `acima_33`, `acima_50` | quadros com `frame_ms > slow_frame_ms` e `> severe_frame_ms` |
| `engasgos` | quadros classificados como engasgo (inclusive os que passaram do limite de linhas) |
| `process_media_ms`, `process_max_ms` | tempo de `_process` (Performance `TIME_PROCESS` × 1000) |
| `fisica_media_ms`, `fisica_max_ms` | `TIME_PHYSICS_PROCESS` × 1000 |
| `render_cpu_media_ms`, `render_cpu_max_ms` | `RenderingServer.viewport_get_measured_render_time_cpu` + `get_frame_setup_time_cpu` (ms) |
| `gpu_media_ms`, `gpu_max_ms` | `viewport_get_measured_render_time_gpu` (ms; a medição é ligada com `viewport_set_measure_render_time(rid, true)` no início da sessão e desligada no fim) |
| `draw_calls_media`, `draw_calls_max` | `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` |
| `primitivas_media`, `primitivas_max` | `RENDER_TOTAL_PRIMITIVES_IN_FRAME` |
| `pipelines` | compilações de pipeline no intervalo (soma por quadro; no jogo, diferença entre quadros da soma dos monitores `PIPELINE_COMPILATIONS_CANVAS/MESH/SURFACE/DRAW/SPECIALIZATION`, que são acumulados) |
| `contadores` | `{nome: soma no intervalo}` para cada nome de `COUNTER_NAMES` (sempre todos, 0 se nada) |
| `contadores_max` | `{nome: maior valor num único quadro}` |
| `objetos`, `nos`, `nos_orfaos` | `OBJECT_COUNT`, `OBJECT_NODE_COUNT`, `OBJECT_ORPHAN_NODE_COUNT` lidos ao fechar |
| `mem_estatica_mb`, `mem_video_mb` | `MEMORY_STATIC` e `RENDER_VIDEO_MEM_USED` em MiB, lidos ao fechar |
| `eventos` | lista `[{"t_s":..,"tipo":"..","detalhe":".."}]` dos eventos anotados no intervalo, até `max_events_per_interval` |
| `eventos_descartados` | eventos além do limite |
| `ctx` | contexto (ver abaixo), lido ao fechar |

### Linha `engasgo`

Um quadro é engasgo quando `frame_ms > max(hitch_min_ms, hitch_median_factor * mediana_ref)`, com `mediana_ref` = `ft_p50_ms` do **último intervalo fechado** (0 antes do primeiro fechamento, ou seja, só vale `hitch_min_ms`). Isso evita ordenar a janela a cada quadro. No máximo `max_hitch_lines_per_interval` linhas por intervalo; os excedentes só somam em `engasgos`.

```
{"tipo":"engasgo","t_s":..,"quadro":<índice 1-based do quadro na sessão>,"ft_ms":..,"limiar_ms":..,"mediana_ms":..,
 "process_ms":..,"fisica_ms":..,"render_cpu_ms":..,"gpu_ms":..,"draw_calls":..,"primitivas":..,"pipelines":..,
 "contadores":{nome: <valor do quadro do engasgo + do quadro anterior>},
 "eventos":[<eventos anotados no quadro do engasgo e no anterior>],
 "ultimo_evento":{"tipo":..,"detalhe":..,"ha_ms":<t do engasgo − t do evento, ms>} ou null,
 "ctx":{...}}
```

Atribuição: contadores e eventos anotados entre duas chamadas de `push_frame` pertencem ao quadro da próxima chamada (o `delta` medido no `_process` cobre o trabalho do quadro anterior; por isso o engasgo leva também os do quadro anterior). O `t_s` do engasgo inclui o próprio quadro.

### Linha `limite` e linha `fim`

- Quando o tamanho escrito + pendente passaria de `max_file_bytes`, grava uma vez `{"tipo":"limite","t_s":..}` e para de acrescentar intervalos/engasgos (continua contando para o `fim`). O arquivo final fica ≤ `max_file_bytes + 4096`.
- `close_session(motivo)` grava o intervalo parcial, depois `{"tipo":"fim","t_s":..,"quadros":<total>,"intervalos":<total>,"engasgos":<total>,"motivo":"saida|desligado|...","fim":"<ISO local>"}`, descarrega e fecha o arquivo. Idempotente (segunda chamada não faz nada). `motivo` padrão `"saida"`.

## Contexto (`ctx`)

Fonte: `set_context_source(node)`; com fonte nula, o `get_tree().current_scene` se tiver `get_metrics_context()`. Sem fonte válida: `{"cena": <scene_file_path da cena atual ou "">}`. O dicionário só é montado ao fechar intervalo e em engasgo (nunca em quadro comum).

`KitingMode.get_metrics_context() -> Dictionary` (chaves obrigatórias e tipos):

| Chave | Valor |
| --- | --- |
| `cena` | `"kiting"` |
| `submodo` | `get_submode()` |
| `nivel` | `get_level()` |
| `fase` | `get_run().phase` (int) |
| `estado` | `get_run().state` |
| `pausado` | `is_paused()` |
| `tempo_partida_s` | tempo de partida (float ≥ 0) |
| `inimigos` | inimigos vivos em `get_enemies()` (int) |
| `chefe` | `get_boss() != null` e vivo (bool) |
| `formacao` | `get_formation_id()` |
| `projeteis` | `get_projectiles().size()` + gosmas no ar + poças (int ≥ 0) |
| `particulas` | sistemas de partículas emitindo agora (int ≥ 0) |
| `luzes_dinamicas` | `get_dynamic_lights().get_active_count()` (0 sem luzes) |
| `chunks_ativos` | `get_active_chunks().size()` |
| `hora_do_dia` | `get_day_night().get_time_of_day()` (float) |
| `periodo` | `String(get_day_night().get_phase())` |
| `heroi` | `[x, z]` da heroína |

## Classes

### `res://src/core/metrics_params.gd` (`class_name MetricsParams extends Resource`) e `res://data/metricas.tres`

`@export` com os valores do `.tres` dentro destas faixas: `interval_s` 1.0 (0,5–5), `flush_interval_s` 5.0 (≥ `interval_s`, ≤ 10), `hitch_min_ms` 33.3 (30–50), `hitch_median_factor` 2.5 (2–4), `slow_frame_ms` 33.3, `severe_frame_ms` 50.0 (> `slow_frame_ms`), `frame_capacity` 4096 (≥ 2048; quadros guardados por intervalo para os percentis: acima disso o quadro conta em média/máx/limiares/engasgos mas não entra nos percentis), `max_hitch_lines_per_interval` 20 (1–100), `max_events_per_interval` 32 (8–256), `max_files` 30 (5–100), `max_file_bytes` 8 000 000 (1 MB–50 MB), `max_total_bytes` 100 000 000 (≥ `max_file_bytes`), `dir` `"user://logs/metricas"`.

### `res://src/core/metrics_settings.gd` (`class_name MetricsSettings extends RefCounted`)

Como `AudioSettings`/`GraphicsSettings`: `const DEFAULT_PATH = "user://metricas.cfg"`, seção `[metricas]`, chave `enabled`. `static set_default_path(path)` (`""` volta ao padrão; derruba a instância compartilhada), `static get_default_path()`, `static shared()`, `_init(path = "")`, `reload()`, `save() -> bool`, `is_enabled() -> bool` (padrão `true`; arquivo ausente/corrompido/valor não booleano = `true`), `set_enabled(on) -> void` (emite `changed(enabled: bool)` só quando muda; não grava sozinho), `get_path()`.

### `res://src/core/metrics_recorder.gd` (`class_name MetricsRecorder extends Node`), autoload `Metricas`

`project.godot`: `Metricas="*res://src/core/metrics_recorder.gd"`. `process_mode = PROCESS_MODE_ALWAYS` (pausa também é medida).

Constantes:
- Contadores (índices int): `C_CHUNKS_ACTIVATED = 0`, `C_CHUNKS_BUILT = 1`, `C_ENEMIES_SPAWNED = 2`, `C_PROJECTILES_FIRED = 3`, `C_EFFECTS_STARTED = 4`; `COUNTER_NAMES: PackedStringArray = ["chunks_ativados","chunks_montados","inimigos_surgidos","projeteis_disparados","efeitos_iniciados"]` (mesma ordem).
- Eventos (`StringName`): `EV_PHASE_START = &"fase_inicio"`, `EV_PHASE_RESTART = &"fase_reinicio"`, `EV_BOSS_SPAWN = &"chefe_surge"`, `EV_BOSS_DEATH = &"chefe_morre"`, `EV_FORMATION = &"formacao"`, `EV_ABILITY = &"habilidade"`, `EV_DAYTIME = &"hora_do_dia"`, `EV_PAUSE = &"pausa"`, `EV_LOADING = &"carregamento"`, `EV_SCENE = &"cena"`.
- `ARG_OFF = "--metricas=off"`, `ARG_ON = "--metricas=on"`, `BUILD_COMMIT_PATH = "res://build_commit.txt"`, `FILE_REGEX` (a regex acima).

API:
- `static should_autostart(args: PackedStringArray, display_name: String, enabled: bool) -> bool`: `ARG_OFF` presente → `false`; senão `ARG_ON` → `true`; senão `display_name == "headless"` → `false`; senão `enabled`.
- `static session_file_name(dt: Dictionary) -> String` (dicionário de `Time.get_datetime_dict_from_system()`): `"%04d-%02d-%02d_%02d-%02d-%02d.jsonl"`.
- `static rotate(dir: String, max_files: int, max_total_bytes: int) -> int`: só considera arquivos que casam `FILE_REGEX`; ordena por nome (cronológico) e apaga os mais antigos até sobrarem no máximo `max_files - 1` **e** o total em bytes deles ≤ `max_total_bytes`; devolve quantos apagou; outros arquivos da pasta ficam intactos. Chamada pelo `start_session` antes de criar o arquivo novo.
- `start_session(params: MetricsParams = null, dir_override: String = "") -> bool`: `null` = carrega `res://data/metricas.tres`; cria a pasta, roda `rotate`, cria o arquivo, grava e descarrega o cabeçalho, liga a medição de render, conecta (uma vez) ao `changed` da instância **vigente** de `MetricsSettings.shared()`. Se já gravando, fecha a sessão anterior antes. Devolve `false` se não conseguir abrir o arquivo. **Não** consulta a opção (quem consulta é `start_if_enabled` e o autostart).
- `start_session` funciona com o nó fora da árvore (sem viewport: sem medição de render; os testes usam instâncias fora da árvore e alimentam só por `push_frame`). A amostragem real fica no `_process` (o `start_session` não chama `set_process`).
- `start_if_enabled(params = null, dir_override = "") -> bool`: com `MetricsSettings.shared().is_enabled() == false` não cria pasta nem arquivo e devolve `false`.
- `is_recording() -> bool`, `get_session_path() -> String`, `get_params() -> MetricsParams`.
- `push_frame(frame_ms: float, process_ms: float, physics_ms: float, render_cpu_ms: float, gpu_ms: float, draw_calls: int, primitives: int, pipelines: int) -> void`: um quadro. Sem sessão: não faz nada. **Sem alocação** em quadro comum (só escreve em `Packed*Array` pré-alocados no `start_session` e em campos numéricos); monta dicionários/strings só ao fechar intervalo ou em engasgo.
- `sample_frame(delta: float) -> void`: lê os monitores/RenderingServer e chama `push_frame(delta * 1000, ...)`. O `_process` do autoload chama quando gravando.
- `add_count(counter: int, n: int = 1) -> void`: soma no quadro corrente (índice fora de faixa é ignorado). Sem sessão: não faz nada.
- `note_event(kind: StringName, detail: String = "") -> void`: anota no quadro corrente (anel de tamanho fixo). Sem sessão: não faz nada.
- `set_context_source(node: Node) -> void`.
- `flush() -> void`: grava as linhas pendentes de uma vez (`store_string` + `flush`) e incrementa `get_flush_count()`. Chamada automaticamente ao fechar um intervalo quando já passaram `flush_interval_s` (tempo da sessão) desde o último flush, e no `close_session`. O cabeçalho conta como o 1º flush. `get_pending_line_count() -> int`.
- `close_session(reason: String = "saida") -> void` (ver acima).
- `get_interval_count() -> int`, `get_hitch_count() -> int`, `get_frame_count() -> int`, `get_last_interval() -> Dictionary` (cópia do último `intervalo`), `get_frame_capacity() -> int`.
- Fechamento ao sair: `NOTIFICATION_WM_CLOSE_REQUEST` e `_exit_tree` chamam `close_session("saida")`.
- Autoload `_ready`: se `should_autostart(OS.get_cmdline_user_args(), DisplayServer.get_name(), MetricsSettings.shared().is_enabled())`, `start_session()`. Ao trocar a opção: desligada → `close_session("desligado")`; ligada (fora do headless) → nova sessão. Troca de `current_scene` gera `note_event(EV_SCENE, scene_file_path)`.
- Também anota `Log.event("metricas", "sessao", {"arquivo": <caminho global>})` ao abrir (opcional, não testado).

## Quem chama o coletor (jogo)

- `KitingMode`: `EV_PHASE_START` (detalhe = número da fase) a cada fase iniciada; `EV_PHASE_RESTART`; `EV_BOSS_SPAWN`/`EV_BOSS_DEATH`; `EV_FORMATION` (id); `EV_ABILITY` (slot) a cada habilidade usada; `EV_DAYTIME` (novo período) quando o período do dia muda; `EV_PAUSE` (`"on"`/`"off"`); `EV_LOADING` (`"inicio"`/`"fim"`) na preparação do mundo. `C_ENEMIES_SPAWNED` por inimigo surgido; `C_PROJECTILES_FIRED` por projétil inimigo/da heroína disparado; `C_EFFECTS_STARTED` por efeito de partícula/luz dinâmica iniciado.
- `WorldChunks`: `C_CHUNKS_ACTIVATED` por bloco que fica ativo em `update_focus` (inclusive a primeira ativação); `C_CHUNKS_BUILT` por bloco montado (`_build_chunk`).
- Tudo via o autoload `Metricas` (sem sessão, as chamadas não fazem nada e custam só a checagem).

## Opções

`res://src/ui/opcoes.gd`: `const METRICS_NAME = "Registrar métricas de desempenho"`, `const METRICS_HINT` (não vazia, ≤ 80 caracteres, ex.: "Grava FPS, CPU e GPU em arquivo para achar travadas"), `get_metrics_toggle() -> CheckButton` (visível, habilitado, texto = `METRICS_NAME`, estado inicial = `MetricsSettings.shared().is_enabled()`). Alternar chama `set_enabled` e `save()` na hora. Não entra em `GraphicsSettings.KEYS` (os testes da D-139/D-143 travam 8 opções gráficas).

## Harness (D-022)

`scripts/perf.ps1`, `scripts/shot.ps1` e `scripts/scenario.ps1` passam `--metricas=off` nos argumentos de usuário (depois do `--`), para medições e capturas não encherem a pasta do jogador.

## `scripts/metricas.ps1`

ASCII puro (PowerShell 5.1). Parâmetros: `-Path` (arquivo `.jsonl` ou pasta; padrão `%APPDATA%\Godot\app_userdata\Reflex Lane\logs\metricas`), `-Top` (padrão 10), `-Json` (imprime só um objeto JSON no stdout, `ConvertTo-Json -Depth 8`), `-List` (lista as sessões). Pasta → usa o arquivo mais novo pelo nome que casa a regex. Linhas que não são JSON válido (ex.: última linha truncada por queda) são ignoradas.

Saída `-Json`:

| Chave | Cálculo |
| --- | --- |
| `arquivo` | caminho lido |
| `maquina` | `{cpu, gpu, nucleos}` do cabeçalho |
| `vsync`, `max_fps` | do cabeçalho |
| `duracao_s` | soma de `dur_s` dos intervalos |
| `quadros` | soma de `quadros` |
| `fps_media` | `quadros / duracao_s` |
| `ft_p99_pior_ms` | maior `ft_p99_ms` entre os intervalos |
| `ft_p99_mediana_ms` | mediana dos `ft_p99_ms` (posição mais próxima, `ceil(0,5n)-1`) |
| `acima_33`, `acima_50`, `engasgos` | somas dos intervalos |
| `engasgos_por_min` | `engasgos / (duracao_s / 60)` |
| `encerrada` | `true` se tem linha `fim` |
| `piores` | até `-Top` linhas `engasgo`, por `ft_ms` decrescente: `{t_s, ft_ms, maior_componente, pistas, ctx}` |
| `piores_intervalos` | até 5 intervalos por `ft_p99_ms` decrescente: `{t_s, ft_p99_ms, ft_max_ms, ctx}` |

- `maior_componente`: entre `process`, `fisica`, `render_cpu`, `gpu`, o de maior excesso `valor_no_engasgo − media_da_sessao`, com a média da sessão de cada componente = média dos `*_media_ms` dos intervalos ponderada por `quadros`.
- `pistas` (lista de strings): `"compilacao_pipeline"` se `pipelines > 0`; `"chunks"` se `contadores.chunks_ativados + contadores.chunks_montados > 0`; `"evento:<tipo>"` para cada evento do engasgo; `"draw_calls"` se `draw_calls > 1,5 ×` a média ponderada de `draw_calls_media`.
- Sem `-Json`: texto em português sem acentos com os mesmos números, as 10 piores linhas (`t`, ms, maior componente, pistas, fase/submodo/inimigos/hora) e os 5 piores intervalos.

## Custo (D-002)

Medidos headless no `test_metricas_d150.gd` (instância própria, não o autoload):
- `push_frame` em quadro comum: média ≤ 25 µs por chamada (5000 chamadas).
- `sample_frame`: média ≤ 60 µs por chamada (2000 chamadas).
- Quadro que fecha um intervalo com 2000 quadros guardados: ≤ 3 ms.
- Sem alocação por quadro: 3000 `push_frame` + `add_count` comuns num intervalo aberto não aumentam `OS.get_static_memory_usage()` em mais de 4 KiB nem `Performance.OBJECT_COUNT`, e o número de linhas pendentes não muda.
- Sem I/O por quadro: entre flushes, `get_flush_count()` não muda; com `interval_s` 1 e `flush_interval_s` 5, 4,5 s de quadros dão 1 flush (o do cabeçalho) e 5 s dão 2.
