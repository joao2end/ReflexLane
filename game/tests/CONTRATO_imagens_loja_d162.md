# Contrato: imagens das peças na Loja e na Montagem (D-162)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-162** (imagens das peças), D-158 fases 1, 3 e 4 (Loja, itens passivos, Seletor; contratos `CONTRATO_progressao_d158_f1.md`, `_f3.md`, `_f4.md`), D-116 (Montagem), D-120 (modelo da arma na mão), D-159 (armadura vestida), D-137/D-145 (paleta `HudTheme`, regra dos 45%), D-121 (ícones legíveis em 64 px), D-002 (nada criado por quadro), D-022 (nada de janela visível), D-013 (arte própria).

Pedido do usuário (2026-12-19): "Os itens e armaduras devem ter imagens na loja."

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/arte/test_miniaturas_d162.gd` | classe `Miniaturas`; um PNG quadrado importado por peça; não vazio nem placeholder; imagens diferentes entre peças; fundo transparente ou na paleta; sem neon; manifesto aponta o modelo 3D de cada peça; gerador por script; itens da fase 3 |
| `tests/ui/test_loja_imagens_d162.gd` | Loja: toda peça com imagem dentro do cartão; travada apagada, liberada/comprada viva; compra acende sem criar nós; moldura na paleta; nada por quadro e textura em cache; layout em 1280×720 e 1920×1080; itens da fase 3 |
| `tests/arsenal/test_montagem_imagens_d162.gd` | Montagem: 4 armaduras e 7 armas com imagem (a mesma textura da Loja); travada / liberada-não-comprada apagada, comprada viva; escolher não cria nós; layout nos 45% |
| `tests/_support/imagens_d162.gd` | apoio (não é teste) |

Rodar: `.\scripts\test.ps1 -Filter d162` e, como regressão, `-Filter d158`, `-Filter test_montagem`, `-Filter test_menu`, `-Filter test_ui_escala`, `-Filter seletor`, `-Filter d159`.

## Decisões do testador (refináveis pelo usuário)

1. **Pré-renderizar por script, não renderizar no carregamento.** Os testes rodam headless com o renderizador nulo: um `SubViewport` renderizado ao abrir a tela sairia vazio nos testes e "imagem válida" não teria como ser provada; renderizar 20+ modelos ao abrir a Loja custa quadros e compilação de shader (D-002); um PNG é determinístico, revisável no git e segue "assets são código" (o script é a fonte da verdade, regerado quando o modelo muda). Por isso a tela **não tem `SubViewport`** fora do fundo 3D.
2. **Armadura vestida na heroína** (D-159), do quadril para cima em 3/4 frontal: capuz, elmo, ombreiras e capa são o que separa as 4 armaduras; peças soltas flutuando não leem como "roupa".
3. **Itens da fase 3**: não têm modelo 3D no contrato da fase 3 (só `icon` de texto). Cada item **vendido na Loja** (os 10 que começam travados) ganha um modelo (prop CC0 já baixado em `art/vendor` ou script do Blender, como na D-120) para a miniatura (reaproveitável no HUD depois); os 10 liberados no começo não aparecem na Loja e ficam opcionais. Enquanto a fase 3 não existir no código (`src/core/loot_params.gd` + `data/itens_partida.tres`), os testes dos itens ficam **pending**; quando ela entrar, **quem chegar por último** (fase 3 ou D-162) faz esses testes passarem.
4. **Ícones simples** para `slot_2`, `slot_3` e `seletor`, desenhados pelo mesmo gerador (ex.: 2 e 3 lâminas lado a lado; uma peneira), na rampa verde da D-137, com fundo transparente.
5. **Tamanho**: PNG 256×256 (o teste aceita 128–512, quadrado); na tela, ≥ **64 px lógicos** (≈ 43 px de tela em 1280×720, 64 em 1920×1080), a mesma régua dos ícones da D-121.
6. **Travada apagada**: a `TextureRect` continua visível com a mesma textura e recebe uma tinta escura neutra (ex.: `modulate` ≈ (0,5; 0,5; 0,5; 0,85)); nunca some nem vira cadeado. Na Montagem, "liberada na Loja e não comprada" também fica apagada (não dá para equipar).
7. **Layout**: a **Montagem** fica nos **45%** da D-145 (hoje vai até 896 px de 1920 = 46,7%: precisa estreitar; ex.: margem 64 + coluna 800, ou cartões em 3 colunas com a missão na dica). A **Loja** deixa os 45%: com os 10 itens da fase 3 são 22 peças, todas visíveis ao mesmo tempo (teste travado `test_lista_todas_as_pecas_travadas_no_save_novo`) e com imagem ≥ 64 px; numa coluna de 768 px cabem 3 cartões por linha → ~8 linhas + 5 títulos + cabeçalho ≈ 1.180 px de altura, mais que 1.080. A Loja passa a ocupar até **96%** da largura (ex.: duas colunas de painéis musgo, peças de equipamento à esquerda e itens à direita), tudo dentro da tela, **sem rolagem**.

## Miniaturas (`res://assets/miniaturas/`)

- Um `<id>.png` por peça, com `<id>.png.import` (importado pelo Godot; recomendado `mipmaps/generate=true` para reduzir a 64 px sem serrilhado). Ids: `traje_mare`, `armadura_vento`, `armadura_pedra`, `armadura_relampago`, `jato_agua`, `arco_longo`, `besta_rapida`, `canhao_mare`, `disco_bumerangue`, `orbe_ricochete`, `lanca_geada`, `slot_2`, `slot_3`, `seletor` e, com a fase 3, os 10 itens travados no começo (`escama_reativa` … `concha_dourada`).
- Quadrado, lado 128–512 px. Fundo **transparente** (cantos com alfa ≤ 0,1) ou opaco numa cor da paleta da D-137 (≤ 0,08). A moldura/fundo do cartão vem do `HudTheme`.
- Não vazio nem placeholder: render de modelo com cobertura 8–97% da imagem, desvio de luminância ≥ 0,04 e ≥ 48 tons (sombreado de verdade); ícone com cobertura ≥ 5%, desvio ≥ 0,02 e ≥ 3 tons. Diferente do disco de cor antigo (`HudTheme.disc`) e do ícone do Godot.
- Diferentes entre si: nenhum arquivo igual (md5) e diferença média ≥ 0,04 entre quaisquer duas (reduzidas a 32×32, RGBA premultiplicado).
- Sem neon: ≤ 3% dos pixels opacos com saturação ≥ 0,8 e brilho ≥ 0,9.
- `manifest.json`: `{"gerador": "res://harness/miniaturas/gerar_miniaturas.gd", "pecas": {id: entrada}}`; arma `{"tipo": "arma", "modelo": <a mesma "scene" de modelos_itens.tres>}`; armadura `{"tipo": "armadura", "vestida": true, "modelos": [as cenas das peças de armaduras_vestidas.tres]}`; item `{"tipo": "item", "modelo": <res:// que existe>}`; espaço/Seletor `{"tipo": "icone"}`. Outras chaves (câmera, luz, tamanho) são livres.
- Gerador: `game/harness/miniaturas/gerar_miniaturas.gd` (com a cena que precisar) e `scripts/miniaturas.ps1` (ASCII; roda o Godot **com renderizador** numa área de trabalho invisível como o `shot.ps1`, D-022; grava os PNGs e o manifesto e roda `--import`). Câmera fixa, luz quente da clareira, sem emissão; a mesma câmera para todas as armas e a mesma para todas as armaduras.

## Classe `Miniaturas` (`res://src/ui/miniaturas.gd`)

- `static func path_for(id: String) -> String` = `"res://assets/miniaturas/" + id + ".png"`.
- `static func texture_for(id: String) -> Texture2D`: a textura carregada do PNG (`resource_path == path_for(id)`), a **mesma instância** em chamadas seguidas (cache do `ResourceLoader`); `null` para id sem imagem (sem placeholder).

## Loja (`loja.gd`)

- `get_item_image(id: String) -> TextureRect`: a imagem do cartão da peça (`null` para id desconhecido). Vale para todas as peças de `shop` e `extras` e, com a fase 3, os itens vendidos.
- A `TextureRect` é **descendente do `Button`** da peça (o botão com o nome dela no texto; os testes da fase 1 continuam achando o botão pelo nome), visível, com `texture = Miniaturas.texture_for(id)`, retângulo quadrado (±1,5 px) e ≥ 64 px lógicos.
- Estado: **travada** → tinta efetiva (`self_modulate` × `modulate` dela e dos ancestrais) com canal máximo ≤ 0,7, alfa ≥ 0,35 e saturação ≤ 0,35; **liberada** (com ou sem saldo) e **comprada** → canais ≥ 0,85 e alfa ≥ 0,85. Comprar troca só a tinta: mesmo nó, mesma textura, mesmo número de nós.
- Fundo e moldura atrás da imagem (StyleBoxFlat de `PanelContainer`/`Panel` entre a imagem e o botão, e `normal`/`disabled` do botão) na paleta do `HudTheme` (≤ 0,06; ou mistura de duas cores).
- Nada por quadro: sem `SubViewport` fora do fundo; 30 quadros sem criar nós; mesmo nó e mesma textura; reabrir a Loja dá a mesma textura.
- Layout em 1280×720 e 1920×1080 (modelo de `test_ui_escala`): todo texto, botão e imagem dentro da tela; fonte ≥ 12 px e botão ≥ 36 px na tela; nada sobreposto (fora pai/filho); interface até **96%** da largura.

## Montagem (`montagem.gd`)

- `get_item_image(id) -> TextureRect` para as 4 armaduras e as 7 armas, com as mesmas regras de cartão, tamanho e textura (a **mesma instância** de `Miniaturas.texture_for(id)` que a Loja usa).
- Peça comprada (ou padrão: Traje da Maré, Jato d'Água) → viva; travada **ou liberada na Loja e não comprada** → apagada (mesmas réguas). Escolher armadura/arma não cria nós nem troca textura.
- Layout em 1280×720 e 1920×1080: mesmas regras da Loja e interface até **45%** da largura (D-145; a heroína vestida da D-159 à direita).
- Os testes travados da Montagem (D-116, D-158, D-159) seguem valendo.

## Testes travados alterados

Nenhum.

## Leituras do testador (a confirmar pelo gerente)

1. "Imagens na loja" estende-se à Montagem (as mesmas peças, a mesma miniatura), como pedido pelo gerente.
2. A Loja sai da regra dos 45% (justificativa acima); a Montagem continua nela e precisa ser estreitada (hoje 46,7%; a Loja também está em 46,7% hoje).
3. Itens da fase 3 ganham modelo 3D só para a miniatura (e para o HUD no futuro); testes pending até a fase 3 existir.
4. Liberada sem saldo fica viva na Loja (dá para comprar juntando Pérolas); só travada apaga.
5. Montagem apaga também a peça liberada e não comprada (não pode ser equipada).
