extends "res://tests/_support/contract_test.gd"
## D-141: dados (res://data/ocultacao_luz.tres, LightConcealmentParams) e funcoes puras de
## LightConcealment (res://src/core/light_concealment.gd): nivel de luz -> visibilidade -> zona
## (iluminado / penumbra / escuro), luz ambiente pelo dia e noite (D-125, de noite pesa mais),
## queda suave de uma luz pontual com a distancia, alfa dos detalhes e suavizacao no tempo.
## Contrato: tests/CONTRATO_ocultacao_luz_d141.md.

const OL = preload("res://tests/_support/ocultacao_luz.gd")

const STEP_D: float = 0.05
const STEP_L: float = 0.001
## smoothstep tem inclinacao maxima 1,5: folga para qualquer curva suave razoavel.
const SLOPE_FACTOR: float = 2.0
const NIGHT_STEPS: int = 20
const FRAME: float = 1.0 / 60.0


func _api() -> Array:
	var s: GDScript = need_script(OL.SCRIPT_PATH)
	if s == null:
		return []
	need_script(OL.PARAMS_SCRIPT_PATH)
	var p: Resource = OL.params()
	if p == null:
		fail_test("contrato: falta %s (LightConcealmentParams, D-141 em dados)" % OL.DATA_PATH)
		return []
	var have: PackedStringArray = OL.static_methods(s)
	for m: String in OL.PURE_API:
		if not have.has(m):
			fail_test("contrato: LightConcealment.%s(...) estatico" % m)
			return []
	for f: String in OL.FIELDS:
		if not need_prop(p, f):
			return []
	return [s, p]


func test_dados_em_arquivo_e_nas_faixas() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var p: Resource = a[1]
	var text: String = FileAccess.get_file_as_string(OL.DATA_PATH)
	for f: String in OL.FIELDS:
		assert_true(text.contains("\n%s = " % f), "%s escrito no %s (dados, nao numero solto)" % [f, OL.DATA_PATH])
	var lit: float = num(p, "lit_level")
	var dark: float = num(p, "dark_level")
	assert_between(lit, OL.LIT_MIN, OL.LIT_MAX, "lit_level")
	assert_between(dark, OL.DARK_MIN, OL.DARK_MAX, "dark_level")
	assert_gte(lit - dark, OL.BAND_MIN, "penumbra larga entre escuro e iluminado (transicao suave)")
	assert_between(num(p, "min_visibility"), 0.0, OL.MIN_VIS_MAX, "min_visibility: oculto (0) ou so um contorno minimo")
	assert_between(num(p, "day_ambient"), lit, 1.0, "de dia o sol ilumina tudo (day_ambient >= lit_level)")
	assert_between(num(p, "night_ambient"), 0.0, dark, "de noite, fora de qualquer luz, fica escuro (night_ambient <= dark_level)")
	assert_gte(num(p, "hero_light_intensity") + num(p, "night_ambient"), lit + OL.HERO_MARGIN,
		"perto da heroina a luz dela ilumina mesmo de noite")
	assert_between(num(p, "falloff_start"), OL.FALLOFF_MIN, OL.FALLOFF_MAX, "falloff_start (fracao do raio com luz cheia)")
	assert_between(num(p, "fade_seconds"), OL.FADE_MIN, OL.FADE_MAX, "fade_seconds (transicao sem estalo e sem atraso grande)")
	assert_between(num(p, "telegraph_min_visibility"), OL.TELEGRAPH_MIN, 1.0, "aviso de ataque sempre legivel")


func test_luz_ambiente_pelo_dia_e_noite() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	assert_almost_eq(OL.ambient(s, p, 0.0), num(p, "day_ambient"), OL.EPS, "dia (night_factor 0) = day_ambient")
	assert_almost_eq(OL.ambient(s, p, 1.0), num(p, "night_ambient"), OL.EPS, "noite (night_factor 1) = night_ambient")
	var prev: float = OL.ambient(s, p, 0.0)
	for k: int in range(1, NIGHT_STEPS + 1):
		var cur: float = OL.ambient(s, p, float(k) / float(NIGHT_STEPS))
		assert_lte(cur, prev + OL.EPS, "a luz ambiente so cai do dia para a noite (night=%.2f)" % (float(k) / NIGHT_STEPS))
		prev = cur


func test_luz_pontual_cai_suave_com_a_distancia() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var r: float = OL.VISION
	var fs: float = num(p, "falloff_start")
	for inten: float in [0.5, 1.0]:
		assert_almost_eq(OL.point(s, p, 0.0, r, inten), inten, OL.EPS, "no centro: a intensidade (%.1f)" % inten)
		assert_almost_eq(OL.point(s, p, fs * r * 0.99, r, inten), inten, OL.EPS, "ate falloff_start x raio: luz cheia")
		assert_almost_eq(OL.point(s, p, r, r, inten), 0.0, OL.EPS, "no raio: zero")
		assert_almost_eq(OL.point(s, p, r + 3.0, r, inten), 0.0, OL.EPS, "fora do raio: zero")
		var max_step: float = inten * STEP_D / (r * (1.0 - fs)) * SLOPE_FACTOR + OL.EPS
		var prev: float = OL.point(s, p, 0.0, r, inten)
		var d: float = STEP_D
		while d <= r + 1.0:
			var cur: float = OL.point(s, p, d, r, inten)
			assert_lte(cur, prev + OL.EPS, "nunca sobe com a distancia (d=%.2f)" % d)
			assert_lte(absf(cur - prev), max_step, "sem degrau (d=%.2f)" % d)
			prev = cur
			d += STEP_D
	assert_almost_eq(OL.point(s, p, 1.0, 0.0, 1.0), 0.0, OL.EPS, "raio 0 nao ilumina (sem divisao por zero)")


func test_visibilidade_e_zona_pelo_nivel_de_luz() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var lit: float = num(p, "lit_level")
	var dark: float = num(p, "dark_level")
	var mv: float = num(p, "min_visibility")
	assert_almost_eq(OL.vis(s, p, 1.0), 1.0, OL.EPS, "luz cheia: visivel")
	assert_almost_eq(OL.vis(s, p, lit), 1.0, OL.EPS, "no lit_level: visivel")
	assert_almost_eq(OL.vis(s, p, dark), mv, OL.EPS, "no dark_level: so o minimo")
	assert_almost_eq(OL.vis(s, p, 0.0), mv, OL.EPS, "sem luz: so o minimo (contorno ou nada)")
	assert_eq(OL.zone(s, p, 1.0), OL.ZONE_LIT, "zona iluminado")
	assert_eq(OL.zone(s, p, lit + OL.EPS), OL.ZONE_LIT, "acima do lit_level: iluminado")
	assert_eq(OL.zone(s, p, (lit + dark) * 0.5), OL.ZONE_PENUMBRA, "entre os dois: penumbra")
	assert_eq(OL.zone(s, p, dark - OL.EPS), OL.ZONE_DARK, "abaixo do dark_level: escuro")
	assert_eq(OL.zone(s, p, 0.0), OL.ZONE_DARK, "sem luz: escuro")
	var mid: float = OL.vis(s, p, (lit + dark) * 0.5)
	assert_true(mid > mv + 0.05 and mid < 0.95, "na penumbra fica parcialmente oculto (%.2f)" % mid)
	var max_step: float = STEP_L / (lit - dark) * SLOPE_FACTOR * (1.0 - mv) + OL.EPS
	var prev: float = OL.vis(s, p, 0.0)
	var l: float = STEP_L
	while l <= 1.0:
		var cur: float = OL.vis(s, p, l)
		assert_gte(cur, prev - OL.EPS, "mais luz nunca esconde mais (l=%.3f)" % l)
		assert_lte(absf(cur - prev), max_step, "transicao suave pela intensidade (l=%.3f)" % l)
		if absf(cur - prev) > max_step or cur < prev - OL.EPS:
			break
		prev = cur
		l += STEP_L


func test_detalhes_e_barra_esmaecem_mais_que_o_corpo() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var mv: float = num(p, "min_visibility")
	assert_almost_eq(OL.detail(s, p, 1.0), 1.0, OL.EPS, "iluminado: barra e detalhes inteiros")
	assert_almost_eq(OL.detail(s, p, mv), 0.0, OL.EPS, "no minimo: barra e detalhes somem")
	assert_almost_eq(OL.detail(s, p, 0.0), 0.0, OL.EPS, "sem luz: barra e detalhes somem")
	var prev: float = 0.0
	for k: int in range(0, 101):
		var v: float = float(k) / 100.0
		var d: float = OL.detail(s, p, v)
		assert_lte(d, v + OL.EPS, "detalhes nunca mais visiveis que o corpo (v=%.2f)" % v)
		assert_gte(d, prev - OL.EPS, "monotono (v=%.2f)" % v)
		prev = d
	var half: float = (1.0 + mv) * 0.5
	var dh: float = OL.detail(s, p, half)
	assert_true(dh > 0.02 and dh < 0.95, "na penumbra a barra fica esmaecida, nao some nem fica inteira (%.2f)" % dh)


func test_suavizacao_no_tempo() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var fade: float = num(p, "fade_seconds")
	var max_step: float = FRAME / fade + OL.EPS
	var v: float = 1.0
	var frames: int = 0
	while v > 0.0 + OL.EPS and frames < 600:
		var nv: float = float(s.call(&"step_visibility", p, v, 0.0, FRAME))
		assert_lte(v - nv, max_step, "cai no maximo 1/fade_seconds por segundo")
		assert_lte(nv, v + OL.EPS, "vai na direcao do alvo")
		v = nv
		frames += 1
	assert_lte(float(frames) * FRAME, fade + 0.05, "chega ao alvo em ~fade_seconds")
	assert_almost_eq(float(s.call(&"step_visibility", p, 0.2, 0.7, 10.0)), 0.7, OL.EPS, "passo grande: chega no alvo e para (sem passar)")
	assert_almost_eq(float(s.call(&"step_visibility", p, 0.5, 0.5, FRAME)), 0.5, OL.EPS, "no alvo fica")
	var up: float = float(s.call(&"step_visibility", p, 0.0, 1.0, FRAME))
	assert_true(up > 0.0 and up <= max_step, "sobe tambem com o mesmo limite (%.3f)" % up)


## D-141 aplicada aos dados com o raio de visao do jogo (= alcance da LuzHeroina, D-104).
func test_de_dia_tudo_iluminado_de_noite_so_perto_dela() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	var r: float = OL.VISION
	var d: float = 0.0
	while d <= r:
		assert_eq(OL.zone(s, p, OL.hero_level(s, p, 0.0, d, r)), OL.ZONE_LIT, "de dia, a %.1f m: iluminado (sol)" % d)
		d += 0.5
	assert_eq(OL.zone(s, p, OL.hero_level(s, p, 1.0, OL.NEAR_FRAC * r, r)), OL.ZONE_LIT, "de noite, perto dela: iluminado")
	assert_eq(OL.zone(s, p, OL.hero_level(s, p, 1.0, OL.EDGE_FRAC * r, r)), OL.ZONE_DARK, "de noite, na borda da visao: escuro")
	assert_eq(OL.zone(s, p, OL.hero_level(s, p, 1.0, r + 4.0, r)), OL.ZONE_DARK, "de noite, fora da luz: escuro")
	# A penumbra existe e e larga (transicao suave, sem degrau seco).
	var width: float = 0.0
	d = 0.0
	while d <= r:
		if OL.zone(s, p, OL.hero_level(s, p, 1.0, d, r)) == OL.ZONE_PENUMBRA:
			width += 0.05
		d += 0.05
	assert_gte(width, OL.PENUMBRA_MIN_WIDTH, "de noite, penumbra de pelo menos %.1f m ao redor da luz" % OL.PENUMBRA_MIN_WIDTH)
	# De noite a ocultacao pesa mais: em nenhum ponto a noite mostra mais que o dia, e o entardecer fica no meio.
	for frac: float in [0.2, 0.5, 0.8, 0.95, 1.2]:
		var vd: float = OL.vis(s, p, OL.hero_level(s, p, 0.0, frac * r, r))
		var vh: float = OL.vis(s, p, OL.hero_level(s, p, 0.5, frac * r, r))
		var vn: float = OL.vis(s, p, OL.hero_level(s, p, 1.0, frac * r, r))
		assert_true(vn <= vh + OL.EPS and vh <= vd + OL.EPS, "a %.0f%% do raio: noite <= entardecer <= dia (%.2f, %.2f, %.2f)" % [frac * 100.0, vn, vh, vd])


func test_deterministico() -> void:
	var a: Array = _api()
	if a.is_empty():
		return
	var s: GDScript = a[0]
	var p: Resource = a[1]
	for l: float in [0.0, 0.13, 0.4, 0.77, 1.0]:
		assert_eq(OL.vis(s, p, l), OL.vis(s, p, l), "mesma entrada, mesma saida")
	assert_eq(OL.point(s, p, 5.3, 12.0, 1.0), OL.point(s, p, 5.3, 12.0, 1.0), "mesma entrada, mesma saida")
