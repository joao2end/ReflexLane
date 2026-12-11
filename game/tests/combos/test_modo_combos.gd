extends "res://tests/_support/contract_test.gd"
## D-049: modo Combos. Cada exercicio pede um combo que precisa ser executado
## dentro de uma janela de tempo; a nota vem da taxa de acerto e do tempo de execucao.
##   e_flash     E + Flash: jogar o alvo na parede usando o Flash para se reposicionar
##   q_w         Q e depois 3 acertos seguidos no mesmo alvo (procura a passiva inata Ressaca, D-069)
##   r_q_ataque  R, depois Q (invisivel), depois ataque basico invisivel
## D-008: sessao de no maximo 5 min. D-047: resultado, menu, Esc. D-021: log.
## O jogador e dirigido pelos metodos publicos (cast_*/command_attack), com alvo passivo
## e parede de teste (StaticBody3D na camada 2, como em tests/kit/test_kit_jogavel.gd).
## Contrato: tests/CONTRATO_modo_combos.md.

const SCENE: String = "res://src/modes/combos/combos_mode.tscn"
const DATA: String = "res://data/combos.tres"
const KIT: String = "res://data/kit_jogavel.tres"
const MATCH_RESULT: String = "res://src/core/match_result.gd"
const ELO_SCORE: String = "res://src/core/elo_score.gd"
const RESULT: String = "res://src/ui/resultado.tscn"
const FLOW: String = "res://src/ui/flow.gd"
const MENU: String = "res://src/ui/menu.tscn"
const WALL_LAYER: int = 2
const IDS: PackedStringArray = ["e_flash", "q_w", "r_q_ataque"]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_target", "get_walls", "get_exercise", "get_window_seconds", "get_elo",
	"get_attempts", "get_successes", "get_avg_seconds", "get_attempt_state", "get_clock",
	"get_result", "get_result_screen", "back_to_menu",
]
const PLAYER_METHODS: PackedStringArray = [
	"cast_q", "cast_e", "cast_r", "cast_flash", "command_attack", "cooldown_remaining", "is_stealthed",
]
const ELO_NAMES: Dictionary = {
	"ferro": "Ferro", "bronze": "Bronze", "prata": "Prata", "ouro": "Ouro",
	"platina": "Platina", "esmeralda": "Esmeralda", "diamante": "Diamante",
	"mestre": "Mestre", "grao_mestre": "Grão-Mestre", "desafiante": "Desafiante",
}

## Geometria do e_flash nos testes: o E direto (do jogador em P0) empurra o alvo em +x,
## paralelo a parede; depois do Flash para FLASH_SPOT o E empurra em +z, contra a parede.
const P0: Vector3 = Vector3(0, 0, 0)
const T0: Vector3 = Vector3(3, 0, 0)
const WALL_POS: Vector3 = Vector3(3, 1, 1.0)
const WALL_SIZE: Vector3 = Vector3(10, 3, 0.5)
const FLASH_SPOT: Vector3 = Vector3(3, 0, -2.5)
## Alvo dos exercicios de ataque (dentro do alcance do jogador em todos os elos).
const T_ATTACK: Vector3 = Vector3(2, 0, 0)


# --- helpers -----------------------------------------------------------------

func _v(a: Vector3) -> Array:
	return [a.x, a.y, a.z]


## Modo combos com auto_navigate = false (nunca troca a cena atual do GUT).
func _mode(exercise: String, extra: Dictionary = {}) -> Node:
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_prop(root, "auto_navigate") or not need_method(root, "scenario_setup"):
		root.free()
		return null
	root.set("auto_navigate", false)
	var cfg: Dictionary = {"elo": "ouro", "exercise": exercise}
	cfg.merge(extra, true)
	root.call(&"scenario_setup", cfg)
	add_child_autofree(root)
	for meth: String in MODE_METHODS:
		if not need_method(root, meth):
			return null
	if _player(root) == null or _target(root) == null:
		return null
	return root


## e_flash sem as paredes do modo e com a parede de teste.
func _mode_e_flash(attempts: int = 3) -> Node:
	var m: Node = _mode("e_flash", {"player_pos": _v(P0), "target_pos": _v(T0), "walls": [], "attempts": attempts})
	if m == null:
		return null
	_add_wall(m, WALL_POS, WALL_SIZE)
	return m


func _mode_attack(exercise: String, attempts: int = 3) -> Node:
	return _mode(exercise, {"player_pos": _v(P0), "target_pos": _v(T_ATTACK), "walls": [], "attempts": attempts})


func _player(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in PLAYER_METHODS:
		if not need_method(p, meth):
			return null
	return p


func _target(m: Node) -> Node3D:
	var t: Node3D = m.call(&"get_target") as Node3D
	if not need_method(t, "is_stunned"):
		return null
	t.set("max_hp", 1.0e6)
	t.set("hp", 1.0e6)
	return t


func _add_wall(m: Node, pos: Vector3, size: Vector3) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	wall.collision_layer = WALL_LAYER
	wall.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	m.add_child(wall)
	wall.global_position = pos
	return wall


func _kit(field: String) -> float:
	if not ResourceLoader.exists(KIT):
		fail_test("contrato: falta %s" % KIT)
		return NAN
	return num(load(KIT), field)


func _attempts(m: Node) -> int:
	return int(m.call(&"get_attempts"))


func _successes(m: Node) -> int:
	return int(m.call(&"get_successes"))


func _state(m: Node) -> String:
	return str(m.call(&"get_attempt_state"))


func _window(m: Node) -> float:
	return float(m.call(&"get_window_seconds"))


func _wait_attempts(m: Node, n: int, timeout: float) -> void:
	await wait_until(func() -> bool: return _attempts(m) >= n, timeout)


func _wait_state(m: Node, state: String, timeout: float) -> void:
	await wait_until(func() -> bool: return _state(m) == state, timeout)


func _pause_seconds() -> float:
	if not ResourceLoader.exists(DATA):
		return 2.0
	var d: Resource = load(DATA)
	return float(d.get("pause_seconds")) if "pause_seconds" in d else 2.0


## Razoes de combo/fail no log, em ordem.
func _fail_reasons() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in Log.find("combo", "fail"):
		out.append(str((e.get("data", {}) as Dictionary).get("reason", "")))
	return out


func _success_seconds() -> Array[float]:
	var out: Array[float] = []
	for e: Dictionary in Log.find("combo", "success"):
		out.append(float((e.get("data", {}) as Dictionary).get("seconds", -1.0)))
	return out


## Uma tentativa terminou em falha com a razao dada (e so uma).
func _assert_one_fail(m: Node, reason: String, msg: String) -> void:
	assert_eq(_attempts(m), 1, "%s: a tentativa terminou" % msg)
	assert_eq(_successes(m), 0, "%s: nao e sucesso" % msg)
	var reasons: Array[String] = _fail_reasons()
	assert_eq(reasons.size(), 1, "%s: um log combo/fail (veio %s)" % [msg, reasons])
	if reasons.size() == 1:
		assert_eq(reasons[0], reason, "%s: razao da falha" % msg)
	assert_eq(Log.find("combo", "success").size(), 0, "%s: sem combo/success" % msg)


func _assert_one_success(m: Node, msg: String) -> void:
	assert_eq(_successes(m), 1, "%s: sucesso contado" % msg)
	assert_eq(_attempts(m), 1, "%s: uma tentativa" % msg)
	assert_eq(Log.find("combo", "fail").size(), 0, "%s: sem combo/fail (veio %s)" % [msg, _fail_reasons()])
	var secs: Array[float] = _success_seconds()
	assert_eq(secs.size(), 1, "%s: um log combo/success" % msg)
	if secs.size() == 1:
		assert_gt(secs[0], 0.0, "%s: tempo de execucao > 0" % msg)
		assert_lte(secs[0], _window(m) + 0.05, "%s: dentro da janela" % msg)
		assert_almost_eq(float(m.call(&"get_avg_seconds")), secs[0], 0.05, "%s: media = unico sucesso" % msg)


func _collect_text(n: Node, out: Array[String]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return
	if n is Label:
		out.append((n as Label).text)
	elif n is RichTextLabel:
		out.append((n as RichTextLabel).get_parsed_text())
	elif n is Button:
		out.append((n as Button).text)
	for c: Node in n.get_children():
		_collect_text(c, out)


func _text(n: Node) -> String:
	var parts: Array[String] = []
	_collect_text(n, parts)
	return "\n".join(parts)


func _collect_buttons(n: Node, out: Array[Button]) -> void:
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_collect_buttons(c, out)


func _press(root: Node, text: String) -> bool:
	var all: Array[Button] = []
	_collect_buttons(root, all)
	for b: Button in all:
		if b.text.strip_edges().to_lower() == text.to_lower():
			b.pressed.emit()
			return true
	fail_test("contrato: falta o botao \"%s\" em %s" % [text, root])
	return false


func _capture(n: Node) -> Array[Node]:
	var got: Array[Node] = []
	if not n.has_signal(&"scene_requested"):
		fail_test("contrato: %s nao tem o sinal scene_requested" % n)
		return got
	n.connect(&"scene_requested", func(next: Node) -> void: got.append(next))
	return got


func _adopt(nodes: Array[Node]) -> void:
	for n: Node in nodes:
		if n != null and is_instance_valid(n) and not n.is_inside_tree():
			autofree(n)


func _combos_result(elo: String, ex: String, attempts: int, successes: int, avg: float, secs: float) -> Dictionary:
	var mr: GDScript = need_script(MATCH_RESULT)
	if mr == null:
		return {}
	for meth: Dictionary in mr.get_script_method_list():
		if str(meth.get("name")) == "combos":
			return mr.call(&"combos", elo, ex, attempts, successes, avg, secs) as Dictionary
	fail_test("contrato: MatchResult nao tem combos(elo, exercise, attempts, successes, avg_seconds, seconds)")
	return {}


func _rate_combos(hit_rate: float, avg: float) -> String:
	var s: GDScript = need_script(ELO_SCORE)
	if s == null:
		return ""
	for meth: Dictionary in s.get_script_method_list():
		if str(meth.get("name")) == "rate_combos":
			return str(s.call(&"rate_combos", hit_rate, avg))
	fail_test("contrato: EloScore nao tem rate_combos(hit_rate, avg_seconds)")
	return ""


func _screen_ok(m: Node, r: Dictionary) -> void:
	var s: Node = m.call(&"get_result_screen") as Node
	assert_not_null(s, "ao fim da sessao a tela de resultado aparece")
	if s == null:
		return
	assert_eq(s.scene_file_path, RESULT)
	assert_true(s.is_inside_tree() and m.is_ancestor_of(s), "a tela fica dentro do modo, na arvore")
	if s is CanvasItem:
		assert_true((s as CanvasItem).is_visible_in_tree(), "a tela esta visivel")
	if need_method(s, "get_rating"):
		assert_eq(str(s.call(&"get_rating")), str(r.get("rating")))
	if need_prop(s, "auto_navigate"):
		assert_false(bool(s.get("auto_navigate")), "a tela herda auto_navigate do modo")


# --- dados -------------------------------------------------------------------

func test_janelas_vivem_em_dados() -> void:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta %s" % DATA)
		return
	var d: Resource = load(DATA)
	if not need_prop(d, "exercises") or not need_prop(d, "attempts_per_session") or not need_prop(d, "pause_seconds"):
		return
	assert_gt(int(d.get("attempts_per_session")), 0, "attempts_per_session > 0")
	assert_between(float(d.get("pause_seconds")), 0.0, 2.0, "pausa entre tentativas em [0, 2] s")
	var by_id: Dictionary = {}
	for ex: Variant in d.get("exercises") as Array:
		var r: Resource = ex as Resource
		if r == null or not need_prop(r, "id") or not need_prop(r, "window_seconds") or not need_prop(r, "display_name"):
			return
		by_id[str(r.get("id"))] = r
		assert_gt(float(r.get("window_seconds")), 0.0, "janela de %s > 0" % r.get("id"))
		assert_ne(str(r.get("display_name")).strip_edges(), "", "%s tem nome de exibicao" % r.get("id"))
	for id: String in IDS:
		assert_true(by_id.has(id), "D-049: falta o exercicio %s em %s" % [id, DATA])
	var first: Array = d.get("exercises") as Array
	if first.size() > 0:
		assert_eq(str((first[0] as Resource).get("id")), "e_flash", "o primeiro exercicio (padrao) e o e_flash")
	if by_id.has("r_q_ataque"):
		assert_gt(float((by_id["r_q_ataque"] as Resource).get("window_seconds")), _kit("q_dash_seconds"),
			"a janela do R+Q+ataque e maior que o rolamento")


func test_modo_usa_a_janela_dos_dados() -> void:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta %s" % DATA)
		return
	var d: Resource = load(DATA)
	if not need_prop(d, "exercises"):
		return
	for ex: Variant in d.get("exercises") as Array:
		var r: Resource = ex as Resource
		var m: Node = _mode(str(r.get("id")))
		if m == null:
			return
		assert_eq(str(m.call(&"get_exercise")), str(r.get("id")))
		assert_almost_eq(_window(m), float(r.get("window_seconds")), 0.001, "janela de %s vem dos dados" % r.get("id"))


func test_janela_do_q_w_cabe_tres_ataques() -> void:
	var m: Node = _mode_attack("q_w")
	if m == null:
		return
	var p: Node3D = _player(m)
	var cd: float = num(p, "attack_cooldown")
	assert_gte(_window(m), 2.0 * cd + 0.5, "3 ataques (2 recargas) precisam caber na janela")


# --- estado inicial ------------------------------------------------------------

func test_estado_inicial_de_cada_exercicio() -> void:
	for id: String in IDS:
		var m: Node = _mode(id)
		if m == null:
			return
		await wait_physics_frames(2)
		assert_eq(str(m.call(&"get_exercise")), id)
		assert_eq(str(m.call(&"get_elo")), "ouro")
		assert_eq(_attempts(m), 0, "%s: nenhuma tentativa no inicio" % id)
		assert_eq(_successes(m), 0)
		assert_eq(_state(m), "waiting", "%s: tentativa pronta, janela fechada" % id)
		assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado enquanto roda")
		assert_null(m.call(&"get_result_screen"), "sem tela enquanto roda")


func test_exercicio_desconhecido_usa_o_padrao() -> void:
	var m: Node = _mode("nao_existe")
	if m == null:
		return
	assert_eq(str(m.call(&"get_exercise")), "e_flash")


# --- e_flash -------------------------------------------------------------------

func test_e_flash_padrao_tem_parede_e_o_e_direto_nao_atordoa() -> void:
	var m: Node = _mode("e_flash", {"attempts": 3})
	if m == null:
		return
	var walls: Array = m.call(&"get_walls") as Array
	assert_gt(walls.size(), 0, "o exercicio e_flash cria uma parede")
	for w: Variant in walls:
		assert_true(w is CollisionObject3D and ((w as CollisionObject3D).collision_layer & WALL_LAYER) != 0,
			"parede na camada de colisao 2")
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_e", t)
	await _wait_attempts(m, 1, 2.0)
	assert_false(bool(t.call(&"is_stunned")), "sem Flash o E nao joga o alvo na parede")
	_assert_one_fail(m, "no_stun", "E direto no e_flash padrao")


func test_e_flash_sucesso() -> void:
	var m: Node = _mode_e_flash()
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	assert_eq(_state(m), "waiting")
	p.call(&"cast_flash", FLASH_SPOT)
	await wait_physics_frames(1)
	assert_eq(_state(m), "running", "o Flash (primeiro passo) abre a janela")
	assert_eq(Log.find("combo", "attempt_started").size(), 1, "log combo/attempt_started")
	p.call(&"cast_e", t)
	await wait_until(func() -> bool: return _successes(m) >= 1 or _attempts(m) >= 1, 2.0)
	assert_true(bool(t.call(&"is_stunned")), "o alvo bateu na parede")
	_assert_one_success(m, "Flash + E na parede")


func test_e_flash_ordem_errada_e_antes_do_flash() -> void:
	var m: Node = _mode_e_flash()
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_e", t)
	p.call(&"cast_flash", FLASH_SPOT)
	await _wait_attempts(m, 1, 2.0)
	await wait_physics_frames(3)
	_assert_one_fail(m, "no_stun", "E antes do Flash empurra para longe da parede")


func test_e_flash_fora_da_janela() -> void:
	var m: Node = _mode_e_flash()
	if m == null:
		return
	var p: Node3D = _player(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_flash", FLASH_SPOT)
	await wait_seconds(_window(m) + 0.4)
	_assert_one_fail(m, "timeout", "Flash sem E dentro da janela")


# --- q_w -----------------------------------------------------------------------

func test_q_w_sucesso() -> void:
	var m: Node = _mode_attack("q_w")
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	var hits: Array[float] = []
	if t.has_signal(&"damaged"):
		t.connect(&"damaged", func(amount: float, by_player: bool) -> void:
			if by_player:
				hits.append(amount))
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_physics_frames(1)
	assert_eq(_state(m), "running", "o Q abre a janela")
	await wait_seconds(0.35)
	p.call(&"command_attack", t)
	await wait_until(func() -> bool: return _attempts(m) >= 1, _window(m) + 1.0)
	assert_gte(hits.size(), 3, "3 acertos no alvo")
	_assert_one_success(m, "Q + 3 acertos")


func test_q_w_ataque_antes_do_q_e_ordem_errada() -> void:
	var m: Node = _mode_attack("q_w")
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"command_attack", t)
	await _wait_attempts(m, 1, 3.0)
	_assert_one_fail(m, "wrong_order", "ataque antes do Q")


func test_q_w_fora_da_janela() -> void:
	var m: Node = _mode_attack("q_w")
	if m == null:
		return
	var p: Node3D = _player(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_seconds(_window(m) + 0.4)
	_assert_one_fail(m, "timeout", "Q sem ataques dentro da janela")


# --- r_q_ataque ------------------------------------------------------------------

func test_r_q_ataque_sucesso() -> void:
	var m: Node = _mode_attack("r_q_ataque")
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_r")
	await wait_physics_frames(1)
	assert_eq(_state(m), "running", "o R abre a janela")
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_seconds(0.3)
	assert_true(bool(p.call(&"is_stealthed")), "Q durante o R deixa invisivel (D-031)")
	p.call(&"command_attack", t)
	await _wait_attempts(m, 1, _window(m) + 1.0)
	_assert_one_success(m, "R + Q + ataque invisivel")


func test_r_q_ataque_q_antes_do_r_e_ordem_errada() -> void:
	var m: Node = _mode_attack("r_q_ataque")
	if m == null:
		return
	var p: Node3D = _player(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await _wait_attempts(m, 1, 2.0)
	_assert_one_fail(m, "wrong_order", "Q antes do R")


func test_r_q_ataque_ataque_antes_do_q_e_ordem_errada() -> void:
	var m: Node = _mode_attack("r_q_ataque")
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_r")
	await wait_physics_frames(1)
	p.call(&"command_attack", t)
	await _wait_attempts(m, 1, 3.0)
	_assert_one_fail(m, "wrong_order", "R e ataque sem o Q")


func test_r_q_ataque_sem_invisibilidade_falha() -> void:
	var m: Node = _mode_attack("r_q_ataque")
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_r")
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_seconds(_kit("r_stealth_seconds") + 0.3)
	assert_false(bool(p.call(&"is_stealthed")))
	p.call(&"command_attack", t)
	await _wait_attempts(m, 1, _window(m) + 1.0)
	assert_eq(_attempts(m), 1)
	assert_eq(_successes(m), 0, "ataque depois da invisibilidade nao completa o combo")
	var reasons: Array[String] = _fail_reasons()
	assert_eq(reasons.size(), 1)
	if reasons.size() == 1:
		assert_true(reasons[0] in ["no_stealth", "timeout"], "razao no_stealth (ou timeout se a janela ja acabou), veio %s" % reasons[0])


# --- tentativas --------------------------------------------------------------------

func test_proxima_tentativa_volta_ao_inicio() -> void:
	var m: Node = _mode("e_flash", {"player_pos": _v(P0), "target_pos": _v(T0), "walls": [], "attempts": 3})
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_flash", P0 + Vector3(0, 0, 1))
	await wait_physics_frames(1)
	p.call(&"cast_e", t)
	await _wait_attempts(m, 1, 2.0)
	assert_eq(_attempts(m), 1, "E sem parede encerra a tentativa")
	assert_ne(_state(m), "running")
	await _wait_state(m, "waiting", _pause_seconds() + 1.5)
	await wait_physics_frames(2)
	assert_eq(_state(m), "waiting", "depois da pausa a proxima tentativa fica pronta")
	assert_almost_eq(p.global_position.distance_to(P0), 0.0, 0.05, "jogador volta ao inicio")
	assert_almost_eq(t.global_position.distance_to(T0), 0.0, 0.05, "alvo volta ao inicio")
	assert_false(bool(t.call(&"is_stunned")))
	assert_eq(float(p.call(&"cooldown_remaining", "d")), 0.0, "recarga do Flash zerada")
	assert_eq(float(p.call(&"cooldown_remaining", "e")), 0.0, "recarga do E zerada")
	assert_eq(_attempts(m), 1, "a pausa nao conta tentativa")


func test_sessao_acaba_apos_as_tentativas_e_abre_resultado() -> void:
	var m: Node = _mode_attack("r_q_ataque", 2)
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	# tentativa 1: sucesso
	p.call(&"cast_r")
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_seconds(0.3)
	p.call(&"command_attack", t)
	await _wait_attempts(m, 1, _window(m) + 1.0)
	assert_eq(_successes(m), 1, "tentativa 1 deu certo")
	await _wait_state(m, "waiting", _pause_seconds() + 1.5)
	# tentativa 2: ordem errada
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await _wait_attempts(m, 2, 2.0)
	await wait_physics_frames(3)
	assert_eq(_attempts(m), 2)
	assert_eq(_state(m), "ended", "2 de 2 tentativas: sessao acabou")
	assert_eq(Log.find("match", "ended").size(), 1, "log match/ended uma vez")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "combos")
	assert_eq(str(r.get("elo_played")), "ouro")
	assert_eq(str(r.get("exercise")), "r_q_ataque")
	assert_eq(int(r.get("attempts", -1)), 2)
	assert_eq(int(r.get("successes", -1)), 1)
	assert_almost_eq(float(r.get("hit_rate", -1.0)), 0.5, 0.001)
	var avg: float = float(r.get("avg_seconds", -1.0))
	assert_gt(avg, 0.0, "tempo medio do sucesso")
	assert_lte(avg, _window(m) + 0.05)
	assert_eq(str(r.get("rating")), _rate_combos(0.5, avg), "D-049: nota pela taxa e pelo tempo")
	_screen_ok(m, r)
	# acoes depois do fim nao contam
	await wait_seconds(_pause_seconds() + 0.3)
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_physics_frames(3)
	assert_eq(_attempts(m), 2, "sessao encerrada nao conta mais tentativas")


func test_cinco_minutos_encerram_a_sessao() -> void:
	var m: Node = _mode_attack("q_w")
	if m == null:
		return
	Log.clear_buffer()
	await wait_physics_frames(3)
	var clock: Object = m.call(&"get_clock") as Object
	if not need_method(clock, "tick"):
		return
	clock.call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)
	assert_eq(_state(m), "ended", "D-008: 5 minutos encerram")
	assert_eq(_attempts(m), 0, "tentativa em espera nao conta")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(str(r.get("mode")), "combos")
	assert_eq(int(r.get("attempts", -1)), 0)
	assert_almost_eq(float(r.get("hit_rate", -1.0)), 0.0, 0.001)
	assert_almost_eq(float(r.get("seconds", -1.0)), Rules.MAX_MATCH_SECONDS, 1.5)
	assert_eq(str(r.get("rating")), "ferro", "nenhum acerto = ferro")
	_screen_ok(m, r)


func test_tentativa_em_andamento_no_fim_do_tempo_e_falha() -> void:
	var m: Node = _mode_attack("q_w")
	if m == null:
		return
	var p: Node3D = _player(m)
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_physics_frames(1)
	assert_eq(_state(m), "running")
	(m.call(&"get_clock") as Object).call(&"tick", Rules.MAX_MATCH_SECONDS)
	await wait_physics_frames(3)
	assert_eq(_state(m), "ended")
	_assert_one_fail(m, "timeout", "janela aberta no fim dos 5 min")


# --- MatchResult ---------------------------------------------------------------------

func test_match_result_combos() -> void:
	var r: Dictionary = _combos_result("ouro", "q_w", 10, 7, 1.8, 120.0)
	if r.is_empty():
		return
	assert_eq(str(r.get("mode")), "combos")
	assert_eq(str(r.get("elo_played")), "ouro")
	assert_eq(str(r.get("exercise")), "q_w")
	assert_eq(int(r.get("attempts", -1)), 10)
	assert_eq(int(r.get("successes", -1)), 7)
	assert_almost_eq(float(r.get("hit_rate", -1.0)), 0.7, 0.001)
	assert_almost_eq(float(r.get("avg_seconds", -1.0)), 1.8, 0.001)
	assert_almost_eq(float(r.get("seconds", -1.0)), 120.0, 0.001)
	assert_eq(str(r.get("rating")), _rate_combos(0.7, 1.8), "rating vem de EloScore.rate_combos")


func test_match_result_combos_sem_tentativas() -> void:
	var r: Dictionary = _combos_result("bronze", "e_flash", 0, 0, 0.0, 300.0)
	if r.is_empty():
		return
	assert_almost_eq(float(r.get("hit_rate", -1.0)), 0.0, 0.001, "0 tentativas = taxa 0 (sem divisao por zero)")
	assert_eq(str(r.get("rating")), "ferro")


# --- tela de resultado -------------------------------------------------------------

func _result_screen(r: Dictionary) -> Node:
	var packed: PackedScene = need_scene(RESULT)
	if packed == null:
		return null
	var s: Node = packed.instantiate()
	if not need_prop(s, "auto_navigate") or not need_method(s, "setup"):
		s.free()
		return null
	s.set("auto_navigate", false)
	s.call(&"setup", r)
	add_child_autofree(s)
	return s


func test_tela_mostra_elo_acertos_e_tempo_medio() -> void:
	var r: Dictionary = _combos_result("ouro", "q_w", 10, 7, 1.8, 120.0)
	if r.is_empty():
		return
	var s: Node = _result_screen(r)
	if s == null:
		return
	await wait_physics_frames(2)
	var txt: String = _text(s)
	var rating: String = str(r.get("rating"))
	assert_string_contains(txt, str(ELO_NAMES.get(rating, rating)), false)
	assert_string_contains(txt, "7/10", false)
	var re: RegEx = RegEx.new()
	re.compile("1[.,]8")
	assert_not_null(re.search(txt), "tempo medio com uma casa decimal (1.8 ou 1,8) em:\n%s" % txt)


func test_jogar_de_novo_mantem_modo_elo_e_exercicio() -> void:
	var r: Dictionary = _combos_result("mestre", "r_q_ataque", 4, 2, 1.1, 60.0)
	if r.is_empty():
		return
	var s: Node = _result_screen(r)
	if s == null:
		return
	var got: Array[Node] = _capture(s)
	await wait_physics_frames(1)
	if not _press(s, "Jogar de novo"):
		return
	await wait_physics_frames(1)
	assert_eq(got.size(), 1, "Jogar de novo pede uma cena")
	if got.size() >= 1 and got[0] != null:
		var next: Node = got[0]
		assert_eq(next.scene_file_path, SCENE, "volta ao modo combos")
		if need_method(next, "get_elo") and need_method(next, "get_exercise"):
			assert_eq(str(next.call(&"get_elo")), "mestre")
			assert_eq(str(next.call(&"get_exercise")), "r_q_ataque", "mesmo exercicio")
	_adopt(got)


# --- menu e Flow ----------------------------------------------------------------------

func test_flow_conhece_o_modo_combos() -> void:
	var flow: GDScript = need_script(FLOW)
	if flow == null:
		return
	var scenes: Dictionary = flow.get_script_constant_map().get("MODE_SCENES", {}) as Dictionary
	assert_eq(str(scenes.get("combos", "")), SCENE, "Flow.MODE_SCENES[combos]")
	var a: Node = flow.call(&"build_mode", "combos", "diamante") as Node
	assert_not_null(a, "build_mode(combos) devolveu null")
	if a != null:
		autofree(a)
		assert_eq(a.scene_file_path, SCENE)
		if need_method(a, "get_elo") and need_method(a, "get_exercise"):
			assert_eq(str(a.call(&"get_elo")), "diamante")
			assert_eq(str(a.call(&"get_exercise")), "e_flash", "exercicio padrao")
	var b: Node = flow.call(&"build_mode", "combos", "ouro", {"exercise": "q_w"}) as Node
	assert_not_null(b, "build_mode(combos, elo, extra) devolveu null")
	if b != null:
		autofree(b)
		if need_method(b, "get_exercise"):
			assert_eq(str(b.call(&"get_exercise")), "q_w", "extra passa o exercicio")


func test_menu_oferece_combos() -> void:
	var packed: PackedScene = need_scene(MENU)
	if packed == null:
		return
	var menu: Node = packed.instantiate()
	if not need_prop(menu, "auto_navigate"):
		menu.free()
		return
	menu.set("auto_navigate", false)
	add_child_autofree(menu)
	for meth: String in ["select_mode", "get_mode", "select_elo", "start"]:
		if not need_method(menu, meth):
			return
	await wait_physics_frames(1)
	if not _press(menu, "Combos"):
		return
	assert_eq(str(menu.call(&"get_mode")), "combos", "botao Combos seleciona o modo")
	menu.call(&"select_elo", "platina")
	var got: Array[Node] = _capture(menu)
	var started: Node = menu.call(&"start") as Node
	assert_not_null(started)
	if started != null:
		assert_eq(started.scene_file_path, SCENE)
		if need_method(started, "get_elo"):
			assert_eq(str(started.call(&"get_elo")), "platina")
		if not started.is_inside_tree() and not got.has(started):
			got.append(started)
	_adopt(got)


func test_back_to_menu() -> void:
	var m: Node = _mode("q_w")
	if m == null:
		return
	var got: Array[Node] = _capture(m)
	m.call(&"back_to_menu")
	await wait_physics_frames(1)
	assert_eq(got.size(), 1, "back_to_menu pede uma cena")
	if got.size() >= 1 and got[0] != null:
		assert_eq(got[0].scene_file_path, MENU)
	_adopt(got)


## D-069: o W virou o ativo Correnteza e os 3 acertos viraram passiva inata (sem tecla).
## Usar o W antes do Q nao abre, nao falha e nao estraga o "Q + 3 acertos".
func test_q_w_continua_valendo_com_a_correnteza_antes_do_q() -> void:
	var m: Node = _mode_attack("q_w")
	if m == null:
		return
	var p: Node3D = _player(m)
	var t: Node3D = _target(m)
	if p == null or t == null or not need_method(p, "cast_w"):
		return
	Log.clear_buffer()
	await wait_physics_frames(3)
	p.call(&"cast_w")
	await wait_physics_frames(3)
	assert_eq(_attempts(m), 0, "W sozinho nao abre nem encerra tentativa")
	assert_eq(Log.find("combo", "fail").size(), 0, "W antes do Q nao e falha (veio %s)" % [_fail_reasons()])
	p.call(&"cast_q", P0 + Vector3(0, 0, 1))
	await wait_physics_frames(1)
	assert_eq(_state(m), "running", "o Q abre a janela")
	await wait_seconds(0.35)
	p.call(&"command_attack", t)
	await wait_physics_frames(10)
	assert_gt(float(p.call(&"cooldown_remaining", "w")), 0.0, "W ainda em recarga (nao foi reusado)")
	await wait_until(func() -> bool: return _attempts(m) >= 1, _window(m) + 1.0)
	_assert_one_success(m, "Q + 3 acertos com W antes")
