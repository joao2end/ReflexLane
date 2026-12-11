# Contrato: modo Combos (D-049)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita estes testes; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente/usuário.

Decisões: D-049 (combo dentro de uma janela de tempo; nota pela taxa de acerto e pelo tempo de execução), D-008 (5 min), D-031/D-032/D-038 (kit), D-036/D-009 (elo como nota), D-047 (menu, resultado, Esc), D-021 (log).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/combos/test_modo_combos.gd` | dados das janelas; os 3 exercícios (sucesso, fora da janela, ordem errada); reinício entre tentativas; fim por número de tentativas e por 5 min; `MatchResult.combos`; tela de resultado; menu e `Flow` com "Combos". |
| `tests/combos/test_modo_combos_nota.gd` | `EloScore.rate_combos(hit_rate, avg_seconds)`: extremos e monotonia. |
| `tests/ui/test_menu.gd` (alterado) | "combos" deixou de ser o exemplo de modo desconhecido (agora é `"modo_inexistente"`), por D-049. |

## Exercícios (ids)

| id | Combo | Primeiro passo (abre a janela) | Sucesso | Falhas |
| --- | --- | --- | --- | --- |
| `e_flash` | E + Flash: jogar o alvo na parede usando o Flash para se reposicionar | `cast_flash` **ou** `cast_e` | o alvo fica atordoado por ter batido numa parede (E) e o Flash foi usado nesta tentativa, antes do atordoamento, tudo dentro da janela | E acerta sem parede (`no_stun`); janela estoura (`timeout`) |
| `q_w` | Q e depois 3 acertos básicos seguidos no mesmo alvo (procura a passiva inata Ressaca, D-069; o W ativo Correnteza não abre nem falha a tentativa) | `cast_q` | o 3º acerto básico depois do Q (o que soma o dano verdadeiro da passiva) cai dentro da janela | ataque básico acerta antes do Q (`wrong_order`); janela estoura (`timeout`) |
| `r_q_ataque` | R, depois Q (fica invisível), depois ataque básico invisível | `cast_r` | um ataque básico acerta o alvo enquanto `player.is_stealthed()` (avaliado no momento do acerto, antes de qualquer efeito que tire a invisibilidade), depois de R e Q, dentro da janela | Q antes do R ou ataque antes do Q (`wrong_order`); ataque depois que a invisibilidade acabou (`no_stealth`); janela estoura (`timeout`) |

- A janela começa no **primeiro passo** do combo, não no início da tentativa. Tempo de execução de um sucesso = do primeiro passo até o passo que completa o combo.
- Ação fora do combo (ex.: Curar) não conta nem abre a janela. Ação que é passo do combo fora de ordem conta como falha imediata (`wrong_order`), mesmo sem a janela aberta.
- Cada tentativa termina com exatamente um resultado: sucesso ou uma falha.

## Dados: `res://data/combos.tres`

Recurso (script livre, ex.: `res://src/modes/combos/combo_table.gd`) com:
- `exercises: Array` de recursos, um por exercício, cada um com `id: String`, `display_name: String` (não vazio) e `window_seconds: float` (> 0). Os 3 ids acima precisam existir; a ordem do array é a ordem do menu e o primeiro é o padrão.
- `attempts_per_session: int` (> 0): tentativas de uma sessão.
- `pause_seconds: float` (>= 0, ≤ 2): pausa entre o fim de uma tentativa e o início da próxima.
- Janela viável: a do `q_w` cabe 3 ataques (`window_seconds >= 2 * player.attack_cooldown + 0.5` no elo ouro); a do `r_q_ataque` é maior que `q_dash_seconds`.

## Cena: `res://src/modes/combos/combos_mode.tscn`

Raiz com:
- `scenario_setup(cfg: Dictionary)` (antes de entrar na árvore). Chaves:
  - `elo` (padrão `"bronze"`), parâmetros do jogador pelo elo como nos outros modos.
  - `exercise` (padrão: o primeiro de `combos.tres`, `"e_flash"`). Id desconhecido usa o padrão.
  - `player_pos: [x,y,z]`, `target_pos: [x,y,z]`: posições de início de cada tentativa (padrão do implementador).
  - `walls: Array`: quando presente e vazio, o modo **não cria paredes** (os testes criam as suas: `StaticBody3D` na camada de colisão 2, filho da raiz do modo). Sem a chave, o exercício `e_flash` cria pelo menos uma parede (camada 2) numa posição em que o alvo está no alcance do E (`e_range`) a partir de `player_pos` e o E direto, sem Flash, **não** atordoa.
  - `attempts: int`: sobrescreve `attempts_per_session` (testes usam 1–2).
- `get_elo() -> String`, `get_exercise() -> String`, `get_window_seconds() -> float` (não `get_window`, que já existe em Node) (= `window_seconds` do exercício nos dados).
- `get_player() -> Player` (o `player.tscn` de sempre; os testes usam `cast_q/cast_e/cast_r/cast_flash/command_attack`).
- `get_target() -> Node3D`: o alvo (um `Unit`: `is_stunned()`, sinal `damaged`, `take_damage`). **Passivo**: não anda nem ataca. Os testes põem `max_hp`/`hp` em 1e6; o alvo não pode morrer por causa de um combo.
- `get_walls() -> Array`: as paredes que o modo criou (vazio com `walls: []`).
- `get_attempts() -> int`: tentativas terminadas; `get_successes() -> int`: as que deram certo.
- `get_avg_seconds() -> float`: média do tempo de execução dos sucessos (0 sem sucesso).
- `get_attempt_state() -> String`: `"waiting"` (tentativa pronta, janela fechada), `"running"` (janela aberta), `"pause"` (entre tentativas), `"ended"` (sessão acabou).
- `get_clock() -> MatchClock`: a sessão acaba quando o relógio acaba (5 min, D-008), mesmo com tentativas restantes. Tentativa em `"running"` nesse momento conta como falha (`timeout`); em `"waiting"` não conta.
- Navegação igual aos outros modos (`CONTRATO_menu_resultado.md`): `signal scene_requested(next)`, `var auto_navigate`, `back_to_menu()`, Esc volta ao menu, `get_result()`, `get_result_screen()`.

### Reinício entre tentativas
Depois de cada resultado e da pausa: jogador volta a `player_pos`, sem comandos pendentes, com recargas e efeitos zerados (`reset_to` + `reset_kit`, como D-037); alvo volta a `target_pos`, sem atordoamento, com a vida cheia; estado volta a `"waiting"`. As paredes continuam.

### Fim da sessão
Quando `get_attempts() == attempts` (ou o relógio acaba): estado `"ended"`, novas ações não contam, `get_result()` devolve `MatchResult.combos(...)` e a tela `res://src/ui/resultado.tscn` aparece dentro do modo (visível, herda `auto_navigate`). Log `match/ended` uma vez.

## Log (D-021)
- `combo/attempt_started` `{exercise}`: quando a janela abre (primeiro passo).
- `combo/success` `{exercise, seconds}`: um por sucesso; `seconds` = tempo de execução.
- `combo/fail` `{exercise, reason}`: um por falha; `reason` em `timeout`, `wrong_order`, `no_stun`, `no_stealth`.
- `match/ended`: uma vez, no fim da sessão.

## Resultado: `res://src/core/match_result.gd`
`static func combos(elo_played: String, exercise: String, attempts: int, successes: int, avg_seconds: float, seconds: float) -> Dictionary`
- chaves: `mode = "combos"`, `elo_played`, `exercise`, `attempts`, `successes`, `hit_rate` (`successes / attempts`, 0 quando `attempts <= 0`), `avg_seconds`, `seconds`, `rating = EloScore.rate_combos(hit_rate, avg_seconds)`.
- No modo: `attempts`/`successes`/`avg_seconds` dos getters; `seconds` = `get_clock().elapsed`.

## Nota: `EloScore.rate_combos(hit_rate: float, avg_seconds: float) -> String`
Função estática em `res://src/core/elo_score.gd`, devolve um elo de `Rules.ELOS`. Constantes nomeadas (sem número solto). Propriedades exigidas:
- taxa de acerto maior nunca dá nota pior (mesmo tempo); tempo menor nunca dá nota pior (mesma taxa);
- `hit_rate <= 0` → `ferro` (qualquer tempo); `rate_combos(1.0, 0.0)` → `desafiante`;
- `rate_combos(0.5, 0.0)` fica estritamente entre ferro e desafiante; `rate_combos(1.0, 10.0)` fica abaixo de desafiante (o tempo pesa);
- fora do domínio: `hit_rate` limitado a [0, 1], `avg_seconds` negativo vale como 0.
- Os pesos/limiares exatos são proposta do implementador e precisam do "sim" do usuário (como D-036).

## Tela de resultado (extensão de `resultado.tscn`)
Com resultado de combos, mostra (Label/RichTextLabel/Button visíveis): o nome de exibição do elo, os acertos como `sucessos/tentativas` (ex.: `7/10`) e o tempo médio com uma casa decimal (`1.8` ou `1,8`). "Jogar de novo" devolve o modo combos com o mesmo elo **e o mesmo exercício**.

## Menu e Flow
- `Flow.MODE_SCENES["combos"] = "res://src/modes/combos/combos_mode.tscn"`.
- `Flow.build_mode(mode, elo, extra: Dictionary = {})`: o `extra` é somado ao `{"elo": elo}` do `scenario_setup` (usado pelo "Jogar de novo" para passar `exercise`). As chamadas antigas com 2 argumentos continuam valendo.
- Menu: botão `"Combos"` chama `select_mode("combos")`; `start()` com combos devolve a cena de combos com o elo escolhido (exercício padrão).
