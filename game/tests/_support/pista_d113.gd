extends "res://tests/_support/projeteis_d110.gd"
## D-113 (muda D-085/D-091/D-097, redireciona D-109/D-110/D-112): apoio dos testes da pista
## montada do Reflexo (tests/CONTRATO_pista_d113.md). Nao e teste (nao comeca com test_).
## Eixos: `s` ao longo do sentido da estrada (ROAD_DIRECTION, para a camera), `c` atravessado.
## "Progresso" = metros andados pela pista a partir da origem dela: progresso = origem - s
## (frente/horizonte = progresso maior).

const Flow113 = preload("res://src/ui/flow.gd")
const PISTA_DATA: String = "res://data/pista_reflexo.tres"
const PISTA_SCRIPT: String = "res://src/core/pista_reflexo.gd"
const PISTA_FIELDS: PackedStringArray = [
	"pace", "lead_in", "tide_speed", "tide_start_gap", "tide_push", "tide_hit_cooldown",
	"min_barriers", "min_holes", "min_hazards", "active_ahead", "active_behind", "min_free_lanes",
]
const TRACK_METHODS: PackedStringArray = [
	"get_track", "get_track_rings", "get_track_length", "get_section_count", "get_section_range",
	"get_track_origin", "get_progress", "get_tide_progress",
]
## Proposta do testador (usada pelos testes de comportamento quando o dado ainda nao existe;
## o teste de dados cobra a falta). Arrays: indice 0 = trecho 1; depois do fim vale o ultimo.
const PISTA_PROPOSAL: Dictionary = {
	"pace": 3.2, "lead_in": 8.0,
	"tide_speed": [1.2, 1.4, 1.6, 1.8, 2.0, 2.2, 2.4, 2.6],
	"tide_start_gap": 10.0, "tide_push": 3.0, "tide_hit_cooldown": 1.0,
	"min_barriers": [3, 4, 4, 5, 5, 6], "min_holes": [1, 2, 2, 3, 3, 3], "min_hazards": [0, 3, 4, 5, 6, 6],
	"active_ahead": 34.0, "active_behind": 8.0, "min_free_lanes": 2,
}
## D-113 (5): a estrada tem 22,5 m em toda a pista (D-112) e pelo menos 2 faixas livres fora dos
## trechos de habilidade.
const D113_LANES: int = 5
const D113_LANE_W: float = 4.5
const D113_HALF: float = 11.25
const D113_MIN_FREE: int = 2
## Faixa livre numa linha: nenhum bloqueio cobrindo o miolo da faixa (folga de 5 cm nas bordas).
const LANE_EDGE: float = 0.05
## Tela de referencia (16:9) e grade de amostras para a "area andavel na tela".
const SCREEN: Vector2 = Vector2(1920.0, 1080.0)
const GRID_X: int = 16
const GRID_Y: int = 9
## Nevoa "clara" (D-098: so no horizonte).
const FOG_CLEAR: float = 0.5
## Robo andador: quanto adiante mira (m de progresso), de quanto em quanto reavalia (quadros) e
## quanto olha a frente para escolher a faixa (m).
const WALK_AHEAD: float = 6.0
const WALK_EVERY: int = 6
const WALK_LOOK: float = 10.0
## Folga para "ela esta encostada num obstaculo parado" (o unico motivo valido para nao andar).
const STATIC_BLOCK_PAD: float = 0.3


func after_all() -> void:
	await wait_physics_frames(10)


# --- dados ----------------------------------------------------------------------------

func pista() -> Resource:
	if not ResourceLoader.exists(PISTA_DATA):
		return null
	return load(PISTA_DATA)


func has_pista_data() -> bool:
	var p: Resource = pista()
	if p == null:
		return false
	for f: String in PISTA_FIELDS:
		if not (f in p):
			return false
	return true


## Valor do dado (ou a proposta sem falhar).
func pv(field: String) -> Variant:
	var p: Resource = pista()
	if p != null and field in p:
		return p.get(field)
	return PISTA_PROPOSAL[field]


## Valor por trecho `n` (1 = o primeiro) de um campo array; depois do fim vale o ultimo.
func pv_at(field: String, n: int) -> float:
	var a: Variant = pv(field)
	var size: int = a.size()
	if size == 0:
		return NAN
	return float(a[clampi(n - 1, 0, size - 1)])


func section_len() -> float:
	return wv("wave_seconds") * float(pv("pace"))


func breather_len() -> float:
	return wv("breather_seconds") * float(pv("pace"))


## Faixa de progresso [inicio, fim] das ameacas do trecho `n` (contrato): o trecho 1 comeca em
## lead_in e cada trecho e seguido de um respiro de breather_len.
func expected_range(n: int) -> Vector2:
	var a: float = float(pv("lead_in")) + float(n - 1) * (section_len() + breather_len())
	return Vector2(a, a + section_len())


# --- modo -----------------------------------------------------------------------------

## Partida de verdade do Reflexo (configuracao do menu: Flow.play_extra), com semente e sem
## limite de acertos. `extra` sobrescreve (ex.: augments, wave_start, spawn).
func game_mode(elo: String, seed_value: int, extra: Dictionary = {}, autofree: bool = false) -> Node:
	var cfg: Dictionary = Flow113.play_extra("reflexo")
	cfg["seed"] = seed_value
	cfg["max_hits"] = 100000
	cfg.merge(extra, true)
	var m: Node = Flow113.build_mode("reflexo", elo, cfg)
	if m == null:
		fail_test("Flow.build_mode('reflexo') devolveu nulo")
		return null
	m.set("auto_navigate", false)
	if autofree:
		add_child_autofree(m)
	else:
		add_child(m)
	await wait_physics_frames(2)
	return m


func has_track(m: Node) -> bool:
	if m == null:
		return false
	for meth: String in TRACK_METHODS:
		if not m.has_method(meth):
			return false
	return true


func need_track(m: Node) -> bool:
	if m == null:
		return false
	for meth: String in TRACK_METHODS:
		if not need_method(m, meth):
			return false
	return true


func track(m: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in m.call(&"get_track") as Array:
		out.append(v as Dictionary)
	return out


func origin_s(m: Node) -> float:
	return float(m.call(&"get_track_origin"))


## Progresso (m) de um ponto do chao: com a API da pista, origem - s; sem ela (main antigo),
## a partir do `s` de referencia `s0`.
func prog_of(m: Node, p: Vector2, s0: float = 0.0) -> float:
	if has_track(m):
		return origin_s(m) - along_of(m, p)
	return s0 - along_of(m, p)


## Faixa [frente_min, frente_max] em progresso de um retangulo do chao.
func prog_span(m: Node, r: Rect2, s0: float = 0.0) -> Vector2:
	var sp: Vector2 = span(r, dir2(m))
	var o: float = origin_s(m) if has_track(m) else s0
	return Vector2(o - sp.y, o - sp.x)


func section_range(m: Node, n: int) -> Vector2:
	return m.call(&"get_section_range", n) as Vector2


# --- geometria de faixas ---------------------------------------------------------------

## Mascara das faixas (0..4) cujo miolo o intervalo atravessado `cs` cobre.
static func lanes_of_span(cs: Vector2) -> int:
	var mask: int = 0
	for i: int in D113_LANES:
		var lo: float = -D113_HALF + float(i) * D113_LANE_W
		if cs.x < lo + D113_LANE_W - LANE_EDGE and cs.y > lo + LANE_EDGE:
			mask |= 1 << i
	return mask


static func popcount5(x: int) -> int:
	var n: int = 0
	for i: int in D113_LANES:
		if x & (1 << i):
			n += 1
	return n


# --- camera / tela ---------------------------------------------------------------------

func cam_of(m: Node) -> Camera3D:
	var vp_cam: Camera3D = m.get_viewport().get_camera_3d()
	if vp_cam != null and m.is_ancestor_of(vp_cam):
		return vp_cam
	var list: Array[Node] = m.find_children("*", "Camera3D", true, false)
	return list[0] as Camera3D if not list.is_empty() else null


## Ponto do chao (y = 0) sob o ponto `sp` da tela SCREEN (INF acima do horizonte).
static func ground_under(cam: Camera3D, sp: Vector2) -> Vector3:
	var t: float = tan(deg_to_rad(cam.fov) * 0.5)
	var nx: float = sp.x / SCREEN.x * 2.0 - 1.0
	var ny: float = 1.0 - sp.y / SCREEN.y * 2.0
	var tr: Transform3D = cam.get_camera_transform()
	var d: Vector3 = tr.basis * Vector3(nx * t * SCREEN.x / SCREEN.y, ny * t, -1.0)
	if d.y >= -0.0001:
		return Vector3.INF
	return tr.origin + d * (-tr.origin.y / d.y)


## Altura relativa (0 topo, 1 base) do ponto `w` na tela SCREEN.
static func screen_y(cam: Camera3D, w: Vector3) -> float:
	var l: Vector3 = cam.get_camera_transform().affine_inverse() * w
	var depth: float = -l.z
	if depth <= 0.0001:
		return NAN
	var t: float = tan(deg_to_rad(cam.fov) * 0.5)
	return (1.0 - l.y / (depth * t)) * 0.5


## Fracao da tela (grade GRID_X x GRID_Y) que mostra chao andavel: na estrada (dentro dos
## trilhos), `is_walkable` e com a nevoa clara (D-098).
func walkable_screen_fraction(m: Node) -> float:
	var cam: Camera3D = cam_of(m)
	var fog: Object = m.call(&"get_fog") if m.has_method("get_fog") else null
	if cam == null:
		return 0.0
	var walk: int = 0
	for i: int in GRID_X:
		for j: int in GRID_Y:
			var g3: Vector3 = ground_under(cam, Vector2((float(i) + 0.5) / float(GRID_X) * SCREEN.x, (float(j) + 0.5) / float(GRID_Y) * SCREEN.y))
			if not g3.is_finite():
				continue
			if absf(cross_of(m, flat(g3))) >= D113_HALF:
				continue
			if fog != null and float(fog.call(&"get_density", g3.x, g3.z)) >= FOG_CLEAR:
				continue
			if walkable(m, g3.x, g3.z):
				walk += 1
	return float(walk) / float(GRID_X * GRID_Y)


# --- bloqueios ao redor dela --------------------------------------------------------------

## Bloqueios (buraco/barreira) vivos agora: [{rect, type, id}].
func live_blockers(m: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in patches(m):
		var d: Dictionary = v as Dictionary
		if str(d.get("type", "")) in BLOCKERS:
			out.append({"rect": rect_of(d), "type": str(d.get("type", "")), "id": int(d.get("id", -1))})
	return out


## Faixas livres (0..5) na faixa de progresso [p0, p1] (com os bloqueios vivos).
func free_lanes_between(m: Node, p0: float, p1: float, s0: float = 0.0) -> int:
	var mask: int = 0
	for b: Dictionary in live_blockers(m):
		var r: Rect2 = b["rect"]
		var ps: Vector2 = prog_span(m, r, s0)
		if ps.y < p0 or ps.x > p1:
			continue
		mask |= lanes_of_span(span(r, cross2(m)))
	return D113_LANES - popcount5(mask)


## Ha um obstaculo parado (bloqueio) encostado nela no caminho para `to` (o unico motivo valido
## para uma ordem de andar nao produzir movimento).
func static_block_toward(m: Node, me: Vector2, to: Vector2) -> bool:
	var d: Vector2 = to - me
	if d.length() < 0.001:
		return false
	var q: Vector2 = me + d.normalized() * (body() + STATIC_BLOCK_PAD)
	for b: Dictionary in live_blockers(m):
		var r: Rect2 = b["rect"]
		if rect_dist(q, r) < body() or rect_dist(me, r) < body() + STATIC_BLOCK_PAD * 0.5:
			return true
	return false


# --- robo andador --------------------------------------------------------------------------

## Distancia livre (m de progresso) adiante na faixa `lane` a partir do progresso `p`.
func lane_clear_ahead(m: Node, lane: int, p: float, look: float, s0: float = 0.0) -> float:
	var lo: float = -D113_HALF + float(lane) * D113_LANE_W
	var best: float = look
	for b: Dictionary in live_blockers(m):
		var r: Rect2 = b["rect"]
		var cs: Vector2 = span(r, cross2(m))
		if not (cs.x < lo + D113_LANE_W - LANE_EDGE and cs.y > lo + LANE_EDGE):
			continue
		var ps: Vector2 = prog_span(m, r, s0)
		if ps.y < p - body() or ps.x > p + look:
			continue
		best = minf(best, maxf(ps.x - p, 0.0))
	return best


## Uma parede (todas as faixas bloqueadas) comeca entre p e p + look? Devolve a frente dela em
## progresso (INF sem parede) e o `needs` dela (do get_track, "" sem a API).
func wall_ahead(m: Node, p: float, look: float, s0: float = 0.0) -> Array:
	var rows: Dictionary = {}
	for b: Dictionary in live_blockers(m):
		var r: Rect2 = b["rect"]
		var ps: Vector2 = prog_span(m, r, s0)
		if ps.y < p or ps.x > p + look:
			continue
		var key: int = int(roundf(ps.x * 4.0))
		rows[key] = int(rows.get(key, 0)) | lanes_of_span(span(r, cross2(m)))
	var best: float = INF
	for k: int in rows:
		if popcount5(int(rows[k])) >= D113_LANES:
			best = minf(best, float(k) / 4.0)
	var needs: String = ""
	if best < INF and has_track(m):
		for e: Dictionary in track(m):
			var ps2: Vector2 = prog_span(m, e.get("rect", Rect2()) as Rect2, s0)
			if absf(ps2.x - best) < 0.3 and str(e.get("needs", "")) != "":
				needs = str(e.get("needs", ""))
	return [best, needs]


## Um quadro do robo andador (D-113: ela anda pela pista): mira WALK_AHEAD m adiante na faixa
## com mais chao livre a frente (a mais perto em empate), desvia lateralmente de bloqueios, usa
## o pulo/investida/gancho numa parede de habilidade e foge de perigos ja vistos (reacao do elo).
## `st` guarda estado: lane, target, cmd (quadros com ordem), pinned (ordens sem movimento sem
## obstaculo parado), s0 (s de referencia sem a API), prev.
func walk_tick(m: Node, elo: String, st: Dictionary, f: int) -> void:
	var p: Player = player(m)
	var me: Vector2 = flat(p.global_position)
	var s0: float = float(st.get("s0", 0.0))
	var prog: float = prog_of(m, me, s0)
	## Perigos vistos (depois da reacao do elo): foge para o ponto livre mais proximo.
	var react_f: int = frames_of(reaction(elo))
	var now: int = Engine.get_physics_frames()
	var known: Array[Object] = []
	for s: Object in m.call(&"get_active_skills") as Array:
		if now - int(s.get("warn_frame")) >= react_f:
			known.append(s)
	var danger: bool = false
	for s: Object in known:
		if zone_clearance(elo, s, me) < body() + 0.15:
			danger = true
	if danger:
		var spot: Vector2 = _walk_free_spot(m, elo, known, me)
		if spot != Vector2.INF:
			st["target"] = spot
			p.command_move(Vector3(spot.x, 0.0, spot.y))
			return
	## Parede de habilidade logo a frente.
	var wall: Array = wall_ahead(m, prog, 2.0, s0)
	if float(wall[0]) < INF and float(wall[0]) - prog < body() + 0.9 and not p.is_airborne():
		match str(wall[1]):
			"investida", "":
				p.call(&"cast_e_dash", Vector3(me.x, 0.0, me.y) + at(m, -6.0, 0.0))
			"pulo":
				p.call(&"cast_space_jump")
			"gancho":
				p.call(&"cast_r")
	if f % WALK_EVERY != 0:
		return
	var lane: int = int(st.get("lane", lane_index(m, cross_of(m, me))))
	var best: int = lane
	var best_clear: float = -1.0
	for k: int in D113_LANES:
		var clear: float = lane_clear_ahead(m, k, prog, WALK_LOOK, s0)
		var score: float = clear - 0.6 * float(absi(k - lane))
		if score > best_clear + 0.001:
			best_clear = score
			best = k
	st["lane"] = best
	var cur: int = lane_index(m, cross_of(m, me))
	var c_goal: float = -D113_HALF + (float(best) + 0.5) * D113_LANE_W
	var ahead: float = WALK_AHEAD
	## Mudando de faixa com um bloqueio logo a frente: anda de lado primeiro.
	if cur != best and lane_clear_ahead(m, cur, prog, 2.0, s0) < 1.5:
		ahead = 0.0
	var o: float = origin_s(m) if has_track(m) else s0
	var tgt3: Vector3 = at(m, o - (prog + ahead), c_goal)
	st["target"] = Vector2(tgt3.x, tgt3.z)
	p.command_move(tgt3)


## Poe a heroina no progresso `prog`, atravessado `c` (parada).
func teleport(m: Node, prog: float, c: float) -> void:
	var p: Player = player(m)
	var q: Vector3 = at(m, origin_s(m) - prog, c)
	p.stop()
	p.global_position = Vector3(q.x, 0.0, q.z)
	p.reset_physics_interpolation()


## Anda com o robo ate o progresso `goal` (ou `max_s` s). Por quadro guarda {frame, prog, wave,
## breather, pos}; tambem o estado do robo (cmd/pinned). `on_frame` (opcional) e chamado a cada
## quadro com (m, rec).
func walk_until(m: Node, elo: String, goal: float, max_s: float, on_frame: Callable = Callable()) -> Dictionary:
	var p: Player = player(m)
	var st: Dictionary = {"s0": along_of(m, flat(p.global_position))}
	var recs: Array[Dictionary] = []
	var by_frame: Dictionary = {}
	var prev: Vector2 = flat(p.global_position)
	var best: float = -INF
	for f: int in frames_of(max_s):
		if str(m.call(&"get_state")) != "running":
			break
		if not bool(m.call(&"is_choosing_augment")):
			walk_tick(m, elo, st, f)
		await tick_frames(1)
		walk_measure(m, st, prev)
		var me: Vector2 = flat(p.global_position)
		prev = me
		var rec: Dictionary = {
			"frame": Engine.get_physics_frames(), "prog": prog_of(m, me, float(st["s0"])),
			"wave": int(m.call(&"get_wave")), "breather": bool(m.call(&"is_breather")), "pos": me,
		}
		recs.append(rec)
		by_frame[int(rec["frame"])] = rec
		best = maxf(best, float(rec["prog"]))
		if on_frame.is_valid():
			on_frame.call(m, rec)
		if best >= goal:
			break
	return {"recs": recs, "by_frame": by_frame, "best": best, "st": st}


## Registro do quadro `f` (ou do vizinho mais perto).
static func rec_at(by_frame: Dictionary, f: int) -> Dictionary:
	for k: int in [f, f - 1, f + 1]:
		if by_frame.has(k):
			return by_frame[k] as Dictionary
	return {}


## Ponto livre (fora das zonas dos perigos vistos e dos bloqueios) mais perto, sem o limite da
## arena antiga: na altura dela e ate 3 m adiante/1,5 m atras.
func _walk_free_spot(m: Node, elo: String, skills: Array[Object], me: Vector2) -> Vector2:
	var pad: float = body() + BOT_MARGIN
	var half: float = D113_HALF - body() - 0.1
	var s_me: float = along_of(m, me)
	var best: Vector2 = Vector2.INF
	var best_d: float = INF
	for ds: float in [0.0, -1.5, -3.0, 1.5]:
		var c: float = -half
		while c <= half + 0.001:
			var q3: Vector3 = at(m, s_me + ds, c)
			var q: Vector2 = Vector2(q3.x, q3.z)
			var dd: float = q.distance_to(me)
			if dd < best_d:
				var ok: bool = true
				for b: Dictionary in live_blockers(m):
					if rect_dist(q, b["rect"] as Rect2) < pad:
						ok = false
						break
				if ok:
					for s: Object in skills:
						if zone_clearance(elo, s, q) < pad:
							ok = false
							break
				if ok:
					best = q
					best_d = dd
			c += BOT_STEP
	return best


## Depois de um quadro: conta a ordem de andar adiante que nao produziu movimento sem um
## obstaculo parado encostado (ela nao esta no ar, no dash, tropecando, caindo nem no gancho).
func walk_measure(m: Node, st: Dictionary, prev: Vector2) -> void:
	var p: Player = player(m)
	var me: Vector2 = flat(p.global_position)
	var tgt: Vector2 = st.get("target", Vector2.INF) as Vector2
	if tgt == Vector2.INF or me.distance_to(tgt) < 1.0:
		return
	if p.is_airborne() or p.is_e_dashing() or p.is_falling() or p.is_hooked() or p.is_staggered():
		return
	## Piso molhado (D-079/D-109): o embalo atrasa a virada de proposito; nao conta.
	if floor_at(m, me.x, me.y) == "molhado":
		return
	st["cmd"] = int(st.get("cmd", 0)) + 1
	var moved: float = (me - prev).dot((tgt - prev).normalized())
	var full: float = p.current_move_speed() * dt()
	if moved < 0.1 * full and not static_block_toward(m, me, tgt):
		st["pinned"] = int(st.get("pinned", 0)) + 1
		var log_a: Array = st.get("pinned_at", []) as Array
		if log_a.size() < 6:
			log_a.append("q%d s=%.1f c=%.1f" % [Engine.get_physics_frames(), along_of(m, me), cross_of(m, me)])
			st["pinned_at"] = log_a
