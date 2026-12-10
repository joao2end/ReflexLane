# Reflex Lane

Treinador de mecânicas de MOBA (kiting e last hit, depois combos e controle de wave) em Godot 4.7, para uso pessoal no Windows. Controles do LoL, arte original de criaturas elementais de gosma, cristal e planta.

Este repositório começa como um **harness**: documentos, testes, guardrails e scripts que permitem ao Claude construir e verificar o jogo de forma confiável ao longo de várias sessões. Comece pelo [`CLAUDE.md`](CLAUDE.md).

## Primeiros passos

```powershell
.\scripts\setup.ps1        # Godot 4.7.2 portátil + GUT (já feito nesta máquina)
.\scripts\assets.ps1       # gera os modelos a partir dos scripts do Blender
.\scripts\check.ps1        # verificação completa
.\scripts\run.ps1 -Editor  # abre o editor
```

## Documentos

- [Decisões (memória compartilhada)](docs/decisoes.md)
- [Design](docs/design.md) · [Backlog](docs/backlog.md) · [Arte](docs/arte.md) · [Performance](docs/performance.md)
- Playbooks: [Godot](playbook/godot.md) · [Blender](playbook/blender.md) · [Qualidade e guardrails](playbook/qa.md)
