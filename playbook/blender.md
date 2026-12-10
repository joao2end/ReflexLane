# Playbook: assets no Blender

Base: D-013, D-014, D-015 e `docs/arte.md`.

## Pipeline

```
art/palette.json ──► art/blender/lib/rl.py ──► art/blender/assets/<nome>.py
                                                 │  (META + build(rl))
scripts/assets.ps1 ─► blender -b build.py ───────┘
     │                    │ valida: triângulos, ossos, materiais, paleta, escala, animações, evento "hit"
     │                    ├─► game/assets/models/<nome>.glb
     │                    ├─► game/assets/models/<nome>.manifest.json
     │                    └─► out/previews/<nome>.png + <nome>_silhueta.png (-Preview)
     └─► Godot: tests/guardrails/test_assets.gd (carrega e confere de novo) + shot.ps1 -Asset
```

- Blender 5.2 headless com `--factory-startup` (addons do usuário não interferem).
- Escala: 1 unidade = 1 metro; base do modelo em z = 0; frente do modelo para -Y no Blender (vira +Z no Godot).
- Animações: uma faixa NLA por animação (helper `rl.animate`), exportadas com `export_animation_mode="NLA_TRACKS"`; o nome da faixa é o nome da animação no Godot.
- Eventos de animação (`hit` no frame de impacto) vão para o manifesto; o código lê de lá para sincronizar dano.

## Regras

1. **O script é a fonte da verdade.** `.blend` só como saída opcional (`-SaveBlend`) para inspeção.
2. **Só helpers do `rl.py`** para materiais e animações; sem `bpy.data.materials.new` direto (o validador reprova material sem `rl_palette`).
3. **Determinismo**: nada de `random` sem seed; o mesmo script gera o mesmo modelo.
4. **Orçamento no META** não pode passar dos tetos de `docs/arte.md`. Aumentar teto é decisão do usuário.
5. **Silhueta**: confira `_silhueta.png` lado a lado com as outras criaturas; se duas silhuetas se confundem, a forma precisa mudar (cor não resolve).
6. **Blender MCP** (addon no Blender do usuário): bom para iterar e ver (`execute_blender_code`, `look`). Leve o resultado de volta para o script e rode `assets.ps1`.
7. API do Blender muda entre versões (actions com slots desde 4.4, nomes de sockets). Procure nós por `type`, nunca por nome localizado.
