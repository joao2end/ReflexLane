extends "res://tests/_support/levas_d109.gd"
## D-109 (3): so no Reflexo com a estrada. Gancho (R, D-106): pendurada ela balanca como pendulo
## sob a argola (amplitude e periodo dos dados) e, ao soltar, sai com o embalo do balanco, caindo com
## a gravidade forte do pulo (D-108). Investida (E, D-099/D-106): termina com um pequeno embalo para
## a frente (dados), nunca para tras, sem mudar a distancia do dash. Estrada desligada: sem embalo
## (guarda). Contrato: tests/CONTRATO_levas_reflexo.md.

const HOOK_FIELDS: PackedStringArray = ["r_hook_swing_deg", "r_hook_swing_period"]
const CARRY_FIELDS: PackedStringArray = ["e_dash_carry_distance", "e_dash_carry_seconds"]
const RING_LIFT: float = 0.3


func fields_ok(list: PackedStringArray) -> bool:
	var k: Resource = kit()
	if k == null:
		return false
	for f: String in list:
		if not need_prop(k, f):
			return false
	return true


func reflexo(cfg: Dictionary = {}) -> Array:
	var full: Dictionary = {"elo": "ouro", "road_speed": 0.0}
	full.merge(cfg, true)
	var m: Node = await mode(full)
	if m == null:
		return []
	var p: Player = player(m)
	for meth: String in ["cast_r", "is_hanging", "is_hooked", "cast_e_dash"]:
		if not need_method(p, meth):
			return []
	return [m, p]


func ring_at(m: Node, s: float, c: float) -> int:
	return int(m.call(&"add_ring", at(m, s, c) + Vector3.UP * (g("ring_height_min") + RING_LIFT)))


func ring_pos(m: Node, id: int) -> Vector3:
	for v: Variant in m.call(&"get_rings") as Array:
		var d: Dictionary = v as Dictionary
		if int(d.get("id", -1)) == id:
			return d.get("position", Vector3.INF) as Vector3
	return Vector3.INF


## Lanca o gancho e espera pendurar; quadros ate pendurar (-1).
func hook_and_wait(p: Player) -> int:
	p.call(&"cast_r")
	for i: int in frames_of(kv("r_hook_pull_seconds")) + 6:
		await tick_frames(1)
		if bool(p.call(&"is_hanging")):
			return i + 1
	return -1


func amp() -> float:
	return deg_to_rad(k2("r_hook_swing_deg"))


# =============================================================================
# Dados
# =============================================================================

func test_dados_do_pendulo_e_do_embalo() -> void:
	if not fields_ok(HOOK_FIELDS) or not fields_ok(CARRY_FIELDS):
		return
	assert_between(kv("r_hook_swing_deg"), 10.0, 35.0, "D-109: amplitude do pendulo limitada")
	assert_between(kv("r_hook_swing_period"), 1.0, 2.8, "periodo do pendulo")
	assert_lte(kv("r_hook_swing_period"), 2.0 * kv("r_hook_hang_seconds") - 0.1, "meio balanco cabe na pendurada")
	assert_between(kv("e_dash_carry_distance"), 0.15, 0.6, "D-109: embalo pequeno da investida")
	assert_between(kv("e_dash_carry_seconds"), 0.06, 0.25, "embalo curto")


# =============================================================================
# Gancho em pendulo
# =============================================================================

func test_pendurada_balanca_como_pendulo() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var id: int = ring_at(m, -4.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	if got < 0:
		return
	var rp: Vector3 = ring_pos(m, id)
	var L: float = p.global_position.distance_to(rp)
	var off0: float = along_of(m, flat(p.global_position)) - along_of(m, flat(rp))
	assert_gte(off0, 0.8 * L * sin(amp()), "D-109: comeca o balanco do lado de onde veio (offset %.2f, L %.2f)" % [off0, L])
	var cross_at: int = -1
	var min_off: float = INF
	var worst_ang: float = 0.0
	var f: int = 0
	var prev_off: float = off0
	while bool(p.call(&"is_hanging")) and f < frames_of(kv("r_hook_hang_seconds")) + 5:
		await tick_frames(1)
		f += 1
		if not bool(p.call(&"is_hanging")):
			break
		var q: Vector3 = p.global_position
		rp = ring_pos(m, id)
		assert_almost_eq(q.distance_to(rp), L, 0.05, "corda de comprimento constante (quadro %d)" % f)
		var off: float = along_of(m, flat(q)) - along_of(m, flat(rp))
		var side: float = cross_of(m, flat(q)) - cross_of(m, flat(rp))
		assert_almost_eq(side, 0.0, 0.05, "balanco no plano ao longo da estrada")
		var ang: float = rad_to_deg(atan2(absf(off), rp.y - q.y))
		worst_ang = maxf(worst_ang, ang)
		if cross_at < 0 and prev_off > 0.0 and off <= 0.0:
			cross_at = f
		min_off = minf(min_off, off)
		prev_off = off
	assert_lte(worst_ang, k2("r_hook_swing_deg") + 1.0, "angulo nunca passa de r_hook_swing_deg (%.1f)" % worst_ang)
	var quarter: int = frames_of(k2("r_hook_swing_period") / 4.0)
	assert_between(cross_at, quarter - 3, quarter + 3, "cruza a vertical em ~T/4 (%d, alvo %d)" % [cross_at, quarter])
	if kv("r_hook_hang_seconds") > k2("r_hook_swing_period") / 2.0 + 0.05:
		assert_lte(min_off, -0.8 * L * sin(amp()), "chega ao outro lado do balanco (%.2f)" % min_off)


func test_soltar_mantem_o_embalo_do_balanco() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var id: int = ring_at(m, -4.0, 0.0)
	var got: int = await hook_and_wait(p)
	assert_gt(got, 0, "pre-condicao: pendurada")
	if got < 0:
		return
	var a: Vector3 = p.global_position
	var b: Vector3 = a
	for i: int in frames_of(k2("r_hook_swing_period") / 4.0) + 6:
		await tick_frames(1)
		a = b
		b = p.global_position
		var rp: Vector3 = ring_pos(m, id)
		if along_of(m, flat(b)) - along_of(m, flat(rp)) <= 0.0:
			break
	var vh: float = along_of(m, flat(b - a)) * tps()
	var vy: float = (b.y - a.y) * tps()
	assert_lt(vh, -0.5, "pre-condicao: balancando para frente (%.2f m/s)" % vh)
	p.call(&"cast_r")
	assert_false(bool(p.call(&"is_hooked")), "R soltou")
	var y0: float = p.global_position.y
	var tr: Array[Vector3] = await record(p, 5)
	for i: int in range(1, 4):
		var v: float = along_of(m, flat(tr[i] - tr[i - 1])) * tps()
		assert_almost_eq(v, vh, absf(vh) * 0.2 + 0.05, "D-109: sai com o embalo do balanco (quadro %d: %.2f, balanco %.2f)" % [i, v, vh])
	var gg: float = kv("space_jump_gravity")
	var t: float = 5.0 * dt()
	var want_y: float = y0 + vy * t - 0.5 * gg * t * t
	assert_almost_eq(tr[5].y, want_y, 0.05, "D-108: altura com a gravidade forte a partir da velocidade do balanco")
	var x0: float = along_of(m, flat(tr[0]))
	await wait_until(func() -> bool: return not airborne(p), 2.0)
	assert_lt(along_of(m, flat(p.global_position)), x0 - 0.2, "continua para frente durante a queda")


# =============================================================================
# Investida com embalo
# =============================================================================

func test_investida_termina_com_embalo_para_frente() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var d: float = kv("e_dash_distance")
	var carry: float = k2("e_dash_carry_distance")
	var n: int = frames_of(kv("e_dash_seconds"))
	var nc: int = frames_of(k2("e_dash_carry_seconds"))
	var start: Vector3 = p.global_position
	p.call(&"cast_e_dash", start + at(m, -20.0, 0.0))
	var tr: Array[Vector3] = await record(p, n + nc + 12)
	var s_end: float = along_of(m, flat(tr[n])) - along_of(m, flat(start))
	assert_almost_eq(s_end, -d, 0.05, "D-099: o dash anda e_dash_distance em e_dash_seconds")
	var s_fin: float = along_of(m, flat(tr[n + nc + 2])) - along_of(m, flat(start))
	assert_between(-s_fin - d, 0.8 * carry, 1.1 * carry, "D-109: embalo de ~e_dash_carry_distance para frente (%.3f)" % (-s_fin - d))
	var st: Array[float] = steps_of(tr)
	assert_gt(st[n], 0.0, "o embalo comeca logo depois do dash")
	for i: int in range(1, st.size()):
		if st[i] > st[i - 1] + 0.0001:
			fail_test("passo %d cresceu (%.4f > %.4f): sem novo empurrao" % [i, st[i], st[i - 1]])
			break
	for i: int in range(1, tr.size()):
		assert_lte(along_of(m, flat(tr[i])), along_of(m, flat(tr[i - 1])) + 0.001, "nunca para tras (quadro %d)" % i)
	assert_lt(flat(tr[tr.size() - 1]).distance_to(flat(tr[n + nc + 2])), 0.001, "depois do embalo fica parada")
	assert_eq(hits(m), 0, "sem acerto")


func test_embalo_para_na_barreira() -> void:
	var s: Array = await reflexo()
	if s.is_empty():
		return
	var m: Node = s[0]
	var p: Player = s[1]
	var d: float = kv("e_dash_distance")
	var depth: float = g("barrier_depth")
	var bar: int = add(m, "barreira", at(m, -(d + body() + 0.05 + depth * 0.5), 0.0), 3.0)
	assert_gt(bar, -1, "pre-condicao: barreira logo depois do fim do dash")
	var start: Vector3 = p.global_position
	p.call(&"cast_e_dash", start + at(m, -20.0, 0.0))
	var tr: Array[Vector3] = await record(p, frames_of(kv("e_dash_seconds") + k2("e_dash_carry_seconds")) + 12)
	var r: Rect2 = rect_of(patch(m, bar))
	for q: Vector3 in tr:
		assert_gte(rect_dist(flat(q), r), body() - 0.02, "o embalo nao entra na barreira")
	assert_eq(hits(m), 0, "nao e acerto")
	assert_eq(events("stagger").size(), 0, "o embalo nao tropeca")


func test_estrada_desligada_investida_sem_embalo() -> void:
	var s: Array = await reflexo({"terrain": "off", "player_pos": [0, 0, 0]})
	if s.is_empty():
		return
	var p: Player = s[1]
	var start: Vector3 = p.global_position
	p.call(&"cast_e_dash", start + Vector3(0, 0, -20))
	var n: int = frames_of(kv("e_dash_seconds"))
	var tr: Array[Vector3] = await record(p, n + 12)
	assert_almost_eq(flat(tr[n + 2]).distance_to(flat(start)), kv("e_dash_distance"), 0.05, "sem estrada: so a distancia do dash")
	assert_lt(flat(tr[tr.size() - 1]).distance_to(flat(tr[n + 2])), 0.001, "sem estrada: sem embalo (D-092)")
