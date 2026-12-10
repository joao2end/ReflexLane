extends "res://tests/_support/contract_test.gd"
## Pre-aquecimento dos modos (D-002, docs/performance.md: frame maximo <= 33 ms).
## Contrato: tests/CONTRATO_preaquecimento.md. Reproducao renderizada:
##   .\scripts\perf.ps1 -Name wave_partida -Scene res://tests/perf/perf_wave_partida.tscn -Seconds 10
##
## Cada modo, ANTES do primeiro frame (logo depois do add_child), expoe
## get_prewarm_list() -> Array com toda PackedScene e todo Material que ele vai
## instanciar/mostrar mais tarde durante a partida (minions, torres, projeteis, efeitos,
## aneis de time, barras de vida, marca de stun, tela de resultado...).
## O teste roda cada modo de verdade (headless) e, frame a frame, anota:
##   - toda instancia de cena (no com scene_file_path) que aparece na arvore do modo;
##   - todo material (material_override, material_overlay, override de superficie,
##     material de PrimitiveMesh) de GeometryInstance3D VISIVEL na arvore do modo.
## Cada um precisa estar na lista, ou ja estar visivel na arvore no instante do
## add_child (antes do primeiro frame, portanto desenhado no frame 1), ou (materiais)
## em Player.get_prewarmed_materials().

const RESULT_SCENE: String = "res://src/ui/resultado.tscn"
const MODES: Dictionary = {
	"wave": "res://src/modes/wave/wave_mode.tscn",
	"kiting": "res://src/modes/kiting/kiting_mode.tscn",
	"farm": "res://src/modes/farm/farm_mode.tscn",
	"reflexo": "res://src/modes/reflexo/reflexo_mode.tscn",
	"combos": "res://src/modes/combos/combos_mode.tscn",
}
const KILL: float = 1.0e9
const STUN_SECONDS: float = 1.0

## Estado do modo observado: o que ja estava visivel antes do primeiro frame, o que a
## lista promete e o que apareceu durante a partida.
var _mode_root: Node
var _initial_mats: Dictionary = {}
var _initial_scenes: Dictionary = {}
var _listed_mats: Dictionary = {}
var _listed_scenes: Dictionary = {}
var _seen_mats: Dictionary = {}
var _seen_scenes: Dictionary = {}


# --- helpers -----------------------------------------------------------------

## Instancia o modo, configura, poe na arvore e tira a foto inicial (antes de qualquer frame).
func _start(mode: String, cfg: Dictionary) -> Node:
	_initial_mats.clear()
	_initial_scenes.clear()
	_listed_mats.clear()
	_listed_scenes.clear()
	_seen_mats.clear()
	_seen_scenes.clear()
	var packed: PackedScene = need_scene(str(MODES[mode]))
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	m.call(&"scenario_setup", cfg)
	add_child_autofree(m)
	_mode_root = m
	_scan(m, _initial_mats, _initial_scenes, true)
	_read_list(mode, m)
	return m


## Le get_prewarm_list() (falha o teste se faltar, mas segue para listar o que falta).
func _read_list(mode: String, m: Node) -> void:
	if not m.has_method(&"get_prewarm_list"):
		fail_test("contrato: o modo %s nao tem get_prewarm_list()" % mode)
		return
	var list: Variant = m.call(&"get_prewarm_list")
	if not (list is Array):
		fail_test("contrato: %s.get_prewarm_list() deve devolver Array, veio %s" % [mode, type_string(typeof(list))])
		return
	for item: Variant in list as Array:
		if item is PackedScene:
			_listed_scenes[(item as PackedScene).resource_path] = true
		elif item is Material:
			_listed_mats[item] = true
	var player: Node = m.call(&"get_player") as Node if m.has_method(&"get_player") else null
	if player != null and player.has_method(&"get_prewarmed_materials"):
		for mat: Variant in player.call(&"get_prewarmed_materials") as Array:
			if mat is Material:
				_listed_mats[mat] = true


## Anota cenas e materiais da arvore de `root` (materiais so de nos visiveis quando `only_visible`).
func _scan(root: Node, mats: Dictionary, scenes: Dictionary, only_visible: bool) -> void:
	for n: Node in root.find_children("*", "", true, false):
		if n.scene_file_path != "" and not scenes.has(n.scene_file_path):
			if not only_visible or _visible(n):
				scenes[n.scene_file_path] = str(root.get_path_to(n))
		var g: GeometryInstance3D = n as GeometryInstance3D
		if g == null or not g.is_visible_in_tree():
			continue
		var where: String = str(root.get_path_to(n))
		_note(mats, g.material_override, where)
		_note(mats, g.material_overlay, where)
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				_note(mats, mi.get_surface_override_material(s), where)
			var pm: PrimitiveMesh = mi.mesh as PrimitiveMesh
			if pm != null:
				_note(mats, pm.material, where)


func _visible(n: Node) -> bool:
	if n is Node3D:
		return (n as Node3D).is_visible_in_tree()
	if n is CanvasItem:
		return (n as CanvasItem).is_visible_in_tree()
	return true


func _note(mats: Dictionary, mat: Material, where: String) -> void:
	if mat != null and not mats.has(mat):
		mats[mat] = where


## Deixa o jogo rodar `frames` frames de fisica, anotando o que aparece em cada um.
func _watch(frames: int) -> void:
	for i: int in frames:
		await wait_physics_frames(1)
		if not is_instance_valid(_mode_root):
			return
		_scan(_mode_root, _seen_mats, _seen_scenes, false)


## Como _watch, mas para assim que `cond` for verdade (ou em `max_frames`). Devolve cond.
func _watch_until(cond: Callable, max_frames: int) -> bool:
	for i: int in max_frames:
		await wait_physics_frames(1)
		if not is_instance_valid(_mode_root):
			return false
		_scan(_mode_root, _seen_mats, _seen_scenes, false)
		if cond.call():
			return true
	return false


## Falha listando tudo o que apareceu durante a partida sem ter sido pre-aquecido.
func _assert_all_prewarmed(mode: String) -> void:
	var missing: PackedStringArray = PackedStringArray()
	for path: String in _seen_scenes:
		if not _initial_scenes.has(path) and not _listed_scenes.has(path):
			missing.append("cena %s (em %s)" % [path, _seen_scenes[path]])
	for mat: Material in _seen_mats:
		if not _initial_mats.has(mat) and not _listed_mats.has(mat):
			missing.append("material %s (em %s)" % [_describe(mat), _seen_mats[mat]])
	assert_eq(missing.size(), 0,
		"%s: apareceu durante a partida sem estar em get_prewarm_list() nem visivel antes do primeiro frame:\n  %s"
		% [mode, "\n  ".join(missing)])


static func _describe(mat: Material) -> String:
	var b: BaseMaterial3D = mat as BaseMaterial3D
	if b == null:
		return mat.get_class()
	return "%s cor=%s transp=%d unshaded=%s" % [mat.get_class(), b.albedo_color.to_html(),
		b.transparency, str(b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)]


func _units(list: Variant) -> Array[Unit]:
	var out: Array[Unit] = []
	if list is Array:
		for v: Variant in list as Array:
			if v is Unit and is_instance_valid(v):
				out.append(v as Unit)
	return out


# --- contrato da lista ----------------------------------------------------------

func test_todo_modo_expoe_a_lista_antes_do_primeiro_frame() -> void:
	for mode: String in MODES:
		var packed: PackedScene = need_scene(str(MODES[mode]))
		if packed == null:
			continue
		var m: Node = packed.instantiate()
		if "auto_navigate" in m:
			m.set("auto_navigate", false)
		m.call(&"scenario_setup", {"elo": "bronze"})
		add_child_autofree(m)
		# Sem nenhum await: tem que estar pronta logo depois do _ready.
		if not m.has_method(&"get_prewarm_list"):
			fail_test("contrato: o modo %s nao tem get_prewarm_list()" % mode)
			continue
		var list: Variant = m.call(&"get_prewarm_list")
		if not (list is Array):
			fail_test("contrato: %s.get_prewarm_list() deve devolver Array" % mode)
			continue
		var arr: Array = list as Array
		assert_gt(arr.size(), 0, "%s: lista de pre-aquecimento vazia" % mode)
		for item: Variant in arr:
			assert_true(item is PackedScene or item is Material,
				"%s: item da lista deve ser PackedScene ou Material, veio %s" % [mode, str(item)])


## O engasgo medido (41-95 ms) e o load() da tela de resultado no fim da partida.
func test_todo_modo_preaquece_a_tela_de_resultado() -> void:
	for mode: String in MODES:
		var packed: PackedScene = need_scene(str(MODES[mode]))
		if packed == null:
			continue
		var m: Node = packed.instantiate()
		if "auto_navigate" in m:
			m.set("auto_navigate", false)
		m.call(&"scenario_setup", {"elo": "bronze"})
		add_child_autofree(m)
		var found: bool = false
		if m.has_method(&"get_prewarm_list"):
			for item: Variant in m.call(&"get_prewarm_list") as Array:
				if item is PackedScene and (item as PackedScene).resource_path == RESULT_SCENE:
					found = true
		assert_true(found, "%s: get_prewarm_list() deve trazer a PackedScene %s (aberta no fim da partida)"
			% [mode, RESULT_SCENE])


# --- cada modo rodando de verdade -------------------------------------------------

## Wave: waves dos dois times, laner (deny), tiros das duas torres, morte e stun.
func test_wave_preaquece_tudo_que_aparece_na_partida() -> void:
	var m: Node = _start("wave", {
		"elo": "ouro", "objective": "deny", "first_wave_delay": 0.05, "hold_seconds": 999.0,
	})
	if m == null:
		return
	var has_enemies: Callable = func() -> bool: return not (m.call(&"get_minions", "enemy") as Array).is_empty()
	var got_wave: bool = await _watch_until(has_enemies, 30)
	assert_true(got_wave, "wave: a primeira wave deveria ter nascido")
	var towers: Array = m.call(&"get_towers") as Array
	var ally_t: Vector3 = (towers[0] as Node3D).global_position
	var enemy_t: Vector3 = (towers[1] as Node3D).global_position
	var dir: Vector3 = (enemy_t - ally_t).normalized()
	for i: int in 3:
		m.call(&"spawn_minion", "ally", enemy_t - dir * 3.0 + Vector3(0.0, 0.0, 0.6 * float(i - 1)))
		m.call(&"spawn_minion", "enemy", ally_t + dir * 3.0 + Vector3(0.0, 0.0, 0.6 * float(i - 1)))
	var has_shots: Callable = func() -> bool: return not (m.call(&"get_projectiles") as Array).is_empty()
	var shot: bool = await _watch_until(has_shots, 120)
	assert_true(shot, "wave: alguma torre deveria ter atirado")
	await _watch(90)
	var allies: Array[Unit] = _units(m.call(&"get_minions", "ally"))
	var enemies: Array[Unit] = _units(m.call(&"get_minions", "enemy"))
	if not enemies.is_empty():
		enemies[0].stun(STUN_SECONDS)
	if not allies.is_empty():
		allies[0].take_damage(KILL, false)
	await _watch(20)
	_assert_all_prewarmed("wave")


## Kiting: limpar a fase 2 faz a fase 3 nascer com atirador (telegrafo + projetil).
func test_kiting_preaquece_os_atiradores_da_fase_3() -> void:
	var m: Node = _start("kiting", {"elo": "ouro", "phase": 2})
	if m == null:
		return
	await _watch(5)
	for e: Unit in _units(m.call(&"get_enemies")):
		e.take_damage(KILL, true)
	var has_shooter: Callable = func() -> bool:
		for e: Unit in _units(m.call(&"get_enemies")):
			if e.has_signal(&"fired"):
				return true
		return false
	var shooter: bool = await _watch_until(has_shooter, 180)
	assert_true(shooter, "kiting: a fase 3 deveria trazer um atirador")
	var has_projectile: Callable = func() -> bool: return not (m.call(&"get_projectiles") as Array).is_empty()
	var fired: bool = await _watch_until(has_projectile, 600)
	assert_true(fired, "kiting: o atirador deveria ter disparado")
	var enemies: Array[Unit] = _units(m.call(&"get_enemies"))
	if not enemies.is_empty():
		enemies[0].stun(STUN_SECONDS)
	await _watch(20)
	_assert_all_prewarmed("kiting")


## Farm: waves de minions, uma morte e um stun.
func test_farm_preaquece_as_waves() -> void:
	var m: Node = _start("farm", {"elo": "ouro", "first_wave_delay": 0.05})
	if m == null:
		return
	var has_minions: Callable = func() -> bool: return not (m.call(&"get_minions") as Array).is_empty()
	var got_wave: bool = await _watch_until(has_minions, 30)
	assert_true(got_wave, "farm: a primeira wave deveria ter nascido")
	await _watch(60)
	var minions: Array[Unit] = _units(m.call(&"get_minions"))
	if minions.size() >= 2:
		minions[1].stun(STUN_SECONDS)
		minions[0].take_damage(KILL, true)
	await _watch(20)
	_assert_all_prewarmed("farm")


## Reflexo: uma skill de cada tipo (linha, circulo, avanco) do aviso ao fim.
func test_reflexo_preaquece_as_skills() -> void:
	var m: Node = _start("reflexo", {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0]})
	if m == null:
		return
	await _watch(5)
	for type: String in ["skillshot", "circle", "dash"]:
		var id: int = int(m.call(&"fire_skill", type, Vector3(8.0, 0.0, 0.0), Vector3.ZERO))
		assert_gt(id, -1, "reflexo: fire_skill(%s) deveria lancar" % type)
	await _watch(240)
	_assert_all_prewarmed("reflexo")


## Combos: o alvo ja existe; o stun do kit mostra a marca de stun pela primeira vez.
func test_combos_preaquece_o_alvo_e_o_stun() -> void:
	var m: Node = _start("combos", {"elo": "ouro"})
	if m == null:
		return
	await _watch(5)
	var target: Unit = m.call(&"get_target") as Unit
	if target != null:
		target.stun(STUN_SECONDS)
	await _watch(20)
	_assert_all_prewarmed("combos")
