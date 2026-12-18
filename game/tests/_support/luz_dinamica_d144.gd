extends "res://tests/_support/projeteis_vfx.gd"
## Apoio dos testes do D-144 (luz dinamica nos efeitos + consulta de luz LightField).
## Contrato: tests/CONTRATO_luz_dinamica_d144.md. Scripts carregados por caminho: arquivo
## ausente vira falha "contrato:", nunca erro de parse.

const POOL_SCRIPT: String = "res://src/core/dynamic_lights.gd"
const FIELD_SCRIPT: String = "res://src/core/light_field.gd"
const PARAMS_SCRIPT: String = "res://src/core/dynamic_light_params.gd"
const DATA_PATH: String = "res://data/luz_dinamica.tres"
const POOL_NODE: String = "LuzesDinamicas"
const FRAME: float = 1.0 / 60.0
const EPS: float = 0.001
## "Graficos no minimo" = todas estas opcoes desligadas (o vsync nao conta).
const MINIMAL_KEYS: PackedStringArray = ["sun_shadows", "sky", "dof", "motion_blur", "glow", "volumetric_fog"]
const ABILITY_KINDS: PackedStringArray = [
	"ability_q", "ability_w", "ability_e", "ability_r", "ability_d", "ability_f",
]
const PROJECTILE_KINDS: PackedStringArray = ["projectile_hero", "projectile_enemy"]
const IMPACT_KINDS: PackedStringArray = ["impact_hero", "impact_enemy"]
const POOL_API: PackedStringArray = [
	"get_capacity", "get_render_capacity", "get_lights", "get_active_count", "get_visible_count",
	"count_kind", "light_for", "flash", "follow", "release", "tick", "light_at", "warm_up",
]
const FIELD_API: PackedStringArray = [
	"bind_hero", "bind_pool", "bind_day_night", "sample", "hero_light_at", "effects_light_at", "sun_light",
]


func after_each() -> void:
	super.after_each()
	if ResourceLoader.exists(FIELD_SCRIPT):
		var s: GDScript = load(FIELD_SCRIPT) as GDScript
		if s != null and s.has_method(&"set_current"):
			s.call(&"set_current", null)


func all_kind_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	out.append_array(ABILITY_KINDS)
	out.append_array(PROJECTILE_KINDS)
	out.append_array(IMPACT_KINDS)
	return out


func params() -> Resource:
	var s: GDScript = need_script(PARAMS_SCRIPT)
	if s == null or not need_method_static(s, "get_default"):
		return null
	var p: Resource = s.call(&"get_default") as Resource
	if p == null:
		fail_test("contrato: DynamicLightParams.get_default() devolve null (falta %s?)" % DATA_PATH)
	return p


func need_method_static(s: GDScript, method: String) -> bool:
	if not s.has_method(StringName(method)):
		fail_test("contrato: %s nao tem a funcao estatica %s()" % [s.resource_path, method])
		return false
	return true


func kind_res(p: Resource, id: String) -> Resource:
	if p == null or not need_method(p, "find_kind"):
		return null
	var k: Resource = p.call(&"find_kind", StringName(id)) as Resource
	if k == null:
		fail_test("contrato D-144: data/luz_dinamica.tres sem o tipo de luz \"%s\"" % id)
	return k


## Pool de luzes sob um no novo na arvore (o jogo de verdade monta o dele no modo).
func make_pool() -> Node3D:
	var s: GDScript = need_script(POOL_SCRIPT)
	if s == null or not need_method_static(s, "attach"):
		return null
	var host: Node3D = Node3D.new()
	add_child_autofree(host)
	var pool: Node3D = s.call(&"attach", host) as Node3D
	if pool == null:
		fail_test("contrato: DynamicLights.attach(host) deve devolver o no do pool (Node3D)")
		return null
	for meth: String in POOL_API:
		if not need_method(pool, meth):
			return null
	return pool


## Campo de luz novo, instalado como o atual; liga o pool quando dado.
func make_field(pool: Object = null) -> RefCounted:
	var s: GDScript = need_script(FIELD_SCRIPT)
	if s == null:
		return null
	for meth: String in ["set_current", "current", "light_at"]:
		if not need_method_static(s, meth):
			return null
	var f: RefCounted = s.new() as RefCounted
	if f == null:
		fail_test("contrato: LightField deve ser RefCounted com new() sem argumentos")
		return null
	for meth: String in FIELD_API:
		if not need_method(f, meth):
			return null
	s.call(&"set_current", f)
	if pool != null:
		f.call(&"bind_pool", pool)
	return f


func field_light_at(pos: Vector3) -> float:
	var s: GDScript = need_script(FIELD_SCRIPT)
	if s == null or not need_method_static(s, "light_at"):
		return NAN
	return float(s.call(&"light_at", pos))


func step(pool: Object, seconds: float) -> void:
	var n: int = ceili(seconds / FRAME)
	for i: int in n:
		pool.call(&"tick", FRAME)


## Luz omni de teste na arvore (a luz da heroina nos testes unitarios do campo).
func make_omni(pos: Vector3, energy: float, rng: float) -> OmniLight3D:
	var host: Node3D = Node3D.new()
	add_child_autofree(host)
	var l: OmniLight3D = OmniLight3D.new()
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 0.8
	host.add_child(l)
	l.global_position = pos
	return l


func count_omni(root: Node) -> int:
	var n: int = 1 if root is OmniLight3D else 0
	for c: Node in root.get_children():
		n += count_omni(c)
	return n


static func xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func set_graphics_minimal(on: bool) -> void:
	var gs: Object = (load("res://src/core/graphics_settings.gd") as GDScript).call(&"shared") as Object
	for k: String in MINIMAL_KEYS:
		gs.call(&"set_enabled", k, not on)


## Modo do Kiting para os testes de integracao (heroina parada, inimigos passivos).
func kiting_mode(extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]],
		"enemies_passive": true, "map_seed": 1001, "pickups": false}
	cfg.merge(extra, true)
	var m: Node = spawn_mode(KITING, cfg)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_player", "get_day_night", "get_dynamic_lights"]:
		if not need_method(m, meth):
			return null
	return m
