extends "res://tests/_support/contract_test.gd"
## D-034: a v1 tem som (ataques, acertos, last hit, inicio/fim de fase).
## D-002: tocar som nao aloca nada (pool fixo de players, streams carregados uma vez).
## D-021: cada som tocado gera Log.event("sfx", <evento>) -- e isso que os testes verificam,
## porque no headless o driver de audio e dummy. Contrato completo: tests/CONTRATO_som.md.
## O autoload Sfx e acessado pelo no /root/Sfx (nao pelo identificador global), para que a falta
## dele falhe o teste com "contrato:" em vez de erro de parse.

const SFX_SCRIPT: String = "res://src/core/sfx.gd"
const SONS_DATA: String = "res://data/sons.tres"
const SONS_DIR: String = "res://assets/sons/"
const CREDITOS: String = "res://assets/sons/CREDITOS.md"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const FARM: String = "res://src/modes/farm/farm_mode.tscn"
const MAX_POOL: int = 32  ## teto de vozes simultaneas (D-002)
const EVENTS: PackedStringArray = [
	"player_attack", "player_hit", "last_hit",
	"phase_start", "phase_cleared", "match_end",
	"ability_q", "ability_e", "ability_r", "flash", "heal",
]


# --- apoio ------------------------------------------------------------------

func _sfx() -> Node:
	var setting: String = str(ProjectSettings.get_setting("autoload/Sfx", ""))
	if setting.trim_prefix("*") != SFX_SCRIPT:
		fail_test("contrato: falta o autoload Sfx = %s em project.godot (achei '%s')" % [SFX_SCRIPT, setting])
		return null
	var n: Node = get_tree().root.get_node_or_null(^"Sfx")
	if n == null:
		fail_test("contrato: autoload Sfx nao esta em /root/Sfx")
		return null
	for meth: String in ["play", "events", "stream_path", "pool_size"]:
		if not need_method(n, meth):
			return null
	return n


func _count(ev: String) -> int:
	return Log.find("sfx", ev).size()


func _players(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c: Node in root.find_children("*", "", true, false):
		if c is AudioStreamPlayer or c is AudioStreamPlayer3D:
			out.append(c)
	return out


func _subtree_size(root: Node) -> int:
	return root.find_children("*", "", true, false).size()


## Modo kiting com inimigos parados nas posicoes dadas; o buffer do log e limpo antes do _ready.
func _kiting(enemies: Array, extra: Dictionary = {}) -> Node:
	var cfg: Dictionary = {"elo": "ouro", "player_pos": [0, 0, 0], "enemies": enemies, "enemies_passive": true}
	cfg.merge(extra, true)
	Log.clear_buffer()
	var m: Node = spawn_mode(KITING, cfg)
	if m == null:
		return null
	if not need_method(m, "get_player") or not need_method(m, "get_enemies"):
		return null
	return m


func _enemies(m: Node) -> Array:
	return m.call(&"get_enemies") as Array


func _player(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


# --- unidade: mapa de eventos e pool ------------------------------------------

func test_sfx_e_autoload_com_api() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	need_prop(s, "POOL_SIZE")
	var evs: PackedStringArray = s.call(&"events") as PackedStringArray
	for ev: String in EVENTS:
		assert_true(evs.has(ev), "D-034: falta o evento de som '%s' no mapa do Sfx" % ev)


func test_sons_vivem_num_recurso_de_dados() -> void:
	assert_true(ResourceLoader.exists(SONS_DATA),
		"contrato: o mapa evento -> arquivo de som fica em %s (dados, nao numeros soltos)" % SONS_DATA)


func test_todo_evento_aponta_para_arquivo_de_som_existente() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var evs: PackedStringArray = s.call(&"events") as PackedStringArray
	assert_gt(evs.size(), 0, "mapa de sons vazio")
	for ev: String in evs:
		var path: String = str(s.call(&"stream_path", ev))
		assert_true(path.begins_with(SONS_DIR), "som de '%s' deveria estar em %s (achei '%s')" % [ev, SONS_DIR, path])
		if not ResourceLoader.exists(path):
			fail_test("som de '%s' aponta para arquivo inexistente: %s" % [ev, path])
			continue
		assert_true(load(path) is AudioStream, "%s deveria carregar como AudioStream" % path)


func test_evento_desconhecido_nao_tem_arquivo() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	assert_eq(str(s.call(&"stream_path", "evento_que_nao_existe")), "", "evento desconhecido nao tem som")


func test_todo_som_tem_credito_cc0_ou_gerado() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	if not FileAccess.file_exists(CREDITOS):
		fail_test("contrato: falta %s (origem e licenca de cada som: CC0 ou gerado pelo projeto)" % CREDITOS)
		return
	var text: String = FileAccess.get_file_as_string(CREDITOS)
	assert_true(text.contains("CC0"), "CREDITOS.md deveria declarar a licenca CC0")
	for ev: String in s.call(&"events") as PackedStringArray:
		var file: String = str(s.call(&"stream_path", ev)).get_file()
		if file != "":
			assert_true(text.contains(file), "CREDITOS.md nao cita o arquivo %s (evento '%s')" % [file, ev])


func test_play_loga_evento_sfx() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	Log.clear_buffer()
	s.call(&"play", "player_attack")
	s.call(&"play", "heal", Vector3(1, 0, 2))
	assert_eq(_count("player_attack"), 1, "D-021: play() deveria logar sfx/player_attack")
	assert_eq(_count("heal"), 1, "D-021: play(evento, posicao) deveria logar sfx/heal")


func test_play_com_posicao_usa_player_3d_na_posicao() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var pos: Vector3 = Vector3(3.0, 0.0, -2.0)
	var path: String = str(s.call(&"stream_path", "player_attack"))
	s.call(&"play", "player_attack", pos)
	var found: bool = false
	for p: Node in _players(s):
		var p3: AudioStreamPlayer3D = p as AudioStreamPlayer3D
		if p3 != null and p3.stream != null and p3.stream.resource_path == path \
				and p3.global_position.distance_to(pos) < 0.01:
			found = true
	assert_true(found, "play(evento, posicao) deveria usar um AudioStreamPlayer3D do pool na posicao, com o stream do evento")


func test_evento_desconhecido_e_ignorado_com_aviso() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var before: int = _subtree_size(s)
	Log.clear_buffer()
	s.call(&"play", "evento_que_nao_existe")
	assert_eq(_count("evento_que_nao_existe"), 0, "evento desconhecido nao toca nem loga como som")
	var warns: Array[Dictionary] = Log.find("sfx", "unknown_event")
	assert_eq(warns.size(), 1, "esperava um Log.warn('sfx', 'unknown_event', {event})")
	if warns.size() == 1:
		assert_eq(str(warns[0]["lvl"]), "warn")
		assert_eq(str((warns[0]["data"] as Dictionary).get("event", "")), "evento_que_nao_existe")
	assert_eq(_subtree_size(s), before, "evento desconhecido nao cria nos")


func test_pool_tem_tamanho_fixo_depois_de_100_plays() -> void:
	var s: Node = _sfx()
	if s == null:
		return
	var size: int = int(s.call(&"pool_size"))
	assert_gt(size, 0, "pool vazio")
	assert_lte(size, MAX_POOL, "D-002: pool de sons grande demais")
	if need_prop(s, "POOL_SIZE"):
		assert_eq(size, int(s.get("POOL_SIZE")), "pool_size() == POOL_SIZE")
	assert_eq(_players(s).size(), size, "o pool e feito de AudioStreamPlayer/AudioStreamPlayer3D filhos do Sfx")
	var nodes_before: int = _subtree_size(s)
	Log.clear_buffer()
	for i: int in 100:
		var ev: String = EVENTS[i % EVENTS.size()]
		if i % 2 == 0:
			s.call(&"play", ev)
		else:
			s.call(&"play", ev, Vector3(float(i % 7), 0.0, 1.0))
	await wait_physics_frames(2)
	assert_eq(int(s.call(&"pool_size")), size, "D-002: o pool nao pode crescer")
	assert_eq(_players(s).size(), size, "D-002: nenhum player novo por play()")
	assert_eq(_subtree_size(s), nodes_before, "D-002: play() nao aloca nos")
	var logged: int = 0
	for ev: String in EVENTS:
		logged += _count(ev)
	assert_eq(logged, 100, "cada play() loga um evento sfx, mesmo com o pool cheio (rouba a voz mais antiga)")


# --- integracao: eventos de jogo disparam o som ---------------------------------

func test_kiting_inicio_de_fase_toca_phase_start() -> void:
	var m: Node = _kiting([[5, 0, 0]])
	if m == null:
		return
	await wait_physics_frames(2)
	assert_eq(_count("phase_start"), 1, "D-034: inicio da fase 1 toca phase_start")


func test_kiting_fase_vencida_toca_phase_cleared_e_proxima_phase_start() -> void:
	var m: Node = _kiting([[5, 0, 0]])
	if m == null:
		return
	await wait_physics_frames(2)
	for e: Variant in _enemies(m):
		(e as Node).call(&"take_damage", 1.0e6, true)
	await wait_until(func() -> bool: return _count("phase_start") >= 2, 3.0)
	assert_eq(_count("phase_cleared"), 1, "D-034: limpar a fase toca phase_cleared")
	assert_eq(_count("phase_start"), 2, "D-034: a fase 2 comeca com phase_start")


func test_kiting_vencer_ultima_fase_toca_match_end() -> void:
	var m: Node = _kiting([[5, 0, 0]], {"phase": 5})
	if m == null:
		return
	await wait_physics_frames(2)
	for e: Variant in _enemies(m):
		(e as Node).call(&"take_damage", 1.0e6, true)
	await wait_until(func() -> bool: return _count("match_end") >= 1, 2.0)
	assert_eq(_count("match_end"), 1, "D-034: vencer a ultima fase toca match_end uma vez")


func test_ataque_do_jogador_toca_player_attack() -> void:
	var m: Node = _kiting([[2, 0, 0]])
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = _player(m)
	var e: Node3D = _enemies(m)[0] as Node3D
	e.set("max_hp", 1.0e6)
	e.set("hp", 1.0e6)
	assert_eq(_count("player_attack"), 0)
	p.call(&"command_attack", e)
	await wait_until(func() -> bool: return Log.find("combat", "player_attack_landed").size() >= 1, 3.0)
	await wait_physics_frames(1)
	assert_gte(Log.find("combat", "player_attack_landed").size(), 1, "pre-condicao: o ataque acertou")
	assert_eq(_count("player_attack"), Log.find("combat", "player_attack_landed").size(),
		"D-034: um player_attack por ataque que acerta")


func test_acerto_no_jogador_toca_player_hit() -> void:
	var m: Node = _kiting([[1.5, 0, 0]], {"enemies_passive": false})
	if m == null:
		return
	var run: Object = m.call(&"get_run") as Object
	await wait_until(func() -> bool: return int(run.get("hits_taken")) >= 1, 10.0)
	assert_gte(int(run.get("hits_taken")), 1, "pre-condicao: o jogador levou acerto")
	assert_eq(_count("player_hit"), Log.find("combat", "hit_taken").size(),
		"D-034: um player_hit por acerto recebido")
	assert_gte(_count("player_hit"), 1)


func test_habilidades_tocam_seus_sons() -> void:
	var m: Node = _kiting([[3, 0, 0]])
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = _player(m)
	var e: Node3D = _enemies(m)[0] as Node3D
	p.call(&"cast_r")
	await wait_physics_frames(1)
	assert_eq(_count("ability_r"), 1, "R toca ability_r")
	p.call(&"cast_q", p.global_position + Vector3(0, 0, 5))
	await wait_physics_frames(1)
	assert_eq(_count("ability_q"), 1, "Q toca ability_q")
	p.call(&"cast_e", e)
	await wait_physics_frames(1)
	assert_eq(_count("ability_e"), 1, "E toca ability_e")
	p.call(&"cast_heal")
	await wait_physics_frames(1)
	assert_eq(_count("heal"), 1, "Curar (F) toca heal")
	await wait_seconds(0.6)
	p.call(&"cast_flash", p.global_position + Vector3(-3, 0, 0))
	await wait_physics_frames(1)
	assert_eq(_count("flash"), 1, "Flash (D) toca flash")


func test_habilidade_em_recarga_nao_toca_som() -> void:
	var m: Node = _kiting([[-8, 0, -8]])
	if m == null:
		return
	await wait_physics_frames(2)
	var p: Node3D = _player(m)
	p.call(&"cast_heal")
	p.call(&"cast_heal")
	p.call(&"cast_r")
	p.call(&"cast_r")
	await wait_physics_frames(1)
	assert_eq(_count("heal"), 1, "Curar em recarga nao toca som")
	assert_eq(_count("ability_r"), 1, "R em recarga nao toca som")


func test_farm_last_hit_toca_last_hit() -> void:
	Log.clear_buffer()
	var m: Node = spawn_mode(FARM, {"elo": "bronze", "first_wave_delay": 0.0, "wave_damage_enabled": false})
	if m == null or not need_method(m, "get_minions"):
		return
	await wait_until(func() -> bool: return (m.call(&"get_minions") as Array).size() > 0, 3.0)
	var ms: Array = m.call(&"get_minions") as Array
	if ms.is_empty():
		fail_test("nenhuma wave apareceu")
		return
	var target: Node3D = ms[0] as Node3D
	target.set("hp", 1.0)
	_player(m).call(&"command_attack", target)
	await wait_until(func() -> bool: return Log.find("farm", "last_hit").size() >= 1, 6.0)
	await wait_physics_frames(1)
	assert_gte(Log.find("farm", "last_hit").size(), 1, "pre-condicao: last hit feito")
	assert_eq(_count("last_hit"), 1, "D-034: last hit (CS) toca last_hit")


func test_farm_minion_morto_por_aliado_nao_toca_last_hit() -> void:
	Log.clear_buffer()
	var m: Node = spawn_mode(FARM, {"elo": "bronze", "first_wave_delay": 0.0, "wave_damage_enabled": false})
	if m == null or not need_method(m, "get_minions"):
		return
	await wait_until(func() -> bool: return (m.call(&"get_minions") as Array).size() > 0, 3.0)
	var ms: Array = m.call(&"get_minions") as Array
	if ms.is_empty():
		fail_test("nenhuma wave apareceu")
		return
	(ms[0] as Node).call(&"take_damage", 1.0e6, false)
	await wait_physics_frames(3)
	assert_eq(_count("last_hit"), 0, "minion morto por outro nao e CS: sem som de last hit")


func test_farm_fim_da_partida_toca_match_end() -> void:
	Log.clear_buffer()
	var m: Node = spawn_mode(FARM, {"elo": "bronze", "first_wave_delay": 0.0, "wave_damage_enabled": false})
	if m == null or not need_method(m, "get_clock"):
		return
	await wait_physics_frames(2)
	var clock: Object = m.call(&"get_clock") as Object
	clock.call(&"tick", 1000.0)
	await wait_physics_frames(2)
	assert_eq(Log.find("match", "ended").size(), 1, "pre-condicao: partida terminou")
	assert_eq(_count("match_end"), 1, "D-034: fim da partida toca match_end uma vez")
