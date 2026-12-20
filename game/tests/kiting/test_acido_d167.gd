extends "res://tests/_support/contract_test.gd"
## D-167: acido do Gosmento. (1) goo_windup pela metade em todos os elos e niveis; voo igual; ainda
## escapavel (D-055). (2) tamanho da poca sorteado entre x0,7 e x1,4, deterministico pela semente;
## area de dano = area desenhada = marca de queda. (3) visual de agua toxica realista (D-156) na poca e
## na gosma em voo, borda irregular, sem neon nem contorno. (4) pool e pre-aquecimento (D-002, D-160).
## Contrato: tests/CONTRATO_acido_d167.md. Cena renderizada: tests/visual/acido_d167.tscn.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const ELOS_PATH: String = "res://data/elos.tres"
const GOO: String = "goo"
const SEED_A: int = 1001
const SEED_B: int = 7002
const FAR_ENEMY: Array = [-10, 0, -10]

## elo -> [goo_windup novo, goo_flight_seconds (nao muda)].
const EXPECT: Dictionary = {
	"ferro": [0.297, 1.094], "bronze": [0.29, 1.08], "prata": [0.275, 1.05], "ouro": [0.25, 0.98],
	"platina": [0.25, 0.98], "esmeralda": [0.24, 0.95], "diamante": [0.2235, 0.917],
	"mestre": [0.218, 0.906], "grao_mestre": [0.207, 0.871], "desafiante": [0.2, 0.85],
}
const LEVEL_WINDUP: Dictionary = {"facil": 0.29, "medio": 0.25, "dificil": 0.2235, "expert": 0.2}
const SCALE_MIN: float = 0.7
const SCALE_MAX: float = 1.4
const N_THROWS: int = 40

# --- apoio ----------------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frames(seconds: float) -> int:
	return int(round(seconds * _tps()))


func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _mode(seed: int = SEED_A, extra: Dictionary = {}, elo: String = "ouro") -> Node:
	var cfg: Dictionary = {"elo": elo, "map_seed": seed, "player_pos": [0, 0, 0], "enemies": [FAR_ENEMY],
		"enemies_passive": true, "pickups": false}
	cfg.merge(extra, true)
	var m: Node = spawn_mode(SCENE, cfg)
	if m == null:
		return null
	m.set("auto_navigate", false)
	await _step(2)
	return m


func _hero(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _until(cond: Callable, seconds: float) -> bool:
	for i: int in _frames(seconds):
		if cond.call():
			return true
		await _step(1)
	return bool(cond.call())


## Raios das primeiras n gosmas lancadas (sem esperar o voo).
func _radii(m: Node, n: int) -> Array[float]:
	var out: Array[float] = []
	for i: int in n:
		var g: Node3D = m.call(&"fire_goo", Vector3(9, 0, 0), Vector3(-6, 0, 6)) as Node3D
		if g == null or not need_prop(g, "radius"):
			return out
		out.append(float(g.get("radius")))
	return out


## Vertices (mundo) das malhas visiveis de `root` (MeshInstance3D com malha).
static func _world_verts(mi: MeshInstance3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if mi.mesh == null:
		return out
	var faces: PackedVector3Array = mi.mesh.get_faces()
	for v: Vector3 in faces:
		out.append(mi.global_transform * v)
	return out


static func _g(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Raios (XZ, a partir de `center`) do contorno da malha em 36 setores de 10 graus (maior vertice de cada).
static func _outline(mi: MeshInstance3D, center: Vector3) -> PackedFloat32Array:
	var bins: PackedFloat32Array = PackedFloat32Array()
	bins.resize(36)
	for v: Vector3 in _world_verts(mi):
		var d: Vector2 = Vector2(v.x - center.x, v.z - center.z)
		var k: int = int(floor(fposmod(d.angle(), TAU) / TAU * 36.0)) % 36
		bins[k] = maxf(bins[k], d.length())
	return bins


func _water(puddle: Node) -> MeshInstance3D:
	var w: Node = puddle.find_child("Water", true, false)
	if w == null or not (w is MeshInstance3D):
		fail_test("contrato: a poca precisa de um MeshInstance3D chamado 'Water' (a superficie de agua)")
		return null
	return w as MeshInstance3D


## Propriedades de agua toxica realista de um material (poca e gosma em voo). `what` rotula as falhas.
func _check_acid_material(mat: Material, what: String) -> void:
	assert_true(mat is ShaderMaterial, "%s: ShaderMaterial (ondulacao animada na GPU)" % what)
	var sm: ShaderMaterial = mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return
	var code: String = sm.shader.code
	assert_true(code.contains("shader_type spatial"), "%s: shader spatial" % what)
	for tok: String in ["TIME", "ALBEDO", "ROUGHNESS", "NORMAL", "VIEW"]:
		assert_true(code.contains(tok), "%s: o shader usa %s (animado, normal, reflexo)" % [what, tok])
	assert_gte(code.count("texture("), 1, "%s: le o mapa de normal/ondulacao (texture())" % what)
	for bad: String in ["unshaded", "hint_screen_texture", "hint_depth_texture", "depth_test_disabled"]:
		assert_false(code.contains(bad), "%s: proibido '%s' (sem cartoon, sem leitura da tela)" % [what, bad])
	var deep: Variant = sm.get_shader_parameter("deep_color")
	var shallow: Variant = sm.get_shader_parameter("shallow_color")
	assert_true(deep is Color and shallow is Color, "%s: parametros deep_color e shallow_color (Color) definidos no material" % what)
	if deep is Color and shallow is Color:
		var d: Color = deep
		var s: Color = shallow
		assert_between(d.h, 0.22, 0.45, "%s: deep_color verde (matiz %.2f)" % [what, d.h])
		assert_between(s.h, 0.18, 0.47, "%s: shallow_color verde (matiz %.2f)" % [what, s.h])
		assert_lte(d.s, 0.75, "%s: deep_color sem neon (saturacao %.2f)" % [what, d.s])
		assert_lte(s.s, 0.70, "%s: shallow_color sem neon (saturacao %.2f)" % [what, s.s])
		assert_lte(d.v, 0.45, "%s: deep_color escura (valor %.2f)" % [what, d.v])
		assert_lte(s.v, 0.60, "%s: shallow_color sem brilho de neon (valor %.2f)" % [what, s.v])
		assert_lt(d.get_luminance(), s.get_luminance(), "%s: funda mais escura que rasa" % what)
	var rough: Variant = sm.get_shader_parameter("roughness")
	assert_true(rough is float and float(rough) <= 0.25, "%s: roughness <= 0,25 (reflexo de agua), veio %s" % [what, str(rough)])
	assert_true(sm.get_shader_parameter("normal_texture") is Texture2D, "%s: normal_texture (Texture2D) ligada" % what)
	var rip: Variant = sm.get_shader_parameter("ripple_speed")
	assert_true((rip is float and float(rip) > 0.0) or (rip is Vector2 and (rip as Vector2).length() > 0.0),
		"%s: ripple_speed > 0 (ondulacao lenta)" % what)
	if rip is float:
		assert_lte(float(rip), 1.0, "%s: ondulacao lenta (<= 1 m/s)" % what)
	if code.contains("EMISSION"):
		var e: Variant = sm.get_shader_parameter("emission_energy")
		assert_true(e is float and float(e) <= 0.2, "%s: se escreve EMISSION, emission_energy <= 0,2 (sem neon), veio %s" % [what, str(e)])


# === 1. conjuracao 2x mais rapida ==================================================

func test_goo_windup_pela_metade_em_todos_os_elos_e_voo_igual() -> void:
	var table: Resource = load(ELOS_PATH)
	assert_not_null(table, "elos.tres carrega")
	if table == null:
		return
	var entries: Array = table.get("entries") as Array
	assert_eq(entries.size(), 10, "10 elos")
	for e: Variant in entries:
		var p: Object = e as Object
		var elo: String = str(p.get("elo"))
		if not EXPECT.has(elo):
			fail_test("elo inesperado %s" % elo)
			continue
		assert_almost_eq(float(p.get("goo_windup")), float(EXPECT[elo][0]), 0.005, "%s: goo_windup pela metade" % elo)
		assert_almost_eq(float(p.get("goo_flight_seconds")), float(EXPECT[elo][1]), 0.0005, "%s: voo da gosma nao muda" % elo)


func test_goo_windup_pela_metade_nos_niveis_e_submodos() -> void:
	var sm: GDScript = need_script("res://src/core/kiting_submodes.gd")
	if sm == null:
		return
	for level: String in LEVEL_WINDUP:
		for sub: String in ["misto", "range", "melee"]:
			var p: Object = sm.call(&"level_params", level, sub) as Object
			if p == null:
				fail_test("level_params(%s, %s) nulo" % [level, sub])
				return
			assert_almost_eq(float(p.get("goo_windup")), float(LEVEL_WINDUP[level]), 0.005, "%s/%s: goo_windup pela metade" % [level, sub])


## A telegrafia real do Gosmento em jogo dura goo_windup (metade de hoje).
func test_telegrafia_real_do_gosmento_dura_a_metade() -> void:
	for elo: String in ["bronze", "desafiante"]:
		var want: float = float(EXPECT[elo][0])
		var m: Node = await _mode(SEED_A, {"enemies": [{"pos": [9.5, 0, 0], "type": GOO}], "enemies_passive": false}, elo)
		if m == null:
			return
		assert_almost_eq(float((m.call(&"get_params") as Object).get("goo_windup")), want, 0.005, "%s: o modo usa o goo_windup novo" % elo)
		_hero(m).call(&"grant_invulnerability", 1.0e6)
		var g: Node3D = null
		for e: Variant in m.call(&"get_enemies") as Array:
			if str((e as Object).get("enemy_type")) == GOO:
				g = e as Node3D
		if g == null or not need_method(g, "is_winding_up"):
			return
		Log.clear_buffer()
		var ok: bool = await _until(func() -> bool: return bool(g.call(&"is_winding_up")), 8.0)
		assert_true(ok, "%s: comeca a telegrafar" % elo)
		if not ok:
			return
		var f0: int = Engine.get_physics_frames()
		var thrown: bool = await _until(func() -> bool: return not Log.find("combat", "goo_thrown").is_empty(), 2.0)
		assert_true(thrown, "%s: lanca depois da telegrafia" % elo)
		assert_between(Engine.get_physics_frames() - f0, _frames(want) - 2, _frames(want) + 3, "%s: telegrafia real = %.3f s" % [elo, want])
		var throws: Array = m.call(&"get_goo_throws") as Array
		if throws.size() == 1:
			assert_almost_eq(float((throws[0] as Object).call(&"get_time_left")), float(EXPECT[elo][1]), 3.0 / _tps(), "%s: voo igual" % elo)
		m.queue_free()
		await _step(1)


## D-055: com o raio maximo (x1,4) ainda cabe reacao do elo + sair da area dentro do voo (que nao muda).
func test_gosma_escapavel_com_o_raio_maximo() -> void:
	for sub: String in ["misto", "range", "melee"]:
		for elo: String in Rules.ELOS:
			var p: Object = KitingSubmodes.params(elo, sub)
			if p == null or not need_prop(p, "goo_puddle_scale_max"):
				return
			var rmax: float = float(p.get("goo_puddle_radius")) * float(p.get("goo_puddle_scale_max"))
			var react: float = float(BalanceRunner.TYPICAL_REACTION_MS[elo]) / 1000.0
			var need: float = react + (rmax + Player.BODY_RADIUS + 0.1) / float(p.get("player_move_speed"))
			assert_gte(float(p.get("goo_flight_seconds")), need,
				"%s/%s: voo %.3f s >= reacao + sair da poca maxima (raio %.2f) = %.3f s (D-055)" % [sub, elo, float(p.get("goo_flight_seconds")), rmax, need])


func test_reagindo_no_tempo_escapa_de_gosmas_de_tamanhos_variados() -> void:
	for elo: String in ["ferro", "desafiante"]:
		var m: Node = await _mode(SEED_A, {}, elo)
		if m == null:
			return
		var mp: Object = m.call(&"get_params") as Object
		var p: Node3D = _hero(m)
		var hits: Array = []
		p.connect(&"hit_taken", func(a: float, k: String) -> void: hits.append(k))
		var react: float = float(BalanceRunner.TYPICAL_REACTION_MS[elo]) / 1000.0
		for i: int in 4:
			var g: Node3D = m.call(&"fire_goo", Vector3(float(mp.get("goo_attack_range")), 0, 0), p.global_position) as Node3D
			if g == null or not need_prop(g, "radius"):
				return
			var r: float = float(g.get("radius"))
			var home: Vector3 = p.global_position
			await _step(_frames(react))
			p.call(&"command_move", home + Vector3(0, 0, -(r + Player.BODY_RADIUS + 2.0)))
			await _step(_frames(float(mp.get("goo_flight_seconds")) - react) + 3)
			await _step(_frames(float(mp.get("goo_tick_interval"))) + 6)
			assert_eq(hits.size(), 0, "%s: gosma %d (raio %.2f): reagiu no tempo e nao levou tique" % [elo, i, r])
			await _until(func() -> bool: return (m.call(&"get_puddles") as Array).is_empty(), 6.0)
			p.global_position = home
			await _step(2)
		m.queue_free()
		await _step(1)


# === 2. tamanho variado ============================================================

func test_dados_da_faixa_de_tamanho() -> void:
	var table: Resource = load(ELOS_PATH)
	if table == null:
		fail_test("elos.tres nao carrega")
		return
	for e: Variant in table.get("entries") as Array:
		var p: Object = e as Object
		if not need_prop(p, "goo_puddle_scale_min") or not need_prop(p, "goo_puddle_scale_max"):
			return
		assert_almost_eq(float(p.get("goo_puddle_scale_min")), SCALE_MIN, 0.01, "%s: escala minima x0,7" % p.get("elo"))
		assert_almost_eq(float(p.get("goo_puddle_scale_max")), SCALE_MAX, 0.01, "%s: escala maxima x1,4" % p.get("elo"))


func test_tamanhos_variam_na_faixa_e_sao_deterministicos_pela_semente() -> void:
	var a: Node = await _mode(SEED_A)
	if a == null:
		return
	var mp: Object = a.call(&"get_params") as Object
	if not need_prop(mp, "goo_puddle_scale_min"):
		return
	var base: float = float(mp.get("goo_puddle_radius"))
	var ra: Array[float] = _radii(a, N_THROWS)
	assert_eq(ra.size(), N_THROWS, "%d gosmas com raio" % N_THROWS)
	if ra.size() != N_THROWS:
		return
	var lo: float = 1.0e9
	var hi: float = 0.0
	for r: float in ra:
		lo = minf(lo, r)
		hi = maxf(hi, r)
		assert_between(r, base * SCALE_MIN - 0.001, base * SCALE_MAX + 0.001, "raio %.3f dentro de x0,7..x1,4 de %.2f" % [r, base])
	assert_lte(lo, base * 0.85, "ha gosmas pequenas (min %.2f, base %.2f)" % [lo, base])
	assert_gte(hi, base * 1.25, "ha gosmas grandes (max %.2f, base %.2f)" % [hi, base])
	var distinct: Dictionary = {}
	for r: float in ra:
		distinct[snappedf(r, 0.01)] = true
	assert_gte(distinct.size(), 8, "tamanhos bem variados (%d distintos em %d)" % [distinct.size(), N_THROWS])
	a.queue_free()
	await _step(1)
	var b: Node = await _mode(SEED_A)
	var rb: Array[float] = _radii(b, N_THROWS)
	assert_eq(rb, ra, "mesma semente: mesma sequencia de tamanhos")
	b.queue_free()
	await _step(1)
	var c: Node = await _mode(SEED_B)
	var rc: Array[float] = _radii(c, N_THROWS)
	assert_ne(rc, ra, "outra semente: outra sequencia de tamanhos")


func test_poca_tem_o_raio_da_gosma_e_a_marca_mostra_o_mesmo_raio() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var throws: Array[Node3D] = []
	for i: int in 6:
		var to: Vector3 = Vector3(-7.0 + 2.8 * float(i), 0, 6)
		var g: Node3D = m.call(&"fire_goo", Vector3(9, 0, 0), to) as Node3D
		if g == null or not need_prop(g, "radius"):
			return
		throws.append(g)
	var want: Array[float] = []
	for g: Node3D in throws:
		var r: float = float(g.get("radius"))
		want.append(r)
		var mark: Node3D = g.call(&"get_mark") as Node3D
		var width: float = 0.0
		var geos: Array = mark.find_children("*", "GeometryInstance3D", true, false)
		geos.append(mark)
		for x: Variant in geos:
			var gi: GeometryInstance3D = x as GeometryInstance3D
			if gi != null and gi.is_visible_in_tree():
				var sz: Vector3 = gi.get_aabb().size * gi.global_basis.get_scale()
				width = maxf(width, maxf(sz.x, sz.z))
		assert_between(width, 1.85 * r, 2.2 * r, "marca de queda mostra o raio sorteado (largura %.2f, raio %.2f)" % [width, r])
	var uniq: Dictionary = {}
	for r: float in want:
		uniq[snappedf(r, 0.001)] = true
	assert_gte(uniq.size(), 4, "D-167: 6 gosmas, >= 4 tamanhos distintos (%d)" % uniq.size())
	var mp: Object = m.call(&"get_params") as Object
	await _step(_frames(float(mp.get("goo_flight_seconds"))) + 4)
	var puddles: Array = m.call(&"get_puddles") as Array
	assert_eq(puddles.size(), 6, "6 pocas")
	var got: Array[float] = []
	for pd: Variant in puddles:
		got.append(float((pd as Object).get("radius")))
	want.sort()
	got.sort()
	for i: int in mini(want.size(), got.size()):
		assert_almost_eq(got[i], want[i], 0.001, "raio da poca = raio da marca")


func test_area_de_dano_e_a_area_desenhada() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var p: Node3D = _hero(m)
	for i: int in 3:
		var pd: Node3D = m.call(&"spawn_puddle", Vector3(-6, 0, 6), 10.0) as Node3D
		if pd == null or not need_prop(pd, "radius"):
			return
		var r: float = float(pd.get("radius"))
		var w: MeshInstance3D = _water(pd)
		if w == null:
			return
		var bins: PackedFloat32Array = _outline(w, pd.global_position)
		var mx: float = 0.0
		var mn: float = 1.0e9
		var filled: int = 0
		for b: float in bins:
			if b > 0.0:
				filled += 1
				mx = maxf(mx, b)
				mn = minf(mn, b)
		assert_gte(filled, 24, "o contorno tem vertices em >= 24 dos 36 setores")
		assert_almost_eq(mx, r, r * 0.04, "o desenho vai ate o raio da area de dano (%.2f x %.2f)" % [mx, r])
		assert_gte(mn, 0.75 * r, "a borda irregular nunca recua alem de 25%% do raio (%.2f de %.2f)" % [mn, r])
		assert_gte(mx - mn, 0.08 * r, "borda irregular, nao um disco perfeito (variacao %.3f de %.2f)" % [mx - mn, r])
		# Toque: a heroina so fica lenta se estiver dentro de raio + corpo.
		var center: Vector3 = pd.global_position
		p.global_position = Vector3(center.x + r + Player.BODY_RADIUS - 0.08, p.global_position.y, center.z)
		await _step(3)
		assert_true(bool(p.call(&"is_slowed")), "logo dentro do raio desenhado: lenta (raio %.2f)" % r)
		p.global_position = Vector3(center.x + r + Player.BODY_RADIUS + 0.15, p.global_position.y, center.z)
		await _until(func() -> bool: return not bool(p.call(&"is_slowed")), 2.0)
		assert_false(bool(p.call(&"is_slowed")), "logo fora do raio desenhado: livre (raio %.2f)" % r)
		await _step(1)
		break


# === 3. visual de agua toxica ======================================================

func test_poca_usa_material_de_agua_toxica_realista() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var pd: Node3D = m.call(&"spawn_puddle", Vector3(-6, 0, 6), 5.0) as Node3D
	if pd == null:
		fail_test("spawn_puddle devolveu null")
		return
	var w: MeshInstance3D = _water(pd)
	if w == null:
		return
	assert_true(w.is_visible_in_tree(), "a agua da poca e visivel")
	assert_eq(w.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "sem sombra")
	_check_acid_material(w.material_override, "poca")
	# Sem contorno de desenho nem brilho de neon em nenhum filho.
	assert_null(pd.find_child("Rim", true, false), "sem anel de contorno (Rim)")
	assert_null(pd.find_child("Outline", true, false), "sem contorno de desenho (Outline)")
	var geos: Array = pd.find_children("*", "GeometryInstance3D", true, false)
	assert_lte(geos.size(), 4, "poca barata: <= 4 geometrias (%d)" % geos.size())
	for x: Variant in geos:
		var mat: Material = (x as GeometryInstance3D).material_override
		var bm: BaseMaterial3D = mat as BaseMaterial3D
		if bm != null:
			assert_ne(bm.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "%s: nada sem sombreamento (cartoon)" % (x as Node).name)
			assert_false(bm.emission_enabled and bm.emission_energy_multiplier > 0.3, "%s: sem emissao de neon" % (x as Node).name)
		elif mat is ShaderMaterial:
			assert_false((mat as ShaderMaterial).shader.code.contains("unshaded"), "%s: shader sem unshaded" % (x as Node).name)


func test_gosma_em_voo_usa_o_mesmo_tipo_de_material() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var g: Node3D = m.call(&"fire_goo", Vector3(9, 0, 0), Vector3(-6, 0, 6)) as Node3D
	if g == null:
		return
	var blob: Node = g.find_child("Blob", true, false)
	assert_true(blob is MeshInstance3D, "a gosma tem o corpo 'Blob'")
	if blob is MeshInstance3D:
		_check_acid_material((blob as MeshInstance3D).material_override, "gosma em voo")
	var c: Color = ProjectileVfx.color_of(ProjectileVfx.STYLE_GOO)
	assert_between(c.h, 0.2, 0.45, "cor do rastro da gosma e verde (matiz %.2f)" % c.h)
	assert_lte(c.s, 0.7, "cor do rastro sem neon (saturacao %.2f)" % c.s)
	assert_lte(c.v, 0.6, "cor do rastro escura (valor %.2f)" % c.v)


# === 4. pool e pre-aquecimento =====================================================

func test_pocas_em_pool_com_um_material_so() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var mats: Dictionary = {}
	var ids: Dictionary = {}
	var nodes0: float = 0.0
	for i: int in 8:
		var pd: Node3D = m.call(&"spawn_puddle", Vector3(-6, 0, 6), 0.1) as Node3D
		if pd == null:
			return
		ids[pd.get_instance_id()] = true
		var w: MeshInstance3D = _water(pd)
		if w == null:
			return
		mats[w.material_override] = true
		await _step(_frames(0.1) + 3)
		if i == 2:
			nodes0 = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	assert_eq(mats.size(), 1, "todas as pocas dividem o mesmo material (%d)" % mats.size())
	assert_lte(ids.size(), 2, "pocas reusam nos (%d distintos)" % ids.size())
	assert_lte(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes0, 2.0, "nenhum no novo por poca depois do aquecimento")
	var pd2: Node3D = m.call(&"spawn_puddle", Vector3(-6, 0, 6), 5.0) as Node3D
	if pd2 != null:
		assert_false(pd2.is_processing() or pd2.is_physics_processing(), "poca sem _process proprio (a ondulacao e do shader)")


func test_materiais_da_acido_no_preaquecimento() -> void:
	var m: Node = await _mode()
	if m == null:
		return
	var pd: Node3D = m.call(&"spawn_puddle", Vector3(-6, 0, 6), 5.0) as Node3D
	var g: Node3D = m.call(&"fire_goo", Vector3(9, 0, 0), Vector3(6, 0, 6)) as Node3D
	if pd == null or g == null:
		return
	var w: MeshInstance3D = _water(pd)
	var blob: Node = g.find_child("Blob", true, false)
	if w == null or not (blob is MeshInstance3D):
		fail_test("sem Water/Blob")
		return
	var listed: Array = m.call(&"get_prewarm_list") as Array
	var shared: Array = KitingHazards.shared_materials()
	assert_true(listed.has(w.material_override), "material da poca esta em get_prewarm_list() (D-160)")
	assert_true(listed.has((blob as MeshInstance3D).material_override), "material da gosma esta em get_prewarm_list() (D-160)")
	assert_true(shared.has(w.material_override), "material da poca esta em KitingHazards.shared_materials()")
	assert_true(shared.has((blob as MeshInstance3D).material_override), "material da gosma esta em KitingHazards.shared_materials()")
