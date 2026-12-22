extends Node
## D-169: os efeitos de cada kit NO JOGO RENDERIZADO. NAO e teste GUT (headless nao desenha pixels):
## roda renderizando de verdade, na area de trabalho invisivel (D-022), pelo shot.ps1, em 1080p:
##   .\scripts\shot.ps1 -Name d169_kits -Scene res://tests/visual/kits_d169.tscn -Resolution 1920x1080 -Frames 2400
## Para cada armadura nova (Vento, Pedra, Relampago), numa partida real do Kiting (semente 1001, manha,
## heroina invulneravel na origem, inimigos parados em volta de (4, 0, 0)), lanca Q, W, E e R um por
## vez, mirando em (4, 0, 0). Alguns quadros depois de cada uma (R da Pedra: depois do aviso de 1 s),
## congela o modo e mede o efeito por DIFERENCA de capturas: a cena inteira (A) contra a mesma cena com
## os nos do efeito daquela habilidade escondidos (grupo kit_vfx, meta ability_id; B). Isso isola os
## pixels do efeito sem depender de cor e sem contar a heroina andando. Falha se o efeito nao existe,
## nao aparece ou cobre menos de MIN_PIXELS px (normalizado para 1080 linhas).
## Salva o recorte de A em volta do efeito em out/d169/<armadura>_<slot>.png, o relatorio em
## out/d169/kits.json (ou --report=<arquivo>), imprime "D169 KITS OK" ou "D169 KITS FAIL: ..." e sai
## com 0 (ok) ou 1 (falha). Contrato: tests/CONTRATO_kits_d169.md, "Checagem renderizada".

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const ARMORS: PackedStringArray = ["armadura_vento", "armadura_pedra", "armadura_relampago"]
const SLOTS: PackedStringArray = ["q", "w", "e", "r"]
const ICON_IDS: Dictionary = {
	"armadura_vento": {"q": "rajada", "w": "redemoinho", "e": "passo_vento", "r": "tornado"},
	"armadura_pedra": {"q": "muralha", "w": "pele_pedra", "e": "tremor", "r": "avalanche"},
	"armadura_relampago": {"q": "salto_relampago", "w": "corrente", "e": "sobrecarga", "r": "tempestade"},
}
const AIM: Vector3 = Vector3(4.0, 0.0, 0.0)
const BASE_SETUP: Dictionary = {"level": "facil", "submode": "survivor", "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 0.0, "enemies": [[4, 0, 0], [5, 0, 1.5], [3, 0, -1.5], [6, 0, -1]],
	"enemies_passive": true, "pickups": false}
const GROUP: StringName = &"kit_vfx"
const SETTLE_FRAMES: int = 60
## Quadros entre o lancamento e a captura (o efeito no auge); R da Pedra depois do aviso (r_delay).
const CAPTURE_AFTER: int = 10
const CAPTURE_AFTER_SLOW: Dictionary = {"armadura_pedra:r": 40, "armadura_relampago:r": 20,
	"armadura_vento:r": 20, "armadura_relampago:e": 4}
## Quadros entre uma habilidade e a proxima (deixa o efeito anterior acabar).
const BETWEEN: int = 150
const DIFF_ON: float = 0.12
const MIN_PIXELS: float = 1500.0
const CROP_PAD: int = 40

var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d169")
var _report: String = ""
var _mode: Node
var _fails: PackedStringArray = PackedStringArray()
var _scale: float = 1.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			_report = a.trim_prefix("--report=")
	if _report == "":
		_report = _out_dir.path_join("kits.json")
	_out_dir = _report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _run() -> void:
	_scale = 1080.0 / maxf(float(get_viewport().get_visible_rect().size.y), 1.0)
	var res: Dictionary = {}
	for armor: String in ARMORS:
		await _new_mode(armor)
		if _mode == null:
			continue
		for slot: String in SLOTS:
			res["%s:%s" % [armor, slot]] = await _measure(armor, slot)
	var rep: Dictionary = {"ok": _fails.is_empty(), "failures": Array(_fails), "abilities": res}
	var f: FileAccess = FileAccess.open(_report, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()
	if _fails.is_empty():
		print("D169 KITS OK")
	else:
		print("D169 KITS FAIL: " + " | ".join(_fails))
	get_tree().quit(0 if _fails.is_empty() else 1)


func _new_mode(armor: String) -> void:
	if _mode != null:
		_mode.queue_free()
		await get_tree().process_frame
	var setup: Dictionary = BASE_SETUP.duplicate(true)
	setup["armor"] = armor
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", setup)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	var p: Node = _mode.call(&"get_player") as Node
	if p == null or str(p.call(&"get_armor_id")) != armor:
		_fails.append("%s: a heroina nao veste a armadura" % armor)
	if p != null:
		p.call(&"grant_invulnerability", 3600.0)
	await _frames(SETTLE_FRAMES)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _vfx(ability_id: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		if _mode.is_ancestor_of(n) and str(n.get_meta(&"ability_id", "")) == ability_id and n is Node3D:
			out.append(n as Node3D)
	return out


func _measure(armor: String, slot: String) -> Dictionary:
	var ic: String = str(ICON_IDS[armor][slot])
	var tag: String = "%s %s (%s)" % [armor, slot.to_upper(), ic]
	var p: Node = _mode.call(&"get_player") as Node
	var nodes: Array[Node3D] = _vfx(ic)
	if nodes.is_empty():
		_fails.append("%s: sem no de efeito (grupo kit_vfx, ability_id)" % tag)
		return {"pixels": 0}
	match slot:
		"q":
			p.call(&"cast_q", AIM)
		"w":
			p.call(&"cast_w", AIM)
		"e":
			p.call(&"cast_e", AIM)
		"r":
			p.call(&"cast_r", AIM)
	await _frames(int(CAPTURE_AFTER_SLOW.get("%s:%s" % [armor, slot], CAPTURE_AFTER)))
	_mode.process_mode = Node.PROCESS_MODE_DISABLED
	var a: Image = await _capture()
	var shown: Array[Node3D] = []
	for n: Node3D in nodes:
		if n.visible:
			shown.append(n)
			n.visible = false
	var b: Image = await _capture()
	for n: Node3D in shown:
		n.visible = true
	_mode.process_mode = Node.PROCESS_MODE_INHERIT
	var out: Dictionary = {"visible_nodes": shown.size()}
	if a == null or b == null:
		_fails.append("%s: captura vazia" % tag)
		return out
	var box: Rect2i = Rect2i()
	var count: int = 0
	for y: int in a.get_height():
		for x: int in a.get_width():
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			if maxf(maxf(absf(ca.r - cb.r), absf(ca.g - cb.g)), absf(ca.b - cb.b)) > DIFF_ON:
				count += 1
				box = Rect2i(x, y, 1, 1) if count == 1 else box.expand(Vector2i(x, y))
	var px: float = float(count) * _scale * _scale
	out["pixels"] = px
	if shown.is_empty():
		_fails.append("%s: efeito escondido no momento do uso" % tag)
	elif px < MIN_PIXELS:
		_fails.append("%s: efeito com %.0f px (< %.0f)" % [tag, px, MIN_PIXELS])
	if count > 0:
		var r: Rect2i = box.grow(CROP_PAD).intersection(Rect2i(0, 0, a.get_width(), a.get_height()))
		a.get_region(r).save_png(_out_dir.path_join("%s_%s.png" % [armor, slot]))
		out["box"] = [r.position.x, r.position.y, r.size.x, r.size.y]
	await _frames(BETWEEN)
	return out


func _capture() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
	return img
