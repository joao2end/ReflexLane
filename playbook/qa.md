# Playbook: qualidade, guardrails e monitoramento

## Fluxo obrigatório (D-018)

Toda funcionalidade nova ou correção de bug segue a skill `rl-build`:

1. **rl-testador** escreve cenários/testes a partir das decisões, confirma que falham pelo motivo certo e trava com `tests-lock.ps1`.
2. **rl-implementador** faz passar sem tocar nos testes.
3. **rl-verificador** (contexto novo) roda tudo de novo e dá o veredito.

Agentes diferentes, contextos diferentes: quem escreve o teste não implementa, quem implementa não verifica.

## Guardrails

### Mecânica
| Guardrail | Onde | Pega |
| --- | --- | --- |
| Regras fixadas por decisão | `game/data/rules.gd` + `tests/guardrails/test_decisoes.gd` | Alguém muda 5 min, 5 inimigos, teclas do LoL, vsync |
| Cenários determinísticos | `tests/scenarios/**.json` | Mudança que quebra comportamento do Kiting ou do Reflexo |
| Trava dos testes | `tests.lock.json` + `tests-guard.ps1` | Implementação que "ajusta" o teste para passar |
| Lint | `scripts/lint.ps1` | Números mágicos, teclas cruas, cores soltas, lookup por frame, script que não compila |
| Log estruturado | `Log` + `expect_log` nos cenários | Evento de jogo que deixou de acontecer |

### Estética
| Guardrail | Onde | Pega |
| --- | --- | --- |
| Paleta única | `art/palette.json` → Blender (`rl.mat`) e Godot (`Palette`) | Cor fora da identidade |
| Coerência da paleta | `tests/guardrails/test_palette.gd` | Cores quase iguais, times confusos, personagem sem contraste com o chão |
| Orçamento, escala, animações | `art/blender/build.py` + `tests/guardrails/test_assets.gd` | Modelo pesado, fora de escala, sem animação obrigatória, ataque sem frame de impacto |
| Silhueta | `out/previews/*_silhueta.png` (revisão visual) | Criaturas que se confundem |
| Regressão visual | `scripts/visual.ps1` + `golden/*.png` | Mudança visual não aprovada (luz, câmera, materiais) |

### Performance
| Guardrail | Onde | Pega |
| --- | --- | --- |
| Orçamento | `scripts/perf.ps1` + `scripts/perf-budget.json` | Queda de FPS, picos de frame, draw calls, latência de input |

**Golden visual e orçamentos só mudam com o ok do usuário.** O agente gera a imagem nova, mostra, e só então roda `visual.ps1 -Approve -Case x`.

## Monitoramento do jogo

- **Log estruturado (principal)**: JSONL em `%APPDATA%\Godot\app_userdata\Reflex Lane\logs\latest.jsonl` (ou `--log-out=`). Captura eventos do jogo, snapshots de estado (`--log-state-hz=10`) e erros/avisos do motor (Logger do Godot 4.5+). Ler com `.\scripts\logs.ps1` (`-Follow` para ao vivo, filtros `-Cat`, `-Ev`, `-Level`).
- **Cenários com `-Watch`** para assistir uma situação e salvar screenshots em pontos do roteiro.
- **PerfProbe** para números de FPS/latência.
- **MCP do Godot (opcional, não instalado)**: ver tabela em `docs/decisoes.md` D-021. Só instalar com o "sim" do usuário.

## Definição de pronto

- `.\scripts\check.ps1` verde (guard, lint, testes, visual, perf).
- Screenshot visto quando há mudança visual.
- Veredito APROVADO do `rl-verificador`.
- Item marcado no backlog e decisões novas registradas.
