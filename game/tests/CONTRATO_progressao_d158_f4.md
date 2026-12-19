# Contrato: seletor do sorteio (D-158, fase 4)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisão: **D-158** (progressão no estilo do Megabonk, só a mecânica; nomes, arte e números próprios, D-013), item 4 "Seletor do sorteio". Depende da fase 1 (Pérolas, Loja, missões; `CONTRATO_progressao_d158_f1.md`) e da fase 2 (cartas de subida de nível; `CONTRATO_progressao_d158_f2.md`). Linguagem visual: D-137/D-145 (`HudTheme`). A fase 3 (itens com raridade) é de outro testador: aqui só fica o **gancho** da categoria `item`.

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/progressao/test_seletor_store_d158.gd` | dados (`seletor.tres`, item na Loja), liberação por 20 missões, compra, estado ligado/desligado no `ProgressStore`, mínimo, saves |
| `tests/ui/test_seletor_d158.gd` | Loja vende o seletor, botão na Montagem, tela (liga/desliga, salva, mínimo, secções), paleta do `HudTheme` |
| `tests/kiting/test_seletor_cartas_d158.gd` | cartas nunca oferecem o desligado, save vale na partida, cura quando falta opção, determinismo |
| `tests/_support/seletor_d158.gd` | apoio (não é teste) |

Rodar: `.\scripts\test.ps1 -Filter seletor` (e, como regressão, `-Filter d158`, `-Filter test_montagem`, `-Filter test_ui_escala`).

## Decisões do testador (refináveis pelo usuário)

- **Nome**: "Seletor" (botão e peça da Loja; nome do item da Loja é livre, próprio e não vazio).
- **Liberação e preço**: liberado com **20 missões concluídas** (como o 2º e o 3º espaço, é por contagem, não por uma missão); **200 Pérolas** (≈ 3,3 partidas médias; entre a primeira peça, 150, e o Canhão da Maré, 300). Os testes travam: faixa 2–14 partidas médias, `≥ preço do Arco Longo` e `≤ preço do Canhão da Maré`.
- **Onde fica a tela**: acessada pela **Montagem** (botão "Seletor"), porque é lá que o jogador prepara a partida; o menu não ganha mais um botão. Sem o seletor comprado o botão aparece **inativo** com dica citando a "Loja" (descoberta).
- **Categorias** (dados): `arma`, `tomo`, `item`. Mínimo de opções ligadas por categoria: `tomo` **3** (assim, com os 3 tomos e as 3 melhorias de arma do kit, sempre há 3 cartas válidas), `arma` 0, `item` 0 (a fase 3 pode subir). Se mesmo assim faltar opção válida (tudo no teto), vale a regra da fase 2: entra a carta de **cura**.
- **O que o seletor controla**: só as cartas `arma` (armas **compradas**, menos o Jato d'Água, que já está no kit) e `tomo` (os 7 da fase 2), e `item` no futuro. **Não** controla `melhoria_arma` (segue a arma do kit) nem `cura`. **Não** controla a queda de armas e melhorias dos monstros (D-127/D-133/D-157): é só o sorteio das cartas ("tirar do sorteio o que não quer").
- **Sem o seletor comprado, tudo ligado**: a lista guardada no save é ignorada (não vale nem na tela nem na partida).
- **Sem migração**: ninguém ganha o seletor de graça; saves antigos com 20+ missões o veem "liberado".

## Dados

### Loja (`res://data/progressao.tres`, `Progression`)

- Nova lista **`extras: Array[ShopItemDef]`**, separada de `shop` (que continua com as 11 peças e a ordem da fase 1, para os testes travados da fase 1 não mudarem). Conteúdo: `[seletor]`.
- `Progression.get_item(id)` procura em `shop` e depois em `extras`.
- `ShopItemDef.KIND_RESOURCE = "recurso"`. O `seletor`: `kind = "recurso"`, `name` próprio, `price = 200`, `missions_required = 20`.
- Atenção do implementador: `ProgressStore._sort_owned` hoje só percorre `shop`; precisa percorrer também `extras` (senão a compra some ao gravar/ler). `weapon_slots()` continua contando só `kind == "slot"`.

### `res://data/seletor.tres` (script `res://src/core/selector_params.gd`, `class_name SelectorParams extends Resource`)

| Campo / método | Contrato |
| --- | --- |
| `categories: Array[Dictionary]` | `{id, name, min_enabled, source}`; `source` ∈ `armas` (compradas da Loja menos o padrão), `tomos` (`LevelingParams.tome_ids()`), `dados` (lista `ids` do próprio registro; vazia para `item` até a fase 3) |
| `category_ids() -> PackedStringArray` | `["arma", "tomo", "item"]` |
| `category_name(cat) -> String` | nome na tela (ex.: ARMAS, TOMOS, ITENS), não vazio |
| `min_enabled(cat) -> int` | `tomo` 3, `arma` 0, `item` ≥ 0 |
| `option_ids(cat, store: ProgressStore) -> PackedStringArray` | ids selecionáveis da categoria (`arma`: comprados fora o Jato; `tomo`: os 7; `item`: vazio hoje) |
| `key(cat, id) -> String` | `"categoria:id"` |
| `card_category(kind) -> String` | `arma`→`arma`, `tomo`→`tomo`, `item`→`item`; `cura`, `melhoria_arma` e desconhecidos → `""` (nunca filtrados) |
| `static get_default()` | carrega `seletor.tres` |

Gancho da fase 3: para itens bastam (a) `ids` na categoria `item` (ou outra `source`) e (b) o sorteio de itens chamar `is_card_allowed` com `kind = "item"`. Nada mais muda.

## ProgressStore

Formato **continua 3**; chave opcional nova `"selector_off"` (lista de chaves `"categoria:id"`).

| Método | Contrato |
| --- | --- |
| `shop_state("seletor")` / `buy("seletor")` | como as outras peças: `travada` até 20 missões concluídas, `liberada`, `comprada`; compra exige saldo, gasta o preço, grava; comprada não compra de novo; migração não entrega |
| `selector_unlocked() -> bool` | `"seletor"` em `owned_items()` |
| `selector_off() -> Array` | chaves desligadas (válidas, sem repetir); `[]` sem o seletor comprado |
| `selector_enabled(cat, id) -> bool` | `true` sem o seletor ou para opção desconhecida; senão não está em `selector_off` |
| `set_selector_enabled(cat, id, on) -> bool` | `false` e nada muda se: seletor não comprado; categoria/opção desconhecida (inclui o Jato d'Água e armas não compradas); desligar deixaria a categoria **abaixo de `min_enabled`**. Senão aplica, grava e devolve `true` (religar sempre pode) |
| leitura | descarta chaves inválidas; se a lista deixar uma categoria abaixo do mínimo, **religa as primeiras opções (na ordem de `option_ids`) até o mínimo**; sem o seletor comprado a lista salva é ignorada |

## Tela do Seletor (`res://src/ui/seletor.tscn`, script `seletor.gd`)

- Navegável como as outras telas (D-047): sinal `scene_requested(next)`, `auto_navigate`; lê o save padrão. Botão **"Voltar"** abre a **Montagem** (`res://src/ui/montagem.tscn`).
- API: `is_unlocked() -> bool`, `category_ids() -> PackedStringArray` (**só as categorias com ao menos uma opção**: hoje só `tomo`; `arma` aparece com arma comprada; `item` quando a fase 3 existir), `option_ids(cat)`, `is_enabled(cat, id)`, `toggle(cat, id) -> bool` (`true` se mudou; mesmas recusas do `set_selector_enabled`), `back()`.
- Uma secção por categoria com opções (título = `category_name`; categoria sem opções não aparece). Uma opção = um `Button` com `toggle_mode = true`, meta **`option_key`** = `"categoria:id"`, texto com o **nome** da opção (arma: nome do arsenal; tomo: `name` do `PickupItem`), `button_pressed` = ligada, e texto/dica com a palavra "desligado" quando desligada. Apertar chama `toggle` e atualiza a tela e o save na hora; recusado (mínimo) o botão continua ligado.
- A tela mostra o **mínimo** da categoria ("mínimo 3", com a palavra "mínimo" e o número) e, no último ligado, o botão fica inativo ou a dica explica o mínimo.
- Sem o seletor comprado: todos os botões `disabled` e ligados, e um aviso na tela com a palavra "Loja".
- Visual (D-137/D-145): pelo menos um `PanelContainer` musgo do `HudTheme` (`painel`, alfa 0,6–0,8); toda cor de fonte de `Label` e `Button` (`font_color`, `font_disabled_color`) a ≤ 0,06 da paleta do `HudTheme` (ou mistura de duas); botão de opção ≥ 36 px de altura. Legível em 1280×720 e 1920×1080.

## Loja e Montagem

- **Loja** (`loja.gd`): mostra os `extras` (secção "RECURSOS" ou equivalente) com os mesmos três estados da fase 1: travado (`disabled`, "20 missões" e a palavra "missões" no texto ou na dica), liberado (preço; ativo só com saldo) e comprado (`disabled`, "Comprada"). A API `item_state`/`buy` aceita `"seletor"`.
- **Montagem** (`montagem.gd`): botão **"Seletor"** (visível sempre); `open_selector()` emite `scene_requested` com `seletor.tscn`, só com o seletor comprado (senão não emite nada); sem compra o botão fica `disabled` com `tooltip_text` contendo "Loja". Os testes travados da montagem seguem valendo com o botão a mais.

## Na partida (`kiting_mode.gd`, `kiting_leveling.gd`)

- `scenario_setup` ganha **`selector_off`** (Array de chaves; só cenários/testes). Sem a chave: o modo lê `ProgressStore.new().selector_off()` (que já é `[]` sem o seletor comprado), no mesmo espírito do `unlocked_weapons` (D-127/D-116). A chave do cenário substitui o save e vale **sem conferir** o mínimo nem a compra (como `unlocked_weapons`).
- `KitingLeveling.get_selector_off() -> Array`; `is_card_allowed(card) -> bool` (`false` só para carta cuja chave `categoria:id` está desligada; `cura` e `melhoria_arma` sempre `true`).
- `is_card_valid(card)` passa a exigir `is_card_allowed`; logo `apply_card` recusa a carta desligada e o sorteio (`_draw_cards`) nunca a oferece. O resto da fase 2 não muda: 3 cartas distintas por nível, pesos, RNG semeado (mesma semente, mesmas escolhas e mesmo seletor = mesmas cartas), e a `cura` completa quando faltam cartas válidas (o painel nunca fica vazio).
- Partida real (`Flow.play_extra`) não passa a chave: vale o save.
- Robôs de balanceamento (`BalanceRunner`) não ligam o seletor (nada desligado): suítes de balanceamento não mudam.

## Testes travados alterados

Nenhum. (`progressao.tres` ganha `extras` sem mexer em `shop`; o formato do save continua 3.)

## Leituras do testador (a confirmar pelo gerente)

1. Seletor liberado por **20 missões** (contagem) e **200 Pérolas**; sem migração gratuita.
2. Acesso pela **Montagem**, não pelo menu; botão inativo com dica da Loja antes da compra.
3. O seletor só mexe nas **cartas** (armas compradas e tomos; itens na fase 3). A queda de itens/armas dos monstros (D-127/D-133/D-157) e as melhorias de arma do kit não são afetadas.
4. Mínimo de **3 tomos** ligados (e 0 armas); faltando opção válida entra a cura (regra da fase 2).
5. Opção desligada some do sorteio mesmo que a arma/tomo já esteja no teto do que o jogador queria; nada é gasto ou devolvido ao ligar/desligar.
6. Estado do seletor é **global** (um só conjunto no save), não por montagem.

## Complemento sugerido para `docs/decisoes.md` (para o gerente juntar à D-158)

> Complemento fase 4 (testador, 2026-12-19): o **Seletor** é um recurso da Loja (liberado com 20 missões concluídas, 200 Pérolas, sem migração gratuita). Tela própria na linguagem da D-137/D-145, aberta pela Montagem, com liga/desliga por categoria (armas compradas, tomos e, na fase 3, itens), salvo no `ProgressStore` (`selector_off`). As cartas de subida de nível (fase 2) nunca oferecem o desligado; mínimo de 3 tomos ligados, faltando opção válida entra a cura; sem o seletor comprado tudo fica ligado. Não afeta as quedas dos monstros. Contrato: `game/tests/CONTRATO_progressao_d158_f4.md`.
