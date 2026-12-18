extends Node
## D-149: claridade da cena e textura do chao NO JOGO RENDERIZADO. NAO e teste GUT (headless nao
## desenha pixels): roda renderizando de verdade, na area de trabalho invisivel (D-022), pelo shot.ps1:
##   .\scripts\shot.ps1 -Name d149_claridade -Scene res://tests/visual/chao_d149_claridade.tscn -Frames 2400
## Partida real do Kiting (mesmo setup do tour da D-125: semente 1001, fase 3, heroina invulneravel
## andando com attack-move entre inimigos ativos). O relogio do dia e noite e levado a cada horario
## (manha, meio-dia, noite, entrada da noite = hora mais escura) e, depois de PLAY_FRAMES quadros
## jogados, a tela e capturada e medida. Escreve o relatorio JSON (--report=<arquivo>, padrao
## out/d149/claridade.json), as capturas (out/d149/*.png), imprime "D149 CLARIDADE OK" ou
## "D149 CLARIDADE FAIL: ..." e sai com 0 (ok) ou 1 (falha).
## Contrato e numeros medidos no main 60abef3: tests/CONTRATO_chao_d149.md.
##
## Medidas (luma = Rec. 709 sobre os valores sRGB da captura, 0..1), so na area de jogo: linhas de
## PLAY_TOP a PLAY_BOTTOM da altura (sem o topo e a barra do HUD), em passo de 2 px:
## - media: luma media da area de jogo;
## - centro: luma media do disco central (raio CENTER_RADIUS da altura), onde fica a heroina;
## - claros: fracao da area de jogo com luma >= BRIGHT_LUMA (chao lavado/estourado);
## - estourados: fracao com luma >= BLOWN_LUMA;
## - detalhe: mediana do desvio de luma em blocos de DETAIL_BLOCK x DETAIL_BLOCK px da area de jogo
##   (textura de verdade no chao; o chao liso de hoje fica em ~0,007).

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const SETUP: Dictionary = {"level": "facil", "phase": 3, "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 0.0, "enemies": [[6, 0, 4], {"pos": [-5, 0, 6], "type": "ranged"}, [4, 0, -6]]}
const PLAY_FRAMES: int = 90
const START_FRAMES: int = 60

## Area de jogo (fracoes da altura) e o disco central.
const PLAY_TOP: float = 0.08
const PLAY_BOTTOM: float = 0.80
const CENTER_RADIUS: float = 0.2
const BRIGHT_LUMA: float = 0.70
const BLOWN_LUMA: float = 0.90
const DETAIL_BLOCK: int = 16

## Horarios (s de partida; ciclo de data/dia_noite.tres: manha 0, meio-dia ~60, entrada da noite 151,
## meio da noite 180) e o que cada um precisa cumprir.
## De dia: a cena volta a uma claridade normal (media de 0,28 a 0,45; hoje 0,47 de manha e 0,62 ao
## meio-dia), sem chao lavado (claros <= 3 %; hoje 40 % ao meio-dia) nem estourado (<= 0,5 %), e
## com o detalhe da textura visivel (mediana >= 0,018).
const DAY_MEAN: Vector2 = Vector2(0.28, 0.45)
const DAY_CENTER_MAX: float = 0.55
const DAY_BRIGHT_MAX: float = 0.03
const DAY_BLOWN_MAX: float = 0.005
const DAY_DETAIL_MIN: float = 0.018
## De noite: continua escura (media <= 0,24) mas legivel (media >= 0,06 e o disco da heroina >= 0,15);
## na hora mais escura (entrada da noite) media >= 0,05 e disco >= 0,12. Dia bem mais claro que a noite.
const NIGHT_MEAN: Vector2 = Vector2(0.06, 0.24)
const NIGHT_CENTER_MIN: float = 0.15
const DARKEST_MEAN_MIN: float = 0.05
const DARKEST_CENTER_MIN: float = 0.12
const DAY_OVER_NIGHT: float = 1.8

const STOPS: Array = [["manha", 1.0, "day"], ["meio_dia", 60.0, "day"], ["noite", 180.0, "night"],
	["entrada_noite", 151.0, "darkest"]]

var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d149")
var _report: String = ""
var _mode: Node
var _player: Node3D
var _tick: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			_report = a.trim_prefix("--report=")
	if _report == "":
		_report = _out_dir.path_join("claridade.json")
	_out_dir = _report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", SETUP)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	_player = _mode.call(&"get_player") as Node3D
	_player.call(&"grant_invulnerability", 3600.0)
	_run.call_deferred()


func _run() -> void:
	await _play(START_FRAMES)
	var dn: Node = _mode.call(&"get_day_night")
	var res: Dictionary = {}
	for stop: Array in STOPS:
		dn.call(&"set_match_time", float(stop[1]) - float(PLAY_FRAMES) / 60.0)
		await _play(PLAY_FRAMES)
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.save_png(_out_dir.path_join("d149_%s.png" % stop[0]))
		var m: Dictionary = measure(img)
		m["kind"] = stop[2]
		m["match_time"] = float(dn.call(&"get_match_time"))
		res[str(stop[0])] = m
		print("D149 %s t=%.1f media=%.3f centro=%.3f claros=%.4f estourados=%.4f detalhe=%.4f" % [stop[0],
			m["match_time"], m["mean"], m["center"], m["bright"], m["blown"], m["detail"]])
	var fails: PackedStringArray = check(res)
	var rep: Dictionary = {"ok": fails.is_empty(), "failures": Array(fails), "stops": res}
	var f: FileAccess = FileAccess.open(_report, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()
	if fails.is_empty():
		print("D149 CLARIDADE OK")
	else:
		print("D149 CLARIDADE FAIL: " + " | ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)


func _play(n: int) -> void:
	var pts: Array[Vector3] = [Vector3(5, 0, 2), Vector3(-3, 0, 5), Vector3(2, 0, -4), Vector3(-4, 0, -2)]
	for i: int in n:
		if _tick % 45 == 0:
			_player.call(&"command_attack_move", pts[int(_tick / 45.0) % pts.size()])
		_tick += 1
		await get_tree().physics_frame


static func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## {mean, center, bright, blown, detail} da area de jogo de `img` (ver o cabecalho).
static func measure(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var y0: int = int(h * PLAY_TOP)
	var y1: int = int(h * PLAY_BOTTOM)
	var r2: float = pow(h * CENTER_RADIUS, 2.0)
	var sum: float = 0.0
	var n: int = 0
	var bright: int = 0
	var blown: int = 0
	var csum: float = 0.0
	var cn: int = 0
	for y: int in range(y0, y1, 2):
		for x: int in range(0, w, 2):
			var l: float = luma(img.get_pixel(x, y))
			sum += l
			n += 1
			if l >= BRIGHT_LUMA:
				bright += 1
			if l >= BLOWN_LUMA:
				blown += 1
			if pow(x - w * 0.5, 2.0) + pow(y - h * 0.5, 2.0) <= r2:
				csum += l
				cn += 1
	var stds: Array[float] = []
	var by: int = y0
	while by + DETAIL_BLOCK <= y1:
		var bx: int = 0
		while bx + DETAIL_BLOCK <= w:
			var s: float = 0.0
			var s2: float = 0.0
			for y: int in range(by, by + DETAIL_BLOCK):
				for x: int in range(bx, bx + DETAIL_BLOCK):
					var l: float = luma(img.get_pixel(x, y))
					s += l
					s2 += l * l
			var k: float = float(DETAIL_BLOCK * DETAIL_BLOCK)
			stds.append(sqrt(maxf(s2 / k - (s / k) * (s / k), 0.0)))
			bx += DETAIL_BLOCK
		by += DETAIL_BLOCK
	stds.sort()
	return {"mean": sum / float(maxi(n, 1)), "center": csum / float(maxi(cn, 1)),
		"bright": float(bright) / float(maxi(n, 1)), "blown": float(blown) / float(maxi(n, 1)),
		"detail": stds[stds.size() / 2] if not stds.is_empty() else 0.0}


## Falhas das medidas `res` (por horario) contra os limites do contrato.
static func check(res: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	var day_means: Array[float] = []
	var night_mean: float = -1.0
	for name: String in res:
		var m: Dictionary = res[name]
		var mean: float = float(m["mean"])
		var center: float = float(m["center"])
		match str(m["kind"]):
			"day":
				day_means.append(mean)
				if mean < DAY_MEAN.x or mean > DAY_MEAN.y:
					out.append("%s: luma media %.3f fora de [%.2f, %.2f]" % [name, mean, DAY_MEAN.x, DAY_MEAN.y])
				if center > DAY_CENTER_MAX:
					out.append("%s: centro %.3f > %.2f (chao lavado em volta da heroina)" % [name, center, DAY_CENTER_MAX])
				if float(m["bright"]) > DAY_BRIGHT_MAX:
					out.append("%s: %.1f %% da area de jogo com luma >= %.2f (> %.1f %%)" % [name, float(m["bright"]) * 100.0, BRIGHT_LUMA, DAY_BRIGHT_MAX * 100.0])
				if float(m["blown"]) > DAY_BLOWN_MAX:
					out.append("%s: %.2f %% estourado (luma >= %.2f; > %.1f %%)" % [name, float(m["blown"]) * 100.0, BLOWN_LUMA, DAY_BLOWN_MAX * 100.0])
				if float(m["detail"]) < DAY_DETAIL_MIN:
					out.append("%s: detalhe do chao %.4f < %.3f (sem textura visivel)" % [name, float(m["detail"]), DAY_DETAIL_MIN])
			"night":
				night_mean = mean
				if mean < NIGHT_MEAN.x or mean > NIGHT_MEAN.y:
					out.append("%s: luma media %.3f fora de [%.2f, %.2f]" % [name, mean, NIGHT_MEAN.x, NIGHT_MEAN.y])
				if center < NIGHT_CENTER_MIN:
					out.append("%s: disco da heroina %.3f < %.2f (ilegivel)" % [name, center, NIGHT_CENTER_MIN])
			"darkest":
				if mean < DARKEST_MEAN_MIN:
					out.append("%s: luma media %.3f < %.2f (preto)" % [name, mean, DARKEST_MEAN_MIN])
				if center < DARKEST_CENTER_MIN:
					out.append("%s: disco da heroina %.3f < %.2f (ilegivel)" % [name, center, DARKEST_CENTER_MIN])
	if night_mean > 0.0:
		for dm: float in day_means:
			if dm < DAY_OVER_NIGHT * night_mean:
				out.append("dia %.3f nao e >= %.1fx a noite %.3f" % [dm, DAY_OVER_NIGHT, night_mean])
	return out
