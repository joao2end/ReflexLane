extends RefCounted
## D-104 (estilo visual B: ruinas bioluminescentes): apoio estatico dos testes do estilo no
## Kiting (tests/visual/test_estilo_b_kiting.gd) e no Reflexo (tests/visual/test_estilo_b_reflexo.gd).
## Nao e teste. Uso: const Estilo = preload("res://tests/_support/estilo_d104.gd").
## Contrato: tests/CONTRATO_estilo_b.md. Headless: so objetos (materiais, luzes, malhas), nunca pixels.

## Cores novas da D-104 (hex exato em art/palette.json).
const PEDRA_CHAO_HEX: String = "#1d2a33"
const PEDRA_BLOCO_HEX: String = "#3a4656"
## Luz da D-104.
const LUAR: Color = Color("#a9c2ff")
const LUZ_QUENTE: Color = Color("#ffd9a0")
## Cores que a D-104 nao muda (times, alcance, dano, vida).
const UNCHANGED: Dictionary = {
	"time_aliado": "#4aa8ff", "time_inimigo": "#ff5a4e", "alcance": "#7fe3ff", "dano": "#ff3d3d",
	"vida": "#5be37a", "agua_base": "#2fd6c8", "cristal_acento": "#9b6cf2", "planta_acento": "#f27eb8",
}

## Nome do no da luz quente que segue a heroina (OmniLight3D, em qualquer lugar do modo).
const HERO_LIGHT: String = "LuzHeroina"
const SUN: String = "Sol"
## Distancia RGB maxima para "a cor e esta".
const COLOR_TOL: float = 0.06
## Luar fraco: energia da DirectionalLight3D "Sol".
const MOON_ENERGY_MIN: float = 0.15
const MOON_ENERGY_MAX: float = 0.8
## Sombras suaves.
const MOON_BLUR_MIN: float = 1.5
## Luz quente: alcance = raio de visao +- isto (fracao); energia.
const HERO_RANGE_TOL: float = 0.2
const HERO_ENERGY_MAX: float = 3.0
## Segue a heroina: XZ a ate isto (m) dela, acima dela entre estes limites (m).
const HERO_FOLLOW_XZ: float = 0.5
const HERO_MIN_UP: float = 0.3
const HERO_MAX_UP: float = 5.0
## Noite: luminancia maxima das cores do ceu.
const NIGHT_SKY_LUMA: float = 0.25
## Glow leve.
const GLOW_INTENSITY_MAX: float = 1.0
const GLOW_BLOOM_MAX: float = 0.1
## Rim na cor do time: matiz +- isto, forca (0, RIM_STRENGTH_MAX].
const RIM_HUE_TOL: float = 0.04
const RIM_STRENGTH_MAX: float = 1.0
const RIM_COLOR_PARAM: StringName = &"rim_color"
const RIM_STRENGTH_PARAM: StringName = &"rim_strength"
## Emissao "ciano agua" / "violeta cristal" / "rosa planta": matiz +- isto, saturacao minima.
const EMIT_HUE_TOL: float = 0.03
const EMIT_MIN_SAT: float = 0.35
## Violeta (neon antigo e cristal): qualquer matiz a menos disto do violeta conta como violeta.
const VIOLET_HUE_TOL: float = 0.08
const SAT_COLORED: float = 0.25
## Emissao abaixo disto (max(rgb) x energia) conta como "nao emite".
const EMIT_EPS: float = 0.02


# --- cores ------------------------------------------------------------------------------------

static func pedra_chao() -> Color:
	return Color(PEDRA_CHAO_HEX)


static func pedra_bloco() -> Color:
	return Color(PEDRA_BLOCO_HEX)


static func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func hue_gap(a: Color, b: Color) -> float:
	var g: float = absf(a.h - b.h)
	return minf(g, 1.0 - g)


## A cor (emissao) e da familia de `ref`: matiz perto e saturada.
static func same_family(c: Color, ref: Color, tol: float = EMIT_HUE_TOL) -> bool:
	return c.s >= EMIT_MIN_SAT and hue_gap(c, ref) <= tol


static func is_violet(c: Color) -> bool:
	return c.s >= SAT_COLORED and (hue_gap(c, Palette.CRISTAL_ACENTO) <= VIOLET_HUE_TOL
		or hue_gap(c, Palette.VAZIO_BASE) <= VIOLET_HUE_TOL)


## Brilho HDR da emissao de um material (0 se nao emite ou nao e BaseMaterial3D).
static func emission_level(mat: Material) -> float:
	var b: BaseMaterial3D = mat as BaseMaterial3D
	if b == null or not b.emission_enabled:
		return 0.0
	var c: Color = b.emission
	return maxf(c.r, maxf(c.g, c.b)) * b.emission_energy_multiplier


## Le art/palette.json ({} se faltar).
static func palette_json() -> Dictionary:
	var path: String = ProjectSettings.globalize_path("res://").path_join("..").path_join("art/palette.json").simplify_path()
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


# --- parametros de shader ---------------------------------------------------------------------

## Uniforms declarados no codigo do shader: {nome: {type: "vec4"..., default: Variant ou null}}.
## Le o texto (o servidor de render "dummy" do headless nao lista uniforms nem padroes).
static func shader_uniforms(shader: Shader) -> Dictionary:
	var out: Dictionary = {}
	if shader == null:
		return out
	var re: RegEx = RegEx.new()
	re.compile(r"uniform\s+(\w+)\s+(\w+)\s*(?::[^=;]*)?(?:=\s*([^;]+))?;")
	for mt: RegExMatch in re.search_all(shader.code):
		var typ: String = mt.get_string(1)
		var def: String = mt.get_string(3).strip_edges()
		out[mt.get_string(2)] = {"type": typ, "default": _parse_default(typ, def)}
	return out


static func _parse_default(typ: String, def: String) -> Variant:
	if def == "":
		return null
	var nums: PackedFloat64Array = PackedFloat64Array()
	var re: RegEx = RegEx.new()
	re.compile(r"-?\d*\.?\d+(?:[eE]-?\d+)?")
	var body: String = def
	var open: int = def.find("(")
	if open >= 0:
		body = def.substr(open + 1)
	for mt: RegExMatch in re.search_all(body):
		nums.append(float(mt.get_string()))
	match typ:
		"float":
			return nums[0] if nums.size() > 0 else null
		"int":
			return int(nums[0]) if nums.size() > 0 else null
		"bool":
			return def == "true"
		"vec3":
			if nums.size() == 1:
				return Color(nums[0], nums[0], nums[0])
			return Color(nums[0], nums[1], nums[2]) if nums.size() >= 3 else null
		"vec4":
			if nums.size() == 1:
				return Color(nums[0], nums[0], nums[0], nums[0])
			return Color(nums[0], nums[1], nums[2], nums[3]) if nums.size() >= 4 else null
	return null


## Valor de um uniform: o do material, ou o padrao do shader. null se o shader nao tem o uniform.
static func shader_param(mat: ShaderMaterial, name: StringName) -> Variant:
	if mat == null or mat.shader == null:
		return null
	var u: Dictionary = shader_uniforms(mat.shader)
	if not u.has(str(name)):
		return null
	var v: Variant = mat.get_shader_parameter(name)
	if v == null:
		v = (u[str(name)] as Dictionary).get("default", null)
	return v


## Variant (Color, Vector3, Vector4) -> Color; null se nao for cor.
static func as_color(v: Variant) -> Variant:
	if v is Color:
		return v
	if v is Vector3:
		var a: Vector3 = v
		return Color(a.x, a.y, a.z)
	if v is Vector4:
		var b: Vector4 = v
		return Color(b.x, b.y, b.z, b.w)
	return null


## Todos os uniforms de cor (vec3/vec4) de um ShaderMaterial: {nome: Color}.
static func color_uniforms(mat: ShaderMaterial) -> Dictionary:
	var out: Dictionary = {}
	if mat == null or mat.shader == null:
		return out
	var u: Dictionary = shader_uniforms(mat.shader)
	for k: String in u:
		var typ: String = str((u[k] as Dictionary)["type"])
		if typ != "vec3" and typ != "vec4":
			continue
		var c: Variant = as_color(shader_param(mat, StringName(k)))
		if c != null:
			out[StringName(k)] = c
	return out


## Triangulos (mundo) de `n` e de tudo abaixo dele (find_children nao inclui o proprio no).
static func triangles_with_self(n: Node) -> Array[Dictionary]:
	var Deco: GDScript = load("res://tests/_support/decoracao.gd")
	var out: Array[Dictionary] = []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi: MeshInstance3D = n as MeshInstance3D
		Deco.call(&"_append_mesh", out, mi.mesh, mi.global_transform, mi.material_override, mi)
	out.append_array(Deco.call(&"triangles", n))
	return out


# --- geometria --------------------------------------------------------------------------------

static func tri_area(t: Dictionary) -> float:
	return ((t["b"] as Vector3) - (t["a"] as Vector3)).cross((t["c"] as Vector3) - (t["a"] as Vector3)).length() * 0.5


static func tri_normal(t: Dictionary) -> Vector3:
	var n: Vector3 = ((t["b"] as Vector3) - (t["a"] as Vector3)).cross((t["c"] as Vector3) - (t["a"] as Vector3))
	return n.normalized() if n.length() > 0.0000001 else Vector3.ZERO


# --- luzes da cena ----------------------------------------------------------------------------

static func lights(root: Node) -> Array[Light3D]:
	var out: Array[Light3D] = []
	for n: Node in root.find_children("*", "Light3D", true, false):
		out.append(n as Light3D)
	return out


## Problemas do luar (DirectionalLight3D "Sol" de um modo): lista vazia = ok.
static func moon_problems(mode: String, root: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	var sun: DirectionalLight3D = null
	for n: Node in root.find_children(SUN, "DirectionalLight3D", true, false):
		sun = n as DirectionalLight3D
	if sun == null:
		out.append("contrato: %s sem a DirectionalLight3D \"%s\" (luar)" % [mode, SUN])
		return out
	if rgb_dist(sun.light_color, LUAR) > COLOR_TOL:
		out.append("%s: luar frio #a9c2ff (D-104), cor do Sol veio %s" % [mode, sun.light_color.to_html(false)])
	if sun.light_energy < MOON_ENERGY_MIN or sun.light_energy > MOON_ENERGY_MAX:
		out.append("%s: luar fraco, light_energy do Sol em [%.2f, %.2f] (veio %.2f)" % [mode, MOON_ENERGY_MIN, MOON_ENERGY_MAX, sun.light_energy])
	if sun.shadow_blur < MOON_BLUR_MIN:
		out.append("%s: sombras suaves do luar, shadow_blur >= %.1f (veio %.2f)" % [mode, MOON_BLUR_MIN, sun.shadow_blur])
	return out


## A OmniLight3D quente que segue a heroina (ou null).
static func hero_light(root: Node) -> OmniLight3D:
	for n: Node in root.find_children(HERO_LIGHT, "OmniLight3D", true, false):
		return n as OmniLight3D
	return null


## Problemas fixos da luz quente (cor, sombra, alcance x raio de visao, energia).
static func hero_light_problems(mode: String, root: Node, vision_radius: float) -> PackedStringArray:
	var out: PackedStringArray = []
	var found: Array[Node] = root.find_children(HERO_LIGHT, "OmniLight3D", true, false)
	if found.size() != 1:
		out.append("contrato: %s precisa de exatamente uma OmniLight3D \"%s\" (luz quente da heroina, D-104), achou %d" % [mode, HERO_LIGHT, found.size()])
		return out
	var l: OmniLight3D = found[0] as OmniLight3D
	if rgb_dist(l.light_color, LUZ_QUENTE) > COLOR_TOL:
		out.append("%s: luz quente #ffd9a0, veio %s" % [mode, l.light_color.to_html(false)])
	if l.shadow_enabled:
		out.append("%s: %s sem sombra (so o luar faz sombra, D-002)" % [mode, HERO_LIGHT])
	if l.light_energy <= 0.0 or l.light_energy > HERO_ENERGY_MAX:
		out.append("%s: %s com light_energy em (0, %.1f] (veio %.2f)" % [mode, HERO_LIGHT, HERO_ENERGY_MAX, l.light_energy])
	if not l.is_visible_in_tree():
		out.append("%s: %s invisivel" % [mode, HERO_LIGHT])
	if vision_radius > 0.0 and absf(l.omni_range - vision_radius) > vision_radius * HERO_RANGE_TOL:
		out.append("%s: alcance da luz quente = raio de visao %.1f m +- %d%% (omni_range veio %.2f)" % [mode, vision_radius, int(HERO_RANGE_TOL * 100.0), l.omni_range])
	return out


## Problema de seguir a heroina ("" = ok): luz no XZ dela e acima dela.
static func follow_problem(mode: String, root: Node, hero: Node3D) -> String:
	var l: OmniLight3D = hero_light(root)
	if l == null or hero == null:
		return "contrato: %s sem %s ou sem heroina" % [mode, HERO_LIGHT]
	var lp: Vector3 = l.global_position
	var hp: Vector3 = hero.global_position
	var dxz: float = Vector2(lp.x - hp.x, lp.z - hp.z).length()
	if dxz > HERO_FOLLOW_XZ:
		return "%s: %s em %s, heroina em %s (XZ a %.2f m > %.2f): a luz segue a heroina" % [mode, HERO_LIGHT, lp, hp, dxz, HERO_FOLLOW_XZ]
	var up: float = lp.y - hp.y
	if up < HERO_MIN_UP or up > HERO_MAX_UP:
		return "%s: %s a %.2f m acima da heroina (esperado [%.1f, %.1f])" % [mode, HERO_LIGHT, up, HERO_MIN_UP, HERO_MAX_UP]
	return ""


## Problemas de orcamento de luzes: so o Sol faz sombra; luz quente unica.
static func light_budget_problems(mode: String, root: Node, max_lights: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var all: Array[Light3D] = lights(root)
	if all.size() > max_lights:
		out.append("%s: %d luzes na cena (> %d, D-002)" % [mode, all.size(), max_lights])
	for l: Light3D in all:
		if l.shadow_enabled and str(l.name) != SUN:
			out.append("%s: luz %s com sombra (so o luar \"%s\" faz sombra, D-002)" % [mode, l.name, SUN])
	return out


# --- dados de luz (graficos.tres) -------------------------------------------------------------

static func data_light_problems(p: Object) -> PackedStringArray:
	var out: PackedStringArray = []
	if p == null:
		out.append("contrato: GraphicsParams.get_params() nulo")
		return out
	var sc: Variant = p.get(&"sun_color")
	if not (sc is Color) or rgb_dist(sc as Color, LUAR) > COLOR_TOL:
		out.append("graficos.tres: sun_color = luar #a9c2ff (veio %s)" % [sc])
	var se: float = float(p.get(&"sun_energy"))
	if se < MOON_ENERGY_MIN or se > MOON_ENERGY_MAX:
		out.append("graficos.tres: sun_energy (luar fraco) em [%.2f, %.2f] (veio %.2f)" % [MOON_ENERGY_MIN, MOON_ENERGY_MAX, se])
	for f: String in ["hero_light_color", "hero_light_energy"]:
		if not (f in p):
			out.append("contrato: GraphicsParams.%s (luz quente da heroina, D-104)" % f)
	if "hero_light_color" in p:
		var hc: Variant = p.get(&"hero_light_color")
		if not (hc is Color) or rgb_dist(hc as Color, LUZ_QUENTE) > COLOR_TOL:
			out.append("graficos.tres: hero_light_color = #ffd9a0 (veio %s)" % [hc])
	for f: String in ["sky_top_color", "sky_horizon_color"]:
		var c: Variant = p.get(StringName(f))
		if not (c is Color) or (c as Color).get_luminance() > NIGHT_SKY_LUMA:
			out.append("graficos.tres: %s de noite (luminancia <= %.2f), veio %s" % [f, NIGHT_SKY_LUMA, (c as Color).to_html(false) if c is Color else str(c)])
	var gi: float = float(p.get(&"glow_intensity"))
	if gi <= 0.0 or gi > GLOW_INTENSITY_MAX:
		out.append("graficos.tres: glow leve, glow_intensity em (0, %.1f] (veio %.2f)" % [GLOW_INTENSITY_MAX, gi])
	var gb: float = float(p.get(&"glow_bloom"))
	if gb > GLOW_BLOOM_MAX:
		out.append("graficos.tres: glow leve, glow_bloom <= %.2f (veio %.2f)" % [GLOW_BLOOM_MAX, gb])
	return out


static func data_file_problems(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var text: String = FileAccess.get_file_as_string(path)
	for f: String in ["sun_color", "sun_energy", "hero_light_color", "hero_light_energy"]:
		if not text.contains("\n%s = " % f):
			out.append("%s: campo %s definido no arquivo (numeros em dados)" % [path, f])
	return out


# --- rim na cor do time -----------------------------------------------------------------------

## Problema de rim de uma unidade ("" = ok): toda GeometryInstance3D visivel sob "Model" tem um
## ShaderMaterial (material_overlay, ou o material de cada superficie) com o uniform rim_color na
## cor do time e rim_strength em (0, 1].
static func rim_problem(what: String, unit: Node, team: Color) -> String:
	var model: Node = unit.get_node_or_null(^"Model")
	if model == null:
		return "contrato: %s sem o filho Model" % what
	var geos: Array[Node] = model.find_children("*", "GeometryInstance3D", true, false)
	if model is GeometryInstance3D:
		geos.append(model)
	var seen: int = 0
	for n: Node in geos:
		var gi: GeometryInstance3D = n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		seen += 1
		var mats: Array[ShaderMaterial] = []
		if gi.material_overlay is ShaderMaterial:
			mats.append(gi.material_overlay as ShaderMaterial)
		elif gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = gi as MeshInstance3D
			for si: int in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m is ShaderMaterial:
					mats.append(m as ShaderMaterial)
				else:
					mats.clear()
					break
		if mats.is_empty():
			return "%s/%s: sem rim na cor do time (ShaderMaterial em material_overlay com %s/%s, D-104)" % [what, gi.name, RIM_COLOR_PARAM, RIM_STRENGTH_PARAM]
		for sm: ShaderMaterial in mats:
			var rc: Variant = as_color(shader_param(sm, RIM_COLOR_PARAM))
			if rc == null:
				return "contrato: %s/%s: o shader do rim nao tem o uniform %s" % [what, gi.name, RIM_COLOR_PARAM]
			if hue_gap(rc as Color, team) > RIM_HUE_TOL or (rc as Color).s < EMIT_MIN_SAT:
				return "%s/%s: rim %s fora da cor do time %s" % [what, gi.name, (rc as Color).to_html(false), team.to_html(false)]
			var rs: Variant = shader_param(sm, RIM_STRENGTH_PARAM)
			if rs == null:
				return "contrato: %s/%s: o shader do rim nao tem o uniform %s" % [what, gi.name, RIM_STRENGTH_PARAM]
			if float(rs) <= 0.0 or float(rs) > RIM_STRENGTH_MAX:
				return "%s/%s: rim leve, %s em (0, %.1f] (veio %s)" % [what, gi.name, RIM_STRENGTH_PARAM, RIM_STRENGTH_MAX, rs]
	if seen == 0:
		return "%s: nenhuma malha visivel sob Model" % what
	return ""
