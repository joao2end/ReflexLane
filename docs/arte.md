# Direção de arte

> **Atualização (D-040, D-041, D-042):** inimigos, minions e a heroína usam modelos da Quaternius (`art/vendor/quaternius/`), reduzidos e animados por scripts do Blender. A identidade abstrata abaixo vale só para efeitos e elementos futuros.

Base: D-013, D-014, D-015 em [`decisoes.md`](decisoes.md).

## Identidade

- **Criaturas abstratas futuristas** feitas de três materiais: **gosma** (translúcida, brilho interno), **cristal** (facetado, arestas duras, emissivo nas bordas), **planta** (folhas/vinhas estilizadas, formas orgânicas simples).
- **Um personagem por elemento.** Cada elemento tem forma base, paleta e material dominante próprios.
- **Baixo detalhe, silhueta única.** Reconhecível num relance pela silhueta e pela cor, mesmo a 1/4 da tela em câmera isométrica.
- **Não parecer LoL.** Nada de humanoides com armadura, armas medievais ou proporções de campeão. Em caso de dúvida, mais abstrato.

## Hierarquia visual

1. Personagem do jogador (mais saturado, contorno/rim light).
2. Inimigos e minions (cores de time claras; barra de vida sempre legível).
3. Efeitos de ataque e habilidades: **discretos mas legíveis**; nunca cobrem o personagem nem escondem projéteis.
4. Arena: tons neutros e escuros, baixo contraste.

## Paleta inicial por elemento (proposta)

| Elemento | Material dominante | Cor principal | Acento |
| --- | --- | --- | --- |
| Água/ácido | Gosma | Ciano `#2fd6c8` | Branco frio |
| Terra/luz | Cristal | Âmbar `#f2b544` | Violeta |
| Natureza | Planta | Verde `#6bd35a` | Rosa |
| Vazio | Gosma + cristal | Roxo `#7a4cf0` | Magenta |

Proposta até o usuário aprovar; ao aprovar, registre em `decisoes.md`.

## Orçamentos técnicos

| Asset | Triângulos | Ossos | Materiais |
| --- | --- | --- | --- |
| Personagem jogável (heroína Quaternius, D-042) | ≤ 15.000 | rig da Quaternius | ≤ 4 |
| Armadura vestida da heroína (um conjunto, D-159) | ≤ 3.000 (heroína vestida, com arma, ≤ 20.000) | ossos da heroína | ≤ 3 (≤ 10 superfícies) |
| Inimigo (Imp, D-042) | ≤ 8.000 | rig da Quaternius | ≤ 3 |
| Minion (Puglin, D-042) | ≤ 4.000 | rig da Quaternius | ≤ 2 |
| Projétil / efeito em malha | ≤ 300 | 0 | 1 |
| Natureza (Ultimate Nature, D-101): árvore / arbusto / pedra / grama / flor / planta | ≤ 2.000 / 800 / 200 / 300 / 500 / 800 | 0 | ≤ 4 |

O build de assets (`scripts/assets.ps1`) falha se um asset passar do orçamento declarado no seu script.

## Animações mínimas

| Asset | Animações |
| --- | --- |
| Personagem / inimigo | `idle`, `walk`, `attack`, `hit`, `death`, uma por habilidade (`cast_q`...) |
| Minion | `idle`, `walk`, `attack`, `hit`, `death` |

- Nomes exatamente como acima (o código Godot depende deles).
- `attack` marca o frame de impacto com um marcador de timeline `hit` (exportado como metadado no manifesto) para sincronizar o dano.
- Animações curtas e legíveis: wind-up do ataque visível (é o que o jogador lê para kitar).

## Materiais no Godot

- Preferir `StandardMaterial3D` simples ou shaders próprios leves; sem transparência ordenada pesada.
- Gosma: emissão + fresnel em shader leve, não refração real.
- Sem sombras dinâmicas caras em efeitos.

## Armaduras vestidas (D-159)

- Geradas por `art/blender/armaduras.py`: cada peça é modelada sobre o corpo da heroína em pose de descanso (anéis de raios até a superfície mais externa do corpo nos ossos da peça, com folga e espessura reais; concavidades são ligadas, nunca afundam no corpo). Saída: `game/assets/armaduras/<armadura>_<peça>.glb`, `manifest.json`, materiais externos em `armaduras/materiais/` e os dados em `game/data/armaduras_vestidas.tres`.
- Peças rígidas em `BoneAttachment3D` (`HeroOutfit`, pool das 4 roupas); a malha fica no espaço do esqueleto e o jogo desfaz a pose de descanso do osso, então nenhum ajuste fino por peça vive no código.
- Temas: Maré (couro azul-petróleo, capuz e capa de linho), Vento (couro claro, ombreira esquerda, faixas e tiara de linho), Pedra (placas de rocha facetadas, ombreiras largas, elmo, couro marrom), Relâmpago (aço escuro em lâminas, ombreiras com espigão, elmo com crista, cobre). Texturas Poly Haven 1K (CC0), foscas, sem emissão.
- O peitoral cobre do cinto ao peito (não sobe até a clavícula) para não cobrir a boca do arco na pose de tiro (D-126).

## Quedas legíveis (D-163)

- Armas (`art/blender/itens.py`) e melhorias, tomo, pedestal e os 20 itens da fase 3 (`art/blender/drops.py`, `scripts/drops.ps1`) usam fotos CC0 do Poly Haven reduzidas a 256 px e tingidas com a cor do objeto (`art/blender/lib/kit_d163.py`): textura fotográfica, fosca, sem emissão, sem neon.
- Melhorias como o objeto do efeito: bota alada (velocidade), adaga (velocidade de ataque), ampulheta (recarga). Tomos: um livro (`itens/livro_tomo.glb`), a cor da capa e o símbolo vêm dos dados. Canhão da Maré: canhão naval de cano longo sobre carreta, para não virar um disco de cima.
- No chão: pedestal de pedra baixo (`Suporte`), modelo flutuando sobre ele de frente para a câmera do Kiting com um leve balanço (arma 1,25 m, melhoria 0,95 m, item 0,85 m de maior lado: ≥ 48/36/32 px em 1080p), símbolo (`Simbolo`, `assets/simbolos/*.png`, 0,72 m, billboard) por cima na cor dos dados (itens: cor da raridade clareada). Anel com raio ≤ 0,75 m e energia ≤ 1; o brilho (`Halo`) fica achatado no chão.
- Orbe de experiência (verde-mar, `orb_color` em `nivel_partida.tres`) e moeda (ouro dos dados) pequenos, sem pedestal nem símbolo, cada um num nó próprio do pool.
- Símbolos: forma branca com contorno escuro desenhada pelo script (128×128); o jogo tinge com `modulate`.

## Estilo B: Ruínas bioluminescentes (D-104)

Referência: `docs/img/estilo/estilo_B_bioluminescente.png`. Ruínas antigas na floresta à noite; o "futurista" é tecnologia antiga embutida na pedra.

| Papel | Cor |
| --- | --- |
| Chão (laje escura) | `pedra_chao` #1d2a33 |
| Blocos de pedra | `pedra_bloco` #3a4656 |
| Runas e flores emissivas | `agua_base` #2fd6c8 |
| Cristais | `cristal_acento` #9b6cf2 |
| Flores raras | `planta_acento` #f27eb8 |
| Natureza (folhas) | verde original × 0,45–0,7, puxado para azul-petróleo |
| Times / alcance / dano | sem mudança (#4aa8ff, #ff5a4e, #7fe3ff) |

- Muros e obstáculos: blocos de pedra chanfrados com runa/cristal ciano no topo; mesma colisão.
- Obstáculos internos: ilhas de pedra baixas com plantas, flores ciano e 1–2 cristais violeta.
- Chão: laje com placas sutis; sem grade neon.
- Luz: luar frio #a9c2ff fraco com sombras suaves; luz quente #ffd9a0 seguindo a heroína (raio da visão); glow leve; vaga-lumes fora da área de jogo.
- Emissão só em runas, cristais, flores e marcadores.
- Personagens: rim light leve na cor do time.
- ~~Reflexo: estrada como calçada de pedra antiga; trilhos viram faixas de runa ciano; perigos mantêm as cores.~~ (modo removido pela D-114)
