# Contrato: bug "escolho o aprimoramento e nada acontece" (Reflexo, D-060)

Escrito pelo testador a partir do relato do usuário: *"Eu seleciono a carta e não acontece o que está sendo descrito na própria carta."* O implementador **não edita os testes**; se achar que um teste contradiz `docs/decisoes.md`, avisa o gerente.

Testes: `tests/bugs/test_bug_aprimoramentos_sem_efeito.gd` (GUT, headless). Contrato anterior, que continua valendo: `tests/CONTRATO_aprimoramentos.md`.

Todos os testes jogam pelo caminho real: menu → Reflexo → Jogar (`Flow.build_menu`, `select_mode`, `start`, `auto_navigate = false`) ou `Flow.build_mode("reflexo", "bronze", {"seed": s})` com a configuração padrão (augments `"auto"`, spawn `"auto"`). A semente só fixa o sorteio, para garantir que a oferta inicial traga o aprimoramento medido. A oferta inicial abre sozinha e a escolha é feita com tecla real (`KEY_1/2/3`) ou com o `Button` da carta. Os efeitos são medidos no `Player` vivo da cena com teclas reais (Q, D, F) e com as habilidades inimigas automáticas.

## O que a investigação mostrou

**Os efeitos são aplicados e funcionam no jogo de verdade.** Nada reconfigura nem troca o jogador: `configure()` roda no `_ready` do modo *antes* de `_setup_augments()`, a oferta usa o mesmo `$Player` da cena e os atributos continuam alterados durante a partida. Medido no fluxo real (Bronze, base → depois da escolha):

| Aprimoramento | Medida real |
| --- | --- |
| Corrente Veloz | 60 frames andando: 5,08 m → 5,49 m (5,0 → 5,4 m/s) |
| Instinto Bioluminescente | 5,08 m → 5,29 m; aviso +0,10 s |
| Sobrecarga de Maré | Q real: recarga 3,0 → 2,1 s; D real: 30 → 21 s |
| Salto Quântico | D real: recarga 30 → 24 s |
| Jato Hidráulico | Q real: 2,50 → 3,25 m |
| Fenda Abissal | D real (mirando longe): 4,0 → 5,0 m |
| Nascente Perene | F real: +100 → +140 hp; recarga 40 → 30 s |
| Maré Revigorante | F real: 6,5 → 7,5 m/s, por 1,5 → 2,0 s |
| Bolha Coralina / Casco Nanocristal | a primeira habilidade inimiga real é bloqueada (blocked 1, hit 0, hp igual) |
| Forma Fluida | círculo real na borda (raio + 0,36 m) erra o corpo comprimido |
| Sonar Preditivo | `warn_s` da próxima habilidade automática = aviso do elo + 0,15 s |

**Causa raiz do relato: o jogador não tem como perceber.** Depois que a carta some, nada na tela diz o que foi escolhido nem o que mudou:
- não existe lista de aprimoramentos ativos durante a partida (só no resultado);
- os slots de habilidade só mostram a recarga *restante* depois de usar; a recarga menor não aparece;
- o escudo não tem ícone nem contador; o corpo menor não muda o modelo; o aviso +0,1/+0,15 s e +4/+8% de velocidade são imperceptíveis a olho;
- curar +40 não aparece com a vida cheia;
- o usuário joga em Desafiante e as partidas acabam em 15–40 s (`max_hits`), então só existe a oferta inicial (a próxima é aos 60 s): no máximo **um** aprimoramento por partida, sempre sutil.

Por isso os testes de efeito ficam verdes (guardas de regressão) e o vermelho é a falta de retorno visual.

## Contrato

### (a) Painel de aprimoramentos ativos
- Um `Control` chamado **`AugmentPanel`** dentro da cena do modo Reflexo (achado com `find_child("AugmentPanel", true, false)`), com `get_entries() -> Array` de `{"id": String, "name": String, "stacks": int}`.
- Ordem da primeira escolha; escolher de novo o mesmo aprimoramento só aumenta `stacks`. `name` é o `Augment.name` dos dados.
- Sem escolha: `get_entries()` vazio. Depois de cada escolha (tecla 1/2/3, clique na carta ou `choose_augment`), atualizado **no mesmo frame** da escolha.
- Com pelo menos uma entrada, o painel está visível e seus Labels mostram o nome de cada aprimoramento; com 2+ acúmulos, mostram `x2`/`x3` (ou `×2`).
- O painel e seus filhos têm `mouse_filter = MOUSE_FILTER_IGNORE`; cabe na tela e não cobre a barra de habilidades (`AbilityHud/Root/Bar`).

### (b) Mudança de atributo visível no HUD
- `AbilitySlot.get_duration_text() -> String`: a recarga **cheia** do slot (`player.cooldown_duration(slot)`), com uma casa decimal abaixo de 10 s (`"2.1"` ou `"2,1"`) e inteiro arredondado a partir de 10 s (`"21"`); sufixo `s` opcional.
- Cada slot tem um `Label` chamado **`Duration`** com esse texto, visível pelo menos enquanto o slot está pronto. Atualiza depois de escolher um aprimoramento de recarga sem precisar usar a habilidade (Q, D e F).
- Um `Control` chamado **`ShieldIndicator`** na cena do modo, com `get_charges() -> int` igual a `player.get_shield_charges()`; visível só com cargas > 0, mostrando o número de cargas num Label; some quando uma habilidade real gasta a última carga. Não pega mouse.

### (c) Aviso de confirmação
- Um `Control` chamado **`AugmentToast`** na cena do modo, com `get_text() -> String`.
- Escondido antes da primeira escolha. Logo depois de uma escolha (tecla ou clique), visível com o nome do aprimoramento escolhido (em `get_text()` e num Label visível).
- Fica visível pelo menos 1 s e some até 4 s de jogo; não pausa a partida (o relógio anda) e não pega mouse.
- Uma nova escolha troca o texto para o novo nome.

### Guardas (já verdes, não podem quebrar)
Os testes `test_guarda_*` medem cada efeito no fluxo real (tabela acima). Sugestões não testadas: mostrar o escudo também no modelo (bolha), escalar o anel do corpo com `body_radius`, número flutuante de cura.
