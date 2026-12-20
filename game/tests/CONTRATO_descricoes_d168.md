# Contrato D-168: a Loja mostra o que cada peca faz

Testes: `tests/ui/test_descricoes_d168.gd` (apoio `tests/_support/descricoes_d168.gd`, herda de `imagens_d162.gd`).
Checagem renderizada: `tests/visual/descricoes_d168.tscn` (imprime `D168 DESCRICOES OK` / `FAIL`).

## 1. Descricao nos dados (nunca escrita na interface)

- `WeaponDef` (via `PickupItem` ou `WeaponDef`), `ArmorDef` e `ShopItemDef` ganham `@export_multiline var description: String`.
  `PassiveItemDef.description` ja existe. Preenchida em `res://data/arsenal.tres` (7 armas, 4 armaduras) e
  `res://data/progressao.tres` (`slot_2`, `slot_3`, `seletor`); os 20 itens ja tem.
- Para toda peca (7 armas, 4 armaduras, 2 espacos, Seletor, 20 itens): nao vazia, **<= 120 letras**, em **portugues**
  (sem as palavras the/and/of/per/with; ao menos uma palavra ou letra de portugues), sem paragrafos.
- **Numeros**, exigidos para toda peca exceto `jato_agua` (arma base, neutra) e `seletor`:
  - Arma: para cada multiplicador diferente de 1 (`range_mult`, `attack_speed_mult`, `damage_mult`, `projectile_speed_mult`)
    o texto traz `|m-1|*100` (ex.: `range_mult` 1.4 -> "40"; `attack_speed_mult` 0.85 -> "15"); sinal coerente
    (subiu: "+N%", caiu: "-N%"; sem "+N%" para o que caiu nem "-N%" para o que subiu); `aoe_radius` > 0 -> o raio;
    `bounces` > 0 -> a contagem e o dano dos pulos (30 ou 70 para 0.7); `slow_seconds` > 0 -> a lentidao (30 ou 70) e os
    segundos; `pierce` -> "atravess"/"perfur"; `returns` -> "volta"/"retorn". Toda porcentagem do texto vem dos dados da arma.
  - Armadura com `params`: todo numero do texto e um valor de `params` (ou v*100, ou |1-v|*100) e ha ao menos um.
    O Traje (params vazio, kit em `kit_jogavel.tres`): so exige ao menos um numero.
  - Espacos: `slot_2` diz 2, `slot_3` diz 3 (armas ao mesmo tempo).
  - Item com efeito fracionario (< 1): traz numero; toda porcentagem sai dos `effects` (v*100 ou v). Itens de contagem
    (unicos, ex. Lagrima da Lua) nao precisam de numero.

## 2. API da Loja (`src/ui/loja.gd`)

- `get_description(id: String) -> String`: devolve exatamente o `description` dos dados da peca; `""` para id desconhecido.
- Cartoes: nos `Peca_<id>` (armas, armaduras, espacos, Seletor) e `Item_<id>` (itens), como hoje.
- Dica: `tooltip_text` de **todo** cartao **contem** `get_description(id)`, tambem depois de comprar (o `_refresh` nao a apaga).

## 3. Painel fixo "Detalhes"

- Um `Control` de nome `Detalhes`, sempre visivel, com `Label`s de nome `Nome`, `Raridade`, `Efeito`, `Obtencao`.
- Ao abrir ja mostra um padrao sensato (`Nome`, `Efeito` e `Obtencao` nao vazios; ex.: a primeira peca ou uma dica geral).
- Em `mouse_entered` **e** `focus_entered` de um cartao: `Nome` contem o nome da peca (o do cartao), `Efeito` contem
  `get_description(id)`, `Obtencao` diz como conseguir: travada de arma/armadura/item -> o nome da missao; espaco/Seletor
  travado -> o numero de missoes exigidas; liberada -> o preco; comprada/conquistada -> texto nao vazio.
  `Raridade`: para item, contem o nome da raridade (`LootParams.rarity_name`); para as outras pecas pode ficar vazio/oculto.
- Layout em 1280x720 e 1920x1080 (area logica): `Detalhes` inteiro na tela, **sem tocar nenhum cartao**, nem `Voltar`
  nem o chip `Saldo`, antes e depois de passar o mouse pela peca de descricao mais longa; a Loja continua legivel, sem
  sobreposicao e ate 96% da largura (`layout_problems` da D-162, com os rotulos do painel contados).
- Estilo do HUD verde (D-137), texto >= 12 px na tela.

## 4. Cartoes iguais

Cada cartao mantem o tamanho de hoje em 1920x1080 (`CARD_BASELINE` no apoio: larguras 336/298/335, alturas 80/93/120
da grade atual) e passar o mouse nao muda tamanho de nenhum.

## Ambiguidades (leitura do testador)

- Campo `description` nos dados (texto fixo conferido contra os numeros) em vez de funcao geradora; o teste so le o campo.
- Montagem (`montagem.gd`) nao e exigida nesta rodada (a D-168 diz "se houver"); so a Loja.
- Painel em prosa livre: o teste confere nomes de nos e conteudo, nao o texto exato.
