extends "res://tests/_support/contract_test.gd"
## D-040, D-041, D-042: heroina (Female_Ranger + cabeca base), inimigo (Imp) e minion (Puglin)
## da Quaternius, reduzidos e animados pelo pipeline do Blender.
## Manifestos em res://assets/models/<nome>.manifest.json (mesmo formato do guardrail test_assets.gd),
## mais o campo "source" com a origem do modelo.

const MODELS: String = "res://assets/models"
## nome -> [kind, limite de triangulos (D-042), fonte esperada]
const EXPECTED: Dictionary = {
	"heroina": ["personagem", 15000, "quaternius"],
	"imp": ["inimigo", 8000, "quaternius"],
	"puglin": ["minion", 4000, "quaternius"],
}
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const FARM: String = "res://src/modes/farm/farm_mode.tscn"


func _manifest(name: String) -> Dictionary:
	var path: String = MODELS.path_join(name + ".manifest.json")
	if not FileAccess.file_exists(path):
		fail_test("contrato: falta %s" % path)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		fail_test("manifesto invalido: %s" % path)
		return {}
	return d


func _uses_model(root: Node, model: String) -> bool:
	var glb: String = MODELS.path_join(model + ".glb")
	if root.scene_file_path == glb:
		return true
	for n: Node in root.find_children("*", "", true, false):
		if n.scene_file_path == glb:
			return true
	return false


func _anim_player(root: Node) -> AnimationPlayer:
	var found: Array[Node] = root.find_children("*", "AnimationPlayer", true, false)
	return found[0] as AnimationPlayer if not found.is_empty() else null


func _current_anim(root: Node) -> String:
	var ap: AnimationPlayer = _anim_player(root)
	if ap == null:
		fail_test("contrato: %s sem AnimationPlayer" % root.name)
		return ""
	return str(ap.current_animation)


# --- manifestos ------------------------------------------------------------

func test_d042_manifestos_tipo_orcamento_e_origem() -> void:
	for name: String in EXPECTED:
		var m: Dictionary = _manifest(name)
		if m.is_empty():
			continue
		var want: Array = EXPECTED[name]
		assert_eq(str(m.get("kind", "")), str(want[0]), "%s: tipo" % name)
		assert_lte(int(m.get("budget", {}).get("tris", 1 << 30)), int(want[1]), "%s: orcamento declarado acima do D-042" % name)
		assert_lte(int(m.get("tris", 1 << 30)), int(want[1]), "%s: triangulos acima do D-042" % name)
		assert_string_contains(str(m.get("source", "")).to_lower(), str(want[2]), false)
		assert_true(FileAccess.file_exists(MODELS.path_join(str(m.get("file", "")))), "%s: glb nao existe" % name)


func test_d042_script_do_blender_gera_cada_modelo() -> void:
	for name: String in EXPECTED:
		var script: String = ProjectSettings.globalize_path("res://").path_join("../art/blender/assets/%s.py" % name).simplify_path()
		assert_true(FileAccess.file_exists(script), "D-042/assets sao codigo: falta %s" % script)


# --- uso nas cenas -----------------------------------------------------------

func test_d041_jogador_usa_a_heroina() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-10, 0, -10]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = m.call(&"get_player") as Node3D
	assert_true(_uses_model(p, "heroina"), "o jogador deveria usar heroina.glb")
	assert_not_null(p.get_node_or_null("RangeMarker"), "o marcador de alcance continua no jogador")


func test_d040_inimigo_do_kiting_usa_o_imp() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-6, 0, -6]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(2)
	var es: Array = m.call(&"get_enemies") as Array
	assert_false(es.is_empty())
	if not es.is_empty():
		assert_true(_uses_model(es[0] as Node, "imp"), "o inimigo deveria usar imp.glb")


func test_d040_minion_do_farm_usa_o_puglin() -> void:
	var m: Node = spawn_mode(FARM, {"elo": "bronze", "first_wave_delay": 0.0, "wave_damage_enabled": false})
	if m == null:
		return
	await wait_until(func() -> bool: return (m.call(&"get_minions") as Array).size() > 0, 3.0)
	var ms: Array = m.call(&"get_minions") as Array
	assert_false(ms.is_empty())
	if not ms.is_empty():
		assert_true(_uses_model(ms[0] as Node, "puglin"), "o minion deveria usar puglin.glb")


# --- animacoes por estado (D-014) -------------------------------------------

func test_d014_jogador_parado_idle_andando_walk_atacando_attack() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[4, 0, 0]], "enemies_passive": true})
	if m == null:
		return
	await wait_physics_frames(3)
	var p: Node3D = m.call(&"get_player") as Node3D
	if _anim_player(p) == null:
		fail_test("contrato: Player sem AnimationPlayer")
		return
	assert_eq(_current_anim(p), "idle", "parado")
	p.call(&"command_move", Vector3(-4, 0, 0))
	await wait_physics_frames(6)
	assert_eq(_current_anim(p), "walk", "andando")
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	var seen: Dictionary = {}
	p.call(&"command_attack", e)
	var t: int = 0
	while t < 300 and not seen.has("attack"):
		seen[_current_anim(p)] = true
		await wait_physics_frames(1)
		t += 1
	assert_true(seen.has("attack"), "atacando deveria tocar attack (viu %s)" % [seen.keys()])


func test_d014_inimigo_anda_com_walk() -> void:
	var m: Node = spawn_mode(KITING, {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[8, 0, 0]]})
	if m == null:
		return
	await wait_physics_frames(10)
	var e: Node3D = (m.call(&"get_enemies") as Array)[0] as Node3D
	assert_eq(_current_anim(e), "walk", "inimigo perseguindo")


func test_d014_minion_morre_com_death() -> void:
	var m: Node = spawn_mode(FARM, {"elo": "bronze", "first_wave_delay": 0.0, "wave_damage_enabled": false})
	if m == null:
		return
	await wait_until(func() -> bool: return (m.call(&"get_minions") as Array).size() > 0, 3.0)
	var ms: Array = m.call(&"get_minions") as Array
	if ms.is_empty():
		fail_test("sem minions")
		return
	var mn: Node3D = ms[0] as Node3D
	mn.call(&"take_damage", 1.0e6, false)
	await wait_physics_frames(2)
	assert_true(is_instance_valid(mn), "o corpo fica na cena enquanto toca death")
	if is_instance_valid(mn):
		assert_eq(_current_anim(mn), "death")
	assert_false((m.call(&"get_minions") as Array).has(mn), "morto sai da lista de alvos na hora")
