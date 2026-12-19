extends Node
## D-160: engasgo no primeiro uso e na entrada da partida, MEDIDO RENDERIZANDO. NAO e teste GUT (o
## headless nao compila pipeline de GPU): roda em tempo real na area de trabalho invisivel (D-022) pelo
## perf.ps1 (o shot.ps1 grava um PNG por quadro e nao cabe no limite de 300 s do Invoke-Hidden):
##   .\scripts\perf.ps1 -Name d160_engasgo -Scene res://tests/perf/engasgo_d160.tscn -Seconds 280
## Com o PerfProbe ativo, esta cena desliga a sonda e grava ela mesma o relatorio do perf.ps1
## (out/perf/d160_engasgo.json) so com os quadros JOGAVEIS, para o perf.ps1 comparar com o orcamento.
## O veredito da D-160 fica em out/d160/engasgo.json (regravado com "parcial": true a cada partida).
## Contrato: tests/CONTRATO_engasgo_d160.md.
##
## Partidas reais do Kiting pelo caminho do jogo (Flow.build_mode -> Flow.go_to -> tela de carregamento ->
## partida), uma por armadura (D-116/D-159): a primeira e a partida de REFERENCIA de 60 s; as outras,
## 14 s cada. As 7 armas (D-126) sao distribuidas 3 por partida. Cada partida usa, em sequencia: ordem de
## mover/atacar com o marcador do clique (D-155), dano recebido (tremor + vinheta, D-148), ataque basico com
## flash e hit-stop (D-143), Q, W, E, R, D, F, troca de arma, abates com orbes de XP e cartas de nivel
## (D-158 f2), formacoes (D-138) e chefe (D-134); particulas (D-142) e luz dinamica (D-144) vem junto.
##
## Medida por quadro: compilacoes de pipeline (soma dos monitores Performance.PIPELINE_COMPILATIONS_*) e o
## tempo do quadro (em tempo real: entre dois RenderingServer.frame_post_draw; sob o Movie Maker: do inicio
## da fisica/processo ate o frame_post_draw, sem a gravacao do PNG). "Jogavel" = o modo esta na arvore e a tela de carregamento ja saiu
## (inclui o quadro da entrega). Falha se, em qualquer quadro jogavel: compilou pipeline (> 0) ou passou de
## 33 ms (docs/performance.md). Grava out/d160/engasgo.json (--report=<arquivo> muda), imprime
## "D160 ENGASGO OK" ou "D160 ENGASGO FAIL: ..." e sai com 0 ou 1.

const CHEFE := preload("res://tests/_support/chefe_d134.gd")
const LOADING_SCENE: String = "res://src/ui/carregamento.tscn"
const BUDGET_MS: float = 33.0
const REF_SECONDS: float = 60.0
const SHORT_SECONDS: float = 14.0
const ENTRY_FRAMES: int = 30
const LEVEL: String = "facil"
const SEED: int = 1001
const MAX_LOAD_FRAMES: int = 6000
const BOSS_LIFE_S: float = 3.0
const CARD_WAIT_S: float = 0.7
const MAX_OFFENDERS: int = 40
const SLOTS: PackedStringArray = ["q", "w", "e", "r", "d", "f"]
const MONITORS: Dictionary = {
	"canvas": Performance.PIPELINE_COMPILATIONS_CANVAS,
	"mesh": Performance.PIPELINE_COMPILATIONS_MESH,
	"surface": Performance.PIPELINE_COMPILATIONS_SURFACE,
	"draw": Performance.PIPELINE_COMPILATIONS_DRAW,
	"specialization": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
}
## [segundo, acao] da partida de referencia (60 s) e das curtas (14 s).
const REF_TIMELINE: Array = [
	[1.0, "mover"], [2.0, "dano"], [2.4, "dano"], [3.0, "invulneravel"], [3.5, "atacar"], [5.0, "q"], [7.0, "w"],
	[9.0, "e"], [11.0, "r"], [15.0, "d"], [17.0, "f"], [19.0, "arma2"], [19.5, "atacar"], [23.0, "arma3"],
	[23.5, "atacar"], [26.0, "abater"], [27.0, "arma1"], [30.0, "mover_longe"], [33.0, "q"], [35.0, "w"],
	[37.0, "e"], [39.0, "r"], [43.0, "d"], [45.0, "f"], [46.0, "abater"], [48.0, "mover_longe"],
	[50.0, "atacar"], [52.0, "q"], [54.0, "w"], [56.0, "e"], [58.0, "atacar"],
]
const SHORT_TIMELINE: Array = [
	[1.0, "mover"], [2.0, "dano"], [2.4, "dano"], [3.0, "invulneravel"], [3.2, "atacar"], [4.0, "q"], [5.5, "w"],
	[6.0, "arma2"], [6.2, "atacar"], [7.0, "e"], [8.0, "r"], [9.0, "arma3"], [9.2, "atacar"],
	[10.5, "d"], [11.0, "f"], [12.0, "abater"],
]

var _report: String = ""
var _segments: Array = []
var _seg: int = -1
var _mode: Node
var _screen: Node
var _holder: Node
var _timeline: Array = []
var _next: int = 0
var _t: float = 0.0
var _seconds: float = 0.0
var _phase: String = "idle"  # idle | loading | playing | done
var _label: String = ""
var _load_frames: int = 0

var _frame_start_us: int = 0
var _in_frame: bool = false
var _last_mon: Dictionary = {}

var _boss_t: float = 0.0
var _card_t: float = 0.0
var _cur: Dictionary = {}
var _results: Array = []
var _fails: PackedStringArray = []
## Tempo real (sem Movie Maker): o quadro vai de um frame_post_draw ao seguinte.
var _realtime: bool = true
var _last_post_us: int = 0
## Relatorio no formato do PerfProbe (so quadros jogaveis), quando o perf.ps1 roda esta cena.
var _probe_out: String = ""
var _play_ms: PackedFloat32Array = PackedFloat32Array()
var _play_draws: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			_report = a.trim_prefix("--report=")
	if _report == "":
		_report = ProjectSettings.globalize_path("res://").path_join("../out/d160/engasgo.json")
	DirAccess.make_dir_recursive_absolute(_report.get_base_dir())
	for k: String in MONITORS:
		_last_mon[k] = int(Performance.get_monitor(MONITORS[k]))
	get_tree().physics_frame.connect(_on_frame_start)
	get_tree().process_frame.connect(_on_frame_start)
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	_realtime = Engine.get_write_movie_path() == ""
	var probe: Node = get_node_or_null(^"/root/PerfProbe")
	if probe != null and probe.has_method(&"is_active") and bool(probe.call(&"is_active")):
		_probe_out = str(probe.get("_out_path"))
		probe.set_process(false)  # a partida inteira cabe aqui; a sonda sairia no meio
	_begin.call_deferred()


func _begin() -> void:
	var a: Arsenal = Arsenal.get_default()
	var armors: Array = []
	for d: ArmorDef in a.armors:
		armors.append(d.id)
	var weapons: Array = []
	for w: WeaponDef in a.weapons:
		weapons.append(w.id)
	# A referencia usa a armadura padrao; as outras armaduras vem depois.
	armors.erase(a.default_armor)
	armors.push_front(a.default_armor)
	for i: int in armors.size():
		var ws: Array = []
		for j: int in 3:
			var id: String = str(weapons[(3 * i + j) % weapons.size()])
			if not ws.has(id):
				ws.append(id)
		_segments.append({"armor": armors[i], "weapons": ws,
			"seconds": REF_SECONDS if i == 0 else SHORT_SECONDS, "reference": i == 0})
	# O no desta checagem sobrevive as trocas de cena: a "cena atual" e um suporte vazio.
	_holder = Node.new()
	_holder.name = "SuporteD160"
	get_tree().root.add_child(_holder)
	get_tree().current_scene = _holder
	_next_segment()


func _next_segment() -> void:
	_seg += 1
	if _seg >= _segments.size():
		_finish()
		return
	var seg: Dictionary = _segments[_seg]
	var extra: Dictionary = Flow.play_extra("kiting", 0.0, "misto")
	extra.merge({"armor": seg["armor"], "weapons": seg["weapons"], "weapon_slots": 3, "map_seed": SEED,
		"player_pos": [0, 0, 0], "xp_auto_collect": true}, true)
	var m: Node = Flow.build_mode("kiting", LEVEL, extra)
	if m == null:
		_fails.append("Flow.build_mode(kiting) devolveu null")
		_finish()
		return
	_cur = {"armor": seg["armor"], "weapons": seg["weapons"], "reference": seg["reference"],
		"passou_pelo_carregamento": false, "quadros_carregando": 0, "carregamento_max_ms": 0.0,
		"quadros_jogaveis": 0, "jogavel_max_ms": 0.0, "acima_33ms": 0, "pipelines_jogando": 0,
		"entrada_pipelines": 0, "entrada_max_ms": 0.0, "pipelines_por_tipo": {},
		"piores": [], "habilidades": {}, "acertos": 0, "danos": 0, "chefe": false, "cartas": false,
		"formacao": false, "partida_acabou_antes": false}
	_mode = m
	_screen = null
	_t = 0.0
	_next = 0
	_load_frames = 0
	_boss_t = 0.0
	_card_t = 0.0
	_seconds = float(seg["seconds"])
	_timeline = REF_TIMELINE if bool(seg["reference"]) else SHORT_TIMELINE
	_label = "carregamento"
	_phase = "loading"
	var from: Node = get_tree().current_scene
	if from == null or from == self:
		from = _holder
	Flow.go_to(from, m)


func _is_playable() -> bool:
	if _phase != "playing" and _phase != "loading":
		return false
	if _mode == null or not is_instance_valid(_mode) or not _mode.is_inside_tree():
		return false
	return _screen == null or not is_instance_valid(_screen) or not _screen.is_inside_tree()


func _on_frame_start() -> void:
	if not _in_frame:
		_in_frame = true
		_frame_start_us = Time.get_ticks_usec()


func _on_post_draw() -> void:
	var now_us: int = Time.get_ticks_usec()
	var ms: float = float(now_us - _frame_start_us) / 1000.0 if _in_frame else 0.0
	if _realtime:
		ms = float(now_us - _last_post_us) / 1000.0 if _last_post_us > 0 else 0.0
	_last_post_us = now_us
	_in_frame = false
	var per: Dictionary = {}
	var pipes: int = 0
	for k: String in MONITORS:
		var v: int = int(Performance.get_monitor(MONITORS[k]))
		var d: int = maxi(v - int(_last_mon.get(k, v)), 0)
		_last_mon[k] = v
		if d > 0:
			per[k] = d
			pipes += d
	if _cur.is_empty():
		return
	if _is_playable():
		var n: int = int(_cur["quadros_jogaveis"])
		_cur["quadros_jogaveis"] = n + 1
		_play_ms.append(ms)
		_play_draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		_cur["jogavel_max_ms"] = maxf(float(_cur["jogavel_max_ms"]), ms)
		_cur["pipelines_jogando"] = int(_cur["pipelines_jogando"]) + pipes
		var by: Dictionary = _cur["pipelines_por_tipo"]
		for k: String in per:
			by[k] = int(by.get(k, 0)) + int(per[k])
		if n < ENTRY_FRAMES:
			_cur["entrada_pipelines"] = int(_cur["entrada_pipelines"]) + pipes
			_cur["entrada_max_ms"] = maxf(float(_cur["entrada_max_ms"]), ms)
		if ms > BUDGET_MS:
			_cur["acima_33ms"] = int(_cur["acima_33ms"]) + 1
		if (ms > BUDGET_MS or pipes > 0) and (_cur["piores"] as Array).size() < MAX_OFFENDERS:
			(_cur["piores"] as Array).append({"quadro": n, "t": snappedf(_t, 0.01), "ms": snappedf(ms, 0.1),
				"pipelines": per, "ultimo_evento": _label})
	elif _phase == "loading":
		_cur["quadros_carregando"] = int(_cur["quadros_carregando"]) + 1
		_cur["carregamento_max_ms"] = maxf(float(_cur["carregamento_max_ms"]), ms)


func _process(delta: float) -> void:
	if _phase == "loading":
		_load_frames += 1
		var cs: Node = get_tree().current_scene
		if cs != null and cs.scene_file_path == LOADING_SCENE:
			_screen = cs
			_cur["passou_pelo_carregamento"] = true
		if _is_playable():
			_start_play()
		elif _load_frames > MAX_LOAD_FRAMES:
			_fails.append("%s: a partida nao foi entregue em %d quadros" % [_cur["armor"], MAX_LOAD_FRAMES])
			_end_segment()
		return
	if _phase != "playing":
		return
	if not is_instance_valid(_mode):
		_fails.append("%s: o modo sumiu durante a partida" % _cur["armor"])
		_end_segment()
		return
	_t += delta
	while _next < _timeline.size() and _t >= float(_timeline[_next][0]):
		_act(str(_timeline[_next][1]))
		_next += 1
	_upkeep(delta)
	if _t >= _seconds:
		_end_segment()


func _start_play() -> void:
	_phase = "playing"
	_label = "entrega"
	var p: Player = _player()
	if p == null:
		return
	p.ability_cast.connect(func(slot: String) -> void:
		(_cur["habilidades"] as Dictionary)[slot] = int((_cur["habilidades"] as Dictionary).get(slot, 0)) + 1)
	p.attack_landed.connect(func(_u: Unit) -> void: _cur["acertos"] = int(_cur["acertos"]) + 1)
	p.hit_taken.connect(func(_a: float, _k: String) -> void: _cur["danos"] = int(_cur["danos"]) + 1)


func _player() -> Player:
	return _mode.call(&"get_player") as Player if is_instance_valid(_mode) else null


func _alive() -> Array[Unit]:
	var out: Array[Unit] = []
	for v: Variant in _mode.call(&"get_enemies") as Array:
		var u: Unit = v as Unit
		if u != null and is_instance_valid(u) and not u.is_dead():
			out.append(u)
	return out


func _nearest() -> Unit:
	var p: Vector3 = _player().global_position
	var best: Unit = null
	for u: Unit in _alive():
		if best == null or u.global_position.distance_to(p) < best.global_position.distance_to(p):
			best = u
	return best


func _toward_enemy(dist: float) -> Vector3:
	var p: Vector3 = _player().global_position
	var e: Unit = _nearest()
	var dir: Vector3 = Vector3.RIGHT if e == null else e.global_position - p
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.RIGHT
	return p + dir.normalized() * dist


func _act(what: String) -> void:
	var p: Player = _player()
	if p == null:
		return
	_label = what
	match what:
		"mover":
			var to: Vector3 = p.global_position + Vector3(3.0, 0.0, 2.0)
			p.command_move(to)
			p.order_marked.emit(Player.ORDER_MOVE, to, null)
		"mover_longe":
			var far: Vector3 = p.global_position + Vector3(14.0, 0.0, -10.0) * (1.0 if int(_t) % 2 == 0 else -1.0)
			p.command_move(far)
			p.order_marked.emit(Player.ORDER_MOVE, far, null)
		"dano":
			_mode.call(&"fire_shot", p.global_position + Vector3(4.0, 0.0, 0.0), p.global_position, "d160")
		"invulneravel":
			p.grant_invulnerability(3600.0)
		"atacar":
			var e: Unit = _nearest()
			if e != null:
				p.command_attack(e)
				p.order_marked.emit(Player.ORDER_ATTACK, e.global_position, e)
		"q":
			p.cast_q(_toward_enemy(3.0))
		"w":
			p.cast_w()
		"e":
			p.cast_e(_toward_enemy(1.0))
		"r":
			p.cast_r()
		"d":
			p.cast_flash(_toward_enemy(3.0))
		"f":
			p.cast_heal()
		"arma1":
			p.select_weapon(0)
		"arma2":
			p.select_weapon(1)
		"arma3":
			p.select_weapon(2)
		"abater":
			for u: Unit in _alive():
				if not CHEFE.is_boss(u):
					u.take_damage(1.0e9, true)


## Chefe vivo por mais de BOSS_LIFE_S cai; cartas abertas por mais de CARD_WAIT_S: escolhe a primeira.
func _upkeep(delta: float) -> void:
	var run: KitingRun = _mode.call(&"get_run") as KitingRun
	if run != null and not run.is_running() and not bool(_cur["partida_acabou_antes"]):
		_cur["partida_acabou_antes"] = true
	if str(_mode.call(&"get_formation_id")) != "":
		_cur["formacao"] = true
	var boss: bool = false
	for u: Unit in _alive():
		if CHEFE.is_boss(u):
			boss = true
	if boss:
		_cur["chefe"] = true
		_boss_t += delta
		if _boss_t >= BOSS_LIFE_S:
			_label = "chefe abatido"
			CHEFE.kill_boss(_mode)
			_boss_t = 0.0
	else:
		_boss_t = 0.0
	var lv: KitingLeveling = _mode.call(&"get_leveling") as KitingLeveling
	if lv != null and lv.is_choosing():
		_cur["cartas"] = true
		_card_t += delta
		if _card_t >= CARD_WAIT_S:
			_label = "carta escolhida"
			lv.choose_card(0)
			_card_t = 0.0
	else:
		_card_t = 0.0


func _end_segment() -> void:
	_phase = "idle"
	var c: Dictionary = _cur
	var who: String = "%s (%s)" % [c["armor"], ", ".join(PackedStringArray(c["weapons"]))]
	if not bool(c["passou_pelo_carregamento"]):
		_fails.append("%s: a partida nao passou pela tela de carregamento" % who)
	if int(c["pipelines_jogando"]) > 0:
		_fails.append("%s: %d compilacoes de pipeline com a partida jogavel (%d nos %d primeiros quadros)"
			% [who, int(c["pipelines_jogando"]), int(c["entrada_pipelines"]), ENTRY_FRAMES])
	if int(c["acima_33ms"]) > 0:
		_fails.append("%s: %d quadros jogaveis acima de %.0f ms (pior %.1f ms; entrada %.1f ms)"
			% [who, int(c["acima_33ms"]), BUDGET_MS, float(c["jogavel_max_ms"]), float(c["entrada_max_ms"])])
	var casts: Dictionary = c["habilidades"]
	for s: String in SLOTS:
		if not casts.has(s):
			_fails.append("%s: a habilidade %s nao foi usada (checagem sem prova)" % [who, s.to_upper()])
	if int(c["acertos"]) == 0:
		_fails.append("%s: nenhum acerto da heroina (impacto nao provocado)" % who)
	if int(c["danos"]) == 0:
		_fails.append("%s: a heroina nao recebeu dano (vinheta nao provocada)" % who)
	if bool(c["reference"]):
		for k: String in ["chefe", "cartas", "formacao"]:
			if not bool(c[k]):
				_fails.append("%s: a partida de referencia nao mostrou %s" % [who, k])
	_results.append(c)
	_cur = {}
	_write(true)  # parcial: da para ler o resultado de cada partida durante a checagem longa
	_next_segment()


func _write(partial: bool) -> void:
	var rep: Dictionary = {"ok": _fails.is_empty() and not partial, "parcial": partial,
		"failures": Array(_fails), "orcamento_ms": BUDGET_MS,
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"gpu": RenderingServer.get_video_adapter_name(), "partidas": _results}
	var f: FileAccess = FileAccess.open(_report, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()


func _finish() -> void:
	_phase = "done"
	_write(false)
	_write_probe()
	if _fails.is_empty():
		print("D160 ENGASGO OK")
	else:
		print("D160 ENGASGO FAIL: " + " | ".join(_fails))
	get_tree().quit(0 if _fails.is_empty() else 1)


## Relatorio no formato do PerfProbe (perf.ps1), so com os quadros jogaveis de todas as partidas.
func _write_probe() -> void:
	if _probe_out == "":
		return
	var ft: Array = Array(_play_ms)
	ft.sort()
	var total: float = 0.0
	for v: float in ft:
		total += v
	var dmax: int = 0
	var dsum: int = 0
	for d: int in _play_draws:
		dmax = maxi(dmax, d)
		dsum += d
	var rep: Dictionary = {"godot": Engine.get_version_info().string, "scene": scene_file_path,
		"frames": ft.size(), "seconds": total / 1000.0,
		"fps_avg": 1000.0 * ft.size() / maxf(total, 0.001),
		"frame_ms_p50": _pct(ft, 0.50), "frame_ms_p95": _pct(ft, 0.95), "frame_ms_p99": _pct(ft, 0.99),
		"frame_ms_max": _pct(ft, 1.0), "draw_calls_avg": float(dsum) / maxf(float(_play_draws.size()), 1.0),
		"draw_calls_max": dmax, "input_latency_samples": 0, "input_latency_frames_p95": 0,
		"video_mem_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0}
	var f: FileAccess = FileAccess.open(_probe_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()


static func _pct(sorted_values: Array, p: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	return float(sorted_values[clampi(int(ceil(p * sorted_values.size())) - 1, 0, sorted_values.size() - 1)])
