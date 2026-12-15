# Reflex Lane — harness de desenvolvimento

Treinador de mecânicas de MOBA (kiting; desde a D-114 o único modo é o Kiting, com os submodos Misto, Range, Melee e Survivor) em **Godot 4.7.2 + GDScript**, para Windows e uso pessoal. Este repositório é um harness: o Claude constrói e verifica o jogo por meio dos documentos, scripts e skills abaixo, ao longo de várias sessões. Responda ao usuário em **português do Brasil**.

## Antes de qualquer trabalho

1. **Leia `docs/decisoes.md` inteiro.** É a memória de design compartilhada por todos os agentes. Nada no código pode contradizer uma decisão `Aceita`.
2. Leia `docs/backlog.md` para saber o marco atual e o próximo item.
3. Leia o playbook da área que vai tocar (`playbook/godot.md`, `playbook/blender.md`, `playbook/qa.md`).

Subagentes que você criar devem receber a instrução de ler `docs/decisoes.md` primeiro.

## Registrar decisões (obrigatório)

Sempre que o usuário decidir ou aprovar algo de design (mecânica, número, controle, arte, escopo, ferramenta), registre em `docs/decisoes.md` **no mesmo turno**, com a skill `rl-decisao`, e atualize a seção do `docs/design.md`. Propostas suas entram como `Proposta` e só viram `Aceita` com o "sim" do usuário. Nunca apague uma decisão: substitua.

## Testes primeiro, com agentes separados (D-018)

Toda funcionalidade nova ou correção de bug passa pela skill **`rl-build`**: o subagente `rl-testador` escreve e trava os testes (que precisam falhar antes), o `rl-implementador` faz passar sem tocar nos testes, e o `rl-verificador` confere tudo de forma independente. Não escreva código de jogo sem teste vermelho travado. Os guardrails completos (mecânica, estética, performance) estão em `playbook/qa.md`.

## Fluxo multi-agente (D-045)

O Claude da conversa é o **gerente de integração**: mantém a fila no `docs/backlog.md`, registra decisões, distribui tarefas, trava os testes (`tests-lock.ps1`) e junta no `main` uma tarefa por vez, só depois de testes, guard, lint, perf e screenshot passarem. Testadores e implementadores são agentes separados, cada um no seu branch/worktree; eles não fazem commit no `main` nem push. Tarefas que tocam os mesmos arquivos não rodam em paralelo.

**Kanban obrigatório (D-057):** toda tarefa (funcionalidade ou bug) tem um cartão no quadro https://github.com/users/joao2end/projects/2 e o gerente move o cartão em cada etapa, rodando `.\scripts\kanban.ps1 -Title "<tarefa>" -Stage <AFazer|Testes|Implementando|AguardandoDecisao|Feito>` (cria o cartão se não existir). Momentos: tarefa nova → AFazer; testador começou → Testes; testes travados e implementador começou → Implementando; parada esperando o usuário → AguardandoDecisao; junto no `main` e verificado → Feito. Rode a partir do PowerShell (o bash quebra os acentos dos títulos).

## Mapa

| Caminho | O que é |
| --- | --- |
| `docs/decisoes.md` | Memória compartilhada de decisões (fonte da verdade). |
| `docs/design.md` | Design do jogo em forma legível + questões abertas. |
| `docs/backlog.md` | Marcos M0–M6 com critérios de pronto. |
| `docs/arte.md` | Direção de arte, orçamentos de polígonos, nomes de animação. |
| `docs/performance.md` | Metas de FPS, frame time e latência. |
| `playbook/` | Como trabalhar: `godot.md`, `blender.md`, `qa.md`. |
| `.claude/skills/` | `rl-status`, `rl-build`, `rl-verify`, `rl-asset`, `rl-decisao`. |
| `.claude/agents/` | `rl-testador`, `rl-implementador`, `rl-verificador`. |
| `golden/` | Imagens aprovadas para regressão visual. |
| `tests.lock.json` | Trava dos testes (só o `rl-testador` atualiza). |
| `game/` | Projeto Godot (`project.godot`). Código do jogo em `game/src/`, testes em `game/tests/`, utilitários do harness em `game/harness/`. |
| `art/blender/` | Scripts Python que geram os modelos (fonte da verdade dos assets). |
| `scripts/` | PowerShell: setup, testes, execução, screenshot, perf, assets, export. |
| `out/` | Saídas geradas (screenshots, relatórios de perf/teste). Ignorado pelo git. |
| `.tools/` | Godot portátil (ignorado pelo git). |

## Comandos (PowerShell, na raiz do repositório)

```powershell
.\scripts\setup.ps1                     # baixa Godot 4.7.2 + GUT (só com aprovação do usuário)
.\scripts\check.ps1                     # tudo: import, lint, testes, screenshot, perf
.\scripts\test.ps1 [-Filter nome]       # testes GUT headless; relatório em out/tests/
.\scripts\run.ps1 [-Scene res://...]    # abre o jogo em janela
.\scripts\shot.ps1 -Name x [-Scene ...] [-Asset nome] [-Frames 90]   # screenshot via Movie Maker -> out/shots/x.png
.\scripts\perf.ps1 [-Stress 25] [-Seconds 15]   # mede FPS/frame time/latência e compara com scripts/perf-budget.json
.\scripts\assets.ps1 [-Asset nome] [-Preview]   # Blender headless -> game/assets/models/*.glb (+ preview PNG)
.\scripts\check.ps1 -Fast               # guard + lint + testes (sem abrir janela)
.\scripts\scenario.ps1 -Name kiting/x [-Watch]  # roda um cenário (headless ou assistindo)
.\scripts\visual.ps1 [-Approve -Case x] # regressão visual contra golden/ (aprovar só com ok do usuário)
.\scripts\logs.ps1 [-Follow] [-Cat combat]      # log estruturado do jogo
.\scripts\lint.ps1                      # regras estáticas do código
.\scripts\tests-lock.ps1 / tests-guard.ps1      # trava dos testes (lock: só o rl-testador)
.\scripts\palette.ps1                   # gera game/data/palette.gd a partir de art/palette.json
```

Export para Windows ainda não está configurado (exige baixar os templates de export, ~1 GB): item do M6, só com o ok do usuário.

Variáveis de ambiente opcionais: `GODOT_BIN` e `BLENDER_BIN` sobrescrevem os caminhos detectados em `scripts/_env.ps1`.

## Regras do projeto

- **Ver antes de dizer pronto.** Mudança visual só está pronta depois de `shot.ps1` e de você abrir o PNG. Mudança de lógica só está pronta com teste GUT passando. Tudo passa em `check.ps1` antes de marcar o backlog.
- **Performance primeiro (D-002).** Mudança que toca loop de jogo, spawn, render ou assets roda `perf.ps1`. Regressão acima do orçamento bloqueia.
- **Dados, não números soltos.** Parâmetros de elo, dano, alcance e tempo ficam em recursos (`game/data/*.tres`) ou constantes nomeadas, nunca espalhados.
- **Assets são código.** Todo modelo nasce de um script em `art/blender/assets/`. O Blender MCP serve para iterar ao vivo; o resultado final volta para o script e é regerado por `assets.ps1`.
- **Nada de imitar LoL na arte** (D-013): só os controles e as mecânicas são inspirados.
- **Nunca abra janela na tela do usuário (D-022).** Use os scripts: testes rodam headless e screenshot/perf rodam numa área de trabalho invisível. Não chame o Godot direto sem `--headless`; `-Visible` e `run.ps1` só quando o usuário pedir.
- **Não instale nem baixe nada sem o "sim" do usuário.** Isso inclui Godot, templates de export, addons e pacotes Python.
- **Commits pequenos** por item do backlog, mensagem em português no imperativo.

## Ambiente

- Windows 11, PowerShell 5.1. Scripts `.ps1` só com caracteres ASCII (o PowerShell 5.1 lê arquivos sem BOM como ANSI).
- Godot portátil em `.tools/godot/` (versão fixada em `scripts/_env.ps1`).
- Blender 5.2 em `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`. A API do Blender muda entre versões (ex.: actions com slots desde 4.4): na dúvida, consulte a documentação atual em vez da memória.
- Godot e GUT evoluem rápido: confira a documentação da versão instalada antes de usar APIs novas.
