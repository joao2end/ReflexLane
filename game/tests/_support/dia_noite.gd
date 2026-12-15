extends RefCounted
## D-125 (ciclo de dia e noite so na iluminacao): apoio estatico dos testes
## tests/core/test_dia_noite_relogio.gd e tests/visual/test_dia_noite.gd.
## Nao e teste. Uso: const DN = preload("res://tests/_support/dia_noite.gd").
## Contrato: tests/CONTRATO_dia_noite.md. Headless: so objetos (luzes, ambiente, materiais), nunca pixels.

const SCRIPT_PATH: String = "res://src/core/day_night.gd"
const PARAMS_SCRIPT_PATH: String = "res://src/core/day_night_params.gd"
const DATA_PATH: String = "res://data/dia_noite.tres"
const NODE_NAME: String = "DiaNoite"
## Chave de cenario: segundos dentro do ciclo em que a partida comeca (teste e cenarios).
const SCENARIO_KEY: String = "day_night_start"

const PHASE_DAY: StringName = &"dia"
const PHASE_DUSK: StringName = &"entardecer"
const PHASE_NIGHT: StringName = &"noite"
const PHASE_DAWN: StringName = &"amanhecer"
const PHASES: Array[StringName] = [&"dia", &"entardecer", &"noite", &"amanhecer"]

## Chaves do Dictionary de DayNight.lighting_at(params, t) / get_lighting().
const COLOR_KEYS: Array[String] = ["sun_color", "sky_top_color", "sky_horizon_color", "ambient_color", "fog_color"]
const FLOAT_KEYS: Array[String] = ["sun_energy", "sun_elevation_deg", "ambient_energy", "fog_density", "hero_light_energy"]

## Ritmo proposto pela D-125 (segundos) e tolerancias.
const CYCLE_S: float = 240.0
const CYCLE_TOL: float = 10.0
const DAY_S: float = 120.0
const DAY_TOL: float = 10.0
const DUSK_S: float = 30.0
const DUSK_TOL: float = 5.0
const NIGHT_S: float = 60.0
const NIGHT_TOL: float = 10.0
const DAWN_S: float = 30.0
const DAWN_TOL: float = 5.0

## Luar: familia #a9c2ff (D-104 mantem o tom do luar; agora so a noite).
const MOON: Color = Color("#a9c2ff")
const MOON_TOL: float = 0.08
const MOON_ENERGY_MIN: float = 0.15
const MOON_ENERGY_MAX: float = 0.6
## Sol de dia: quente e forte.
const DAY_SUN_ENERGY_MIN: float = 0.9
const WARM_MARGIN: float = 0.05
## Elevacao: comeco da partida (manha) no "sol baixo" do D-076 (test_iluminacao_cinematica continua
## valendo na hora de inicio); meio-dia mais alto.
const START_ELEV_MIN: float = 15.0
const START_ELEV_MAX: float = 35.0
const NOON_ELEV_MIN: float = 35.0
const NOON_ELEV_MAX: float = 75.0
## Entardecer dourado: matiz e saturacao do sol no meio do entardecer.
const GOLD_HUE_MIN: float = 0.03
const GOLD_HUE_MAX: float = 0.15
const GOLD_SAT_MIN: float = 0.3
## Ceu: claro de dia, escuro a noite (luminancia do topo e do horizonte).
const DAY_SKY_LUMA_MIN: float = 0.35
const NIGHT_SKY_LUMA_MAX: float = 0.15
## Nevoa: clara de dia, azulada a noite; densidade leve sempre (D-076).
const DAY_FOG_LUMA_MIN: float = 0.5
const NIGHT_FOG_BLUE_MARGIN: float = 0.05
const FOG_DENSITY_MAX: float = 0.05
## Luz quente da heroina: acesa a noite, (quase) apagada de dia.
const HERO_NIGHT_ENERGY_MAX: float = 3.0
const HERO_DAY_FRACTION_MAX: float = 0.1
## Indice de iluminacao (sol + ambiente): noite legivel, dia sem estourar os aneis/marcadores.
const NIGHT_LIGHT_MIN: float = 0.15
const NIGHT_LIGHT_MIN_FRACTION: float = 0.15
const DAY_LIGHT_MAX: float = 2.0

## Transicao suave: nenhum valor vai de um extremo ao outro (do ciclo) em menos disto (s).
const MIN_SWING_S: float = 10.0
## Elevacao: no maximo isto (graus/s) mesmo quando o sol vira lua.
const MAX_ELEV_DEG_PER_S: float = 4.0
const STEP: float = 1.0 / 60.0
const EPS: float = 0.0005


# --- carregar --------------------------------------------------------------------------------

static func script() -> GDScript:
	if not ResourceLoader.exists(SCRIPT_PATH):
		return null
	return load(SCRIPT_PATH) as GDScript


static func params() -> Resource:
	if not ResourceLoader.exists(DATA_PATH):
		return null
	return load(DATA_PATH) as Resource


## Iluminacao pura no tempo t (segundos de partida, ja contando o inicio do ciclo dos dados).
static func lighting(s: GDScript, p: Resource, t: float) -> Dictionary:
	var v: Variant = s.call(&"lighting_at", p, t)
	return v if v is Dictionary else {}


static func phase(s: GDScript, p: Resource, t: float) -> StringName:
	return StringName(str(s.call(&"phase_at", p, t)))


static func night(s: GDScript, p: Resource, t: float) -> float:
	return float(s.call(&"night_factor_at", p, t))


static func tod(s: GDScript, p: Resource, t: float) -> float:
	return float(s.call(&"time_of_day_at", p, t))


## Tempo de partida (s) do meio de uma fase, com o inicio do ciclo dos dados aplicado.
## O ciclo comeca no inicio da manha (start_time_of_day = 0) e segue dia, entardecer, noite, amanhecer.
static func mid_of(p: Resource, ph: StringName) -> float:
	var day: float = float(p.get(&"day_seconds"))
	var dusk: float = float(p.get(&"dusk_seconds"))
	var nig: float = float(p.get(&"night_seconds"))
	var dawn: float = float(p.get(&"dawn_seconds"))
	var start: float = float(p.get(&"start_time_of_day")) * float(p.get(&"cycle_seconds"))
	var t: float = 0.0
	match ph:
		&"dia":
			t = day * 0.5
		&"entardecer":
			t = day + dusk * 0.5
		&"noite":
			t = day + dusk + nig * 0.5
		&"amanhecer":
			t = day + dusk + nig + dawn * 0.5
	return t - start


## Inicio de uma fase (tempo de partida).
static func start_of(p: Resource, ph: StringName) -> float:
	var day: float = float(p.get(&"day_seconds"))
	var dusk: float = float(p.get(&"dusk_seconds"))
	var nig: float = float(p.get(&"night_seconds"))
	var start: float = float(p.get(&"start_time_of_day")) * float(p.get(&"cycle_seconds"))
	var t: float = 0.0
	match ph:
		&"entardecer":
			t = day
		&"noite":
			t = day + dusk
		&"amanhecer":
			t = day + dusk + nig
	return t - start


# --- cores e luz -----------------------------------------------------------------------------

static func rgb_dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func is_warm(c: Color) -> bool:
	return c.r >= c.b + WARM_MARGIN


## Elevacao (graus) da direcao da luz (a luz viaja em -Z do no), mesma conta do D-076.
static func elevation(l: DirectionalLight3D) -> float:
	var t: Transform3D = l.global_transform if l.is_inside_tree() else l.transform
	var dir: Vector3 = (-t.basis.z).normalized()
	return rad_to_deg(asin(clampf(-dir.y, -1.0, 1.0)))


## Indice de iluminacao do chao: sol (energia x seno da elevacao x luminancia da cor) + ambiente.
static func light_index(li: Dictionary) -> float:
	var sun: float = float(li.get("sun_energy", 0.0)) * maxf(sin(deg_to_rad(float(li.get("sun_elevation_deg", 0.0)))), 0.0)
	sun *= (li.get("sun_color", Color.BLACK) as Color).get_luminance()
	var amb: float = float(li.get("ambient_energy", 0.0)) * (li.get("ambient_color", Color.BLACK) as Color).get_luminance()
	return sun + amb


## Chaves que faltam / tem tipo errado no Dictionary de iluminacao.
static func lighting_shape_problems(li: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for k: String in COLOR_KEYS:
		if not (li.get(k) is Color):
			out.append("contrato: lighting_at()[\"%s\"] e Color (veio %s)" % [k, li.get(k)])
	for k: String in FLOAT_KEYS:
		var v: Variant = li.get(k)
		if not (v is float or v is int):
			out.append("contrato: lighting_at()[\"%s\"] e float (veio %s)" % [k, v])
	return out


# --- cena ------------------------------------------------------------------------------------

static func sun(root: Node) -> DirectionalLight3D:
	for n: Node in root.find_children("Sol", "DirectionalLight3D", true, false):
		return n as DirectionalLight3D
	return null


static func environment(root: Node) -> Environment:
	for n: Node in root.find_children("*", "WorldEnvironment", true, false):
		return (n as WorldEnvironment).environment
	return null


static func hero_light(root: Node) -> OmniLight3D:
	for n: Node in root.find_children("LuzHeroina", "OmniLight3D", true, false):
		return n as OmniLight3D
	return null


## O no esta dentro da nevoa de guerra (o overlay muda sozinho com a heroina: fora da comparacao).
static func under_fog(n: Node) -> bool:
	var p: Node = n
	while p != null:
		if p.has_method(&"get_fog_texture"):
			return true
		p = p.get_parent()
	return false


## Retrato de tudo que NAO pode mudar com o horario: materiais (cores, emissao, parametros de
## shader nao textura), visibilidade das geometrias, particulas (vaga-lumes) e parametros globais
## de shader. {chave: valor}.
static func invariant_snapshot(root: Node) -> Dictionary:
	var out: Dictionary = {}
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if under_fog(n):
			continue
		var gi: GeometryInstance3D = n as GeometryInstance3D
		var key: String = str(root.get_path_to(gi))
		out[key + ":visible"] = gi.is_visible_in_tree()
		out[key + ":override"] = _mat_sig(gi.material_override)
		out[key + ":overlay"] = _mat_sig(gi.material_overlay)
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = gi as MeshInstance3D
			for si: int in mi.mesh.get_surface_count():
				out[key + ":s%d" % si] = _mat_sig(mi.get_active_material(si))
		if gi is GPUParticles3D:
			var g: GPUParticles3D = gi as GPUParticles3D
			out[key + ":particles"] = [g.emitting, g.amount, _mat_sig(g.process_material),
				_mat_sig(g.draw_pass_1.surface_get_material(0) if g.draw_pass_1 != null and g.draw_pass_1.get_surface_count() > 0 else null)]
		elif gi is CPUParticles3D:
			var c: CPUParticles3D = gi as CPUParticles3D
			out[key + ":particles"] = [c.emitting, c.amount, c.color]
	for g: StringName in RenderingServer.global_shader_parameter_get_list():
		out["global:" + str(g)] = RenderingServer.global_shader_parameter_get(g)
	return out


static func _mat_sig(m: Material) -> Variant:
	if m == null:
		return null
	var sig: Array = [m.get_instance_id()]
	if m is BaseMaterial3D:
		var b: BaseMaterial3D = m as BaseMaterial3D
		sig.append_array([b.albedo_color, b.emission_enabled, b.emission, b.emission_energy_multiplier, b.shading_mode])
	elif m is ShaderMaterial:
		var sm: ShaderMaterial = m as ShaderMaterial
		var Estilo: GDScript = load("res://tests/_support/estilo_d104.gd")
		var u: Dictionary = Estilo.call(&"shader_uniforms", sm.shader)
		var names: Array = u.keys()
		names.sort()
		for k: Variant in names:
			var v: Variant = sm.get_shader_parameter(StringName(str(k)))
			if v is Object:
				continue  # texturas (mascaras): fora
			sig.append([k, v])
	elif m is ParticleProcessMaterial:
		var pm: ParticleProcessMaterial = m as ParticleProcessMaterial
		sig.append_array([pm.color, pm.emission_box_extents])
	return sig


## Diferencas entre dois retratos (chaves presentes nos dois).
static func snapshot_diff(a: Dictionary, b: Dictionary, limit: int = 8) -> PackedStringArray:
	var out: PackedStringArray = []
	for k: Variant in a:
		if not b.has(k):
			continue
		if str(a[k]) != str(b[k]):
			out.append("%s: %s -> %s" % [k, str(a[k]).left(160), str(b[k]).left(160)])
			if out.size() >= limit:
				break
	return out
