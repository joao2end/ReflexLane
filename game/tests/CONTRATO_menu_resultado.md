# Contrato: menu principal e tela de resultado

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o usuário.

Itens do backlog: M4 "seleção de elo no menu" (D-010) e M2 "Tela de resultado com elo" (D-009, D-036). Também D-005, D-008 (5 minutos) e **D-077** (o jogo só tem os modos **Kiting** e **Reflexo**; Controle de Wave, Farm e Combos foram removidos).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/ui/test_menu.gd` | `application/run/main_scene` aponta para o menu; menu escolhe modo e os 10 elos (padrão bronze); botões reais (sinal `pressed`) fazem o mesmo que os métodos; Jogar carrega o modo com o elo escolhido; Esc em Kiting e Reflexo volta ao menu. |
| `tests/ui/test_resultado.gd` | `MatchResult` (função pura que monta o resultado e chama `EloScore`); tela de resultado mostra o elo e as estatísticas; botões "Jogar de novo" (mesmo modo e elo) e "Menu"; os modos montam o resultado e abrem a tela ao fim (Kiting vencido, Kiting com tempo esgotado; o Reflexo em `tests/reflexo/`). |
| `tests/guardrails/test_remocao_d077.gd` | D-077: `Flow`, menu, histórico e resultado só com Kiting e Reflexo; pastas, dados, classes e referências dos modos removidos não existem; `EloParams` sem campos do Farm; `MatchResult`/`EloScore`/`BalanceRunner` sem funções dos modos removidos; save antigo com modos removidos carrega (ver `CONTRATO_progressao_historico.md`). |

## Navegação (como trocar de tela sem quebrar os testes)

Menu, raízes dos modos e tela de resultado **navegam do mesmo jeito**:

- `signal scene_requested(next: Node)`: emitido com a próxima tela já instanciada e configurada (ainda fora da árvore).
- `var auto_navigate: bool = true`: quando `true`, depois de emitir o sinal o próprio nó troca a cena atual por `next` (libera a cena atual, põe `next` na raiz e o torna `current_scene`). Quando `false`, só emite o sinal e não toca na árvore; `next` passa a ser de quem recebeu o sinal. Os testes sempre usam `false` (trocar a cena atual derrubaria o GUT).
- A tela de resultado criada por um modo herda o `auto_navigate` do modo.

### `res://src/ui/flow.gd` (funções estáticas, sem estado)
- `const MODE_SCENES: Dictionary = {"kiting": "res://src/modes/kiting/kiting_mode.tscn", "reflexo": "res://src/modes/reflexo/reflexo_mode.tscn"}` (D-077: exatamente essas duas chaves, nessa ordem) e `const MODE_NAMES: Dictionary = {"kiting": "Kiting", "reflexo": "Reflexo"}`.
- `static func build_mode(mode: String, elo: String) -> Node`: instancia a cena do modo e chama `scenario_setup({"elo": elo})` antes de entrar na árvore. Modo desconhecido (inclusive `"farm"`, `"wave"`, `"combos"`) devolve `null`.
- `static func build_menu() -> Node`: instancia `res://src/ui/menu.tscn`.

## Menu: `res://src/ui/menu.tscn`
- Vira a cena principal: `application/run/main_scene` = `res://src/ui/menu.tscn` (ou o `uid://` dela).
- Raiz (Control) com:
  - `select_mode(mode: String)`, `get_mode() -> String`; modos: `"kiting"`, `"reflexo"`. Padrão `"kiting"`. Modo desconhecido (inclusive os removidos) é ignorado.
  - `select_elo(elo: String)`, `get_elo() -> String`; aceita os 10 de `Rules.ELOS`; padrão `"bronze"`. Elo desconhecido é ignorado.
  - `start() -> Node`: `Flow.build_mode(get_mode(), get_elo())`, emite `scene_requested` com ele e devolve o mesmo nó.
  - `scene_requested`, `auto_navigate` (acima).
- Botões (`Button`, procurados pelo texto, sem posição de pixel; maiúsculas não importam):
  - `"Kiting"`, `"Reflexo"`: chamam `select_mode`; são os únicos botões do `ButtonGroup` de modo (D-077). Não há botão "Farm", "Controle de Wave" nem "Combos", nem as linhas de Objetivo (Wave) e Exercício (Combos).
  - Um por elo com o nome de exibição: Ferro, Bronze, Prata, Ouro, Platina, Esmeralda, Diamante, Mestre, Grão-Mestre, Desafiante. Chamam `select_elo`.
  - `"Jogar"`: chama `start()`.
  - `"Histórico"`, `"Controles"`, `"Opções"`: abrem as telas respectivas (contratos próprios).

## Modos (kiting e reflexo, raiz da cena)
- `get_elo() -> String`: o elo jogado (já valia depois de `scenario_setup`).
- `back_to_menu()`: `Flow.build_menu()` e emite `scene_requested`.
- Tecla **Esc** (tecla física `KEY_ESCAPE`) chama `back_to_menu()`. O nome da ação no Input Map fica a critério do implementador.
- `get_result() -> Dictionary`: vazio enquanto a partida roda; ao fim, o dicionário de `MatchResult` (abaixo).
- `get_result_screen() -> Node`: `null` enquanto roda; ao fim, a instância de `resultado.tscn`, filha (direta ou indireta) da raiz do modo, já na árvore e visível.
- Kiting termina ao vencer a fase 5 ou com o tempo esgotado (`get_run().tick(...)` até o fim). Reflexo: `tests/CONTRATO_modo_reflexo.md`.

## Resultado: `res://src/core/match_result.gd` (funções estáticas puras)
- `static func kiting(elo_played: String, state: String, phases_cleared: int, restarts: int, seconds: float) -> Dictionary`
  - chaves: `mode = "kiting"`, `elo_played`, `seconds`, `state` (`"won"`/`"time_up"`), `phases_cleared`, `restarts`, `rating = EloScore.rate_kiting(phases_cleared, restarts, seconds)`.
- No Kiting: `phases_cleared` = 5 se venceu, senão `phase - 1`; `restarts` = `run.phase_restarts`; `seconds` = `run.clock.elapsed`.
- D-077: `MatchResult` não tem mais `farm()`, `wave()`, `combos()` nem `MODE_FARM`/`MODE_WAVE`/`MODE_COMBOS`; `EloScore` não tem mais `rate()` (CS/min), `rate_wave()`, `rate_combos()` nem as constantes `CS_THRESHOLDS`, `WAVE_*`, `COMBO_*`. Ficam `kiting()`/`reflexo()` e `rate_kiting()`/`rate_reflexo()`.

## Tela de resultado: `res://src/ui/resultado.tscn`
- Raiz com `setup(result: Dictionary)` (chamado antes de entrar na árvore), `get_result() -> Dictionary`, `get_rating() -> String` (= `result.rating`), `play_again()`, `go_to_menu()`, `scene_requested`, `auto_navigate`.
- Texto visível (Label / RichTextLabel / Button visíveis, em qualquer lugar da cena):
  - nome de exibição do elo do resultado (ex.: "Grão-Mestre");
  - nenhuma menção a "Farm", "Controle de Wave" ou "Combos" (D-077);
  - Kiting: fases vencidas como `N/5`, número de reinícios junto da palavra "reinícios" (ou "reinicios") e o tempo como `m:ss`.
- Botões: `"Jogar de novo"` → `play_again()` = `Flow.build_mode(result.mode, result.elo_played)` e `scene_requested`; `"Menu"` → `go_to_menu()` = `Flow.build_menu()` e `scene_requested`.

## Fora do contrato (decidir com o usuário)
Ver "Dúvidas" no relatório do testador: modo padrão, texto do botão iniciar, se o menu lembra a última escolha, Esc na tela de resultado.

## D-116 (tela de montagem)

O botao "Jogar" do menu passa a abrir a tela de montagem (`res://src/ui/montagem.tscn`, `open_loadout()`); o botao "Comecar" dela abre o Kiting. `start()` continua abrindo o Kiting direto, com a montagem salva. Contrato: `tests/CONTRATO_arsenal_d116.md`.
