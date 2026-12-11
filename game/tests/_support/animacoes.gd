extends "res://tests/_support/contract_test.gd"
## Apoio dos testes do D-072 (animacoes mais detalhadas sem pesar).
## Contrato: tests/CONTRATO_animacoes.md.
##
## Dois jeitos de testar:
##  - "rig": um UnitModel sozinho (UnitModel.attach num Node3D vazio da arvore de teste),
##    dirigido por tick(DT) chamado pelo teste. O UnitModel decide tudo a partir do tempo
##    que recebe em tick(delta) (nao do relogio real), entao o teste pode simular segundos
##    dentro de um frame.
##  - modos de verdade (Kiting, Farm, Reflexo), headless, pelo caminho normal do jogo.
##
## API nova exigida do UnitModel (alem de attach/tick/play_attack/play_hit/play_death/current):
##   blend_seconds(from: StringName, to: StringName) -> float
##   last_blend_seconds() -> float          blend usado na ultima troca de clipe
##   attack_phase() -> StringName           &"" | &"windup" | &"recoil"
##   attack_strike_seconds() -> float       do ultimo play_attack ate o golpe/soltura
##   hit_reaction_weight() -> float         0..1, reacao ao dano em curso
##   idle_variants() -> PackedStringArray   clipes usados como parado (o primeiro e "idle")
##   breathing_amplitude() -> float         amplitude relativa da respiracao procedural (0 = nenhuma)
## Unit.get_model() e Player.get_model() devolvem o UnitModel da unidade.

const MODELS: String = "res://assets/models"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const FARM: String = "res://src/modes/farm/farm_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const UNIT_MODELS: PackedStringArray = ["heroina", "imp", "puglin"]
const MODEL_API: PackedStringArray = [
	"blend_seconds", "last_blend_seconds", "attack_phase", "attack_strike_seconds",
	"hit_reaction_weight", "idle_variants", "breathing_amplitude",
]
const PHASE_NONE: StringName = &""
const PHASE_WINDUP: StringName = &"windup"
const PHASE_RECOIL: StringName = &"recoil"
## Passo de simulacao do rig (= 1 frame de fisica a 60 Hz, project.godot).
const DT: float = 1.0 / 60.0

## (1) Blend (segundos).
const LOCOMOTION_BLEND_MIN: float = 0.15
const LOCOMOTION_BLEND_MAX: float = 0.35
const ATTACK_BLEND_IN_MAX: float = 0.08
const RETURN_BLEND_MIN: float = 0.12
const DEATH_BLEND_MIN: float = 0.05
## (2) Recuo depois do golpe.
const RECOIL_MIN: float = 0.10
const HERO_RECOIL_MIN: float = 0.15
## (3) Reacao ao dano.
const HIT_REACTION_MAX: float = 0.35
const HIT_TILT_MIN_DEG: float = 3.0
const HIT_SQUASH_MIN: float = 0.04
const REST_TILT_MAX_DEG: float = 0.5
## (5) Variacao de parado.
const BREATH_MIN: float = 0.005
const BREATH_MAX: float = 0.03
const IDLE_CALM_SECONDS: float = 3.0
const IDLE_VARIANT_MAX_SECONDS: float = 12.0
## (6) Efeitos em pool.
const GROUP_DUST: StringName = &"footstep_dust"
const GROUP_GLOW: StringName = &"ability_glow"
const DUST_POOL_MAX: int = 12
const GLOW_POOL_MAX: int = 6
const DUST_NEAR: float = 0.8
const DUST_MAX_HEIGHT: float = 0.4
const DUST_MAX_SECONDS: float = 0.8
const DUST_MIN_PUFFS: int = 2
const GLOW_NEAR: float = 1.2
const GLOW_MAX_SECONDS: float = 1.0
const GLOW_MIN_ENERGY: float = 1.5

const VFX: GDScript = preload("res://tests/_support/projeteis_vfx.gd")


# --- frames --------------------------------------------------------------------

## Espera exatamente `n` frames de fisica (wait_physics_frames do GUT espera n + 1). Ao
## voltar, o estado e o do fim do frame anterior (SceneTree.physics_frame vem antes dos
## _physics_process), entao amostras seguidas ficam 1 frame de jogo uma da outra.
func tick_frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


# --- rig -----------------------------------------------------------------------

## [owner Node3D, UnitModel, escala de repouso do no "Model"] de um modelo sozinho na arvore.
func rig(model_name: String) -> Array:
	var scene: PackedScene = load(MODELS.path_join(model_name + ".glb")) as PackedScene
	var owner: Node3D = Node3D.new()
	owner.name = "Rig_" + model_name
	add_child_autofree(owner)
	var um: UnitModel = UnitModel.attach(owner, scene, Palette.TIME_INIMIGO, 0.45)
	return [owner, um, um.model.scale]


## Confere a API nova do D-072 no UnitModel (falha com "contrato:" se faltar algo).
func model_api(um: Object) -> bool:
	var ok: bool = true
	for meth: String in MODEL_API:
		if not need_method(um, meth):
			ok = false
	return ok


## UnitModel de uma unidade do jogo (Unit ou Player) via get_model().
func model_of(unit: Object) -> UnitModel:
	if not need_method(unit, "get_model"):
		return null
	return unit.call(&"get_model") as UnitModel


## Avanca o rig `ticks` frames de fisica, andando `step` por frame.
static func run_ticks(owner: Node3D, um: UnitModel, ticks: int, step: Vector3 = Vector3.ZERO) -> void:
	for i: int in ticks:
		owner.position += step
		um.tick(DT)


static func phase(um: Object) -> StringName:
	return StringName(um.call(&"attack_phase"))


static func fnum(um: Object, meth: StringName) -> float:
	return float(um.call(meth))


## Inclinacao (graus) do eixo vertical do no "Model" (a guinada de face() nao conta).
static func tilt_deg(um: UnitModel) -> float:
	var up: Vector3 = um.model.transform.basis.y.normalized()
	return rad_to_deg(up.angle_to(Vector3.UP))


## Maior desvio relativo da escala do no "Model" em relacao a escala de repouso.
static func squash(um: UnitModel, rest: Vector3) -> float:
	var s: Vector3 = um.model.scale
	return maxf(absf(s.x / rest.x - 1.0), maxf(absf(s.y / rest.y - 1.0), absf(s.z / rest.z - 1.0)))


static func has_overlay(um: UnitModel) -> bool:
	for n: Node in um.model.find_children("*", "GeometryInstance3D", true, false):
		if (n as GeometryInstance3D).material_overlay != null:
			return true
	return false


func manifest(model_name: String) -> Dictionary:
	var path: String = MODELS.path_join(model_name + ".manifest.json")
	if not FileAccess.file_exists(path):
		fail_test("contrato: falta %s" % path)
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d as Dictionary if d is Dictionary else {}


## Fracao do clipe attack onde fica o marcador "hit" (manifesto: quadro / fps / duracao).
func hit_fraction(model_name: String, um: UnitModel) -> float:
	var m: Dictionary = manifest(model_name)
	var frame: float = float(m.get("events", {}).get("attack", {}).get("hit", -1))
	var fps: float = float(m.get("fps", 30))
	if frame < 0.0 or um.player == null or not um.player.has_animation(&"attack"):
		fail_test("contrato: %s sem clipe attack com marcador hit" % model_name)
		return 0.5
	return (frame / fps) / um.player.get_animation(&"attack").length


# --- grupos de efeitos -----------------------------------------------------------

func group_in(m: Node, group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in get_tree().get_nodes_in_group(group):
		if n is Node3D and m.is_ancestor_of(n):
			out.append(n as Node3D)
	return out


static func visible_of(nodes: Array[Node3D]) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in nodes:
		if n.is_visible_in_tree():
			out.append(n)
	return out


static func ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Maior energia de emissao entre as geometrias visiveis de `n` (ele e descendentes).
static func glow_energy(n: Node3D) -> float:
	var best: float = 0.0
	var list: Array[Node] = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		list.append(n)
	for c: Node in list:
		var g: GeometryInstance3D = c as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var e: Array = VFX.emission_of(VFX.material_of(g))
		if bool(e[0]):
			best = maxf(best, float(e[1]))
	return best


func kiting_hero(enemy_pos: Vector3 = Vector3(-12, 0, -12), passive: bool = true) -> Node:
	var m: Node = spawn_mode(KITING, {
		"elo": "ouro", "player_pos": [0, 0, 0], "enemies": [[enemy_pos.x, 0, enemy_pos.z]],
		"enemies_passive": passive,
	})
	if m == null:
		return null
	if "auto_navigate" in m:
		m.set("auto_navigate", false)
	for meth: String in ["get_player", "get_enemies", "get_prewarm_list"]:
		if not need_method(m, meth):
			return null
	return m
