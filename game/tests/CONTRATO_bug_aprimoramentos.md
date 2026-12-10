# Contrato: bug "escolho o aprimoramento e nada acontece" (Reflexo, D-060 → D-067/D-068)

Escrito pelo testador a partir do relato do usuário: *"Eu seleciono a carta e não acontece o que está sendo descrito na própria carta."* Depois, D-067: *"as melhorias precisam ser mais claras: velocidade de movimento, tempo de recarga e vida"*. O implementador **não edita os testes**; se achar que um teste contradiz `docs/decisoes.md`, avisa o gerente.

Testes: `tests/bugs/test_bug_aprimoramentos_sem_efeito.gd` (GUT, headless). Contrato geral, que continua valendo: `tests/CONTRATO_aprimoramentos.md` (dados, categorias, turnos, `get_max_hits`).

Os testes jogam pelo caminho real: menu → Reflexo → Jogar (`Flow.build_menu`, `select_mode`, `start`) ou `Flow.build_mode("reflexo", "bronze", {"seed": s})` com a configuração padrão (augments `"auto"`, spawn `"auto"`, turnos dos dados). Para não esperar 60 s reais, o teste adianta o relógio da partida (`get_clock().tick(...)`) até perto do fim do 2º turno e espera a oferta abrir sozinha. A escolha é feita com tecla real (`KEY_1/2/3`) ou com o `Button` da carta; os efeitos são medidos no `Player` vivo com teclas reais (Q, R, D, F) e com habilidades inimigas de verdade.

## Contrato

### (a) Painel de aprimoramentos (`AugmentPanel`)
- Um `Control` chamado **`AugmentPanel`** na cena do modo, com:
  - `get_entries() -> Array` de `{"id", "name", "stacks"}` na ordem da primeira escolha (como antes);
  - **novo (D-067)** `get_totals() -> Dictionary`: uma chave por categoria já escolhida (`"velocidade"`, `"recarga"`, `"vida"`), valor = texto do total acumulado da categoria:
    - velocidade: `"Velocidade +P%"`, `P = roundi((produto dos mul de move_speed − 1) · 100)` (ex.: 1,25 · 1,25 → `Velocidade +56%`);
    - recarga: `"Recarga −P%"`, `P = roundi((1 − cooldown_mult) · 100)` (ex.: 0,7 · 0,7 → `Recarga −51%`; o sinal pode ser `−` ou `-`);
    - vida: `"Vida +B"`, `B = max_hits_bonus` (ex.: 1 + 2 → `Vida +3`).
- Atualizado no mesmo frame da escolha. Sem escolha: vazio e escondido. Com escolha: visível, e os Labels visíveis do painel mostram o texto de cada total.
- Painel e filhos com `MOUSE_FILTER_IGNORE`; ancorado em cima, sem cobrir a barra de habilidades.

### (b) Recarga visível no HUD
- `AbilitySlot.get_duration_text()` e o `Label` **`Duration`** de cada slot mostram a recarga cheia (`player.cooldown_duration(slot)`): uma casa decimal abaixo de 10 s, inteiro a partir de 10 s. Vale para **Q, E, R, D e F** e atualiza logo depois de escolher uma carta de recarga, sem usar a habilidade.
- O `ShieldIndicator` pode continuar existindo; não é mais testado (escudo saiu do sorteio).

### (c) Aviso de confirmação com antes → depois (D-067)
- Um `Control` **`AugmentToast`** na cena do modo, com `get_text() -> String`; escondido antes da primeira escolha; visível logo depois de cada escolha, por pelo menos 1 s e some até 4 s de jogo; não pausa e não pega mouse.
- O texto (em `get_text()` e num Label visível) contém o valor **antes → depois** do atributo da categoria escolhida:
  - velocidade: `Velocidade A → B m/s`, com `A`/`B` = `player.get_stat("move_speed")` antes/depois;
  - recarga: `Recarga do Q A → B s`, com `A`/`B` = `player.cooldown_duration("q")` antes/depois;
  - vida: `Vida A → B acertos`, com `A`/`B` = `get_max_hits()` antes/depois (inteiros).
- Formato dos números com casas: vírgula decimal, duas casas, tirando o zero final da segunda (sempre pelo menos uma casa): `5,0`, `6,25`, `2,1`, `3,0`. A seta é `→` (U+2192).
- Uma nova escolha troca o texto (o "antes" é o valor depois da escolha anterior).

### Guardas (efeito real no jogo)
- Velocidade: andando 2 s depois da escolha, a distância bate com `get_stat("move_speed")` = base do elo × mul da carta.
- Recarga: Q, R, D e F reais entram em `base × mul` de recarga; os 5 slots mostram a recarga nova.
- Vida: com a carta de `b` acertos, aguenta `max_hits + b − 1` acertos reais sem acabar e acaba no seguinte; a vida cura `b · dano` na hora da escolha.
- Turnos: o menu abre o Reflexo **sem** oferta, no turno 1; a primeira oferta vem no fim do turno 2 (60 s de jogo).

## Removido (D-067)
Guardas das cartas que saíram (Corrente Veloz, Jato Hidráulico, Turbina de Maré, Fenda Abissal, Salto Quântico, Nascente Perene, Maré Revigorante, Bolha Coralina, Forma Fluida, Sonar Preditivo), o ícone de escudo e a exigência de o aviso mostrar o nome da carta (agora mostra antes → depois).
