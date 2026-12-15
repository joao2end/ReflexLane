# Contrato: barras de vida de frente para a câmera e indicador do attack-move

> **D-114:** o modo Reflexo foi removido do jogo; o que este contrato diz sobre o Reflexo fica só como histórico (os testes do Reflexo saíram).

Escrito pelo testador antes do código. O implementador não edita os testes
(`tests/hud/test_barras_de_vida.gd`, `tests/hud/test_indicador_attack_move.gd`).

## 1. Barras de vida (D-003: câmera isométrica fixa)

Hoje a barra é uma caixa deitada no plano do chão e aparece como um traço verde inclinado.

- **Quem tem barra:** o jogador (`Player`) e os inimigos do Kiting (todo `Unit`). D-077: os minions do Farm saíram com o modo.
- **Nó:** filho direto chamado `HealthBar`, do tipo `Node3D` (ou derivado: `MeshInstance3D`, `Sprite3D`...).
- **Posição:** acima da cabeça — `HealthBar.global_position.y - unidade.global_position.y >= 1.0` e
  distância no chão (x/z) até a unidade `<= 0.5 m`. Visível (`is_visible_in_tree()`) enquanto a vida for > 0.
- **De frente para a câmera ativa** (`get_viewport().get_camera_3d()`), medido pela orientação global do nó:
  - ângulo entre `HealthBar.global_basis.z` e `camera.global_basis.z` < 5°; e
  - ângulo entre `HealthBar.global_basis.x` e `camera.global_basis.x` < 5° (barra na horizontal da tela, sem giro).
  - Alternativa aceita: billboard do motor — **todas** as `GeometryInstance3D` da barra (ela e descendentes)
    com `billboard == BILLBOARD_ENABLED` (`Sprite3D`/`Label3D`) ou `material_override` `BaseMaterial3D`
    com `billboard_mode == BILLBOARD_ENABLED`. Billboard só no shader customizado não é visível ao teste.
  - Precisa continuar valendo: com a câmera centralizada (espaço segurado, D-033; desde a D-086 a câmera travada já segue a heroína, então o teste confere o foco nela em vez de exigir que o espaço mova a câmera) e de volta; depois que o
    jogador anda; depois de dano. A barra não pode herdar a rotação da unidade.
- **Preenchimento:** `HealthBar.get_fill_ratio() -> float` = `hp / max_hp` (1.0 cheia, 0.0 vazia), atualizado
  no mesmo frame físico do dano: `Unit.take_damage(...)` e `Player.take_hit(...)`.
  A escala usada para o preenchimento não pode zerar o eixo x do nó `HealthBar` (o teste normaliza os eixos).

## 2. Indicador do attack-move armado (D-039)

- **Nó:** chamado `AttackMoveIndicator`, em qualquer lugar dentro da cena do modo (Kiting), achado por
  `modo.find_child("AttackMoveIndicator", true, false)`. Tipo `CanvasItem` (no HUD, ex.: anel no cursor) ou
  `Node3D` (ex.: anel no chão em volta do jogador).
- **Visível (`is_visible_in_tree()`) exatamente enquanto `player.is_attack_move_armed()` for `true`:**
  - escondido no início;
  - aparece ao apertar A (input real, ação `attack_move`);
  - some depois do clique esquerdo que executa o attack-move;
  - some com o clique direito que cancela o A;
  - some com S (parar, D-033);
  - repete corretamente em vários ciclos A + clique.
- Elo usado nos testes: Ouro (marcadores de alcance visíveis, D-026).
- **D-083:** no Reflexo o A continua armando, mas o indicador **nunca** aparece
  (`Player.show_range_indicators = false`; ver `CONTRATO_reflexo_sem_alcance.md`). Os ciclos acima valem para o Kiting.

## Dúvidas para o usuário (não decididas)

- O indicador do A segue a regra de D-026 (some de Mestre para cima) ou é sempre visível? Os testes só cobrem Ouro.
- O indicador deve mostrar o alcance de ataque (anel em volta do jogador, como no LoL) ou só marcar o cursor?
- Barra do jogador com cor diferente (aliado azul, D-019) da dos inimigos (vermelho)? Os testes não checam cor.
- Tamanho mínimo legível na tela (px) não é testado; fica para o screenshot/golden.
