# Contrato D-131: sem trajeto dos projeteis inimigos; alcance da heroina so com A

Escopo: Kiting. Decisao: `docs/decisoes.md` D-131. Testes novos:
`tests/kiting/test_sem_trajeto_d131.gd` e `tests/hud/test_alcance_so_com_a_d131.gd`.

## 1. Sem linha de trajeto dos projeteis inimigos

- Atirador, Atordoador e arco do Gosmento: nenhuma linha/faixa de trajeto no chao em nenhum quadro do ciclo
  (telegrafia, disparo, voo, acerto). Hoje o culpado e o filho `Telegraph` de `KitingShooter` (caixa de
  `attack_range` m, visivel durante o windup); o no sai da cena (ou nunca fica visivel). Qualquer faixa
  baixa (<= 0,25 m), longa (>= 2 m) e fina (>= 4x) visivel num inimigo tambem reprova.
- Ficam: o projetil (nucleo) e o rastro (`Trail` do `ProjectileVfx`), a sombra redonda do projetil, o aviso
  de disparo no proprio atirador (`is_winding_up()`, animacao de ataque, `Emblem` visivel), e a marca de
  queda da gosma (`LandingMark`: area de impacto, nao trajeto).
- Em projetil e gosma em voo, so e permitida geometria visivel sob `ProjectileVfx`, `Shadow`/`Sphere`
  (projetil) e `ProjectileVfx`/`LandingMark`/`Blob` (gosma).
- Duracao do windup, mira, dados e escape nao mudam. Os bots (`kiting_bot.gd`) leem `is_winding_up()` e os
  projeteis, nao o no `Telegraph`; a escapabilidade (D-105) continua conferida por eles.

## 2. Alcance maximo da heroina (`Player/RangeMarker`)

- Escondido por padrao (todo elo) e durante o jogo normal: andar, atacar, habilidades Q/W/E/R.
- Visivel somente com o A armado (`is_attack_move_armed()`); leitura: "segurar A" = A armado, como na D-039
  (A arma e fica armado). Some ao confirmar o clique esquerdo, ao cancelar (botao direito, S) e em qualquer
  fim do estado armado. Soltar a tecla A, sozinho, nao desarma (D-039 inalterada).
- Raio = `get_attack_range()`. `show_range_indicators = false` (D-083) vence o A.
- O anel `AttackMoveIndicator` nao muda (aparece/some junto com o A, `tests/hud/test_indicador_attack_move.gd`).
- O no `RangeMarker` e o material (cor `alcance`) continuam existindo (leitura D-104/dia e noite).
- Sem alocacao por quadro: alternar o A nao cria objetos nem recria malha/material.
- O campo de dados `show_range_markers` (D-011) continua existindo; a D-131 so o torna irrelevante para o padrao.

## Testes travados que mudaram (e por que)

| Teste | Mudanca |
| --- | --- |
| `kiting/test_kiting_mode.gd::test_d011_marcador_de_alcance_visivel_em_bronze` | Virou `test_d131_marcador_de_alcance_escondido_por_padrao_em_bronze`: o marcador nao e mais visivel por padrao. |
| `kiting/test_inimigo_atirador.gd::test_telegrafa_antes_de_disparar` | Mantem duracao do windup e `is_winding_up`; o `Telegraph` deixa de ser exigido e de ficar visivel (ausente ou invisivel). |
| `kiting/test_monstros_d105.gd` (setup dos tipos, Gosmento, Atordoador) | Idem: `assert_not_null(Telegraph)` e "Telegraph visivel" viraram "ausente ou invisivel"; tempos, mira e escape intactos. |

Nada de dados, bots ou escape foi afrouxado. Atencao do gerente: `golden/` (regressao visual) pode ter o anel de
alcance e a linha; reaprovar so com ok do usuario.
