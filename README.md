<div align="center">

# ⚡ REFLEX LANE

**Treine as mãos que ganham a lane.**

Um treinador de mecânicas de MOBA com controles idênticos aos que você já usa, partidas de até 5 minutos e um resultado medido de Ferro a Desafiante.

[![Baixar para Windows](https://img.shields.io/badge/BAIXAR-Windows%20.exe-2fd4c4?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/joao2end/ReflexLane/releases/latest/download/ReflexLane.exe)
[![Última versão](https://img.shields.io/github/v/release/joao2end/ReflexLane?style=for-the-badge&color=f2b33d&label=vers%C3%A3o)](https://github.com/joao2end/ReflexLane/releases/latest)
![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478cbf?style=for-the-badge&logo=godotengine&logoColor=white)

<img src="docs/img/menu.png" alt="Menu do Reflex Lane com o modo Kiting e os dez elos" width="820">

</div>

---

## O que é

Reflex Lane isola a habilidade que mais decide uma lane, **kitar**, e a transforma num treino curto, honesto e repetível. Sem farm de conta, sem fila, sem partida de 40 minutos: você abre, escolhe o elo e treina memória muscular em sessões de no máximo 5 minutos.

- 🎮 **Controles de MOBA de verdade.** Clique direito para mover, attack-move, QWER, Flash e Curar. O que você treina aqui vai direto para o jogo.
- 🏆 **Dez elos de dificuldade.** De Ferro a Desafiante: inimigos mais rápidos e agressivos, heroína mais frágil e, no topo, sem marcadores de alcance.
- 📊 **Resultado mensurável.** Cada partida mede fases vencidas, reinícios e tempo, e o histórico guarda sua evolução.
- 🌌 **Visual futurista.** Arena em grade neon, criaturas elementais de gosma, cristal e planta modeladas do zero, com silhuetas legíveis num relance.
- 🎧 **Trilha eletrônica ao vivo.** A música é gerada em tempo real e os inimigos atacam no tempo da batida. Ouvir o ritmo é parte do treino.
- ⚡ **Leve e rápido.** Input sem atraso e FPS estável vêm antes de qualquer efeito.

## O modo: Kiting

<img src="docs/img/kiting.png" alt="Modo Kiting: a heroína dentro do seu alcance de ataque, com um inimigo se aproximando" width="820">

Ataque e se mova sem tomar **nenhum** acerto. São 5 fases: a fase 1 tem um inimigo, a fase 5 tem cinco. Tomou um golpe, a fase recomeça do zero. É o treino clássico de *stutter-step* e *orb-walk*, com atiradores que punem quem para no lugar.

Quatro submodos: **Misto** (inimigos corpo a corpo e à distância), **Range** (só atiradores), **Melee** (só corpo a corpo) e **Survivor** (ondas sem fim: quanto tempo você aguenta).

## Controles

| Tecla | Ação |
| --- | --- |
| **Clique direito** | Mover / atacar o alvo |
| **A + clique** | Attack-move (ataca o inimigo mais próximo do cursor) |
| **Q** | Deslize: rolamento com ataque fortalecido |
| **W** | Correnteza: +40% de velocidade por 2 s |
| **E** | Lança da Maré: empurrão que atordoa na parede |
| **R** | Hora da Cheia: bônus de dano e invisibilidade no Q |
| **D / F** | Flash / Curar |
| **S** | Parar |
| **Espaço (segurar)** | Centraliza a câmera na heroína |
| **Y** | Trava ou solta a câmera (câmera livre: mouse na borda da tela) |
| **Esc** | Volta ao menu |

Todas as teclas podem ser trocadas em **Controles**, no menu.

## Baixar e jogar

1. Baixe o **[ReflexLane.exe](https://github.com/joao2end/ReflexLane/releases/latest/download/ReflexLane.exe)** (cerca de 116 MB) na [página de versões](https://github.com/joao2end/ReflexLane/releases/latest).
2. Dê dois cliques no arquivo. Não precisa instalar nada: o jogo inteiro está dentro do `.exe`.
3. Se o Windows mostrar **"O Windows protegeu o computador"**, clique em **Mais informações → Executar assim mesmo**. O aviso aparece porque o executável ainda não tem assinatura digital.

### Requisitos

| | Mínimo |
| --- | --- |
| Sistema | Windows 10 ou 11, 64 bits |
| Vídeo | Placa com suporte a Vulkan (qualquer GPU dedicada ou integrada dos últimos anos) |
| Memória | 4 GB de RAM |
| Espaço | 150 MB |
| Entrada | Mouse e teclado |

## Créditos

Feito em [Godot Engine](https://godotengine.org). Personagens e arena modelados por script no Blender. Elementos de natureza do pacote *Ultimate Nature* da [Quaternius](https://quaternius.com) e sons a partir dos pacotes da [Kenney](https://kenney.nl), ambos CC0.

### Música

Playlist de faixas do [OpenGameArt.org](https://opengameart.org) (lista completa em [`game/assets/musica/CREDITOS.md`](game/assets/musica/CREDITOS.md)). Faixas com licença CC-BY:

- "Epic Journey", de tcarisland — https://opengameart.org/content/epic-journey — licença CC-BY 4.0
- "Classic Modern", de Snabisch — https://opengameart.org/content/classic-modern — licença CC-BY 3.0
- "Menu Theme 2", de Type 42 — https://opengameart.org/content/menu-themes-orchestralelectronic-mix — licença CC-BY 4.0

Faixas CC0 (crédito não exigido): "Cyberpunk Moonlight Sonata" (Joth), "Subspace", "Inevitable" e "The Final Frontier" (Vitalezzz) e "Cruise" (SpringySpringo).

Reflex Lane é um projeto independente. Os controles são inspirados nos MOBAs, mas personagens, arte e sons são originais.

---

<details>
<summary><b>Para desenvolvedores</b></summary>

Este repositório também é um **harness**: documentos, testes, guardrails e scripts que permitem ao Claude construir e verificar o jogo de forma confiável ao longo de várias sessões. Comece pelo [`CLAUDE.md`](CLAUDE.md).

```powershell
.\scripts\setup.ps1        # Godot 4.7.2 portátil + GUT
.\scripts\assets.ps1       # gera os modelos a partir dos scripts do Blender
.\scripts\check.ps1        # verificação completa
.\scripts\export.ps1       # gera out/export/ReflexLane.exe
.\scripts\run.ps1 -Editor  # abre o editor
```

- [Decisões (memória compartilhada)](docs/decisoes.md)
- [Design](docs/design.md) · [Backlog](docs/backlog.md) · [Arte](docs/arte.md) · [Performance](docs/performance.md)
- Playbooks: [Godot](playbook/godot.md) · [Blender](playbook/blender.md) · [Qualidade e guardrails](playbook/qa.md)

</details>
