extends "res://tests/_support/contract_test.gd"
## D-141 no Kiting: a visibilidade dos inimigos depende da luz onde eles estao (luz da heroina,
## luzes dos efeitos da D-144 pelo registro, sol de dia). Iluminado = normal; penumbra = silhueta
## escurecida, barra de vida e detalhes esmaecidos; escuro = oculto ou so um contorno minimo.
## Transicao suave; projeteis e avisos de ataque continuam legiveis; a nevoa de guerra (D-075/D-078)
## continua decidindo o `visible`; de noite (D-125) pesa mais. Contrato:
## tests/CONTRATO_ocultacao_luz_d141.md. Headless: objetos, nunca pixels.

const OL = preload("res://tests/_support/ocultacao_luz.gd")
const DN = preload("res://tests/_support/dia_noite.gd")

const MAP_SEED: int = 1001
const NEAR_D: float = 1.5
const VIS_EPS: float = 0.02
const LIT_MIN_VIS: float = 0.99
const HIDDEN_ALPHA_MAX: float = 0.05
const LIT_ALPHA_MIN: float = 0.99
const DETAIL_TOL: float = 0.2
const DIRS: int = 24
const FRAME: float = 1.0 / 60.0
## Inimigos que os testes movem (passivos, longe da heroina no inicio).
const START_ENEMIES: Array = [
	{"pos": [-9, 0, -9], "type": "melee"},
	{"pos": [9, 0, -9], "type": "ranged"},
	{"pos": [-9, 0, 9], "type": "ranged"},
]


func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": START_ENEMIES,
		"enemies_passive": true, "map_seed": MAP_SEED, "pickups": false}
	full.merge(cfg, true)
	var m: Node = spawn_mode(OL.SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await wait_physics_frames(3)
	return m


## O no OcultacaoLuz (null + falha de contrato se faltar).
func _sys(m: Node) -> Node:
	if m == null or not need_method(m, "get_light_concealment"):
		return null
	var s: Node = m.call(&"get_light_concealment") as Node
	if s == null:
		fail_test("contrato: KitingMode.get_light_concealment() devolve o no %s" % OL.NODE_NAME)
		return null
	for meth: String in OL.SYSTEM_API:
		if not need_method(s, meth):
			return null
	return s


func _pure() -> Array:
	var c: GDScript = need_script(OL.SCRIPT_PATH)
	var p: Resource = OL.params()
	if c == null or p == null:
		if p == null:
			fail_test("contrato: falta %s" % OL.DATA_PATH)
		return []
	return [c, p]


## Leva o relogio de dia e noite ao meio de uma fase (D-125).
func _phase(m: Node, ph: StringName) -> void:
	var dn: Node = m.call(&"get_day_night") as Node
	var dp: Resource = DN.params()
	dn.call(&"set_match_time", DN.mid_of(dp, ph))
	await wait_physics_frames(1)


func _hero(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _hero_radius(m: Node) -> float:
	var hl: OmniLight3D = DN.hero_light(m)
	return hl.omni_range if hl != null else OL.VISION


func _enemy(m: Node, i: int) -> Node3D:
	var list: Array = m.call(&"get_enemies") as Array
	if i >= list.size():
		fail_test("cenario: esperava %d inimigos" % (i + 1))
		return null
	return list[i] as Node3D


## Uma direcao do chao em que todos os pontos (heroina + dir x d) estao na visao e sao andaveis.
func _ray(m: Node, dists: Array) -> Vector3:
	var fog: Node = m.call(&"get_fog") as Node
	fog.call(&"refresh")
	var h: Vector3 = _hero(m).global_position
	for k: int in DIRS:
		var a: float = TAU * float(k) / float(DIRS)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var ok: bool = true
		for d: Variant in dists:
			var q: Vector3 = h + dir * float(d)
			if not bool(fog.call(&"is_point_visible", q.x, q.z)) or not bool(m.call(&"is_walkable", q.x, q.z)):
				ok = false
				break
		if ok:
			return dir
	fail_test("cenario: nenhuma direcao livre na visao para %s" % str(dists))
	return Vector3.ZERO


func _place(m: Node, e: Node3D, at: Vector3) -> Vector3:
	var g: Vector3 = Vector3(at.x, float(m.call(&"get_ground_height", at.x, at.z)), at.z)
	e.global_position = g
	(m.call(&"get_fog") as Node).call(&"refresh")
	return g


## Distancia (pura) do meio da penumbra de noite, so com a luz da heroina.
func _penumbra_d(c: GDScript, p: Resource, r: float) -> float:
	var mv: float = float(p.get(&"min_visibility"))
	var best: float = -1.0
	var best_gap: float = INF
	var d: float = 0.0
	while d < r:
		var l: float = OL.hero_level(c, p, 1.0, d, r)
		var v: float = OL.vis(c, p, l)
		if OL.zone(c, p, l) == OL.ZONE_PENUMBRA:
			var gap: float = absf(v - (1.0 + mv) * 0.5)
			if gap < best_gap:
				best_gap = gap
				best = d
		d += 0.05
	return best


func _param(g: GeometryInstance3D) -> Variant:
	return g.get_instance_shader_parameter(OL.INSTANCE_PARAM)


func _bar(e: Node) -> Node:
	return e.get_node_or_null("HealthBar")


func _alpha_hi(n: Node) -> float:
	var r: Array = OL.alpha_range(n)
	return float(r[1]) if not r.is_empty() else -1.0


func _alpha_lo(n: Node) -> float:
	var r: Array = OL.alpha_range(n)
	return float(r[0]) if not r.is_empty() else -1.0


## O modelo recebeu `luz_visibilidade` ~ v (null so vale como 1).
func _assert_model_param(e: Node3D, v: float, what: String) -> void:
	var meshes: Array[GeometryInstance3D] = OL.model_meshes(e)
	assert_gt(meshes.size(), 0, "%s: o inimigo tem malhas no Model" % what)
	for g: GeometryInstance3D in meshes:
		var pv: Variant = _param(g)
		if pv == null:
			assert_gte(v, LIT_MIN_VIS, "%s: %s sem %s (so vale quando visivel)" % [what, g.name, OL.INSTANCE_PARAM])
		else:
			assert_almost_eq(float(pv), v, VIS_EPS, "%s: %s.%s = visibilidade" % [what, g.name, OL.INSTANCE_PARAM])


# === no, registro e luz da heroina ==============================================================

func test_modo_tem_ocultacao_e_registro_de_luzes() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	assert_eq(str(s.name), OL.NODE_NAME, "no chamado %s" % OL.NODE_NAME)
	assert_eq(s.get_parent(), m, "filho do modo Kiting")
	if not need_method(m, "get_light_registry"):
		return
	var reg: Object = m.call(&"get_light_registry")
	assert_not_null(reg, "KitingMode.get_light_registry() (gancho da D-144)")
	assert_eq(reg, s.call(&"get_registry"), "o mesmo registro do no")
	var hid: int = int(s.call(&"get_hero_light_id"))
	assert_true(hid >= 0 and bool(reg.call(&"is_active", hid)), "a luz da heroina esta no registro")
	assert_almost_eq(float(reg.call(&"get_light_radius", hid)), _hero_radius(m), VIS_EPS, "raio = alcance da LuzHeroina (= raio de visao)")
	assert_almost_eq(float(reg.call(&"get_light_intensity", hid)), float(a[1].get(&"hero_light_intensity")), VIS_EPS, "intensidade dos dados")
	var h: Node3D = _hero(m)
	h.global_position += Vector3(1.0, 0.0, 0.5)
	var lp: Vector3 = reg.call(&"get_light_position", hid)
	assert_almost_eq(Vector2(lp.x, lp.z).distance_to(Vector2(h.global_position.x, h.global_position.z)), 0.0, 0.05, "a luz segue a heroina")


# === dia, noite, penumbra =======================================================================

func test_de_dia_todos_na_visao_aparecem_normais() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	await _phase(m, DN.PHASE_DAY)
	var r: float = _hero_radius(m)
	var dir: Vector3 = _ray(m, [NEAR_D, OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO:
		return
	var h: Vector3 = _hero(m).global_position
	var near: Node3D = _enemy(m, 0)
	var far: Node3D = _enemy(m, 1)
	_place(m, near, h + dir * NEAR_D)
	_place(m, far, h + dir * OL.EDGE_FRAC * r)
	s.call(&"refresh")
	for e: Node3D in [near, far]:
		assert_true(e.visible, "na visao (nevoa)")
		assert_eq(StringName(str(s.call(&"get_zone", e))), OL.ZONE_LIT, "de dia: iluminado pelo sol")
		assert_gte(float(s.call(&"get_visibility", e)), LIT_MIN_VIS, "de dia: visibilidade cheia")
		assert_gte(_alpha_lo(_bar(e)), LIT_ALPHA_MIN, "de dia: barra de vida inteira")
		_assert_model_param(e, 1.0, "de dia")


func test_de_noite_perto_iluminado_e_na_borda_oculto() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	var c: GDScript = a[0]
	var p: Resource = a[1]
	await _phase(m, DN.PHASE_NIGHT)
	var r: float = _hero_radius(m)
	var dir: Vector3 = _ray(m, [NEAR_D, OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO:
		return
	var h: Vector3 = _hero(m).global_position
	var near: Node3D = _enemy(m, 0)
	var far: Node3D = _enemy(m, 1)
	var pn: Vector3 = _place(m, near, h + dir * NEAR_D)
	var pf: Vector3 = _place(m, far, h + dir * OL.EDGE_FRAC * r)
	s.call(&"refresh")
	var night: float = float((m.call(&"get_day_night") as Node).call(&"get_night_factor"))
	assert_almost_eq(night, 1.0, 0.001, "(meio da noite)")
	var ln: float = OL.hero_level(c, p, night, Vector2(pn.x - h.x, pn.z - h.z).length(), r)
	var lf: float = OL.hero_level(c, p, night, Vector2(pf.x - h.x, pf.z - h.z).length(), r)
	assert_almost_eq(float(s.call(&"get_light_level_at", pn)), ln, VIS_EPS, "nivel = ambiente(noite) + luz da heroina")
	assert_almost_eq(float(s.call(&"get_light_level_at", pf)), lf, VIS_EPS, "nivel na borda")
	# Perto dela: normal.
	assert_eq(StringName(str(s.call(&"get_zone", near))), OL.ZONE_LIT, "perto da heroina: iluminado")
	assert_gte(float(s.call(&"get_visibility", near)), LIT_MIN_VIS, "perto: visivel")
	assert_gte(_alpha_lo(_bar(near)), LIT_ALPHA_MIN, "perto: barra inteira")
	# Na borda da visao, de noite: oculto (ou so o contorno).
	var mv: float = float(p.get(&"min_visibility"))
	assert_eq(StringName(str(s.call(&"get_zone", far))), OL.ZONE_DARK, "borda da visao de noite: escuro")
	assert_almost_eq(float(s.call(&"get_visibility", far)), mv, VIS_EPS, "escuro: so o minimo (min_visibility)")
	assert_almost_eq(float(s.call(&"get_target_visibility", far)), mv, VIS_EPS, "alvo = minimo")
	_assert_model_param(far, mv, "escuro")
	assert_lte(_alpha_hi(_bar(far)), HIDDEN_ALPHA_MAX, "escuro: barra de vida some")
	var emblem: Node = far.get_node_or_null("Emblem")
	assert_not_null(emblem, "(o atirador tem Emblem)")
	assert_lte(_alpha_hi(emblem), HIDDEN_ALPHA_MAX, "escuro: o emblema brilhante do atirador nao denuncia")
	var ring: Node = far.find_child("TeamRing", true, false)
	assert_not_null(ring, "(anel do time)")
	assert_lte(_alpha_hi(ring), HIDDEN_ALPHA_MAX, "escuro: o anel vermelho no chao nao denuncia")
	assert_true(far.visible, "a ocultacao nao mexe no visible do inimigo (quem decide e a nevoa)")


func test_penumbra_parcialmente_oculto() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	var c: GDScript = a[0]
	var p: Resource = a[1]
	await _phase(m, DN.PHASE_NIGHT)
	var r: float = _hero_radius(m)
	var dp: float = _penumbra_d(c, p, r)
	if dp < 0.0:
		fail_test("dados: de noite nao ha penumbra ao redor da heroina")
		return
	var dir: Vector3 = _ray(m, [dp - 0.3, dp, dp + 0.3])
	if dir == Vector3.ZERO:
		return
	var h: Vector3 = _hero(m).global_position
	var e: Node3D = _enemy(m, 1)
	var pe: Vector3 = _place(m, e, h + dir * dp)
	s.call(&"refresh")
	var l: float = OL.hero_level(c, p, 1.0, Vector2(pe.x - h.x, pe.z - h.z).length(), r)
	var want: float = OL.vis(c, p, l)
	var mv: float = float(p.get(&"min_visibility"))
	assert_eq(StringName(str(s.call(&"get_zone", e))), OL.ZONE_PENUMBRA, "a %.1f m de noite: penumbra" % dp)
	var v: float = float(s.call(&"get_visibility", e))
	assert_almost_eq(v, want, VIS_EPS, "visibilidade = visibility_for_light(nivel)")
	assert_true(v > mv + 0.1 and v < 0.9, "parcialmente oculto (%.2f)" % v)
	_assert_model_param(e, v, "penumbra")
	var ba: float = _alpha_hi(_bar(e))
	assert_true(ba > HIDDEN_ALPHA_MAX and ba < 0.95, "barra esmaecida, nem inteira nem sumida (%.2f)" % ba)
	assert_almost_eq(ba, OL.detail(c, p, v), DETAIL_TOL, "barra segue detail_alpha_for")
	assert_lte(_alpha_hi(e.get_node_or_null("Emblem")), 0.95, "emblema esmaecido")


func test_entardecer_usa_o_fator_noite_do_relogio() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	var c: GDScript = a[0]
	var p: Resource = a[1]
	await _phase(m, DN.PHASE_DUSK)
	var night: float = float((m.call(&"get_day_night") as Node).call(&"get_night_factor"))
	var r: float = _hero_radius(m)
	var h: Vector3 = _hero(m).global_position
	for frac: float in [0.2, 0.6, 0.95, 1.5]:
		var q: Vector3 = h + Vector3(frac * r, 0.0, 0.0)
		assert_almost_eq(float(s.call(&"get_light_level_at", q)), OL.hero_level(c, p, night, frac * r, r), VIS_EPS,
			"entardecer (noite %.2f), a %.0f%% do raio: nivel segue o relogio" % [night, frac * 100.0])


# === transicao suave ============================================================================

func test_transicao_suave_ao_sair_da_luz() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	var p: Resource = a[1]
	await _phase(m, DN.PHASE_NIGHT)
	var r: float = _hero_radius(m)
	var dir: Vector3 = _ray(m, [NEAR_D, OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO:
		return
	var h: Vector3 = _hero(m).global_position
	var e: Node3D = _enemy(m, 0)
	_place(m, e, h + dir * NEAR_D)
	s.call(&"refresh")
	assert_gte(float(s.call(&"get_visibility", e)), LIT_MIN_VIS, "(comeca iluminado)")
	_place(m, e, h + dir * OL.EDGE_FRAC * r)
	await wait_physics_frames(1)
	var fade: float = float(p.get(&"fade_seconds"))
	var mv: float = float(p.get(&"min_visibility"))
	var v1: float = float(s.call(&"get_visibility", e))
	assert_lte(1.0 - v1, FRAME / fade + VIS_EPS, "1 quadro depois: sem estalo (cai no maximo 1/fade_seconds por s)")
	assert_almost_eq(float(s.call(&"get_target_visibility", e)), mv, VIS_EPS, "alvo ja e o escuro")
	await wait_physics_frames(ceili(fade * 0.5 / FRAME))
	var vh: float = float(s.call(&"get_visibility", e))
	assert_true(vh > mv + 0.05 and vh < 0.95, "no meio da transicao (%.2f): nem salto nem parado" % vh)
	await wait_physics_frames(ceili((fade * 0.5 + 0.2) / FRAME))
	assert_almost_eq(float(s.call(&"get_visibility", e)), mv, VIS_EPS, "chega ao escuro em ~fade_seconds")


# === D-144: luzes dos efeitos pelo registro ======================================================

func test_luz_de_efeito_revela_e_ao_apagar_esconde() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	var mv: float = float(a[1].get(&"min_visibility"))
	await _phase(m, DN.PHASE_NIGHT)
	var r: float = _hero_radius(m)
	var dir: Vector3 = _ray(m, [OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO:
		return
	var e: Node3D = _enemy(m, 1)
	var pe: Vector3 = _place(m, e, _hero(m).global_position + dir * OL.EDGE_FRAC * r)
	s.call(&"refresh")
	assert_eq(StringName(str(s.call(&"get_zone", e))), OL.ZONE_DARK, "(comeca no escuro)")
	var reg: Object = s.call(&"get_registry")
	var id: int = int(reg.call(&"add_light", pe + Vector3(0.5, 1.0, 0.0), 3.0, 1.0))
	assert_gte(id, 0, "luz de efeito acesa")
	s.call(&"refresh")
	assert_eq(StringName(str(s.call(&"get_zone", e))), OL.ZONE_LIT, "um projetil/habilidade revela o inimigo perto (D-144)")
	assert_gte(float(s.call(&"get_visibility", e)), LIT_MIN_VIS, "revelado")
	assert_gte(_alpha_lo(_bar(e)), LIT_ALPHA_MIN, "revelado: barra inteira")
	reg.call(&"remove_light", id)
	s.call(&"refresh")
	assert_eq(StringName(str(s.call(&"get_zone", e))), OL.ZONE_DARK, "apagou: volta ao escuro")
	assert_almost_eq(float(s.call(&"get_visibility", e)), mv, VIS_EPS, "apagou: oculto de novo")
	# Uma luz que segue um no (ex.: OmniLight3D do pool da D-144 presa ao projetil).
	var holder: Node3D = Node3D.new()
	m.add_child(holder)
	holder.global_position = pe
	var fid: int = int(reg.call(&"add_follow_light", holder, 3.0, 1.0))
	s.call(&"refresh")
	assert_eq(StringName(str(s.call(&"get_zone", e))), OL.ZONE_LIT, "luz que segue um no tambem revela")
	reg.call(&"remove_light", fid)


# === integracao com a nevoa de guerra ===========================================================

func test_nevoa_continua_decidindo_o_visible() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	await _phase(m, DN.PHASE_NIGHT)
	var r: float = _hero_radius(m)
	var fog: Node = m.call(&"get_fog") as Node
	var h: Vector3 = _hero(m).global_position
	# Fora da visao: escondido pela nevoa mesmo com uma luz de efeito em cima (leitura do gerente).
	var out_e: Node3D = _enemy(m, 2)
	var po: Vector3 = _place(m, out_e, h + Vector3(r + 6.0, 0.0, 0.0))
	assert_false(bool(fog.call(&"is_point_visible", po.x, po.z)), "(ponto fora da visao)")
	var reg: Object = s.call(&"get_registry")
	var id: int = int(reg.call(&"add_light", po, 4.0, 1.0))
	fog.call(&"refresh")
	s.call(&"refresh")
	await wait_physics_frames(2)
	assert_false(out_e.visible, "fora da visao a nevoa esconde, com ou sem luz")
	reg.call(&"remove_light", id)
	# Na visao: a ocultacao nunca liga/desliga `visible` de nenhum no do inimigo.
	var dp: float = _penumbra_d(a[0], a[1], r)
	var dir: Vector3 = _ray(m, [NEAR_D, maxf(dp, NEAR_D), OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO:
		return
	var e: Node3D = _enemy(m, 1)
	_place(m, e, h + dir * NEAR_D)
	s.call(&"refresh")
	var snap: Dictionary = OL.visible_snapshot(e)
	for d: float in [maxf(dp, NEAR_D), OL.EDGE_FRAC * r, NEAR_D]:
		_place(m, e, h + dir * d)
		s.call(&"refresh")
		await wait_physics_frames(2)
		var now: Dictionary = OL.visible_snapshot(e)
		var diff: PackedStringArray = DN.snapshot_diff(snap, now)
		assert_true(diff.is_empty(), "a %.1f m: o visible dos nos do inimigo nao muda com a luz (%s)" % [d, ", ".join(diff)])


# === legibilidade: projeteis, avisos e a heroina ================================================

func test_projeteis_e_marcas_nao_sao_ocultados() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	await _phase(m, DN.PHASE_NIGHT)
	var r: float = _hero_radius(m)
	var dir: Vector3 = _ray(m, [OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO or not need_method(m, "fire_stun") or not need_method(m, "fire_goo"):
		return
	var h: Vector3 = _hero(m).global_position
	var from: Vector3 = h + dir * OL.EDGE_FRAC * r
	from.y = float(m.call(&"get_ground_height", from.x, from.z))
	var pr: Node3D = m.call(&"fire_stun", from, h) as Node3D
	var goo: Node = m.call(&"fire_goo", from, h + dir * 2.0) as Node
	(m.call(&"get_fog") as Node).call(&"refresh")
	s.call(&"refresh")
	await wait_physics_frames(2)
	assert_true(pr.visible, "projetil inimigo na visao: desenhado mesmo no escuro")
	var mark: Node = goo.call(&"get_mark") as Node if goo != null and goo.has_method(&"get_mark") else null
	for n: Node in [pr, mark]:
		if n == null:
			fail_test("cenario: projetil/marca da gosma")
			continue
		var list: Array = n.find_children("*", "GeometryInstance3D", true, false)
		assert_gt(list.size(), 0, "(%s tem geometria)" % n.name)
		for g: Node in list:
			var gi: GeometryInstance3D = g as GeometryInstance3D
			assert_eq(gi.transparency, 0.0, "%s/%s: sem esmaecer pela luz" % [n.name, gi.name])
			var pv: Variant = _param(gi)
			assert_true(pv == null or float(pv) >= 0.999, "%s/%s: sem %s" % [n.name, gi.name, OL.INSTANCE_PARAM])
	assert_true((mark as Node3D).visible, "a marca de queda da gosma continua visivel")


func test_aviso_de_ataque_sempre_legivel_no_escuro() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	var tmin: float = float(a[1].get(&"telegraph_min_visibility"))
	await _phase(m, DN.PHASE_NIGHT)
	var r: float = _hero_radius(m)
	var dir: Vector3 = _ray(m, [OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO:
		return
	var e: Node3D = _enemy(m, 0)
	_place(m, e, _hero(m).global_position + dir * OL.EDGE_FRAC * r)
	s.call(&"refresh")
	assert_eq(StringName(str(s.call(&"get_zone", e))), OL.ZONE_DARK, "(no escuro)")
	# Simula o inimigo carregando o ataque (o mesmo estado que is_winding_up() le).
	e.set("_windup_left", 0.5)
	assert_true(bool(e.call(&"is_winding_up")), "(carregando o ataque)")
	s.call(&"refresh")
	assert_gte(float(s.call(&"get_target_visibility", e)), tmin - 0.001, "carregando o ataque: pelo menos telegraph_min_visibility")
	assert_gte(float(s.call(&"get_visibility", e)), tmin - 0.001, "refresh aplica na hora (o aviso nao espera o fade)")
	_assert_model_param(e, float(s.call(&"get_visibility", e)), "aviso")


func test_heroina_nao_e_afetada() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	await _phase(m, DN.PHASE_NIGHT)
	s.call(&"refresh")
	await wait_physics_frames(2)
	var h: Node3D = _hero(m)
	for g: GeometryInstance3D in OL.model_meshes(h):
		var pv: Variant = _param(g)
		assert_true(pv == null or float(pv) >= 0.999, "heroina/%s: sem ocultacao" % g.name)
	assert_gte(_alpha_lo(_bar(h)), LIT_ALPHA_MIN, "barra da heroina inteira")


# === perf: materiais compartilhados, sem luz nova, sem compilar na hora ==========================

func test_materiais_compartilhados_e_preaquecidos() -> void:
	var a: Array = _pure()
	var m: Node = await _mode()
	var s: Node = _sys(m)
	if s == null or a.is_empty():
		return
	var r: float = _hero_radius(m)
	var dp: float = _penumbra_d(a[0], a[1], r)
	var dir: Vector3 = _ray(m, [NEAR_D, maxf(dp, NEAR_D), OL.EDGE_FRAC * r])
	if dir == Vector3.ZERO:
		return
	var h: Vector3 = _hero(m).global_position
	var lit_e: Node3D = _enemy(m, 1)
	var dark_e: Node3D = _enemy(m, 2)
	var lights_before: int = m.find_children("*", "Light3D", true, false).size()
	await _phase(m, DN.PHASE_DAY)
	_place(m, dark_e, h + dir * OL.EDGE_FRAC * r)
	s.call(&"refresh")
	var base: Array = OL.materials_under(dark_e)
	await _phase(m, DN.PHASE_NIGHT)
	_place(m, lit_e, h + dir * NEAR_D)
	var prewarm: Array = m.call(&"get_prewarm_list") as Array if m.has_method(&"get_prewarm_list") else []
	for d: float in [maxf(dp, NEAR_D), OL.EDGE_FRAC * r]:
		_place(m, dark_e, h + dir * d)
		s.call(&"refresh")
		for mat: Variant in OL.materials_under(dark_e):
			assert_true(base.has(mat) or prewarm.has(mat),
				"a %.1f m: material %s ja existia ou esta no preaquecimento (sem criar/compilar na hora, D-129)" % [d, mat])
	# Mesmo tipo, zonas diferentes: o mesmo overlay compartilhado (o escurecimento e por instancia).
	var ov_lit: Array = []
	for g: GeometryInstance3D in OL.model_meshes(lit_e):
		if g.material_overlay != null and not ov_lit.has(g.material_overlay):
			ov_lit.append(g.material_overlay)
	assert_gt(ov_lit.size(), 0, "(o modelo do inimigo tem overlay)")
	for g: GeometryInstance3D in OL.model_meshes(dark_e):
		assert_true(ov_lit.has(g.material_overlay), "%s: mesmo material_overlay do inimigo iluminado (nada por inimigo)" % g.name)
		var sm: ShaderMaterial = g.material_overlay as ShaderMaterial
		assert_true(sm != null and OL.declares_instance_param(sm.shader),
			"%s: o shader do overlay declara `instance uniform float %s = 1.0`" % [g.name, OL.INSTANCE_PARAM])
	assert_eq(m.find_children("*", "Light3D", true, false).size(), lights_before, "a ocultacao nao cria luzes (custo por pixel)")
