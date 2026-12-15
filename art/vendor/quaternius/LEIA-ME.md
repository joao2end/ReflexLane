# Modelos da Quaternius (D-040 a D-043)

Arquivos originais usados pelo pipeline do Blender (`art/blender/assets/`). Não editar à mão.

| Pasta | Pacote | Licença |
| --- | --- | --- |
| `bestiary/` | Bestiary - Dungeon Monsters Kit (Standard, grátis): Imp, Puglin | QAL v1.0: usar no jogo à vontade; **não redistribuir os modelos como pacote**. Manter o repositório privado. |
| `outfits_fantasy/` | Modular Character Outfits - Fantasy (Standard): Female_Ranger | CC0 |
| `base_characters/` | Universal Base Characters (Standard): corpo/cabeça feminina, cabelo, sobrancelha | CC0 |
| `animation_library/` | Universal Animation Library (Standard): UAL1_Standard.glb | CC0 |
| `nature/` | Ultimate Nature (Standard): 150 modelos FBX (árvores, arbustos, pedras, grama, flores...) — D-084 | CC0 |
| `medieval_weapons/` | Medieval Weapons Pack by Quaternius (arcos, lança, escudo redondo) — D-120. Zip sha256 `546d6e168d71cc3ea0c5d388a7834658619ac2ace8be960050e5fb1dbd344a2a` | CC0 |
| `fantasy_props_megakit/` | Fantasy Props MegaKit (Standard, grátis: poções, pergaminho) — D-120. Zip sha256 `8b6f7e806d222e585478f0e1bdc6b271bbc7bc6f84dd6af8ca703a7c64f0cb1e` | CC0 |

D-120: os dois pacotes acima **não vão para o git** (`.gitignore`): o zip fica em `<pasta>/` e é
extraído em `<pasta>/pacote/`. `scripts/itens.ps1` (Blender headless, `art/blender/itens.py`) converte
só os modelos usados para `game/assets/armas/` e `game/assets/itens/` (créditos por arquivo em
`game/assets/CREDITOS.md`). Para regerar, baixe os zips em https://quaternius.com, confira o sha256 e
extraia em `pacote/`.
