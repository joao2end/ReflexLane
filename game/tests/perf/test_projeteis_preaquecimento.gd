extends "res://tests/_support/projeteis_vfx.gd"
## D-073 + D-002 + tests/CONTRATO_preaquecimento.md: os materiais novos dos projeteis
## (nucleo, rastro, impacto) e os shaders de particulas nao podem compilar pela primeira
## vez no meio da partida.
##
## Cada modo roda de verdade (headless) disparando os seus projeteis ate acertar. A cada
## frame anota, nos nos dos grupos "projectile_vfx" e "projectile_impact" (e descendentes)
## VISIVEIS:
##   - todo Material (material_override, material_overlay, override de superficie,
##     material de superficie da malha, draw passes de GPUParticles3D);
##   - todo process_material de GPUParticles3D.
## Material: precisa estar em get_prewarm_list() do modo, ou em
## Player.get_prewarmed_materials(), ou ja visivel na arvore do modo no instante do add_child
## (desenhado no frame 1, como as copias de pre-aquecimento do Player/Prewarm).
## process_material (shader de particulas): precisa estar num GPUParticles3D VISIVEL na arvore
## no instante do add_child (copia de pre-aquecimento que emite no frame 1): so listar nao
## compila o shader de particulas.
## Contrato: tests/CONTRATO_projeteis_vfx.md.

var _mode_root: Node
var _initial_mats: Dictionary = {}
var _initial_process: Dictionary = {}
var _listed: Dictionary = {}
var _seen_mats: Dictionary = {}
var _seen_process: Dictionary = {}


func before_each() -> void:
	super()
	_initial_mats.clear()
	_initial_process.clear()
	_listed.clear()
	_seen_mats.clear()
	_seen_process.clear()


## Instancia o modo, configura, poe na arvore e tira a foto inicial (antes de qualquer frame).
func _start(path: String, cfg: Dictionary) -> Node:
	var packed: PackedScene = need_scene(path)
	if packed == null:
		return null
	var m: Node = packed.instantiate()
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	m.call(&"scenario_setup", cfg)
	add_child_autofree(m)
	_mode_root = m
	for n: Node in m.find_children("*", "", true, false):
		_note_node(n, _initial_mats, _initial_process)
	if m.has_method(&"get_prewarm_list"):
		for item: Variant in m.call(&"get_prewarm_list") as Array:
			if item is Material:
				_listed[item] = true
	else:
		fail_test("contrato: o modo %s nao tem get_prewarm_list()" % path)
	var p: Node = m.call(&"get_player") as Node if m.has_method(&"get_player") else null
	if p != null and p.has_method(&"get_prewarmed_materials"):
		for mat: Variant in p.call(&"get_prewarmed_materials") as Array:
			if mat is Material:
				_listed[mat] = true
	return m


## Anota materiais e process_material de `n` se for uma geometria visivel.
func _note_node(n: Node, mats: Dictionary, process: Dictionary) -> void:
	var g: GeometryInstance3D = n as GeometryInstance3D
	if g == null or not g.is_visible_in_tree():
		return
	var where: String = str(_mode_root.get_path_to(n)) if is_instance_valid(_mode_root) else n.name
	_note(mats, g.material_override, where)
	_note(mats, g.material_overlay, where)
	var mi: MeshInstance3D = g as MeshInstance3D
	if mi != null and mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			_note(mats, mi.get_surface_override_material(s), where)
		_note_mesh(mats, mi.mesh, where)
	var gp: GPUParticles3D = g as GPUParticles3D
	if gp != null:
		if gp.process_material != null and not process.has(gp.process_material):
			process[gp.process_material] = where
		for i: int in gp.draw_passes:
			_note_mesh(mats, gp.get_draw_pass_mesh(i), where)


func _note_mesh(mats: Dictionary, mesh: Mesh, where: String) -> void:
	if mesh == null:
		return
	if mesh is PrimitiveMesh:
		_note(mats, (mesh as PrimitiveMesh).material, where)
	for s: int in mesh.get_surface_count():
		_note(mats, mesh.surface_get_material(s), where)


func _note(mats: Dictionary, mat: Material, where: String) -> void:
	if mat != null and not mats.has(mat):
		mats[mat] = where


## Anota o que os visuais/impactos visiveis mostram agora.
func _scan_fx() -> void:
	for group: StringName in [GROUP_VFX, GROUP_IMPACT]:
		for root: Node3D in group_in(_mode_root, group):
			if not root.is_visible_in_tree():
				continue
			_note_node(root, _seen_mats, _seen_process)
			for n: Node in root.find_children("*", "", true, false):
				_note_node(n, _seen_mats, _seen_process)


func _watch(frames: int) -> void:
	for i: int in frames:
		await wait_physics_frames(1)
		if not is_instance_valid(_mode_root):
			return
		_scan_fx()


func _watch_hits(ctx: Dictionary, n: int, max_frames: int = WAIT_FRAMES) -> void:
	for i: int in max_frames:
		if int(ctx.get("hits", 0)) >= n:
			return
		await wait_physics_frames(1)
		if not is_instance_valid(_mode_root):
			return
		_scan_fx()


func _assert_prewarmed(label: String) -> void:
	assert_gt(_seen_mats.size(), 0,
		"contrato D-073 (%s): nenhum material visto em nos dos grupos \"%s\"/\"%s\" durante a partida"
		% [label, GROUP_VFX, GROUP_IMPACT])
	var missing: PackedStringArray = PackedStringArray()
	for mat: Material in _seen_mats:
		if not _initial_mats.has(mat) and not _listed.has(mat):
			missing.append("material %s (em %s)" % [_describe(mat), _seen_mats[mat]])
	for pm: Material in _seen_process:
		if not _initial_process.has(pm):
			missing.append("process_material %s (em %s) sem GPUParticles3D visivel no frame 1"
				% [pm.get_class(), _seen_process[pm]])
	assert_eq(missing.size(), 0,
		"%s: visual de projetil sem pre-aquecimento (primeiro uso compilaria no meio da partida):\n  %s"
		% [label, "\n  ".join(missing)])


static func _describe(mat: Material) -> String:
	var b: BaseMaterial3D = mat as BaseMaterial3D
	if b == null:
		return mat.get_class()
	return "%s cor=%s emissao=%s" % [mat.get_class(), b.albedo_color.to_html(), str(b.emission_enabled)]


# --- modos ---------------------------------------------------------------------------

## Kiting: ataque basico, ataque fortalecido (Q) e Lanca (E) da heroina, ate acertar.
func test_kiting_preaquece_os_visuais_da_heroina() -> void:
	var m: Node = _start(KITING, {
		"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[HERO_ENEMY_POS.x, 0, HERO_ENEMY_POS.z]],
		"enemies_passive": true,
	})
	if m == null:
		return
	await _watch(2)
	var p: Node3D = player_of(m)
	var e: Node3D = enemy_at(m, HERO_ENEMY_POS)
	var ctx: Dictionary = {}
	hook_hits("hero_attack", m, ctx)
	p.call(&"command_attack", e)
	await _watch_hits(ctx, 1)
	p.call(&"cast_q", Vector3(0.0, 0.0, 1.5))
	p.call(&"command_attack", e)
	await _watch_hits(ctx, 2)
	p.call(&"cast_e", e)
	await _watch(60)
	_assert_prewarmed("kiting (heroina)")


## Kiting: tiro do atirador ate acertar a heroina (e o impacto).
func test_kiting_preaquece_os_visuais_do_atirador() -> void:
	var r: float = ranged_range()
	var m: Node = _start(KITING, {
		"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [{"pos": [r + 1.0, 0, 0], "type": "ranged"}],
	})
	if m == null:
		return
	var ctx: Dictionary = {}
	hook_hits("kiting_shot", m, ctx)
	await _watch_hits(ctx, 1)
	await _watch(40)
	_assert_prewarmed("kiting (atirador)")


## Wave: tiros das duas torres ate acertarem minions.
func test_wave_preaquece_os_tiros_das_torres() -> void:
	var m: Node = _start(WAVE, {"elo": "ouro", "waves_enabled": false, "minions_ai": false, "hold_seconds": 999.0})
	if m == null:
		return
	var towers: Array = m.call(&"get_towers") as Array
	var ally_t: Vector3 = (towers[0] as Node3D).global_position
	var enemy_t: Vector3 = (towers[1] as Node3D).global_position
	var dir: Vector3 = (enemy_t - ally_t).normalized()
	for i: int in 3:
		m.call(&"spawn_minion", "ally", enemy_t - dir * 3.0 + Vector3(0.0, 0.0, 0.6 * float(i - 1)))
		m.call(&"spawn_minion", "enemy", ally_t + dir * 3.0 + Vector3(0.0, 0.0, 0.6 * float(i - 1)))
	var a: Dictionary = {}
	var b: Dictionary = {}
	hook_hits("tower_enemy", m, a)
	hook_hits("tower_ally", m, b)
	await _watch_hits(a, 1)
	await _watch_hits(b, 1)
	await _watch(40)
	_assert_prewarmed("wave (torres)")


## Reflexo: skillshot, leque, orbe e bolha ate acertarem a heroina.
func test_reflexo_preaquece_os_projeteis() -> void:
	var m: Node = _start(REFLEXO, {
		"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off",
	})
	if m == null:
		return
	await _watch(2)
	var ctx: Dictionary = {}
	hook_hits("reflexo_skillshot", m, ctx)
	var n: int = 0
	for type: String in ["skillshot", "leque", "orbe", "bolha"]:
		# Passa por onde a heroina esta (o orbe a empurra) e segue alem.
		var at: Vector3 = player_of(m).global_position
		var from: Vector3 = at + (LEQUE_FROM if type == "leque" else REFLEXO_FROM)
		m.call(&"fire_skill", type, from, at + (at - from).normalized() * 4.0)
		n += 1
		await _watch_hits(ctx, n)
		await _watch(10)
	await _watch(40)
	_assert_prewarmed("reflexo")
