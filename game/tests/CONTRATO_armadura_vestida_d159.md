# Contrato: a heroína veste a armadura (D-159)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-159** (armadura vestida), D-116 (arsenal: 4 armaduras, montagem, `set_armor`, `ArmorDetail` na cor da armadura), D-120/D-126/D-130 (arma na mão, `ArmaNaMao`, `Boca`), D-041/D-042 (heroína Quaternius, 65 ossos), D-104/D-143 (contorno do time e flash de dano no `material_overlay`), D-038 + bug 2 de `CONTRATO_bugs_usuario_1.md` (invisibilidade com materiais pré-aquecidos, nunca `GeometryInstance3D.transparency`), D-148 (vinheta, não muda), D-125/D-149–D-154 (estilo A realista, nada brilha), D-002 (orçamento), D-128 (teste visual).

## Testes

| Arquivo | O que prova |
| --- | --- |
| `tests/arte/test_armaduras_assets_d159.gd` | Dados (`armaduras_vestidas.tres`): peças mínimas por armadura e ossos permitidos; cenas em `res://assets/armaduras/`, malhas modeladas, orçamento por roupa; materiais realistas (textura + normal, foscos, sem emissão, sem neon, sem alfa misturado); manifesto, créditos CC0 e script do Blender; cores distintas. |
| `tests/arsenal/test_armadura_vestida_d159.gd` | Na partida: cada armadura veste suas peças nos ossos certos (BoneAttachment3D ou skinned); sem montagem = Traje; troca sem criar nós (pool); peças seguem o osso andando e atacando; perto do osso, tamanho, abaixo da barra de vida, largura vista de cima; não cobrem a mão nem a boca da arma (Jato d'Água e Arco Longo, parada e atacando); silhuetas e cores distintas; anel antigo sai e `ArmorDetail` vira emblema do cinto; contorno do corpo e invisibilidade pré-aquecida nas peças; orçamento da heroína vestida; a montagem veste a heroína do fundo e troca com a armadura. |
| `tests/_support/armadura_vestida_d159.gd` | Apoio (constantes e medidas), não é teste. |

Rodar: `.\scripts\test.ps1 -Filter test_armaduras_assets_d159` e `.\scripts\test.ps1 -Filter test_armadura_vestida_d159`.

Os testes travados da D-116 continuam: `tests/arsenal/test_armadura_*.gd::…detalhe…` (`assert_armor_detail`: um nó `ArmorDetail` descendente da heroína com albedo/emissão a < 0,1 da `ArmorDef.color`), `test_arma_na_mao_d120.gd`, `test_boca_arma_d126.gd`, `test_arma_na_mao_d130.gd`, `tests/bugs/test_bugs_usuario_1.gd` (invisibilidade) e os de impacto/dano.

## Dados: `res://data/armaduras_vestidas.tres`

Script `res://src/core/armor_outfits.gd` (sugestão `class_name ArmorOutfits`, `static get_default()`):

| Campo / método | Regra |
| --- | --- |
| `outfits: Dictionary` | id da armadura (`traje_mare`, `armadura_vento`, `armadura_pedra`, `armadura_relampago`) → `Array` de `ArmorPiece` |
| `pieces_of(armor_id) -> Array` | as peças da roupa daquela armadura (vazio para id desconhecido) |

Peça: `res://src/core/armor_piece.gd` (sugestão `class_name ArmorPiece`, `Resource`):

| Campo | Regra |
| --- | --- |
| `id: String` | único na roupa |
| `slot: String` | uma das peças da tabela abaixo, no máximo uma vez por roupa |
| `bone: String` | um dos ossos permitidos para o `slot` |
| `scene: PackedScene` | em `res://assets/armaduras/` |
| `offset: Vector3`, `rotation_deg: Vector3`, `piece_scale: Vector3` | ajuste fino da peça no osso (escala > 0) |
| `skinned: bool` | `true` = malha skinned no esqueleto da heroína (capa, saia); `false` = rígida num BoneAttachment3D |

| `slot` | Ossos permitidos | O que é |
| --- | --- | --- |
| `cabeca` | `Head`, `neck_01` | capuz ou elmo |
| `ombro_l` / `ombro_r` | `clavicle_*`, `upperarm_*` | ombreira (pode ser de um lado só) |
| `peito` | `spine_02`, `spine_03` | peitoral |
| `braco_l` / `braco_r` | `lowerarm_*` | braçadeira (os dois lados) |
| `coxa_l` / `coxa_r` | `thigh_*` | coxote/faixa (os dois lados) |
| `perna_l` / `perna_r` | `calf_*` | caneleira (os dois lados) |
| `cintura` | `pelvis`, `spine_01` | cinto/saia curta |
| `capa` | `spine_03`, `spine_02`, `neck_01` | capa curta |

Mão, dedos e pés ficam fora (a mão segura a arma). Cada roupa tem **≥ 5 peças**, sempre `peito`, `cintura`, `perna_l`+`perna_r`, braçadeiras ou ao menos uma ombreira, e `cabeca` ou `capa`; pelo menos uma peça vista de cima (`cabeca`, `ombro_*` ou `capa`).

### Temas (proposta da D-159, refinável)

| Armadura | Ideia | Silhueta |
| --- | --- | --- |
| Traje da Maré | couro escamado azul-petróleo, capa curta e capuz | caçadora (capa + capuz) |
| Vento | couro claro e tecido leve, ombreira só de um lado, faixas | esguia e assimétrica |
| Pedra | placas de pedra/couro grosso, ombreiras largas, elmo | a mais larga |
| Relâmpago | placas de metal escuro com acabamento de cobre, ombreiras pontudas, elmo com crista | a mais alta |

## Assets (assets são código)

- Gerados por **`art/blender/armaduras.py`** (Blender headless, como `rochas_realistas.py`/`estruturas.py`), que exporta `game/assets/armaduras/<id>.glb` e `game/assets/armaduras/manifest.json`. O script pode modelar as peças do zero ou montar a partir de pacotes CC0 já baixados em `art/vendor/` (ex.: texturas do Poly Haven). Baixar um pacote CC0 gratuito novo (texturas de couro, metal, tecido) está **pré-aprovado pelo usuário** na D-159; guardar em `art/vendor/<fonte>/<nome>/` e registrar fonte, autor e licença.
- Malhas modeladas (nenhuma `PrimitiveMesh` do Godot nas peças).
- `manifest.json`: `{"script": "art/blender/armaduras.py", "pecas": [{"arquivo": "<nome>.glb", "armadura": id, "peca": slot, "triangulos": n, "origem": "...", "autor": "...", "licenca": "CC0 ...", "url": "..."}]}`; `triangulos` igual ao da cena importada.
- `game/assets/CREDITOS.md` ganha uma seção com "D-159".
- **Orçamento por roupa** (somando as cenas das peças): ≤ **3.000** triângulos, ≤ **9** superfícies, ≤ **3** materiais distintos. Na partida, armadura visível (peças + `ArmorDetail`) ≤ **10** superfícies; heroína vestida (tudo visível sob o `Skeleton3D`: corpo + arma + roupa + emblema) ≤ **20.000** triângulos.
- **Materiais** (todos `StandardMaterial3D`/`ORMMaterial3D`): recebem luz (não `UNSHADED`); sem emissão; transparência só `DISABLED`, `ALPHA_SCISSOR` ou `ALPHA_HASH`; rugosidade ≥ 0,3 ou mapa de rugosidade; cor média (albedo × média da textura, sRGB) com saturação < 0,75 por material; cada roupa tem pelo menos um material com textura de albedo **e** mapa normal ligado.
- **Cores**: cor média da roupa (média das superfícies pesada pelos triângulos, albedo × textura) com saturação < 0,65 e valor < 0,85, e distância RGB > 0,12 entre quaisquer duas roupas.

## Montagem na heroína: `res://src/core/hero_outfit.gd`

Sugestão `class_name HeroOutfit extends RefCounted` (como `HeldWeapon` da D-120):

| Método | Contrato |
| --- | --- |
| `static attach(model: Node3D, armor_id: String) -> HeroOutfit` | acha o `Skeleton3D` do modelo e monta **as 4 roupas uma vez** (pool); mostra só a de `armor_id`; null sem esqueleto |
| `show_armor(id: String)` | mostra as peças de `id` e esconde as outras (só `visible`; nenhum nó criado, apagado ou movido) |
| `get_armor_id() -> String` | a roupa visível |
| `pieces(armor_id) -> Array` | os nós das peças daquela roupa (os mesmos objetos sempre) |
| `visible_pieces() -> Array` | as peças da roupa visível |

Cada nó de peça (`Node3D`, um por `ArmorPiece`) tem as metas `armadura` (id), `peca` (slot) e `osso` (bone) e:
- rígida: fica sob um `BoneAttachment3D` com `bone_name` = `osso`, filho direto do `Skeleton3D` da heroína (pode reaproveitar um BoneAttachment3D por osso);
- skinned (meta `skinned = true`): é um `MeshInstance3D` com `skin` e `skeleton` apontando para o `Skeleton3D` da heroína.

Nenhuma peça fica no encaixe da arma (`MaoDireita`/`ArmaNaMao`).

### Player (`player.gd`)

- `get_outfit() -> HeroOutfit` (montado no `_ready`, junto da arma; antes de `UnitRim.apply` e de `build_ghost_materials`, para o contorno e a invisibilidade cobrirem as peças).
- `set_armor(armor)` chama `show_armor` (sem montagem = `traje_mare`).
- O anel (`TorusMesh`) da cintura sai. Fica **um** nó `ArmorDetail`: o emblema/fivela do cinto, pequeno (maior lado < 0,15 m), visível, a < 0,35 m de `pelvis`/`spine_01`, fosco, na `ArmorDef.color` (regra travada da D-116), repintado na troca.
- Contorno/flash: toda malha das peças (das 4 roupas) tem o mesmo `material_overlay` do corpo (o do `UnitRim`, que carrega o flash da D-143); `transparency` = 0.
- Invisibilidade (Q durante o R do Traje): as peças visíveis trocam para materiais de `get_prewarmed_materials()` (`set_surface_override_material`), como o corpo e a arma.

### Montagem (`montagem.gd`)

- `get_outfit() -> HeroOutfit` da heroína do fundo (a mesma montagem de peças da partida; pode ser null só até o fundo ficar pronto: o teste espera 3 quadros).
- Abre com a armadura salva vestida; `select_armor(id)` (e o botão) troca a roupa na hora. O anel antigo sai também aqui.

## Medidas dos testes

| Medida | Limite |
| --- | --- |
| Seguir o osso (andando 8→17 quadros e atacando 4→11 quadros, cada armadura) | posição da peça no espaço do osso muda < 3 mm e a base < 0,01; os ossos das peças precisam ter mexido ≥ 5 mm (a medida só vale com animação) |
| Peça perto do osso (centro da caixa no mundo ao osso) | ≤ 0,30 m (peito 0,35; capa 0,60) |
| Maior lado da peça | 0,04 m < lado < 0,55 m (peito 0,60; cabeça 0,50; capa 1,20) |
| Topo da roupa acima dos pés | < 2,10 m (barra de vida em 2,15 m) |
| Largura vista de cima (caixa no espaço do esqueleto, x ou z) | < 1,0 m |
| Boca da arma (D-126) | nunca dentro da caixa de uma peça (+3 cm), parada e em 40 quadros de ataque, com o Jato d'Água e o Arco Longo, nas 4 armaduras |
| Silhuetas (caixa da roupa no espaço do esqueleto, parada) | entre quaisquer duas: ≥ 2 peças diferentes **ou** diferença ≥ 0,06 m na largura (x), na profundidade (z) ou no topo (y) |

## Teste visual (D-128, para o implementador)

Depois de verde: `shot.ps1` com a heroína nas 4 armaduras (parada, andando, atacando) na câmera do jogo e na montagem, conferindo que nada atravessa o corpo de forma grosseira, que a arma e a mão continuam legíveis e que as 4 se distinguem de cima, de dia e de noite. Fechar o jogo depois.

## Leituras do testador (a confirmar pelo gerente)

1. O antigo `ArmorDetail` não some (o teste travado da D-116 exige o nó na cor da armadura): vira o emblema/fivela do cinto do conjunto, pequeno e fosco.
2. As 4 roupas ficam montadas desde o `_ready` (pool, escondidas) para a troca não criar nós nem compilar material na hora (D-002, D-129); só a roupa visível é desenhada.
3. Orçamento: 3.000 triângulos e 10 superfícies por armadura visível, heroína vestida ≤ 20.000 triângulos (o modelo base tem 14.259 e a arma ≤ 2.500); o limite de 15.000 da D-042 continua valendo só para `heroina.glb`.
4. Cores e silhuetas medidas pela média de cor e pela caixa da roupa; os temas da tabela são proposta.
5. A capa pode ser rígida (BoneAttachment3D em `spine_03`) ou skinned; o teste de seguir o osso só mede as peças rígidas.
