extends "res://tests/_support/progress_test.gd"
## D-116: apoio dos testes do arsenal (armaduras + armas liberadas por missoes).
## Contrato: tests/CONTRATO_arsenal_d116.md. Nao e teste (nao comeca com test_).
## Herda de progress_test.gd: cada teste que grava usa um save temporario (use_tmp_default()).
## Os modos usam inimigos colocados pelo scenario_setup ("enemies"), nunca o layout do mapa
## (D-115: o mundo aberto troca o mapa), e fixam map_seed.

const ARSENAL: String = "res://data/arsenal.tres"
const ARSENAL_SCRIPT: String = "res://src/core/arsenal.gd"
const LOADOUT_SCENE: String = "res://src/ui/montagem.tscn"
const KIT_PATH: String = "res://data/kit_jogavel.tres"
const MAP_SEED: int = 1001
const FRAME: float = 1.0 / 60.0
const EPS: float = 0.001

const DEFAULT_ARMOR: String = "traje_mare"
const DEFAULT_WEAPON: String = "jato_agua"
const WEAPON_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare",
	"disco_bumerangue", "orbe_ricochete", "lanca_geada"]
const ARMOR_IDS: PackedStringArray = ["traje_mare", "armadura_vento", "armadura_pedra", "armadura_relampago"]
## Missoes da D-116, na ordem: [id, stat, alvo, recompensa, tipo da recompensa].
const MISSIONS: Array = [
	["abates_50", "kills", 50.0, "arco_longo", "arma"],
	["fase_3", "phase_won_any", 3.0, "besta_rapida", "arma"],
	["quase_40", "near_misses", 40.0, "armadura_vento", "armadura"],
	["bloqueios_30", "e_blocks", 30.0, "canhao_mare", "arma"],
	["survivor_3min", "survivor_seconds", 180.0, "armadura_pedra", "armadura"],
	["fase_sem_acerto", "flawless_phases", 1.0, "disco_bumerangue", "arma"],
	["abates_300", "kills", 300.0, "armadura_relampago", "armadura"],
	["melee_fase_5", "phase_won_melee", 5.0, "orbe_ricochete", "arma"],
	["range_fase_5", "phase_won_range", 5.0, "orbe_ricochete", "melhoria"],
	["survivor_6min", "survivor_seconds", 360.0, "lanca_geada", "arma"],
]
const SUM_STATS: PackedStringArray = ["kills", "near_misses", "e_blocks", "flawless_phases"]
const MAX_STATS: PackedStringArray = ["phase_won_any", "phase_won_misto", "phase_won_range", "phase_won_melee",
	"survivor_seconds"]
const STORE_MISSION_METHODS: PackedStringArray = ["loadout", "set_loadout", "unlocked_weapons", "unlocked_armors",
	"is_unlocked", "weapon_level", "mission_stat", "mission_progress", "is_mission_done", "completed_missions",
	"add_mission_stats"]
const PLAYER_ARSENAL_METHODS: PackedStringArray = ["get_armor_id", "set_armor", "get_weapon_id", "set_weapons",
	"get_weapon_ids", "select_weapon", "get_weapon_slot"]
const MODE_ARSENAL_METHODS: PackedStringArray = ["get_armor_id", "get_weapon_ids", "get_weapon_levels",
	"get_match_mission_stats", "get_mission_toast", "fire_shot"]


## Todo teste do arsenal comeca com um save temporario vazio (modos gravam missoes e partidas)
## e com os controles/opcoes graficas isolados.
var tmp_save: String = ""


func before_each() -> void:
	super()
	_iso_set(_ISO_KEYS, _iso_keys_file)
	_iso_set(_ISO_GRAPHICS, _iso_graphics_file)
	tmp_save = use_tmp_default()
	Log.clear_buffer()


func after_each() -> void:
	super()
	for f: String in [_iso_keys_file, _iso_graphics_file]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


# --- dados ------------------------------------------------------------------------

func arsenal() -> Resource:
	need_script(ARSENAL_SCRIPT)
	if not ResourceLoader.exists(ARSENAL):
		fail_test("contrato D-116: falta o recurso %s" % ARSENAL)
		return null
	var a: Resource = load(ARSENAL)
	if a == null:
		fail_test("contrato D-116: %s nao carregou" % ARSENAL)
		return null
	for prop: String in ["weapons", "armors", "missions", "default_armor", "default_weapon", "max_weapons",
			"near_miss_distance", "toast_seconds"]:
		if not need_prop(a, prop):
			return null
	for meth: String in ["get_weapon", "get_armor", "get_mission"]:
		if not need_method(a, meth):
			return null
	return a


func weapon(id: String) -> Resource:
	var a: Resource = arsenal()
	if a == null:
		return null
	var w: Resource = a.call(&"get_weapon", id) as Resource
	if w == null:
		fail_test("contrato D-116: %s nao tem a arma '%s'" % [ARSENAL, id])
	return w


func armor(id: String) -> Resource:
	var a: Resource = arsenal()
	if a == null:
		return null
	var r: Resource = a.call(&"get_armor", id) as Resource
	if r == null:
		fail_test("contrato D-116: %s nao tem a armadura '%s'" % [ARSENAL, id])
	return r


func mission(id: String) -> Resource:
	var a: Resource = arsenal()
	if a == null:
		return null
	var m: Resource = a.call(&"get_mission", id) as Resource
	if m == null:
		fail_test("contrato D-116: %s nao tem a missao '%s'" % [ARSENAL, id])
	return m


## Numero de `armor.params[key]`, falhando se faltar.
func aparam(armor_id: String, key: String) -> float:
	var r: Resource = armor(armor_id)
	if r == null or not need_prop(r, "params"):
		return NAN
	var p: Dictionary = r.get("params") as Dictionary
	if not p.has(key):
		fail_test("contrato D-116: %s.params sem '%s'" % [armor_id, key])
		return NAN
	return float(p[key])


func wnum(weapon_id: String, prop: String) -> float:
	var w: Resource = weapon(weapon_id)
	if w == null:
		return NAN
	return num(w, prop)


# --- store ------------------------------------------------------------------------

func arsenal_store(path: String) -> Object:
	var st: Object = new_store(path)
	if st == null:
		return null
	for m: String in STORE_MISSION_METHODS:
		if not need_method(st, m):
			return null
	return st


func ids(v: Variant) -> Array:
	var out: Array = []
	if v is Array:
		for x: Variant in (v as Array):
			out.append(str(x))
	out.sort()
	return out


# --- modo -------------------------------------------------------------------------

func step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Kiting com inimigos parados nas posicoes dadas, semente fixa, sem itens do mapa (a nao ser
## que cfg diga o contrario). `cfg` sobrescreve. Espera 3 frames.
func arsenal_mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]],
		"enemies_passive": true, "map_seed": MAP_SEED, "pickups": false}
	full.merge(cfg, true)
	var m: Node = spawn_mode(KITING, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_player", "get_enemies", "get_run", "get_hud"]:
		if not need_method(m, meth):
			return null
	await step(3)
	return m


func mode_arsenal_api(m: Node) -> bool:
	if m == null:
		return false
	for meth: String in MODE_ARSENAL_METHODS:
		if not need_method(m, meth):
			return false
	return true


func hero(m: Node) -> Node3D:
	if m == null:
		return null
	var p: Node3D = m.call(&"get_player") as Node3D
	for meth: String in PLAYER_ARSENAL_METHODS:
		if not need_method(p, meth):
			return null
	return p


func enemy(m: Node, i: int, big_hp: bool = true) -> Node3D:
	var es: Array = m.call(&"get_enemies") as Array
	if es.size() <= i:
		fail_test("esperava pelo menos %d inimigos" % (i + 1))
		return null
	var e: Node3D = es[i] as Node3D
	if big_hp:
		e.set("max_hp", 1.0e6)
		e.set("hp", 1.0e6)
	return e


## Soma dos danos do jogador que o inimigo recebe (sinal damaged(amount, by_player)).
func record(e: Node) -> Array[float]:
	var out: Array[float] = []
	if e == null or not e.has_signal(&"damaged"):
		fail_test("contrato: inimigo precisa do sinal damaged(amount, by_player)")
		return out
	e.connect(&"damaged", func(amount: float, by_player: bool) -> void:
		if by_player:
			out.append(amount))
	return out


static func total(a: Array[float]) -> float:
	var s: float = 0.0
	for x: float in a:
		s += x
	return s


static func gdist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func place(p: Node3D, x: float, z: float) -> void:
	p.call(&"stop")
	p.global_position = Vector3(x, p.global_position.y, z)
	p.reset_physics_interpolation()


## Aperta e solta uma tecla (como tests/kit/test_kit_jogavel.gd).
func press_key(key: int) -> void:
	for pressed: bool in [true, false]:
		var ev: InputEventKey = InputEventKey.new()
		ev.physical_keycode = key as Key
		ev.keycode = key as Key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await wait_physics_frames(1)


## Espera ate `cond` ficar verdadeira, no maximo `frames` frames de fisica.
func until(cond: Callable, frames: int) -> bool:
	for i: int in frames:
		if bool(cond.call()):
			return true
		await get_tree().physics_frame
	return bool(cond.call())


## Mata todos os inimigos vivos pela heroina (como um abate dela).
func kill_all(m: Node) -> int:
	var n: int = 0
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		var u: Node = e as Node
		if u != null and not bool(u.call(&"is_dead")):
			u.call(&"take_damage", 1.0e9, true)
			n += 1
	return n


## Texto visivel do toast de missao (vazio se escondido ou ausente).
func toast_text(m: Node) -> String:
	var t: Node = m.call(&"get_mission_toast") as Node
	if t == null:
		return ""
	if t is CanvasItem and not (t as CanvasItem).is_visible_in_tree():
		return ""
	return visible_text(t)


## O no "ArmorDetail" (descendente da heroina) tem um material com albedo ou emissao da cor da armadura.
func assert_armor_detail(p: Node3D, want: Color) -> void:
	var det: Node = p.find_child("ArmorDetail", true, false)
	assert_not_null(det, "D-116: detalhe da armadura na heroina (no ArmorDetail)")
	if det == null:
		return
	var best: float = 9.0
	var geo: Array[Node] = []
	if det is GeometryInstance3D:
		geo.append(det)
	geo.append_array(det.find_children("*", "GeometryInstance3D", true, false))
	for n: Node in geo:
		var g: GeometryInstance3D = n as GeometryInstance3D
		var mats: Array[Material] = []
		if g.material_override != null:
			mats.append(g.material_override)
		if g.material_overlay != null:
			mats.append(g.material_overlay)
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var sm: Material = mi.get_surface_override_material(s)
				if sm == null:
					sm = mi.mesh.surface_get_material(s)
				if sm != null:
					mats.append(sm)
		for mat: Material in mats:
			var std: BaseMaterial3D = mat as BaseMaterial3D
			if std == null:
				continue
			for c: Color in [std.albedo_color, std.emission]:
				best = minf(best, Vector3(c.r - want.r, c.g - want.g, c.b - want.b).length())
	assert_lt(best, 0.1, "ArmorDetail na cor da armadura %s" % want)


# --- armaduras (etapa C) ------------------------------------------------------------------

## Kiting com a armadura `armor_id` (Jato d'Agua na mao) e inimigos parados.
func armored(armor_id: String, cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"armor": armor_id, "weapons": [DEFAULT_WEAPON], "enemies": [[-12, 0, -12]]}
	full.merge(cfg, true)
	var m: Node = await arsenal_mode(full)
	var p: Node3D = hero(m)
	if p != null:
		assert_eq(str(p.call(&"get_armor_id")), armor_id, "a heroina veste %s" % armor_id)
	return m


## Texto de TODOS os Labels do slot, visiveis ou nao (D-137: o nome da habilidade sai da tela
## mas continua no Label escondido do slot).
func slot_label_text(hud: Node, slot: String) -> String:
	var sl: Node = hud.call(&"get_slot", slot) as Node
	if sl == null:
		return ""
	var parts: Array[String] = []
	for n: Node in sl.find_children("*", "Label", true, false):
		parts.append((n as Label).text)
	return "
".join(parts)


## D-116 + D-137: cada slot da barra recebe o nome e o icone certos da armadura (o nome no Label
## do slot, mesmo escondido: a D-137 tirou o nome da tela) e o D continua Flash.
func check_hud_names(armor_id: String) -> void:
	var r: Resource = armor(armor_id)
	var m: Node = await armored(armor_id)
	if m == null or r == null:
		return
	var hud: Node = m.call(&"get_hud") as Node
	var sn: Dictionary = r.get("slot_names") as Dictionary
	var si: Dictionary = r.get("slot_icons") as Dictionary
	for k: String in ["q", "w", "e", "r"]:
		var txt: String = slot_label_text(hud, k)
		assert_true(txt.contains(str(sn.get(k, "?"))), "%s: Label do slot %s tem '%s' (D-137: escondido)" % [armor_id, k, sn.get(k, "?")])
		var sl: Node = hud.call(&"get_slot", k) as Node
		if sl != null and sl.has_method(&"get_ability_id"):
			assert_eq(str(sl.call(&"get_ability_id")), str(si.get(k, "")), "%s: icone do slot %s" % [armor_id, k])
	assert_true(slot_label_text(hud, "d").contains("Flash"), "%s: o D continua Flash" % armor_id)


## Toda armadura mantem o D Flash (D-116) e o Q tambem tira ela do lugar: duas ferramentas de desvio.
func check_flash_and_q_move(armor_id: String) -> void:
	var m: Node = await armored(armor_id)
	var p: Node3D = hero(m)
	if p == null:
		return
	var kit: Resource = load(KIT_PATH)
	var a: Vector3 = p.global_position
	p.call(&"cast_flash", a + Vector3(10.0, 0.0, 0.0))
	await step(1)
	assert_almost_eq(gdist(p.global_position, a), float(kit.get("flash_distance")), 0.1, "%s: Flash de sempre" % armor_id)
	assert_almost_eq(float(p.call(&"cooldown_duration", "d")), float(kit.get("flash_cooldown")), EPS,
		"%s: recarga do Flash de sempre" % armor_id)
	var b: Vector3 = p.global_position
	p.call(&"cast_q", b + Vector3(0.0, 0.0, 6.0))
	await step(40)
	assert_gte(gdist(p.global_position, b), 1.5, "%s: o Q tambem desloca (2a ferramenta de desvio)" % armor_id)


## Fora do Traje, o 3o acerto nao tem o dano verdadeiro da Ressaca.
func check_no_ressaca(armor_id: String) -> void:
	var m: Node = await armored(armor_id, {"enemies": [[3, 0, 0]]})
	var p: Node3D = hero(m)
	if p == null:
		return
	var e: Node3D = enemy(m, 0)
	var got: Array[float] = record(e)
	p.call(&"command_attack", e)
	await until(func() -> bool: return got.size() >= 3, 400)
	assert_gte(got.size(), 3, "tres acertos")
	if got.size() >= 3:
		assert_almost_eq(got[2], got[0], 0.01, "%s: sem Ressaca (+dano verdadeiro) no 3o acerto" % armor_id)


func check_detail(armor_id: String) -> void:
	var r: Resource = armor(armor_id)
	var m: Node = await armored(armor_id)
	var p: Node3D = hero(m)
	if p == null or r == null:
		return
	assert_armor_detail(p, r.get("color") as Color)


## Cria um tiro de fogo de `from` para `to` e espera ele acabar (no maximo `frames`).
func shoot(m: Node, from: Vector3, to: Vector3, frames: int = 240) -> void:
	m.call(&"fire_shot", from, to, "teste")
	await until(func() -> bool: return (m.call(&"get_projectiles") as Array).is_empty(), frames)
