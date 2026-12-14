extends "res://tests/_support/terreno_reflexo.gd"
## D-109: apoio dos testes das levas, do movimento, das habilidades e dos obstaculos do Reflexo
## com a estrada (tests/CONTRATO_levas_reflexo.md). Nao e teste: dados, log das levas, medidas
## de velocidade quadro a quadro.

const WAVES_DATA: String = "res://data/levas_reflexo.tres"
const PATTERNS_DATA: String = "res://data/padroes_reflexo.tres"
const KIT_DATA: String = "res://data/kit_jogavel.tres"
const KITING_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const WAVE_FIELDS: PackedStringArray = ["wave_seconds", "breather_seconds", "hazard_first_wave", "banner_format", "steps"]
const STEP_KEYS: PackedStringArray = ["speed", "interval", "max_blocked", "mix", "skills"]
const MOVE_FIELDS: PackedStringArray = [
	"move_accel_seconds", "move_decel_seconds", "lean_max_deg", "air_steer",
]
const FLOOR_FIELDS: PackedStringArray = [
	"sticky_hold_factor", "sticky_release_seconds", "barrier_knockback", "barrier_stagger_seconds",
	"hole_fall_seconds", "hole_fall_depth",
]
const NEEDS: PackedStringArray = ["pulo", "gancho", "investida"]
const WAVE_MODE_METHODS: PackedStringArray = ["get_wave", "is_breather", "get_wave_level"]
## Propostas do contrato: os testes de comportamento usam o dado quando ele existe e, sem ele, a
## proposta (assim o vermelho mostra o comportamento que falta; os testes test_dados_* cobram os
## dados). Nunca usadas quando o dado existe.
const PROPOSAL: Dictionary = {
	"move_accel_seconds": 0.12, "move_decel_seconds": 0.08, "lean_max_deg": 8.0, "air_steer": 0.3,
	"sticky_hold_factor": 0.2, "sticky_release_seconds": 0.6, "barrier_knockback": 0.6,
	"barrier_stagger_seconds": 0.25, "hole_fall_seconds": 0.4, "hole_fall_depth": 1.2,
	"r_hook_swing_deg": 25.0, "r_hook_swing_period": 2.2, "e_dash_carry_distance": 0.35,
	"e_dash_carry_seconds": 0.15,
	"wave_seconds": 12.0, "breather_seconds": 2.5, "hazard_first_wave": 3.0,
}
const PROPOSAL_STEPS: Array = [
	{"speed": 0.0, "interval": 1.2, "max_blocked": 1, "mix": 1, "skills": 0},
	{"speed": 0.15, "interval": 1.1, "max_blocked": 1, "mix": 2, "skills": 0},
	{"speed": 0.3, "interval": 1.0, "max_blocked": 2, "mix": 2, "skills": 1},
	{"speed": 0.45, "interval": 0.95, "max_blocked": 2, "mix": 3, "skills": 1},
	{"speed": 0.6, "interval": 0.9, "max_blocked": 3, "mix": 3, "skills": 1},
	{"speed": 0.8, "interval": 0.85, "max_blocked": 3, "mix": 4, "skills": 2},
	{"speed": 1.0, "interval": 0.8, "max_blocked": 4, "mix": 4, "skills": 2},
]


## Global de terreno_reflexo.tres (ou a proposta, sem falhar).
func g2(field: String) -> float:
	var t: Resource = table()
	if t != null and field in t:
		return float(t.get(field))
	return float(PROPOSAL[field])


## Campo do kit (ou a proposta, sem falhar).
func k2(field: String) -> float:
	var k: Resource = kit()
	if k != null and field in k:
		return float(k.get(field))
	return float(PROPOSAL[field])


func has_waves_data() -> bool:
	return ResourceLoader.exists(WAVES_DATA)


# --- dados ----------------------------------------------------------------------------

func waves() -> Resource:
	if not ResourceLoader.exists(WAVES_DATA):
		fail_test("contrato D-109: falta %s (dados das levas)" % WAVES_DATA)
		return null
	var w: Resource = ResourceLoader.load(WAVES_DATA, "", ResourceLoader.CACHE_MODE_IGNORE)
	if w == null:
		fail_test("contrato D-109: %s nao carrega" % WAVES_DATA)
		return null
	for f: String in WAVE_FIELDS:
		if not need_prop(w, f):
			return null
	return w


func wv(field: String) -> float:
	if not has_waves_data():
		return float(PROPOSAL[field])
	var w: Resource = waves()
	return float(w.get(field)) if w != null else NAN


func steps() -> Array:
	if not has_waves_data():
		return PROPOSAL_STEPS
	var w: Resource = waves()
	if w == null:
		return []
	var s: Array = w.get("steps") as Array
	for v: Variant in s:
		var d: Dictionary = v as Dictionary
		if d == null:
			fail_test("contrato D-109: steps tem item que nao e Dictionary")
			return []
		for k: String in STEP_KEYS:
			if not d.has(k):
				fail_test("contrato D-109: degrau sem '%s' (%s)" % [k, d])
				return []
	return s


func kit() -> Resource:
	var k: Resource = ResourceLoader.load(KIT_DATA, "", ResourceLoader.CACHE_MODE_IGNORE)
	if k == null:
		fail_test("falta %s" % KIT_DATA)
	return k


func kv(field: String) -> float:
	return num(kit(), field)


## Dado do kit opcional (0 sem ele: testes antigos continuam como hoje ate o dado existir).
func kv_opt(field: String) -> float:
	var k: Resource = kit()
	if k == null or not (field in k):
		return 0.0
	return float(k.get(field))


func move_ok() -> bool:
	var t: Resource = table()
	if t == null:
		return false
	for f: String in MOVE_FIELDS:
		if not need_prop(t, f):
			return false
	return true


func floors_ok() -> bool:
	var t: Resource = table()
	if t == null:
		return false
	for f: String in FLOOR_FIELDS:
		if not need_prop(t, f):
			return false
	return true


## Valores efetivos do degrau `level` para o elo (o que o log `wave` traz).
func eff_speed(elo: String, level: int) -> float:
	var st: Array = steps()
	if st.is_empty():
		return NAN
	var d: Dictionary = st[clampi(level, 0, st.size() - 1)]
	return e_num(elo, "road_speed") + float(d["speed"]) * (e_num(elo, "road_speed_max") - e_num(elo, "road_speed"))


func eff_interval(elo: String, level: int) -> float:
	var st: Array = steps()
	if st.is_empty():
		return NAN
	var d: Dictionary = st[clampi(level, 0, st.size() - 1)]
	return maxf(e_num(elo, "spawn_interval") * float(d["interval"]), g("min_spawn_interval"))


func eff_max_blocked(elo: String, level: int) -> int:
	var st: Array = steps()
	if st.is_empty():
		return -1
	var d: Dictionary = st[clampi(level, 0, st.size() - 1)]
	## D-112: com a estrada sempre de 5 faixas, o teto por elo vem do dado `max_blocked_lanes`
	## (quando existe); sem ele, o teto antigo lane_count - 1.
	var cap: int = int(e_num(elo, "lane_count")) - 1
	var e: Resource = entry(elo)
	if e != null and "max_blocked_lanes" in e:
		cap = mini(cap, int(e.get("max_blocked_lanes")))
	return mini(int(d["max_blocked"]), cap)


func eff_mix(elo: String, level: int) -> int:
	var st: Array = steps()
	if st.is_empty():
		return -1
	var d: Dictionary = st[clampi(level, 0, st.size() - 1)]
	var n: int = 0
	for t: String in e_types(elo):
		if t != "rampa":
			n += 1
	return mini(int(d["mix"]), n)


# --- modo com levas -------------------------------------------------------------------

## Modo "auto" com levas (padrao), jogador parado em s = 2 (perto da camera), sem perigos.
func wave_mode(cfg: Dictionary, autofree: bool = true) -> Node:
	var full: Dictionary = {"elo": "ouro", "terrain": "auto", "seed": 7, "player_pos": [0, 0, 2]}
	full.merge(cfg, true)
	var m: Node = await mode(full, autofree)
	if m == null:
		return null
	for meth: String in WAVE_MODE_METHODS:
		if not need_method(m, meth):
			if not autofree:
				drop(m)
			return null
	return m


func wave_events() -> Array[Dictionary]:
	return events("wave")


func breather_events() -> Array[Dictionary]:
	return events("breather")


func frame_of(e: Dictionary) -> int:
	return int(e.get("frame", -1))


## Quadro do log `wave` da leva n (-1 se nao houve).
func wave_frame(n: int) -> int:
	for e: Dictionary in wave_events():
		if int(data_of(e).get("wave", -1)) == n:
			return frame_of(e)
	return -1


func wave_data(n: int) -> Dictionary:
	for e: Dictionary in wave_events():
		if int(data_of(e).get("wave", -1)) == n:
			return data_of(e)
	return {}


func breather_frame(next_wave: int) -> int:
	for e: Dictionary in breather_events():
		if int(data_of(e).get("next_wave", -1)) == next_wave:
			return frame_of(e)
	return -1


## Leva (pelo log) do quadro `f`: [leva, no respiro?]. [0, false] antes da primeira.
func wave_at_frame(f: int) -> Array:
	var cur: int = 0
	var breather: bool = false
	var marks: Array[Array] = []
	for e: Dictionary in wave_events():
		marks.append([frame_of(e), int(data_of(e).get("wave", 0)), false])
	for e: Dictionary in breather_events():
		marks.append([frame_of(e), int(data_of(e).get("next_wave", 0)), true])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for mk: Array in marks:
		if int(mk[0]) <= f:
			cur = int(mk[1])
			breather = bool(mk[2])
	return [cur, breather]


func visible_labels(root: Node) -> Array[Label]:
	var out: Array[Label] = []
	for n: Node in root.find_children("*", "Label", true, false):
		var l: Label = n as Label
		if l.is_visible_in_tree():
			out.append(l)
	return out


func banner_text(root: Node, needle: String) -> String:
	for l: Label in visible_labels(root):
		if l.text.contains(needle):
			return l.text
	return ""


## Biblioteca de padroes: id -> Dictionary.
func library() -> Dictionary:
	var out: Dictionary = {}
	var lib: Resource = load(PATTERNS_DATA)
	if lib == null or not ("patterns" in lib):
		fail_test("falta %s" % PATTERNS_DATA)
		return out
	for v: Variant in lib.get("patterns") as Array:
		var d: Dictionary = v as Dictionary
		if d != null:
			out[str(d.get("id", ""))] = d
	return out


# --- medidas --------------------------------------------------------------------------

## Grava a posicao da heroina por `frames` quadros (a primeira e a de agora).
func record(p: Node3D, frames: int) -> Array[Vector3]:
	var out: Array[Vector3] = [p.global_position]
	for i: int in frames:
		await tick_frames(1)
		out.append(p.global_position)
	return out


## Passos no chao (m) entre amostras.
static func steps_of(track: Array[Vector3]) -> Array[float]:
	var out: Array[float] = []
	for i: int in range(1, track.size()):
		out.append(Vector2(track[i].x - track[i - 1].x, track[i].z - track[i - 1].z).length())
	return out


## Velocidade no chao (m/s) entre a amostra i-1 e i.
func vel_at(track: Array[Vector3], i: int) -> Vector2:
	return Vector2(track[i].x - track[i - 1].x, track[i].z - track[i - 1].z) * tps()


func full_step(p: Player) -> float:
	return p.current_move_speed() * dt()
