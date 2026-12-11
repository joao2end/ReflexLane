extends "res://tests/_support/contract_test.gd"
## D-083: no Reflexo nao aparece nenhum indicador de alcance/limite da heroina (anel de alcance do
## ataque basico, anel do attack-move, anel/linha de alcance de Q/E/Flash), em nenhum momento: no
## inicio, andando, com A armado, depois de Q/W/E/D. Os avisos dos perigos continuam (D-064).
## O Kiting segue igual (guarda). Contrato: tests/CONTRATO_reflexo_sem_alcance.md.
##
## API exigida: Player.show_range_indicators (bool, padrao true). O modo decide: o Reflexo poe
## false, o Kiting deixa true. Com false, RangeMarker e AttackMoveIndicator (e qualquer indicador
## de alcance futuro) ficam escondidos mesmo com A armado e mesmo depois de configure(); com true
## tudo volta a seguir as regras de hoje (D-011/D-026 para o RangeMarker, D-039 para o A).

const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const PROP: String = "show_range_indicators"
const RANGE_MARKER: String = "RangeMarker"
const AM_INDICATOR: String = "AttackMoveIndicator"
## Nomes que marcam um indicador de alcance/mira da heroina (minusculas, busca por trecho).
const RANGE_WORDS: Array[String] = ["range", "alcance", "indicator", "indicador", "aimpreview", "mira"]
## Anel no chao com raio externo a partir disso (m) e indicador de alcance, nao efeito de habilidade
## (os aneis de R/Flash/F/W da HeroFx tem 0,55-0,75 m; o alcance do ataque e de varios metros).
const RANGE_RING_MIN: float = 1.5
const HAZARDS: Array[String] = ["skillshot", "dash", "circle"]


func _reflexo() -> Node:
	return spawn_mode(REFLEXO, {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off"})


func _kiting() -> Node:
	return spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})


## [modo, jogador] ou [] se faltar algo do contrato. `flag`: exige Player.show_range_indicators
## (os testes de comportamento nao exigem, para falhar pelo que aparece na tela).
func _setup(m: Node, flag: bool = false) -> Array:
	if m == null or not need_method(m, "get_player"):
		return []
	await wait_physics_frames(3)
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in ["is_attack_move_armed", "command_move", "cast_q", "cast_w", "cast_flash"]:
		if not need_method(p, meth):
			return []
	if flag and not need_prop(p, PROP):
		return []
	return [m, p]


func _shown(n: Node) -> bool:
	if n is CanvasItem:
		return (n as CanvasItem).is_visible_in_tree()
	if n is Node3D:
		return (n as Node3D).is_visible_in_tree()
	return false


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


## Nos dos perigos em andamento (e descendentes): avisos do Reflexo, fora da varredura.
func _hazard_nodes(m: Node) -> Dictionary:
	var out: Dictionary = {}
	if not m.has_method("get_active_skills"):
		return out
	for s: Variant in m.call(&"get_active_skills") as Array:
		var n: Node = s as Node
		if n != null:
			_mark(n, out)
	return out


func _mark(n: Node, out: Dictionary) -> void:
	out[n] = true
	for c: Node in n.get_children():
		_mark(c, out)


func _torus_outer(n: Node) -> float:
	var mi: MeshInstance3D = n as MeshInstance3D
	if mi == null:
		return 0.0
	var t: TorusMesh = mi.mesh as TorusMesh
	return t.outer_radius if t != null else 0.0


## Lista (para a mensagem) os indicadores de alcance da heroina visiveis agora:
## - todo no do modo com nome de indicador (RANGE_WORDS), fora dos perigos;
## - todo anel (TorusMesh) com raio >= RANGE_RING_MIN dentro do jogador ou dos efeitos dela.
func _visible_range_indicators(m: Node, p: Node) -> Array[String]:
	var skip: Dictionary = _hazard_nodes(m)
	var found: Array[String] = []
	_scan_names(m, skip, found)
	_scan_rings(p, found)
	for fx_name: String in ["Effects", "PlayerProjectiles"]:
		var fx: Node = m.find_child(fx_name, true, false)
		if fx != null:
			_scan_rings(fx, found)
	return found


func _scan_names(n: Node, skip: Dictionary, found: Array[String]) -> void:
	if skip.has(n):
		return
	var low: String = str(n.name).to_lower()
	for w: String in RANGE_WORDS:
		if low.contains(w) and _shown(n):
			found.append(str(n.get_path()))
			break
	for c: Node in n.get_children():
		_scan_names(c, skip, found)


func _scan_rings(n: Node, found: Array[String]) -> void:
	if _torus_outer(n) >= RANGE_RING_MIN and _shown(n):
		var path: String = str(n.get_path())
		if not found.has(path):
			found.append(path)
	for c: Node in n.get_children():
		_scan_rings(c, found)


func _assert_none(m: Node, p: Node, when: String) -> void:
	var found: Array[String] = _visible_range_indicators(m, p)
	assert_eq(found.size(), 0, "D-083 Reflexo (%s): indicador de alcance visivel: %s" % [when, ", ".join(found)])


# --- Reflexo: nunca aparece -------------------------------------------------------

func test_reflexo_desliga_a_flag_no_jogador() -> void:
	var s: Array = await _setup(_reflexo(), true)
	if s.is_empty():
		return
	assert_false(bool(s[1].get(PROP)), "D-083: o Reflexo poe Player.show_range_indicators = false")


func test_reflexo_sem_indicador_no_inicio() -> void:
	var s: Array = await _setup(_reflexo())
	if s.is_empty():
		return
	var mk: Node = s[1].get_node_or_null(RANGE_MARKER)
	assert_not_null(mk, "contrato: Player/RangeMarker continua existindo (o Kiting usa)")
	if mk != null:
		assert_false(_shown(mk), "D-083: sem anel de alcance do ataque basico no Reflexo (elo Ouro mostraria)")
	_assert_none(s[0], s[1], "inicio")


func test_reflexo_sem_indicador_andando() -> void:
	var s: Array = await _setup(_reflexo())
	if s.is_empty():
		return
	s[1].call(&"command_move", Vector3(4, 0, 2))
	await wait_physics_frames(10)
	_assert_none(s[0], s[1], "andando")
	await _click(s[0], Vector3(-3, 0, 1), MOUSE_BUTTON_RIGHT)
	await wait_physics_frames(5)
	_assert_none(s[0], s[1], "depois do clique direito")


func test_reflexo_a_armado_sem_indicador() -> void:
	var s: Array = await _setup(_reflexo())
	if s.is_empty():
		return
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(bool(s[1].call(&"is_attack_move_armed")), "sanidade: o A continua armando o attack-move (D-039)")
	var ind: Node = s[0].find_child(AM_INDICATOR, true, false)
	if ind != null:
		assert_false(_shown(ind), "D-083: com A armado no Reflexo o anel do attack-move nao aparece")
	_assert_none(s[0], s[1], "A armado")
	await _click(s[0], Vector3(2, 0, 0), MOUSE_BUTTON_LEFT)
	await wait_physics_frames(2)
	_assert_none(s[0], s[1], "depois do clique esquerdo do A")


func test_reflexo_sem_indicador_ao_usar_q_e_flash() -> void:
	var s: Array = await _setup(_reflexo())
	if s.is_empty():
		return
	for code: Key in [KEY_Q, KEY_E, KEY_D]:
		await _key(code)
		await wait_physics_frames(2)
		_assert_none(s[0], s[1], "tecla %s" % OS.get_keycode_string(code))
	s[1].call(&"cast_q", Vector3(3, 0, 0))
	await wait_physics_frames(2)
	_assert_none(s[0], s[1], "cast_q")
	s[1].call(&"cast_flash", Vector3(-3, 0, 1))
	await wait_physics_frames(2)
	_assert_none(s[0], s[1], "cast_flash")


func test_reflexo_sem_indicador_depois_do_w() -> void:
	var s: Array = await _setup(_reflexo())
	if s.is_empty():
		return
	await _key(KEY_W)
	await wait_physics_frames(2)
	_assert_none(s[0], s[1], "tecla W")
	s[1].call(&"cast_w")
	s[1].call(&"command_move", Vector3(-4, 0, -2))
	await wait_physics_frames(10)
	_assert_none(s[0], s[1], "W ativo andando")


## D-064: os avisos dos perigos continuam aparecendo, ao mesmo tempo sem indicador da heroina.
func test_reflexo_avisos_dos_perigos_continuam() -> void:
	var s: Array = await _setup(_reflexo())
	if s.is_empty():
		return
	if not need_method(s[0], "fire_skill") or not need_method(s[0], "get_active_skills"):
		return
	for type: String in HAZARDS:
		var id: int = int(s[0].call(&"fire_skill", type, Vector3(-8, 0, 3), Vector3(8, 0, 3)))
		assert_true(id >= 0, "%s: fire_skill aceito" % type)
	await wait_physics_frames(2)
	var active: Array = s[0].call(&"get_active_skills") as Array
	assert_eq(active.size(), HAZARDS.size(), "os 3 perigos estao em andamento")
	for n: Variant in active:
		var n3: Node3D = n as Node3D
		assert_not_null(n3, "perigo ativo e Node3D")
		if n3 != null:
			assert_true(n3.is_visible_in_tree(), "D-064: o aviso do perigo aparece no Reflexo")
	_assert_none(s[0], s[1], "com perigos na tela")


## configure() (reconfigurar o elo) nao pode religar o anel com a flag desligada.
func test_flag_desligada_resiste_ao_configure() -> void:
	var s: Array = await _setup(_kiting(), true)
	if s.is_empty():
		return
	s[1].set(PROP, false)
	var p: Resource = null
	for e: Variant in load("res://data/elos.tres").get("entries") as Array:
		var r: Resource = e as Resource
		if r != null and str(r.get("elo")) == "ouro":
			p = r
	assert_not_null(p, "sanidade: elo ouro em data/elos.tres")
	assert_true(bool(p.get("show_range_markers")) if p != null else false, "sanidade: Ouro mostra o marcador")
	if p != null and need_method(s[1], "configure"):
		s[1].call(&"configure", p)
	await wait_physics_frames(1)
	var mk: Node = s[1].get_node_or_null(RANGE_MARKER)
	assert_not_null(mk, "contrato: falta Player/RangeMarker")
	if mk != null:
		assert_false(_shown(mk), "show_range_indicators = false vale depois de configure()")


# --- Kiting: segue igual (guarda) -------------------------------------------------

func test_kiting_mantem_a_flag_ligada() -> void:
	var s: Array = await _setup(_kiting(), true)
	if s.is_empty():
		return
	assert_true(bool(s[1].get(PROP)), "D-083: o Kiting deixa show_range_indicators = true")


func test_kiting_mostra_alcance_e_a_como_hoje() -> void:
	var s: Array = await _setup(_kiting())
	if s.is_empty():
		return
	var mk: Node = s[1].get_node_or_null(RANGE_MARKER)
	assert_not_null(mk, "contrato: falta Player/RangeMarker")
	if mk == null:
		return
	assert_true(_shown(mk), "Kiting Ouro: anel de alcance visivel (D-011/D-026)")
	s[1].call(&"command_move", Vector3(3, 0, 2))
	await wait_physics_frames(5)
	s[1].call(&"cast_q", Vector3(4, 0, 2))
	s[1].call(&"cast_w")
	s[1].call(&"cast_flash", Vector3(1, 0, 0))
	await wait_physics_frames(3)
	assert_true(_shown(mk), "Kiting: anel de alcance continua depois de andar e usar Q/W/Flash")
	var ind: Node = s[0].find_child(AM_INDICATOR, true, false)
	assert_not_null(ind, "contrato: falta %s no Kiting" % AM_INDICATOR)
	if ind == null:
		return
	assert_false(_shown(ind), "sem A, sem anel do attack-move")
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(_shown(ind), "Kiting: A armado mostra o anel do attack-move (D-039)")
	await _key(KEY_S)
	await wait_physics_frames(1)
	assert_false(_shown(ind), "Kiting: S esconde")


## A flag e a chave: desligar no Kiting esconde tudo; religar volta ao comportamento de hoje.
func test_flag_liga_e_desliga_ao_vivo() -> void:
	var s: Array = await _setup(_kiting(), true)
	if s.is_empty():
		return
	var mk: Node = s[1].get_node_or_null(RANGE_MARKER)
	var ind: Node = s[0].find_child(AM_INDICATOR, true, false)
	assert_not_null(mk, "contrato: falta Player/RangeMarker")
	assert_not_null(ind, "contrato: falta %s" % AM_INDICATOR)
	if mk == null or ind == null:
		return
	s[1].set(PROP, false)
	await wait_physics_frames(1)
	assert_false(_shown(mk), "flag false: anel de alcance escondido")
	await _key(KEY_A)
	await wait_physics_frames(1)
	assert_true(bool(s[1].call(&"is_attack_move_armed")), "sanidade: A arma")
	assert_false(_shown(ind), "flag false: anel do A escondido mesmo armado")
	s[1].set(PROP, true)
	await wait_physics_frames(1)
	assert_true(_shown(mk), "flag true de novo: anel de alcance volta (Ouro)")
	assert_true(_shown(ind), "flag true com A armado: anel do A volta")
	await _key(KEY_S)
	await wait_physics_frames(1)
	assert_false(_shown(ind), "S desarma e esconde")
