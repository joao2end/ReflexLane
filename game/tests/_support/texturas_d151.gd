extends RefCounted
## D-151 (texturas fotograficas do Poly Haven, CC0: tipos de terreno no chao andavel e rochas):
## apoio estatico dos testes (tests/CONTRATO_terrenos_d151.md). Nao e teste. Uso:
## const Tex = preload("res://tests/_support/texturas_d151.gd").

## compress/mode aceitos: 2 = VRAM Compressed, 4 = Basis Universal (os dois com mipmaps na GPU).
const VRAM_MODES: Array[int] = [2, 4]
const TEX_SIZE: Vector2i = Vector2i(1024, 2048)
## Meta que um Texture2DArray montado a partir das texturas importadas carrega: os resource_path das
## camadas, na ordem das camadas (assim o teste sabe que textura esta em cada camada).
const META_LAYER_PATHS: StringName = &"layer_paths"
## Limite de samplers por shader (D-002 e portabilidade: Texture2DArray em vez de 1 sampler por mapa).
const MAX_SAMPLERS: int = 12

const LUMA_W: Vector3 = Vector3(0.2126, 0.7152, 0.0722)


static func luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


static func mean(v: Array) -> float:
	var s: float = 0.0
	for x: Variant in v:
		s += float(x)
	return s / float(maxi(v.size(), 1))


static func std(v: PackedFloat32Array) -> float:
	var m: float = 0.0
	for x: float in v:
		m += x
	m /= float(maxi(v.size(), 1))
	var s: float = 0.0
	for x: float in v:
		s += (x - m) * (x - m)
	return sqrt(s / float(maxi(v.size(), 1)))


static func median(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var c: Array = v.duplicate()
	c.sort()
	return float(c[c.size() / 2])


## Passa-alta de uma grade n x n de lumas (luma menos a media dos 4 vizinhos, pontos internos).
static func highpass(l: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for j: int in range(1, n - 1):
		for i: int in range(1, n - 1):
			var k: int = j * n + i
			out.append(l[k] - (l[k - 1] + l[k + 1] + l[k - n] + l[k + n]) * 0.25)
	return out


## Passa-alta so ao longo de um eixo (0 = ao longo de i, 1 = ao longo de j): luma menos a media dos
## 2 vizinhos naquele eixo. Textura esticada num eixo fica lisa nele (desvio pequeno).
static func highpass_axis(l: PackedFloat32Array, n: int, axis: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var d: int = 1 if axis == 0 else n
	for j: int in range(1, n - 1):
		for i: int in range(1, n - 1):
			var k: int = j * n + i
			out.append(l[k] - (l[k - d] + l[k + d]) * 0.5)
	return out


## Problemas de importacao de `path` (textura do Poly Haven copiada para game/assets). `normal` = mapa
## normal (nor_gl, convencao OpenGL do Godot).
static func import_problems(path: String, normal: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	if not FileAccess.file_exists(path):
		out.append("falta %s" % path)
		return out
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path + ".import") != OK:
		out.append("%s sem .import" % path)
		return out
	if str(cfg.get_value("remap", "importer", "")) != "texture":
		out.append("%s: importer '%s' (esperado 'texture'; o Texture2DArray, se houver, e montado a partir delas)" % [path.get_file(), cfg.get_value("remap", "importer", "")])
	if not bool(cfg.get_value("params", "mipmaps/generate", false)):
		out.append("%s: sem mipmaps (D-002)" % path.get_file())
	if not VRAM_MODES.has(int(cfg.get_value("params", "compress/mode", 0))):
		out.append("%s: compress/mode %d (D-002: 2 VRAM ou 4 Basis)" % [path.get_file(), int(cfg.get_value("params", "compress/mode", 0))])
	var nm: int = int(cfg.get_value("params", "compress/normal_map", 0))
	if normal and nm != 1:
		out.append("%s: mapa normal sem compress/normal_map=1" % path.get_file())
	if not normal and nm == 1:
		out.append("%s: nao e normal map (compress/normal_map=1)" % path.get_file())
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		out.append("%s nao carrega como Texture2D" % path)
	elif tex.get_width() < TEX_SIZE.x or tex.get_width() > TEX_SIZE.y:
		out.append("%s: largura %d fora de [%d, %d]" % [path.get_file(), tex.get_width(), TEX_SIZE.x, TEX_SIZE.y])
	return out


## Texto de credito de uma pasta (CREDITOS.md e/ou LICENSE.txt).
static func credit_text(dir: String) -> String:
	var text: String = ""
	for f: String in ["CREDITOS.md", "LICENSE.txt"]:
		var p: String = dir.path_join(f)
		if FileAccess.file_exists(p):
			text += FileAccess.get_file_as_string(p)
	return text


## resource_path das texturas ligadas a um ShaderMaterial: Texture2D direto, ou as camadas de um
## Texture2DArray (meta META_LAYER_PATHS, PackedStringArray na ordem das camadas).
static func bound_paths(mat: ShaderMaterial) -> PackedStringArray:
	var out: PackedStringArray = []
	if mat == null or mat.shader == null:
		return out
	for u: Dictionary in mat.shader.get_shader_uniform_list():
		var v: Variant = mat.get_shader_parameter(StringName(str(u["name"])))
		if v is Texture2D and (v as Texture2D).resource_path != "":
			out.append((v as Texture2D).resource_path)
		elif v is Texture2DArray:
			var arr: Texture2DArray = v
			if arr.has_meta(META_LAYER_PATHS):
				var lp: PackedStringArray = PackedStringArray(arr.get_meta(META_LAYER_PATHS))
				if lp.size() == arr.get_layers():
					out.append_array(lp)
	return out


## Numero de uniforms sampler do shader (texturas).
static func sampler_count(sh: Shader) -> int:
	var n: int = 0
	if sh == null:
		return 0
	for u: Dictionary in sh.get_shader_uniform_list():
		if int(u.get("type", 0)) == TYPE_OBJECT:
			n += 1
	return n


## Texto do shader sem comentarios (para procurar escritas em ALBEDO/NORMAL_MAP/EMISSION).
static func code_without_comments(code: String) -> String:
	var re: RegEx = RegEx.new()
	re.compile("(?s)/\\*.*?\\*/")
	var c: String = re.sub(code, "", true)
	re.compile("//[^\\n]*")
	return re.sub(c, "", true)


## O shader escreve `builtin` (ex.: "EMISSION =" ou "EMISSION +=").
static func writes(code: String, builtin: String) -> bool:
	var re: RegEx = RegEx.new()
	re.compile("\\b%s\\s*[-+*/]?=[^=]" % builtin)
	return re.search(code_without_comments(code)) != null
