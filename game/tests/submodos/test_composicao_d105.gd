extends "res://tests/_support/contract_test.gd"
## D-105: onde entram o Gosmento ("goo") e o Atordoador ("stunner").
## Misto: fases mais altas (fases 1 e 2 iguais a hoje); Range: entram tambem; Melee: nao;
## Survivor: entram ao longo do tempo pela curva. Composicao em dados
## (res://data/kiting_submodos.tres, phase_types), deterministica.
## Contrato: tests/CONTRATO_monstros_escudo.md.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RUN: String = "res://src/modes/kiting/kiting_run.gd"
const SUBMODES_DATA: String = "res://data/kiting_submodos.tres"
const SURVIVOR_DATA: String = "res://data/survivor.tres"
const GOO: String = "goo"
const STUNNER: String = "stunner"
const NEW_TYPES: PackedStringArray = ["goo", "stunner"]
const RANGED_TYPES: PackedStringArray = ["ranged", "goo", "stunner"]
const ALL_TYPES: PackedStringArray = ["melee", "ranged", "goo", "stunner"]
const CAP_NEW_SHARE_MIN: float = 0.1
const MAX_NON_MELEE_SHARE: float = 0.9


func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _types(p: int, sub: String) -> Array:
	var s: GDScript = need_script(RUN)
	if s == null:
		return []
	return Array(s.call(&"enemy_types_for_phase", p, sub))


func _data_types() -> Dictionary:
	if not ResourceLoader.exists(SUBMODES_DATA):
		fail_test("contrato: falta %s" % SUBMODES_DATA)
		return {}
	var d: Resource = load(SUBMODES_DATA)
	if not need_prop(d, "phase_types"):
		return {}
	return d.get("phase_types") as Dictionary


## Primeira fase em que `type` aparece (0 = nunca) e se aparece em todas dali ate a 5.
func _from_phase_on(sub: String, type: String) -> Array:
	var first: int = 0
	var all_after: bool = true
	for p: int in range(1, 6):
		var has: bool = _types(p, sub).has(type)
		if has and first == 0:
			first = p
		elif first > 0 and not has:
			all_after = false
	return [first, all_after]


func test_composicao_vem_dos_dados() -> void:
	var data: Dictionary = _data_types()
	if data.is_empty():
		return
	for sub: String in ["misto", "range"]:
		assert_true(data.has(sub), "phase_types tem '%s'" % sub)
		if not data.has(sub):
			continue
		var phases: Array = data[sub] as Array
		assert_eq(phases.size(), 5, "%s: 5 fases" % sub)
		for p: int in range(1, mini(phases.size(), 5) + 1):
			var want: Array = []
			for t: Variant in phases[p - 1] as Array:
				want.append(str(t))
			var got: Array = []
			for t: Variant in _types(p, sub):
				got.append(str(t))
			assert_eq(got, want, "%s fase %d = phase_types (dados)" % [sub, p])


func test_misto_fases_1_e_2_continuam_iguais() -> void:
	assert_eq(_types(1, "misto"), ["melee"], "fase 1 (guarda)")
	assert_eq(_types(2, "misto"), ["melee", "melee"], "fase 2 (guarda)")
	var s: GDScript = need_script(RUN)
	if s == null:
		return
	for p: int in range(1, 6):
		assert_eq(Array(s.call(&"enemy_types_for_phase", p)), _types(p, "misto"), "sem submodo = Misto (fase %d)" % p)


func test_misto_novos_tipos_entram_de_uma_fase_alta_em_diante() -> void:
	for p: int in range(1, 6):
		var t: Array = _types(p, "misto")
		assert_eq(t.size(), p, "fase %d tem %d inimigos (D-024)" % [p, p])
		for x: Variant in t:
			assert_has(Array(ALL_TYPES), str(x), "fase %d: tipo conhecido" % p)
		if p >= 3:
			assert_true(t.has("melee"), "fase %d: pelo menos um corpo a corpo" % p)
			assert_true(t.has("ranged"), "fase %d: pelo menos um atirador (D-030)" % p)
		assert_eq(_types(p, "misto"), t, "fase %d deterministica" % p)
	for nt: String in NEW_TYPES:
		var r: Array = _from_phase_on("misto", nt)
		assert_gte(int(r[0]), 3, "Misto: '%s' entra numa fase alta (>= 3), nunca nas fases 1-2" % nt)
		assert_true(int(r[0]) > 0 and bool(r[1]), "Misto: '%s' aparece da fase %d em diante" % [nt, r[0]])


func test_range_inclui_os_novos_tipos_e_sempre_um_atirador() -> void:
	assert_eq(_types(1, "range"), ["ranged"], "Range fase 1: um atirador (guarda)")
	for p: int in range(1, 6):
		var t: Array = _types(p, "range")
		assert_eq(t.size(), p, "Range fase %d: %d inimigos" % [p, p])
		assert_false(t.has("melee"), "Range fase %d: nenhum corpo a corpo" % p)
		assert_true(t.has("ranged"), "Range fase %d: pelo menos um atirador" % p)
		for x: Variant in t:
			assert_has(Array(RANGED_TYPES), str(x), "Range fase %d: so tipos de distancia" % p)
	for nt: String in NEW_TYPES:
		var r: Array = _from_phase_on("range", nt)
		assert_true(int(r[0]) >= 2 and bool(r[1]), "Range: '%s' aparece de uma fase (>= 2) em diante (%s)" % [nt, r])


func test_melee_continua_so_corpo_a_corpo() -> void:
	for p: int in range(1, 6):
		var t: Array = _types(p, "melee")
		assert_eq(t.size(), p)
		for x: Variant in t:
			assert_eq(str(x), "melee", "Melee fase %d: so corpo a corpo" % p)


func _mode_types(m: Node) -> Array:
	var out: Array = []
	for e: Variant in m.call(&"get_enemies") as Array:
		out.append(str((e as Object).get("enemy_type")))
	out.sort()
	return out


static func _sorted(a: Array) -> Array:
	var b: Array = a.duplicate()
	b.sort()
	return b


func test_modo_cria_os_novos_tipos_e_o_reinicio_tambem() -> void:
	for sub: String in ["misto", "range"]:
		var m: Node = spawn_mode(SCENE, {"elo": "prata", "phase": 5, "submode": sub, "enemies_passive": true, "pickups": false})
		if m == null:
			return
		m.set("auto_navigate", false)
		await _step(3)
		var want: Array = _sorted(_types(5, sub))
		assert_eq(_mode_types(m), want, "%s fase 5: o modo cria os tipos dos dados" % sub)
		for nt: String in NEW_TYPES:
			assert_true(_mode_types(m).has(nt), "%s fase 5 tem '%s'" % [sub, nt])
		(m.call(&"get_run") as Object).call(&"on_player_hit", "auto")
		await _step(3)
		assert_eq(_mode_types(m), want, "%s: o reinicio recria os mesmos tipos" % sub)
		m.queue_free()
		await _step(1)


# --- Survivor ---------------------------------------------------------------------

func _surv() -> Resource:
	if not ResourceLoader.exists(SURVIVOR_DATA):
		fail_test("contrato: falta %s" % SURVIVOR_DATA)
		return null
	var p: Resource = load(SURVIVOR_DATA)
	for f: String in ["times", "shooter_share", "goo_share", "stunner_share"]:
		if not need_prop(p, f):
			return null
	return p


func test_survivor_curva_dos_novos_tipos() -> void:
	var p: Resource = _surv()
	if p == null:
		return
	var times: PackedFloat32Array = p.get("times")
	var gs: PackedFloat32Array = PackedFloat32Array(p.get("goo_share"))
	var ss: PackedFloat32Array = PackedFloat32Array(p.get("stunner_share"))
	var sh: PackedFloat32Array = PackedFloat32Array(p.get("shooter_share"))
	assert_eq(gs.size(), times.size(), "goo_share do tamanho de times")
	assert_eq(ss.size(), times.size(), "stunner_share do tamanho de times")
	if gs.size() != times.size() or ss.size() != times.size() or times.is_empty():
		return
	assert_almost_eq(gs[0], 0.0, 1e-6, "no inicio nao ha Gosmento")
	assert_almost_eq(ss[0], 0.0, 1e-6, "no inicio nao ha Atordoador")
	for i: int in range(1, times.size()):
		assert_gte(gs[i], gs[i - 1] - 1e-6, "goo_share nao desce")
		assert_gte(ss[i], ss[i - 1] - 1e-6, "stunner_share nao desce")
	var last: int = times.size() - 1
	assert_gte(gs[last], CAP_NEW_SHARE_MIN, "no teto surgem Gosmentos")
	assert_gte(ss[last], CAP_NEW_SHARE_MIN, "no teto surgem Atordoadores")
	for i: int in times.size():
		assert_lte(sh[i] + gs[i] + ss[i], MAX_NON_MELEE_SHARE + 1e-5, "ainda surgem corpo a corpo (soma <= 0,9) em %.0f s" % times[i])
	var mid: float = 0.5 * (times[last - 1] + times[last]) if last >= 1 else 0.0
	var lv: Dictionary = p.call(&"at", mid) as Dictionary
	for k: String in ["goo_share", "stunner_share"]:
		assert_true(lv.has(k), "at(t) tem a chave %s" % k)
	if lv.has("goo_share") and last >= 1:
		assert_almost_eq(float(lv["goo_share"]), 0.5 * (gs[last - 1] + gs[last]), 1e-4, "at() interpola goo_share")


## Espera `n` surgimentos novos (no maximo `frames` quadros), anotando o tipo; mata cada um.
func _collect(m: Node, n: int, frames: int) -> Array[String]:
	var seen: Dictionary = {}
	for e: Variant in m.call(&"get_enemies") as Array:
		seen[(e as Object).get_instance_id()] = true
	var out: Array[String] = []
	var f: int = 0
	while out.size() < n and f < frames:
		await _step(1)
		f += 1
		for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
			var o: Object = e as Object
			if seen.has(o.get_instance_id()):
				continue
			seen[o.get_instance_id()] = true
			out.append(str(o.get("enemy_type")))
			o.call(&"take_damage", 1.0e6, true)
	return out


func test_survivor_comeca_sem_os_novos_tipos() -> void:
	var m: Node = spawn_mode(SCENE, {"elo": "ouro", "submode": "survivor", "enemies_passive": true, "pickups": false})
	if m == null:
		return
	m.set("auto_navigate", false)
	(m.call(&"get_player") as Object).call(&"grant_invulnerability", 1.0e6)
	var got: Array[String] = await _collect(m, 1, int(4.0 * Engine.physics_ticks_per_second))
	assert_eq(got.size(), 1, "o primeiro inimigo surge")
	for t: String in got:
		assert_false(NEW_TYPES.has(t), "no inicio do Survivor nao surge Gosmento nem Atordoador (%s)" % t)


func test_survivor_no_teto_surgem_os_novos_tipos_na_proporcao() -> void:
	var p: Resource = _surv()
	if p == null:
		return
	var m: Node = spawn_mode(SCENE, {"elo": "ouro", "submode": "survivor", "enemies_passive": true, "pickups": false})
	if m == null:
		return
	m.set("auto_navigate", false)
	await _step(1)
	(m.call(&"get_player") as Object).call(&"grant_invulnerability", 1.0e6)
	var times: PackedFloat32Array = p.get("times")
	(m.call(&"get_run") as Object).call(&"tick", times[times.size() - 1] + 10.0)
	var cap: Dictionary = p.call(&"at", times[times.size() - 1] + 10.0) as Dictionary
	var n: int = 14
	var frames: int = int(ceil(float(n + 1) * float(cap.get("spawn_interval_s", 1.0)) * Engine.physics_ticks_per_second)) + 120
	var got: Array[String] = await _collect(m, n, frames)
	assert_eq(got.size(), n, "%d surgimentos no teto" % n)
	for nt: String in NEW_TYPES:
		var c: int = got.count(nt)
		var share: float = float(cap.get(nt + "_share", 0.0))
		assert_gte(c, 1, "no teto surge '%s' (%s)" % [nt, got])
		assert_lte(c, int(ceil(share * n)) + 2, "'%s' na proporcao da curva (%d em %d, %.2f)" % [nt, c, n, share])
