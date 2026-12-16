extends "res://tests/_support/contract_test.gd"
## Pre-aquecimento dos modos (D-002, docs/performance.md: frame maximo <= 33 ms).
## Contrato: tests/CONTRATO_preaquecimento.md. Reproducao renderizada:
##   .\scripts\perf.ps1 -Name efeitos_kiting -Scene res://tests/perf/perf_efeitos_kiting.tscn
## D-114: so o modo Kiting (Wave, Farm, Combos e Reflexo foram removidos).
##
## Cada modo, ANTES do primeiro frame (logo depois do add_child), expoe
## get_prewarm_list() -> Array com toda PackedScene e todo Material que ele vai
## instanciar/mostrar mais tarde durante a partida (inimigos, projeteis, efeitos,
## aneis de time, barras de vida, marca de stun, tela de resultado...).
## O teste roda cada modo de verdade (headless) e, frame a frame, anota:
##   - toda instancia de cena (no com scene_file_path) que aparece na arvore do modo;
##   - todo material (material_override, material_overlay, override de superficie,
##     material de PrimitiveMesh) de GeometryInstance3D VISIVEL na arvore do modo.
## Cada um precisa estar na lista, ou ja estar visivel na arvore no instante do
## add_child (antes do primeiro frame, portanto desenhado no frame 1), ou (materiais)
## em Player.get_prewarmed_materials().

## D-134: a fase so termina quando o chefe cai (apoio que mata os comuns e o chefe).
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const RESULT_SCENE: String = "res://src/ui/resultado.tscn"
const MODES: Dictionary = {
	"kiting": "res://src/modes/kiting/kiting_mode.tscn",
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

func test_kiting_preaquece_os_atiradores_da_fase_3() -> void:
	var m: Node = _start("kiting", {"elo": "ouro", "phase": 2})
	if m == null:
		return
	await _watch(5)
	for e: Unit in _units(m.call(&"get_enemies")):
		e.take_damage(KILL, true)
	# D-134: limpos os comuns da fase 2 entra o chefe; ele fica um quadro (os materiais dele
	# tambem precisam estar pre-aquecidos) e cai, e a fase 3 comeca.
	var has_shooter: Callable = func() -> bool:
		CHEFE.kill_boss(m)
		for e: Unit in _units(m.call(&"get_enemies")):
			if e.has_signal(&"fired") and not CHEFE.is_boss(e):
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


## D-134 + D-002: o chefe (modelo maior, marca ChefeMarca, telegrafia, barra) aparece sem
## material nem cena nova: tudo na lista ou visivel antes do primeiro quadro.
func test_kiting_preaquece_o_chefe() -> void:
	for sub: String in ["misto", "range"]:
		var m: Node = _start("kiting", {"elo": "ouro", "submode": sub, "enemies_passive": false, "pickups": false})
		if m == null:
			return
		(m.call(&"get_player") as Object).call(&"grant_invulnerability", 1.0e6)
		await _watch(5)
		for e: Unit in _units(m.call(&"get_enemies")):
			e.take_damage(KILL, true)
		var has_boss: Callable = func() -> bool:
			for e: Unit in _units(m.call(&"get_enemies")):
				if CHEFE.is_boss(e):
					return true
			return false
		var boss: bool = await _watch_until(has_boss, 10)
		assert_true(boss, "kiting %s: limpos os comuns, o chefe surge (D-134)" % sub)
		if not boss:
			return
		# Ele anda ate a heroina (fica visivel), telegrafa e ataca.
		await _watch(int(8.0 * Engine.physics_ticks_per_second))
		for e: Unit in _units(m.call(&"get_enemies")):
			if CHEFE.is_boss(e):
				e.take_damage(e.max_hp * 0.5, true)
		await _watch(10)
		_assert_all_prewarmed("kiting " + sub)
		m.queue_free()
		await wait_physics_frames(1)

