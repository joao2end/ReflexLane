extends "res://tests/_support/contract_test.gd"
## D-079: apoio dos testes do terreno dinamico do Reflexo (tests/CONTRATO_terreno_reflexo.md).
## Nao e teste (nao comeca com test_): dados, construcao do modo, mudancas, log e geometria.

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const DATA: String = "res://data/terreno_reflexo.tres"
const TERRAIN_SCRIPT: String = "res://src/modes/reflexo/reflexo_terrain.gd"
const NODE_NAME: String = "TerrenoDinamico"
const TYPES: PackedStringArray = ["rampa", "buraco", "molhado", "pegajoso"]
const SIZE_FIELD: Dictionary = {
	"rampa": "ramp_size", "buraco": "hole_size", "molhado": "wet_size", "pegajoso": "sticky_size",
}
const MATERIAL_FIELD: Dictionary = {
	"rampa": "ramp_material", "buraco": "hole_material", "molhado": "wet_material", "pegajoso": "sticky_material",
}
const ELO_FIELDS: PackedStringArray = ["changes_per_turn", "warn_seconds", "types"]
const GLOBAL_FIELDS: PackedStringArray = [
	"safe_radius", "escape_path_min", "hole_size", "wet_size", "sticky_size", "ramp_size",
	"ramp_length", "ramp_height", "ramp_rise_seconds", "wet_inertia", "sticky_factor",
	"warn_material", "wet_material", "sticky_material", "hole_material", "hole_rim_material", "ramp_material",
]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_stats", "get_state", "get_round", "get_terrain_setting", "add_terrain",
	"get_terrain_patches", "get_floor_type", "get_ground_height", "is_walkable",
]
## Metade do lado da area de jogo do Reflexo (36 x 36 m).
const ARENA_HALF: float = 18.0
## Altura maxima que o jogador sobe/desce por quadro (mesma regra do mapa do Kiting).
const MAX_DY: float = 0.12
const Y_TOL: float = 0.05
## Direcoes das rotas de fuga e quantas precisam ficar livres (ou todas as da arena, se forem menos).
const ESCAPE_DIRS: int = 8
const ESCAPE_FREE_MIN: int = 4
const ESCAPE_STEP: float = 0.1


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- tempo ------------------------------------------------------------------------------

func tps() -> float:
	return float(Engine.physics_ticks_per_second)


func frames_of(seconds: float) -> int:
	return ceili(seconds * tps() - 0.0001)


## Espera exatamente `n` frames de fisica (wait_physics_frames do GUT 9.7 espera n + 1),
## para amostras por quadro (mesmo padrao de _support/animacoes.gd).
func tick_frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func body() -> float:
	return Player.BODY_RADIUS


func reaction(elo: String) -> float:
	return float(Perigos.REACTION_S[elo])


func speed(elo: String) -> float:
	return Perigos.player_speed(elo)


# --- dados ------------------------------------------------------------------------------

func table() -> Resource:
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta %s (dados do terreno dinamico por elo)" % DATA)
		return null
	var t: Resource = load(DATA)
	if t == null or not ("entries" in t):
		fail_test("contrato: %s sem 'entries'" % DATA)
		return null
	return t


## Campo global numerico (NAN e falha se nao existir).
func g(field: String) -> float:
	var t: Resource = table()
	return num(t, field) if t != null else NAN


func g_res(field: String) -> Resource:
	var t: Resource = table()
	if t == null or not need_prop(t, field):
		return null
	return t.get(field) as Resource


func entry(elo: String) -> Resource:
	var e: Resource = Perigos.entry(DATA, elo)
	if e == null:
		fail_test("contrato: %s sem entrada para %s" % [DATA, elo])
	return e


func e_num(elo: String, field: String) -> float:
	var e: Resource = entry(elo)
	return num(e, field) if e != null else NAN


func e_types(elo: String) -> PackedStringArray:
	var e: Resource = entry(elo)
	if e == null or not need_prop(e, "types"):
		return PackedStringArray()
	return PackedStringArray(e.get("types"))


func warn_s(elo: String) -> float:
	return e_num(elo, "warn_seconds")


func type_size(type: String) -> float:
	return g(str(SIZE_FIELD[type]))


## Dados completos para os testes que esperam o tempo do aviso (sem eles as esperas viram NAN).
func data_ok(elo: String) -> bool:
	var t: Resource = table()
	if t == null:
		return false
	for f: String in GLOBAL_FIELDS:
		if not need_prop(t, f):
			return false
	var e: Resource = entry(elo)
	if e == null:
		return false
	for f: String in ELO_FIELDS:
		if not need_prop(e, f):
			return false
	return true


# --- modo -------------------------------------------------------------------------------

## Modo Reflexo com o terreno "manual" (padrao destes testes), sem perigos, sem cartas e sem
## limite de acertos. `cfg` sobrescreve. `raw`: sem os padroes (testa o padrao do modo).
func mode(cfg: Dictionary, autofree: bool = true, raw: bool = false) -> Node:
	var elo: String = str(cfg.get("elo", "bronze"))
	if not raw and not data_ok(elo):
		return null
	var packed: PackedScene = need_scene(SCENE)
	if packed == null:
		return null
	var root: Node = packed.instantiate()
	if not need_method(root, "scenario_setup") or not need_prop(root, "auto_navigate"):
		root.free()
		return null
	root.set("auto_navigate", false)
	var full: Dictionary = {}
	if not raw:
		full = {"spawn": "manual", "player_pos": [0, 0, 0], "augments": "off", "terrain": "manual", "max_hits": 100000}
	full.merge(cfg, true)
	root.call(&"scenario_setup", full)
	if autofree:
		add_child_autofree(root)
	else:
		add_child(root)
	for meth: String in MODE_METHODS:
		if not need_method(root, meth):
			if not autofree:
				drop(root)
			return null
	await wait_physics_frames(2)
	return root


func drop(m: Node) -> void:
	if m != null and is_instance_valid(m):
		if m.get_parent() == self:
			remove_child(m)
		m.free()


func player(m: Node) -> Player:
	return m.call(&"get_player") as Player


func stats(m: Node) -> Dictionary:
	return m.call(&"get_stats") as Dictionary


func hits(m: Node) -> int:
	return int(stats(m).get("hit", -1))


func add(m: Node, type: String, center: Vector3, size: float = -1.0) -> int:
	return int(m.call(&"add_terrain", type, center, size))


func patches(m: Node) -> Array:
	return m.call(&"get_terrain_patches") as Array


func patch(m: Node, id: int) -> Dictionary:
	for v: Variant in patches(m):
		var d: Dictionary = v as Dictionary
		if d != null and int(d.get("id", -1)) == id:
			return d
	return {}


func state_of(m: Node, id: int) -> String:
	return str(patch(m, id).get("state", ""))


func floor_at(m: Node, x: float, z: float) -> String:
	return str(m.call(&"get_floor_type", x, z))


func ground(m: Node, x: float, z: float) -> float:
	return float(m.call(&"get_ground_height", x, z))


func walkable(m: Node, x: float, z: float) -> bool:
	return bool(m.call(&"is_walkable", x, z))


## Espera a mudanca `id` ficar ativa (aviso + margem). false se nao ficou.
func wait_active(m: Node, id: int, elo: String) -> bool:
	await wait_until(func() -> bool: return state_of(m, id) == "active", warn_s(elo) + 1.0)
	return state_of(m, id) == "active"


func wait_round(m: Node, r: int, seconds: float) -> bool:
	await wait_until(func() -> bool: return int(m.call(&"get_round")) >= r, seconds)
	return int(m.call(&"get_round")) >= r


func rect_of(d: Dictionary, key: String) -> Rect2:
	var v: Variant = d.get(key, null)
	if v is Rect2:
		return v as Rect2
	fail_test("contrato: get_terrain_patches()[%s] sem Rect2 (%s)" % [key, d])
	return Rect2()


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# --- log --------------------------------------------------------------------------------

func events(name: String) -> Array[Dictionary]:
	return Log.find("reflexo", name)


func data_of(e: Dictionary) -> Dictionary:
	return e.get("data", {}) as Dictionary


func event_for(name: String, id: int) -> Dictionary:
	for e: Dictionary in events(name):
		if int(data_of(e).get("id", -999)) == id:
			return e
	return {}


## Rect2 de um array [x, z, w, d] do log.
func arr_rect(a: Variant) -> Rect2:
	var arr: Array = a as Array
	if arr == null or arr.size() < 4:
		return Rect2(INF, INF, 0.0, 0.0)
	return Rect2(float(arr[0]), float(arr[1]), float(arr[2]), float(arr[3]))


func arr_v2(a: Variant) -> Vector2:
	var arr: Array = a as Array
	if arr == null or arr.size() < 2:
		return Vector2(INF, INF)
	return Vector2(float(arr[0]), float(arr[1]))


## Quadro de fisica do log reflexo/round do turno `r` (-1 se nao houve).
func round_frame(r: int) -> int:
	for e: Dictionary in events("round"):
		if int(data_of(e).get("round", -1)) == r:
			return int(e.get("frame", -1))
	return -1


# --- geometria --------------------------------------------------------------------------

## Distancia (chao) do ponto ao retangulo (0 dentro).
static func rect_dist(p: Vector2, r: Rect2) -> float:
	var dx: float = maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dz: float = maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dz).length()


## Rotas de fuga a partir de `p`: Vector2i(livres, da arena).
func escape_routes(p: Vector2, blockers: Array[Rect2], length: float) -> Vector2i:
	var free: int = 0
	var inside: int = 0
	var lim: float = ARENA_HALF - body()
	var steps: int = ceili(length / ESCAPE_STEP)
	for k: int in ESCAPE_DIRS:
		var a: float = TAU * float(k) / float(ESCAPE_DIRS)
		var d: Vector2 = Vector2(cos(a), sin(a))
		var tip: Vector2 = p + d * length
		if absf(tip.x) > lim or absf(tip.y) > lim:
			continue
		inside += 1
		var ok: bool = true
		for i: int in steps + 1:
			var q: Vector2 = p + d * length * float(i) / float(steps)
			for r: Rect2 in blockers:
				if rect_dist(q, r) <= body():
					ok = false
					break
			if not ok:
				break
		if ok:
			free += 1
	return Vector2i(free, inside)


func count_nodes(n: Node) -> int:
	var c: int = 1
	for ch: Node in n.get_children():
		c += count_nodes(ch)
	return c


# --- visual -----------------------------------------------------------------------------

static func materials_of(mi: MeshInstance3D) -> Array[Material]:
	var out: Array[Material] = []
	if mi.material_override != null:
		out.append(mi.material_override)
	if mi.mesh != null:
		for s: int in mi.mesh.get_surface_count():
			var o: Material = mi.get_surface_override_material(s)
			if o != null:
				out.append(o)
			var mm: Material = mi.mesh.surface_get_material(s)
			if mm != null:
				out.append(mm)
	return out


## MeshInstance3D visiveis dentro de `node` que usam `mat`.
static func meshes_using(node: Node, mat: Material) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node == null or mat == null:
		return out
	var all: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		all.append(node)
	for n: Node in all:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null and materials_of(mi).has(mat):
			out.append(mi)
	return out


static func world_aabb(mi: MeshInstance3D) -> AABB:
	return mi.global_transform * mi.get_aabb()


## Alguma das malhas cobre o retangulo (>= 90% de cada lado, centro a <= 0,25 m).
static func any_covers(list: Array[MeshInstance3D], r: Rect2) -> bool:
	for mi: MeshInstance3D in list:
		var b: AABB = world_aabb(mi)
		var c: Vector2 = Vector2(b.get_center().x, b.get_center().z)
		if b.size.x >= 0.9 * r.size.x and b.size.z >= 0.9 * r.size.y and c.distance_to(r.get_center()) <= 0.25:
			return true
	return false


static func luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## Distancia de matiz ao vermelho, em graus (0..180).
static func hue_from_red_deg(c: Color) -> float:
	var h: float = c.h * 360.0
	return minf(h, 360.0 - h)


static func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
