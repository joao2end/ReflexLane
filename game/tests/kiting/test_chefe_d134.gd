extends "res://tests/_support/contract_test.gd"
## D-134: chefe no final de cada fase (Misto, Range e Melee).
## Limpos os inimigos comuns da fase, entra um chefe (versao maior do tipo principal da fase,
## com mais vida e mais velocidade, numeros por elo em dados); a fase so termina quando ele cai.
## Ele surge fora da visao num ponto andavel e alcancavel (anel da D-115) e vem ate a heroina;
## barra de vida grande no topo com o nome e aviso "Chefe!". Acerto dele reinicia a fase
## inteira (D-023/D-037: os comuns voltam, o chefe sai). Em pool e pre-aquecido (D-002).
## Contrato: tests/CONTRATO_chefe_d134.md. O Survivor fica em tests/submodos/test_chefe_survivor_d134.gd,
## a fuga em tests/kiting/test_chefe_fuga_d134.gd e o balanceamento em
## tests/balanceamento/test_balanceamento_chefe.gd.

const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const RUN_SCRIPT: String = "res://src/modes/kiting/kiting_run.gd"
const SUBMODES_DATA: String = "res://data/kiting_submodos.tres"
const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const MAP_SEED: int = 1001
const ELO: String = "ouro"
const SUBS: PackedStringArray = ["misto", "range", "melee"]
const TYPES: PackedStringArray = ["melee", "ranged", "goo", "stunner"]
const MODE_METHODS: PackedStringArray = [
	"get_player", "get_enemies", "get_run", "get_params", "get_boss", "get_boss_bar", "get_boss_banner",
	"get_boss_pool", "get_kills", "get_fog", "get_terrain_map", "is_walkable",
]
const BOSS_FIELDS: PackedStringArray = ["boss_hp_mult", "boss_speed_mult", "boss_windup_mult"]
## Faixas da D-134 ("~5x a vida", "~1,25x de movimento", "ataque um pouco mais rapido").
const HP_MULT_MIN: float = 4.0
const HP_MULT_MAX: float = 6.0
const SPEED_MULT_MIN: float = 1.15
const SPEED_MULT_MAX: float = 1.35
const WINDUP_MULT_MIN: float = 0.7
const WINDUP_MULT_MAX: float = 0.95
const SCALE_MIN: float = 1.4
const SCALE_MAX: float = 2.2
## Tolerancia da altura medida do modelo (respiracao/animacao).
const SCALE_TOL: float = 0.15
## O aviso "Chefe!" fica na tela entre estes tempos.
const BANNER_MIN_S: float = 1.0
const BANNER_MAX_S: float = 4.0
const BANNER_TEXT: String = "Chefe!"
## A barra fica no topo da tela.
const BAR_TOP_FRACTION: float = 0.2
const RATIO_EPS: float = 0.02
## Folga (m) do ponto de surgimento.
const SPAWN_SLACK: float = 0.6
const REACH_SLACK: float = 1.0
const PER_FRAME_PREFIXES: PackedStringArray = [
	"_process", "_physics_process", "tick", "_tick", "update", "_update", "follow", "_follow",
	"advance", "_advance",
]
const FORBIDDEN: String = "\\.new\\(|\\.duplicate\\(|\\.instantiate\\(|(?<!pre)load\\(|\\bArray\\(|Packed\\w+Array\\(|\\.append\\(|\\.push_back\\(|\\.push_front\\(|\\.insert\\(|\\.resize\\(|=\\s*\\[\\s*\\]|=\\s*\\{\\s*\\}"


# --- apoio ----------------------------------------------------------------------

func _tps() -> float:
	return float(Engine.physics_ticks_per_second)


func _frames(seconds: float) -> int:
	return int(round(seconds * _tps()))


func _step(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Kiting com mapa fixo, sem itens; por padrao inimigos passivos. `cfg` sobrescreve.
func _mode(cfg: Dictionary = {}, api: bool = true) -> Node:
	var full: Dictionary = {"elo": ELO, "player_pos": [0, 0, 0], "map_seed": MAP_SEED, "pickups": false,
		"enemies_passive": true}
	full.merge(cfg, true)
	Log.clear_buffer()
	var m: Node = spawn_mode(SCENE, full)
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	var need: PackedStringArray = MODE_METHODS if api else PackedStringArray(["get_player", "get_enemies", "get_run"])
	for meth: String in need:
		if not need_method(m, meth):
			return null
	return m


func _run(m: Node) -> Object:
	return m.call(&"get_run") as Object


func _hero(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func _enemies(m: Node) -> Array:
	return m.call(&"get_enemies") as Array


func _params(m: Node) -> Object:
	return m.call(&"get_params") as Object


func _g(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _f(o: Object, prop: String) -> float:
	return float(o.get(prop))


## Mata os inimigos comuns vivos (nunca o chefe).
func _kill_regulars(m: Node) -> int:
	var n: int = 0
	for e: Variant in CHEFE.regulars(_enemies(m).duplicate()):
		var u: Node = e as Node
		if not bool(u.call(&"is_dead")):
			u.call(&"take_damage", 1.0e9, true)
			n += 1
	return n


## D-138: os inimigos de `list` fora da escolta do chefe (formation_role "escolta").
func _no_escort(list: Array) -> Array:
	var out: Array = []
	for e: Variant in list:
		if e is Object and "formation_role" in (e as Object) and str((e as Object).get("formation_role")) == "escolta":
			continue
		out.append(e)
	return out


func _boss_in_list(m: Node) -> Node3D:
	var b: Array = CHEFE.bosses(_enemies(m))
	return b[0] as Node3D if not b.is_empty() else null


func _logs(cat: String, ev: String) -> Array[Dictionary]:
	return Log.find(cat, ev)


func _sfx(ev: String) -> int:
	return Log.find("sfx", ev).size()


func _submodes_res() -> Resource:
	if not ResourceLoader.exists(SUBMODES_DATA):
		fail_test("contrato: falta %s" % SUBMODES_DATA)
		return null
	return load(SUBMODES_DATA)


## O tipo do chefe da fase `p` do submodo `sub` (KitingRun.boss_type_for_phase).
func _boss_type(p: int, sub: String) -> String:
	var r: Object = KitingRun.new(ELO, 1, 300.0, sub)
	if not need_method(r, "boss_type_for_phase"):
		return ""
	return str(r.call(&"boss_type_for_phase", p, sub))


## Altura global (m) das malhas do modelo ("Model") da unidade.
func _model_height(u: Node) -> float:
	var model: Node = u.find_child("Model", true, false)
	if model == null:
		return 0.0
	var box: AABB = AABB()
	var first: bool = true
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box.size.y


func _has_geometry(n: Node) -> bool:
	if n is GeometryInstance3D:
		return true
	for c: Node in n.get_children():
		if _has_geometry(c):
			return true
	return false


## Uma descendente Range (ProgressBar/TextureProgressBar) do controle; null se nao houver.
func _range_in(c: Node) -> Range:
	if c is Range:
		return c as Range
	for n: Node in c.find_children("*", "Range", true, false):
		return n as Range
	return null


## Texto de todos os Label/RichTextLabel do controle (ele incluso).
func _texts(c: Node) -> String:
	var out: PackedStringArray = PackedStringArray()
	var nodes: Array[Node] = [c]
	nodes.append_array(c.find_children("*", "", true, false))
	for n: Node in nodes:
		if n is Label:
			out.append((n as Label).text)
		elif n is RichTextLabel:
			out.append((n as RichTextLabel).get_parsed_text())
	return " | ".join(out)


func _shown(c: Variant) -> bool:
	return c is CanvasItem and is_instance_valid(c) and (c as CanvasItem).is_visible_in_tree()


## Fase com os comuns mortos e o chefe em campo. Devolve o chefe (ou null, falhando).
func _call_boss(m: Node) -> Node3D:
	await _step(3)
	_kill_regulars(m)
	var b: Node3D = _boss_in_list(m)
	if b == null:
		await _step(2)
		b = _boss_in_list(m)
	if b == null:
		fail_test("D-134: limpos os inimigos comuns, nenhum chefe (meta 'chefe') entrou em get_enemies()")
	return b


# === dados ======================================================================

func test_dados_do_chefe_por_elo_nas_faixas_da_d134() -> void:
	for sub: String in SUBS:
		for elo: String in Rules.ELOS:
			var p: Object = KitingSubmodes.params(elo, sub)
			if p == null:
				fail_test("sem parametros para %s/%s" % [elo, sub])
				return
			for f: String in BOSS_FIELDS:
				if not need_prop(p, f):
					return
			assert_between(_f(p, "boss_hp_mult"), HP_MULT_MIN, HP_MULT_MAX, "%s/%s: vida do chefe ~5x" % [sub, elo])
			assert_between(_f(p, "boss_speed_mult"), SPEED_MULT_MIN, SPEED_MULT_MAX, "%s/%s: movimento ~1,25x" % [sub, elo])
			assert_between(_f(p, "boss_windup_mult"), WINDUP_MULT_MIN, WINDUP_MULT_MAX,
				"%s/%s: ataque um pouco mais rapido (telegrafia menor)" % [sub, elo])


func test_chefe_nunca_fica_mais_facil_subindo_de_elo() -> void:
	for sub: String in SUBS:
		var prev: Object = null
		var prev_elo: String = ""
		for elo: String in Rules.ELOS:
			var p: Object = KitingSubmodes.params(elo, sub)
			if p == null or not need_prop(p, "boss_hp_mult") or not need_prop(p, "boss_speed_mult") or not need_prop(p, "boss_windup_mult"):
				return
			if prev != null:
				assert_gte(_f(p, "boss_hp_mult"), _f(prev, "boss_hp_mult") - 1e-5, "%s: vida do chefe cai de %s para %s" % [sub, prev_elo, elo])
				assert_gte(_f(p, "boss_speed_mult"), _f(prev, "boss_speed_mult") - 1e-5, "%s: velocidade do chefe cai de %s para %s" % [sub, prev_elo, elo])
				assert_lte(_f(p, "boss_windup_mult"), _f(prev, "boss_windup_mult") + 1e-5, "%s: telegrafia do chefe sobe de %s para %s" % [sub, prev_elo, elo])
			prev = p
			prev_elo = elo


func test_tipo_escala_e_nome_do_chefe_em_dados() -> void:
	var res: Resource = _submodes_res()
	if res == null:
		return
	for f: String in ["boss_types", "boss_scale", "boss_names"]:
		if not need_prop(res, f):
			return
	var table: Dictionary = res.get("boss_types") as Dictionary
	var names: Dictionary = res.get("boss_names") as Dictionary
	assert_between(float(res.get("boss_scale")), SCALE_MIN, SCALE_MAX, "D-134: escala maior do chefe")
	for sub: String in SUBS:
		assert_true(table.has(sub), "boss_types tem o submodo %s" % sub)
		if not table.has(sub):
			continue
		var list: Array = table[sub] as Array
		assert_eq(list.size(), KitingRun.LAST_PHASE, "%s: um chefe por fase" % sub)
		for i: int in mini(list.size(), KitingRun.LAST_PHASE):
			var p: int = i + 1
			var t: String = str(list[i])
			assert_true(KitingRun.enemy_types_for_phase(p, sub).has(t),
				"%s fase %d: o chefe ('%s') e versao de um tipo da fase %s" % [sub, p, t, KitingRun.enemy_types_for_phase(p, sub)])
			if sub == "melee":
				assert_eq(t, "melee", "Melee: chefe corpo a corpo")
			if sub == "range":
				assert_ne(t, "melee", "Range: chefe de distancia")
			assert_eq(_boss_type(p, sub), t, "KitingRun.boss_type_for_phase(%d, %s) le os dados" % [p, sub])
			assert_true(names.has(t) and str(names[t]).strip_edges() != "", "nome na tela do chefe '%s'" % t)
	assert_eq(_boss_type(1, "misto"), "melee", "Misto fase 1 so tem corpo a corpo: chefe corpo a corpo")


# === API e pool ===================================================================

func test_api_do_chefe_e_pool_montado_antes_do_primeiro_quadro() -> void:
	var m: Node = _mode()
	if m == null:
		return
	# Antes de qualquer quadro (logo depois do add_child): pool pronto, sem chefe em campo.
	var pool: Array = m.call(&"get_boss_pool") as Array
	assert_gt(pool.size(), 0, "D-002: os chefes sao criados ao carregar a partida (pool)")
	var res: Resource = _submodes_res()
	var wanted: Dictionary = {}
	if res != null and need_prop(res, "boss_types"):
		for t: Variant in ((res.get("boss_types") as Dictionary).get("misto", []) as Array):
			wanted[str(t)] = true
	var have: Dictionary = {}
	for b: Variant in pool:
		assert_true(b is KitingEnemy, "chefe do pool e um KitingEnemy")
		assert_true(CHEFE.is_boss(b), "chefe do pool tem a meta 'chefe'")
		if b is Node:
			assert_false((b as Node).is_inside_tree(), "chefe do pool fica fora da arvore ate surgir")
			have[str((b as Object).get("enemy_type"))] = true
	for t: String in wanted:
		assert_true(have.has(t), "pool tem um chefe do tipo '%s' (usado no Misto)" % t)
	assert_null(m.call(&"get_boss"), "sem chefe no comeco da fase")
	for s: String in ["boss_spawned", "boss_defeated"]:
		assert_true(m.has_signal(s), "contrato: sinal %s do modo" % s)
	await _step(2)
	assert_false(_shown(m.call(&"get_boss_bar")), "barra do chefe escondida sem chefe")
	assert_false(_shown(m.call(&"get_boss_banner")), "aviso escondido sem chefe")
	for e: Variant in _enemies(m):
		assert_false(CHEFE.is_boss(e), "inimigo comum sem a meta 'chefe'")


# === fim da fase ==================================================================

func test_limpar_os_comuns_chama_o_chefe_e_nao_termina_a_fase() -> void:
	for sub: String in SUBS:
		var m: Node = _mode({"submode": sub})
		if m == null:
			return
		var run: Object = _run(m)
		var spawned: Array = []
		if m.has_signal(&"boss_spawned"):
			m.connect(&"boss_spawned", func(b: Node3D) -> void: spawned.append(b))
		await _step(3)
		var holder: Node = (_enemies(m)[0] as Node).get_parent() if not _enemies(m).is_empty() else null
		Log.clear_buffer()
		_kill_regulars(m)
		# No mesmo instante: a fase continua e o chefe entra.
		assert_eq(int(run.get("phase")), 1, "%s: limpar os comuns nao termina a fase" % sub)
		assert_eq(str(run.get("state")), "running")
		if need_method(run, "is_boss_stage"):
			assert_true(bool(run.call(&"is_boss_stage")), "%s: KitingRun entra na etapa do chefe" % sub)
		var b: Node3D = _boss_in_list(m)
		assert_not_null(b, "%s: o chefe entra em get_enemies() no mesmo instante" % sub)
		if b == null:
			m.queue_free()
			await _step(1)
			continue
		# D-138: o chefe entra com a escolta (formation_role "escolta"); fora ela, so o chefe.
		assert_eq(_no_escort(_enemies(m)).size(), 1, "%s: so o chefe (e a escolta, D-138) em campo" % sub)
		assert_same(m.call(&"get_boss"), b, "%s: get_boss() devolve o chefe" % sub)
		if holder != null:
			assert_same(b.get_parent(), holder, "%s: o chefe fica no mesmo conteiner dos inimigos" % sub)
		assert_eq(spawned.size(), 1, "%s: sinal boss_spawned uma vez" % sub)
		var logs: Array[Dictionary] = _logs("boss", "spawn")
		assert_eq(logs.size(), 1, "%s: log boss/spawn" % sub)
		if logs.size() == 1:
			var d: Dictionary = logs[0]["data"] as Dictionary
			for k: String in ["phase", "type", "submode", "x", "z", "hp"]:
				assert_true(d.has(k), "%s: boss/spawn tem '%s'" % [sub, k])
			assert_eq(int(d.get("phase", 0)), 1)
			assert_eq(str(d.get("type", "")), str(b.get("enemy_type")))
			assert_eq(str(d.get("submode", "")), sub)
		assert_eq(_sfx("phase_cleared"), 0, "%s: phase_cleared so quando o chefe cai" % sub)
		# Passada a pausa entre fases, nada de fase nova: so o chefe.
		await _step(_frames(1.5))
		assert_eq(int(run.get("phase")), 1, "%s: a fase 2 nao comeca com o chefe vivo" % sub)
		assert_eq(_no_escort(_enemies(m)).size(), 1, "%s: nenhum inimigo comum novo enquanto o chefe vive" % sub)
		m.queue_free()
		await _step(1)


func test_chefe_derrotado_termina_a_fase() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var run: Object = _run(m)
	var defeated: Array = []
	if m.has_signal(&"boss_defeated"):
		m.connect(&"boss_defeated", func(b: Node3D) -> void: defeated.append(b))
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	var kills0: int = int(m.call(&"get_kills"))
	Log.clear_buffer()
	b.call(&"take_damage", 1.0e9, true)
	assert_eq(int(m.call(&"get_kills")), kills0 + 1, "o chefe morto pela heroina e um abate")
	assert_eq(defeated.size(), 1, "sinal boss_defeated")
	var logs: Array[Dictionary] = _logs("boss", "defeated")
	assert_eq(logs.size(), 1, "log boss/defeated")
	if logs.size() == 1:
		var d: Dictionary = logs[0]["data"] as Dictionary
		for k: String in ["phase", "type", "submode", "by_player"]:
			assert_true(d.has(k), "boss/defeated tem '%s'" % k)
	assert_eq(int(run.get("phase")), 2, "o chefe caiu: a fase 1 acabou")
	if need_method(run, "is_boss_stage"):
		assert_false(bool(run.call(&"is_boss_stage")))
	assert_null(m.call(&"get_boss"), "sem chefe depois da morte")
	assert_eq(_sfx("phase_cleared"), 1, "D-034: phase_cleared quando o chefe cai")
	await wait_until(func() -> bool: return CHEFE.regulars(_enemies(m)).size() == 2, 3.0)
	assert_eq(CHEFE.regulars(_enemies(m)).size(), 2, "a fase 2 comeca com 2 inimigos comuns")
	assert_eq(CHEFE.bosses(_enemies(m)).size(), 0, "sem chefe no comeco da fase 2")
	assert_false(_shown(m.call(&"get_boss_bar")), "barra some com o chefe morto")


func test_ultima_fase_so_vence_com_o_chefe() -> void:
	var m: Node = _mode({"phase": 5})
	if m == null:
		return
	var run: Object = _run(m)
	var b: Node3D = await _call_boss(m)
	assert_eq(str(run.get("state")), "running", "fase 5 sem o chefe derrotado: a partida continua")
	assert_true((m.call(&"get_result") as Dictionary).is_empty(), "sem resultado antes do chefe cair")
	if b == null:
		return
	b.call(&"take_damage", 1.0e9, true)
	await _step(3)
	assert_eq(str(run.get("state")), "won", "o chefe da fase 5 caiu: venceu")
	var r: Dictionary = m.call(&"get_result") as Dictionary
	assert_eq(int(r.get("phases_cleared", -1)), 5)


# === o chefe ======================================================================

func test_chefe_e_versao_maior_do_tipo_principal() -> void:
	var res: Resource = _submodes_res()
	if res == null or not need_prop(res, "boss_scale") or not need_prop(res, "boss_names"):
		return
	var scale: float = float(res.get("boss_scale"))
	var names: Dictionary = res.get("boss_names") as Dictionary
	for sub: String in SUBS:
		for phase: int in [1, 5]:
			var m: Node = _mode({"submode": sub, "phase": phase})
			if m == null:
				return
			await _step(3)
			var want: String = _boss_type(phase, sub)
			var ref_h: float = 0.0
			for e: Variant in _enemies(m):
				if str((e as Object).get("enemy_type")) == want:
					ref_h = _model_height(e as Node)
					break
			var b: Node3D = await _call_boss(m)
			if b == null:
				return
			var what: String = "%s fase %d" % [sub, phase]
			var p: Object = _params(m)
			if not need_prop(p, "boss_hp_mult") or not need_prop(b, "boss_name"):
				return
			assert_eq(str(b.get("enemy_type")), want, "%s: tipo do chefe = dados" % what)
			assert_true(b is KitingEnemy, "%s: chefe e um KitingEnemy" % what)
			assert_almost_eq(num(b, "max_hp"), _f(p, "enemy_max_hp") * _f(p, "boss_hp_mult"), 0.5, "%s: vida = enemy_max_hp x boss_hp_mult" % what)
			assert_almost_eq(num(b, "hp"), num(b, "max_hp"), 0.5, "%s: surge com vida cheia" % what)
			assert_almost_eq(num(b, "move_speed"), _f(p, "enemy_move_speed") * _f(p, "boss_speed_mult"), 0.02,
				"%s: movimento = enemy_move_speed x boss_speed_mult" % what)
			var wm: float = _f(p, "boss_windup_mult")
			match want:
				"melee":
					assert_almost_eq(num(b, "attack_windup"), _f(p, "enemy_attack_windup") * wm, 0.005, "%s: golpe mais rapido" % what)
				"ranged":
					assert_almost_eq(num(b, "windup"), _f(p, "ranged_windup") * wm, 0.005, "%s: telegrafia menor" % what)
				"goo":
					assert_almost_eq(num(b, "windup"), _f(p, "goo_windup") * wm, 0.005, "%s: telegrafia menor" % what)
				"stunner":
					assert_almost_eq(num(b, "windup"), _f(p, "stun_windup") * wm, 0.005, "%s: telegrafia menor" % what)
			assert_true(CHEFE.is_boss(b), "%s: meta 'chefe'" % what)
			assert_eq(str(b.get("boss_name")), str(names.get(want, "")), "%s: nome do chefe vem dos dados" % what)
			assert_true(bool(b.get("passive")), "%s: enemies_passive vale para o chefe" % what)
			var mark: Node3D = b.get_node_or_null("ChefeMarca") as Node3D
			assert_not_null(mark, "%s: marca visual propria (filho ChefeMarca)" % what)
			if mark != null:
				assert_true(mark.visible and _has_geometry(mark), "%s: ChefeMarca com geometria" % what)
			if ref_h > 0.0:
				var ratio: float = _model_height(b) / ref_h
				assert_between(ratio, scale * (1.0 - SCALE_TOL), scale * (1.0 + SCALE_TOL),
					"%s: chefe %.2fx maior que o comum (boss_scale %.2f)" % [what, ratio, scale])
			else:
				fail_test("%s: sem inimigo comum do tipo '%s' para comparar a escala" % [what, want])
			m.queue_free()
			await _step(1)


func test_chefe_surge_fora_da_visao_em_ponto_andavel_e_alcancavel() -> void:
	for sub: String in ["misto", "range"]:
		var m: Node = _mode({"submode": sub})
		if m == null:
			return
		var b: Node3D = await _call_boss(m)
		if b == null:
			return
		var hero: Vector3 = _hero(m).global_position
		var vision: float = float((m.call(&"get_fog") as Object).get("vision_radius"))
		var ring: Vector2 = KitingWorldParams.get_default().spawn_ring
		var pos: Vector3 = b.global_position
		var d: float = _g(pos, hero)
		assert_gt(d, vision - 0.05, "%s: o chefe surge fora da visao (%.1f m > %.1f m)" % [sub, d, vision])
		assert_lte(d, vision + ring.y + SPAWN_SLACK, "%s: no anel de surgimento da D-115 (%.1f m)" % [sub, d])
		assert_true(bool(m.call(&"is_walkable", pos.x, pos.z)), "%s: ponto andavel %s" % [sub, pos])
		var map: TerrainMap = m.call(&"get_terrain_map") as TerrainMap
		if map != null:
			var pts: PackedVector3Array = PackedVector3Array()
			var goal: Vector3 = map.find_path(pos, hero, pts)
			assert_lte(_g(goal, hero), REACH_SLACK, "%s: a heroina e alcancavel a pe a partir do chefe" % sub)
		m.queue_free()
		await _step(1)


func test_chefe_vem_ate_a_heroina() -> void:
	var m: Node = _mode({"enemies_passive": false})
	if m == null:
		return
	_hero(m).call(&"grant_invulnerability", 1.0e6)
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	var d0: float = _g(b.global_position, _hero(m).global_position)
	await _step(_frames(2.0))
	var d1: float = _g(b.global_position, _hero(m).global_position)
	assert_lt(d1, d0 - 1.5, "o chefe anda ate a heroina (%.1f -> %.1f m)" % [d0, d1])


# === acerto do chefe ==============================================================

func test_acerto_do_chefe_reinicia_a_fase_inteira_e_o_chefe_volta_do_pool() -> void:
	var m: Node = _mode({"phase": 2, "enemies_passive": false})
	if m == null:
		return
	var run: Object = _run(m)
	var hero: Node3D = _hero(m)
	var start: Vector3 = hero.global_position
	await _step(2)
	var types0: Array = []
	for e: Variant in _enemies(m):
		types0.append(str((e as Object).get("enemy_type")))
	types0.sort()
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	# Leva o chefe para perto dela: o golpe/tiro dele sai logo.
	b.global_position = hero.global_position + Vector3(1.5, 0.0, 0.0)
	Log.clear_buffer()
	await wait_until(func() -> bool: return int(run.get("hits_taken")) >= 1, 6.0)
	assert_eq(int(run.get("hits_taken")), 1, "o chefe acerta a heroina parada")
	var hits: Array[Dictionary] = _logs("combat", "hit_taken")
	if not hits.is_empty():
		assert_eq(str((hits[0]["data"] as Dictionary).get("by", "")), str(b.name), "o acerto veio do chefe")
	await _step(2)
	assert_eq(int(run.get("phase")), 2, "D-023: a mesma fase")
	assert_eq(int(run.get("phase_restarts")), 1, "acerto do chefe reinicia a fase")
	assert_eq(_logs("kiting", "phase_restarted").size(), 1)
	if need_method(run, "is_boss_stage"):
		assert_false(bool(run.call(&"is_boss_stage")), "o reinicio sai da etapa do chefe")
	assert_null(m.call(&"get_boss"), "o reinicio tira o chefe")
	assert_eq(CHEFE.bosses(_enemies(m)).size(), 0, "sem chefe em get_enemies() depois do reinicio")
	assert_false(b.is_inside_tree(), "o chefe sai de campo (volta ao pool)")
	var types1: Array = []
	for e: Variant in _enemies(m):
		types1.append(str((e as Object).get("enemy_type")))
	types1.sort()
	assert_eq(types1, types0, "D-037: a fase inteira recomeca (os inimigos comuns voltam)")
	assert_lt(_g(hero.global_position, start), 0.5, "D-037: a heroina volta ao inicio da fase")
	assert_false(_shown(m.call(&"get_boss_bar")), "barra do chefe some no reinicio")
	assert_false(_shown(m.call(&"get_boss_banner")), "aviso some no reinicio")
	# Limpa de novo: o mesmo chefe volta (pool, sem criar outro).
	await wait_until(func() -> bool: return not bool(hero.call(&"is_invulnerable")), 3.0)
	_kill_regulars(m)
	var b2: Node3D = _boss_in_list(m)
	assert_not_null(b2, "limpando de novo, o chefe volta")
	assert_same(b2, b, "D-002: o mesmo chefe do pool (nenhum no novo)")
	if b2 != null:
		assert_almost_eq(num(b2, "hp"), num(b2, "max_hp"), 0.5, "volta com vida cheia")


func test_chefe_que_surge_vem_do_pool_pre_montado() -> void:
	var m: Node = _mode({"submode": "misto"})
	if m == null:
		return
	var pool: Array = (m.call(&"get_boss_pool") as Array).duplicate()
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	var found: bool = false
	for x: Variant in pool:
		if is_same(x, b):
			found = true
	assert_true(found, "D-002: o chefe que surge e um dos chefes montados ao carregar")
	b.call(&"take_damage", 1.0e9, true)
	await CHEFE.clear_phase(get_tree(), m, 1)
	await wait_until(func() -> bool: return CHEFE.regulars(_enemies(m)).size() == 2, 3.0)
	var b2: Node3D = await _call_boss(m)
	if b2 == null:
		return
	found = false
	for x: Variant in pool:
		if is_same(x, b2):
			found = true
	assert_true(found, "D-002: o chefe da fase 2 tambem vem do pool (nenhum KitingEnemy novo)")


# === HUD ===========================================================================

func test_barra_do_chefe_no_topo_com_nome_e_vida() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	await _step(2)
	var bar: Control = m.call(&"get_boss_bar") as Control
	assert_not_null(bar, "contrato: get_boss_bar() devolve um Control")
	if bar == null:
		return
	assert_true(bar.is_visible_in_tree(), "barra do chefe visivel com o chefe em campo")
	var vp: Rect2 = bar.get_viewport_rect()
	var r: Rect2 = bar.get_global_rect()
	assert_lt(r.position.y, vp.size.y * BAR_TOP_FRACTION, "barra no topo da tela")
	assert_between(r.get_center().x, vp.size.x * 0.25, vp.size.x * 0.75, "barra centralizada")
	assert_gt(r.size.x, vp.size.x * 0.25, "barra grande (mais de 1/4 da largura)")
	if need_prop(b, "boss_name"):
		var nm: String = str(b.get("boss_name"))
		assert_ne(nm.strip_edges(), "", "o chefe tem nome")
		assert_true(_texts(bar).contains(nm), "barra mostra o nome do chefe ('%s' em '%s')" % [nm, _texts(bar)])
	var rg: Range = _range_in(bar)
	assert_not_null(rg, "barra tem um Range (ProgressBar/TextureProgressBar)")
	if rg == null:
		return
	var ratio: Callable = func() -> float: return (rg.value - rg.min_value) / maxf(rg.max_value - rg.min_value, 1e-6)
	assert_almost_eq(float(ratio.call()), 1.0, RATIO_EPS, "comeca cheia")
	b.call(&"take_damage", num(b, "max_hp") * 0.4, true)
	await _step(2)
	assert_almost_eq(float(ratio.call()), 0.6, RATIO_EPS, "barra = hp / max_hp do chefe")
	b.call(&"take_damage", 1.0e9, true)
	await _step(3)
	assert_false(bar.is_visible_in_tree(), "barra some quando o chefe cai")


func test_aviso_chefe_ao_surgir() -> void:
	var m: Node = _mode()
	if m == null:
		return
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	await _step(2)
	var banner: Control = m.call(&"get_boss_banner") as Control
	assert_not_null(banner, "contrato: get_boss_banner() devolve um Control")
	if banner == null:
		return
	assert_true(banner.is_visible_in_tree(), "aviso visivel quando o chefe surge")
	assert_true(_texts(banner).contains(BANNER_TEXT), "aviso diz '%s' (veio '%s')" % [BANNER_TEXT, _texts(banner)])
	var f: int = 2
	while banner.is_visible_in_tree() and f < _frames(BANNER_MAX_S) + 10:
		await _step(1)
		f += 1
	var secs: float = float(f) / _tps()
	assert_between(secs, BANNER_MIN_S, BANNER_MAX_S, "o aviso fica %.1f s na tela" % secs)


# === performance ===================================================================

## Funcoes de `source`: nome -> corpo.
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


## D-002: o chefe, a barra e o aviso nao alocam por quadro (funcoes _process*/tick*/update*...).
func test_chefe_barra_e_aviso_nao_alocam_por_quadro() -> void:
	var m: Node = _mode({"enemies_passive": false})
	if m == null:
		return
	_hero(m).call(&"grant_invulnerability", 1.0e6)
	var b: Node3D = await _call_boss(m)
	if b == null:
		return
	await _step(2)
	var scripts: Dictionary = {}
	for n: Variant in [b, m.call(&"get_boss_bar"), m.call(&"get_boss_banner")]:
		if n is Object and is_instance_valid(n):
			var s: GDScript = (n as Object).get_script() as GDScript
			while s != null:
				if not s.resource_path.begins_with("res://addons/"):
					scripts[s] = s.resource_path
				s = s.get_base_script()
	var bad: RegEx = RegEx.create_from_string(FORBIDDEN)
	var problems: PackedStringArray = PackedStringArray()
	for s: GDScript in scripts:
		var funcs: Dictionary = _functions(s.source_code)
		for fname: String in funcs:
			if not _per_frame(fname):
				continue
			for hit: RegExMatch in bad.search_all(str(funcs[fname])):
				problems.append("%s: %s() aloca por quadro: '%s'" % [scripts[s], fname, hit.get_string()])
	assert_eq(problems.size(), 0, "alocacao por quadro no chefe/HUD do chefe:\n  %s" % "\n  ".join(problems))
	# Dinamico: com o chefe andando e a barra atualizando, nenhum no novo no modo.
	var count0: int = m.find_children("*", "", true, false).size()
	for i: int in 30:
		b.call(&"take_damage", 1.0, true)
		await _step(1)
	assert_eq(m.find_children("*", "", true, false).size(), count0, "nenhum no criado por quadro com o chefe em campo")
