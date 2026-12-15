extends Node
## Cenario de perf da D-129 (pedacos do mapa sem travada ao andar). NAO e teste GUT: roda renderizando de
## verdade, numa area de trabalho invisivel, pelo perf.ps1:
##   .\scripts\perf.ps1 -Name blocos_d129 -Scene res://tests/perf/perf_blocos_d129.tscn -Seconds 40
## Prepara o mundo como a tela de carregamento (prepare_step uma vez por quadro, modo fora da arvore) e so
## entao entra na arvore e anda. Como o perf_probe so mede depois de 2 s (aquecimento), a preparacao toda
## cabe no aquecimento por ficar ANTES: este no segura o relogio do probe ate a entrega (ver _ready).
## A heroina (invulneravel, inimigos passivos) anda da origem ate 40 m e volta em 8 direcoes, cruzando
## blocos em todas as direcoes, na velocidade normal. Limites: scripts/perf-budget.json (nenhum quadro
## acima de 33 ms, p99 <= 10 ms, draws <= 600). Imprime "D129 trocas=N compilacoes=M especializacoes=E" ao
## sair e cada quadro > 20 ms ("D129 lento ..."): N >= 20 e M = 0 (nenhum pipeline compilado na hora de
## desenhar ao cruzar blocos; E, em segundo plano, so informa) sao conferidos pelo gerente.
## Contrato: tests/CONTRATO_blocos_d129.md.

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"elo": "bronze", "player_pos": [0, 0, 0], "enemies_passive": true, "map_seed": 7,
	"duration_s": 900.0}
const DIRS: int = 8
const DIST: float = 40.0
const ARRIVE: float = 1.5
## Compilacoes de pipeline na hora de desenhar (as que travam o quadro). As de especializacao rodam em
## segundo plano (ubershader) e so sao impressas.
const PIPE: PackedStringArray = ["PIPELINE_COMPILATIONS_CANVAS", "PIPELINE_COMPILATIONS_MESH",
	"PIPELINE_COMPILATIONS_SURFACE", "PIPELINE_COMPILATIONS_DRAW"]
const PIPE_SPEC: String = "PIPELINE_COMPILATIONS_SPECIALIZATION"

var _mode: Node
var _route: Array[Vector3] = []
var _ri: int = 0
var _ready_to_walk: bool = false
var _last_sig: int = 0
var _changes: int = 0
var _pipe0: int = -1
var _spec0: int = 0
var _settle: int = 0
var _leg_t: float = 0.0
var _clock: float = 0.0
var _slow: PackedStringArray = []
var _pipes_last: int = 0
var _objs_last: int = 0
var _prev_changed: bool = false
const SLOW_MS: float = 20.0
const SLOW_MAX: int = 12
const WARM_S: float = 2.0
## Uma perna (40 m) leva ~7 s na velocidade normal; passa para a proxima se travar num obstaculo.
const LEG_MAX_S: float = 12.0


func _ready() -> void:
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	if "auto_navigate" in _mode:
		_mode.set("auto_navigate", false)
	if _mode.has_method("prepare_step"):
		# Mesmo caminho da tela de carregamento, mas dentro do _ready (antes do aquecimento do probe
		# comecar a contar quadros): o carregamento tem o proprio orcamento (D-122, test_carregamento).
		while bool(_mode.call(&"prepare_step")):
			pass
	add_child(_mode)
	var p: Node = _mode.call(&"get_player")
	p.call(&"grant_invulnerability", 3600.0)
	for i: int in DIRS:
		var a: float = TAU * float(i) / float(DIRS) + 0.2
		var d: Vector2 = Vector2(cos(a), sin(a))
		var r: float = DIST
		while r > 8.0 and not bool(_mode.call(&"is_walkable", d.x * r, d.y * r)):
			r -= 1.0
		_route.append(Vector3(d.x * r, 0.0, d.y * r))
		_route.append(Vector3.ZERO)
	_ready_to_walk = true


func _pipes(names: PackedStringArray = PIPE) -> int:
	var t: int = 0
	for n: String in names:
		if ClassDB.class_has_integer_constant(&"Performance", n):
			t += int(Performance.get_monitor(ClassDB.class_get_integer_constant(&"Performance", n)))
	return t


func _process(delta: float) -> void:
	if not _ready_to_walk:
		return
	_settle += 1
	_clock += delta
	if _pipe0 < 0 and _clock >= WARM_S:
		_spec0 = _pipes([PIPE_SPEC])
		_pipe0 = _pipes()  # depois da entrega e do pre-aquecimento (= aquecimento do perf_probe)
	var p: Node3D = _mode.call(&"get_player")
	var t: Vector3 = _route[_ri]
	_leg_t += delta
	if Vector2(p.global_position.x - t.x, p.global_position.z - t.z).length() < ARRIVE or _leg_t > LEG_MAX_S:
		_ri = (_ri + 1) % _route.size()
		_leg_t = 0.0
		p.call(&"command_move", _route[_ri])
	elif _settle == 1:
		p.call(&"command_move", t)
	var sig: int = hash(_mode.call(&"get_active_chunks"))
	var changed: bool = _last_sig != 0 and sig != _last_sig
	if changed:
		_changes += 1
	_last_sig = sig
	# Quadros lentos depois do aquecimento, com o que mudou neles (diagnostico para o gerente).
	var pipes: int = _pipes()
	var objs: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	if _clock >= WARM_S and delta * 1000.0 > SLOW_MS and _slow.size() < SLOW_MAX:
		# delta = duracao do quadro anterior: a troca que conta e a do quadro anterior (troca_ant).
		_slow.append("t=%.2fs %.1fms proc=%.1fms fis=%.1fms troca_ant=%s compil=%+d objs=%+d pos=(%.1f,%.1f)" % [_clock,
			delta * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, _prev_changed,
			pipes - _pipes_last, objs - _objs_last, p.global_position.x, p.global_position.z])
	_prev_changed = changed
	_pipes_last = pipes
	_objs_last = objs


func _exit_tree() -> void:
	var comp: int = _pipes() - _pipe0 if _pipe0 >= 0 else -1
	var spec: int = _pipes([PIPE_SPEC]) - _spec0 if _pipe0 >= 0 else -1
	print("D129 trocas=%d compilacoes=%d especializacoes=%d" % [_changes, comp, spec])
	for s: String in _slow:
		print("D129 lento ", s)
