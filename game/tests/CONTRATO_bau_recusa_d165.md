# Contrato D-165: baú recusado por falta de ouro mostra o motivo

Bug do usuário: "os baús não abrem com a tecla G". Com o ouro abaixo do preço, `_open()` só gravava `chest_denied`
no log e devolvia false: nada na tela dizia por quê. Testes: `tests/kiting/test_bau_recusa_d165.gd`.
Emenda a D-158 fase 3 (baús). Vale para a tecla G (`interact`, `open_nearest`) e para o clique (`open_chest`),
que passam pelo mesmo `_open`.

## Regra
Uma tentativa de abrir um baú **pago, fechado, ao alcance** (≤ `chest_open_radius`) com `floor(ouro) < preço` é uma
**recusa**. Numa recusa, esse baú mostra três avisos:
1. **Texto no mundo** (um `Label3D` próprio do baú, separado do rótulo de preço): `"Faltam N de ouro"`, com
   `N = preço - floor(ouro)` (ouro fracionário conta o piso; ex.: preço 20, ouro 7,6 -> "Faltam 13 de ouro").
   Fica visível por `denied_feedback_s` e some. Nova recusa durante o aviso refaz o texto (ouro novo) e reinicia o tempo.
2. **Tremor**: o modelo do baú balança na horizontal por `denied_shake_s` (< `denied_feedback_s`) com amplitude
   máxima > 0 e ≤ `denied_shake_amp` (m); ao acabar o deslocamento volta **exatamente** a `Vector3.ZERO` e o nó do
   baú (`get_chest_node(i)`) não saiu do lugar (`global_position` idêntica antes e depois).
3. **Som**: `Sfx.play(denied_sound)` (evento já existente no `sons.tres`, nomeado nos dados; o log `sfx` registra um
   evento com esse nome por recusa).

Nunca mostra o aviso: baú grátis, baú já aberto, abertura bem-sucedida (se o aviso estava visível e o jogador abre
em seguida, o aviso some na hora) e tentativa de longe (fora de `chest_open_radius`).
O log `loot/chest_denied` continua (`{index, price, gold}`).

## Dados (`LootParams`, `res://data/itens_partida.tres`)
| Campo | Tipo | Regra |
|---|---|---|
| `denied_feedback_s` | float | 1.0 a 2.0 (proposta 1.5) |
| `denied_shake_s` | float | > 0 e < `denied_feedback_s` (proposta 0.35) |
| `denied_shake_amp` | float | > 0 e ≤ 0.5 m (proposta 0.12) |
| `denied_sound` | String | evento existente (`Sfx.has_event`), não vazio |

## API em `KitingLoot` (nó `Loot`, `mode.get_loot()`)
- `get_denied_feedback(i: int) -> Dictionary`: `{"visible": bool, "text": String, "remaining": float}`.
  `remaining` = segundos que faltam (0 quando escondido). Índice inválido: `{"visible": false, "text": "", "remaining": 0.0}`.
- `get_denied_label(i: int) -> Label3D`: o rótulo do aviso (um por baú, reaproveitado; a mesma instância antes e depois
  de qualquer número de recusas; `visible` igual a `get_denied_feedback(i).visible`; `text` igual ao do dicionário;
  `global_position.y` acima do baú; não é o rótulo de preço). Índice inválido: null.
- `is_chest_shaking(i: int) -> bool`.
- `get_chest_shake_offset(i: int) -> Vector3`: deslocamento local atual do modelo do baú (y = 0). `Vector3.ZERO` fora do tremor.
- Sem alocação por quadro: nenhum nó novo na árvore do `Chests` por recusa (os rótulos são criados com o baú).
- O tempo corre em `_process` (aparece mesmo que a física esteja parada).
