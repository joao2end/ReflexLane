extends RefCounted
## D-141 (inimigos afetados pela luz): apoio estatico dos testes
## tests/core/test_ocultacao_luz_dados.gd, tests/core/test_ocultacao_luz_registro.gd,
## tests/kiting/test_ocultacao_luz_kiting.gd, tests/kiting/test_ocultacao_luz_bots.gd e
## tests/perf/test_ocultacao_luz_perf.gd. Nao e teste.
## Uso: const OL = preload("res://tests/_support/ocultacao_luz.gd").
## Contrato: tests/CONTRATO_ocultacao_luz_d141.md. Headless: so objetos, nunca pixels.

const SCRIPT_PATH: String = "res://src/core/light_concealment.gd"
const PARAMS_SCRIPT_PATH: String = "res://src/core/light_concealment_params.gd"
const REGISTRY_PATH: String = "res://src/core/light_registry.gd"
const DATA_PATH: String = "res://data/ocultacao_luz.tres"
const NODE_NAME: String = "OcultacaoLuz"
const SCENE: String = "res://src/modes/kiting/kiting_mode.tscn"

## Zonas (LightConcealment.zone_for_light / OcultacaoLuz.get_zone).
const ZONE_LIT: StringName = &"iluminado"
const ZONE_PENUMBRA: StringName = &"penumbra"
const ZONE_DARK: StringName = &"escuro"

## Parametro por instancia (instance uniform) das malhas do modelo do inimigo.
const INSTANCE_PARAM: StringName = &"luz_visibilidade"

## Campos exigidos no .tres.
const FIELDS: PackedStringArray = ["lit_level", "dark_level", "min_visibility", "day_ambient",
	"night_ambient", "hero_light_intensity", "falloff_start", "fade_seconds", "telegraph_min_visibility"]
## Funcoes estaticas puras exigidas em LightConcealment.
const PURE_API: PackedStringArray = ["ambient_level", "point_light", "visibility_for_light",
	"zone_for_light", "detail_alpha_for", "step_visibility"]
## Metodos exigidos do LightRegistry.
const REGISTRY_API: PackedStringArray = ["add_light", "add_follow_light", "set_light", "set_light_intensity",
	"remove_light", "clear", "is_active", "get_count", "get_capacity", "get_light_position",
	"get_light_radius", "get_light_intensity", "sample"]
## Metodos exigidos do no OcultacaoLuz.
const SYSTEM_API: PackedStringArray = ["get_registry", "get_params", "get_hero_light_id", "get_light_level_at",
	"get_target_visibility", "get_visibility", "get_zone", "refresh"]

## Faixas dos dados (D-141, leitura do gerente).
const LIT_MIN: float = 0.5
const LIT_MAX: float = 0.85
const DARK_MIN: float = 0.05
const DARK_MAX: float = 0.35
const BAND_MIN: float = 0.25
const MIN_VIS_MAX: float = 0.2
const FALLOFF_MIN: float = 0.2
const FALLOFF_MAX: float = 0.7
const FADE_MIN: float = 0.15
const FADE_MAX: float = 0.6
const TELEGRAPH_MIN: float = 0.6
const HERO_MARGIN: float = 0.05
## Registro: pelo menos isto de luzes simultaneas (o pool da D-144 cabe nele).
const CAPACITY_MIN: int = 16

## Raio de visao dos dados (EloParams.vision_radius = 12 em todo nivel) = alcance da LuzHeroina.
const VISION: float = 12.0
## Perto da heroina (fracao do raio): iluminado de noite. Borda da visao: escuro de noite.
const NEAR_FRAC: float = 0.3
const EDGE_FRAC: float = 0.95
## A penumbra de noite ocupa pelo menos isto (m) ao longo de um raio (transicao suave, sem degrau).
const PENUMBRA_MIN_WIDTH: float = 1.5

const EPS: float = 0.001


# --- carregar --------------------------------------------------------------------------------

static func params() -> Resource:
	if not ResourceLoader.exists(DATA_PATH):
		return null
	return load(DATA_PATH) as Resource


static func script_or_null(path: String) -> GDScript:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as GDScript


static func static_methods(s: GDScript) -> PackedStringArray:
	var out: PackedStringArray = []
	for d: Dictionary in s.get_script_method_list():
		out.append(str(d["name"]))
	return out


# --- funcoes puras (pelo script carregado) ---------------------------------------------------

static func ambient(s: GDScript, p: Resource, night: float) -> float:
	return float(s.call(&"ambient_level", p, night))


static func point(s: GDScript, p: Resource, d: float, r: float, i: float) -> float:
	return float(s.call(&"point_light", p, d, r, i))


static func vis(s: GDScript, p: Resource, level: float) -> float:
	return float(s.call(&"visibility_for_light", p, level))


static func zone(s: GDScript, p: Resource, level: float) -> StringName:
	return StringName(str(s.call(&"zone_for_light", p, level)))


static func detail(s: GDScript, p: Resource, v: float) -> float:
	return float(s.call(&"detail_alpha_for", p, v))


## Nivel de luz so com a luz da heroina (raio r) a distancia d, com o fator noite dado.
static func hero_level(s: GDScript, p: Resource, night: float, d: float, r: float) -> float:
	return clampf(ambient(s, p, night) + point(s, p, d, r, float(p.get(&"hero_light_intensity"))), 0.0, 1.0)


# --- cena ------------------------------------------------------------------------------------

## Alfa efetivo de uma geometria de detalhe: 0 se escondida; senao (1 - transparency) x alfa do
## material (quando o material e transparente).
static func effective_alpha(gi: GeometryInstance3D) -> float:
	if not gi.visible:
		return 0.0
	var a: float = 1.0 - gi.transparency
	var mat: Material = gi.material_override
	if mat == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null and (gi as MeshInstance3D).mesh.get_surface_count() > 0:
		mat = (gi as MeshInstance3D).get_active_material(0)
	var bm: BaseMaterial3D = mat as BaseMaterial3D
	if bm != null and bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		a *= bm.albedo_color.a
	return a


## Menor e maior alfa efetivo das geometrias debaixo de `n` ([] se nao houver).
static func alpha_range(n: Node) -> Array:
	if n == null:
		return []
	var lo: float = INF
	var hi: float = -INF
	var list: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		list.append(n)
	for g: Node in list:
		var a: float = effective_alpha(g as GeometryInstance3D)
		lo = minf(lo, a)
		hi = maxf(hi, a)
	if lo == INF:
		return []
	return [lo, hi]


## Geometrias do modelo (no "Model") de uma unidade.
static func model_meshes(u: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var model: Node = u.get_node_or_null("Model")
	if model == null:
		for c: Node in u.get_children():
			if c.name == "Model" or str(c.name).begins_with("Model"):
				model = c
				break
	if model == null:
		return out
	for g: Node in model.find_children("*", "GeometryInstance3D", true, false):
		out.append(g as GeometryInstance3D)
	return out


## Retrato do `visible` de todos os nos 3D debaixo de `n` (inclusive): {caminho: bool}.
static func visible_snapshot(n: Node) -> Dictionary:
	var out: Dictionary = {}
	if n is Node3D:
		out["."] = (n as Node3D).visible
	for c: Node in n.find_children("*", "Node3D", true, false):
		out[str(n.get_path_to(c))] = (c as Node3D).visible
	return out


## Materiais (override, overlay e superficies) das geometrias debaixo de `n`.
static func materials_under(n: Node) -> Array:
	var out: Array = []
	var list: Array = n.find_children("*", "GeometryInstance3D", true, false)
	for g: Node in list:
		var gi: GeometryInstance3D = g as GeometryInstance3D
		for m: Variant in [gi.material_override, gi.material_overlay]:
			if m != null and not out.has(m):
				out.append(m)
		var mi: MeshInstance3D = gi as MeshInstance3D
		if mi != null and mi.mesh != null:
			for si: int in mi.mesh.get_surface_count():
				var sm: Material = mi.get_surface_override_material(si)
				if sm != null and not out.has(sm):
					out.append(sm)
	return out


## O shader declara `instance uniform float luz_visibilidade = 1.0` (padrao 1: quem nao recebe o
## parametro, como a heroina, nao muda).
static func declares_instance_param(sh: Shader) -> bool:
	if sh == null:
		return false
	var re: RegEx = RegEx.new()
	re.compile("instance\\s+uniform\\s+float\\s+%s\\s*(:[^=;]*)?=\\s*1(\\.0*)?\\s*;" % str(INSTANCE_PARAM))
	return re.search(sh.code) != null
