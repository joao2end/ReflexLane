---
name: rl-verify
description: Verificação independente do estado atual do Reflex Lane pelo agente rl-verificador. Use antes de dizer que algo está pronto, antes de commits de fim de marco, ou quando o usuário pedir para conferir.
---

# rl-verify

1. Lance o subagente `rl-verificador` com: o que deve ser verificado (item do backlog ou "estado geral") e as decisões envolvidas. Não passe conclusões suas.
2. Repasse ao usuário o veredito, os números (testes, FPS, p99) e as perguntas. Se reprovado, diga o que falhou e qual agente corrige (testador ou implementador, via `rl-build`).
