extends "res://tests/_support/contract_test.gd"
## D-125: relogio do ciclo de dia e noite (so iluminacao). Funcoes puras de DayNight
## (res://src/core/day_night.gd) sobre os dados res://data/dia_noite.tres (DayNightParams).
## Contrato: tests/CONTRATO_dia_noite.md.

const DN = preload("res://tests/_support/dia_noite.gd")


func _api() -> Array:
	var s: GDScript = need_script(DN.SCRIPT_PATH)
	if s == null:
		return []
	need_script(DN.PARAMS_SCRIPT_PATH)
	var p: Resource = DN.params()
	if p == null:
		fail_test("contrato: falta %s (DayNightParams, ritmo e iluminacao em dados)" % DN.DATA_PATH)
		return []
	for m: String in ["lighting_at", "phase_at", "night_factor_at", "time_of_day_at"]:
		if not (m in s.get_script_method_list().map(func(d: Dictionary) -> String: return str(d["name"]))):
			fail_test("contrato: DayNight.%s(params, t) estatico" % m)
			return []
	return [s, p]


func test_dados_do_ritmo_do_ciclo() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var p: Resource = a[1]
	for f: String in ["cycle_seconds", "day_seconds", "dusk_seconds", "night_seconds", "dawn_seconds", "start_time_of_day"]:
		if not need_prop(p, f):
			return
	var cyc: float = num(p, "cycle_seconds")
	assert_almost_eq(cyc, DN.CYCLE_S, DN.CYCLE_TOL, "ciclo de ~4 min (D-125)")
	assert_almost_eq(num(p, "day_seconds"), DN.DAY_S, DN.DAY_TOL, "dia ~2 min")
	assert_almost_eq(num(p, "dusk_seconds"), DN.DUSK_S, DN.DUSK_TOL, "entardecer ~30 s")
	assert_almost_eq(num(p, "night_seconds"), DN.NIGHT_S, DN.NIGHT_TOL, "noite ~1 min")
	assert_almost_eq(num(p, "dawn_seconds"), DN.DAWN_S, DN.DAWN_TOL, "amanhecer ~30 s")
	var soma: float = num(p, "day_seconds") + num(p, "dusk_seconds") + num(p, "night_seconds") + num(p, "dawn_seconds")
	assert_almost_eq(soma, cyc, 0.01, "as quatro fases somam o ciclo")
	assert_almost_eq(num(p, "start_time_of_day"), 0.0, 0.0001, "a partida comeca de manha (inicio do dia)")
	var text: String = FileAccess.get_file_as_string(DN.DATA_PATH)
	for f: String in ["cycle_seconds", "day_seconds", "dusk_seconds", "night_seconds", "dawn_seconds", "start_time_of_day"]:
		assert_true(text.contains("\n%s = " % f), "%s escrito no %s (ritmo em dados)" % [f, DN.DATA_PATH])


func test_fases_na_ordem_e_em_loop() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var cyc: float = float(p.get(&"cycle_seconds"))
	var casos: Array = [
		[0.0, DN.PHASE_DAY], [DN.mid_of(p, DN.PHASE_DAY), DN.PHASE_DAY],
		[DN.start_of(p, DN.PHASE_DUSK) - 1.0, DN.PHASE_DAY],
		[DN.mid_of(p, DN.PHASE_DUSK), DN.PHASE_DUSK],
		[DN.mid_of(p, DN.PHASE_NIGHT), DN.PHASE_NIGHT],
		[DN.mid_of(p, DN.PHASE_DAWN), DN.PHASE_DAWN],
		[cyc + 1.0, DN.PHASE_DAY],
		[cyc + DN.mid_of(p, DN.PHASE_NIGHT), DN.PHASE_NIGHT],
		[2.0 * cyc + DN.mid_of(p, DN.PHASE_DUSK), DN.PHASE_DUSK],
	]
	for c: Array in casos:
		assert_eq(DN.phase(s, p, float(c[0])), c[1] as StringName, "fase em t = %.1f s" % float(c[0]))


func test_hora_do_dia_entre_0_e_1_e_repete() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var cyc: float = float(p.get(&"cycle_seconds"))
	assert_lt(DN.tod(s, p, 0.0), 0.02, "comeco da partida = comeco da manha")
	var t: float = 0.0
	while t < cyc * 2.5:
		var h: float = DN.tod(s, p, t)
		assert_true(h >= 0.0 and h < 1.0, "time_of_day em [0, 1) (t = %.1f, veio %.4f)" % [t, h])
		assert_almost_eq(DN.tod(s, p, t + cyc), h, 0.0005, "repete a cada ciclo (t = %.1f)" % t)
		t += 7.3


func test_fator_noite() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	assert_almost_eq(DN.night(s, p, DN.mid_of(p, DN.PHASE_DAY)), 0.0, 0.0001, "dia: night_factor 0")
	assert_almost_eq(DN.night(s, p, 0.0), 0.0, 0.0001, "manha: night_factor 0")
	assert_almost_eq(DN.night(s, p, DN.mid_of(p, DN.PHASE_NIGHT)), 1.0, 0.0001, "noite: night_factor 1")
	var md: float = DN.night(s, p, DN.mid_of(p, DN.PHASE_DUSK))
	assert_true(md > 0.2 and md < 0.8, "meio do entardecer interpola (veio %.2f)" % md)
	var mw: float = DN.night(s, p, DN.mid_of(p, DN.PHASE_DAWN))
	assert_true(mw > 0.2 and mw < 0.8, "meio do amanhecer interpola (veio %.2f)" % mw)
	# Monotonico nas transicoes, continuo, sempre em [0, 1].
	var dusk0: float = DN.start_of(p, DN.PHASE_DUSK)
	var night0: float = DN.start_of(p, DN.PHASE_NIGHT)
	var dawn0: float = DN.start_of(p, DN.PHASE_DAWN)
	var cyc: float = float(p.get(&"cycle_seconds"))
	var prev: float = DN.night(s, p, 0.0)
	var max_step: float = DN.STEP / (minf(float(p.get(&"dusk_seconds")), float(p.get(&"dawn_seconds"))) * 0.25)
	var t: float = DN.STEP
	while t <= cyc + DN.STEP * 0.5:
		var f: float = DN.night(s, p, t)
		assert_true(f >= 0.0 and f <= 1.0, "night_factor em [0, 1] (t = %.2f, veio %.3f)" % [t, f])
		if absf(f - prev) > max_step:
			fail_test("night_factor salta %.4f em um quadro (t = %.2f): transicao gradual" % [absf(f - prev), t])
			return
		if t > dusk0 and t <= night0 and f < prev - 0.00001:
			fail_test("entardecer: night_factor so sobe (t = %.2f)" % t)
			return
		if t > dawn0 and t <= cyc and f > prev + 0.00001:
			fail_test("amanhecer: night_factor so desce (t = %.2f)" % t)
			return
		prev = f
		t += DN.STEP
	pass_test("night_factor continuo e monotonico nas transicoes")


func test_deterministico() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	for t: float in [0.0, 33.3, 131.7, 177.0, 222.2, 401.5]:
		var x: Dictionary = DN.lighting(s, p, t)
		var y: Dictionary = DN.lighting(s, p, t)
		assert_eq(str(x), str(y), "lighting_at(%.1f) igual nas duas chamadas" % t)
		assert_eq(DN.phase(s, p, t), DN.phase(s, p, t), "phase_at deterministico")


func test_formato_da_iluminacao() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var li: Dictionary = DN.lighting(a[0], a[1], 10.0)
	var problems: PackedStringArray = DN.lighting_shape_problems(li)
	assert_eq(problems.size(), 0, "\n".join(problems))
