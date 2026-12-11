extends "res://tests/_support/contract_test.gd"
## D-075 (so no Kiting, D-077): nevoa de guerra. Fora da visao da heroina o mapa fica
## coberto por uma nevoa escura; inimigos e projeteis inimigos fora da visao nao sao
## desenhados, mas continuam simulando (a jogabilidade nao muda). O raio de visao vem dos
## dados (EloParams.vision_radius, em res://data/elos.tres). Paredes e obstaculos do mapa
## (celulas bloqueadas do TerrainMap) tapam a visao. A nevoa e uma textura pequena
## (<= 128 x 128, texel <= 1 m) sobre o mapa, desenhada num unico MeshInstance3D,
## atualizada a no maximo FogOfWar.UPDATE_HZ (10..20 Hz), sem alocar por frame e com
## custo limitado (D-002). O Reflexo nao tem nevoa.
## Contrato completo: tests/CONTRATO_nevoa_guerra.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const REFLEXO_SCENE: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const FOG_SCRIPT: String = "res://src/core/fog_of_war.gd"
const FOG_NODE: String = "FogOfWar"
const ARENA_NODE: String = "Arena3D"
const LIBRARY: String = "res://data/terreno/modulos.tres"
const FOG_API: PackedStringArray = ["refresh", "is_point_visible", "get_density", "get_fog_texture"]
const FOG_PROPS: PackedStringArray = ["vision_radius", "update_count"]
const VISION_FIELD: String = "vision_radius"

## Raio de visao (m) aceito em todo elo: maior que os alcances de ataque (a heroina ve quem
## ela acerta e o atirador que a acerta) e menor que a tela (a nevoa aparece).
const MIN_VISION: float = 10.0
const MAX_VISION: float = 16.0
const RANGE_MARGIN: float = 3.0
## Frequencia de atualizacao da nevoa (Hz).
const MIN_HZ: float = 10.0
const MAX_HZ: float = 20.0
## Textura pequena: lado <= 128 texels; cada texel cobre <= 1 m do mapa.
const MAX_TEX: int = 128
const MAX_TEXEL_M: float = 1.0
const COVER_TOL: float = 0.5
## Densidade (0 = claro, 1 = escuro). Borda macia de ate EDGE m em volta do raio/das sombras.
const CLEAR_MAX: float = 0.15
const DARK_MIN: float = 0.8
const SHADOW_MIN: float = 0.6
const EDGE: float = 1.5
## Clareira central plana e livre (CONTRATO_mapa_kiting.md): |x|, |z| <= 15.
const CLEARING: float = 14.5
const SAMPLE_STEP: float = 1.0
const FAR_SAMPLE_STEP: float = 2.0
## Linha de visao: heroina e alvo a esta distancia (m) do centro de uma celula bloqueada,
## em lados opostos, na mesma reta.
const LOS_ARM: float = 4.0
const LOS_MIN_CASES: int = 3
const LOS_MAX_CASES: int = 6
const LOS_SPREAD: float = 6.0
const FLAT_EPS: float = 0.05
## Atualizacao limitada: em 60 frames de fisica (1 s com --fixed-fps 60).
const RATE_FRAMES: int = 60
const MIN_UPDATES_MOVING: int = 5
## Sem alocacao por frame (mesma regra de tests/perf/test_projeteis_sem_alocacao.gd).
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "refresh", "_refresh",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}|Image\\.create|\\.get_image\\(|\\.duplicate"
const ALLOC_FRAMES: int = 60
## Custo de uma atualizacao (refresh) em ms, media de REFRESH_RUNS posicoes.
const MAX_REFRESH_MS: float = 3.0
const REFRESH_RUNS: int = 20


func before_each() -> void:
	super()
	Log.clear_buffer()


# === helpers ======================================================================

func _mode(cfg: Dictionary) -> Node:
	var full: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [[-12, 0, -12]],
		"enemies_passive": true}
	full.merge(cfg, true)
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_fog", "get_player", "get_enemies", "get_map_bounds", "is_walkable",
			"get_ground_height", "get_projectiles"]:
		if not need_method(m, meth):
			return null
	await wait_physics_frames(3)
	return m


func _fog(m: Node) -> Node:
	if m == null:
		return null
	var f: Variant = m.call(&"get_fog")
	if not (f is Node):
		fail_test("contrato D-075: get_fog() do Kiting deveria devolver o no %s (veio %s)" % [FOG_NODE, f])
		return null
	var fog: Node = f
	for meth: String in FOG_API:
		if not need_method(fog, meth):
			return null
	for p: String in FOG_PROPS:
		if not need_prop(fog, p):
			return null
	return fog


func _vision(elo: String) -> float:
	var p: EloParams = Difficulty.params(elo)
	if p == null or not (VISION_FIELD in p):
		fail_test("contrato D-075: EloParams sem o campo %s (raio de visao em dados)" % VISION_FIELD)
		return NAN
	return float(p.get(VISION_FIELD))


func _density(fog: Node, x: float, z: float) -> float:
	return float(fog.call(&"get_density", x, z))


func _sees(fog: Node, x: float, z: float) -> bool:
	return bool(fog.call(&"is_point_visible", x, z))


func _put_hero(m: Node, fog: Node, x: float, z: float) -> void:
	var p: Node3D = m.call(&"get_player")
	p.call(&"reset_to", Vector3(x, 0.0, z))
	p.global_position = Vector3(x, float(m.call(&"get_ground_height", x, z)), z)
	fog.call(&"refresh")


func _walk(m: Node, x: float, z: float) -> bool:
	return bool(m.call(&"is_walkable", x, z))


func _flat(m: Node, x: float, z: float) -> bool:
	return _walk(m, x, z) and absf(float(m.call(&"get_ground_height", x, z))) <= FLAT_EPS


func _cell_size() -> float:
	var lib: Resource = load(LIBRARY)
	if lib != null and "cell_size" in lib:
		return float(lib.get("cell_size"))
	return 2.0


## Casos de linha de visao: [H (heroina), C (centro da celula bloqueada), P (alvo)], com H e P
## andaveis e planos, C nao andavel, H-C-P na mesma reta, |HC| = |CP| = LOS_ARM.
func _los_cases(m: Node) -> Array:
	var b: Rect2 = m.call(&"get_map_bounds")
	var cs: float = _cell_size()
	var out: Array = []
	var dirs: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1),
		Vector2(1, 1).normalized(), Vector2(-1, 1).normalized(), Vector2(1, -1).normalized(),
		Vector2(-1, -1).normalized()]
	var i0: int = ceili(b.position.x / cs)
	var j0: int = ceili(b.position.y / cs)
	var i1: int = floori(b.end.x / cs) - 1
	var j1: int = floori(b.end.y / cs) - 1
	for i: int in range(i0, i1 + 1):
		for j: int in range(j0, j1 + 1):
			if out.size() >= LOS_MAX_CASES:
				return out
			var c: Vector2 = Vector2((float(i) + 0.5) * cs, (float(j) + 0.5) * cs)
			if _walk(m, c.x, c.y):
				continue
			var far_enough: bool = true
			for prev: Array in out:
				if (prev[1] as Vector2).distance_to(c) < LOS_SPREAD:
					far_enough = false
			if not far_enough:
				continue
			for u: Vector2 in dirs:
				var h: Vector2 = c - u * LOS_ARM
				var p: Vector2 = c + u * LOS_ARM
				if b.has_point(h) and b.has_point(p) and _flat(m, h.x, h.y) and _flat(m, p.x, p.y):
					out.append([h, c, p])
					break
	return out


static func _functions(source: String) -> Dictionary:
	var out: Dictionary = {}
	var re: RegEx = RegEx.create_from_string("^(\\s*)(static\\s+)?func\\s+(\\w+)")
	var lines: PackedStringArray = source.split("\n")
	var i: int = 0
	while i < lines.size():
		var mt: RegExMatch = re.search(lines[i])
		if mt == null:
			i += 1
			continue
		var indent: int = mt.get_string(1).length()
		var fname: String = mt.get_string(3)
		var body: PackedStringArray = PackedStringArray()
		var j: int = i + 1
		while j < lines.size():
			var l: String = lines[j]
			var stripped: String = l.strip_edges()
			if stripped != "" and not stripped.begins_with("#"):
				var ind: int = l.length() - l.lstrip("\t ").length()
				if ind <= indent:
					break
			var hash_at: int = l.find("#")
			body.append(l.substr(0, hash_at) if hash_at >= 0 else l)
			j += 1
		out[fname] = "\n".join(body)
		i = j
	return out


static func _per_frame(fname: String) -> bool:
	for p: String in PER_FRAME_PREFIXES:
		if fname.begins_with(p):
			return true
	return false


func _geometry_under(n: Node, out: Array[GeometryInstance3D]) -> void:
	for c: Node in n.get_children():
		if c is GeometryInstance3D:
			out.append(c as GeometryInstance3D)
		_geometry_under(c, out)


func _uses_texture(mat: Material, tex: Texture2D) -> bool:
	if mat is ShaderMaterial:
		var sm: ShaderMaterial = mat
		if sm.shader == null:
			return false
		for u: Dictionary in sm.shader.get_shader_uniform_list():
			if sm.get_shader_parameter(str(u["name"])) == tex:
				return true
	elif mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).albedo_texture == tex
	return false


# === dados ===========================================================================

func test_raio_de_visao_vem_dos_dados_em_todo_elo() -> void:
	for elo: String in Rules.ELOS:
		var p: EloParams = Difficulty.params(elo)
		assert_not_null(p, "elo %s nos dados" % elo)
		if p == null:
			continue
		if not (VISION_FIELD in p):
			fail_test("contrato D-075: EloParams nao tem o campo %s (raio de visao em dados, res://data/elos.tres)" % VISION_FIELD)
			return
		var r: float = float(p.get(VISION_FIELD))
		assert_between(r, MIN_VISION, MAX_VISION, "%s: vision_radius em [%.0f, %.0f] m" % [elo, MIN_VISION, MAX_VISION])
		assert_true(r >= p.player_attack_range + RANGE_MARGIN,
			"%s: a visao (%.1f) passa o alcance da heroina (%.1f) + %.0f m" % [elo, r, p.player_attack_range, RANGE_MARGIN])
		assert_true(r >= p.ranged_attack_range + RANGE_MARGIN,
			"%s: a visao (%.1f) passa o alcance do atirador (%.1f) + %.0f m" % [elo, r, p.ranged_attack_range, RANGE_MARGIN])


func test_nevoa_usa_o_raio_do_elo_da_partida() -> void:
	for elo: String in ["bronze", "desafiante"]:
		var m: Node = await _mode({"elo": elo})
		var fog: Node = _fog(m)
		if fog == null:
			return
		var want: float = _vision(elo)
		assert_almost_eq(float(fog.get("vision_radius")), want, 0.001,
			"%s: FogOfWar.vision_radius = EloParams.vision_radius do elo" % elo)
		m.queue_free()
		await wait_physics_frames(1)


# === estrutura e orcamento =============================================================

func test_no_da_nevoa_e_filho_do_modo_e_fora_do_terreno() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	assert_eq(str(fog.name), FOG_NODE, "o no da nevoa se chama %s" % FOG_NODE)
	assert_eq(fog.get_parent(), m, "FogOfWar e filho direto do modo Kiting")
	var s: Script = fog.get_script()
	assert_true(s != null and s.resource_path == FOG_SCRIPT, "FogOfWar usa o script %s" % FOG_SCRIPT)
	var arena: Node = m.get_node_or_null(ARENA_NODE)
	assert_true(arena == null or not arena.is_ancestor_of(fog),
		"a nevoa nao fica dentro de %s (a geometria do terreno = layout)" % ARENA_NODE)
	var hz: float = NAN
	if s != null and s.get_script_constant_map().has("UPDATE_HZ"):
		hz = float(s.get_script_constant_map()["UPDATE_HZ"])
	assert_between(hz, MIN_HZ, MAX_HZ, "FogOfWar.UPDATE_HZ em [%.0f, %.0f] Hz" % [MIN_HZ, MAX_HZ])


func test_overlay_e_um_desenho_com_textura_pequena_cobrindo_o_mapa() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var geo: Array[GeometryInstance3D] = []
	_geometry_under(fog, geo)
	assert_eq(geo.size(), 1, "a nevoa e desenhada por exatamente 1 GeometryInstance3D (um desenho)")
	if geo.size() != 1:
		return
	var mi: MeshInstance3D = geo[0] as MeshInstance3D
	assert_not_null(mi, "o desenho da nevoa e um MeshInstance3D")
	if mi == null or mi.mesh == null:
		fail_test("contrato D-075: MeshInstance3D da nevoa sem malha")
		return
	assert_true(mi.is_visible_in_tree(), "a nevoa esta visivel no Kiting")
	assert_eq(mi.mesh.get_surface_count(), 1, "malha da nevoa com 1 superficie (1 draw call)")
	assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a nevoa nao projeta sombra")
	var tex: Variant = fog.call(&"get_fog_texture")
	assert_true(tex is Texture2D, "get_fog_texture() devolve a Texture2D da nevoa")
	if not (tex is Texture2D):
		return
	var t: Texture2D = tex
	var b: Rect2 = m.call(&"get_map_bounds")
	assert_true(t.get_width() <= MAX_TEX and t.get_height() <= MAX_TEX,
		"textura da nevoa <= %d x %d (veio %d x %d)" % [MAX_TEX, MAX_TEX, t.get_width(), t.get_height()])
	assert_true(b.size.x / float(maxi(t.get_width(), 1)) <= MAX_TEXEL_M + 0.001
		and b.size.y / float(maxi(t.get_height(), 1)) <= MAX_TEXEL_M + 0.001,
		"cada texel cobre <= %.1f m do mapa (mapa %s, textura %d x %d)" % [MAX_TEXEL_M, b.size, t.get_width(), t.get_height()])
	var mat: Material = mi.material_override
	if mat == null:
		mat = mi.get_active_material(0)
	assert_true(mat != null and _uses_texture(mat, t),
		"o material da nevoa (ShaderMaterial ou BaseMaterial3D) usa a textura de get_fog_texture()")
	var box: AABB = mi.global_transform * mi.get_aabb()
	assert_true(box.position.x <= b.position.x + COVER_TOL and box.position.z <= b.position.y + COVER_TOL
		and box.end.x >= b.end.x - COVER_TOL and box.end.z >= b.end.y - COVER_TOL,
		"o desenho da nevoa cobre todo o mapa em XZ (mapa %s, nevoa %s)" % [b, box])
	var lights: int = 0
	for n: Node in fog.find_children("*", "Light3D", true, false):
		lights += 1
	assert_eq(lights, 0, "a nevoa nao usa luzes")


func test_nevoa_montada_uma_vez_sobrevive_ao_reinicio_de_fase() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var tex: Variant = fog.call(&"get_fog_texture")
	var p: Node = m.call(&"get_player")
	p.call(&"take_hit", 10.0, "teste", "auto")
	await wait_physics_frames(10)
	assert_eq(m.call(&"get_fog"), fog, "o reinicio de fase (D-023) nao recria a nevoa")
	assert_eq(fog.call(&"get_fog_texture"), tex, "nem a textura")


# === visao ============================================================================

func test_dentro_do_raio_claro_e_fora_escuro() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var r: float = float(fog.get("vision_radius"))
	var b: Rect2 = m.call(&"get_map_bounds")
	for hero: Vector2 in [Vector2.ZERO, Vector2(-6.0, 5.0)]:
		_put_hero(m, fog, hero.x, hero.y)
		var bad_in: PackedStringArray = PackedStringArray()
		var bad_out: PackedStringArray = PackedStringArray()
		var n_in: int = 0
		var n_out: int = 0
		# Dentro do raio, na clareira (nada tapa): claro.
		var x: float = -CLEARING
		while x <= CLEARING:
			var z: float = -CLEARING
			while z <= CLEARING:
				if Vector2(x, z).distance_to(hero) <= r - EDGE:
					n_in += 1
					var d: float = _density(fog, x, z)
					if d > CLEAR_MAX or not _sees(fog, x, z):
						bad_in.append("(%.0f, %.0f) dens %.2f" % [x, z, d])
				z += SAMPLE_STEP
			x += SAMPLE_STEP
		# Fora do raio, em todo o mapa: escuro.
		x = b.position.x + 0.5
		while x < b.end.x:
			var z2: float = b.position.y + 0.5
			while z2 < b.end.y:
				if Vector2(x, z2).distance_to(hero) >= r + EDGE:
					n_out += 1
					var d2: float = _density(fog, x, z2)
					if d2 < DARK_MIN or _sees(fog, x, z2):
						bad_out.append("(%.1f, %.1f) dens %.2f" % [x, z2, d2])
				z2 += FAR_SAMPLE_STEP
			x += FAR_SAMPLE_STEP
		assert_gt(n_in, 50, "amostras dentro do raio")
		assert_gt(n_out, 100, "amostras fora do raio")
		assert_eq(bad_in.size(), 0, "heroina em %s: pontos dentro do raio (%.1f m) sem nevoa e visiveis; falharam %d: %s"
			% [hero, r, bad_in.size(), ", ".join(bad_in.slice(0, 6))])
		assert_eq(bad_out.size(), 0, "heroina em %s: pontos fora do raio cobertos (dens >= %.1f) e nao visiveis; falharam %d: %s"
			% [hero, DARK_MIN, bad_out.size(), ", ".join(bad_out.slice(0, 6))])


func test_paredes_e_obstaculos_tapam_a_visao() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var r: float = float(fog.get("vision_radius"))
	assert_true(2.0 * LOS_ARM <= r - EDGE, "os casos de linha de visao cabem no raio (%.1f m)" % r)
	var cases: Array = _los_cases(m)
	assert_true(cases.size() >= LOS_MIN_CASES,
		"o mapa tem >= %d obstaculos com chao livre dos dois lados (achou %d)" % [LOS_MIN_CASES, cases.size()])
	for cs: Array in cases:
		var h: Vector2 = cs[0]
		var c: Vector2 = cs[1]
		var p: Vector2 = cs[2]
		_put_hero(m, fog, h.x, h.y)
		assert_true(_density(fog, h.x, h.y) <= CLEAR_MAX, "sem nevoa onde a heroina esta (%s)" % h)
		assert_false(_sees(fog, p.x, p.y),
			"heroina em %s nao ve %s atras do obstaculo em %s (a %.1f m, dentro do raio)" % [h, p, c, h.distance_to(p)])
		var d: float = _density(fog, p.x, p.y)
		assert_true(d >= SHADOW_MIN,
			"atras do obstaculo em %s, o ponto %s fica na nevoa (dens %.2f >= %.1f)" % [c, p, d, SHADOW_MIN])


# === unidades e projeteis =============================================================

func test_inimigo_fora_da_visao_nao_e_desenhado() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var r: float = float(fog.get("vision_radius"))
	var e: Node3D = (m.call(&"get_enemies") as Array)[0]
	var hero: Vector2 = Vector2(-13.0, -13.0)
	var diag: Vector2 = Vector2(1, 1).normalized()
	var far: Vector2 = hero + diag * (r + 3.0)
	var near: Vector2 = hero + diag * (r - 3.0)
	e.global_position = Vector3(far.x, 0.0, far.y)
	_put_hero(m, fog, hero.x, hero.y)
	assert_false(e.is_visible_in_tree(), "inimigo a %.1f m (fora da visao de %.1f m) nao e desenhado" % [r + 3.0, r])
	e.global_position = Vector3(near.x, 0.0, near.y)
	fog.call(&"refresh")
	assert_true(e.is_visible_in_tree(), "inimigo a %.1f m (dentro da visao) e desenhado" % [r - 3.0])
	var hb: Node3D = e.get_node_or_null(^"HealthBar") as Node3D
	if hb != null:
		assert_true(hb.is_visible_in_tree(), "a barra de vida dele aparece junto")
	# Atras de um obstaculo, dentro do raio: escondido.
	var cases: Array = _los_cases(m)
	if cases.is_empty():
		fail_test("sem caso de obstaculo no mapa")
		return
	var h: Vector2 = cases[0][0]
	var p: Vector2 = cases[0][2]
	e.global_position = Vector3(p.x, 0.0, p.y)
	_put_hero(m, fog, h.x, h.y)
	assert_false(e.is_visible_in_tree(), "inimigo atras do obstaculo (%s, heroina em %s) nao e desenhado" % [p, h])
	if hb != null:
		assert_false(hb.is_visible_in_tree(), "nem a barra de vida dele")
	# A heroina continua sempre visivel.
	assert_true((m.call(&"get_player") as Node3D).is_visible_in_tree(), "a heroina nunca some")


func test_inimigo_escondido_continua_perseguindo_e_atacando() -> void:
	var r0: float = _vision("bronze")
	if is_nan(r0):
		return
	var hero: Vector2 = Vector2(-13.0, -13.0)
	var diag: Vector2 = Vector2(1, 1).normalized()
	var start: Vector2 = hero + diag * (r0 + 4.0)
	var m: Node = await _mode({"player_pos": [hero.x, 0, hero.y], "enemies": [[start.x, 0, start.y]],
		"enemies_passive": false})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var r: float = float(fog.get("vision_radius"))
	var e: Node3D = (m.call(&"get_enemies") as Array)[0]
	var p: Node3D = m.call(&"get_player")
	var speed: float = float(e.get("move_speed"))
	var d0: float = Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length()
	assert_true(d0 > r + EDGE, "o inimigo comeca fora da visao (%.1f m, visao %.1f)" % [d0, r])
	var frames: int = int(ceil((d0 / speed + 3.0) * 60.0))
	var hidden_ok: bool = true
	var seen_before_hit: bool = false
	var reached: bool = false
	var moved_hidden: float = 0.0
	var last: Vector3 = e.global_position
	for i: int in frames:
		await wait_physics_frames(1)
		if not is_instance_valid(e):
			break
		var d: float = Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length()
		var vis: bool = e.is_visible_in_tree()
		if d > r + EDGE:
			if vis:
				hidden_ok = false
			moved_hidden += Vector2(e.global_position.x - last.x, e.global_position.z - last.z).length()
		if d < r - EDGE and vis:
			seen_before_hit = true
		last = e.global_position
		if int(p.call(&"get_hits_taken")) >= 1 or d <= KitingEnemy.ATTACK_RANGE + 0.3:
			reached = true
			break
	assert_true(hidden_ok, "enquanto estava fora da visao o inimigo nao foi desenhado")
	var hidden_path: float = d0 - (r + EDGE)
	assert_true(moved_hidden >= 0.8 * hidden_path,
		"escondido na nevoa ele continuou andando (andou %.1f de ~%.1f m fora da visao)" % [moved_hidden, hidden_path])
	assert_true(reached, "o inimigo escondido chegou na heroina e atacou (a nevoa nao muda a jogabilidade)")
	assert_true(seen_before_hit, "ao entrar na visao ele passou a ser desenhado antes de chegar")


func test_projetil_inimigo_na_nevoa_so_aparece_dentro_da_visao() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var r: float = float(fog.get("vision_radius"))
	var player: Node = m.call(&"get_player")
	player.call(&"grant_invulnerability", 60.0)
	_put_hero(m, fog, 0.0, 0.0)
	var script: GDScript = need_script("res://src/modes/kiting/kiting_projectile.gd")
	if script == null:
		return
	var pr: Node3D = script.new()
	var from: Vector3 = Vector3(0.0, 0.0, -(r + 4.0))
	pr.call(&"launch", from, from + Vector3(0.0, 0.0, -10.0), Difficulty.params("bronze"), "teste")
	(m.get_node(^"Projectiles") as Node).add_child(pr)
	(m.call(&"get_projectiles") as Array).append(pr)
	fog.call(&"refresh")
	assert_false(pr.is_visible_in_tree(), "projetil inimigo voando na nevoa (a %.1f m) nao e desenhado" % (r + 4.0))
	var z0: float = pr.global_position.z
	await wait_physics_frames(5)
	if not is_instance_valid(pr) or not pr.is_inside_tree():
		fail_test("o projetil sumiu cedo demais")
		return
	assert_lt(pr.global_position.z, z0 - 0.1, "escondido, ele continua voando (a jogabilidade nao muda)")
	# Dentro da visao (longe do corpo dela, sem acertar): desenhado.
	pr.position = Vector3(0.0, 0.0, -(r - 4.0))
	fog.call(&"refresh")
	assert_true(pr.is_visible_in_tree(), "projetil inimigo dentro da visao e desenhado")


# === atualizacao e custo ==============================================================

func test_atualiza_em_taxa_limitada_e_acompanha_a_heroina() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var s: Script = fog.get_script()
	var hz: float = float(s.get_script_constant_map().get("UPDATE_HZ", 0.0)) if s != null else 0.0
	var p: Node = m.call(&"get_player")
	p.call(&"command_move", Vector3(12.0, 0.0, 12.0))
	await wait_physics_frames(2)
	var c0: int = int(fog.get("update_count"))
	await wait_physics_frames(RATE_FRAMES)
	var n: int = int(fog.get("update_count")) - c0
	assert_true(n <= int(ceil(MAX_HZ)) + 1, "<= %.0f atualizacoes por segundo andando (vieram %d)" % [MAX_HZ, n])
	assert_true(n <= int(ceil(hz)) + 1, "<= UPDATE_HZ (%.0f) atualizacoes por segundo (vieram %d)" % [hz, n])
	assert_true(n >= MIN_UPDATES_MOVING, ">= %d atualizacoes por segundo com a heroina andando (vieram %d)"
		% [MIN_UPDATES_MOVING, n])
	# Sem refresh() manual: a nevoa acompanha um salto da heroina em ate 1/UPDATE_HZ (+ folga).
	var r: float = float(fog.get("vision_radius"))
	var to: Vector2 = Vector2(-12.0, -12.0)
	var now: Vector3 = (p as Node3D).global_position
	if Vector2(now.x, now.z).distance_to(to) >= r + EDGE:
		assert_true(_density(fog, to.x, to.y) >= DARK_MIN, "antes do salto o destino esta na nevoa")
	p.call(&"reset_to", Vector3(to.x, 0.0, to.y))
	await wait_physics_frames(int(ceil(60.0 / maxf(hz, 1.0))) + 2)
	assert_true(_density(fog, to.x, to.y) <= CLEAR_MAX, "a nevoa abriu onde a heroina chegou, sem refresh() manual")


func test_atualizacao_nao_aloca_por_frame_estrutural() -> void:
	if not ResourceLoader.exists(FOG_SCRIPT):
		fail_test("contrato D-075: falta o script %s" % FOG_SCRIPT)
		return
	var s: GDScript = load(FOG_SCRIPT) as GDScript
	var funcs: Dictionary = _functions(s.source_code)
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	var problems: PackedStringArray = PackedStringArray()
	var has_tick: bool = false
	for fname: String in funcs:
		if not _per_frame(fname):
			continue
		has_tick = true
		for hit: RegExMatch in bad.search_all(str(funcs[fname])):
			problems.append("%s(): '%s'" % [fname, hit.get_string()])
	assert_true(has_tick, "a nevoa se atualiza por uma funcao _process/_physics_process/tick/update/refresh")
	assert_true(funcs.has("refresh"), "FogOfWar tem refresh()")
	assert_eq(problems.size(), 0, "alocacao nas funcoes de atualizacao da nevoa:\n  %s" % "\n  ".join(problems))


func test_atualizacao_nao_cria_objetos() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	# refresh() chamado direto (sem frames no meio: so a nevoa roda), com a heroina pulando
	# entre pontos e o inimigo entrando e saindo da visao.
	var p: Node3D = m.call(&"get_player")
	var e: Node3D = (m.call(&"get_enemies") as Array)[0]
	var spots: Array[Vector3] = [Vector3(0, 0, 0), Vector3(10, 0, -10), Vector3(-10, 0, 10), Vector3(-12, 0, -12)]
	fog.call(&"refresh")
	var c0: int = int(fog.get("update_count"))
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i: int in ALLOC_FRAMES:
		p.global_position = spots[i % spots.size()]
		e.global_position = spots[(i + 1) % spots.size()]
		fog.call(&"refresh")
	var after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	assert_eq(int(fog.get("update_count")) - c0, ALLOC_FRAMES, "cada refresh() conta uma atualizacao (update_count)")
	assert_eq(after, before, "Objects criados em %d atualizacoes da nevoa" % ALLOC_FRAMES)


func test_custo_de_uma_atualizacao_e_limitado() -> void:
	var m: Node = await _mode({})
	var fog: Node = _fog(m)
	if fog == null:
		return
	var cases: Array = _los_cases(m)
	var spots: Array[Vector2] = [Vector2.ZERO, Vector2(10, -10), Vector2(-10, 10)]
	for cs: Array in cases:
		spots.append(cs[0])
	var total_us: int = 0
	for i: int in REFRESH_RUNS:
		var s: Vector2 = spots[i % spots.size()]
		var p: Node3D = m.call(&"get_player")
		p.global_position = Vector3(s.x, 0.0, s.y)
		var t0: int = Time.get_ticks_usec()
		fog.call(&"refresh")
		total_us += Time.get_ticks_usec() - t0
	var ms: float = float(total_us) / 1000.0 / float(REFRESH_RUNS)
	assert_true(ms <= MAX_REFRESH_MS, "refresh() da nevoa custa em media %.2f ms (<= %.1f ms)" % [ms, MAX_REFRESH_MS])


# === Reflexo ==========================================================================

func test_reflexo_nao_tem_nevoa() -> void:
	var m: Node = spawn_mode(REFLEXO_SCENE, {"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0],
		"max_hits": 999, "augments": "off"})
	if m == null:
		return
	await wait_physics_frames(3)
	var found: PackedStringArray = PackedStringArray()
	for n: Node in m.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if str(n.name) == FOG_NODE or (s != null and s.resource_path == FOG_SCRIPT):
			found.append(str(m.get_path_to(n)))
	assert_eq(found.size(), 0, "D-075: o Reflexo nao tem nevoa (achou %s)" % [found])
	if m.has_method("get_fog"):
		assert_null(m.call(&"get_fog"), "get_fog() do Reflexo, se existir, devolve null")
