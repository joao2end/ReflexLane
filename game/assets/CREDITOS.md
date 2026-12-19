# Créditos dos modelos de armas e itens (D-120)

Todos CC0 (domínio público). Convertidos por `art/blender/itens.py` (`scripts/itens.ps1`): malhas
juntas, materiais reduzidos a cores lisas (sem textura, exceto o colormap do canhão Kenney), cores
originais dos pacotes (foscas, metálico 0), tamanho e eixo normalizados. Os sons têm créditos à parte
em `assets/sons/CREDITOS.md`.

Pacotes de origem:

- **Medieval Weapons** — "Medieval Weapons Pack by Quaternius", CC0, https://quaternius.com — zip sha256 `546d6e168d71cc3ea0c5d388a7834658619ac2ace8be960050e5fb1dbd344a2a`
- **Fantasy Props MegaKit** — "Fantasy Props MegaKit (Standard)" by Quaternius, CC0, https://quaternius.com — zip sha256 `8b6f7e806d222e585478f0e1bdc6b271bbc7bc6f84dd6af8ca703a7c64f0cb1e`
- **Kenney Tower Defense Kit** — Kenney (https://kenney.nl), CC0, já em `art/vendor/kenney3d/tower-defense-kit/`

| Arquivo | Uso | Origem | Licença |
| --- | --- | --- | --- |
| `armas/cajado_mare.glb` | Jato d'Água (e arma padrão): cajado | Medieval Weapons (cabo do Spear) + Kenney Tower Defense Kit (detail-crystal no topo) | CC0 |
| `armas/bow_wooden.glb` | Arco Longo | Medieval Weapons (Bow_Wooden) | CC0 |
| `armas/bow_golden.glb` | Besta Rápida | Medieval Weapons (Bow_Golden) | CC0 |
| `armas/cannon.glb` | Canhão da Maré | Kenney Tower Defense Kit (weapon-cannon; textura `armas/cannon_colormap.png` extraída pelo Godot) | CC0 |
| `armas/shield_round.glb` | Disco Bumerangue | Medieval Weapons (Shield_Round) | CC0 |
| `armas/orb_crystal.glb` | Orbe Ricochete | Kenney Tower Defense Kit (detail-crystal, cor violeta) | CC0 |
| `armas/spear_frost.glb` | Lança de Geada | Medieval Weapons (Spear, ponta azul-gelo) | CC0 |
| `itens/potion_velocidade.glb` | Velocidade (poção azul) | Fantasy Props MegaKit (Potion_1, líquido azul) | CC0 |
| `itens/potion_furia.glb` | Fúria (poção vermelha) | Fantasy Props MegaKit (Potion_2) | CC0 |
| `itens/scroll_recarga.glb` | Recarga (pergaminho) | Fantasy Props MegaKit (Scroll_1, fita violeta) | CC0 |
| `itens/bau.glb` | Baú da partida (D-158 fase 3; base e tampa separadas, texturas PBR em 512 px) | Fantasy Props MegaKit (Chest_Wood), `art/blender/loot.py` | CC0 |
| `itens/moeda.glb` | Moeda de ouro da partida (D-158 fase 3) | Fantasy Props MegaKit (Coin), `art/blender/loot.py` | CC0 |
| `itens/bolsa.glb` | Item passivo no chão (D-158 fase 3) | Fantasy Props MegaKit (Bag), `art/blender/loot.py` | CC0 |

## Textura do chão (D-149)

- **Coast Sand Rocks 02** — Rob Tuytel, Poly Haven (https://polyhaven.com), CC0. Chão do mundo aberto; detalhes em `texturas/chao/CREDITOS.md`.

## Tipos de terreno e rochas (D-151)

Todas do Poly Haven (https://polyhaven.com), CC0; detalhes em `texturas/chao/CREDITOS.md` e `texturas/rochas/CREDITOS.md`.

- **Brown Mud 03** — Rob Tuytel. Lama nas partes baixas, margens e vaus.
- **Forest Leaves 02** — Rob Tuytel. Folhas caídas perto dos bosques.
- **Rocky Terrain 02** — Amal Kumar. Trilhas e chão gasto.
- **Rocky Terrain 03** — Amal Kumar. Pedregulho perto dos afloramentos e penhascos.
- **Burned Ground 01** — Rob Tuytel. Manchas raras de chão queimado perto das ruínas.
- **Rock Wall 17** — Dimitrios Savva. Laterais das pedras e dos penhascos.
- **Marble Rock 02** — Amal Kumar. Laterais das pedras (variação mais clara).
- **Aerial Rocks 01** — Rob Tuytel. Topos das pedras e penhascos.
- **Aerial Rocks 02** — Rob Tuytel. Topos das pedras e penhascos.
- **Defense Wall 02** — Rob Tuytel. Pedra lavrada das ruínas e estátuas.

## Pontes, vaus e ruínas (D-153)

Todas do Poly Haven (https://polyhaven.com), CC0; detalhes em `texturas/estruturas/CREDITOS.md`. Modelos gerados por `art/blender/estruturas.py` em `estruturas/`.

- **Old Planks 02** — Rob Tuytel. Tábuas, vigas e guarda-corpo das pontes de madeira.
- **Brown Planks 05** — Rob Tuytel. Segunda família de pontes de tábuas.
- **Mossy Stone Wall** — Amal Kumar. Tabuleiro e mureta das pontes de pedra.
- **Stone 01** — Dario Barresi. Pedra escaneada dos vaus.
- **Namaqualand Stones 01** — Greg Zaal. Pedras escaneadas dos vaus.
- **Rock 07** — Jenelle van Heerden. Pedra escaneada dos vaus.
- **Rock 09** — Jenelle van Heerden. Pedra escaneada dos vaus.
- Ruínas lavradas (coluna, coluna quebrada, obelisco, muro e bloco): **Defense Wall 02** pelo shader das rochas (D-151).

## Vegetação realista (D-152)

Modelos e texturas do Poly Haven (https://polyhaven.com), CC0, já baixados em `art/vendor/polyhaven/`; os modelos do jogo em `vegetacao_realista/` (cartas assadas, troncos com casca fotográfica e tocos reduzidos com a normal assada) são gerados por `art/blender/vegetacao_realista.py`. Detalhes, autores e links em `vegetacao_realista/CREDITOS.md`.

- **Pine Sapling Small** e **Fir Sapling** — Rob Tuytel, Rico Cilliers. Copas dos pinheiros e abetos.
- **Bark Brown 02** — Rob Tuytel; **Knotted Pine Bark** — Dimitrios Savva. Cascas dos troncos.
- **Shrub 03** e **Shrub 04** — Rico Cilliers. Arbustos dos bosques, bordas e canteiros.
- **Grass Medium 02** — Rico Cilliers. Tufos de grama e juncos.
- **Fern 02**, **Nettle Plant** e **Weed Plant 02** — Rob Tuytel, Rico Cilliers; **Shrub Sorrel 01** — Rico Cilliers. Samambaias, urtigas e ervas de clareira.
- **Tree Stump 01** e **Tree Stump 02** — Rob Tuytel; **Dead Tree Trunk 02** — Jenelle van Heerden, Rico Cilliers. Tocos e tronco caído.
- Folhas do **ambientCG** (https://ambientcg.com), CC0 1.0, em `art/vendor/ambientcg/`: **LeafSet019** (agulhas de pinheiro, copas), **LeafSet024** e **LeafSet005** (folhas largas e galhos, arbusto), **LeafSet016** (carvalho, arbusto baixo), **LeafSet020** (dente-de-leão, ervas) e **LeafSet026** (folhagem, azedinha). Folhas fotografadas agrupadas em volta dos modelos do Poly Haven antes de assar as cartas.

## Rochas e penhascos escaneados (D-154)

Modelos escaneados do Poly Haven (https://polyhaven.com), CC0, reduzidos e com o normal assado por `art/blender/rochas_realistas.py`; detalhes em `rochas_realistas/CREDITOS.md`.

- **rock_face_01** — Dario Barresi. Penhascos da borda.
- **rock_face_02** — Dario Barresi, Rico Cilliers. Penhascos da borda.
- **boulder_01** — Rico Cilliers. Pedregulho dos afloramentos e penhasco.
- **namaqualand_boulders_01** — Greg Zaal, Jenelle van Heerden. Pedregulhos dos afloramentos.
- **namaqualand_rocks_01** — Greg Zaal, Jenelle van Heerden. Pedras das margens e canteiros.
- **namaqualand_stones_01** — Greg Zaal, Jenelle van Heerden. Pedrinhas das margens e da laje.
- **rock_07** — Jenelle van Heerden. Pedras das beiradas dos afloramentos.
- **rock_09** — Jenelle van Heerden. Lajes das beiradas dos afloramentos.
- **stone_01** — Dario Barresi, Rico Cilliers. Pedras da laje.
- **rock_moss_set_01** — Kless Gyzen. Rochas com musgo.
- **rock_moss_set_02** — Kless Gyzen. Rochas com musgo.

## Armaduras vestidas (D-159)

Peças das 4 armaduras (Traje da Maré, Vento, Pedra, Relâmpago) modeladas sobre o corpo da heroína por `art/blender/armaduras.py`, com texturas fotográficas do Poly Haven (https://polyhaven.com), CC0, 1K, baixadas em `art/vendor/polyhaven/` (download de pacote CC0 pré-aprovado na D-159); detalhes em `armaduras/texturas/CREDITOS.md` e por peça em `armaduras/manifest.json`.

- **Leather White** — Rob Tuytel. Couro do Traje da Maré (tingido azul-petróleo) e do Vento (claro).
- **Brown Leather** — Rob Tuytel. Cintos e braçadeiras de couro grosso.
- **Rough Linen** — colormass, Rico Cilliers. Capa e capuz da Maré, faixas e tiara do Vento.
- **Rock Boulder Dry** — Dimitrios Savva, Rico Cilliers. Placas de pedra da Armadura de Pedra.
- **Metal Plate 02** — Rob Tuytel. Placas de metal escuro do Relâmpago.
- **Rusty Metal 05** — Amal Kumar. Acabamento de cobre do Relâmpago.

## Eventos da partida (D-161)

Os 7 eventos de mapa (`assets/eventos/*.tscn`) são montados por `art/blender/eventos.py` só com o que já estava no projeto: as ruínas lavradas e as pedras de vau escaneadas de `assets/estruturas/` (D-153), a moeda e a bolsa de `assets/itens/` (D-120) e as texturas Poly Haven (CC0) já importadas — **Defense Wall 02** (pedra lavrada, `eventos/pedra_lavrada.tres`), **Mossy Stone Wall** (mureta do poço), **Old Planks 02** e **Brown Planks 05** (madeira do poço, do estandarte e da carroça do mercador). Nada novo foi baixado.
