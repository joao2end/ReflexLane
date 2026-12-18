extends "res://tests/_support/progress_test.gd"
## D-155: cursor proprio do jogo (padrao e alvo) e opcao do marcador de clique.
## Contrato: tests/CONTRATO_cursor_d155.md. Aqui: dados (cursor_clique.tres), texturas do cursor
## geradas por codigo (paleta da D-137, arte propria D-013), ponto ativo, tamanho legivel em 720p e
## 1080p, cache (D-002), cursor aplicado no menu, CursorSettings e o toggle nas Opcoes.
## O comportamento na partida (alvo sobre inimigo, pausa, marcadores) esta em
## tests/controles/test_marcador_clique_d155.gd.

const PARAMS_SCRIPT: String = "res://src/core/click_feedback_params.gd"
const DATA: String = "res://data/cursor_clique.tres"
const CURSOR: String = "res://src/core/game_cursor.gd"
const SETTINGS: String = "res://src/core/cursor_settings.gd"
const OPTIONS: String = "res://src/ui/opcoes.tscn"
const THEME: String = "res://data/hud_tema.tres"
const STATE_DEFAULT: String = "padrao"
const STATE_TARGET: String = "alvo"
## D-137 (hud_tema.tres): creme do texto e verde-folha do destaque.
const CREME: Color = Color("#f2ead3")
const FOLHA: Color = Color("#9fd36b")
const COLOR_TOL: float = 0.06
## Pixel "perto" de uma cor do cursor (antialias e sombra deixam margem).
const PIXEL_TOL: float = 0.14
const OPAQUE_ALPHA: float = 0.5
const CURSOR_METHODS: Array[String] = [
	"size_for_height", "get_texture", "get_hotspot", "apply", "get_applied_state",
	"get_applied_size", "get_applied_texture", "reset_to_default",
]
const SETTINGS_METHODS: Array[String] = [
	"set_default_path", "get_default_path", "shared", "reload", "save", "is_marker_enabled",
	"set_marker_enabled",
]

var _settings_path: String = ""


func before_each() -> void:
	super.before_each()
	_settings_path = unique_user_path("test_cursor_d155", "cfg")
	var s: GDScript = _script_or_null(SETTINGS)
	if s != null and s.has_method("set_default_path"):
		s.call(&"set_default_path", _settings_path)


func after_each() -> void:
	var s: GDScript = _script_or_null(SETTINGS)
	if s != null and s.has_method("set_default_path"):
		s.call(&"set_default_path", "")
	if _settings_path != "" and FileAccess.file_exists(_settings_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_settings_path))
	var c: GDScript = _script_or_null(CURSOR)
	if c != null and c.has_method("reset_to_default"):
		c.call(&"reset_to_default")
	super.after_each()


# --- helpers -----------------------------------------------------------------

func _script_or_null(path: String) -> GDScript:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as GDScript


func _params() -> Resource:
	if need_script(PARAMS_SCRIPT) == null:
		return null
	if not ResourceLoader.exists(DATA):
		fail_test("contrato: falta o recurso %s" % DATA)
		return null
	var r: Resource = load(DATA)
	if r == null or r.get_script() == null or (r.get_script() as Script).resource_path != PARAMS_SCRIPT:
		fail_test("contrato: %s precisa usar o script %s" % [DATA, PARAMS_SCRIPT])
		return null
	return r


func _cursor() -> GDScript:
	var s: GDScript = need_script(CURSOR)
	if s == null:
		return null
	for m: String in CURSOR_METHODS:
		if not s.has_method(m):
			fail_test("contrato: GameCursor precisa do metodo estatico %s()" % m)
			return null
	return s


func _settings() -> GDScript:
	var s: GDScript = need_script(SETTINGS)
	if s == null:
		return null
	for m: String in SETTINGS_METHODS:
		if not s.has_method(m):
			fail_test("contrato: CursorSettings precisa do metodo %s()" % m)
			return null
	return s


static func _near(a: Color, b: Color, tol: float) -> bool:
	return absf(a.r - b.r) <= tol and absf(a.g - b.g) <= tol and absf(a.b - b.b) <= tol


static func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## {opaque, total, near: {nome: contagem}} da imagem, para as cores pedidas.
static func _census(img: Image, colors: Dictionary) -> Dictionary:
	var near: Dictionary = {}
	for k: String in colors:
		near[k] = 0
	var opaque: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a <= OPAQUE_ALPHA:
				continue
			opaque += 1
			for k: String in colors:
				if _near(c, colors[k] as Color, PIXEL_TOL):
					near[k] = int(near[k]) + 1
	return {"opaque": opaque, "total": img.get_width() * img.get_height(), "near": near}


func _image(c: GDScript, state: String, size: int) -> Image:
	var tex: Texture2D = c.call(&"get_texture", state, size) as Texture2D
	if tex == null:
		fail_test("contrato: get_texture(%s, %d) devolveu nulo" % [state, size])
		return null
	var img: Image = tex.get_image()
	if img == null:
		fail_test("contrato: textura do cursor %s sem imagem" % state)
		return null
	if img.is_compressed():
		img.decompress()
	return img


# === dados ===================================================================

func test_dados_do_cursor_e_do_marcador_nas_faixas() -> void:
	var r: Resource = _params()
	if r == null:
		return
	var ranges: Dictionary = {
		"cursor_size_1080": [32.0, 64.0], "cursor_min_size": [24.0, 48.0],
		"marker_duration_s": [0.2, 0.8], "marker_radius_m": [0.25, 0.9],
		"marker_end_scale": [0.2, 0.8], "marker_alpha": [0.5, 0.95], "marker_lift_m": [0.01, 0.1],
	}
	for k: String in ranges:
		var v: float = num(r, k)
		var lim: Array = ranges[k]
		assert_between(v, float(lim[0]), float(lim[1]), "%s dentro da faixa do contrato" % k)
	assert_true(num(r, "cursor_min_size") <= num(r, "cursor_size_1080"), "minimo <= tamanho em 1080p")


func test_cores_na_paleta_d137_e_ataque_quente() -> void:
	var r: Resource = _params()
	if r == null:
		return
	for k: String in ["cor_contorno", "cor_sombra", "cor_mover", "cor_ataque"]:
		if not need_prop(r, k):
			return
	var contorno: Color = r.get("cor_contorno")
	var mover: Color = r.get("cor_mover")
	var ataque: Color = r.get("cor_ataque")
	var sombra: Color = r.get("cor_sombra")
	assert_true(_near(contorno, CREME, COLOR_TOL), "contorno creme da D-137 (#f2ead3), veio %s" % contorno.to_html(false))
	assert_true(_near(mover, FOLHA, COLOR_TOL), "mover = verde-folha da heroina (#9fd36b), veio %s" % mover.to_html(false))
	assert_true(ataque.r >= 0.75 and ataque.g <= 0.55 and ataque.b <= 0.45,
		"ataque em tom quente/vermelho, veio %s" % ataque.to_html(false))
	assert_lte(_luma(sombra), 0.25, "sombra escura")
	assert_false(_near(ataque, mover, 0.3), "ataque e mover bem diferentes")
	# Mesmas cores do tema do HUD (fonte unica da paleta aprovada).
	if ResourceLoader.exists(THEME):
		var t: Resource = load(THEME)
		assert_true(_near(mover, t.get("destaque") as Color, COLOR_TOL), "mover = destaque do hud_tema")
		assert_true(_near(contorno, t.get("texto") as Color, COLOR_TOL), "contorno = texto do hud_tema")


# === cursor ==================================================================

func test_tamanho_legivel_em_720p_e_1080p() -> void:
	var c: GDScript = _cursor()
	if c == null:
		return
	var s720: int = int(c.call(&"size_for_height", 720))
	var s1080: int = int(c.call(&"size_for_height", 1080))
	var s2160: int = int(c.call(&"size_for_height", 2160))
	assert_between(s720, 24, 48, "cursor legivel em 1280x720")
	assert_between(s1080, 32, 64, "cursor legivel em 1920x1080")
	assert_gte(s1080, s720, "nao encolhe com a janela maior")
	assert_gte(s2160, s1080, "nao encolhe em 4K")
	assert_lte(s2160, 128, "abaixo do limite do Godot (256) com folga")


func test_textura_padrao_e_seta_creme_e_folha() -> void:
	var c: GDScript = _cursor()
	var r: Resource = _params()
	if c == null or r == null:
		return
	for h: int in [720, 1080]:
		var size: int = int(c.call(&"size_for_height", h))
		var img: Image = _image(c, STATE_DEFAULT, size)
		if img == null:
			return
		assert_eq(img.get_width(), size, "lado = size_for_height(%d)" % h)
		assert_eq(img.get_height(), size, "textura quadrada")
		var cen: Dictionary = _census(img, {"contorno": r.get("cor_contorno"), "mover": r.get("cor_mover"), "ataque": r.get("cor_ataque")})
		var op: int = int(cen["opaque"])
		var tot: int = int(cen["total"])
		assert_between(float(op) / tot, 0.04, 0.75, "padrao %dp: parte opaca de uma seta (nem vazio, nem quadrado cheio)" % h)
		if op == 0:
			return
		var near: Dictionary = cen["near"]
		assert_gte(float(near["contorno"]) / op, 0.05, "padrao %dp: contorno creme visivel" % h)
		assert_gte(float(near["mover"]) / op, 0.05, "padrao %dp: miolo verde-folha visivel" % h)
		assert_eq(int(near["ataque"]), 0, "padrao %dp: sem a cor de ataque" % h)


func test_textura_alvo_e_mira_quente() -> void:
	var c: GDScript = _cursor()
	var r: Resource = _params()
	if c == null or r == null:
		return
	for h: int in [720, 1080]:
		var size: int = int(c.call(&"size_for_height", h))
		var img: Image = _image(c, STATE_TARGET, size)
		if img == null:
			return
		assert_eq(img.get_width(), size)
		assert_eq(img.get_height(), size)
		var cen: Dictionary = _census(img, {"contorno": r.get("cor_contorno"), "mover": r.get("cor_mover"), "ataque": r.get("cor_ataque")})
		var op: int = int(cen["opaque"])
		assert_between(float(op) / int(cen["total"]), 0.04, 0.75, "alvo %dp: mira, nao quadrado cheio" % h)
		if op == 0:
			return
		var near: Dictionary = cen["near"]
		assert_gte(float(near["ataque"]) / op, 0.10, "alvo %dp: mira na cor quente de ataque" % h)
		assert_eq(int(near["mover"]), 0, "alvo %dp: sem o verde de mover" % h)
	var a: Image = _image(c, STATE_DEFAULT, 48)
	var b: Image = _image(c, STATE_TARGET, 48)
	if a != null and b != null:
		assert_ne(a.get_data(), b.get_data(), "os dois estados sao desenhos diferentes")


func test_ponto_ativo_na_ponta_da_seta_e_no_centro_da_mira() -> void:
	var c: GDScript = _cursor()
	if c == null:
		return
	for size: int in [int(c.call(&"size_for_height", 720)), int(c.call(&"size_for_height", 1080))]:
		var hd: Vector2 = c.call(&"get_hotspot", STATE_DEFAULT, size)
		assert_between(hd.x, 0.0, size * 0.2, "padrao: ponto ativo na ponta (x), lado %d" % size)
		assert_between(hd.y, 0.0, size * 0.2, "padrao: ponto ativo na ponta (y), lado %d" % size)
		var img: Image = _image(c, STATE_DEFAULT, size)
		if img != null:
			var best: float = 0.0
			for dy: int in range(-2, 3):
				for dx: int in range(-2, 3):
					var px: int = clampi(int(hd.x) + dx, 0, size - 1)
					var py: int = clampi(int(hd.y) + dy, 0, size - 1)
					best = maxf(best, img.get_pixel(px, py).a)
			assert_gt(best, OPAQUE_ALPHA, "padrao: a ponta desenhada fica no ponto ativo (lado %d)" % size)
		var ht: Vector2 = c.call(&"get_hotspot", STATE_TARGET, size)
		assert_almost_eq(ht.x, size * 0.5, 1.01, "alvo: ponto ativo no centro (x), lado %d" % size)
		assert_almost_eq(ht.y, size * 0.5, 1.01, "alvo: ponto ativo no centro (y), lado %d" % size)


func test_textura_em_cache_e_aplicar_registra_o_estado() -> void:
	var c: GDScript = _cursor()
	if c == null:
		return
	var t1: Texture2D = c.call(&"get_texture", STATE_TARGET, 40) as Texture2D
	var t2: Texture2D = c.call(&"get_texture", STATE_TARGET, 40) as Texture2D
	assert_not_null(t1)
	assert_true(is_same(t1, t2), "D-002: a mesma textura volta do cache (nada refeito)")
	c.call(&"apply", STATE_TARGET, 1080)
	assert_eq(str(c.call(&"get_applied_state")), STATE_TARGET)
	assert_eq(int(c.call(&"get_applied_size")), int(c.call(&"size_for_height", 1080)))
	var applied: Texture2D = c.call(&"get_applied_texture") as Texture2D
	c.call(&"apply", STATE_TARGET, 1080)
	assert_true(is_same(applied, c.call(&"get_applied_texture")), "aplicar de novo o mesmo estado nao refaz a textura")
	c.call(&"apply", STATE_DEFAULT, 720)
	assert_eq(str(c.call(&"get_applied_state")), STATE_DEFAULT)
	assert_eq(int(c.call(&"get_applied_size")), int(c.call(&"size_for_height", 720)))
	c.call(&"apply", STATE_TARGET, 720)
	c.call(&"reset_to_default")
	assert_eq(str(c.call(&"get_applied_state")), STATE_DEFAULT, "reset_to_default volta ao padrao")


func test_cursor_usa_set_custom_mouse_cursor() -> void:
	var c: GDScript = _cursor()
	if c == null:
		return
	assert_true(c.source_code.contains("set_custom_mouse_cursor"),
		"o cursor do jogo e aplicado com Input.set_custom_mouse_cursor (visivel no jogo real)")
	assert_true(c.source_code.contains("CURSOR_ARROW"), "substitui a seta do sistema (Input.CURSOR_ARROW)")


func test_menu_aplica_o_cursor_padrao_ao_abrir() -> void:
	var c: GDScript = _cursor()
	if c == null:
		return
	c.call(&"apply", STATE_TARGET, 720)
	var m: Node = spawn_nav(MENU)
	if m == null:
		return
	await wait_process_frames(3)
	assert_eq(str(c.call(&"get_applied_state")), STATE_DEFAULT, "o menu deixa o cursor do jogo no padrao")
	assert_not_null(c.call(&"get_applied_texture"), "o menu aplicou uma textura de cursor")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "o ponteiro continua visivel")


# === opcao do marcador =======================================================

func test_cursor_settings_padrao_ligado_salva_e_rele() -> void:
	var s: GDScript = _settings()
	if s == null:
		return
	assert_eq(str(s.get_script_constant_map().get("DEFAULT_PATH", "")), "user://cursor.cfg")
	assert_eq(str(s.call(&"get_default_path")), _settings_path, "o teste usa um arquivo isolado")
	var a: Object = s.call(&"shared")
	assert_not_null(a)
	assert_true(is_same(a, s.call(&"shared")), "shared() devolve sempre a mesma instancia")
	assert_true(bool(a.call(&"is_marker_enabled")), "marcador ligado por padrao")
	a.call(&"set_marker_enabled", false)
	assert_true(bool(a.call(&"save")))
	s.call(&"set_default_path", _settings_path)  # descarta a instancia: relida do arquivo
	var b: Object = s.call(&"shared")
	assert_false(is_same(a, b), "set_default_path descarta a instancia compartilhada")
	assert_false(bool(b.call(&"is_marker_enabled")), "desligado foi salvo e relido")


func test_opcoes_tem_o_toggle_do_marcador_sem_mudar_a_contagem_grafica() -> void:
	var s: GDScript = _settings()
	if s == null:
		return
	var shared: Object = s.call(&"shared")
	shared.call(&"set_marker_enabled", false)
	shared.call(&"save")
	var o: Node = spawn_nav(OPTIONS)
	if o == null or not need_method(o, "get_marker_toggle"):
		return
	await wait_process_frames(2)
	var b: CheckButton = o.call(&"get_marker_toggle") as CheckButton
	if b == null:
		fail_test("contrato: get_marker_toggle() precisa devolver um CheckButton")
		return
	assert_true(b.text.to_lower().contains("marcador"), "texto do toggle fala do marcador (veio '%s')" % b.text)
	assert_false(b.button_pressed, "comeca no valor salvo (desligado)")
	assert_true(b.is_visible_in_tree() and not b.disabled, "toggle visivel e habilitado")
	# A D-063/D-139/D-143 contam um CheckButton publico por chave de GraphicsSettings.
	var public_checks: int = 0
	var stack: Array[Node] = [o]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CheckButton:
			public_checks += 1
		stack.append_array(n.get_children())
	assert_eq(public_checks, GraphicsSettings.KEYS.size(),
		"o toggle do marcador e filho interno (como o das metricas, D-150): contagem publica inalterada")
	b.button_pressed = true
	assert_true(bool(s.call(&"shared").call(&"is_marker_enabled")), "alternar liga na hora")
	s.call(&"set_default_path", _settings_path)
	assert_true(bool(s.call(&"shared").call(&"is_marker_enabled")), "e grava no arquivo")
