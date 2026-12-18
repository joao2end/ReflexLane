# Contrato: melhorias permanentes na partida (D-157)

Escrito pelo agente **testador** antes do código (D-018). O implementador não edita os testes listados aqui; se um teste contradiz `docs/decisoes.md` ou é impossível, avisa o gerente.

Decisão: **D-157** (emenda a D-133 e, nos aprimoramentos, a D-093). Depende da D-133 (itens caem dos inimigos, `drop_item`, `pickup_drop_chance`, `pickup_lifetime_seconds`, `unlocked_weapons`), que está sendo implementada no branch `d133/drops`: os testes da D-157 assumem a API da D-133 (`tests/CONTRATO_coletaveis_kiting.md`, seção D-133) e só podem ficar verdes depois dela.

Testes:
- `tests/kiting/test_melhorias_d157.gd` (novo): dados, fórmula das pilhas, efeito nos atributos, sanidade, coleta permanente, reinício, partida nova, chefes, coleta automática e HUD.
- `tests/balanceamento/test_balanceamento_melhorias_d157.gd` (novo): curva de progressão e faixas dos robôs com as quedas ligadas.
- Ajustados (tabela no fim): `tests/kiting/test_coletaveis_kiting.gd`, `tests/kit/test_escudo_e.gd`, `tests/hud/test_hud_d137.gd`, `tests/arsenal/test_troca_de_arma.gd`.

Rodar:
```powershell
.\scripts\test.ps1 -Filter test_melhorias_d157
.\scripts\test.ps1 -Filter test_balanceamento_melhorias_d157   # ~108 partidas, ~5 min
.\scripts\test.ps1 -Filter test_coletaveis_kiting
```

## 1. O que muda

As três melhorias — `velocidade` (velocidade de movimento), `ataque` (velocidade de ataque) e `recarga` (redução da recarga das habilidades) — deixam de ser aprimoramentos de 20 s. Cada coleta soma **uma pilha permanente na partida**: não expira, acumula com retorno decrescente até um teto por atributo. Não existe mais aprimoramento com tempo no jogo.

## 2. Dados (`res://data/coletaveis_kiting.tres`)

`PickupSet`:

| Campo | Regra |
| --- | --- |
| `buff_seconds` | **removido** |
| `boss_drop_count` | int em `[1, 2]` (proposta 1): melhorias que todo chefe solta, garantido |
| demais | como na D-133 (`max_items`, `drop_chance`, `drop_chance_by_type`, `lifetime_seconds`, `blink_seconds`, `items`, `spawns` vazio, `pickup_radius`) |

`PickupItem` das três melhorias (`kind = "aprimoramento"`, `buff_stat` como na D-093: `move_speed`, `attack_speed`, `cooldown_mult`):

| Campo | Regra | Proposta (velocidade / ataque / recarga) |
| --- | --- | --- |
| `stack_bonus` (b) | bônus da 1ª pilha, fração, em `[0,03, 0,10]` | 0,05 / 0,07 / 0,06 |
| `stack_decay` (d) | cada pilha vale `d` × a anterior, em `[0,6, 0,9]` | 0,8 / 0,8 / 0,8 |
| `stack_cap` (teto) | velocidade `[0,10, 0,25]`, ataque `[0,15, 0,35]`, recarga `[0,12, 0,30]` | 0,18 / 0,25 / 0,22 |
| `buff_mult` | não é mais usado (pode sair) | — |

Regras extras: `stack_bonus ≤ 40%` do teto; 3 pilhas ainda abaixo do teto; `1 + teto` de velocidade `< 1,5`; `1 + teto` de ataque `≤ 1,5`; `1 − teto` de recarga `≥ 0,6`.

**Bônus de n pilhas** = `min(teto, b · (1 − dⁿ) / (1 − d))`. Proposta, em %: velocidade 5 → 9 → 12,2 → 14,8 → 16,8 → 18 (teto na 6ª); ataque 7 → 12,6 → 17,1 → 20,7 → 23,5 → 25 (6ª); recarga 6 → 10,8 → 14,6 → 17,7 → 20,2 → 22 (6ª).

## 3. Heroína (`player.gd`)

| Método | Contrato |
| --- | --- |
| `add_upgrade(item)` | soma uma pilha da melhoria `item` (os 3 ids); loga `pickup/upgrade` `{id, stacks, bonus}` |
| `get_upgrade_stacks(id) -> int` | pilhas da melhoria (0 sem nenhuma) |
| `get_upgrade_bonus(id) -> float` | bônus atual (fração) pela fórmula acima |
| `reset_upgrades()` | zera as pilhas (partida nova) |
| `start_buff`, `get_buff_time_left` | **removidos** |

Efeito (multiplica com arma, cartas `cooldown_mult` e W, como antes):
- `current_move_speed()` = fórmula atual (D-069) × `(1 + bônus de velocidade)`;
- `get_attack_interval()` = `attack_cooldown / (attack_speed_mult da arma × (1 + bônus de ataque))`;
- `cooldown_duration(slot)` = base × `cooldown_mult` × `(1 − bônus de recarga)`, nos 6 slots (Q, W, E, R, D, F);
- `move_speed`, `attack_cooldown` continuam os valores base do nível.
- Com 200 pilhas de cada: velocidade `< 1,5×`, ataque no máximo `1,5×` mais rápido, recarga `≥ 0,6×`; o bônus fica preso no teto.

Sem eventos `buff_start`/`buff_end`. Nenhum tempo descendo para as melhorias.

## 4. Coleta, reinício e partida nova

- Coletar uma melhoria do chão (D-133) chama `add_upgrade` (log `collected` como antes, mais `upgrade`). Pegar de novo **soma**, não renova. Depois de 25 s nada mudou.
- **Reinício de fase** (acerto, D-023/D-037): as pilhas **ficam** (e o bônus continua valendo e aparecendo no HUD). Porquê: "permanente" (pedido do usuário); o reinício já é a punição; o teto com retorno decrescente segura quem repete fases para juntar quedas. A arma da mão continua (D-116).
- **Partida nova**: começa sem pilhas (outra instância do modo, ou `reset_upgrades`). Nada é salvo entre partidas (o save do `ProgressStore` não ganha pilhas); a progressão entre partidas é a das missões (D-116).

## 5. Quedas

- **Monstros comuns**: como na D-133 (chance por tipo em dados, só morte pela heroína, teto no chão, só armas liberadas). Com o save novo, só caem melhorias.
- **Chefes** (D-134, Misto/Range/Melee e o do Survivor): ao morrer pela heroína, soltam `boss_drop_count` melhorias **garantidas**, sem sorteio de chance (valem também com `pickup_drop_chance = 0`), sempre das 3 melhorias (nunca arma), sorteadas pelo RNG das quedas (determinístico: mesma semente e mesmas mortes = mesmas melhorias). Caem onde o chefe morreu, com o ajuste de ponto andável da D-133 (≤ 4 m). Log `dropped` com **`boss: true`** (as quedas comuns têm `boss` falso ou ausente).
- **Chão cheio**: a queda do chefe nunca se perde: tira o item com menos vida restante (log `expired` com o `index` dele) e cai na vaga; o total no chão continua `max_items`.

## 6. Coleta automática (só testes e o robô)

`scenario_setup` ganha `pickup_auto_collect` (bool, padrão `false`; o jogo real não passa). Com ele, cada **melhoria** que cai é aplicada na hora à heroína (logs `dropped` e `collected`, vaga liberada no mesmo quadro); armas que caem ficam no chão como sempre. O `KitingBot` continua sem conhecer itens.

## 7. Balanceamento (`BalanceRunner`)

- `var drops: bool = false`. Falso: tudo como hoje (`"pickups": false`, as suítes travadas não mudam). Verdadeiro: o `_start` passa `"pickups": true, "pickup_auto_collect": true` (o save da simulação só tem a arma padrão, então só caem melhorias).
- O resultado de `run_kiting` ganha `"upgrades"` (`{velocidade, ataque, recarga}` → pilhas no fim; zeros sem drops) e `"upgrade_times"` (segundos do relógio da partida em que cada pilha entrou, em ordem; um por pilha).
- **Curva** (`test_2`): robô típico do Médio (300 ms, 90%), Misto/Range/Melee, 8 sementes cada. Ritmo = pilhas / minutos jogados. Bônus esperado de cada atributo aos 5 min (`ritmo × 5 / 3` pilhas na fórmula) entre **35% e 80% do teto**; pelas pilhas de cada atributo, entre 25% e 90%; no 1º minuto (pilhas com tempo < 60 s, média por partida / 3) no máximo **35% do teto**. Justificativa: perceptível numa partida média, sem chegar ao máximo; o máximo fica para partidas longas e com muitos abates. Medição de hoje (sem quedas): ≈ 8 abates/min fora do Survivor (20–52 abates em 140–300 s), 1 chefe por fase. Com a proposta (teto ~6 pilhas), a faixa pede ≈ 0,8–2,4 melhorias por minuto: com `boss_drop_count = 1` a chance dos comuns fica perto de 8–15% (dentro dos 5–35% da D-133).
- **Faixas** (`test_3`, `test_4`): com as quedas, robô típico vence o próprio nível em **35–90%** (complemento do gerente, 2026-12-18; as suítes sem itens seguem em 40–80%) nos 4 níveis × 3 submodos (8 sementes), o robô de um nível não vence o nível acima mais que o próprio (`test_3b`), robô perfeito vence o Expert nos 3 submodos (2 sementes). Se sair da faixa, o implementador reajusta os dados das melhorias/quedas (D-157) ou os da D-147, nunca os testes.
- Orçamento: média ≤ 3,0 s por partida (D-147), arquivo < 650 s (~180 partidas).

## 8. HUD (D-137)

- `UpgradeStacks` (`Control`, achado por `find_child` no modo) com uma entrada por melhoria: um `Control` com meta **`upgrade_id`** = id. Sem pilhas, a entrada fica escondida; com pilhas, visível, com `Label`(s) mostrando o número de pilhas e o bônus atual em % inteiro (±1), sem contagem de segundos; no teto, a palavra "máx"/"max". Texto creme da D-137 (`#f2ead3` ou `#c9bf9f`); a cor do item só em ícone/ponto pequeno. Depois de reiniciar a fase as entradas continuam.
- `BuffTimers` pode sair; se ficar, não mostra nada dessas melhorias.
- Nada aloca por quadro (D-002): o HUD só muda quando uma pilha entra.

## 9. Fora do escopo dos testes (implementador)

- `game/harness/scenes/coletaveis_preview.gd` e `d137_hud_shot.gd` chamam `start_buff`: trocar por `add_upgrade`.
- Ícone/arte das melhorias no chão (D-120) continuam.

## Testes travados alterados (por quê)

| Arquivo / teste | O que mudou | Por quê |
| --- | --- | --- |
| `test_coletaveis_kiting.gd` `PLAYER_API`, `_data()` | `start_buff`/`get_buff_time_left` → `add_upgrade`/`get_upgrade_stacks`/`get_upgrade_bonus`; `buff_seconds` não é mais exigido | D-157: sem duração |
| `test_dados_existem_com_raio_e_duracao` | exige que `buff_seconds` **não** exista | idem |
| `test_dados_aprimoramentos_da_d093` | só `kind` e `buff_stat`; os números (`buff_mult` 1,25/0,7/1,3) saem (viraram pilhas, em `test_melhorias_d157`) | idem |
| `test_passar_por_cima_coleta_so_dentro_do_raio` | coletar = 1 pilha | idem |
| `test_reinicio_de_fase_mantem_a_arma_e_encerra_aprimoramentos` → `..._mantem_a_arma_e_as_melhorias` | as melhorias continuam no reinício, intervalo e velocidade com o bônus | D-157: reinício mantém as pilhas |
| `test_aprimoramento_dura_20s_e_pegar_de_novo_renova_sem_acumular` e `test_aprimoramento_termina_e_loga_buff_end` → `test_melhoria_coletada_acumula_e_nao_expira` | soma em vez de renovar, não expira em 22 s, sem `buff_start`/`buff_end` | D-157 |
| `test_coleta_deterministica_do_mesmo_item` | compara o bônus da melhoria em vez do tempo | idem |
| `test_formulas_dos_aprimoramentos_e_combinacoes` | 1 pilha de cada; multiplicadores `1 + bônus` / `1 − bônus` (com arma, carta e W como antes) | idem |
| `test_intervalo_real_...`, `test_velocidade_real_...`, `test_recarga_real_...` | `add_upgrade` e o bônus da pilha | idem |
| `test_hud_mostra_arma_e_tempo_dos_aprimoramentos` → `test_hud_mostra_arma_e_pilhas_das_melhorias` | parte da arma igual; parte dos aprimoramentos vira `UpgradeStacks` (aparece com pilhas, não some depois de 21 s) | idem |
| `tests/kit/test_escudo_e.gd` `test_recarga_do_escudo_vale_carta_e_aprimoramento_de_recarga` | `add_upgrade` e `1 − bônus` | idem |
| `tests/hud/test_hud_d137.gd` `test_textos_do_hud_em_creme_sem_neon` | `add_upgrade` em vez de `start_buff` (o resto igual) | idem |
| `tests/arsenal/test_troca_de_arma.gd` `test_reinicio_de_fase_mantem_a_arma_e_encerra_aprimoramentos` → `..._e_as_melhorias` | a melhoria continua depois do reinício | D-157 |

Mantido sem mudança: itens no chão, arma no chão com o modelo da mão, armas só liberadas, teto/vida/pisca/pool (D-127/D-133), `test_drops_d133.gd`, `test_mundo_aberto_jogo.gd`, `test_balance_runner_desliga_os_itens` (runner padrão sem itens).

## Leituras do testador (a confirmar pelo gerente)

1. Reinício de fase **mantém** as pilhas (justificativa no §4). Se o gerente preferir zerar, mudam `test_reinicio_de_fase_mantem_as_pilhas` e os dois testes de reinício ajustados.
2. A queda do chefe é sempre melhoria (nunca arma) e não conta no sorteio das quedas comuns.
3. A curva é medida com coleta automática (pior caso): o jogador real pega menos, então fica abaixo dela.
4. O HUD mostra o bônus em % e o número de pilhas; a forma exata (ícone, `×N`, `+9%`) é do implementador, na linguagem da D-137.
5. Os números propostos são ponto de partida: o implementador pode mexer dentro das faixas do §2 para fechar a curva e as faixas dos robôs.

## Complemento (gerente, 2026-12-18): faixa com quedas

As melhorias permanentes existem para deixar a heroína mais forte ao longo da partida, então com as quedas ligadas a faixa de vitórias do robô típico no próprio nível passa a **35–90%** (antes 40–80%), mantendo a ordem entre níveis (`test_3b`) e o perfeito vencendo o Expert. As suítes sem itens não mudam (40–80%). Medição do implementador: Misto 75/63/63/63%, Range 88/88/63/100%, Melee 100/63/50/100%; o Expert com 100% no Range e no Melee continua fora do teto de 90%, e o implementador ajusta os dados (nunca os testes).
