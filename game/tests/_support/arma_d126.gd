extends "res://tests/_support/arsenal.gd"
## D-126: apoio dos testes do projetil que sai da ponta da arma e e diferente por arma.
## Contrato: tests/CONTRATO_projetil_arma_d126.md. Nao e teste (nao comeca com test_).
## Herda do apoio do arsenal (D-116): save temporario, modo do Kiting com inimigo parado e semente
## fixa, e `WEAPON_IDS` (as 7 armas).

const MODELS_DATA: String = "res://data/modelos_itens.tres"
const MODELS_SCRIPT: String = "res://src/core/item_models.gd"
const PICKUPS_DATA: String = "res://data/coletaveis_kiting.tres"
const SONS_DATA: String = "res://data/sons.tres"
const VFX_SCRIPT: String = "res://src/core/projectile_vfx.gd"
const GROUP_VFX: StringName = &"projectile_vfx"
const GROUP_IMPACT: StringName = &"projectile_impact"
const SLOT_NODE: String = "ArmaNaMao"
const MUZZLE_NODE: String = "Boca"
const HAND_BONE: String = "hand_r"

## Armas que o jogo ja consegue equipar hoje (a padrao e as 3 coletaveis da D-093).
const NOW_IDS: PackedStringArray = ["jato_agua", "arco_longo", "besta_rapida", "canhao_mare"]
## Armas que so existem depois da D-116 (etapa B): os testes de comportamento delas ficam
## vermelhos ate a D-116 entrar; os de dados valem ja.
const D116_IDS: PackedStringArray = ["disco_bumerangue", "orbe_ricochete", "lanca_geada"]

## id da arma -> id do estilo do projetil (campo `projectile` em modelos_itens.tres).
const STYLE_OF: Dictionary = {
	"jato_agua": "jato", "arco_longo": "flecha", "besta_rapida": "virote", "canhao_mare": "bola",
	"disco_bumerangue": "disco", "orbe_ricochete": "orbe", "lanca_geada": "gelo",
}
## id do estilo -> forma do nucleo do projetil em voo.
const SHAPE_OF: Dictionary = {
	"jato": "gota", "flecha": "flecha", "virote": "virote", "bola": "bola",
	"disco": "disco", "orbe": "esfera", "gelo": "lasca",
}
## id do estilo -> tipo de rastro.
const TRAIL_OF: Dictionary = {
	"jato": "agua", "flecha": "fino", "virote": "curto", "bola": "pesado",
	"disco": "giro", "orbe": "violeta", "gelo": "frio",
}
## id do estilo -> tipo de impacto (`area` = respingo em area, o do Canhao da Mare).
const IMPACT_OF: Dictionary = {
	"jato": "respingo", "flecha": "cravada", "virote": "faisca", "bola": "area",
	"disco": "corte", "orbe": "salto", "gelo": "estilhaco",
}

## Cor do time da heroina (agua, #2fd6c8): o nucleo de todo projetil dela fica nesta familia de
## matiz (graus) e longe dos projeteis inimigos.
const HERO_HUE_MIN: float = 165.0
const HERO_HUE_MAX: float = 215.0
const ENEMY_MIN_HUE_GAP: float = 60.0
const CORE_MIN_ENERGY: float = 2.0
const CORE_MIN_SATURATION: float = 0.3
const TRAIL_MAX_POINTS: int = 32
const TRAIL_MAX_LENGTH: float = 5.0
const TRAIL_HEAD_EPS: float = 0.5
const IMPACT_NEAR: float = 1.2
const IMPACT_APPEAR_FRAMES: int = 2
const IMPACT_POOL_MAX: int = 8
const MUZZLE_TOL: float = 0.15
const TARGET_POS: Vector3 = Vector3(4.0, 0.0, 0.0)
const TARGET2_POS: Vector3 = Vector3(6.0, 0.0, 2.5)
const WAIT_FRAMES: int = 240


# === dados ==============================================================================

static func canon(id: String) -> String:
	return "jato_agua" if id == "padrao" else id


func models() -> Resource:
	need_script(MODELS_SCRIPT)
	if not ResourceLoader.exists(MODELS_DATA):
		fail_test("contrato D-126: falta o recurso %s" % MODELS_DATA)
		return null
	var r: Resource = load(MODELS_DATA)
	if r == null or not need_method(r, "get_weapon"):
		return null
	return r


func entry(id: String) -> Dictionary:
	var r: Resource = models()
	if r == null:
		return {}
	var e: Dictionary = r.call(&"get_weapon", id) as Dictionary
	if e.is_empty():
		fail_test("contrato D-126: %s nao tem a arma '%s'" % [MODELS_DATA, id])
	return e


## Item da arma para `equip_weapon`: arsenal da D-116 se existir, senao os coletaveis de hoje.
## null (sem falhar) quando a arma ainda nao existe no jogo.
func item_of(id: String) -> Resource:
	if ResourceLoader.exists(ARSENAL):
		var a: Resource = load(ARSENAL)
		if a != null and a.has_method("get_weapon"):
			var w: Resource = a.call(&"get_weapon", id) as Resource
			if w != null:
				return w
	var d: Resource = load(PICKUPS_DATA)
	if d != null:
		for v: Variant in d.get("items") as Array:
			var it: Resource = v as Resource
			if it != null and str(it.get("id")) == id:
				return it
	return null


## Poe a arma `id` na mao da heroina `p`. Falha o teste (vermelho esperado ate a D-116) quando a
## arma ainda nao existe.
func equip(p: Node, id: String) -> bool:
	if id == "jato_agua":
		p.call(&"equip_weapon", null)
		return true
	var it: Resource = item_of(id)
	if it == null:
		fail_test("D-116 ainda nao entrou: nao existe o item da arma '%s' (vermelho esperado ate a D-116)" % id)
		return false
	p.call(&"equip_weapon", it)
	return true


# === modo e disparo =======================================================================

## Kiting com 1 ou 2 inimigos passivos, longe de tudo, com vida enorme.
func weapon_mode(second_enemy: bool = false) -> Node:
	var es: Array = [[TARGET_POS.x, 0, TARGET_POS.z]]
	if second_enemy:
		es.append([TARGET2_POS.x, 0, TARGET2_POS.z])
	var m: Node = await arsenal_mode({"enemies": es})
	if m == null or not need_method(m, "get_player"):
		return null
	return m


func player_of(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func target_of(m: Node, i: int = 0) -> Node3D:
	return enemy(m, i, true)


func fx_of(p: Node) -> Object:
	if not need_method(p, "get_fx"):
		return null
	return p.call(&"get_fx") as Object


func shots_root(fx: Object) -> Node3D:
	return fx.get("projectiles_root") as Node3D


## Tiros (Node3D filhos de PlayerProjectiles) visiveis agora.
func visible_shots(fx: Object) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var root: Node3D = shots_root(fx)
	if root == null:
		return out
	for c: Node in root.get_children():
		var n: Node3D = c as Node3D
		if n != null and n.visible:
			out.append(n)
	return out


## Manda atacar `e` e espera o 1o tiro aparecer. Devolve {frames (do comando ao tiro),
## shot (Node3D), at (posicao global no 1o quadro em que o tiro e visivel), frame}.
## O `physics_frame` acorda antes do processamento dos nos: o tiro lancado no quadro anterior
## ainda esta no ponto de saida.
func first_shot(p: Node3D, e: Node3D) -> Dictionary:
	var fx: Object = fx_of(p)
	if fx == null:
		return {}
	var f0: int = Engine.get_physics_frames()
	p.call(&"command_attack", e)
	for i: int in WAIT_FRAMES:
		await get_tree().physics_frame
		var v: Array[Node3D] = visible_shots(fx)
		if not v.is_empty():
			return {"frames": Engine.get_physics_frames() - f0, "shot": v[0], "at": v[0].global_position,
				"frame": Engine.get_physics_frames()}
	fail_test("a heroina nao disparou em %d quadros" % WAIT_FRAMES)
	return {}


## Modelo da arma visivel na mao e o no "Boca" dele (null se faltar).
func held_model(p: Node) -> Node3D:
	var slot: Node3D = p.find_child(SLOT_NODE, true, false) as Node3D
	if slot == null:
		fail_test("contrato D-120: a heroina nao tem o no '%s'" % SLOT_NODE)
		return null
	for c: Node in slot.get_children():
		var n: Node3D = c as Node3D
		if n != null and n.visible and n.has_meta("arma"):
			return n
	fail_test("nenhum modelo de arma visivel na mao")
	return null


func muzzle_of(model: Node3D) -> Node3D:
	return model.get_node_or_null(MUZZLE_NODE) as Node3D


# === descritores do visual (metodo get_<x>() ou meta <x>) =================================

const _GETTER: Dictionary = {
	"estilo": "get_style_id", "forma": "get_shape_id", "rastro": "get_trail_id",
	"giro": "get_spin_rate", "acento": "get_accent_color", "impacto": "get_impact_id",
}


## Valor do descritor `what` do no `n`: metodo (get_style_id, ...) ou meta (estilo, ...).
func desc(n: Object, what: String) -> Variant:
	if n == null:
		return null
	var meth: String = str(_GETTER.get(what, ""))
	if meth != "" and n.has_method(meth):
		return n.call(meth)
	if n is Node and (n as Node).has_meta(what):
		return (n as Node).get_meta(what)
	return null


# === grupos =============================================================================

func group_in(m: Node, group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if m == null or not is_instance_valid(m) or not m.is_inside_tree():
		return out
	for n: Node in m.get_tree().get_nodes_in_group(group):
		if n is Node3D and m.is_ancestor_of(n):
			out.append(n as Node3D)
	return out


func visible_in(m: Node, group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in group_in(m, group):
		if n.is_visible_in_tree():
			out.append(n)
	return out


## Visuais de projetil da heroina visiveis agora.
func hero_vfx(m: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in visible_in(m, GROUP_VFX):
		if n.has_method(&"get_team") and str(n.call(&"get_team")) == "hero":
			out.append(n)
	return out


func wait_hero_vfx(m: Node, frames: int = WAIT_FRAMES) -> Node3D:
	for i: int in frames:
		var v: Array[Node3D] = hero_vfx(m)
		if not v.is_empty():
			return v[0]
		await get_tree().physics_frame
	fail_test("nenhum visual de projetil da heroina visivel em %d quadros" % frames)
	return null


# === medidas ============================================================================

static func local_aabb(root: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var all: Array[Node] = [root]
	all.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for n: Node in all:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var t: Transform3D = Transform3D.IDENTITY
		var c: Node = mi
		while c != null and c != root:
			t = (c as Node3D).transform * t
			c = c.get_parent()
		var b: AABB = t * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func hue_gap_deg(a: Color, b: Color) -> float:
	var d: float = absf(a.h - b.h)
	return minf(d, 1.0 - d) * 360.0


## Material efetivo de uma geometria (override > override de superficie > material da malha;
## GPUParticles3D: override > material da draw_pass_1).
static func material_of(g: GeometryInstance3D) -> Material:
	if g == null:
		return null
	if g.material_override != null:
		return g.material_override
	var mesh: Mesh = null
	if g is MeshInstance3D:
		var mi: MeshInstance3D = g as MeshInstance3D
		mesh = mi.mesh
		if mesh != null and mesh.get_surface_count() > 0 and mi.get_surface_override_material(0) != null:
			return mi.get_surface_override_material(0)
	elif g is GPUParticles3D:
		mesh = (g as GPUParticles3D).draw_pass_1
	if mesh == null:
		return null
	if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
		return (mesh as PrimitiveMesh).material
	if mesh.get_surface_count() > 0:
		return mesh.surface_get_material(0)
	return null


## [ligada, energia, cor] da emissao de `mat` (BaseMaterial3D, ou ShaderMaterial com os
## parametros emission_energy e emission_color).
static func emission_of(mat: Material) -> Array:
	if mat is BaseMaterial3D:
		var b: BaseMaterial3D = mat as BaseMaterial3D
		return [b.emission_enabled, b.emission_energy_multiplier, b.emission]
	if mat is ShaderMaterial:
		var s: ShaderMaterial = mat as ShaderMaterial
		var e: Variant = s.get_shader_parameter(&"emission_energy")
		var c: Variant = s.get_shader_parameter(&"emission_color")
		var energy: float = float(e) if (e is float or e is int) else 0.0
		var col: Color = c as Color if c is Color else Color.BLACK
		return [energy > 0.0, energy, col]
	return [false, 0.0, Color.BLACK]


## Resumo textual dos parametros de um material (para comparar visuais).
static func mat_params(mat: Material) -> String:
	if mat == null:
		return "null"
	var parts: PackedStringArray = PackedStringArray([mat.get_class()])
	if mat is ShaderMaterial:
		var sm: ShaderMaterial = mat as ShaderMaterial
		if sm.shader != null:
			for u: Dictionary in sm.shader.get_shader_uniform_list():
				var v: Variant = sm.get_shader_parameter(StringName(u["name"]))
				if v is Texture:
					continue
				parts.append("%s=%s" % [u["name"], str(v)])
	elif mat is BaseMaterial3D:
		var b: BaseMaterial3D = mat as BaseMaterial3D
		parts.append("alb=%s em=%s/%s" % [str(b.albedo_color), str(b.emission), str(b.emission_energy_multiplier)])
	return " ".join(parts)


## Matizes (cor) dos estilos de projetil dos inimigos, lidos do proprio script do visual.
func enemy_colors() -> Array[Color]:
	var out: Array[Color] = []
	var s: GDScript = need_script(VFX_SCRIPT)
	if s == null:
		return out
	var consts: Dictionary = s.get_script_constant_map()
	for k: String in ["STYLE_FLAME", "STYLE_VOID", "STYLE_POKE", "STYLE_STUN", "STYLE_GOO"]:
		if consts.has(k):
			out.append(s.call(&"color_of", int(consts[k])) as Color)
	return out
