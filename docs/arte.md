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
