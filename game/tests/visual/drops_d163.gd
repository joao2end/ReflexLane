extends Node
## D-163: legibilidade das quedas NO JOGO RENDERIZADO. NAO e teste GUT (headless nao desenha pixels):
## roda renderizando de verdade, na area de trabalho invisivel (D-022), pelo shot.ps1, em 1080p:
##   .\scripts\shot.ps1 -Name d163_drops -Scene res://tests/visual/drops_d163.tscn -Resolution 1920x1080 -Frames 3000
## Partida real do Kiting (semente 1001, manha, heroina invulneravel na origem), em rodadas:
##   1) as 6 armas que caem, em volta da heroina (em lotes do tamanho do chao, get_count());
##   2) as 3 melhorias, 4 itens da fase 3 (um de cada raridade), 1 orbe de experiencia e 1 moeda.
## Com o modo congelado, cada queda e medida por DIFERENCA de capturas: a cena inteira (A) contra a
## mesma cena com uma parte escondida (a queda toda, so o modelo, so o simbolo, so anel+brilho). Isso
## isola os pixels de cada parte sem depender de cor. Escreve o relatorio JSON (--report=<arquivo>,
## padrao out/d163/legibilidade.json), as capturas (out/d163/*.png), imprime "D163 LEGIBILIDADE OK" ou
## "D163 LEGIBILIDADE FAIL: ..." e sai com 0 (ok) ou 1 (falha). Contrato: tests/CONTRATO_visual_drops_d163.md.
##
## Medidas (px normalizados para 1080 linhas):
## - lado: maior lado da caixa dos pixels do modelo;
## - simbolo: area (px^2) e menor lado da caixa dos pixels do simbolo;
## - brilho_sobre_modelo: fracao dos pixels do modelo que mudam (> GLOW_DIFF) quando anel+brilho somem
##   (o brilho "engole" o modelo quando tinge boa parte dele);
## - cor: cor media (captura A) dos pixels do modelo + simbolo;
## - silhueta: mascara normalizada dos pixels do modelo (IoU entre armas e entre melhorias).

const Dh = preload("res://tests/_support/drops_d163.gd")
const Ih = preload("res://tests/_support/itens_d158.gd")

const MODE: String = "res://src/modes/kiting/kiting_mode.tscn"
const BASE_SETUP: Dictionary = {"level": "facil", "player_pos": [0, 0, 0], "map_seed": 1001,
	"day_night_start": 0.0, "enemies": [[-18, 0, -18]], "enemies_passive": true,
	"pickup_lifetime_seconds": 9999.0, "pickup_drop_chance": 0.0, "leveling": true, "loot": true,
	"chest_count": 0, "item_drop_chance": 0.0, "elite_chance": 0.0, "elite_chest_chance": 0.0}
const SETTLE_FRAMES: int = 90
## Diferenca RGB (max por canal) que conta como "pixel desta parte"; caixa de busca em volta da queda.
const DIFF_ON: float = 0.12
const GLOW_DIFF: float = 0.15
const BOX_HALF: float = 120.0
## Limites (px em 1080p).
const MIN_SIDE: Dictionary = {"arma": 48.0, "melhoria": 36.0, "item": 32.0}
const SMALL_SIDE: Dictionary = {"xp": Vector2(6.0, 26.0), "ouro": Vector2(8.0, 28.0)}
const MIN_SYMBOL_AREA: float = 250.0
const MIN_SYMBOL_SIDE: float = 16.0
const MAX_GLOW_OVER_MODEL: float = 0.25
const MAX_IOU_WEAPON: float = 0.8
const MAX_IOU_UPGRADE: float = 0.85
const MIN_COLOR_UPGRADE: float = 0.08
const MIN_COLOR_SMALL: float = 0.15
const SMALL_VS_ITEM_AREA: float = 0.5
const PASSIVES: PackedStringArray = ["concha_vital", "olho_de_coral", "seixo_saltitante", "tridente_partido"]

var _out_dir: String = ProjectSettings.globalize_path("res://").path_join("../out/d163")
var _report: String = ""
var _mode: Node
var _cam: Camera3D
var _scale: float = 1.0
var _fails: PackedStringArray = PackedStringArray()
## Armas ainda nao medidas (cada rodada de armas solta ate o tamanho do chao, max_items).
var _weapons_left: Array = []
var _shot: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--report="):
			_report = a.trim_prefix("--report=")
	if _report == "":
		_report = _out_dir.path_join("legibilidade.json")
	_out_dir = _report.get_base_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _run() -> void:
	var res: Dictionary = {}
	_weapons_left = Array(Dh.DROP_WEAPONS)
	var all: Array = []
	while not _weapons_left.is_empty():
		var before: int = _weapons_left.size()
		all.append_array(await _round(1))
		if _weapons_left.size() >= before:
			break
	all.append_array(await _round(2))
	for e: Variant in all:
		var d: Dictionary = e as Dictionary
		res["%s:%s" % [d["kind"], d["id"]]] = d
	_fails.append_array(check(res))
	var rep: Dictionary = {"ok": _fails.is_empty(), "failures": Array(_fails), "drops": _plain(res)}
	var f: FileAccess = FileAccess.open(_report, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()
	if _fails.is_empty():
		print("D163 LEGIBILIDADE OK")
	else:
		print("D163 LEGIBILIDADE FAIL: " + " | ".join(_fails))
	get_tree().quit(0 if _fails.is_empty() else 1)


## Tira as mascaras do relatorio (so numeros).
static func _plain(res: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in res:
		var d: Dictionary = (res[k] as Dictionary).duplicate()
		d.erase("sil")
		out[k] = d
	return out


func _new_mode() -> void:
	if _mode != null:
		_mode.queue_free()
		await get_tree().process_frame
	var setup: Dictionary = BASE_SETUP.duplicate(true)
	setup["unlocked_weapons"] = Array(Dh.WEAPONS)
	setup["unlocked_items"] = Array(Ih.ids())
	_mode = (load(MODE) as PackedScene).instantiate()
	_mode.call(&"scenario_setup", setup)
	_mode.set("auto_navigate", false)
	add_child(_mode)
	(_mode.call(&"get_player") as Node).call(&"grant_invulnerability", 3600.0)
	_cam = Dh.camera_of(_mode)
	await _frames(20)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Uma rodada: solta, congela, mede. Devolve a lista de medidas.
func _round(n: int) -> Array:
	await _new_mode()
	var pk: Node = _mode.call(&"get_pickups") as Node
	var drops: Array = []  # [{kind, id, root}]
	if pk == null or not pk.has_method("drop_item"):
		_fails.append("rodada %d: sem get_pickups()/drop_item" % n)
		return []
	if n == 1:
		var batch: Array = _weapons_left.slice(0, maxi(int(pk.call(&"get_count")), 1))
		_weapons_left = _weapons_left.slice(batch.size())
		for k: int in batch.size():
			var a: float = TAU * float(k) / float(batch.size()) + 0.3
			var i: int = int(pk.call(&"drop_item", str(batch[k]), cos(a) * 6.0, sin(a) * 6.0))
			if i >= 0:
				drops.append({"kind": "arma", "id": str(batch[k]), "src": [pk, "get_visual", i]})
			else:
				_fails.append("arma %s nao caiu" % batch[k])
	else:
		for k: int in Dh.UPGRADES.size():
			var a: float = TAU * float(k) / 3.0 + 0.3
			var i: int = int(pk.call(&"drop_item", Dh.UPGRADES[k], cos(a) * 5.0, sin(a) * 5.0))
			if i >= 0:
				drops.append({"kind": "melhoria", "id": Dh.UPGRADES[k], "src": [pk, "get_visual", i]})
			else:
				_fails.append("melhoria %s nao caiu" % Dh.UPGRADES[k])
		var lt: Node = _mode.call(&"get_loot") as Node if _mode.has_method("get_loot") else null
		if lt == null or not lt.has_method("drop_passive") or not lt.has_method("get_item_drop_visual"):
			_fails.append("fase 3: sem get_loot()/drop_passive/get_item_drop_visual (itens e moedas nao medidos)")
		else:
			for k: int in PASSIVES.size():
				var a: float = TAU * float(k) / 4.0 + 1.0
				lt.call(&"drop_passive", cos(a) * 8.0, sin(a) * 8.0, PASSIVES[k])
			await _frames(2)
			var listed: Array = lt.call(&"get_item_drops") as Array
			for i: int in listed.size():
				drops.append({"kind": "item", "id": str((listed[i] as Dictionary).get("id", "")), "src": [lt, "get_item_drop_visual", i]})
			if lt.has_method("drop_gold") and lt.has_method("get_coin_visual"):
				lt.call(&"drop_gold", -7.0, 2.0, 3.0)
				drops.append({"kind": "ouro", "id": "ouro", "src": [lt, "get_coin_visual", 0]})
			else:
				_fails.append("fase 3: sem drop_gold/get_coin_visual")
		var lv: Node = _mode.call(&"get_leveling") as Node if _mode.has_method("get_leveling") else null
		if lv == null or not lv.has_method("get_orb_visual"):
			_fails.append("fase 2: sem get_leveling()/get_orb_visual (orbe nao medido)")
		else:
			lv.call(&"drop_xp", 7.0, -2.0, 3.0)
			drops.append({"kind": "xp", "id": "xp", "src": [lv, "get_orb_visual", 0]})
	await _frames(SETTLE_FRAMES)
	_mode.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(3)
	var base: Image = await _capture()
	if base == null:
		_fails.append("rodada %d: sem captura (rode pelo shot.ps1, nao headless)" % n)
		return []
	_scale = 1080.0 / float(base.get_height())
	_shot += 1
	base.save_png(_out_dir.path_join("d163_rodada%d.png" % _shot))
	var out: Array = []
	for d: Dictionary in drops:
		var src: Array = d["src"]
		var root: Node3D = (src[0] as Node).call(StringName(src[1]), src[2]) as Node3D
		if root == null:
			_fails.append("%s %s: sem visual" % [d["kind"], d["id"]])
			continue
		out.append(await _measure_drop(base, str(d["kind"]), str(d["id"]), root))
	_mode.process_mode = Node.PROCESS_MODE_INHERIT
	return out


func _capture() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _model_of(root: Node3D) -> Node3D:
	if root.has_meta(Dh.META_MODEL):
		return root
	for n: Node in root.find_children("*", "Node3D", true, false):
		if n.has_meta(Dh.META_MODEL) and (n as Node3D).is_visible_in_tree():
			return n as Node3D
	return null


func _child(root: Node3D, nm: String) -> Node3D:
	for n: Node in root.find_children(nm, "Node3D", true, false):
		if (n as Node3D).is_visible_in_tree():
			return n as Node3D
	return null


## Pixels (na caixa) que mudam quando `nodes` somem: {mask: PackedByteArray, rect: Rect2i, diff: PackedFloat32Array}.
func _diff_hiding(base: Image, rect: Rect2i, nodes: Array) -> Dictionary:
	var was: Array[bool] = []
	for nd: Variant in nodes:
		was.append((nd as Node3D).visible)
		(nd as Node3D).visible = false
	var img: Image = await _capture()
	for k: int in nodes.size():
		(nodes[k] as Node3D).visible = was[k]
	var diff: PackedFloat32Array = PackedFloat32Array()
	diff.resize(rect.size.x * rect.size.y)
	for y: int in rect.size.y:
		for x: int in rect.size.x:
			var a: Color = base.get_pixel(rect.position.x + x, rect.position.y + y)
			var b: Color = img.get_pixel(rect.position.x + x, rect.position.y + y)
			diff[y * rect.size.x + x] = maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
	return {"diff": diff}


static func _mask_stats(diff: PackedFloat32Array, w: int, on: float) -> Dictionary:
	var x0: int = 1 << 30
	var y0: int = 1 << 30
	var x1: int = -1
	var y1: int = -1
	var n: int = 0
	for i: int in diff.size():
		if diff[i] > on:
			var x: int = i % w
			var y: int = i / w
			x0 = mini(x0, x)
			y0 = mini(y0, y)
			x1 = maxi(x1, x)
			y1 = maxi(y1, y)
			n += 1
	if n == 0:
		return {"n": 0, "w": 0, "h": 0}
	return {"n": n, "w": x1 - x0 + 1, "h": y1 - y0 + 1}


func _measure_drop(base: Image, kind: String, id: String, root: Node3D) -> Dictionary:
	var d: Dictionary = {"kind": kind, "id": id}
	var c: Vector2 = _cam.unproject_position(root.global_position + Vector3(0, 0.6, 0)) if _cam != null else Vector2.ZERO
	var half: int = int(BOX_HALF / _scale)
	var rect: Rect2i = Rect2i(int(c.x) - half, int(c.y) - half, half * 2, half * 2).intersection(
			Rect2i(0, 0, base.get_width(), base.get_height()))
	if rect.size.x <= 4 or rect.size.y <= 4:
		_fails.append("%s %s: fora da tela" % [kind, id])
		return d
	var w: int = rect.size.x
	var all: Dictionary = await _diff_hiding(base, rect, [root])
	var st_all: Dictionary = _mask_stats(all["diff"], w, DIFF_ON)
	d["area"] = float(st_all["n"]) * _scale * _scale
	d["lado_total"] = float(maxi(int(st_all["w"]), int(st_all["h"]))) * _scale
	var model: Node3D = _model_of(root)
	var model_diff: PackedFloat32Array = all["diff"]
	if model != null:
		model_diff = (await _diff_hiding(base, rect, [model]))["diff"]
	var st_m: Dictionary = _mask_stats(model_diff, w, DIFF_ON)
	d["lado"] = float(maxi(int(st_m["w"]), int(st_m["h"]))) * _scale
	d["tem_modelo"] = model != null
	var sym: Node3D = _child(root, Dh.NODE_SYMBOL)
	d["tem_simbolo"] = sym != null
	var sym_diff: PackedFloat32Array = PackedFloat32Array()
	if sym != null:
		sym_diff = (await _diff_hiding(base, rect, [sym]))["diff"]
		var st_s: Dictionary = _mask_stats(sym_diff, w, DIFF_ON)
		d["simbolo_area"] = float(st_s["n"]) * _scale * _scale
		d["simbolo_lado_min"] = float(mini(int(st_s["w"]), int(st_s["h"]))) * _scale
	var glow: Array = []
	for nm: String in ["Ring", "Halo"]:
		var g: Node3D = _child(root, nm)
		if g != null:
			glow.append(g)
	d["brilho_sobre_modelo"] = 0.0
	if not glow.is_empty() and int(st_m["n"]) > 0:
		var gd: PackedFloat32Array = (await _diff_hiding(base, rect, glow))["diff"]
		var hit: int = 0
		for i: int in model_diff.size():
			if model_diff[i] > DIFF_ON and gd[i] > GLOW_DIFF:
				hit += 1
		d["brilho_sobre_modelo"] = float(hit) / float(int(st_m["n"]))
	# cor media e silhueta dos pixels do modelo (+ simbolo)
	var s: Vector3 = Vector3.ZERO
	var k: int = 0
	var tris: PackedVector2Array = PackedVector2Array()
	for i: int in model_diff.size():
		var on_m: bool = model_diff[i] > DIFF_ON
		var on_s: bool = not sym_diff.is_empty() and sym_diff[i] > DIFF_ON
		if on_m or on_s:
			var px: Color = base.get_pixel(rect.position.x + i % w, rect.position.y + i / w)
			s += Vector3(px.r, px.g, px.b)
			k += 1
		if on_m:
			var p: Vector2 = Vector2(float(i % w), float(i / w))
			tris.append_array(PackedVector2Array([p, p + Vector2(1, 0), p + Vector2(0, 1),
				p + Vector2(1, 0), p + Vector2(1, 1), p + Vector2(0, 1)]))
	if k > 0:
		s /= float(k)
	d["cor"] = [s.x, s.y, s.z]
	d["sil"] = Dh.silhouette(tris)
	d["aspecto"] = Dh.aspect(tris)
	print("D163 %s %s lado=%.1f area=%.0f simbolo=%s brilho=%.2f" % [kind, id, d["lado"], d["area"],
		str(d.get("simbolo_area", "-")), d["brilho_sobre_modelo"]])
	return d


static func _col(d: Dictionary) -> Color:
	var a: Array = d.get("cor", [0, 0, 0]) as Array
	return Color(float(a[0]), float(a[1]), float(a[2]))


## Falhas das medidas (chave "tipo:id") contra os limites do contrato.
static func check(res: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var min_item_area: float = INF
	for key: String in res:
		var d: Dictionary = res[key]
		var kind: String = str(d["kind"])
		if not d.has("lado"):
			continue
		if MIN_SIDE.has(kind):
			min_item_area = minf(min_item_area, float(d["area"]))
			if not bool(d.get("tem_modelo", false)):
				out.append("%s: sem no com meta 'modelo'" % key)
			if float(d["lado"]) < float(MIN_SIDE[kind]):
				out.append("%s: modelo com %.1f px de maior lado (< %.0f em 1080p)" % [key, float(d["lado"]), float(MIN_SIDE[kind])])
			if float(d["brilho_sobre_modelo"]) > MAX_GLOW_OVER_MODEL:
				out.append("%s: anel/brilho tinge %.0f %% do modelo (> %.0f %%)" % [key, float(d["brilho_sobre_modelo"]) * 100.0, MAX_GLOW_OVER_MODEL * 100.0])
			if kind != "arma":
				if not bool(d.get("tem_simbolo", false)):
					out.append("%s: sem simbolo no topo" % key)
				elif float(d.get("simbolo_area", 0.0)) < MIN_SYMBOL_AREA or float(d.get("simbolo_lado_min", 0.0)) < MIN_SYMBOL_SIDE:
					out.append("%s: simbolo ilegivel de cima (%.0f px2, lado %.1f px)" % [key, float(d.get("simbolo_area", 0.0)), float(d.get("simbolo_lado_min", 0.0))])
		elif SMALL_SIDE.has(kind):
			var lim: Vector2 = SMALL_SIDE[kind]
			var side: float = float(d["lado_total"])
			if side < lim.x or side > lim.y:
				out.append("%s: %.1f px de lado fora de [%.0f, %.0f]" % [key, side, lim.x, lim.y])
	for key: String in res:
		var d: Dictionary = res[key]
		if SMALL_SIDE.has(str(d["kind"])) and d.has("area") and min_item_area < INF:
			if float(d["area"]) > SMALL_VS_ITEM_AREA * min_item_area:
				out.append("%s: area %.0f px2 nao e bem menor que a de um item (%.0f)" % [key, float(d["area"]), min_item_area])
	var keys: Array = res.keys()
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Dictionary = res[keys[i]]
			var b: Dictionary = res[keys[j]]
			if str(a["kind"]) != str(b["kind"]) or not a.has("sil") or not b.has("sil"):
				continue
			var kind: String = str(a["kind"])
			if kind == "arma":
				if Dh.same_shape(a["sil"], float(a["aspecto"]), b["sil"], float(b["aspecto"]), MAX_IOU_WEAPON):
					out.append("%s e %s: silhuetas parecidas na tela (IoU %.2f > %.2f, proporcoes %.1f e %.1f)" % [keys[i], keys[j],
						Dh.iou(a["sil"], b["sil"]), MAX_IOU_WEAPON, float(a["aspecto"]), float(b["aspecto"])])
			elif kind == "melhoria":
				var v2: float = Dh.iou(a["sil"], b["sil"])
				var cd: float = Dh.rgb_dist(_col(a), _col(b))
				if Dh.same_shape(a["sil"], float(a["aspecto"]), b["sil"], float(b["aspecto"]), MAX_IOU_UPGRADE) and cd < MIN_COLOR_UPGRADE:
					out.append("%s e %s: mesma forma (IoU %.2f) e mesma cor (%.2f) na tela" % [keys[i], keys[j], v2, cd])
	if res.has("xp:xp") and res.has("ouro:ouro"):
		var cd2: float = Dh.rgb_dist(_col(res["xp:xp"]), _col(res["ouro:ouro"]))
		if cd2 < MIN_COLOR_SMALL:
			out.append("orbe e moeda com a mesma cor na tela (%.2f < %.2f)" % [cd2, MIN_COLOR_SMALL])
	return out
