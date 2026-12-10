---
name: rl-asset
description: Cria ou altera um modelo 3D do Reflex Lane (personagem, inimigo, minion, efeito) no Blender via Python, valida orçamento/paleta/escala/animações e verifica dentro do Godot. Use para qualquer trabalho de arte 3D.
---

# rl-asset

Leia `docs/arte.md`, `playbook/blender.md` e as decisões de arte (D-013, D-014, D-015 e posteriores) em `docs/decisoes.md`.

1. **Conceito em texto** (antes de modelar): forma base, material dominante (gosma/cristal/planta), cores da paleta, silhueta em uma frase, animações. Se for personagem novo, mostre ao usuário e registre a aprovação com `rl-decisao`.
2. **Script**: `art/blender/assets/<nome>.py` com `META` (nome, kind, budget, height) e `build(rl)`. Use só os helpers de `art/blender/lib/rl.py` (`mat`, `blob`, `crystal`, `leaf`, `join`, `armature`, `skin_nearest`, `animate`). Cores só da paleta.
   - Iterar ao vivo é permitido com o Blender MCP (`execute_blender_code`, `look`), mas o resultado final tem de estar no script.
3. **Build**: `.\scripts\assets.ps1 -Asset <nome> -Preview`. Falha = orçamento, paleta, escala ou animação faltando: corrija o script, não o validador.
4. **Olhe** `out/previews/<nome>.png` e `<nome>_silhueta.png`. A silhueta precisa ser reconhecível e diferente das outras criaturas (compare lado a lado).
5. **No Godot**: `.\scripts\test.ps1` (guardrails de asset) e `.\scripts\shot.ps1 -Name <nome> -Asset <nome> -Anim attack -Frames 20`. Abra o PNG.
6. Perf se for asset de jogo: `.\scripts\perf.ps1`.
7. Lance o `rl-verificador` para a revisão independente. Golden visual novo só com o ok do usuário (`.\scripts\visual.ps1 -Approve -Case <caso>`).
