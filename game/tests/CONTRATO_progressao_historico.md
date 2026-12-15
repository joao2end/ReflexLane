# Contrato: progressão de elo e histórico entre sessões

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Itens do backlog: fila #13 "Histórico de evolução do elo entre sessões" e D-054 (progressão de elo). Constrói sobre `tests/CONTRATO_menu_resultado.md` (D-047): mesma navegação (`scene_requested`, `auto_navigate = false` nos testes), mesmo `MatchResult`, mesma tela de resultado.

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/progressao/test_progressao.gd` | D-054: `ProgressStore.next_elo`; maior elo alcançado só sobe; tela de resultado oferece "Próximo elo" (botão principal, com foco) só no Kiting vencido abaixo de Desafiante; o botão abre o Kiting no elo seguinte; Kiting vencido salva a promoção, tempo esgotado não; o menu abre no maior elo salvo (Bronze sem save ou com save corrompido) e continua aceitando qualquer elo. |
| `tests/progressao/test_historico.gd` | `ProgressStore`: registro `{date, mode, elo_played, rating, stats}`, persistência entre instâncias (recarregar = ler o mesmo arquivo), arquivo ausente/corrompido/com formato errado não quebra, limite de tamanho, `append` rápido; cada partida encerrada (Kiting e Reflexo) grava um registro; tela "Histórico" acessível pelo menu, com as últimas N partidas por modo e a série de evolução. |
| `tests/_support/progress_test.gd` | Utilitários comuns (arquivo temporário, navegação, textos, botões). Não é teste. |

Os testes nunca tocam no save real: usam `user://test_progresso_<aleatório>.json` e apagam no `after_each`.

## `res://src/core/progress_store.gd` (RefCounted; `class_name ProgressStore` recomendado)

Save local pequeno em JSON. Não é autoload: quem precisa cria uma instância (é barato).

### Estáticos
- `const DEFAULT_PATH: String = "user://progresso.json"` (D-054).
- `const MAX_RECORDS: int` — limite de registros guardados (sugestão: 500). Ao passar, descarta os mais antigos. Mantém o JSON pequeno.
- `static func set_default_path(path: String) -> void` / `static func get_default_path() -> String`: caminho usado por `new()` sem argumento e, portanto, pelo menu, pelos modos e pelas telas. `set_default_path("")` volta ao `DEFAULT_PATH`. Os testes trocam o padrão para um arquivo temporário e restauram no fim.
- `static func next_elo(elo: String) -> String`: o elo seguinte em `Rules.ELOS` (`"ferro"` → `"bronze"`, …, `"grao_mestre"` → `"desafiante"`); `""` para `"desafiante"` e para elo desconhecido.

### Instância
- `_init(path: String = "")`: `""` = `get_default_path()`. Já lê o arquivo (equivale a `reload()`).
- `get_path() -> String`.
- `reload() -> void`: relê o arquivo. **Arquivo ausente, vazio, JSON inválido ou com formato errado = começa vazio**, sem erro fatal (pode avisar no log). Registros sem `mode` ou `rating` são ignorados; `highest_elo` fora de `Rules.ELOS` é ignorado.
- `save() -> bool`: grava o arquivo (síncrono; o JSON é pequeno). `true` se gravou.
- `append(result: Dictionary) -> Dictionary`: transforma um resultado do `MatchResult` num registro, acrescenta ao fim, **grava** e devolve o registro. Resultado sem `mode` ou sem `rating` não grava nada e devolve `{}`.
  - Registro: `date` (data e hora local ISO 8601, `AAAA-MM-DDTHH:MM:SS`, ex.: `Time.get_datetime_string_from_system()`), `mode`, `elo_played`, `rating`, `stats` (Dictionary com as demais chaves do resultado: Kiting `state`, `phases_cleared`, `restarts`, `seconds`; Reflexo `state`, `dodged`, `hit`, `dodge_rate`, `avg_reaction_ms`, `seconds`).
- `history(mode: String = "") -> Array`: registros do modo, do mais antigo ao mais novo; `""` = todos.
- `recent(mode: String, n: int) -> Array`: os `n` mais recentes do modo, **do mais novo ao mais antigo**.
- `rating_indices(mode: String) -> Array`: índice de `rating` em `Rules.ELOS` (0 = ferro … 9 = desafiante) de cada registro do modo, do mais antigo ao mais novo (dados do gráfico de evolução).
- `highest_elo() -> String`: maior elo alcançado por promoção; `""` quando nunca houve.
- `unlock_elo(elo: String) -> bool`: sobe o maior elo para `elo` se for maior que o atual (nunca desce), grava e devolve `true`; elo menor/igual ou desconhecido não muda nada e devolve `false`.

### Formato do arquivo (versão 1)
```json
{"version": 1, "highest_elo": "ouro", "history": [{"date": "2026-12-10T18:00:00", "mode": "kiting", "elo_played": "prata", "rating": "ouro", "stats": {"state": "won", "phases_cleared": 5, "restarts": 0, "seconds": 170.0}}]}
```
Os testes escrevem esse formato à mão para conferir a leitura.

## Fim da partida nos modos (Kiting e Reflexo)
- Quando a partida termina e o resultado é montado (o mesmo instante em que `get_result()` deixa de ser vazio), o modo grava **uma vez** `ProgressStore.new().append(result)` (caminho padrão).
- **Kiting vencido** (`state == "won"`) no elo X: além do registro, `unlock_elo(next_elo(X))` (D-054). Tempo esgotado não promove. Reflexo não promove.

## Tela de resultado (`res://src/ui/resultado.tscn`), além do contrato D-047
- `get_next_elo() -> String`: `next_elo(result.elo_played)` quando `result.mode == "kiting"` e `result.state == "won"`; senão `""` (inclui Desafiante vencido e todo resultado de Reflexo).
- Botão **"Próximo elo"** (aceita também "Proximo elo"; maiúsculas não importam):
  - com próximo elo: visível, habilitado e **com o foco** (`has_focus()`) depois de entrar na árvore — é o botão principal (Enter/Espaço o aciona);
  - sem próximo elo: inexistente, invisível ou desabilitado.
- `next_elo() -> Node`: com próximo elo, `Flow.build_mode("kiting", get_next_elo())`, emite `scene_requested` e devolve o nó; sem próximo elo, não emite nada e devolve `null`. O botão chama isso.
- A nota da partida (D-036) continua visível como antes.

## Menu (`res://src/ui/menu.tscn`), além do contrato D-047
- Ao abrir (até o fim do `_ready`), seleciona `ProgressStore.new().highest_elo()`; se vazio (sem save, save corrompido), `"bronze"`. O modo padrão continua `"kiting"`.
- `select_elo` continua aceitando os 10 elos, acima ou abaixo do maior alcançado (treino livre, D-054). Escolher um elo no menu **não** grava nada.
- Botão **"Histórico"** (aceita "Historico") → `open_history() -> Node`: instancia `res://src/ui/historico.tscn`, emite `scene_requested` e devolve o nó.

## Tela de histórico: `res://src/ui/historico.tscn`
- Raiz (Control) com `scene_requested`, `auto_navigate` (como as outras telas). Lê o save do caminho padrão ao entrar na árvore.
- `const SHOWN: int = 10` — quantas partidas a lista mostra.
- `select_mode(mode: String)`, `get_mode() -> String` (padrão `"kiting"`; aceita os modos de `Flow.MODE_SCENES` = `"kiting"` e `"reflexo"` (D-077); desconhecido, inclusive `"farm"`, `"wave"` e `"combos"`, é ignorado). Botões `"Kiting"` e `"Reflexo"` (mesmo `ButtonGroup`, só esses dois) chamam `select_mode`.
- `get_entries() -> Array`: `recent(get_mode(), SHOWN)` (mais novo primeiro).
- `get_series() -> Array`: `rating_indices(get_mode())` (o gráfico/linha de evolução desenha isso; forma livre).
- Texto visível: para cada partida listada, o nome de exibição da nota (ex.: "Grão-Mestre") e o elo jogado; com o modo sem partidas, uma mensagem com "nenhuma" (ex.: "Nenhuma partida ainda").
- Botão `"Menu"` → `go_to_menu()`: `Flow.build_menu()` e `scene_requested`.

## Save antigo com modos removidos (D-077)
Decisão do testador: um save gravado antes da D-077 pode ter registros com `mode` = `"farm"`, `"wave"` ou `"combos"`. Ele **carrega sem erro** e esses registros **ficam no arquivo** (não se apaga dado do usuário; o código antigo está no git), mas ficam **escondidos**: o histórico só tem as abas Kiting e Reflexo, `select_mode` de um modo removido é ignorado, e nenhuma tela mostra "Farm", "Controle de Wave" ou "Combos". `history("")` continua devolvendo todos os registros válidos (inclusive os antigos); `append` por cima do save antigo preserva os registros antigos. O maior elo salvo continua valendo. Testes: `tests/guardrails/test_remocao_d077.gd` (`test_save_antigo_com_modos_removidos_carrega_sem_quebrar`, `test_historico_so_lista_kiting_e_reflexo`).

## Desempenho
- `append` com o histórico cheio (`MAX_RECORDS`) leva menos de 8 ms (mediana de 10), dentro de meio frame a 60 FPS. Nada de gravação a cada frame: só no fim da partida e em `unlock_elo`.

## Efeito colateral nos testes antigos (avisar o gerente)
`tests/ui/test_menu.gd::test_padroes_kiting_e_bronze` e os testes de fim de partida de `tests/ui/test_resultado.gd` usam o caminho padrão. Depois desta funcionalidade eles gravam/leem `user://progresso.json` de verdade (o mesmo do jogo). Ajuste sugerido, a travar pelo gerente: `before_each` com `ProgressStore.set_default_path("user://test_progresso_<aleatório>.json")` e `after_each` apagando o arquivo e restaurando o padrão.

## Fora do contrato (decidir com o usuário)
- Vencer em Desafiante grava "desafiante" como maior elo alcançado? E vencer em um elo escolhido livremente acima do maior alcançado promove normalmente (contrato atual: sim, qualquer vitória promove para o seguinte)?
- O menu deve destacar o maior elo alcançado (ex.: cadeado nos elos acima)?
- Quantas partidas na lista (contrato: 10) e quanto histórico guardar (contrato: `MAX_RECORDS`, sugestão 500).
