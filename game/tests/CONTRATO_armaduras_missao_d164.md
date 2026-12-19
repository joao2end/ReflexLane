# Contrato: armaduras conquistadas pelas missões (D-164, emenda a D-158 fase 1)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-164** (esta), **D-158** fase 1 (missão libera, Pérolas compram; vale para armas, espaços e Seletor), **D-116** (armaduras, missões, montagem), **D-159** (armadura vestida; a montagem veste a heroína), D-137/D-145 (`HudTheme`).

## Regras

| Assunto | Contrato |
| --- | --- |
| Estados da armadura | `ProgressStore.shop_state(id)` e `Loja.item_state(id)` devolvem só `"travada"` ou **`"conquistada"`** (constante nova `CONQUERED` no apoio). Traje da Maré = `"conquistada"` sempre. Nunca `"liberada"` nem `"comprada"` para armadura. Armas e espaços não mudam (`travada`/`liberada`/`comprada`). |
| Conquista | Concluir a missão (`add_mission_stats` ou na partida) conquista a armadura **na hora**: `shop_state == "conquistada"`, `is_unlocked(id)`, `unlocked_armors()` com ela (ordem do arsenal) e `set_loadout(armadura, ...)` aceita, **sem** `buy` e **sem** Pérolas. Gravada no save na hora (antes do fim da partida). A melhoria do Orbe e as demais missões não mudam. |
| Compra | `buy(id_de_armadura)` = false sempre (travada, conquistada, com saldo de sobra); não gasta Pérolas nem muda `owned_items()`. |
| Dados | `progressao.tres`: `shop` com **8** peças (6 armas e `slot_2`, `slot_3`), nesta ordem; `get_item("armadura_*")` = null. Constante de apoio `SHOP_IDS` passa a ter as 8. |
| Loja (tela) | Secção própria de armaduras (as 4, ordem do arsenal), um `Button` por armadura com o nome do arsenal, **sempre `disabled`** (não há o que comprar), sem preço nem nome da moeda no botão/dica. Conquistada: texto/dica com "Conquistada". Travada: "Missão: <nome da missão que a conquista>" (texto, dica ou tela). `buy` da tela com armadura = false. Cores na paleta do `HudTheme` (mesma regra da D-158). |
| Montagem | `select_armor` só aceita armadura conquistada; o botão da armadura travada fica `disabled` e mostra a missão (D-116); a conquistada fica habilitada e **sem** o aviso "Loja". `confirm` leva a armadura ao modo. |
| Aviso (toast) | Missão de armadura concluída na partida: o texto visível do aviso contém "Armadura conquistada", o nome da missão e o nome da armadura. Missão de arma: continua com o nome da missão e o da arma e **não** diz "Armadura conquistada". O log `mission/completed` não muda (`reward` = id da armadura). |
| Migração | Save formato 1/2 com missão de armadura feita (inclusive crédito retroativo): conquistada. Save formato 3 com a armadura em `owned` (comprada antes da D-164): conquistada, mesmo sem a missão feita; as **Pérolas gastas não voltam** (saldo igual ao do arquivo). Formato 3 com a missão feita e sem `owned`: conquistada. Armas/espaços/Seletor: migração da D-158 intacta. Gravar mantém a armadura conquistada e o formato 3. |

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/progressao/test_armaduras_missao_d164.gd` | store: conquista na hora, sem compra, `buy` recusa, `set_loadout`, dados da loja, migração e saldo intacto |
| `tests/arsenal/test_armaduras_missao_d164.gd` | partida: conquista na hora e gravada, aviso "Armadura conquistada" (e o de arma sem ele); montagem só oferece conquistadas |
| `tests/ui/test_loja_armaduras_d164.gd` | tela da Loja: secção de armaduras, "Conquistada" / "Missão: <nome>", sem preço nem compra |

## Testes travados alterados (citam a D-164)

| Arquivo | Mudança |
| --- | --- |
| `tests/_support/progressao_d158.gd` | `SHOP_IDS` sem as 3 armaduras; novas constantes `CONQUERED`, `ARMOR_MISSIONS` |
| `tests/progressao/test_progressao_dados_d158.gd` | loja de 8 peças sem armadura; curva de preços sem a Armadura do Relâmpago |
| `tests/progressao/test_loja_store_d158.gd` | missão da armadura conquista (não "libera"); migração: armadura `conquistada`; `owned` conferido só para armas e espaços |
| `tests/arsenal/test_missoes_progresso.gd`, `tests/arsenal/test_missoes_partida.gd` | armaduras `conquistada` em vez de `liberada`; `unlocked_armors` inclui as conquistadas |
| `tests/arsenal/test_armadura_vestida_d159.gd` | a montagem não compra a armadura: a missão basta |

Rodar: `.\scripts\test.ps1 -Filter d164`, e também `-Filter d158`, `-Filter test_missoes`, `-Filter test_montagem`, `-Filter test_arsenal_dados`, `-Filter d159`, `-Filter test_decisoes`.
