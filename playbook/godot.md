# Playbook: código Godot

## Estrutura

```
game/
  project.godot        Input Map (D-004), autoloads, warnings como erro
  data/                regras e dados: rules.gd (decisões fixas), palette.gd (gerado), elos.tres...
  src/                 código do jogo
    core/              entidades, combate, movimento (sem UI)
    modes/kiting/      cena + script do modo
    modes/farm/
    ui/
  assets/models/       .glb + .manifest.json gerados pelo Blender (não editar à mão)
  harness/             utilitários de verificação (Log, PerfProbe, cenários, smoke). Não é jogo.
  tests/
    guardrails/        testes que fixam decisões, paleta e assets
    unit/              funções puras
    scenarios/         cenários JSON (ver README)
```

## Regras

1. **Tipagem estática sempre.** `untyped_declaration` é erro no projeto. Funções com tipo de retorno.
2. **Regras decididas vêm de `Rules`** (`game/data/rules.gd`); valores ajustáveis (dano, velocidade por elo) vêm de recursos em `game/data/`. O `lint.ps1` reprova números mágicos conhecidos.
3. **Cores só de `Palette`** (gerada de `art/palette.json` por `scripts/palette.ps1`). `Color(...)` em `game/src` é reprovado.
4. **Input só por ações** do Input Map. Nada de `KEY_*` ou `MOUSE_BUTTON_*` em `game/src`.
5. **Simulação determinística.** Lógica de jogo em `_physics_process` com o delta fixo; aleatoriedade por `RandomNumberGenerator` com seed vinda do modo (o cenário fixa a seed). Nada de `Time.get_ticks_*` em regra de jogo.
6. **Contrato testável.** A raiz de cada modo implementa `scenario_setup(setup: Dictionary)` para montar o estado a partir do cenário. Entidades expõem consultas simples (`get_hits_taken()`, `get_cs()`) usadas pelos cenários.
7. **Log estruturado** em todo evento de jogo relevante: `Log.event("combat", "hit_taken", {...})`. Categorias: `input`, `combat`, `ai`, `wave`, `match`, `score`. Nós com estado interessante entram no grupo `log_state` e implementam `get_log_state() -> Dictionary`.
8. **Latência**: comando do jogador chama `PerfProbe.mark_input(&"acao")` ao chegar e `PerfProbe.mark_response(&"acao")` quando aplicado.
9. **Performance** (ver `docs/performance.md`): cache de nós em `@onready`, pools para projéteis/minions, sem alocação por frame, sinais em vez de polling.
10. Uma cena por entidade; scripts pequenos; nomes em inglês no código, textos de UI em português.

## Comandos úteis

```powershell
.\scripts\run.ps1                              # jogo
.\scripts\run.ps1 -Editor                      # editor
.\scripts\scenario.ps1 -Name kiting/x -Watch   # assistir um cenário
.\scripts\logs.ps1 -Follow -Cat combat         # log ao vivo
```
