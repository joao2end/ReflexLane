# Contrato: heroína segura a arma equipada e itens com modelos que representam o que são (D-120)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisões: **D-120** (arma na mão, itens do mapa com modelo, CC0 Quaternius + Kenney), D-041/D-042 (heroína Female_Ranger, esqueleto de 65 ossos, osso `hand_r`), D-093/D-116 (armas, `equip_weapon`, `select_weapon`, ids), D-104 (estilo B, brilho e anel dos itens), D-002 (performance), D-013 (nada de imitar LoL; só modelos CC0).

Rodar: `.\scripts\test.ps1 -Filter test_arma_na_mao_d120` e `.\scripts\test.ps1 -Filter test_itens_modelos_d120`.

Os pacotes baixados (`art/vendor/quaternius/medieval_weapons`, `art/vendor/quaternius/fantasy_props_megakit`, `art/vendor/kenney3d/tower-defense-kit/weapon-cannon.glb`) não são lidos pelos testes (os zips não vão para o git). Os testes só olham `game/assets/armas/`, `game/assets/itens/` e os dados.

## Dados: `res://data/modelos_itens.tres`

Recurso com o script `res://src/core/item_models.gd` (sugestão `class_name ItemModels`):

| Campo / método | Regra |
| --- | --- |
| `hand_bone` | `"hand_r"` (osso da mão direita da heroína) |
| `weapons` | `Dictionary` id da arma -> entrada (abaixo). Tem os 7 ids da D-116: `jato_agua`, `arco_longo`, `besta_rapida`, `canhao_mare`, `disco_bumerangue`, `orbe_ricochete`, `lanca_geada`. Se a arma padrão ainda se chamar `padrao` (antes da D-116 entrar), `padrao` também tem entrada (o cajado). |
| `items` | `Dictionary` id do aprimoramento -> entrada, para `velocidade`, `recarga`, `ataque` (Fúria) |
| `get_weapon(id) -> Dictionary` / `get_item(id) -> Dictionary` | a entrada ou `{}` |

Entrada: `{"scene": String, "scale": float, "offset": Vector3, "rotation_deg": Vector3}`. `scene` é o caminho `res://` de um `.glb` já importado; `scale` em `(0, 3]`; `offset` e `rotation_deg` ajustam a pegada na mão (valem `Vector3.ZERO` por omissão).

Modelos (CC0):

| Id | Origem | Pasta e dica de nome (minúsculas, o caminho contém) |
| --- | --- | --- |
| `jato_agua` (e `padrao`) | cajado do MegaKit ou da Quaternius | `res://assets/armas/`, `staff` ou `wand` ou `cajado` |
| `arco_longo` | Quaternius Medieval Weapons: Bow_Wooden | `res://assets/armas/`, `bow_wooden` |
| `besta_rapida` | Bow_Golden (ou arco curto) | `res://assets/armas/`, `bow` |
| `canhao_mare` | Kenney Tower Defense Kit: weapon-cannon (pequeno, `scale` reduzida) | `res://assets/armas/`, `cannon` |
| `disco_bumerangue` | Shield_Round | `res://assets/armas/`, `shield` |
| `orbe_ricochete` | esfera/gema/cristal | `res://assets/armas/`, `orb` ou `gem` ou `crystal` ou `sphere` |
| `lanca_geada` | Spear | `res://assets/armas/`, `spear` |
| `velocidade` | poção azul (Potion_*) | `res://assets/itens/`, `potion` |
| `recarga` | ampulheta, pergaminho ou livro | `res://assets/itens/`, `hourglass` ou `scroll` ou `book` |
| `ataque` (Fúria) | poção vermelha (Potion_* diferente da de velocidade) | `res://assets/itens/`, `potion` |

- Os caminhos das armas são diferentes entre si, exceto `padrao` = `jato_agua`. Os 3 itens têm caminhos diferentes.
- Cada modelo respeita o orçamento: no máximo **2500 triângulos**, **4 superfícies** (draw calls) e **3 materiais** por modelo; formas primitivas do Godot (`PrimitiveMesh`) não valem como modelo.
- Tamanho (AABB do modelo já com `scale`, maior lado): entre 0,15 m e o teto do id: lança e cajado 2,2 m; canhão 0,9 m; disco 0,8 m; orbe 0,5 m; demais armas 1,6 m. Itens do mapa: entre 0,3 m e 1,4 m.

## Arma na mão (`player.gd`)

- Sob o esqueleto da heroína (`Skeleton3D` do modelo `Heroina`) existe um **`BoneAttachment3D`** com `bone_name = hand_bone` (`"hand_r"`), filho direto do `Skeleton3D`.
- Dentro dele fica um nó `Node3D` chamado **`ArmaNaMao`** (um só no jogo todo). Seu meta **`arma`** é o id da arma equipada (`get_weapon_id()`, inclusive a padrão).
- **Pool:** o `ArmaNaMao` já nasce com um filho por modelo de arma do mapeamento (instanciados uma vez, na montagem do jogador, nunca depois). Cada filho tem meta `arma` = seu id. Só o filho do id equipado fica visível; os outros ficam `visible = false`. Dois ids que usam a mesma cena (`padrao` e `jato_agua`) podem compartilhar o filho.
- **Troca:** `equip_weapon(item)` (item `null` = arma padrão) e `select_weapon(slot)` (D-116) atualizam o meta e a visibilidade no mesmo frame. Trocar não cria, apaga nem move de pai nenhum nó; nada de `instantiate`/`load` na troca.
- O modelo na mão: mesmo `scale`/`offset`/`rotation_deg` do mapeamento; sem `PrimitiveMesh` (só malhas importadas dos pacotes CC0).
- Orçamento no jogo: o AABB global do modelo visível cabe numa caixa de 4 m x 2,8 m x 4 m centrada na heroína (x, z em `[-2, 2]`, y em `[-0,1; 2,7]` em relação aos pés), e seu centro fica a no máximo 1,2 m do osso `hand_r`. Só o modelo visível conta para o orçamento de triângulos (os escondidos não são desenhados).

## Itens do mapa (`kiting_pickups.gd`)

- O visual de `velocidade`, `recarga` e `ataque` troca o losango (primitiva brilhante) pelo modelo do mapeamento. Um nó do visual tem meta **`modelo`** = o caminho `res://` da cena (igual a `items[id].scene`); esse nó contém malhas importadas (`ArrayMesh`), nunca `PrimitiveMesh`, e nunca é o `Ring` nem o `Halo`.
- **Mantém** o `Ring` (`TorusMesh` emissivo no chão) e o `Halo` (brilho aditivo). O modelo continua girando e flutuando (a transformação global dele muda em 20 frames quando o item está à vista) e continua só desenhado dentro da visão (D-075/D-078), em pool (nenhum nó novo ao coletar/reaparecer).
- Distintos: os 3 modelos têm caminhos diferentes e malhas diferentes.
- Os testes travados de `test_coletaveis_kiting.gd` continuam valendo sem mudança (o visual segue emissivo por causa do `Ring`/`Halo`, com forma/cor distintas e animado).

## Créditos

- `art/vendor/quaternius/LEIA-ME.md` ganha duas linhas, cada uma com o nome do pacote, **CC0** e o sha256 do zip: **Medieval Weapons Pack by Quaternius** (`546d6e168d71cc3ea0c5d388a7834658619ac2ace8be960050e5fb1dbd344a2a`) e **Fantasy Props MegaKit** (`8b6f7e806d222e585478f0e1bdc6b271bbc7bc6f84dd6af8ca703a7c64f0cb1e`).
- `game/assets/CREDITOS.md` (novo; o `assets/sons/CREDITOS.md` é só de sons) cita **cada** `.glb` de `assets/armas/` e `assets/itens/` com o nome do pacote de origem (`Medieval Weapons`, `Fantasy Props MegaKit` ou `Kenney Tower Defense Kit`) e `CC0`, e os dois sha256 acima.

## Performance (D-002)

Dentro dos orçamentos de `scripts/perf-budget.json` (≤ 600 draw calls, p99 ≤ 10 ms): um modelo por arma reaproveitado (pool), no máximo 1 modelo de arma desenhado por heroína, modelos dos itens com ≤ 2500 triângulos e ≤ 4 superfícies; os testes acima conferem os limites estáticos, o `perf.ps1` confere o resto no gate do gerente.
n## D-133 (gerente, 2026-12-18)

Os testes de `test_itens_modelos_d120.gd` soltam os 3 aprimoramentos com `drop_item` antes de conferir (nada existe no mapa no início, D-133).

## D-163 (quedas que parecem o que são)

As 3 melhorias deixam as poções e o pergaminho e viram o objeto do efeito (bota/pena, lâmina/pedra de amolar, ampulheta), com símbolo no topo; os dados ganham `tomes`, `passives` e `pedestal`. A tabela de modelos acima vale com essa troca; o resto (arma na mão, pool, orçamento) continua. Ver `tests/CONTRATO_visual_drops_d163.md` (inclui o ajuste de `HINTS` em `tests/arsenal/test_arma_na_mao_d120.gd`).
