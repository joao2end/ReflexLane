extends "res://tests/_support/contract_test.gd"
## D-138: formacoes de inimigos por leva, parte de DADOS e regras puras (sem cena).
## Dados em game/data/formacoes.tres (EnemyFormations + EnemyFormation): cerco, barreira, cunha,
## pinca e escolta, cada uma com regras de disposicao (layout), parametros de comportamento
## (behavior), escala por nivel de dificuldade (D-136) e os submodos que a aceitam. Plano por
## submodo e fase (simples antes, combinadas depois), escolta no chefe (D-134), sorteio no Survivor.
## Fuga sempre possivel (D-055/D-064): teste geometrico da brecha de cada formacao e teste de
## tempo de cada acao forte (aviso >= reacao do nivel + tempo de sair andando).
## Contrato: tests/CONTRATO_formacoes_d138.md.

const FORMATIONS_RES: String = "res://data/formacoes.tres"
const FORMATIONS_SCRIPT: String = "res://src/core/enemy_formations.gd"
const FORMATION_SCRIPT: String = "res://src/core/enemy_formation.gd"
const SUBMODES_SCRIPT: String = "res://src/core/kiting_submodes.gd"

const IDS: PackedStringArray = ["cerco", "barreira", "cunha", "pinca", "escolta"]
const BOSS_FORMATION: String = "escolta"
const LEVELS: PackedStringArray = ["facil", "medio", "dificil", "expert"]
const PHASE_SUBS: PackedStringArray = ["misto", "range", "melee"]
const ALL_SUBS: PackedStringArray = ["misto", "range", "melee", "survivor"]
## D-136: reacao media (ms) do jogador tipico de cada nivel (= BalanceRunner.LEVEL_REACTION_MS).
const REACTION_MS: Dictionary = {"facil": 400.0, "medio": 300.0, "dificil": 200.0, "expert": 140.0}

const STATIC_API: PackedStringArray = [
	"get_default", "ids", "get_formation", "allowed_for", "formation_for_phase", "can_form", "roles",
	"layout_slots", "behavior", "survivor_formation",
]
## Chaves obrigatorias de layout (regras de disposicao) por formacao.
const LAYOUT_KEYS: Dictionary = {
	"cerco": ["gap_deg", "min_radius"],
	"barreira": ["spacing", "rank_gap"],
	"cunha": ["spacing", "wedge_angle_deg"],
	"pinca": ["flank_angle_deg", "spacing"],
	"escolta": ["radius", "escort_units"],
}
## Chaves obrigatorias de comportamento por formacao (todas tem engage_range e pace_mult).
const BEHAVIOR_KEYS: Dictionary = {
	"cerco": ["engage_range", "pace_mult", "close_rate"],
	"barreira": ["engage_range", "pace_mult", "step_distance", "step_pause_s", "volley_charge_s", "volley_window_s"],
	"cunha": ["engage_range", "pace_mult", "charge_seconds", "dash_speed", "dash_distance", "dash_half_width", "recover_seconds"],
	"pinca": ["engage_range", "pace_mult", "arc_speed_mult"],
	"escolta": ["engage_range", "pace_mult", "channel_seconds", "aoe_radius", "aoe_cooldown_s"],
}
## Subindo o nivel, estes numeros nunca descem (mais rapido / maior = mais dificil).
const HARDER_UP: PackedStringArray = ["pace_mult", "close_rate", "dash_speed", "arc_speed_mult", "aoe_radius"]
## Subindo o nivel, estes nunca sobem (menos tempo de carga/pausa = mais dificil).
const HARDER_DOWN: PackedStringArray = ["step_pause_s", "volley_charge_s", "charge_seconds", "channel_seconds",
	"aoe_cooldown_s", "recover_seconds"]
## Tiers: 1 = simples, 2 = combinada (melee + ranged em papeis distintos), 3 = chefe.
const TIER_SIMPLE: int = 1
const TIER_COMBINED: int = 2
const TIER_BOSS: int = 3

## Raio do anel de surgimento usado nos testes de geometria (visao 12 m + anel [1; 4] da D-115).
const TEST_RADII: PackedFloat32Array = [13.0, 16.0]
const EPS: float = 0.1
## Raios dos corpos e alcance do golpe corpo a corpo (KitingEnemy/Player): a fuga passa longe disso.
const ENEMY_BODY: float = 0.45
const ENEMY_REACH: float = 1.6
const HERO_BODY: float = 0.4
## Pisos dos dados globais de fuga.
const MIN_GAP_FLOOR_DEG: float = 45.0
const MIN_GAP_CEIL_DEG: float = 150.0


# --- apoio ----------------------------------------------------------------------

func _api() -> GDScript:
	assert_true(ResourceLoader.exists(FORMATION_SCRIPT), "contrato: falta %s (class EnemyFormation)" % FORMATION_SCRIPT)
	var s: GDScript = need_script(FORMATIONS_SCRIPT)
	if s == null:
		return null
	var names: Dictionary = {}
	for d: Dictionary in s.get_script_method_list():
		names[str(d.get("name", ""))] = true
	for m: String in STATIC_API:
		if not names.has(m):
			fail_test("contrato: EnemyFormations.%s() (static)" % m)
			return null
	return s


func _table() -> Resource:
	if not ResourceLoader.exists(FORMATIONS_RES):
		fail_test("contrato: falta %s (dados, nao numeros soltos)" % FORMATIONS_RES)
		return null
	var t: Resource = load(FORMATIONS_RES) as Resource
	assert_not_null(t, "%s carrega como Resource" % FORMATIONS_RES)
	return t


func _f(s: GDScript, id: String) -> Resource:
	return s.call(&"get_formation", id) as Resource


## Tipos de inimigo de uma fase de um submodo (dados atuais de kiting_submodos.tres).
func _phase_types(p: int, sub: String) -> Array[String]:
	return KitingRun.enemy_types_for_phase(p, sub)


## Conjuntos de tipos para testar a geometria de `id`: as fases dos submodos que o aceitam.
func _type_sets(s: GDScript, id: String) -> Array:
	var out: Array = []
	for sub: String in PHASE_SUBS:
		if not (s.call(&"allowed_for", sub) as PackedStringArray).has(id):
			continue
		for p: int in range(1, KitingRun.LAST_PHASE + 1):
			var t: Array[String] = _phase_types(p, sub)
			if id == BOSS_FORMATION:
				t = _escorts(s, sub)
			if bool(s.call(&"can_form", id, t)):
				out.append(t)
	return out


func _escorts(s: GDScript, sub: String) -> Array[String]:
	var t: Resource = s.call(&"get_default") as Resource
	var et: Dictionary = t.get("escort_types") as Dictionary
	var f: Resource = _f(s, BOSS_FORMATION)
	var n: int = int((f.get("layout") as Dictionary).get("escort_units", 0)) if f != null else 0
	var out: Array[String] = []
	for i: int in n:
		out.append(str(et.get(sub, "")))
	return out


func _ang(c: Vector3, p: Vector3) -> float:
	return fposmod(atan2(p.z - c.z, p.x - c.x), TAU)


## Maior setor angular vazio (rad) visto de `c` e a direcao do meio dele.
static func _largest_gap(c: Vector3, pts: Array) -> Array:
	if pts.is_empty():
		return [TAU, Vector3(1, 0, 0)]
	var angs: Array[float] = []
	for p: Vector3 in pts:
		angs.append(fposmod(atan2(p.z - c.z, p.x - c.x), TAU))
	angs.sort()
	var best: float = -1.0
	var mid: float = 0.0
	for i: int in angs.size():
		var nxt: float = angs[(i + 1) % angs.size()] + (TAU if i == angs.size() - 1 else 0.0)
		if nxt - angs[i] > best:
			best = nxt - angs[i]
			mid = angs[i] + best * 0.5
	return [best, Vector3(cos(mid), 0.0, sin(mid))]


## Menor distancia (chao) entre a semirreta de fuga (de `c` na direcao `dir`) e os pontos.
static func _ray_clearance(c: Vector3, dir: Vector3, pts: Array) -> float:
	var best: float = INF
	for p: Vector3 in pts:
		var q: Vector3 = Vector3(p.x - c.x, 0.0, p.z - c.z)
		var t: float = q.dot(dir)
		var d: float = q.length() if t < 0.0 else (q - dir * t).length()
		best = minf(best, d)
	return best


func _level_params(level: String, sub: String) -> Object:
	var s: GDScript = need_script(SUBMODES_SCRIPT)
	if s == null:
		return null
	for d: Dictionary in s.get_script_method_list():
		if str(d.get("name", "")) == "level_params":
			return s.call(&"level_params", level, sub) as Object
	fail_test("contrato D-136: KitingSubmodes.level_params(level, submode) (ainda nao existe)")
	return null


# === dados =======================================================================

func test_formacoes_vivem_em_formacoes_tres() -> void:
	var t: Resource = _table()
	if t == null:
		return
	for prop: String in ["entries", "phase_plan", "boss_formation", "survivor_pool", "survivor_wave_units",
			"escort_types", "min_escape_gap_deg", "escape_clearance_m", "slot_tolerance_m"]:
		need_prop(t, prop)
	var entries: Array = t.get("entries") as Array if "entries" in t else []
	var seen: PackedStringArray = PackedStringArray()
	for e: Variant in entries:
		var r: Resource = e as Resource
		for prop: String in ["id", "tier", "submodes", "min_units", "layout", "behavior", "level_mult"]:
			need_prop(r, prop)
		if r != null and "id" in r:
			seen.append(str(r.get("id")))
	for id: String in IDS:
		assert_true(seen.has(id), "formacao '%s' em %s" % [id, FORMATIONS_RES])
	assert_eq(seen.size(), IDS.size(), "so as 5 formacoes da D-138 (sem repetidas): %s" % [seen])


func test_api_estatica_le_os_dados() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var ids: PackedStringArray = s.call(&"ids") as PackedStringArray
	for id: String in IDS:
		assert_true(ids.has(id), "ids() tem %s" % id)
		var f: Resource = _f(s, id)
		assert_not_null(f, "get_formation(%s)" % id)
	assert_null(_f(s, "nao_existe"), "get_formation de id desconhecido = null")
	assert_same(s.call(&"get_default"), s.call(&"get_default"), "get_default() em cache (um recurso so)")


func test_cada_formacao_tem_regras_de_disposicao_e_comportamento() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for id: String in IDS:
		var f: Resource = _f(s, id)
		if f == null:
			continue
		var layout: Dictionary = f.get("layout") as Dictionary
		var beh: Dictionary = f.get("behavior") as Dictionary
		for k: String in LAYOUT_KEYS[id]:
			assert_true(layout.has(k), "%s.layout.%s" % [id, k])
			if layout.has(k):
				assert_gt(float(layout[k]), 0.0, "%s.layout.%s > 0" % [id, k])
		for k: String in BEHAVIOR_KEYS[id]:
			assert_true(beh.has(k), "%s.behavior.%s" % [id, k])
			if beh.has(k):
				assert_gt(float(beh[k]), 0.0, "%s.behavior.%s > 0" % [id, k])
		assert_gte(int(f.get("min_units")), 1, "%s.min_units >= 1" % id)


func test_submodos_aceitam_so_formacoes_compativeis() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var misto: PackedStringArray = s.call(&"allowed_for", "misto") as PackedStringArray
	var rng: PackedStringArray = s.call(&"allowed_for", "range") as PackedStringArray
	var mel: PackedStringArray = s.call(&"allowed_for", "melee") as PackedStringArray
	var surv: PackedStringArray = s.call(&"allowed_for", "survivor") as PackedStringArray
	for id: String in IDS:
		assert_true(misto.has(id), "Misto aceita todas (%s)" % id)
	# Range: so formacoes sem papel exclusivo de corpo a corpo (barreira e cunha pedem melee na frente).
	for id: String in ["barreira", "cunha"]:
		assert_false(rng.has(id), "Range nao aceita %s (precisa de melee)" % id)
	for id: String in ["cerco", "pinca"]:
		assert_true(rng.has(id), "Range aceita %s" % id)
	# Melee: nada que precise de atirador (a barreira tem a fila de tras ranged).
	assert_false(mel.has("barreira"), "Melee nao aceita barreira (precisa de ranged atras)")
	for id: String in ["cerco", "pinca", "cunha"]:
		assert_true(mel.has(id), "Melee aceita %s" % id)
	# Survivor: sorteia entre todas as de leva (a escolta e so do chefe de fase).
	for id: String in ["cerco", "barreira", "cunha", "pinca"]:
		assert_true(surv.has(id), "Survivor aceita %s" % id)
	for sub: String in ALL_SUBS:
		for id: String in (s.call(&"allowed_for", sub) as PackedStringArray):
			var f: Resource = _f(s, id)
			if f != null:
				assert_true((f.get("submodes") as PackedStringArray).has(sub),
					"allowed_for(%s) vem de %s.submodes" % [sub, id])


func test_can_form_respeita_os_papeis() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var m: Array[String] = ["melee"]
	var mm: Array[String] = ["melee", "melee"]
	var rr: Array[String] = ["ranged", "ranged"]
	var mr: Array[String] = ["melee", "ranged"]
	var mmr: Array[String] = ["melee", "melee", "ranged"]
	assert_false(bool(s.call(&"can_form", "barreira", mm)), "barreira sem ranged atras nao forma")
	assert_false(bool(s.call(&"can_form", "barreira", rr)), "barreira sem melee na frente nao forma")
	assert_true(bool(s.call(&"can_form", "barreira", mr)), "barreira com 1 melee + 1 ranged forma")
	assert_false(bool(s.call(&"can_form", "cunha", rr)), "cunha sem ponta melee nao forma")
	assert_true(bool(s.call(&"can_form", "cunha", m)), "cunha so com a ponta forma")
	assert_true(bool(s.call(&"can_form", "cunha", mmr)), "cunha com ponta melee e flanco forma")
	assert_false(bool(s.call(&"can_form", "pinca", m)), "pinca precisa de 2 grupos (2+ inimigos)")
	assert_true(bool(s.call(&"can_form", "pinca", rr)), "pinca com 2 forma")
	assert_true(bool(s.call(&"can_form", "cerco", rr)), "cerco com 2 forma")
	var empty: Array[String] = []
	for id: String in IDS:
		if id != BOSS_FORMATION:
			assert_false(bool(s.call(&"can_form", id, empty)), "%s sem inimigos nao forma" % id)


func test_plano_por_fase_vai_das_simples_para_as_combinadas() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var t: Resource = s.call(&"get_default") as Resource
	var plan: Dictionary = t.get("phase_plan") as Dictionary
	for sub: String in PHASE_SUBS:
		assert_true(plan.has(sub), "phase_plan tem %s" % sub)
		var prev_tier: int = 0
		var distinct: Dictionary = {}
		for p: int in range(1, KitingRun.LAST_PHASE + 1):
			var id: String = str(s.call(&"formation_for_phase", p, sub))
			distinct[id] = true
			assert_true(IDS.has(id), "%s fase %d: formacao conhecida ('%s')" % [sub, p, id])
			assert_ne(id, BOSS_FORMATION, "%s fase %d: escolta e so do chefe" % [sub, p])
			assert_true((s.call(&"allowed_for", sub) as PackedStringArray).has(id),
				"%s fase %d: %s e compativel com o submodo" % [sub, p, id])
			var types: Array[String] = _phase_types(p, sub)
			assert_true(bool(s.call(&"can_form", id, types)), "%s fase %d: %s forma com %s" % [sub, p, id, types])
			var f: Resource = _f(s, id)
			if f == null:
				continue
			assert_lte(int(f.get("min_units")), types.size(), "%s fase %d: min_units de %s cabe na fase" % [sub, p, id])
			var tier: int = int(f.get("tier"))
			assert_gte(tier, prev_tier, "%s fase %d: tier nao desce (simples -> combinadas)" % [sub, p])
			if p == 1:
				assert_eq(tier, TIER_SIMPLE, "%s: a fase 1 comeca numa formacao simples" % sub)
			prev_tier = tier
		assert_gte(distinct.size(), 2, "%s: pelo menos 2 formacoes ao longo das fases" % sub)
		if sub == "misto":
			assert_eq(prev_tier, TIER_COMBINED, "Misto: as ultimas fases usam formacao combinada")


func test_tiers_das_formacoes() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var want: Dictionary = {"cerco": TIER_SIMPLE, "pinca": TIER_SIMPLE, "barreira": TIER_COMBINED,
		"cunha": TIER_COMBINED, "escolta": TIER_BOSS}
	for id: String in IDS:
		var f: Resource = _f(s, id)
		if f != null:
			assert_eq(int(f.get("tier")), int(want[id]), "tier de %s" % id)


func test_chefe_usa_escolta_e_tipo_da_escolta_por_submodo() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var t: Resource = s.call(&"get_default") as Resource
	assert_eq(str(t.get("boss_formation")), BOSS_FORMATION, "fase do chefe (D-134) usa a escolta")
	var et: Dictionary = t.get("escort_types") as Dictionary
	for sub: String in PHASE_SUBS:
		assert_true(et.has(sub), "escort_types tem %s" % sub)
	assert_eq(str(et.get("melee", "")), "melee", "Melee: escolta so corpo a corpo")
	assert_ne(str(et.get("range", "melee")), "melee", "Range: escolta nunca corpo a corpo")
	assert_eq(str(et.get("misto", "")), "ranged", "Misto: escolta de atiradores que canalizam a area")
	var f: Resource = _f(s, BOSS_FORMATION)
	if f != null:
		assert_between(int((f.get("layout") as Dictionary).get("escort_units", 0)), 1, 4, "escolta com 1 a 4 guardas")


func test_survivor_sorteia_entre_as_formacoes_de_leva() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var t: Resource = s.call(&"get_default") as Resource
	var pool: PackedStringArray = t.get("survivor_pool") as PackedStringArray
	assert_false(pool.has(BOSS_FORMATION), "Survivor: a escolta nao entra no sorteio das levas")
	assert_gte(pool.size(), 3, "Survivor sorteia entre varias formacoes")
	assert_between(int(t.get("survivor_wave_units")), 2, 6, "Survivor: inimigos por leva (formacao)")
	var seen: Dictionary = {}
	for seed: int in [1, 2, 3]:
		var seq: PackedStringArray = PackedStringArray()
		for w: int in 24:
			var id: String = str(s.call(&"survivor_formation", w, seed))
			assert_true(pool.has(id), "survivor_formation(%d, %d) = %s esta no survivor_pool" % [w, seed, id])
			seq.append(id)
			seen[id] = true
		assert_eq(seq, _seq(s, seed), "mesma semente, mesma sequencia (deterministico)")
	assert_gte(seen.size(), 3, "o sorteio usa pelo menos 3 formacoes em 72 levas")


func _seq(s: GDScript, seed: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for w: int in 24:
		out.append(str(s.call(&"survivor_formation", w, seed)))
	return out


# === escala por nivel (D-136) ======================================================

func test_comportamento_por_nivel_nunca_fica_mais_facil() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for id: String in IDS:
		var f: Resource = _f(s, id)
		if f == null:
			continue
		var lm: Dictionary = f.get("level_mult") as Dictionary
		for level: String in LEVELS:
			assert_true(lm.has(level), "%s.level_mult tem %s" % [id, level])
		var prev: Dictionary = {}
		for level: String in LEVELS:
			var b: Dictionary = s.call(&"behavior", id, level) as Dictionary
			assert_false(b.is_empty(), "behavior(%s, %s)" % [id, level])
			for k: String in BEHAVIOR_KEYS[id]:
				assert_true(b.has(k), "behavior(%s, %s).%s" % [id, level, k])
			for k: Variant in b:
				if prev.has(k) and HARDER_UP.has(str(k)):
					assert_gte(float(b[k]), float(prev[k]) - 0.0001, "%s.%s nao desce de nivel (%s)" % [id, k, level])
				if prev.has(k) and HARDER_DOWN.has(str(k)):
					assert_lte(float(b[k]), float(prev[k]) + 0.0001, "%s.%s nao sobe de nivel (%s)" % [id, k, level])
			prev = b
		assert_true((s.call(&"behavior", id, "bronze") as Dictionary).is_empty(), "%s: nome de elo nao e nivel" % id)
		# Expert tem que ser mais dificil que o Facil em algum numero (a escala existe de verdade).
		var lo: Dictionary = s.call(&"behavior", id, "facil") as Dictionary
		var hi: Dictionary = s.call(&"behavior", id, "expert") as Dictionary
		var differs: bool = false
		for k: Variant in hi:
			if lo.has(k) and absf(float(hi[k]) - float(lo[k])) > 0.0001:
				differs = true
		assert_true(differs, "%s: Expert difere do Facil em pelo menos um numero" % id)


func test_behavior_e_base_vezes_multiplicador_do_nivel() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for id: String in IDS:
		var f: Resource = _f(s, id)
		if f == null:
			continue
		var base: Dictionary = f.get("behavior") as Dictionary
		var lm: Dictionary = f.get("level_mult") as Dictionary
		for level: String in LEVELS:
			var mult: Dictionary = lm.get(level, {}) as Dictionary
			var b: Dictionary = s.call(&"behavior", id, level) as Dictionary
			for k: Variant in base:
				var want: float = float(base[k]) * float(mult.get(k, 1.0))
				assert_almost_eq(float(b.get(k, NAN)), want, 0.0001, "behavior(%s, %s).%s = base x mult" % [id, level, k])


# === geometria: sempre ha saida (D-055/D-064) =========================================

func test_dados_globais_de_fuga() -> void:
	var t: Resource = _table()
	if t == null or not need_prop(t, "min_escape_gap_deg") or not need_prop(t, "escape_clearance_m"):
		return
	assert_between(float(t.get("min_escape_gap_deg")), MIN_GAP_FLOOR_DEG, MIN_GAP_CEIL_DEG, "min_escape_gap_deg")
	assert_gte(float(t.get("escape_clearance_m")), ENEMY_REACH + ENEMY_BODY + HERO_BODY,
		"escape_clearance_m passa longe do golpe corpo a corpo (alcance + corpos)")
	assert_between(float(t.get("slot_tolerance_m")), 0.2, 2.0, "slot_tolerance_m")


func test_layout_slots_um_por_inimigo_e_deterministico() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for id: String in IDS:
		for types: Variant in _type_sets(s, id):
			var a: Array = s.call(&"layout_slots", id, types, Vector3(3, 0, -2), Vector3(0, 0, 1), 13.0, 0.0) as Array
			var b: Array = s.call(&"layout_slots", id, types, Vector3(3, 0, -2), Vector3(0, 0, 1), 13.0, 0.0) as Array
			assert_eq(a.size(), (types as Array).size(), "%s: um slot por inimigo (%s)" % [id, types])
			assert_eq(a, b, "%s: layout deterministico" % id)
			var roles: PackedStringArray = s.call(&"roles", id, types) as PackedStringArray
			assert_eq(roles.size(), (types as Array).size(), "%s: um papel por inimigo" % id)


func test_toda_formacao_deixa_uma_brecha_alcancavel() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var t: Resource = s.call(&"get_default") as Resource
	var min_gap: float = deg_to_rad(float(t.get("min_escape_gap_deg")))
	var clear: float = float(t.get("escape_clearance_m"))
	var hero: Vector3 = Vector3(0, 0, 0)
	for id: String in IDS:
		var sets: Array = _type_sets(s, id)
		assert_false(sets.is_empty(), "%s: alguma fase de algum submodo forma" % id)
		for types: Variant in sets:
			for r: float in TEST_RADII:
				for dir: Vector3 in [Vector3(1, 0, 0), Vector3(-0.6, 0, 0.8)]:
					for closing: float in [0.0, 0.5, 1.0]:
						var pts: Array = s.call(&"layout_slots", id, types, hero, dir, r, closing) as Array
						if id == BOSS_FORMATION:
							pts.append(hero + dir * r)  # o chefe no centro da escolta
						var g: Array = _largest_gap(hero, pts)
						var label: String = "%s %s r=%.0f fechando=%.1f" % [id, types, r, closing]
						assert_gte(float(g[0]), min_gap - 0.001, "%s: brecha de %.0f graus (< %.0f)" % [
							label, rad_to_deg(float(g[0])), rad_to_deg(min_gap)])
						assert_gte(_ray_clearance(hero, g[1] as Vector3, pts), clear - 0.001,
							"%s: a rota pela brecha passa a >= %.1f m de todos" % [label, clear])


func test_cerco_anel_com_brecha_e_raio_minimo() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var f: Resource = _f(s, "cerco")
	if f == null:
		return
	var lay: Dictionary = f.get("layout") as Dictionary
	var gap: float = deg_to_rad(float(lay.get("gap_deg", 0.0)))
	var rmin: float = float(lay.get("min_radius", 0.0))
	var types: Array[String] = ["melee", "melee", "melee", "melee", "melee"]
	var hero: Vector3 = Vector3(1, 0, 1)
	for closing: float in [0.0, 1.0]:
		var pts: Array = s.call(&"layout_slots", "cerco", types, hero, Vector3(1, 0, 0), 14.0, closing) as Array
		var want_r: float = 14.0 if closing == 0.0 else rmin
		for p: Vector3 in pts:
			assert_almost_eq(Vector2(p.x - hero.x, p.z - hero.z).length(), want_r, EPS, "cerco: todos no mesmo raio (fechando=%.0f)" % closing)
		assert_gte(float(_largest_gap(hero, pts)[0]), gap - 0.01, "cerco: brecha de gap_deg")
	assert_lt(rmin, 13.0, "cerco: o raio minimo fica dentro do anel de surgimento (ele fecha)")
	assert_gte(rmin * sin(gap * 0.5), ENEMY_REACH + ENEMY_BODY + HERO_BODY,
		"cerco: no raio minimo, a brecha ainda deixa a heroina passar fora do golpe")


func test_barreira_melee_na_frente_ranged_atras() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var f: Resource = _f(s, "barreira")
	if f == null:
		return
	var lay: Dictionary = f.get("layout") as Dictionary
	var types: Array[String] = ["melee", "melee", "ranged", "ranged", "goo"]
	var hero: Vector3 = Vector3.ZERO
	var dir: Vector3 = Vector3(0, 0, 1)
	var pts: Array = s.call(&"layout_slots", "barreira", types, hero, dir, 14.0, 0.0) as Array
	var roles: PackedStringArray = s.call(&"roles", "barreira", types) as PackedStringArray
	if pts.size() != types.size() or roles.size() != types.size():
		fail_test("barreira: slots/papeis")
		return
	var front: float = -INF
	for i: int in types.size():
		if types[i] == "melee":
			assert_eq(roles[i], "guarda", "melee da barreira = guarda")
			front = maxf(front, (pts[i] as Vector3).dot(dir))
		else:
			assert_eq(roles[i], "salva", "ranged da barreira = salva")
	for i: int in types.size():
		if types[i] != "melee":
			assert_gte((pts[i] as Vector3).dot(dir), front + float(lay.get("rank_gap", 0.0)) - EPS,
				"ranged fica rank_gap atras da linha melee")


func test_cunha_ponta_na_frente_e_flancos_dos_dois_lados() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var types: Array[String] = ["melee", "melee", "melee", "ranged"]
	var dir: Vector3 = Vector3(1, 0, 0)
	var side: Vector3 = Vector3(0, 0, 1)
	var pts: Array = s.call(&"layout_slots", "cunha", types, Vector3.ZERO, dir, 14.0, 0.0) as Array
	var roles: PackedStringArray = s.call(&"roles", "cunha", types) as PackedStringArray
	if pts.size() != 4 or roles.size() != 4:
		fail_test("cunha: slots/papeis")
		return
	assert_eq(roles[0], "ponta", "a primeira melee e a ponta")
	var lead: float = (pts[0] as Vector3).dot(dir)
	var left: bool = false
	var right: bool = false
	for i: int in range(1, 4):
		assert_eq(roles[i], "flanco", "os outros sao flanco")
		assert_gt((pts[i] as Vector3).dot(dir), lead + EPS, "flanco atras da ponta")
		var lat: float = (pts[i] as Vector3).dot(side) - (pts[0] as Vector3).dot(side)
		left = left or lat < -EPS
		right = right or lat > EPS
	assert_true(left and right, "flancos dos dois lados da ponta")


func test_pinca_dois_grupos_por_lados_opostos() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for types: Variant in [["melee", "melee"], ["ranged", "ranged", "ranged", "ranged"], ["melee", "melee", "melee", "ranged", "ranged"]]:
		var tt: Array[String] = []
		for x: Variant in types:
			tt.append(str(x))
		var pts: Array = s.call(&"layout_slots", "pinca", tt, Vector3.ZERO, Vector3(0, 0, -1), 14.0, 0.0) as Array
		var roles: PackedStringArray = s.call(&"roles", "pinca", tt) as PackedStringArray
		var ca: Vector3 = Vector3.ZERO
		var cb: Vector3 = Vector3.ZERO
		var na: int = 0
		var nb: int = 0
		for i: int in mini(pts.size(), roles.size()):
			if roles[i] == "pinca_a":
				ca += pts[i] as Vector3
				na += 1
			elif roles[i] == "pinca_b":
				cb += pts[i] as Vector3
				nb += 1
		assert_true(na >= 1 and nb >= 1, "pinca %s: dois grupos (pinca_a/pinca_b) nao vazios" % [types])
		assert_lte(absi(na - nb), 1, "pinca %s: grupos equilibrados" % [types])
		if na >= 1 and nb >= 1:
			var a: Vector3 = ca / float(na)
			var b: Vector3 = cb / float(nb)
			var ang: float = absf(angle_difference(atan2(a.z, a.x), atan2(b.z, b.x)))
			assert_gte(rad_to_deg(ang), 120.0, "pinca %s: grupos por lados opostos (%.0f graus)" % [types, rad_to_deg(ang)])


func test_escolta_em_volta_do_chefe() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	var f: Resource = _f(s, BOSS_FORMATION)
	if f == null:
		return
	var rad: float = float((f.get("layout") as Dictionary).get("radius", 0.0))
	var types: Array[String] = _escorts(s, "misto")
	var dir: Vector3 = Vector3(0.6, 0, 0.8)
	var pts: Array = s.call(&"layout_slots", BOSS_FORMATION, types, Vector3.ZERO, dir, 14.0, 0.0) as Array
	var boss: Vector3 = dir * 14.0
	assert_eq(pts.size(), types.size())
	for p: Vector3 in pts:
		assert_almost_eq(Vector2(p.x - boss.x, p.z - boss.z).length(), rad, EPS, "escolta a radius do chefe")
	for r: String in (s.call(&"roles", BOSS_FORMATION, types) as PackedStringArray):
		assert_eq(r, "escolta")


# === tempo: toda acao forte tem aviso que da para reagir e sair andando ==================

func test_acoes_fortes_tem_aviso_suficiente_em_todo_nivel() -> void:
	var s: GDScript = _api()
	if s == null:
		return
	for level: String in LEVELS:
		var react: float = float(REACTION_MS[level]) / 1000.0
		for sub: String in PHASE_SUBS:
			var p: Object = _level_params(level, sub)
			if p == null:
				return
			var hero_v: float = float(p.get("player_move_speed"))
			var foe_v: float = float(p.get("enemy_move_speed"))
			var allowed: PackedStringArray = s.call(&"allowed_for", sub) as PackedStringArray
			for id: String in allowed:
				var b: Dictionary = s.call(&"behavior", id, level) as Dictionary
				var tag: String = "%s %s %s" % [id, level, sub]
				# Em formacao (sem engajar) ninguem anda mais rapido que ela: da para manter distancia.
				assert_lt(float(b.get("pace_mult", 9.0)) * foe_v, hero_v, "%s: passo da formacao < velocidade da heroina" % tag)
				match id:
					"cerco":
						assert_lt(float(b.get("pace_mult", 9.0)), 1.0, "%s: cerco anda em passo lento" % tag)
						assert_lt(float(b.get("close_rate", 99.0)), hero_v, "%s: o anel fecha mais devagar que ela anda" % tag)
					"barreira":
						var step: float = float(b.get("step_distance", 0.0))
						var walk: float = step / maxf(float(b.get("pace_mult", 0.0)) * foe_v, 0.001)
						var avg: float = step / maxf(walk + float(b.get("step_pause_s", 0.0)), 0.001)
						assert_lt(avg, hero_v, "%s: a barreira avanca em passos curtos mais devagar que ela" % tag)
						assert_gte(float(b.get("volley_charge_s", 0.0)), react, "%s: carga da salva >= reacao do nivel" % tag)
					"cunha":
						var lateral: float = float(b.get("dash_half_width", 99.0)) + HERO_BODY
						assert_gte(float(b.get("charge_seconds", 0.0)), react + lateral / hero_v,
							"%s: carga da investida >= reacao + sair da linha andando" % tag)
						assert_gte(float(b.get("dash_speed", 0.0)), 2.0 * foe_v, "%s: investida muito rapida (>= 2x o passo)" % tag)
						assert_gt(float(b.get("dash_speed", 0.0)), hero_v, "%s: investida mais rapida que a heroina" % tag)
					"pinca":
						assert_gte(float(b.get("arc_speed_mult", 0.0)), 1.0, "%s: grupos correm em arco" % tag)
					"escolta":
						assert_gte(float(b.get("channel_seconds", 0.0)), react + float(b.get("aoe_radius", 99.0)) / hero_v,
							"%s: canalizacao >= reacao + sair do circulo andando" % tag)
