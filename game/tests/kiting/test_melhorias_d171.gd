extends "res://tests/_support/arma_d126.gd"
## D-171: cinco tomos novos no sorteio da subida de nivel (D-158 fase 2), no Sobrevivencia (submode
## "survivor", D-170): Multiplicacao (+1 projetil por ataque, em leque, ate +3), Volume (+15% no tamanho
## e na area de acerto do projetil, ate +60%), Impeto (+15% na velocidade do projetil, ate +60%),
## Sanguessuga (cura 3% do dano causado, ate 12%) e Couraca (-6% de dano recebido, ate -30%).
## Dados, efeito observavel na partida, teto, sorteio, escolha do chefe, seletor (D-158 fase 4), simbolo
## e modelo proprios (D-163) e descricao em portugues com os numeros (D-168).
## Contrato: tests/CONTRATO_melhorias_d171.md.

const PARAMS: String = "res://data/nivel_partida.tres"
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const CHEFE_D := preload("res://tests/_support/chefe_d134.gd")
const DR := preload("res://tests/_support/drops_d163.gd")

const NEW_IDS: PackedStringArray = ["multiplicacao", "volume", "impeto", "sanguessuga", "couraca"]
const OLD_IDS: PackedStringArray = ["velocidade", "ataque", "recarga", "dano", "vida", "coleta", "experiencia"]
## id -> [nome, icone, buff_stat, bonus da 1a pilha, teto, pilhas ate o teto]
const SPEC: Dictionary = {
	"multiplicacao": ["Multiplicação", "MUL", "projectile_count", 1.0, 3.0, 3],
	"volume": ["Volume", "VOL", "projectile_size", 0.15, 0.6, 4],
	"impeto": ["Ímpeto", "IMP", "projectile_speed", 0.15, 0.6, 4],
	"sanguessuga": ["Sanguessuga", "SAN", "lifesteal", 0.03, 0.12, 4],
	"couraca": ["Couraça", "COU", "damage_reduction", 0.06, 0.30, 5],
}
const TOME_API: PackedStringArray = ["get_projectile_count", "get_projectile_size_mult", "get_projectile_hit_radius",
	"get_lifesteal", "get_damage_taken_mult", "get_attack_projectile_speed", "get_upgrade_stacks", "get_upgrade_bonus"]
const LEVELING_API: PackedStringArray = ["add_xp", "is_choosing", "get_cards", "choose_card", "is_card_valid",
	"apply_card", "is_card_allowed", "get_selector_off", "get_pending_choices"]
const SYMBOL_MIN_PX: int = 64
const SYMBOL_OPAQUE: Vector2 = Vector2(0.12, 0.70)
const DESC_MAX: int = 120
const PT_HINTS: PackedStringArray = [" de ", " do ", " da ", " dos ", " das ", " e ", " com ", " por ", " em ", " ao ",
	"á", "ã", "ç", "é", "ê", "ó", "í", "ú", "â", "õ"]
const EN_WORDS: PackedStringArray = [" the ", " and ", " of ", " per ", " with "]
const SEEDS: Array = [1001, 2002, 3003]
const DRAW_OPENS: int = 39


# === apoio =====================================================================================

func _params() -> Resource:
	if not ResourceLoader.exists(PARAMS):
		fail_test("falta %s" % PARAMS)
		return null
	return load(PARAMS)


func _tome(id: String) -> Resource:
	var p: Resource = _params()
	if p == null or not need_method(p, "get_tome"):
		return null
	var t: Resource = p.call(&"get_tome", id) as Resource
	if t == null:
		fail_test("D-171: get_tome('%s') nulo (o tomo nao esta nos dados de %s)" % [id, PARAMS])
	return t


func _field(id: String, i: int) -> Variant:
	return (SPEC[id] as Array)[i]


func _bonus(id: String, n: int) -> float:
	return minf(float(_field(id, 4)), float(_field(id, 3)) * float(n))


## Sobrevivencia com a progressao ligada e um inimigo parado (vida enorme) a 4 m. `cfg` sobrescreve.
func _mode(cfg: Dictionary = {}) -> Node:
	var full: Dictionary = {"submode": "survivor", "leveling": true, "pickup_drop_chance": 0.0, "enemies": [[4, 0, 0]],
		"enemies_passive": true, "elo": "bronze"}
	full.merge(cfg, true)
	var m: Node = await arsenal_mode(full)
	if m == null:
		return null
	for meth: String in ["get_leveling", "get_player"]:
		if not need_method(m, meth):
			return null
	return m


func _hero(m: Node) -> Node3D:
	var p: Node3D = m.call(&"get_player") as Node3D
	if p == null:
		fail_test("sem a heroina")
		return null
	for meth: String in TOME_API:
		if not need_method(p, meth):
			return null
	return p


func _lv(m: Node) -> Node:
	var l: Node = m.call(&"get_leveling") as Node if m != null else null
	if l == null:
		fail_test("com 'leveling' = true, get_leveling() devolve o no Leveling")
		return null
	for meth: String in LEVELING_API:
		if not need_method(l, meth):
			return null
	return l


## Aplica o tomo `id` n vezes pela carta (o caminho do jogador). Devolve quantas valeram.
func _pick(l: Node, id: String, n: int) -> int:
	var ok: int = 0
	for i: int in n:
		if bool(l.call(&"apply_card", {"kind": "tomo", "id": id})):
			ok += 1
	return ok


func _key(c: Dictionary) -> String:
	match str(c.get("kind", "")):
		"melhoria_arma":
			return "melhoria_arma:%s:%s" % [c.get("id", ""), c.get("stat", "")]
		"cura":
			return "cura"
	return "%s:%s" % [c.get("kind", ""), c.get("id", "")]


## Sobe de nivel escolhendo sempre uma carta de tomo novo, se houver, senao a 0. Devolve as chaves vistas.
func _draw_keys(l: Node, n: int) -> Array:
	var seen: Array = []
	var guard: int = 0
	l.call(&"add_xp", 100000.0)
	await step(2)
	while bool(l.call(&"is_choosing")) and guard < n * 3 and seen.size() < n:
		var cards: Array = l.call(&"get_cards") as Array
		var pick: int = 0
		for i: int in cards.size():
			var k: String = _key(cards[i] as Dictionary)
			seen.append(k)
			if NEW_IDS.has(k.trim_prefix("tomo:")) and pick == 0:
				pick = i
		l.call(&"choose_card", pick)
		guard += 1
		await step(1)
	return seen


func _numbers(text: String) -> Array[float]:
	var out: Array[float] = []
	var re: RegEx = RegEx.new()
	re.compile("\\d+(?:[.,]\\d+)?")
	for mt: RegExMatch in re.search_all(text):
		out.append(float(mt.get_string().replace(",", ".")))
	return out


func _has_num(text: String, v: float) -> bool:
	for n: float in _numbers(text):
		if absf(n - v) <= 0.06:
			return true
	return false


func _is_pt(text: String) -> bool:
	var low: String = " " + text.to_lower() + " "
	for w: String in EN_WORDS:
		if low.contains(w):
			return false
	for h: String in PT_HINTS:
		if low.contains(h):
			return true
	return false


## Ataque do modo `m` (inimigo a 4 m): devolve {shots (Array[Node3D] no 1o quadro visivel), fx, hero, target}.
func _first_volley(m: Node) -> Dictionary:
	var p: Node3D = _hero(m)
	var e: Node3D = enemy(m, 0, true)
	if p == null or e == null:
		return {}
	var fx: Object = fx_of(p)
	if fx == null:
		return {}
	p.call(&"command_attack", e)
	for i: int in WAIT_FRAMES:
		await get_tree().physics_frame
		var v: Array[Node3D] = visible_shots(fx)
		if not v.is_empty():
			return {"shots": v, "fx": fx, "hero": p, "target": e}
	fail_test("a heroina nao disparou em %d quadros" % WAIT_FRAMES)
	return {}


# === dados =====================================================================================

func test_dados_dos_cinco_tomos() -> void:
	var p: Resource = _params()
	if p == null or not need_method(p, "tome_ids"):
		return
	var ids: PackedStringArray = p.call(&"tome_ids") as PackedStringArray
	assert_eq(ids.size(), 12, "D-171: 12 tomos no sorteio (7 de antes + 5 novos)")
	for id: String in OLD_IDS + NEW_IDS:
		assert_true(ids.has(id), "tome_ids() tem %s" % id)
	var icons: Dictionary = {}
	for id: String in OLD_IDS:
		var o: Resource = _tome(id)
		if o != null:
			icons[str(o.get("icon"))] = id
	for id: String in NEW_IDS:
		var t: Resource = _tome(id)
		if t == null:
			continue
		assert_eq(str(t.get("id")), id, "%s: id" % id)
		assert_eq(str(t.get("kind")), "tomo", "%s: kind = tomo" % id)
		assert_eq(str(t.get("name")), str(_field(id, 0)), "%s: nome em portugues" % id)
		assert_eq(str(t.get("icon")), str(_field(id, 1)), "%s: icone do HUD" % id)
		assert_false(icons.has(str(t.get("icon"))), "%s: icone proprio (igual ao de %s)" % [id, icons.get(str(t.get("icon")), "")])
		icons[str(t.get("icon"))] = id
		assert_eq(str(t.get("buff_stat")), str(_field(id, 2)), "%s: buff_stat" % id)
		assert_almost_eq(float(t.get("stack_bonus")), float(_field(id, 3)), 0.0001, "%s: bonus por pilha" % id)
		assert_almost_eq(float(t.get("stack_cap")), float(_field(id, 4)), 0.0001, "%s: teto" % id)
		assert_almost_eq(float(t.get("stack_decay")), 1.0, 0.0001, "%s: sem retorno decrescente (cada escolha vale o mesmo)" % id)
		assert_almost_eq(float(t.call(&"bonus_for", 1)), float(_field(id, 3)), 0.0001, "%s: 1 pilha" % id)
		var n: int = int(_field(id, 5))
		assert_almost_eq(float(t.call(&"bonus_for", n)), float(_field(id, 4)), 0.0001, "%s: %d pilhas chegam ao teto" % [id, n])
		assert_almost_eq(float(t.call(&"bonus_for", n + 3)), float(_field(id, 4)), 0.0001, "%s: nunca passa do teto" % id)
		assert_lt(float(t.call(&"bonus_for", n - 1)), float(_field(id, 4)) - 1.0e-6, "%s: %d pilhas ainda abaixo do teto" % [id, n - 1])
		assert_eq(DR.palette_problem(t.get("color") as Color), "", "%s: cor na paleta, sem neon" % id)


func test_descricao_em_portugues_com_os_numeros() -> void:
	for id: String in NEW_IDS:
		var t: Resource = _tome(id)
		if t == null:
			continue
		if not need_prop(t, "description"):
			continue
		var d: String = str(t.get("description")).strip_edges()
		assert_ne(d, "", "%s: descricao" % id)
		assert_lte(d.length(), DESC_MAX, "%s: descricao curta (%d)" % [id, d.length()])
		assert_true(_is_pt(d), "%s: em portugues (%s)" % [id, d])
		var b: float = float(_field(id, 3)) * (1.0 if id == "multiplicacao" else 100.0)
		var cap: float = float(_field(id, 4)) * (1.0 if id == "multiplicacao" else 100.0)
		assert_true(_has_num(d, b), "%s: cita o numero de cada escolha (%s) em '%s'" % [id, b, d])
		assert_true(_has_num(d, cap), "%s: cita o teto (%s) em '%s'" % [id, cap, d])
	var md: String = str(_tome("multiplicacao").get("description")).to_lower() if _tome("multiplicacao") != null else ""
	assert_true(md.contains("projétil") or md.contains("projetil"), "Multiplicacao fala de projetil")
	assert_false(md.contains("%"), "Multiplicacao conta projeteis, nao percentual")
	for id: String in ["volume", "impeto", "sanguessuga", "couraca"]:
		var t: Resource = _tome(id)
		if t != null:
			assert_true(str(t.get("description")).contains("%"), "%s: o texto traz percentual" % id)


func test_simbolo_modelo_e_cor_proprios() -> void:
	if not ResourceLoader.exists(DR.MODELS_DATA):
		fail_test("falta %s" % DR.MODELS_DATA)
		return
	var r: Resource = load(DR.MODELS_DATA)
	var tomes: Dictionary = r.get("tomes") as Dictionary
	var cols: Dictionary = {}
	var syms: Dictionary = {}
	var masks: Dictionary = {}
	for id: String in OLD_IDS:
		var e: Dictionary = tomes.get(id, {}) as Dictionary
		if e.is_empty():
			continue
		cols[id] = e.get("color")
		syms[str(e.get("symbol", ""))] = id
		var img0: Image = DR.image_of(load(str(e.get("symbol", ""))) as Texture2D) if ResourceLoader.exists(str(e.get("symbol", ""))) else null
		if img0 != null:
			masks[id] = DR.alpha_mask(img0)
	for id: String in NEW_IDS:
		var e: Dictionary = tomes.get(id, {}) as Dictionary
		if e.is_empty():
			fail_test("D-171/D-163: modelos_itens.tres, tomes sem a entrada '%s'" % id)
			continue
		var scene: String = str(e.get("scene", ""))
		assert_true(scene.begins_with(DR.ITEMS_DIR) and (scene.to_lower().contains("livro") or scene.to_lower().contains("tomo")),
			"%s: o tomo cai como livro (%s)" % [id, scene])
		assert_true(ResourceLoader.exists(scene), "%s: modelo %s existe" % [id, scene])
		var sym: String = str(e.get("symbol", ""))
		assert_true(sym.begins_with(DR.SYMBOLS_DIR), "%s: simbolo em %s (achou '%s')" % [id, DR.SYMBOLS_DIR, sym])
		assert_false(syms.has(sym), "%s: simbolo proprio (igual ao de %s)" % [id, syms.get(sym, "")])
		syms[sym] = id
		var c: Variant = e.get("color", null)
		if c is Color:
			assert_eq(DR.palette_problem(c as Color), "", "%s: cor da capa na paleta" % id)
			for other: Variant in cols.keys():
				if cols[other] is Color:
					assert_gte(DR.rgb_dist(c as Color, cols[other] as Color), DR.MIN_DIST_TOME,
						"%s e %s: capas com cores distintas" % [id, other])
			cols[id] = c
			var t: Resource = _tome(id)
			if t != null:
				assert_lte(DR.rgb_dist(c as Color, t.get("color") as Color), DR.COLOR_TOL,
					"%s: a cor da queda e a do dado do tomo" % id)
		else:
			fail_test("%s: 'color' (Color) na entrada" % id)
		if not ResourceLoader.exists(sym):
			fail_test("%s: simbolo %s nao existe" % [id, sym])
			continue
		var img: Image = DR.image_of(load(sym) as Texture2D)
		if img == null:
			fail_test("%s: simbolo nao e uma textura legivel" % id)
			continue
		assert_true(img.get_width() >= SYMBOL_MIN_PX and img.get_height() >= SYMBOL_MIN_PX,
			"%s: simbolo com pelo menos %d px (%dx%d)" % [id, SYMBOL_MIN_PX, img.get_width(), img.get_height()])
		assert_between(DR.opaque_fraction(img), SYMBOL_OPAQUE.x, SYMBOL_OPAQUE.y, "%s: simbolo com forma" % id)
		var mk: PackedByteArray = DR.alpha_mask(img)
		for other: Variant in masks.keys():
			assert_lte(DR.iou(mk, masks[other] as PackedByteArray), DR.MAX_IOU_SYMBOL_ITEM,
				"%s e %s: simbolos com formas distintas" % [id, other])
		masks[id] = mk


# === efeito na partida (Sobrevivencia) =========================================================

func test_multiplicacao_mais_projeteis_por_ataque_em_leque() -> void:
	var counts: Array = []
	for n: int in [0, 1, 3]:
		var m: Node = await _mode()
		var l: Node = _lv(m)
		if l == null:
			return
		var p: Node3D = _hero(m)
		if p == null:
			return
		if n > 0:
			assert_eq(_pick(l, "multiplicacao", n), n, "%d escolhas da Multiplicacao valem" % n)
		assert_eq(int(p.call(&"get_projectile_count")), 1 + n, "get_projectile_count() = 1 + %d" % n)
		await step(2)
		var landed: Array[int] = []
		p.connect(&"attack_landed", func(_t: Node3D) -> void: landed.append(Engine.get_physics_frames()))
		var v: Dictionary = await _first_volley(m)
		if v.is_empty():
			return
		var shots: Array = v["shots"]
		assert_eq(shots.size(), 1 + n, "%d pilha(s): %d projetil(is) saem no mesmo ataque" % [n, 1 + n])
		counts.append(shots.size())
		if n > 0:
			# Em leque: pouco depois de sair, os projeteis nao estao todos no mesmo ponto.
			await step(4)
			var live: Array[Node3D] = visible_shots(v["fx"] as Object)
			if live.size() == 1 + n:
				var spread: float = 0.0
				for i: int in live.size():
					for j: int in range(i + 1, live.size()):
						spread = maxf(spread, live[i].global_position.distance_to(live[j].global_position))
				assert_gt(spread, 0.1, "%d projeteis abertos em leque (maior distancia entre eles %.3f m)" % [1 + n, spread])
		await wait_until(func() -> bool: return landed.size() >= 1 + n, 4.0)
		assert_gte(landed.size(), 1 + n, "%d projetil(is) chegam ao alvo" % [1 + n])
		m.queue_free()
		await step(3)
	assert_eq(counts, [1, 2, 4], "1, 2 e 4 projeteis por ataque com 0, 1 e 3 escolhas")


func test_volume_projetil_maior_e_area_de_acerto_maior() -> void:
	var m0: Node = await _mode()
	var p0: Node3D = _hero(m0)
	if p0 == null:
		return
	var base_r: float = float(p0.call(&"get_projectile_hit_radius"))
	var base_s: float = float(p0.call(&"get_projectile_size_mult"))
	assert_gt(base_r, 0.0, "D-171: o projetil tem area de acerto (raio base > 0)")
	assert_almost_eq(base_s, 1.0, 0.0001, "sem tomo: tamanho x1")
	var v0: Dictionary = await _first_volley(m0)
	if v0.is_empty():
		return
	await step(2)
	var s0: float = (visible_shots(v0["fx"] as Object)[0] as Node3D).scale.x
	m0.queue_free()
	await step(3)
	var prev: float = 1.0
	for n: int in range(1, 5):
		var m: Node = await _mode()
		var l: Node = _lv(m)
		var p: Node3D = _hero(m)
		if l == null or p == null:
			return
		_pick(l, "volume", n)
		var b: float = _bonus("volume", n)
		assert_almost_eq(float(p.call(&"get_upgrade_bonus", "volume")), b, 0.0001, "%d pilhas: bonus %.2f" % [n, b])
		assert_almost_eq(float(p.call(&"get_projectile_size_mult")), 1.0 + b, 0.0001, "tamanho x(1 + bonus)")
		assert_almost_eq(float(p.call(&"get_projectile_hit_radius")), base_r * (1.0 + b), 0.0001, "area de acerto x(1 + bonus)")
		assert_gt(float(p.call(&"get_projectile_size_mult")), prev, "cada escolha aumenta")
		prev = float(p.call(&"get_projectile_size_mult"))
		if n == 1 or n == 4:
			var v: Dictionary = await _first_volley(m)
			if v.is_empty():
				return
			await step(2)
			var s: float = (visible_shots(v["fx"] as Object)[0] as Node3D).scale.x
			assert_almost_eq(s / s0, 1.0 + b, 0.02, "o projetil em voo e %.0f%% maior (escala %.3f / %.3f)" % [b * 100.0, s, s0])
		m.queue_free()
		await step(3)


func test_impeto_projetil_mais_rapido() -> void:
	var m0: Node = await _mode()
	var p0: Node3D = _hero(m0)
	if p0 == null:
		return
	var base: float = float(p0.call(&"get_attack_projectile_speed"))
	var v0: Dictionary = await _first_volley(m0)
	if v0.is_empty():
		return
	var flight0: float = await _flight_speed(v0)
	m0.queue_free()
	await step(3)
	for n: int in [1, 4]:
		var m: Node = await _mode()
		var l: Node = _lv(m)
		var p: Node3D = _hero(m)
		if l == null or p == null:
			return
		_pick(l, "impeto", n)
		var b: float = _bonus("impeto", n)
		assert_almost_eq(float(p.call(&"get_attack_projectile_speed")), base * (1.0 + b), 0.01, "%d pilhas: velocidade x(1 + %.2f)" % [n, b])
		var v: Dictionary = await _first_volley(m)
		if v.is_empty():
			return
		var fl: float = await _flight_speed(v)
		assert_almost_eq(fl / flight0, 1.0 + b, 0.06, "voo medido %.1f m/s contra %.1f m/s sem o tomo" % [fl, flight0])
		m.queue_free()
		await step(3)


## Velocidade (m/s no chao) do 1o projetil, medida entre 3 quadros de voo.
func _flight_speed(v: Dictionary) -> float:
	var s: Node3D = (v["shots"] as Array)[0] as Node3D
	await step(1)
	var a: Vector3 = s.global_position
	await step(3)
	var b: Vector3 = s.global_position
	var ground: float = Vector2(b.x - a.x, b.z - a.z).length()
	return ground / (3.0 * FRAME)


func test_sanguessuga_cura_parte_do_dano_causado() -> void:
	for n: int in [0, 1, 4]:
		var m: Node = await _mode()
		var l: Node = _lv(m)
		var p: Node3D = _hero(m)
		if l == null or p == null:
			return
		var e: Node3D = enemy(m, 0, true)
		if n > 0:
			_pick(l, "sanguessuga", n)
		var b: float = _bonus("sanguessuga", n) if n > 0 else 0.0
		assert_almost_eq(float(p.call(&"get_lifesteal")), b, 0.0001, "%d pilhas: roubo de vida %.2f" % [n, b])
		var mx: float = float(p.get("max_hp"))
		p.set("hp", mx * 0.4)
		var dealt: Array[float] = record(e)
		p.call(&"command_attack", e)
		await wait_until(func() -> bool: return not dealt.is_empty(), 4.0)
		if dealt.is_empty():
			fail_test("pre-condicao: a heroina acertou o inimigo")
			return
		await step(2)
		var want: float = mx * 0.4 + dealt[0] * b
		if dealt.size() > 1:
			want = mx * 0.4 + (dealt[0] + dealt[1]) * b if dealt.size() == 2 else NAN
		if not is_nan(want):
			assert_almost_eq(float(p.get("hp")), want, 0.05, "%d pilhas: curou %.0f%% de %.2f de dano" % [n, b * 100.0, dealt[0]])
		else:
			assert_gt(float(p.get("hp")), mx * 0.4 if n > 0 else mx * 0.4 - 0.001, "curou")
		if n == 0:
			assert_almost_eq(float(p.get("hp")), mx * 0.4, 0.001, "sem o tomo nao cura")
		m.queue_free()
		await step(3)


func test_sanguessuga_nao_passa_da_vida_maxima_e_golpe_sofrido_nao_cura() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	var p: Node3D = _hero(m)
	if l == null or p == null:
		return
	var e: Node3D = enemy(m, 0, true)
	_pick(l, "sanguessuga", 4)
	var mx: float = float(p.get("max_hp"))
	p.set("hp", mx - 0.0001)
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return Log.find("combat", "player_attack_landed").size() >= 1, 4.0)
	await step(2)
	assert_lte(float(p.get("hp")), mx + 0.0001, "a cura nunca passa da vida maxima")
	assert_almost_eq(float(p.get("hp")), mx, 0.001, "quase cheia: enche ate o maximo")
	var hp1: float = float(p.get("hp"))
	p.call(&"take_hit", 5.0, "teste")
	assert_lt(float(p.get("hp")), hp1, "tomar dano tira vida (o roubo de vida e so de quem causa dano)")


func test_couraca_reduz_o_dano_recebido() -> void:
	for n: int in [0, 1, 3, 5]:
		var m: Node = await _mode()
		var l: Node = _lv(m)
		var p: Node3D = _hero(m)
		if l == null or p == null:
			return
		if n > 0:
			assert_eq(_pick(l, "couraca", n), n, "%d escolhas da Couraca valem" % n)
		var b: float = _bonus("couraca", n) if n > 0 else 0.0
		assert_almost_eq(float(p.call(&"get_damage_taken_mult")), 1.0 - b, 0.0001, "%d pilhas: dano recebido x%.2f" % [n, 1.0 - b])
		await step(2)
		var hp0: float = float(p.get("hp"))
		p.call(&"take_hit", 10.0, "teste")
		assert_almost_eq(hp0 - float(p.get("hp")), 10.0 * (1.0 - b), 0.001, "%d pilhas: um golpe de 10 tira %.2f" % [n, 10.0 * (1.0 - b)])
		m.queue_free()
		await step(3)


func test_couraca_vale_para_projetil_inimigo_tambem() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	var p: Node3D = _hero(m)
	if l == null or p == null:
		return
	_pick(l, "couraca", 5)
	await step(2)
	for kind: String in ["auto", "projectile"]:
		var hp0: float = float(p.get("hp"))
		p.call(&"take_hit", 20.0, "teste", kind)
		assert_almost_eq(hp0 - float(p.get("hp")), 14.0, 0.001, "golpe '%s' de 20 com -30%% tira 14" % kind)
		await step(1)


func test_tetos_nunca_passam_e_a_carta_some_no_teto() -> void:
	for id: String in NEW_IDS:
		var m: Node = await _mode()
		var l: Node = _lv(m)
		var p: Node3D = _hero(m)
		if l == null or p == null:
			return
		var n: int = int(_field(id, 5))
		var cap: float = float(_field(id, 4))
		assert_eq(_pick(l, id, n), n, "%s: %d escolhas valem" % [id, n])
		assert_almost_eq(float(p.call(&"get_upgrade_bonus", id)), cap, 0.0001, "%s: no teto %.2f" % [id, cap])
		assert_false(bool(l.call(&"is_card_valid", {"kind": "tomo", "id": id})), "%s: no teto a carta nao e valida" % id)
		assert_false(bool(l.call(&"apply_card", {"kind": "tomo", "id": id})), "%s: no teto apply_card recusa" % id)
		assert_eq(int(p.call(&"get_upgrade_stacks", id)), n, "%s: as pilhas nao passam de %d" % [id, n])
		for k: int in 5:
			p.call(&"add_upgrade", _tome(id))  # caminho das quedas: ainda assim o bonus fica no teto
		assert_almost_eq(float(p.call(&"get_upgrade_bonus", id)), cap, 0.0001, "%s: o bonus nunca passa do teto" % id)
		match id:
			"multiplicacao":
				assert_eq(int(p.call(&"get_projectile_count")), 4, "no maximo 4 projeteis por ataque (1 + 3)")
			"volume":
				assert_almost_eq(float(p.call(&"get_projectile_size_mult")), 1.6, 0.0001, "no maximo +60% de tamanho")
			"impeto":
				assert_lte(float(p.call(&"get_attack_projectile_speed")) / maxf(float(p.get("kit").get("attack_projectile_speed")), 0.001),
					1.6001, "no maximo +60% de velocidade")
			"sanguessuga":
				assert_almost_eq(float(p.call(&"get_lifesteal")), 0.12, 0.0001, "no maximo 12%")
			"couraca":
				assert_almost_eq(float(p.call(&"get_damage_taken_mult")), 0.7, 0.0001, "no maximo -30%")
		m.queue_free()
		await step(3)


func test_pode_escolher_varias_vezes_e_a_pilha_conta() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	var p: Node3D = _hero(m)
	if l == null or p == null:
		return
	for id: String in NEW_IDS:
		for k: int in range(1, int(_field(id, 5)) + 1):
			assert_true(bool(l.call(&"is_card_valid", {"kind": "tomo", "id": id})), "%s: a escolha %d ainda e valida" % [id, k])
			assert_true(bool(l.call(&"apply_card", {"kind": "tomo", "id": id})), "%s: escolha %d" % [id, k])
			assert_eq(int(p.call(&"get_upgrade_stacks", id)), k, "%s: %d pilhas" % [id, k])
			assert_almost_eq(float(p.call(&"get_upgrade_bonus", id)), _bonus(id, k), 0.0001, "%s: bonus de %d pilhas" % [id, k])


# === sorteio, escolha do chefe e seletor =======================================================

func test_os_cinco_entram_no_sorteio_da_subida_de_nivel() -> void:
	var seen: Dictionary = {}
	for sd: int in SEEDS:
		var m: Node = await _mode({"map_seed": sd})
		var l: Node = _lv(m)
		if l == null:
			return
		for k: Variant in await _draw_keys(l, DRAW_OPENS):
			seen[str(k)] = true
		m.queue_free()
		await step(3)
	for id: String in NEW_IDS:
		assert_true(seen.has("tomo:" + id), "tomo:%s aparece no sorteio (cartas vistas: %s)" % [id, str(seen.keys())])


func test_carta_dos_novos_tomos_mostra_nome_e_numeros_certos() -> void:
	var m: Node = await _mode()
	var l: Node = _lv(m)
	if l == null:
		return
	for id: String in NEW_IDS:
		# A carta oferecida: nome do tomo, texto em portugues e o proximo total (com 0 pilhas e depois com 1).
		for n: int in [0, 1]:
			if n == 1:
				_pick(l, id, 1)
			var card: Dictionary = {"kind": "tomo", "id": id}
			var cards: Array = await _cards_with(m, l, id)
			if cards.is_empty():
				continue
			card = cards[0] as Dictionary
			assert_eq(str(card.get("name", "")), str(_field(id, 0)), "%s: a carta traz o nome" % id)
			var d: String = str(card.get("desc", ""))
			assert_ne(d.strip_edges(), "", "%s: a carta traz o texto" % id)
			assert_true(_is_pt(d) or d.contains("+"), "%s: texto em portugues (%s)" % [id, d])
			if id == "multiplicacao":
				assert_true(d.contains("+1"), "Multiplicacao: a carta diz +1 projetil (%s)" % d)
				assert_false(d.contains("%"), "Multiplicacao: sem percentual (%s)" % d)
			else:
				var next_pct: float = _bonus(id, n + 1) * 100.0
				assert_true(_has_num(d, next_pct), "%s: a carta mostra o total seguinte %.0f%% (%s)" % [id, next_pct, d])
			assert_eq(int(card.get("level", -1)), n + 1, "%s: a carta e o nivel %d do tomo" % [id, n + 1])
			await _close_choice(l)


## Abre cartas ate achar uma do tomo `id` (ou falha). Devolve [carta].
func _cards_with(m: Node, l: Node, id: String) -> Array:
	var guard: int = 0
	while guard < 60:
		if not bool(l.call(&"is_choosing")):
			l.call(&"add_xp", float(l.call(&"get_xp_to_next")) - float(l.call(&"get_xp")) + 0.01)
			await step(2)
		for c: Variant in l.call(&"get_cards") as Array:
			if str((c as Dictionary).get("id", "")) == id and str((c as Dictionary).get("kind", "")) == "tomo":
				return [c]
		l.call(&"choose_card", 0)
		await step(1)
		guard += 1
	fail_test("%s: nenhuma carta do tomo em %d aberturas" % [id, guard])
	return []


func _close_choice(l: Node) -> void:
	var guard: int = 0
	while bool(l.call(&"is_choosing")) and guard < 60:
		l.call(&"choose_card", 0)
		guard += 1
		await step(1)


func test_escolha_do_chefe_oferece_os_tomos_novos() -> void:
	# Tudo o que e velho esta no teto: so sobram os 5 tomos novos (e a cura) nas cartas, tambem na do chefe.
	Log.clear_buffer()
	var m: Node = spawn_mode(SCENE, {"elo": "bronze", "submode": "survivor", "pickups": false, "map_seed": MAP_SEED,
		"player_pos": [0, 0, 0], "enemies_passive": true, "leveling": true, "pickup_drop_chance": 0.0,
		"unlocked_weapons": ["jato_agua"]})
	if m == null:
		return
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	await step(3)
	var l: Node = _lv(m)
	var p: Node3D = _hero(m)
	if l == null or p == null:
		return
	p.call(&"grant_invulnerability", 1.0e6)
	for id: String in OLD_IDS:
		var t: Resource = _tome(id)
		for k: int in 60:
			p.call(&"add_upgrade", t)
	for w: Variant in p.call(&"get_weapon_ids") as Array:
		for stat: String in ["dano", "cadencia", "alcance"]:
			var guard: int = 0
			while bool(l.call(&"apply_card", {"kind": "melhoria_arma", "id": str(w), "stat": stat})) and guard < 12:
				guard += 1
	var run: Object = m.call(&"get_run") as Object
	var clock: Object = run.get("clock") as Object
	run.call(&"tick", 125.0 - float(clock.get("elapsed")))
	await step(4)
	var bosses: Array = CHEFE_D.bosses(m.call(&"get_enemies") as Array)
	if bosses.is_empty():
		fail_test("pre-condicao: o chefe do Sobrevivencia surgiu aos 2 minutos (D-134)")
		return
	await _close_choice(l)
	(bosses[0] as Node).call(&"take_damage", 1.0e9, true)
	await step(3)
	assert_true(bool(l.call(&"is_choosing")), "o chefe derrubado abre a escolha extra")
	var cards: Array = l.call(&"get_cards") as Array
	assert_eq(cards.size(), 3, "3 cartas")
	var news: int = 0
	for c: Variant in cards:
		var k: String = _key(c as Dictionary)
		assert_true(k == "cura" or NEW_IDS.has(k.trim_prefix("tomo:")),
			"com o resto no teto, a carta do chefe so pode ser tomo novo ou cura (veio %s)" % k)
		if NEW_IDS.has(k.trim_prefix("tomo:")):
			news += 1
	assert_eq(news, 3, "as 3 cartas da escolha do chefe sao tomos novos (sobram 5 validos)")


func test_seletor_tira_os_novos_tomos_do_sorteio() -> void:
	var off: Array = ["tomo:multiplicacao", "tomo:volume", "tomo:impeto", "tomo:sanguessuga", "tomo:couraca"]
	var m: Node = await _mode({"selector_off": off})
	var l: Node = _lv(m)
	if l == null:
		return
	for id: String in NEW_IDS:
		assert_not_null(_tome(id), "D-171: %s existe nos dados antes de sair do sorteio" % id)
	var offs: Array = Array(l.call(&"get_selector_off") as Array)
	offs.sort()
	var want: Array = off.duplicate()
	want.sort()
	assert_eq(offs, want, "o modo guarda os 5 desligados")
	for id: String in NEW_IDS:
		var card: Dictionary = {"kind": "tomo", "id": id, "name": "x", "level": 1}
		assert_false(bool(l.call(&"is_card_allowed", card)), "%s: o seletor barra" % id)
		assert_false(bool(l.call(&"is_card_valid", card)), "%s: carta desligada nao vale" % id)
		assert_false(bool(l.call(&"apply_card", card)), "%s: e nao se aplica" % id)
	var seen: Array = await _draw_keys(l, DRAW_OPENS)
	assert_gt(seen.size(), 0, "houve cartas")
	for id: String in NEW_IDS:
		assert_false(seen.has("tomo:" + id), "%s desligado nunca e oferecido" % id)
	m.queue_free()
	await step(3)
	var m2: Node = await _mode({"selector_off": ["tomo:multiplicacao"]})
	var l2: Node = _lv(m2)
	if l2 == null:
		return
	assert_true(bool(l2.call(&"is_card_allowed", {"kind": "tomo", "id": "volume"})), "so a Multiplicacao saiu: o Volume segue ligado")
	assert_false(bool(l2.call(&"is_card_allowed", {"kind": "tomo", "id": "multiplicacao"})), "a Multiplicacao esta fora")


func test_seletor_lista_os_12_tomos_e_guarda_os_novos() -> void:
	if not ResourceLoader.exists("res://data/seletor.tres"):
		fail_test("falta res://data/seletor.tres")
		return
	var sp: Resource = load("res://data/seletor.tres")
	if sp == null or not need_method(sp, "option_ids"):
		return
	var opts: PackedStringArray = sp.call(&"option_ids", "tomo", null) as PackedStringArray
	assert_eq(opts.size(), 12, "o Seletor lista os 12 tomos")
	for id: String in NEW_IDS:
		assert_true(opts.has(id), "o Seletor lista %s" % id)
		assert_eq(str(sp.call(&"option_name", "tomo", id)), str(_field(id, 0)), "%s: o Seletor mostra o nome do tomo" % id)
	assert_eq(int(sp.call(&"min_enabled", "tomo")), 3, "continuam no minimo 3 tomos ligados")


# === dano do projetil extra e area de acerto real ==============================================

func test_projetil_extra_da_multiplicacao_causa_60_por_cento() -> void:
	var p0: Resource = _params()
	if p0 == null or not need_prop(p0, "extra_projectile_damage"):
		return
	assert_almost_eq(float(p0.get("extra_projectile_damage")), 0.6, 0.0001, "D-171: cada projetil extra causa 60% do dano (dado extra_projectile_damage)")
	var m: Node = await _mode()
	var l: Node = _lv(m)
	var p: Node3D = _hero(m)
	if l == null or p == null:
		return
	_pick(l, "multiplicacao", 3)
	var e: Node3D = enemy(m, 0, true)
	var dealt: Array[float] = record(e)
	var full: float = float(p.call(&"attack_damage"))
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return dealt.size() >= 4, 4.0)
	if dealt.size() < 4:
		fail_test("pre-condicao: os 4 projeteis do ataque acertaram (%d)" % dealt.size())
		return
	var sorted: Array = dealt.slice(0, 4)
	sorted.sort()
	for i: int in 3:
		assert_almost_eq(float(sorted[i]), full * 0.6, 0.01, "projetil extra %d: 60%% de %.2f" % [i, full])
	assert_almost_eq(float(sorted[3]), full, 0.01, "o projetil principal causa o dano cheio")


func test_volume_acerta_quem_passa_um_pouco_fora_do_caminho() -> void:
	var m0: Node = await _mode()
	var p0: Node3D = _hero(m0)
	if p0 == null:
		return
	var base_r: float = float(p0.call(&"get_projectile_hit_radius"))
	m0.queue_free()
	await step(3)
	if base_r <= 0.0:
		fail_test("pre-condicao: raio de acerto base > 0")
		return
	var off: float = base_r * 1.3
	var side_hits: Array = []
	for n: int in [0, 4]:
		var m: Node = await _mode({"enemies": [[6, 0, 0], [3, 0, off]]})
		var l: Node = _lv(m)
		var p: Node3D = _hero(m)
		if l == null or p == null:
			return
		if n > 0:
			_pick(l, "volume", n)
		var target: Node3D = enemy(m, 0, true)
		var side: Node3D = enemy(m, 1, true)
		var landed: Array[bool] = []
		p.connect(&"attack_landed", func(_t: Node3D) -> void: landed.append(true))
		var sd: Array[float] = record(side)
		p.call(&"command_attack", target)
		await wait_until(func() -> bool: return not landed.is_empty(), 4.0)
		await step(2)
		assert_false(landed.is_empty(), "pre-condicao: o tiro chegou ao alvo")
		side_hits.append(sd.size())
		m.queue_free()
		await step(3)
	assert_eq(side_hits[0], 0, "sem Volume: o inimigo a %.2f m do caminho (raio %.2f) nao e atingido" % [off, base_r])
	assert_gte(side_hits[1], 1, "com Volume (+60%%): o projetil de raio %.2f atinge quem passa a %.2f m do caminho" % [base_r * 1.6, off])
