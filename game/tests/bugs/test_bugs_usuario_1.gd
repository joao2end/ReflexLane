extends "res://tests/_support/contract_test.gd"
## Bugs relatados pelo usuario jogando o build atual (Kiting, Bronze, modelos Quaternius).
## Contrato: tests/CONTRATO_bugs_usuario_1.md.
##   Bug 1: o Kiting nao avanca de fase jogando de verdade (input real, ataques normais).
##   Bug 2: apertar R trava o jogo um tempo (render) e volta com o R ja acabado.
##   Bug 3: o ataque basico nao dispara projetil (D-031: heroina a distancia, estilo Vayne;
##          backlog M1: "Auto-ataque com alcance, wind-up, projetil").
## Input real: teclas fisicas e cliques do mouse convertidos pela camera ativa, como em
## tests/controles/test_attack_move.gd.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const TPS: float = 60.0
## Bug 1: tempo para limpar a fase 1 em Bronze (3 ataques bastam: 60 + 60 + 60 + W 40 > 150).
const CLEAR_PHASE_SECONDS: float = 25.0
## Bug 1 (bot de kite): raio maximo do centro da arena para onde o bot recua.
const KITE_RADIUS: float = 9.0
const KITE_STEP: float = 3.0
## Pausa do bot entre recuar e voltar a atacar (menor que a recarga do ataque, 0.9 s).
const KITE_RETREAT_SECONDS: float = 0.45
## Bug 3: nome do conteiner dos projeteis do jogador (filho do modo).
const PROJECTILES: String = "PlayerProjectiles"
## Bug 3: campo de velocidade do projetil no kit (res://data/kit_jogavel.tres).
const SPEED_PROP: String = "attack_projectile_speed"


# --- helpers --------------------------------------------------------------------

func _mode(cfg: Dictionary) -> Node:
	var m: Node = spawn_mode(SCENE, cfg)
	if m == null:
		return null
	for meth: String in ["get_player", "get_enemies", "get_run"]:
		if not need_method(m, meth):
			return null
	return m


func _player(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _enemies(m: Node) -> Array:
	return m.call(&"get_enemies") as Array


func _first_enemy(m: Node) -> Node3D:
	var es: Array = _enemies(m)
	if es.is_empty():
		return null
	return es[0] as Node3D


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


func _click(m: Node, world: Vector3, button: MouseButton) -> void:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	if cam == null:
		fail_test("sem camera ativa")
		return
	var screen: Vector2 = cam.unproject_position(world)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = screen
		ev.global_position = screen
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


## Counts "by player" damage events on `e` (one per basic attack).
func _record(e: Node) -> Array[float]:
	var out: Array[float] = []
	e.connect(&"damaged", func(amount: float, by_player: bool) -> void:
		if by_player:
			out.append(amount))
	return out


func _phase(m: Node) -> int:
	var run: Object = m.call(&"get_run") as Object
	return int(run.get("phase")) if run != null else 0


func _phase2_ready(m: Node) -> bool:
	return _phase(m) >= 2 and _enemies(m).size() == 2


## Waits up to `seconds` (physics time) for `cond`; returns true if it became true.
## Counts Engine physics frames (a GUT wait_physics_frames(1) may span more than one).
func _wait_for(cond: Callable, seconds: float) -> bool:
	var start: int = Engine.get_physics_frames()
	var frames: int = int(seconds * TPS)
	while Engine.get_physics_frames() - start < frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
	return bool(cond.call())


## Where the bot retreats: KITE_STEP away from the enemy, turning along the arena
## edge (tangent) when straight back would leave KITE_RADIUS.
func _retreat_point(p: Vector3, e: Vector3) -> Vector3:
	var away: Vector3 = Vector3(p.x - e.x, 0.0, p.z - e.z)
	if away.length() < 0.01:
		away = Vector3(-1.0, 0.0, 0.0)
	away = away.normalized()
	var dest: Vector3 = p + away * KITE_STEP
	var tries: int = 0
	while Vector2(dest.x, dest.z).length() > KITE_RADIUS and tries < 8:
		away = away.rotated(Vector3.UP, PI / 4.0)
		dest = p + away * KITE_STEP
		tries += 1
	return Vector3(dest.x, 0.0, dest.z)


## Visible projectiles of the player (a pool may keep hidden, idle children).
func _active_projectiles(m: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var root: Node = m.get_node_or_null(PROJECTILES)
	if root == null:
		return out
	for c: Node in root.get_children():
		var n: Node3D = c as Node3D
		if n != null and n.is_visible_in_tree():
			out.append(n)
	return out


func _has_visible_geometry(n: Node) -> bool:
	if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
		return true
	for c: Node in n.get_children():
		if _has_visible_geometry(c):
			return true
	return false


func _model_geometry(p: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var model: Node = p.get_node_or_null("Model")
	if model == null:
		fail_test("contrato: falta Player/Model (modelo da heroina)")
		return out
	for n: Node in model.find_children("*", "GeometryInstance3D", true, false):
		out.append(n as GeometryInstance3D)
	return out


## Snapshot of the render state of the hero model: per mesh, instance transparency,
## material_override and every surface override material.
func _render_state(p: Node) -> Array:
	var out: Array = []
	for g: GeometryInstance3D in _model_geometry(p):
		var row: Array = [str(g.get_path()), g.transparency, g.material_override]
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				row.append(mi.get_surface_override_material(s))
		out.append(row)
	return out


# --- Bug 1: Kiting nao avanca de fase ---------------------------------------------

## Isola o caminho de morte: inimigo parado, ataques normais do jogador (clique direito real).
func test_bug1_passivo_clique_direito_mata_e_fase_2_comeca_com_2_inimigos() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[4, 0, 0]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(3)
	var e: Node3D = _first_enemy(m)
	if e == null:
		fail_test("fase 1 sem inimigo")
		return
	var hits: Array[float] = _record(e)
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var ok: bool = await _wait_for(func() -> bool: return _phase2_ready(m), 10.0)
	assert_gte(hits.size(), 1, "o clique direito no inimigo deveria atacar")
	assert_true(ok, "Bug 1: matando o inimigo com ataques normais, a fase 2 deveria comecar com 2 inimigos (fase=%d, inimigos=%d, ataques=%d)" % [_phase(m), _enemies(m).size(), hits.size()])


## Mesmo caminho com A + clique esquerdo (D-039/D-053).
func test_bug1_passivo_a_mais_clique_mata_e_fase_2_comeca() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[4, 0, 0]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(3)
	var e: Node3D = _first_enemy(m)
	if e == null:
		fail_test("fase 1 sem inimigo")
		return
	await _key(KEY_A)
	await _click(m, e.global_position + Vector3(0.3, 0, 0.3), MOUSE_BUTTON_LEFT)
	var ok: bool = await _wait_for(func() -> bool: return _phase2_ready(m), 10.0)
	assert_true(ok, "Bug 1: A + clique mata o inimigo e a fase 2 deveria comecar (fase=%d, inimigos=%d)" % [_phase(m), _enemies(m).size()])


## Pontos da silhueta do Imp (altura ~1.68 m, imp.manifest.json; corpo ~0.45 m de raio)
## onde um jogador clica: [deslocamento lateral na tela (m, eixo direito da camera), altura (m)].
const SILHOUETTE: Array = [
	[0.0, 0.5], [0.0, 1.0], [0.0, 1.4], [0.0, 1.6],
	[0.35, 0.6], [0.35, 1.2], [0.35, 1.5], [-0.35, 0.6], [-0.35, 1.2], [-0.35, 1.5],
]


## Ponto 3D da silhueta: o clique cai onde o boneco e desenhado, nao no pe dele.
func _silhouette_point(m: Node, e: Node3D, i: int) -> Vector3:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	var right: Vector3 = cam.global_basis.x if cam != null else Vector3.RIGHT
	right.y = 0.0
	right = right.normalized()
	var off: Array = SILHOUETTE[i % SILHOUETTE.size()]
	return e.global_position + right * float(off[0]) + Vector3(0.0, float(off[1]), 0.0)


## O jogador clica com o botao direito onde VE o inimigo (corpo do modelo, nao o pe).
## Hoje o alvo e escolhido pelo ponto do chao sob o cursor num raio de 1.2 m; com a camera
## isometrica (55 graus) um clique na cabeca/ombro cai ~1.2 m atras do pe, fora do raio,
## e vira um comando de MOVER na direcao do inimigo (ela anda para dentro do golpe).
func test_bug1_clique_direito_em_qualquer_ponto_do_corpo_do_modelo_ataca() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[4, 0, 0]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	await wait_physics_frames(3)
	var e: Node3D = _first_enemy(m)
	if e == null:
		fail_test("fase 1 sem inimigo")
		return
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	var hits: Array[float] = _record(e)
	var missed: Array[String] = []
	for i: int in SILHOUETTE.size():
		await _key(KEY_S)
		await _wait_for(func() -> bool: return false, 1.0)  # recarga do ataque
		var start: Vector3 = p.global_position
		var n0: int = hits.size()
		await _click(m, _silhouette_point(m, e, i), MOUSE_BUTTON_RIGHT)
		await _wait_for(func() -> bool: return hits.size() > n0, 0.5)
		var moved: float = p.global_position.distance_to(start)
		if hits.size() == n0 or moved > 0.05:
			missed.append("%s (andou %.2f m)" % [str(SILHOUETTE[i]), moved])
	assert_eq(missed.size(), 0, "Bug 1: clique direito no corpo do inimigo deveria ATACAR (inimigo no alcance, sem andar); errou em: %s" % ", ".join(missed))


## Bot de stutter-step com input real. `aim(m, e, i)` devolve onde clicar no inimigo.
## Devolve [fase limpa?, acertos, reinicios, ataques].
func _kite_bot(m: Node, aim: Callable) -> Array:
	var p: Node3D = _player(m)
	var run: Object = m.call(&"get_run") as Object
	if p == null or run == null or not p.has_signal(&"attack_landed"):
		fail_test("contrato: Player.attack_landed")
		return [false, 0, 0, 0]
	var landed: Array[int] = [0]
	p.connect(&"attack_landed", func(_t: Variant) -> void: landed[0] += 1)
	await wait_physics_frames(3)
	var deadline: int = int(CLEAR_PHASE_SECONDS * TPS)
	var frames_start: int = Engine.get_physics_frames()
	var i: int = 0
	while Engine.get_physics_frames() - frames_start < deadline and _phase(m) == 1:
		var e: Node3D = _first_enemy(m)
		if e == null:
			await wait_physics_frames(1)
			continue
		var before: int = landed[0]
		await _click(m, aim.call(m, e, i), MOUSE_BUTTON_RIGHT)
		i += 1
		await _wait_for(func() -> bool: return landed[0] > before or _phase(m) != 1, 2.0)
		if _phase(m) != 1:
			break
		e = _first_enemy(m)
		if e == null:
			continue
		await _click(m, _retreat_point(p.global_position, e.global_position), MOUSE_BUTTON_RIGHT)
		await _wait_for(func() -> bool: return _phase(m) != 1, KITE_RETREAT_SECONDS)
	var ok: bool = await _wait_for(func() -> bool: return _phase2_ready(m), 3.0)
	return [ok, int(run.get("hits_taken")), int(run.get("phase_restarts")), landed[0]]


## Caso real: inimigo ativo (persegue e ataca) em Bronze, spawn padrao da fase 1.
## Bot de stutter-step (ataca, recua com clique direito, repete) clicando no PE do inimigo:
## prova que a fase 1 e vencivel em Bronze kitando direito (guarda de regressao).
func test_bug1_bronze_stutter_step_no_pe_limpa_a_fase_1() -> void:
	var m: Node = _mode({"elo": "bronze"})
	if m == null:
		return
	var r: Array = await _kite_bot(m, func(_m: Node, e: Node3D, _i: int) -> Vector3: return e.global_position)
	gut.p("bot (pe) bronze: limpou=%s acertos=%d reinicios=%d ataques=%d" % r)
	assert_true(bool(r[0]), "kitando em Bronze (stutter-step), a fase 1 deveria ser vencida em %.0f s (acertos=%d, reinicios=%d, ataques=%d)" % [CLEAR_PHASE_SECONDS, r[1], r[2], r[3]])


## Mesmo bot, mas clicando no corpo do modelo como um jogador faz (pontos da silhueta).
func test_bug1_bronze_stutter_step_clicando_no_corpo_limpa_a_fase_1() -> void:
	var m: Node = _mode({"elo": "bronze"})
	if m == null:
		return
	var r: Array = await _kite_bot(m, _silhouette_point)
	gut.p("bot (corpo) bronze: limpou=%s acertos=%d reinicios=%d ataques=%d" % r)
	assert_true(bool(r[0]), "Bug 1: kitando em Bronze e clicando no corpo do inimigo, a fase 1 deveria ser vencida em %.0f s (acertos=%d, reinicios=%d, ataques=%d)" % [CLEAR_PHASE_SECONDS, r[1], r[2], r[3]])


## Causa raiz encontrada (bug 1): a fase nova nasce num anel fixo de raio 8 m em volta do
## CENTRO da arena (angulos 0, 2pi/n, ...), mas a heroina continua onde terminou a fase
## anterior (e um reinicio a devolve para la, D-037). Kitando, ela termina perto do anel:
## um inimigo nasce colado nela e o golpe sai antes de qualquer reacao; como o reinicio
## repete exatamente o mesmo estado, a fase entra num laco de reinicios.
## Contrato: todo inimigo de uma fase nova (e do reinicio dela) nasce a pelo menos
## player.attack_range da heroina (ela sempre tem o primeiro tiro).
func _min_enemy_distance(m: Node) -> float:
	var p: Node3D = _player(m)
	var best: float = INF
	for e: Variant in _enemies(m):
		var n: Node3D = e as Node3D
		best = minf(best, Vector2(n.global_position.x - p.global_position.x, n.global_position.z - p.global_position.z).length())
	return best


func test_bug1_fase_2_nao_nasce_inimigo_colado_na_heroina_jogando_de_verdade() -> void:
	# Ela mata o inimigo da fase 1 (clique direito real) parada em (6.5, 0, 0), perto do
	# ponto onde a fase 2 cria um inimigo, (8, 0, 0).
	var m: Node = _mode({"elo": "bronze", "player_pos": [6.5, 0, 0], "enemies": [[3, 0, 3]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	await wait_physics_frames(3)
	var e: Node3D = _first_enemy(m)
	if e == null:
		fail_test("fase 1 sem inimigo")
		return
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var ok: bool = await _wait_for(func() -> bool: return _phase2_ready(m), 10.0)
	assert_true(ok, "a fase 2 deveria comecar")
	if not ok:
		return
	var rng: float = num(p, "attack_range")
	var d: float = _min_enemy_distance(m)
	assert_gte(d, rng - 0.01, "Bug 1: inimigo da fase 2 nasceu a %.1f m da heroina (minimo: alcance dela, %.1f m)" % [d, rng])


func test_bug1_inicio_de_fase_perto_do_anel_nao_toma_acerto_imediato() -> void:
	# Fase 2 comecando com a heroina onde o kite costuma terminar (perto do anel de spawn).
	var m: Node = _mode({"elo": "bronze", "phase": 2, "player_pos": [7, 0, 0]})
	if m == null:
		return
	var p: Node3D = _player(m)
	var run: Object = m.call(&"get_run") as Object
	await wait_physics_frames(2)
	var rng: float = num(p, "attack_range")
	var d: float = _min_enemy_distance(m)
	assert_gte(d, rng - 0.01, "Bug 1: inimigo nasceu a %.1f m da heroina (minimo %.1f m)" % [d, rng])
	# Tempo de reacao humano: parada, ela nao pode ser acertada no primeiro 1 s da fase.
	await _wait_for(func() -> bool: return false, 1.0)
	assert_eq(int(run.get("hits_taken")), 0, "Bug 1: acerto inevitavel logo no inicio da fase (reinicio em laco)")


# --- Bug 2: R trava o jogo ----------------------------------------------------------

## O efeito do R roda em tempo de jogo: ativo logo depois da tecla e dura r_duration.
func test_bug2_r_bonus_ativo_logo_apos_a_tecla_e_dura_r_duration_em_tempo_de_jogo() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	if not need_method(p, "attack_damage") or not need_prop(p, "kit"):
		return
	await wait_physics_frames(3)
	var base: float = float(p.call(&"attack_damage"))
	var kit: Resource = p.get("kit") as Resource
	var bonus: float = num(kit, "r_bonus_ad")
	var dur: float = num(kit, "r_duration")
	var t0: int = Time.get_ticks_usec()
	await _key(KEY_R)
	var cast_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	assert_almost_eq(float(p.call(&"attack_damage")), base + bonus, 0.001, "R ativo logo depois da tecla")
	assert_lt(cast_ms, 100.0, "o frame do R nao pode travar (headless, sem render): %.1f ms" % cast_ms)
	var f0: int = Engine.get_physics_frames()
	await _wait_for(func() -> bool: return float(p.call(&"attack_damage")) <= base + 0.001, dur + 2.0)
	var lasted: float = float(Engine.get_physics_frames() - f0) / TPS
	assert_almost_eq(lasted, dur, 0.1, "R dura r_duration em tempo de jogo (fisica)")


## R sozinho nao mexe no estado de render do modelo (nada para compilar no cast).
func test_bug2_r_nao_muda_materiais_nem_transparencia_do_modelo() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	await wait_physics_frames(3)
	var before: Array = _render_state(p)
	assert_gt(before.size(), 0, "o modelo da heroina deveria ter malhas")
	await _key(KEY_R)
	await wait_physics_frames(3)
	assert_eq(_render_state(p), before, "R nao deveria trocar material/transparencia do modelo")


## Contrato: a invisibilidade (Q durante o R) usa variantes de material criadas e
## pre-aquecidas no _ready (Player.get_prewarmed_materials()), nunca a propriedade
## GeometryInstance3D.transparency (que troca o pipeline e compila shader no 1o uso).
func test_bug2_invisibilidade_usa_materiais_preaquecidos_no_ready() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	if not need_method(p, "get_prewarmed_materials"):
		return
	await wait_physics_frames(3)
	var pre: Array = p.call(&"get_prewarmed_materials") as Array
	assert_gt(pre.size(), 0, "os materiais de invisibilidade ja existem antes de qualquer cast")
	var any_transparent: bool = false
	for mat: Variant in pre:
		var bm: BaseMaterial3D = mat as BaseMaterial3D
		if bm != null and bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			any_transparent = true
	assert_true(any_transparent, "pelo menos um material pre-aquecido e transparente (visual da invisibilidade)")
	await _key(KEY_R)
	await wait_physics_frames(2)
	p.call(&"cast_q", p.global_position + Vector3(-3, 0, 0))
	await wait_physics_frames(2)
	assert_true(bool(p.call(&"is_stealthed")), "Q durante o R deixa invisivel")
	var used_prewarmed: int = 0
	for g: GeometryInstance3D in _model_geometry(p):
		assert_eq(g.transparency, 0.0, "invisibilidade nao pode usar GeometryInstance3D.transparency (%s)" % g.name)
		var mats: Array = [g.material_override]
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				mats.append(mi.get_surface_override_material(s))
		for mat: Variant in mats:
			if mat == null:
				continue
			if pre.has(mat):
				used_prewarmed += 1
	assert_gt(used_prewarmed, 0, "invisivel, o modelo deveria usar os materiais pre-aquecidos")


# --- Bug 3: ataque basico sem projetil -------------------------------------------

func _projectile_mode() -> Node:
	return _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[5, 0, 0]], "enemies_passive": true})


func _need_speed(p: Node) -> float:
	if not need_prop(p, "kit"):
		return NAN
	var kit: Resource = p.get("kit") as Resource
	if kit == null or not need_prop(kit, SPEED_PROP):
		return NAN
	var s: float = float(kit.get(SPEED_PROP))
	assert_gt(s, 0.0, "kit_jogavel.tres: %s > 0" % SPEED_PROP)
	return s


func test_bug3_contrato_velocidade_do_projetil_vem_dos_dados() -> void:
	var m: Node = _projectile_mode()
	if m == null:
		return
	var s: float = _need_speed(_player(m))
	if is_nan(s):
		return
	# Projeteis visiveis, mas mais rapidos que a heroina andando.
	assert_gt(s, num(_player(m), "move_speed"), "o projetil e mais rapido que a heroina")


func test_bug3_ataque_cria_projetil_visivel_que_sai_da_heroina() -> void:
	var m: Node = _projectile_mode()
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _first_enemy(m)
	await wait_physics_frames(3)
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var ok: bool = await _wait_for(func() -> bool: return not _active_projectiles(m).is_empty(), 2.0)
	assert_not_null(m.get_node_or_null(PROJECTILES), "contrato: falta o no %s (filho do modo)" % PROJECTILES)
	assert_true(ok, "Bug 3: o ataque basico deveria criar um projetil visivel")
	if not ok:
		return
	var pr: Node3D = _active_projectiles(m)[0]
	assert_true(_has_visible_geometry(pr), "o projetil precisa de uma malha visivel")
	var d_hero: float = Vector2(pr.global_position.x - p.global_position.x, pr.global_position.z - p.global_position.z).length()
	assert_lt(d_hero, 1.5, "o projetil nasce na heroina")


func test_bug3_dano_e_attack_landed_so_na_chegada() -> void:
	var m: Node = _projectile_mode()
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _first_enemy(m)
	var speed: float = _need_speed(p)
	if is_nan(speed):
		return
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	var hits: Array[float] = _record(e)
	var landed: Array[int] = [0]
	p.connect(&"attack_landed", func(_t: Variant) -> void: landed[0] += 1)
	await wait_physics_frames(3)
	Log.clear_buffer()
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var spawned: bool = await _wait_for(func() -> bool: return not _active_projectiles(m).is_empty(), 2.0)
	assert_true(spawned, "Bug 3: falta o projetil do ataque basico")
	if not spawned:
		return
	var pr: Node3D = _active_projectiles(m)[0]
	var dist: float = Vector2(e.global_position.x - pr.global_position.x, e.global_position.z - pr.global_position.z).length()
	assert_eq(hits.size(), 0, "o dano nao sai no disparo, so na chegada")
	assert_eq(landed[0], 0, "attack_landed so na chegada")
	assert_eq(Log.find("combat", "player_attack_landed").size(), 0, "log combat/player_attack_landed so na chegada")
	var f0: int = Engine.get_physics_frames()
	var start_pos: Vector3 = pr.global_position
	await wait_physics_frames(2)
	if is_instance_valid(pr) and pr.is_visible_in_tree() and hits.is_empty():
		var d_now: float = Vector2(e.global_position.x - pr.global_position.x, e.global_position.z - pr.global_position.z).length()
		assert_lt(d_now, dist, "o projetil anda em direcao ao alvo")
		assert_ne(pr.global_position, start_pos)
	await _wait_for(func() -> bool: return hits.size() >= 1, 3.0)
	assert_eq(hits.size(), 1, "o projetil acerta uma vez")
	var travel: float = float(Engine.get_physics_frames() - f0) / TPS
	var expected: float = dist / speed
	assert_between(travel, expected * 0.5 - 0.05, expected * 1.5 + 0.1, "tempo de voo ~ distancia / %s (%.2f s esperado, %.2f s medido)" % [SPEED_PROP, expected, travel])
	assert_eq(landed[0], 1, "attack_landed na chegada")
	assert_eq(Log.find("combat", "player_attack_landed").size(), 1, "log combat/player_attack_landed na chegada")


## Ataque basico nao erra (como no LoL): o projetil persegue o alvo que se moveu.
func test_bug3_projetil_persegue_o_alvo_que_se_move() -> void:
	var m: Node = _projectile_mode()
	if m == null:
		return
	var e: Node3D = _first_enemy(m)
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	var hits: Array[float] = _record(e)
	await wait_physics_frames(3)
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var spawned: bool = await _wait_for(func() -> bool: return not _active_projectiles(m).is_empty(), 2.0)
	assert_true(spawned, "Bug 3: falta o projetil do ataque basico")
	if not spawned:
		return
	# Para o ataque seguinte e tira o alvo do lugar com o projetil no ar.
	await _click(m, Vector3(-1, 0, 0), MOUSE_BUTTON_RIGHT)
	e.global_position += Vector3(0, 0, 2.5)
	await _wait_for(func() -> bool: return hits.size() >= 1, 3.0)
	assert_eq(hits.size(), 1, "o projetil persegue o alvo e acerta mesmo que ele se mova")
	await wait_physics_frames(3)
	assert_eq(_active_projectiles(m).size(), 0, "depois de acertar, o projetil some")


## Se o alvo morre antes do projetil chegar, o projetil some sem dano nem erro.
func test_bug3_projetil_some_se_o_alvo_morre_antes() -> void:
	var m: Node = _projectile_mode()
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _first_enemy(m)
	var landed: Array[int] = [0]
	p.connect(&"attack_landed", func(_t: Variant) -> void: landed[0] += 1)
	await wait_physics_frames(3)
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var spawned: bool = await _wait_for(func() -> bool: return not _active_projectiles(m).is_empty(), 2.0)
	assert_true(spawned, "Bug 3: falta o projetil do ataque basico")
	if not spawned:
		return
	await _click(m, Vector3(-1, 0, 0), MOUSE_BUTTON_RIGHT)
	e.call(&"take_damage", 1.0e6, false)
	await wait_physics_frames(10)
	assert_eq(_active_projectiles(m).size(), 0, "alvo morto: o projetil some")
	assert_eq(landed[0], 0, "alvo morto antes: o projetil nao conta acerto")


## Um projetil por ataque basico.
func test_bug3_um_projetil_por_ataque() -> void:
	var m: Node = _projectile_mode()
	if m == null:
		return
	var e: Node3D = _first_enemy(m)
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	var hits: Array[float] = _record(e)
	await wait_physics_frames(3)
	var root: Node = m.get_node_or_null(PROJECTILES)
	assert_not_null(root, "contrato: falta o no %s (filho do modo)" % PROJECTILES)
	if root == null:
		return
	var shots: Array[int] = [0]
	var was_active: Dictionary = {}
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var f0: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - f0 < int(3.0 * TPS):
		for c: Node in root.get_children():
			var n: Node3D = c as Node3D
			var active: bool = n != null and n.is_visible_in_tree()
			if active and not bool(was_active.get(c.get_instance_id(), false)):
				shots[0] += 1
			was_active[c.get_instance_id()] = active
		await wait_physics_frames(1)
	await _click(m, Vector3(-1, 0, 0), MOUSE_BUTTON_RIGHT)
	await wait_physics_frames(30)
	assert_gte(hits.size(), 2, "em 3 s saem varios ataques")
	assert_eq(shots[0], hits.size(), "um projetil por ataque basico (%d projeteis, %d acertos)" % [shots[0], hits.size()])


# --- Bug 3 (extensao): efeitos visiveis das habilidades ---------------------------------
## Contrato: projeteis do jogador em <modo>/PlayerProjectiles; efeitos em <modo>/Effects,
## com nomes que comecam por "RBuff", "FlashFx" e "HealFx". Testa presenca, trajeto e
## tempo, nao a arte.

const EFFECTS: String = "Effects"
const E_SPEED_PROP: String = "e_projectile_speed"


func _effects(m: Node, prefix: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var root: Node = m.get_node_or_null(EFFECTS)
	if root == null:
		return out
	for c: Node in root.get_children():
		var n: Node3D = c as Node3D
		if n != null and str(n.name).begins_with(prefix) and n.is_visible_in_tree() and _has_visible_geometry(n):
			out.append(n)
	return out


## Tamanho visual (diagonal da AABB em escala global) da maior malha visivel de `n`.
func _visual_size(n: Node) -> float:
	var best: float = 0.0
	var all: Array[Node] = [n]
	all.append_array(n.find_children("*", "GeometryInstance3D", true, false))
	for c: Node in all:
		var g: GeometryInstance3D = c as GeometryInstance3D
		if g == null or not g.is_visible_in_tree():
			continue
		best = maxf(best, (g.get_aabb().size * g.global_basis.get_scale()).length())
	return best


func _ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_bug3_ataque_fortalecido_pelo_q_tem_projetil_maior() -> void:
	var m: Node = _projectile_mode()
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _first_enemy(m)
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	await wait_physics_frames(3)
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	var ok: bool = await _wait_for(func() -> bool: return not _active_projectiles(m).is_empty(), 2.0)
	assert_true(ok, "Bug 3: falta o projetil do ataque basico")
	if not ok:
		return
	var normal: float = _visual_size(_active_projectiles(m)[0])
	await _key(KEY_S)
	await _wait_for(func() -> bool: return _active_projectiles(m).is_empty(), 2.0)
	p.call(&"cast_q", Vector3(5, 0, 0))
	await _wait_for(func() -> bool: return not bool(p.call(&"is_dashing")), 1.0)
	await _wait_for(func() -> bool: return false, 1.0)  # recarga do ataque basico
	assert_true(bool(p.call(&"has_empowered_attack")), "pre-condicao: Q fortaleceu o proximo ataque")
	await _click(m, e.global_position, MOUSE_BUTTON_RIGHT)
	ok = await _wait_for(func() -> bool: return not _active_projectiles(m).is_empty(), 2.0)
	assert_true(ok, "o ataque fortalecido tambem dispara projetil")
	if not ok:
		return
	var strong: float = _visual_size(_active_projectiles(m)[0])
	assert_gt(strong, normal * 1.2, "projetil do ataque fortalecido pelo Q e maior/distinto (%.2f vs %.2f)" % [strong, normal])


func test_bug3_e_dispara_projetil_e_empurra_na_chegada() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[3, 0, 0]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	var e: Node3D = _first_enemy(m)
	if not need_prop(p, "kit"):
		return
	var kit: Resource = p.get("kit") as Resource
	if not need_prop(kit, E_SPEED_PROP):
		return
	var speed: float = float(kit.get(E_SPEED_PROP))
	# Rapido o bastante para os testes travados do kit/combos (empurrao em ~0.5 s a 2 m).
	assert_gte(speed, 15.0, "kit_jogavel.tres: %s >= 15 m/s" % E_SPEED_PROP)
	await wait_physics_frames(3)
	var start: Vector3 = e.global_position
	p.call(&"cast_e", e)
	var ok: bool = await _wait_for(func() -> bool: return not _active_projectiles(m).is_empty(), 0.2)
	assert_true(ok, "Bug 3: E dispara um projetil visivel (Lanca da Mare)")
	if not ok:
		return
	var pr: Node3D = _active_projectiles(m)[0]
	assert_lt(_ground_dist(pr.global_position, p.global_position), 1.5, "o projetil do E sai da heroina")
	assert_almost_eq(e.global_position.distance_to(start), 0.0, 0.01, "o empurrao so acontece na chegada do projetil")
	assert_false(bool(e.call(&"is_knocked_back")), "o empurrao so acontece na chegada do projetil")
	var f0: int = Engine.get_physics_frames()
	await _wait_for(func() -> bool: return bool(e.call(&"is_knocked_back")) or e.global_position.distance_to(start) > 0.05, 2.0)
	var t: float = float(Engine.get_physics_frames() - f0) / TPS
	var expected: float = _ground_dist(start, p.global_position) / speed
	assert_between(t, expected * 0.5 - 0.05, expected * 1.5 + 0.1, "empurrao na chegada: ~distancia / %s (%.2f s esperado, %.2f s medido)" % [E_SPEED_PROP, expected, t])
	await wait_seconds(0.6)
	assert_almost_eq(e.global_position.distance_to(start), num(kit, "e_knockback_distance"), 0.3, "o empurrao continua com a distancia do kit")


func test_bug3_r_mostra_efeito_na_heroina_enquanto_ativo() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	await wait_physics_frames(3)
	assert_eq(_effects(m, "RBuff").size(), 0, "sem R, sem efeito")
	await _key(KEY_R)
	await wait_physics_frames(2)
	var fx: Array[Node3D] = _effects(m, "RBuff")
	assert_eq(fx.size(), 1, "Bug 3: R ativo mostra um efeito visivel em %s/RBuff*" % EFFECTS)
	if fx.is_empty():
		return
	p.call(&"command_move", Vector3(3, 0, 0))
	await _wait_for(func() -> bool: return _ground_dist(p.global_position, Vector3(3, 0, 0)) < 0.1, 2.0)
	assert_lt(_ground_dist(fx[0].global_position, p.global_position), 0.6, "o efeito do R acompanha a heroina")
	var dur: float = num(p.get("kit") as Resource, "r_duration")
	await _wait_for(func() -> bool: return _effects(m, "RBuff").is_empty(), dur + 1.0)
	assert_eq(_effects(m, "RBuff").size(), 0, "o efeito some quando o R acaba")
	assert_false(float(p.call(&"attack_damage")) > num(p, "base_attack_damage") + 0.001, "R acabou")


func _short_effect(m: Node, prefix: String, cast: Callable) -> void:
	await wait_physics_frames(3)
	cast.call()
	var shown: bool = await _wait_for(func() -> bool: return not _effects(m, prefix).is_empty(), 0.1)
	assert_true(shown, "Bug 3: falta efeito visivel %s/%s* logo depois do feitico" % [EFFECTS, prefix])
	if not shown:
		return
	var f0: int = Engine.get_physics_frames()
	await _wait_for(func() -> bool: return _effects(m, prefix).is_empty(), 3.0)
	var t: float = float(Engine.get_physics_frames() - f0) / TPS
	assert_between(t, 0.1, 1.5, "o efeito %s fica visivel por um instante (%.2f s)" % [prefix, t])


func test_bug3_flash_mostra_efeito_curto() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	await _short_effect(m, "FlashFx", func() -> void: p.call(&"cast_flash", Vector3(3, 0, 0)))


func test_bug3_curar_mostra_efeito_curto() -> void:
	var m: Node = _mode({"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	var p: Node3D = _player(m)
	await _short_effect(m, "HealFx", func() -> void: p.call(&"cast_heal"))
