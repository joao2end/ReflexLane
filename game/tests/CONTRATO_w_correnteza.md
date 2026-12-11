# Contrato: W ativo "Correnteza" e passiva inata "Ressaca" (D-069)

Escrito pelo testador antes do código. O implementador não edita os testes
(`tests/kit/test_w_correnteza.gd`, os dois testes novos de `tests/hud/test_hud_habilidades.gd`
e o teste novo de `tests/combos/test_modo_combos.gd`).

Decisões: **D-069** (substitui o W da D-031/D-038), D-067 (carta de Recarga), D-044 (barra de
habilidades), D-037 (reinício de fase), D-021 (log), D-049 (Combos "Q + 3 acertos").

## Dados: `res://data/kit_jogavel.tres` (KitParams)
Campos novos, todos > 0:

| Campo | Valor inicial (D-069) | Significado |
| --- | --- | --- |
| `w_speed_bonus` | `0.4` | **fração** de velocidade extra (0,4 = +40%); precisa ser < 1 |
| `w_duration` | `2.0` | segundos do efeito; precisa ser < `w_cooldown` |
| `w_cooldown` | `10.0` | recarga base do W (antes de `cooldown_mult`) |

`w_hits_to_proc` (= 3) e `w_true_damage` **continuam** com esses nomes: agora são da passiva
inata "Ressaca" (sem tecla). Não renomear (dados e testes antigos usam esses nomes).

## Player (`res://src/core/player.gd`)
- **Novo** `cast_w() -> void`: se o W está pronto e o jogador ativo, liga o efeito por
  `w_duration` s e põe `cooldown_duration("w")` em `cooldown_remaining("w")`. Instantâneo:
  - efeito vale **na mesma chamada** (`is_w_active()` e `current_move_speed()` já mudam);
  - não toca em `attack_cooldown_remaining()` (nem zera, nem aumenta), não muda o alvo do ataque,
    não cancela o comando de movimento nem o projétil já disparado, não move o jogador e não é dash;
  - não mexe nas recargas de Q, E, R, D e F nem no ataque fortalecido do Q.
  - Em recarga: não faz nada (sem efeito, sem reiniciar a recarga, sem log, sem sinal).
- **Novo** `is_w_active() -> bool`: true enquanto dura o efeito; acaba depois de `w_duration` (±3 frames
  de física) e a velocidade volta **exatamente** ao valor de antes.
- `cooldown_remaining("w")` e `cooldown_duration("w")` passam a aceitar `"w"`.
  `cooldown_duration("w") = w_cooldown × get_stat("cooldown_mult")` (a carta de Recarga da D-067
  também reduz o W).
- Tecla W (ação `ability_w`, já no Input Map) chama `cast_w()`.
- Sinal `ability_cast("w")` ao usar (o modo Combos ignora slots que não usa: W antes do Q não
  abre nem falha a tentativa do `q_w`).
- Log (D-021): `Log.event("combat", "ability", {"slot": "w", "duration": <w_duration>, "speed": <current_move_speed() já acelerada>})`,
  no mesmo formato dos outros slots (escolhido em vez de uma categoria `kit/w_cast` nova, para os
  leitores de log e cenários continuarem filtrando `combat/ability` por `slot`).
- Reinício de fase (D-037, `reset_kit`): recarga do W e efeito voltam ao início.

### Empilhamento de velocidade (escolha do testador, documentada)
O W **multiplica** a velocidade final, depois das cartas e do Curar; a lentidão multiplica tudo:

```
current_move_speed = (get_stat("move_speed") + bonus do Curar se ativo) × (1 + w_speed_bonus se W ativo) × fator de lentidão se lento
```

Ex.: base 5,0 m/s com carta +25% → 6,25; com W → 6,25 × 1,4 = 8,75 m/s. Motivo: "+40%" é um
percentual da velocidade atual (como as cartas, D-067), e assim o W continua perceptível em
qualquer build.

## Passiva inata "Ressaca" (sem tecla)
Igual à antiga passiva do W (`tests/kit/test_kit_jogavel.gd`, `test_w_*`): o 3º acerto básico
seguido no mesmo alvo soma `w_true_damage`. Usar o W no meio da sequência não zera nem avança a
contagem.

## HUD (D-044)
- Slot `"w"` mostra a recarga como os outros: `is_ready()` false, `get_cooldown_text()` =
  segundos arredondados para cima, `get_cooldown_ratio()` ~1 logo depois e diminuindo,
  `get_duration_text()` = `AbilitySlot.duration_text(w_cooldown)` (antes vazio).
- O nome no slot W passa de "Ressaca" para **"Correnteza"** (`ability_hud.gd`).

## Fora dos testes (para o implementador, sem teste automático)
- Efeito visual leve de rastro/água nos pés enquanto o W dura (D-069), com partículas em pool
  (D-072, D-002) — verificar por screenshot.
- Texto das cartas de Recarga e o contrato de aprimoramentos passam a dizer Q, W, E, R, D e F.
- `combos.tres`: a dica do `q_w` ("procura o W") pode passar a falar da passiva (texto livre).
- O motion blur por velocidade (D-071) já lê a velocidade da heroína; o W entra nele naturalmente.

## Testes
`tests/kit/test_w_correnteza.gd` (vermelhos hoje: faltam os campos e `cast_w`/`is_w_active`):
- `test_dados_do_w_e_da_passiva_no_kit` — faltam `w_speed_bonus`, `w_duration`, `w_cooldown`.
- `test_w_acelera_na_hora_e_volta_exatamente_depois_da_duracao`
- `test_w_faz_andar_mais_rapido_sem_parar_o_movimento`
- `test_w_tem_recarga_e_nao_pode_ser_reusado_antes`
- `test_w_nao_mexe_nas_outras_recargas_nem_no_q`
- `test_w_no_meio_dos_ataques_nao_interrompe_nem_reinicia_e_a_passiva_continua`
- `test_carta_de_recarga_tambem_reduz_o_w`
- `test_w_multiplica_a_velocidade_das_cartas`
- `test_w_multiplica_o_curar_e_a_lentidao_multiplica_tudo`
- `test_tecla_w_usa_a_correnteza`
- `test_w_registra_evento_no_log_e_emite_o_sinal`
- `test_reinicio_de_fase_zera_recarga_e_efeito_do_w`

`tests/hud/test_hud_habilidades.gd` (novos, vermelhos): `test_w_mostra_a_recarga_como_as_outras`
(falta `cast_w`), `test_slot_w_se_chama_correnteza` (o slot ainda diz "Ressaca").

`tests/combos/test_modo_combos.gd` (novo, vermelho): `test_q_w_continua_valendo_com_a_correnteza_antes_do_q`
(falta `cast_w`).

Guardas que continuam verdes: `test_kit_jogavel.gd` (`test_w_terceiro_acerto_seguido_da_dano_verdadeiro`,
`test_w_trocar_de_alvo_zera_a_contagem` agora testam a passiva inata), `test_q_w_sucesso` e os demais
do Combos, `test_recarga_vale_para_q_e_r_d_f` do Reflexo.
