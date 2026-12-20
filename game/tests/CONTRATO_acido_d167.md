# Contrato: acido do Gosmento (D-167)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita os testes. Decisoes: D-167, D-105 (Gosmento), D-055 (escapavel andando), D-156 (agua realista), D-136 (niveis), D-002/D-160 (performance, pre-aquecimento).

Testes: `tests/kiting/test_acido_d167.gd` (GUT, headless) e `tests/visual/acido_d167.tscn` (renderizado, nao GUT):
`.\scripts\shot.ps1 -Name d167_acido -Scene res://tests/visual/acido_d167.tscn -Resolution 1920x1080 -Frames 300` imprime `D167 ACIDO OK` ou `D167 ACIDO FAIL: ...`, grava `out/d167/acido.json`, a tela e `out/d167/recorte_N.png`.

Emendas em testes antigos (citando a D-167): `tests/_support/niveis_d136.gd` (referencia `goo_windup` dos 4 niveis pela metade: 0,29; 0,25; 0,2235; 0,2) e `tests/kiting/test_monstros_d105.gd` (`test_gosma_mostra_a_marca...` usa o raio proprio da gosma, dentro de x0,7..x1,4 do raio do elo).

## 1. Conjuracao 2x mais rapida
- `goo_windup` em `elos.tres` (ferro..desafiante): 0,297; 0,29; 0,275; 0,25; 0,25; 0,24; 0,2235; 0,218; 0,207; 0,2 (+-0,005). Idem nos 4 niveis da D-136 em misto/range/melee (0,29; 0,25; 0,2235; 0,2).
- `goo_flight_seconds` nao muda (1,094; 1,08; 1,05; 0,98; 0,98; 0,95; 0,917; 0,906; 0,871; 0,85).
- Em jogo: do `is_winding_up()` do Gosmento ate o log `combat/goo_thrown` passam `goo_windup` s (+-2/3 quadros a 60 Hz) em bronze e desafiante.
- D-055 com o raio maximo: para todo elo e submodo (misto, range, melee), `goo_flight_seconds >= reacao tipica + (goo_puddle_radius * goo_puddle_scale_max + Player.BODY_RADIUS + 0,1) / player_move_speed`. **Hoje isso falha em `range/grao_mestre`** (voo 0,871 s contra 0,887 s com raio 2,24 m): o implementador precisa ajustar o raio base ou o multiplicador de Range desse elo (o voo nao muda).

## 2. Tamanho variado
- Novos campos em `EloParams` (e `elos.tres`): `goo_puddle_scale_min` = 0,7 e `goo_puddle_scale_max` = 1,4 (+-0,01) em todos os elos.
- Cada gosma tem `KitingGoo.radius` = `get_params().goo_puddle_radius` x escala sorteada em [min; max]. Sorteio por `RandomNumberGenerator` do `KitingHazards` semeado por `hash([map_seed, 167])`, uma tirada por gosma lancada (`throw_goo`; `spawn_puddle` manual tambem sorteia). Mesma `map_seed` => mesma sequencia (40 gosmas); outra semente => outra. Em 40 gosmas: min <= 0,85x e max >= 1,25x do raio base, >= 8 valores distintos.
- `KitingPuddle.radius` = raio da gosma que a criou; a marca de queda (`get_mark()`) tem largura em [1,85; 2,2] x raio.
- Area de dano = area desenhada: o contorno da malha `Water` da poca (36 setores de 10 graus, em coordenadas de mundo) vai ate `radius` (+-4%), nunca abaixo de 0,75 x raio e varia >= 0,08 x raio (borda irregular); a heroina fica lenta (`is_slowed()`) a `radius + BODY_RADIUS - 0,08` e livre a `+ 0,15`.
- Na tela (renderizado): pocas de raios diferentes (max/min >= 1,15 em 4 pocas).

## 3. Visual de agua toxica realista
- Poca: um `MeshInstance3D` chamado `Water` (visivel, sem sombra, no maximo 4 geometrias na poca) cujo `material_override` e um `ShaderMaterial` (linguagem da D-156). Gosma em voo: o `Blob` usa material com as mesmas propriedades.
- Shader: `shader_type spatial`, usa `TIME`, `ALBEDO`, `ROUGHNESS`, `NORMAL`/`NORMAL_MAP`, `VIEW` e `texture(`; proibido `unshaded`, `hint_screen_texture`, `hint_depth_texture`, `depth_test_disabled`. `EMISSION` so se houver `emission_energy` <= 0,2.
- Parametros definidos com `set_shader_parameter` no material: `deep_color` (matiz [0,22; 0,45], S <= 0,75, V <= 0,45), `shallow_color` (matiz [0,18; 0,47], S <= 0,70, V <= 0,60, mais clara que a funda), `roughness` <= 0,25, `normal_texture` (Texture2D), `ripple_speed` > 0 (<= 1 se escalar).
- Sem filho `Rim`/`Outline` na poca; nenhum material de poca `BaseMaterial3D` sem sombreamento ou com emissao > 0,3.
- Cor do rastro `ProjectileVfx.color_of(STYLE_GOO)`: matiz [0,2; 0,45], S <= 0,7, V <= 0,6 (hoje V = 0,80).
- Renderizado, dentro de cada poca (ate 0,7 do raio, meio-dia): matiz medio [0,18; 0,47]; saturacao media [0,12; 0,65]; <= 2% dos pixels com S > 0,85 e V > 0,8; valor medio <= 0,55; desvio de luma >= 0,012; movimento da luma >= 0,004 em 20 quadros.

## 4. Pool e pre-aquecimento
- Pocas curtas em sequencia reusam nos (<= 2 distintos em 8) e dividem **um** material; nenhum no novo depois do aquecimento; poca sem `_process`.
- O material da poca e o da gosma estao em `get_prewarm_list()` e em `KitingHazards.shared_materials()` (D-160).

## Duvidas para o usuario / gerente
1. A cena `acido_d167` mede o verde medio **iluminado** de dia; a leitura a noite (poca visivel no escuro) nao foi travada (permite `emission_energy` <= 0,2).
2. Material `ShaderMaterial` com nomes de parametros fixos (`deep_color` etc.) e escolha do testador; um `StandardMaterial3D` nao serve (nao anima na GPU).
3. D-136: a referencia dos niveis foi reduzida a metade; sem isso `goo_windup` ficaria em exatamente 0,5x (limite do teste de sanidade).
