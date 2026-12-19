# Contrato: quedas que parecem o que são (D-163)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-163** (pedido do usuário em 2026-12-19: "No jogo os assets de drop não estão refletindo muito bem as armas nem as melhorias"), D-120 (itens com modelos que representam o que são, anel e brilho), D-127 (arma no chão = modelo da mão), D-133/D-157 (quedas dos monstros, pool), D-158 fases 2 e 3 (orbes, tomos, itens passivos, ouro), D-149..D-154 (materiais realistas), D-137 (sem neon), D-013 (arte própria), D-002 (orçamento, nada criado por quadro).

## Arquivos

| Arquivo | O que prova |
| --- | --- |
| `tests/_support/drops_d163.gd` | apoio (não é teste): ids, limites, projeção na câmera, silhuetas (IoU + proporção), materiais, cores |
| `tests/arte/test_drops_dados_d163.gd` | dados e assets: objetos das melhorias, símbolos e cores, tomos-livro, 20 itens com modelo e símbolo, pedestal, materiais realistas, silhuetas das armas e melhorias, orçamento, créditos |
| `tests/kiting/test_drops_visual_d163.gd` | no jogo, pela câmera do Kiting: metas, suporte, símbolo no topo, tamanhos mínimos na tela, silhuetas de cima, anel/brilho, orbe e moeda, cor da raridade, orçamento, sem alocação por quadro |
| `tests/visual/drops_d163.tscn` (+ `.gd`) | **não é GUT**: checagem renderizada de legibilidade (abaixo) |
| `tests/arsenal/test_arma_na_mao_d120.gd` (ajustado) | palavras dos modelos das 3 melhorias (tabela no fim) |

Rodar:
```powershell
.\scripts\test.ps1 -Filter test_drops_dados_d163
.\scripts\test.ps1 -Filter test_drops_visual_d163
.\scripts\test.ps1 -Filter test_arma_na_mao_d120
.\scripts\shot.ps1 -Name d163_drops -Scene res://tests/visual/drops_d163.tscn -Resolution 1920x1080 -Frames 3000
```

## 1. Dados: `res://data/modelos_itens.tres` (`ItemModels`, `src/core/item_models.gd`)

Os campos da D-120 continuam (`hand_bone`, `weapons`, `items`, `get_weapon`, `get_item`). Novos:

| Campo | Regra |
| --- | --- |
| `items[id]` (`velocidade`, `ataque`, `recarga`) | `scene` agora é **o objeto do efeito**, em `res://assets/itens/`; o nome do arquivo contém: velocidade `boot`/`bota`/`feather`/`pena`/`wing`/`asa`; ataque `whetstone`/`amolar`/`blade`/`lamina`/`sword`/`espada`/`dagger`/`adaga`; recarga `hourglass`/`ampulheta`. Nada de `potion`/`pocao` nem livro (`book`/`livro`/`tomo`/`tome`, reservado aos tomos). Ganha **`symbol`** (caminho `res://assets/simbolos/*.png`) e **`color`** (`Color`) |
| `tomes: Dictionary` | os 7 tomos da fase 2 (`velocidade`, `ataque`, `recarga`, `dano`, `vida`, `coleta`, `experiencia`) → `{scene, scale?, color, symbol}`; `scene` é um **livro** em `res://assets/itens/` (nome com `book`/`livro`/`tomo`/`tome`; um modelo de livro pode ser compartilhado, a capa muda pela `color`); `symbol` próprio por tomo; os tomos `velocidade`/`ataque`/`recarga` usam **o mesmo `symbol`** da melhoria |
| `passives: Dictionary` | os 20 itens da fase 3 (ids de `tests/_support/itens_d158.gd`) → `{scene, scale?, symbol}`; `scene` em `res://assets/itens_partida/`, **20 cenas diferentes**; `symbol` próprio (20 diferentes) |
| `pedestal: String` | cena do suporte das quedas em `res://assets/itens/` (nome com `pedestal`/`suporte`/`plinth`/`base`) |

Regras dos dados e assets (`test_drops_dados_d163.gd`):
- **Cores** (`color` das melhorias e dos tomos): sem neon (`is_neon` da D-137), saturação ≤ 0,70, brilho ≥ 0,40; melhorias a ≥ 0,20 de distância RGB entre si; tomos a ≥ 0,15.
- **Símbolos**: PNG legível (≥ 64×64 px, fração opaca 0,12–0,70); entre as 3 melhorias a IoU das máscaras de alfa ≤ 0,6; entre os 20 itens ≤ 0,85.
- **Modelos** (com o `scale` da entrada): sem `PrimitiveMesh`; orçamento — arma e melhoria ≤ 2.500 triângulos e ≤ 4 superfícies, item ≤ 1.500 e ≤ 3, tomo ≤ 1.200 e ≤ 4, pedestal ≤ 600 e ≤ 2; tamanho (maior lado) — item 0,3–1,0 m, tomo 0,25–0,9 m; pedestal com pegada ≤ 1,4 m e altura ≤ 0,6 m.
- **Materiais realistas** (armas, melhorias, tomos, itens, pedestal): pelo menos um material com textura de cor (`albedo_texture`) ou `ShaderMaterial`; nenhum `unshaded`; emissão ≤ 0,3 (energia × canal máximo); cor lisa sem neon.
- **Silhuetas de perto** (maior das 3 projeções por eixo, alinhada pelo eixo principal, maior lado normalizado, 32×32): duas armas (e duas melhorias) são "a mesma forma" quando a IoU passa de **0,75** **e** as proporções (maior/menor lado) diferem menos de **1,5×**; isso não pode acontecer.
- **Créditos**: `res://assets/CREDITOS.md` cita o nome de arquivo de cada modelo novo (melhorias, tomos, itens, pedestal), com origem e licença.

## 2. Visual no jogo (`test_drops_visual_d163.gd`)

Todo visual de queda tem no seu **raiz** os metas **`drop_kind`** (`arma`, `melhoria`, `item`, `xp`, `ouro`) e **`drop_id`** (id da arma, da melhoria ou do item; `"xp"` e `"ouro"` nos orbes e moedas). Raízes:

| Queda | Raiz do visual |
| --- | --- |
| arma, melhoria | `KitingPickups.get_visual(i)` (existente) |
| item da fase 3 | **`KitingLoot.get_item_drop_visual(i: int) -> Node3D`** (novo), `i` na ordem de `get_item_drops()` |
| moeda | **`KitingLoot.get_coin_visual(i: int) -> Node3D`** (novo), `i` na ordem de `get_coins()` |
| orbe | **`KitingLeveling.get_orb_visual(i: int) -> Node3D`** (novo), `i` na ordem de `get_orbs()` |

Dentro do visual (os nós escondidos do pool não contam; só o que `is_visible_in_tree()`):
- **Modelo**: um nó com meta `modelo` (D-120/D-127) — arma: o mesmo da mão; melhoria: `items[id].scene`; item: `passives[id].scene`. Orbe e moeda **não** têm meta `modelo`.
- **`Suporte`** (arma, melhoria, item): nó visível com malha, embaixo do modelo (topo do suporte ≤ base do modelo + 0,15 m; centros a ≤ 0,35 m no chão), sem brilho próprio (emissão ≤ 0,3). Pode ser o `pedestal` dos dados.
- **`Simbolo`** (melhoria e item): nó visível com meta `simbolo` = o `symbol` dos dados e que desenha essa textura (`Sprite3D.texture` ou `albedo_texture` de `MeshInstance3D`); centro acima do topo do modelo (−0,02 m); de frente para a câmera de cima (billboard, ou a face a ≥ 60° de lado: |normal · eixo z da câmera| ≥ 0,5); ≥ **20 px** de lado em 1080p; na cor dos dados (`modulate`/`albedo_color` a ≤ 0,10, ou a cor média da textura × tinta a ≤ 0,15). Armas não precisam de símbolo.
- **Tamanho na tela** (câmera ortográfica do Kiting, px = metros × 1080 / `size`; menor valor do maior lado em 6 amostras ao longo de 48 quadros do giro): arma **≥ 48 px**, melhoria **≥ 36 px**, item **≥ 32 px**; orbe **8–22 px**, moeda **10–24 px**, e os dois ≤ 0,6 × o tamanho de uma melhoria.
- **Silhuetas vistas de cima** (vértices do modelo projetados no plano da câmera): mesma regra do §1 entre as 6 armas que caem e entre as 3 melhorias.
- **Anel e brilho não engolem o modelo** (os nós `Ring` e `Halo` da D-120 continuam): anel (`TorusMesh`) com raio externo × escala ≤ **0,75 m**, no chão (topo ≤ base do modelo + 0,05) e energia de emissão ≤ **1,0**; se o `Halo` passa da base do modelo (+0,05 m), sua força `albedo_color.a × energia` ≤ **0,15** (senão, fica no chão).
- **Itens da fase 3**: algum material do `Suporte` ou do `Ring` tem cor (`albedo_color` ou `emission`) a ≤ 0,10 da `rarity_color` da raridade do item (`data/itens_partida.tres`).
- **Orbe e moeda**: sem `Suporte`, sem `Simbolo`; cor principal (média das cores dos materiais visíveis; emissão quando emissivo; textura multiplicada) na paleta e sem neon; a moeda é dourada (matiz 25–60°); o orbe não é dourado; distância RGB orbe–moeda ≥ 0,30.
- **Orçamento**: visual de arma/melhoria/item ≤ 3.500 triângulos e ≤ 7 superfícies visíveis; orbe e moeda ≤ 400 e ≤ 2; chão cheio de quedas (`max_items`) ≤ 42 superfícies visíveis sob `Pickups`.
- **Sem alocação por quadro**: as funções `_process*`, `_physics_process*`, `tick*`, `update*`, `refresh*` de `kiting_pickups.gd`, `kiting_leveling.gd` e `kiting_loot.gd` não usam a regex de alocação da névoa (`.new(`, `.instantiate(`, `load(`, `.append(`, `= []`, …). Pool como antes (D-133 §8): cair, coletar e expirar não criam nós.

Configuração usada pelos testes (chaves já existentes): `unlocked_weapons` (as 7), `pickup_lifetime_seconds`, `pickup_drop_chance` 0, `leveling`, `loot`, `chest_count` 0, `item_drop_chance`/`elite_chance`/`elite_chest_chance` 0, `unlocked_items` (os 20). Quedas soltas por `drop_item`, `drop_xp`, `drop_gold`, `drop_passive`, a 4–6,5 m da heroína na origem (semente 1001).

## 3. Checagem renderizada (`tests/visual/drops_d163.tscn`)

Partida real do Kiting em 1920×1080 (manhã, semente 1001, heroína invulnerável na origem). Rodadas: as 6 armas (em lotes do tamanho do chão, `get_count()`), depois as 3 melhorias + 4 itens (um por raridade) + 1 moeda + 1 orbe. Com o modo congelado, cada queda é medida por **diferença de capturas**: a cena inteira contra a mesma cena com uma parte escondida (a queda toda, só o modelo, só o `Simbolo`, só `Ring`+`Halo`). Grava `out/d163/legibilidade.json` (`ok`, `failures`, medidas por queda) e `out/d163/d163_rodada<n>.png`; imprime `D163 LEGIBILIDADE OK` ou `D163 LEGIBILIDADE FAIL: ...`. Passa só com `"ok": true`. Limites (px normalizados para 1080 linhas):

| Medida | Limite |
| --- | --- |
| maior lado dos pixels do modelo | arma ≥ 48, melhoria ≥ 36, item ≥ 32 |
| símbolo (melhoria, item) | existe, área ≥ 250 px² e menor lado ≥ 16 px |
| brilho sobre o modelo (fração dos pixels do modelo que mudam > 0,15 sem anel+brilho) | ≤ 25% |
| silhuetas na tela entre armas | não "a mesma forma" (IoU > 0,8 com proporção < 1,5×) |
| melhorias entre si | não (mesma forma IoU > 0,85 **e** cor média a < 0,08) |
| orbe / moeda | lado 6–26 / 8–28 px; área ≤ 0,5 × a menor área de item; cores a ≥ 0,15 |

Depois de verde, abrir as capturas e conferir a olho: cada arma reconhecível de cima, cada melhoria e item com o objeto e o símbolo legíveis, orbe e moeda claramente "coisas pequenas de coletar", nada brilhando por cima do modelo.

## Testes travados alterados (por quê)

| Arquivo / teste | O que mudou | Por quê |
| --- | --- | --- |
| `tests/arsenal/test_arma_na_mao_d120.gd` `HINTS` (usado em `test_mapeamento_dos_3_aprimoramentos_em_dados`) | velocidade `potion` → `boot`/`bota`/`feather`/`pena`/`wing`/`asa`; ataque `potion` → `whetstone`/`amolar`/`blade`/`lamina`/`sword`/`espada`/`dagger`/`adaga`; recarga `hourglass`/`scroll`/`book` → `hourglass`/`ampulheta` | D-163: as melhorias viram o objeto do efeito; livro fica para os tomos |

Os testes da D-120/D-127/D-133 que exigem `Ring` (toro emissivo), `Halo`, giro/flutuar, tamanho da arma no chão 0,3–1,6 m e pool continuam valendo sem mudança.

## Leituras do testador (a confirmar pelo gerente)

1. **Tomos não caem no chão** hoje (são cartas da fase 2); a D-163 exige os livros em dados e assets (`tomes`) para a carta e qualquer queda futura. Mostrar o livro na carta da subida de nível fica a critério do implementador (não testado).
2. **1080p como referência**: a câmera é ortográfica (`size` 24 → 45 px/m); em 1280×720 os tamanhos caem 1/3, por isso os limites são definidos em 1080p.
3. **Silhueta distinta** = não ter ao mesmo tempo IoU alta (forma normalizada) e proporção parecida; um cajado (9:1) e uma lança (18:1) já contam como diferentes. Canhão, disco e orbe hoje viram discos parecidos de cima e falham.
4. **Materiais realistas** = ao menos uma textura de cor por modelo (fotográfica ou assada), sem unshaded nem emissão; os modelos Quaternius lisos atuais falham. A arma da mão usa o mesmo modelo (D-127), então também fica realista.
5. **Fase 3 em paralelo**: os testes de itens e moedas usam a API do `CONTRATO_progressao_d158_f3.md` (`get_loot`, `drop_passive`, `get_item_drops`, `drop_gold`, `get_coins`) e só ficam verdes depois dela; `get_item_drop_visual`/`get_coin_visual` são acréscimos desta decisão.
6. O teste de orçamento do chão cheio (`test_pool_cheio_cabe_no_orcamento_de_draws`) já passa hoje (guarda contra regressão quando o pedestal e o símbolo entrarem).
