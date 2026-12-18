extends "res://tests/_support/contract_test.gd"
## D-147: isolamento entre partidas do balanceamento. Uma partida do BalanceRunner (submodo,
## nivel, robo e semente fixos) tem de dar o MESMO resultado jogada primeiro no processo ou
## depois de outras partidas (outros niveis, submodos, sementes, robo perfeito que derruba os
## chefes). O teste de "mesma semente, mesmo resultado" das suites so compara partidas
## consecutivas iguais e nao pega estado que vaza de uma partida para a outra (autoload,
## static var, cache, RNG global). Nao fixa COMO isolar: so o resultado observavel.
## Contrato: tests/CONTRATO_isolamento_partidas_d147.md.

const KITING_SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"
const TYPICAL_ACCURACY: float = 0.9
const PERFECT_REACTION_MS: float = 0.0
const PERFECT_ACCURACY: float = 1.0
## Partidas-alvo (X): jogadas primeiro (processo limpo) e de novo depois das outras.
## [submodo, nivel, reacao_ms, precisao, semente]
const TARGETS: Array = [
	["misto", "dificil", 200.0, 0.9, 1],
	["melee", "medio", 300.0, 0.9, 2],
	["range", "expert", 140.0, 0.9, 3],
]
## Partidas no meio (estado que poderia vazar): outros niveis, submodos, sementes; a do robo
## perfeito no Expert derruba os 5 chefes.
const NOISE: Array = [
	["range", "facil", 400.0, 0.9, 3],
	["misto", "expert", 0.0, 1.0, 4],
	["survivor", "medio", 300.0, 0.9, 5],
	["melee", "dificil", 200.0, 0.9, 6],
	["misto", "facil", 400.0, 0.9, 7],
]
## Campos comparados (todos exatos: a simulacao e deterministica pela semente).
const SUMMARY_KEYS: PackedStringArray = ["won", "phase", "restarts", "hits", "seconds", "steps",
	"kills", "map_seed", "hp_final", "player_pos"]
const FILE_WALL_SECONDS_MAX: float = 120.0
## Semente do mundo das partidas de semente impar (BalanceRunner.map_seed_for).
const WORLD_CHECK_SEED: int = 1
const GLOBAL_SEEDS: PackedInt64Array = [12345, 987654321]

static var _wall_usec: int = 0
## Resumo da 1a vez de cada partida-alvo (o ultimo teste compara de novo, em outra funcao de
## teste: entre testes o GUT roda quadros do motor, com os autoloads processando).
static var _first: Array[Dictionary] = []

var _mode: Node = null
var _hp_final: float = -1.0
var _pos_final: Vector3 = Vector3.INF
var _first_step: Dictionary = {}
var _want_probe: bool = false


class FirstStepProbe:
	extends Node
	var on_step: Callable = Callable()

	func _physics_process(_delta: float) -> void:
		if on_step.is_valid():
			var c: Callable = on_step
			on_step = Callable()
			c.call()


func before_each() -> void:
	get_tree().node_added.connect(_on_node_added)


func after_each() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n.scene_file_path != KITING_SCENE:
		return
	_mode = n
	n.tree_exiting.connect(_on_mode_exiting.bind(n), CONNECT_ONE_SHOT)
	if _want_probe:
		n.ready.connect(_add_probe.bind(n), CONNECT_ONE_SHOT)


func _on_mode_exiting(m: Node) -> void:
	var p: Node = m.call(&"get_player") as Node
	if p != null and is_instance_valid(p):
		_hp_final = float(p.get(&"hp"))
		_pos_final = (p as Node3D).position


func _add_probe(m: Node) -> void:
	var probe: FirstStepProbe = FirstStepProbe.new()
	probe.name = "IsolamentoProbe"
	probe.on_step = _on_first_step.bind(m)
	m.add_child(probe)


## Estado observavel no primeiro passo de fisica da partida (depois do passo do modo).
func _on_first_step(m: Node) -> void:
	var run: KitingRun = m.call(&"get_run") as KitingRun
	var beat: BeatClock = MusicDirector.get_beat_clock()
	_first_step = {
		"elapsed": run.clock.elapsed,
		"music_match_time": MusicDirector.get_match_time(),
		"grid_time": MusicDirector.get_grid_time(),
		"playlist_active": MusicDirector.is_playlist_active(),
		"bpm": beat.bpm,
		"offset": beat.offset,
		"light_field_is_own": LightField.current() != null and LightField.current() == m.call(&"get_light_field"),
	}


func _match(spec: Array) -> Dictionary:
	_hp_final = -1.0
	_pos_final = Vector3.INF
	var runner: BalanceRunner = BalanceRunner.new()
	var t0: int = Time.get_ticks_usec()
	var r: Dictionary = runner.run_kiting(self, str(spec[1]), float(spec[2]), float(spec[3]), int(spec[4]), str(spec[0]))
	_wall_usec += Time.get_ticks_usec() - t0
	if r.is_empty():
		fail_test("contrato: run_kiting devolve o resultado da partida")
		return {}
	return {
		"won": bool(r.get("won", false)),
		"phase": int(r.get("phase", -1)),
		"restarts": int(r.get("restarts", -1)),
		"hits": int(r.get("hits", -1)),
		"seconds": "%.6f" % float(r.get("seconds", -1.0)),
		"steps": int(r.get("steps", -1)),
		"kills": int(r.get("kills", -1)),
		"map_seed": int(r.get("map_seed", -1)),
		"hp_final": "%.4f" % _hp_final,
		"player_pos": "(%.4f, %.4f, %.4f)" % [_pos_final.x, _pos_final.y, _pos_final.z],
	}


func _label(spec: Array) -> String:
	return "%s %s (%d ms, %.0f%%, semente %d)" % [spec[0], spec[1], int(spec[2]), float(spec[3]) * 100.0, int(spec[4])]


func _diff(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for k: String in SUMMARY_KEYS:
		if str(a.get(k)) != str(b.get(k)):
			out.append("%s: %s -> %s" % [k, str(a.get(k)), str(b.get(k))])
	return out


## O teste principal vem primeiro no arquivo: as partidas-alvo rodam antes de qualquer outra
## (processo limpo quando o arquivo roda sozinho, como no -Filter).
func test_partida_repetida_depois_de_outras_da_o_mesmo_resumo() -> void:
	seed(GLOBAL_SEEDS[0])
	var first: Array[Dictionary] = []
	for spec: Array in TARGETS:
		var s: Dictionary = _match(spec)
		if s.is_empty():
			return
		gut.p("isolamento 1a vez  %s: %s" % [_label(spec), s])
		first.append(s)
	_first = first
	for spec: Array in NOISE:
		var s: Dictionary = _match(spec)
		if s.is_empty():
			return
		gut.p("isolamento meio    %s: %s" % [_label(spec), s])
	# De tras para frente: a ordem das partidas-alvo tambem nao pode importar.
	for i: int in range(TARGETS.size() - 1, -1, -1):
		var spec: Array = TARGETS[i]
		var s: Dictionary = _match(spec)
		if s.is_empty():
			return
		gut.p("isolamento 2a vez  %s: %s" % [_label(spec), s])
		var d: PackedStringArray = _diff(first[i], s)
		assert_true(d.is_empty(), "%s: resumo mudou depois de %d outras partidas no mesmo processo: %s" % [
			_label(spec), NOISE.size(), "; ".join(d)])


## RNG global (randf/randi sem semente propria) e estado que muda entre funcoes de teste (o GUT
## roda quadros do motor entre elas): a partida-alvo, com outra semente do RNG global e em
## outra funcao de teste, da o mesmo resumo da 1a vez.
func test_partida_nao_depende_do_rng_global_nem_da_funcao_de_teste() -> void:
	if _first.is_empty():
		fail_test("contrato: o teste principal roda antes (resumo da 1a vez das partidas-alvo)")
		return
	var spec: Array = TARGETS[0]
	seed(GLOBAL_SEEDS[1])
	var s: Dictionary = _match(spec)
	if s.is_empty():
		return
	gut.p("isolamento rng %d  %s: %s" % [GLOBAL_SEEDS[1], _label(spec), s])
	var d: PackedStringArray = _diff(_first[0], s)
	assert_true(d.is_empty(), "%s: resumo mudou com a semente do RNG global (%d -> %d) e em outra funcao de teste: %s" % [
		_label(spec), GLOBAL_SEEDS[0], GLOBAL_SEEDS[1], "; ".join(d)])


## Suspeitos de estado global, no inicio de uma partida jogada DEPOIS de outra: o relogio de
## batida do MusicDirector comeca na grade sintetica no tempo da partida, a LightField atual e a
## da partida (nao a de uma anterior) e nenhuma fica instalada depois; o mundo do cache do
## gerador volta igual ao que era antes da partida.
func test_estado_global_reiniciado_no_inicio_de_cada_partida() -> void:
	var rules: SemanticMapRules = load(SemanticMapRules.KITING_PATH) as SemanticMapRules
	var library: TerrainLibrary = load(BalanceRunner.KITING_LIBRARY_PATH) as TerrainLibrary
	var map_seed: int = BalanceRunner.new().map_seed_for(WORLD_CHECK_SEED)
	var world_before: String = _world_digest(WorldGenerator.generate(rules, library, map_seed))
	var synth_bpm: float = MusicDirector.get_params().bpm
	_want_probe = true
	for spec: Array in [NOISE[1], TARGETS[1]]:
		_first_step = {}
		var s: Dictionary = _match(spec)
		if s.is_empty():
			_want_probe = false
			return
		var f: Dictionary = _first_step
		assert_false(f.is_empty(), "contrato: o runner passa a fisica dos nos sob o modo (sonda do 1o passo)")
		if f.is_empty():
			continue
		var t: float = float(f["elapsed"])
		assert_false(bool(f["playlist_active"]), "%s: simulacao sem playlist (grade sintetica)" % _label(spec))
		assert_almost_eq(float(f["bpm"]), synth_bpm, 0.0001, "%s: grade de ataque no bpm do sintetizador" % _label(spec))
		assert_almost_eq(float(f["offset"]), 0.0, 0.0001, "%s: grade sem deslocamento de faixa" % _label(spec))
		assert_almost_eq(float(f["music_match_time"]), t, 0.0001,
			"%s: MusicDirector segue o relogio da partida no 1o passo (%.4f vs %.4f)" % [_label(spec), float(f["music_match_time"]), t])
		assert_almost_eq(float(f["grid_time"]), t, 0.0001,
			"%s: tempo da grade no 1o passo = tempo da partida (%.4f vs %.4f), nada herdado da anterior" % [
				_label(spec), float(f["grid_time"]), t])
		assert_true(bool(f["light_field_is_own"]), "%s: LightField atual e a desta partida" % _label(spec))
		assert_null(LightField.current(), "%s: nenhuma LightField instalada depois da partida" % _label(spec))
	_want_probe = false
	var world_after: String = _world_digest(WorldGenerator.generate(rules, library, map_seed))
	assert_eq(world_after, world_before, "mundo %d do cache do gerador igual antes e depois das partidas" % map_seed)


## Resumo do mundo gerado: itens, obstaculos, travessias e consultas do mapa (andavel e
## caminhos de A*) num grade fixo de pontos.
func _world_digest(w: Dictionary) -> String:
	var parts: PackedStringArray = []
	parts.append("items=%d" % (w.get("items", []) as Array).size())
	parts.append("obstacles=%s" % str(w.get("obstacles", [])).hash())
	parts.append("crossings=%s" % str(w.get("crossings", [])).hash())
	parts.append("blockers=%s" % str(w.get("blockers", [])).hash())
	var map: TerrainMap = w.get("map") as TerrainMap
	if map == null:
		return ";".join(parts)
	var walk: PackedStringArray = []
	var path: PackedVector3Array = PackedVector3Array()
	var i: int = -60
	while i <= 60:
		var j: int = -60
		while j <= 60:
			walk.append("1" if map.is_walkable(float(i), float(j)) else "0")
			path.clear()
			var end: Vector3 = map.find_path(Vector3.ZERO, Vector3(float(i), 0.0, float(j)), path)
			walk.append("%.3f,%.3f:%d" % [end.x, end.z, path.size()])
			j += 20
		i += 20
	parts.append("map=%s" % ",".join(walk).hash())
	return ";".join(parts)


func test_orcamento_do_arquivo() -> void:
	var total: float = float(_wall_usec) / 1.0e6
	gut.p("isolamento: %.1f s reais de partidas" % total)
	assert_lt(total, FILE_WALL_SECONDS_MAX, "isolamento entre partidas: %.1f s (limite %.0f s)" % [total, FILE_WALL_SECONDS_MAX])
