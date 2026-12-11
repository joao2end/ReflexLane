extends "res://tests/_support/contract_test.gd"
## D-085 (substitui as rampas/plato e o "terreno que muda por turno" da D-079): apoio dos testes
## da estrada do Reflexo (tests/CONTRATO_terreno_reflexo.md). Nao e teste (nao comeca com test_):
## dados, construcao do modo, elementos da estrada, eixos da estrada, log e geometria.

const Perigos = preload("res://tests/_support/perigos_reflexo.gd")
const SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const DATA: String = "res://data/terreno_reflexo.tres"
const TERRAIN_SCRIPT: String = "res://src/modes/reflexo/reflexo_terrain.gd"
const SKILL_SCRIPT: String = "res://src/modes/reflexo/reflexo_skill.gd"
const NODE_NAME: String = "TerrenoDinamico"
## No visual do piso que corre (MeshInstance3D com o ShaderMaterial da estrada).
const ROAD_NODE: String = "Estrada"
## Uniform do shader da estrada que recebe o deslocamento (m).
const ROAD_UNIFORM: String = "road_offset"
const TYPES: PackedStringArray = ["buraco", "molhado", "pegajoso", "barreira", "rampa"]
## Tipos que bloqueiam a passagem no chao (contam para a regra do corredor livre).
const BLOCKERS: PackedStringArray = ["buraco", "barreira"]
## Campo de tamanho de cada tipo: [atravessado (largura da estrada), ao longo da estrada].
const SIZE_FIELDS: Dictionary = {
	"buraco": ["hole_size", "hole_size"], "molhado": ["wet_size", "wet_size"],
	"pegajoso": ["sticky_size", "sticky_size"], "barreira": ["barrier_width", "barrier_depth"],
	"rampa": ["ramp_width", "ramp_length"],
}
const MATERIAL_FIELD: Dictionary = {
	"buraco": "hole_material", "molhado": "wet_material", "pegajoso": "sticky_material",
	"barreira": "barrier_material", "rampa": "ramp_material",
}
const ELO_FIELDS: PackedStringArray = ["road_speed", "spawn_interval", "types"]
const GLOBAL_FIELDS: PackedStringArray = [
	"spawn_distance", "despawn_distance", "first_spawn_seconds", "turn_interval_factor", "min_spawn_interval",
	"escape_gap_min", "hole_size", "wet_size", "sticky_size", "barrier_width", "barrier_depth", "barrier_height",
	"ramp_width", "ramp_length", "ramp_height", "jump_apex", "air_control",
	"wet_inertia", "sticky_factor", "road_tile_length",
	"road_material", "wet_material", "sticky_material", "hole_material", "hole_rim_material",
	"barrier_material", "ramp_material",
]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_stats", "get_state", "get_round", "get_terrain_setting", "add_terrain",
	"get_terrain_patches", "get_floor_type", "get_ground_height", "is_walkable",
	"get_road_offset", "get_road_speed", "get_road_direction",
]
## Metade do lado da area de jogo do Reflexo (36 x 36 m).
const ARENA_HALF: float = 18.0
const Y_TOL: float = 0.05


func before_each() -> void:
	super()
	Log.clear_buffer()


# --- tempo ------------------------------------------------------------------------------

func tps() -> float:
	return float(Engine.physics_ticks_per_second)


func dt() -> float:
	return 1.0 / tps()


func frames_of(seconds: float) -> int:
	return ceili(seconds * tps() - 0.0001)


## Espera exatamente `n` frames de fisica (wait_physics_frames do GUT 9.7 espera n + 1).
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
		fail_test("contrato: falta %s (dados da estrada por elo)" % DATA)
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


## Como `g`, mas devolve NAN sem falhar o teste se o dado nao existir (dados da D-100 ainda por
## implementar: so o teste de dados da D-100 cobra a falta).
func g_opt(field: String) -> float:
	var t: Resource = table()
	if t == null or not (field in t):
		return NAN
	return float(t.get(field))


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


func road_speed_of(elo: String) -> float:
	return e_num(elo, "road_speed")


## [atravessado, ao longo] do tipo, pelos dados.
func dims(type: String) -> Vector2:
	var f: Array = SIZE_FIELDS[type]
	return Vector2(g(str(f[0])), g(str(f[1])))


## Maior meia-profundidade (ao longo da estrada) entre os tipos.
func max_half_depth() -> float:
	var m: float = 0.0
	for t: String in TYPES:
		m = maxf(m, dims(t).y * 0.5)
	return m


## Maior meia-largura (atravessada) entre os bloqueios.
func max_half_blocker() -> float:
	var m: float = 0.0
	for t: String in BLOCKERS:
		m = maxf(m, dims(t).x * 0.5)
	return m


# --- salto com gravidade fixa (D-097) ----------------------------------------------------

## Espera usada quando falta jump_gravity (o teste ja falhou pela falta do dado).
const AIR_FALLBACK_SECONDS: float = 3.0


## D-097: a decolagem sai do topo da rampa (altura ramp_height) com a velocidade vertical da
## subida: inclinacao x (estrada + quanto ela anda contra a estrada); depois so a gravidade
## fixa jump_gravity (m/s^2); D-100: limitada por jump_vy_max. Tempo no ar e pico saem da fisica (substituem jump_seconds).
func takeoff_vy(road: float, hero: float = 0.0) -> float:
	var v: float = g("ramp_height") / g("ramp_length") * (road + hero)
	## D-100: teto da velocidade vertical (dado jump_vy_max). Sem o dado ainda, sem teto (o teste
	## de dados `test_d100_dados_do_teto_do_salto` mostra a falta).
	var cap: float = g_opt("jump_vy_max")
	return v if is_nan(cap) else minf(v, cap)


## Tempo no ar (s) de um salto do topo da rampa com a estrada a `road` e a heroina andando
## `hero` m/s contra a estrada.
func air_s(road: float, hero: float = 0.0) -> float:
	var v0: float = takeoff_vy(road, hero)
	var gg: float = g("jump_gravity")
	var h: float = g("ramp_height")
	if is_nan(gg) or gg <= 0.0 or is_nan(v0) or is_nan(h):
		## sem o dado o teste ja falhou (g); devolve uma espera finita para nao travar
		return AIR_FALLBACK_SECONDS
	return (v0 + sqrt(v0 * v0 + 2.0 * gg * h)) / gg


## Pico (m, acima do chao) do mesmo salto.
func air_peak(road: float, hero: float = 0.0) -> float:
	var v0: float = takeoff_vy(road, hero)
	return g("ramp_height") + v0 * v0 / (2.0 * g("jump_gravity"))


## Dados completos (sem eles as esperas viram NAN).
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

## Modo Reflexo com a estrada "manual" (padrao destes testes: a estrada corre, mas so nascem
## os elementos de add_terrain), sem perigos, sem cartas e sem limite de acertos.
## `cfg` sobrescreve. `raw`: sem os padroes (testa o padrao do modo).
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


func floor_at(m: Node, x: float, z: float) -> String:
	return str(m.call(&"get_floor_type", x, z))


func ground(m: Node, x: float, z: float) -> float:
	return float(m.call(&"get_ground_height", x, z))


func walkable(m: Node, x: float, z: float) -> bool:
	return bool(m.call(&"is_walkable", x, z))


func road_offset(m: Node) -> float:
	return float(m.call(&"get_road_offset"))


func road_speed(m: Node) -> float:
	return float(m.call(&"get_road_speed"))


func wait_round(m: Node, r: int, seconds: float) -> bool:
	await wait_until(func() -> bool: return int(m.call(&"get_round")) >= r, seconds)
	return int(m.call(&"get_round")) >= r


func rect_of(d: Dictionary, key: String = "rect") -> Rect2:
	var v: Variant = d.get(key, null)
	if v is Rect2:
		return v as Rect2
	fail_test("contrato: get_terrain_patches()[%s] sem Rect2 (%s)" % [key, d])
	return Rect2()


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func airborne(p: Player) -> bool:
	if not need_method(p, "is_airborne"):
		return false
	return bool(p.call(&"is_airborne"))


# --- eixos da estrada -------------------------------------------------------------------

## Sentido em que a estrada corre (unitario no chao).
func dir2(m: Node) -> Vector2:
	var d: Vector3 = m.call(&"get_road_direction") as Vector3
	return Vector2(d.x, d.z).normalized()


## Eixo atravessado (perpendicular ao sentido da estrada).
func cross2(m: Node) -> Vector2:
	var d: Vector2 = dir2(m)
	return Vector2(-d.y, d.x)


## Ponto do chao com coordenada `s` ao longo da estrada e `c` atravessada.
func at(m: Node, s: float, c: float) -> Vector3:
	var p: Vector2 = dir2(m) * s + cross2(m) * c
	return Vector3(p.x, 0.0, p.y)


func along_of(m: Node, p: Vector2) -> float:
	return p.dot(dir2(m))


func cross_of(m: Node, p: Vector2) -> float:
	return p.dot(cross2(m))


## Faixa [min, max] do retangulo projetado no eixo `axis`.
static func span(r: Rect2, axis: Vector2) -> Vector2:
	var a: float = r.position.dot(axis)
	var lo: float = a
	var hi: float = a
	for corner: Vector2 in [r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y), r.end]:
		var v: float = corner.dot(axis)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	return Vector2(lo, hi)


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


## Maior intervalo livre (eixo atravessado) para o CENTRO do jogador dentro da arena, com os
## bloqueios `spans` (faixas atravessadas) crescidos de `grow` dos dois lados.
static func widest_gap(spans: Array[Vector2], grow: float, lo: float, hi: float) -> float:
	var list: Array[Vector2] = []
	for s: Vector2 in spans:
		list.append(Vector2(s.x - grow, s.y + grow))
	list.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var best: float = 0.0
	var cur: float = lo
	for s: Vector2 in list:
		if s.x > cur:
			best = maxf(best, minf(s.x, hi) - cur)
		cur = maxf(cur, s.y)
		if cur >= hi:
			break
	if cur < hi:
		best = maxf(best, hi - cur)
	return best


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


static func top_of(list: Array[MeshInstance3D]) -> float:
	var top: float = -INF
	for mi: MeshInstance3D in list:
		top = maxf(top, world_aabb(mi).end.y)
	return top


static func luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## Distancia de matiz ao vermelho, em graus (0..180).
static func hue_from_red_deg(c: Color) -> float:
	var h: float = c.h * 360.0
	return minf(h, 360.0 - h)


static func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
