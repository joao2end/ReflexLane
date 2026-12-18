extends "res://tests/_support/animacoes.gd"
## Apoio dos testes do D-142 (particulas GPUParticles3D: respingos, gotas, nevoa e poeira).
## Contrato: tests/CONTRATO_particulas_d142.md (so Kiting).
##
## API exigida (ver o contrato):
##   Player.get_fx().get_particles() -> ParticleFx   (class_name ParticleFx, src/core/particle_fx.gd)
##   ParticleFx.bursts(id: String) -> int            disparos desde o inicio da partida
##   ParticleFx.quality() -> StringName              &"full" | &"simple"
##   ParticleFx.emitter(id: String) -> GPUParticles3D
##   GraphicsSettings.is_minimum() -> bool           (instancia) todo efeito grafico desligado, exceto vsync
## Nos: 12 GPUParticles3D "Part_<id>", grupo "particulas_d142", meta "id" e "tipo".

const GROUP_PART: StringName = &"particulas_d142"
const DATA_PATH: String = "res://data/particulas.tres"
const NODE_PREFIX: String = "Part_"
const FX_SCRIPT: String = "res://src/core/particle_fx.gd"
const QUALITY_FULL: StringName = &"full"
const QUALITY_SIMPLE: StringName = &"simple"

## id -> tipo. "respingo", "gotas" e "nevoa" sao agua; "poeira" e o chao.
const TIPO_OF: Dictionary = {
	"q_respingo": "respingo", "q_gotas": "gotas",
	"w_gotas": "gotas", "w_nevoa": "nevoa",
	"e_respingo": "respingo", "e_nevoa": "nevoa",
	"r_gotas": "gotas", "r_nevoa": "nevoa",
	"impacto_respingo": "respingo", "impacto_gotas": "gotas", "impacto_poeira": "poeira",
	"passo_poeira": "poeira",
}
## Emissores que ficam ligados enquanto a habilidade dura (W e R); os demais sao de disparo unico.
const CONTINUOUS: PackedStringArray = ["w_gotas", "w_nevoa", "r_gotas", "r_nevoa"]
const ABILITY_IDS: Dictionary = {
	"q": ["q_respingo", "q_gotas"],
	"w": ["w_gotas", "w_nevoa"],
	"e": ["e_respingo", "e_nevoa"],
	"r": ["r_gotas", "r_nevoa"],
}
const IMPACT_IDS: PackedStringArray = ["impacto_respingo", "impacto_gotas", "impacto_poeira"]

## Limites (D-002/D-142): por emissor e no total.
const MAX_AMOUNT_EACH: int = 32
const MAX_TOTAL_AMOUNT: int = 200
const MIN_LIFETIME: float = 0.1
const MAX_LIFETIME_BURST: float = 0.8
const MAX_LIFETIME_NEVOA: float = 1.5
const MAX_VERTICES: int = 24
## Cor: agua no matiz do azul/turquesa (Palette.AGUA_BASE ~0,49), poeira no tom do chao (como D-132).
const WATER_HUE_MIN: float = 0.45
const WATER_HUE_MAX: float = 0.70
const MAX_DUST_LUMINANCE: float = 0.6
const MAX_DUST_SATURATION: float = 0.6
const MAX_NEVOA_ALPHA: float = 0.5
## Variante simples: fracao maxima da quantidade cheia.
const MAX_SIMPLE_FACTOR: float = 0.5
## Frames para o disparo aparecer e para uma mudanca de opcao grafica valer.
const REACT_FRAMES: int = 3
const SETTLE_FRAMES: int = 45
const WAIT_IMPACT_FRAMES: int = 400
const WALK_TO: Vector3 = Vector3(-30, 0, 0)
const NEAR_CAST: float = 3.5
const NEAR_IMPACT: float = 1.5
const ENEMY_POS: Vector3 = Vector3(4.0, 0.0, 0.0)


func data() -> Resource:
	if not ResourceLoader.exists(DATA_PATH):
		fail_test("contrato D-142: falta o recurso de dados %s" % DATA_PATH)
		return null
	var r: Resource = load(DATA_PATH) as Resource
	if r == null:
		fail_test("contrato D-142: %s nao carregou como Resource" % DATA_PATH)
		return null
	for prop: String in ["efeitos", "orcamento_total", "simples_fator", "simples_sem_nevoa"]:
		if not need_prop(r, prop):
			return null
	if not (r.get("efeitos") is Dictionary):
		fail_test("contrato D-142: `efeitos` deve ser um Dictionary id -> Dictionary")
		return null
	return r


## Dados do efeito `id` ({} se faltar).
func entry(d: Resource, id: String) -> Dictionary:
	var e: Variant = (d.get("efeitos") as Dictionary).get(id)
	if not (e is Dictionary):
		fail_test("contrato D-142: `efeitos` sem a entrada \"%s\"" % id)
		return {}
	return e as Dictionary


## Modo de jogo com a heroina e um inimigo parado em ENEMY_POS (como os outros testes visuais).
func hero_mode() -> Node:
	return kiting_hero(ENEMY_POS)


func player_of_mode(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


## O ParticleFx da heroina do modo `m` (falha o teste se faltar a API).
func fx_of(m: Node) -> Object:
	var p: Node3D = player_of_mode(m)
	if not need_method(p, "get_fx"):
		return null
	var fx: Object = p.call(&"get_fx") as Object
	if not need_method(fx, "get_particles"):
		return null
	var ps: Object = fx.call(&"get_particles") as Object
	if ps == null:
		fail_test("contrato D-142: HeroFx.get_particles() devolveu null")
		return null
	for meth: String in ["bursts", "quality", "emitter"]:
		if not need_method(ps, meth):
			return null
	return ps


func bursts(ps: Object, id: String) -> int:
	return int(ps.call(&"bursts", id))


func emitter_of(ps: Object, id: String) -> GPUParticles3D:
	var n: Variant = ps.call(&"emitter", id)
	if not (n is GPUParticles3D):
		fail_test("contrato D-142: emitter(\"%s\") deve devolver um GPUParticles3D" % id)
		return null
	return n as GPUParticles3D


## Emissores do grupo dentro do modo, por id (meta "id").
func emitters(m: Node) -> Dictionary:
	var out: Dictionary = {}
	for n: Node3D in group_in(m, GROUP_PART):
		if not (n is GPUParticles3D):
			fail_test("contrato D-142: %s no grupo \"%s\" nao e GPUParticles3D (e %s)" % [n.name, GROUP_PART, n.get_class()])
			continue
		out[str(n.get_meta("id", ""))] = n
	return out


static func is_emitting(n: Node) -> bool:
	return bool(n.get("emitting"))


## Espera ate `frames` frames por `cond` (Callable sem argumentos -> bool). Devolve se valeu.
func esperar_ate(cond: Callable, frames: int) -> bool:
	for f: int in frames:
		if cond.call():
			return true
		await tick_frames(1)
	return bool(cond.call())


static func luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## Opcoes graficas no minimo (tudo desligado, exceto vsync) na instancia compartilhada.
func graphics_to_minimum() -> void:
	var gs: GraphicsSettings = GraphicsSettings.shared()
	for k: String in GraphicsSettings.KEYS:
		if k != GraphicsSettings.VSYNC:
			gs.set_enabled(k, false)


func graphics_to_full() -> void:
	var gs: GraphicsSettings = GraphicsSettings.shared()
	for k: String in GraphicsSettings.KEYS:
		gs.set_enabled(k, true)
