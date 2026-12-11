# Contrato: Reflexo sem indicadores de alcance da heroína (D-083)

Escrito pelo testador antes do código. O implementador não edita os testes
(`tests/hud/test_reflexo_sem_alcance.gd`, `tests/hud/test_indicador_attack_move.gd`).

## Indicadores de alcance/limite que existem hoje

| Nó | Onde | Regra hoje |
| --- | --- | --- |
| `RangeMarker` | filho do `Player` (`player.tscn`), anel no chão com raio = alcance do ataque básico | visível conforme `EloParams.show_range_markers` (D-011/D-026) |
| `AttackMoveIndicator` | filho do `Player` (criado em `_ready`), anel no alcance do ataque | visível enquanto `is_attack_move_armed()` (D-039) |

Q, E e Flash não têm hoje mira com prévia (anel/linha de limite): saem na hora, mirando o cursor.
Os anéis da `HeroFx` (R, Flash, cura, W, raio 0,55–0,75 m) são efeitos de habilidade, não
indicadores de alcance, e continuam nos dois modos.

## API

- `Player.show_range_indicators: bool` (propriedade, padrão `true`). Quem decide é o modo:
  - **Reflexo** põe `false` (antes do primeiro quadro visível da partida);
  - **Kiting** deixa `true`.
- Com `false`: `RangeMarker` e `AttackMoveIndicator` (e qualquer indicador de alcance/mira futuro da
  heroína) ficam escondidos (`is_visible_in_tree() == false`) em todo momento — mesmo com o A armado
  e mesmo depois de `configure(elo)`. O A continua armando o attack-move (`is_attack_move_armed()`
  segue D-039); só o anel não aparece.
- Com `true`: tudo como hoje (D-011/D-026 para o `RangeMarker`, D-039 para o anel do A).
- A troca vale ao vivo: mudar a propriedade no meio da partida atualiza a visibilidade já no
  quadro seguinte (desligar esconde; religar com A armado mostra o anel do A e, em elo com
  `show_range_markers`, o `RangeMarker`).

## O que os testes conferem no Reflexo (elo Ouro, que mostraria o anel)

Nenhum indicador de alcance visível no início, andando (comando e clique direito), com A armado e
depois do clique esquerdo, depois das teclas Q/E/D e de `cast_q`/`cast_flash`, depois de W
(tecla e `cast_w`, andando com W ativo) e com perigos na tela. A varredura procura, fora dos nós
dos perigos (`get_active_skills()`):
- qualquer nó visível do modo cujo nome contenha `range`, `alcance`, `indicator`, `indicador`,
  `aimpreview` ou `mira` (sem diferenciar maiúsculas);
- qualquer `MeshInstance3D` com `TorusMesh` de raio externo >= 1,5 m visível dentro do `Player`,
  de `Effects` ou de `PlayerProjectiles`.

Ao mesmo tempo, os avisos dos perigos (skillshot, dash, circle) continuam visíveis (D-064).

## Guarda do Kiting

Ouro: `show_range_indicators == true`; `RangeMarker` visível no início e depois de andar e usar
Q/W/Flash; anel do A aparece com A e some com S.
