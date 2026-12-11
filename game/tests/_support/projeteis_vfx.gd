extends "res://tests/_support/contract_test.gd"
## Apoio dos testes do D-073 (projeteis com nucleo emissivo, rastro e impacto).
## Contrato: tests/CONTRATO_projeteis_vfx.md.
##
## Cada "tipo" de projetil e montado num modo de verdade (headless) e disparado pelo
## caminho normal do jogo. O visual de cada projetil em voo e um Node3D no grupo
## "projectile_vfx" (dentro da arvore do modo, visivel so enquanto voa) com:
##   get_team() -> String            "hero" | "ally" | "enemy"
##   get_core() -> GeometryInstance3D  nucleo emissivo
##   get_trail() -> GeometryInstance3D MeshInstance3D (malha de rastro) ou GPUParticles3D
##   get_trail_points() -> PackedVector3Array  posicoes de mundo do rastro, da mais antiga
##                                             para a mais nova (a mais nova = o nucleo)
## O impacto e um Node3D no grupo "projectile_impact" (pool do modo), visivel por pouco
## tempo no ponto do acerto.

const GROUP_VFX: StringName = &"projectile_vfx"
const GROUP_IMPACT: StringName = &"projectile_impact"
const KITING: String = "res://src/modes/kiting/kiting_mode.tscn"
const WAVE: String = "res://src/modes/wave/wave_mode.tscn"
const REFLEXO: String = "res://src/modes/reflexo/reflexo_mode.tscn"
const DIFFICULTY: String = "res://src/core/difficulty.gd"

const TEAM_HERO: String = "hero"
const TEAM_ALLY: String = "ally"
const TEAM_ENEMY: String = "enemy"
const TEAMS: PackedStringArray = ["hero", "ally", "enemy"]

## Todos os tipos de projetil do D-073 (o dono entre parenteses):
##   hero_attack (hero)  ataque basico da heroina
##   hero_q      (hero)  ataque fortalecido pelo Q (Deslize)
##   hero_e      (hero)  Lanca da Mare (E)
##   kiting_shot (enemy) tiro do atirador do Kiting
##   tower_enemy (enemy) tiro da torre inimiga (Wave/Farm)
##   tower_ally  (ally)  tiro da torre aliada (Wave/Farm)
##   reflexo_skillshot / reflexo_leque / reflexo_orbe / reflexo_bolha (enemy)
const KINDS: PackedStringArray = [
	"hero_attack", "hero_q", "hero_e", "kiting_shot", "tower_enemy", "tower_ally",
	"reflexo_skillshot", "reflexo_leque", "reflexo_orbe", "reflexo_bolha",
]
const KIND_TEAM: Dictionary = {
	"hero_attack": "hero", "hero_q": "hero", "hero_e": "hero", "kiting_shot": "enemy",
	"tower_enemy": "enemy", "tower_ally": "ally", "reflexo_skillshot": "enemy",
	"reflexo_leque": "enemy", "reflexo_orbe": "enemy", "reflexo_bolha": "enemy",
}

## (a) nucleo emissivo: emissao ligada, energia minima e cor saturada (cor do dono legivel).
const CORE_MIN_ENERGY: float = 2.0
const CORE_MIN_SATURATION: float = 0.3
## Cor por dono: matiz da emissao do nucleo da heroina x inimigo (e aliado x inimigo).
const OWNER_MIN_HUE_DEG: float = 60.0
## (b) rastro: no maximo isto de pontos/particulas, comprimento limitado, cabeca no nucleo.
const TRAIL_MAX_POINTS: int = 32
const TRAIL_MAX_LENGTH: float = 5.0
const TRAIL_HEAD_EPS: float = 0.5
const PARTICLES_MAX_AMOUNT: int = 64
## Frames de voo antes de olhar o rastro (para ele ter crescido).
const TRAIL_GROW_FRAMES: int = 4
## Reuso do pool: logo depois do novo disparo, todo ponto do rastro fica perto do novo
## ponto de saida (nada sobra do voo anterior).
const RESET_NEAR: float = 1.5
## (c) impacto: aparece ate IMPACT_APPEAR_FRAMES depois do acerto, perto do ponto do acerto,
## e some em ate IMPACT_MAX_SECONDS. Pool pequeno.
const IMPACT_APPEAR_FRAMES: int = 2
const IMPACT_NEAR: float = 1.2
const IMPACT_MAX_SECONDS: float = 0.6
const IMPACT_POOL_MAX: int = 8

const HERO_ENEMY_POS: Vector3 = Vector3(4.0, 0.0, 0.0)
const HERO_ENEMY2_POS: Vector3 = Vector3(-4.0, 0.0, 0.0)
const REFLEXO_FROM: Vector3 = Vector3(8.0, 0.0, 0.0)
const REFLEXO_FROM2: Vector3 = Vector3(0.0, 0.0, 8.0)
const REFLEXO_TO: Vector3 = Vector3(-4.0, 0.0, 0.0)
const LEQUE_FROM: Vector3 = Vector3(3.0, 0.0, 0.0)
const WAIT_FRAMES: int = 600


# --- montagem dos tipos ------------------------------------------------------------

func kiting_hero_mode() -> Node:
	var m: Node = spawn_mode(KITING, {
		"elo": "ouro", "player_pos": [0, 0, 0],
		"enemies": [[HERO_ENEMY_POS.x, 0, HERO_ENEMY_POS.z], [HERO_ENEMY2_POS.x, 0, HERO_ENEMY2_POS.z]],
		"enemies_passive": true,
	})
	if m == null:
		return null
	for meth: String in ["get_player", "get_enemies"]:
		if not need_method(m, meth):
			return null
	return m


func kiting_shooter_mode() -> Node:
	var r: float = ranged_range()
	var m: Node = spawn_mode(KITING, {
		"elo": "bronze", "player_pos": [0, 0, 0], "enemies": [{"pos": [r + 1.0, 0, 0], "type": "ranged"}],
	})
	if m == null:
		return null
	for meth: String in ["get_player", "get_enemies", "get_projectiles"]:
		if not need_method(m, meth):
			return null
	return m


func wave_towers_mode() -> Node:
	var m: Node = spawn_mode(WAVE, {"elo": "ouro", "waves_enabled": false, "minions_ai": false, "hold_seconds": 999.0})
	if m == null:
		return null
	for meth: String in ["get_towers", "spawn_minion", "get_projectiles", "get_minions"]:
		if not need_method(m, meth):
			return null
	var towers: Array = m.call(&"get_towers") as Array
	var ally_t: Vector3 = (towers[0] as Node3D).global_position
	var enemy_t: Vector3 = (towers[1] as Node3D).global_position
	var dir: Vector3 = (enemy_t - ally_t).normalized()
	for i: int in 3:
		m.call(&"spawn_minion", "ally", enemy_t - dir * 3.0 + Vector3(0.0, 0.0, 0.6 * float(i - 1)))
		m.call(&"spawn_minion", "enemy", ally_t + dir * 3.0 + Vector3(0.0, 0.0, 0.6 * float(i - 1)))
	return m


func reflexo_mode() -> Node:
	var m: Node = spawn_mode(REFLEXO, {
		"elo": "ouro", "spawn": "manual", "player_pos": [0, 0, 0], "max_hits": 999, "augments": "off",
	})
	if m == null:
		return null
	for meth: String in ["get_player", "fire_skill", "get_active_skills"]:
		if not need_method(m, meth):
			return null
	return m


func ranged_range() -> float:
	var s: GDScript = need_script(DIFFICULTY)
	if s == null:
		return 5.0
	var p: Object = s.call(&"params", "bronze") as Object
	return num(p, "ranged_attack_range") if p != null else 5.0


func player_of(m: Node) -> Node3D:
	return m.call(&"get_player") as Node3D


func enemy_at(m: Node, pos: Vector3) -> Node3D:
	var best: Node3D = null
	for e: Variant in m.call(&"get_enemies") as Array:
		var n: Node3D = e as Node3D
		if n != null and (best == null or ground_dist(n.global_position, pos) < ground_dist(best.global_position, pos)):
			best = n
	return best


## Monta o modo do tipo `kind` e dispara um projetil desse tipo. Devolve o modo (ou null).
## `ctx` recebe "from" (ponto de saida no chao), "team" e, quando houver, "target" (Node3D).
func start_kind(kind: String, ctx: Dictionary) -> Node:
	ctx["team"] = KIND_TEAM[kind]
	match kind:
		"hero_attack", "hero_q", "hero_e":
			var m: Node = kiting_hero_mode()
			if m == null:
				return null
			await wait_physics_frames(2)
			var p: Node3D = player_of(m)
			var e: Node3D = enemy_at(m, HERO_ENEMY_POS)
			ctx["target"] = e
			ctx["from"] = p.global_position
			if kind == "hero_attack":
				p.call(&"command_attack", e)
			elif kind == "hero_q":
				# Rola para o lado (longe o bastante para o tiro fortalecido voar alguns frames).
				p.call(&"cast_q", Vector3(0.0, 0.0, 1.5))
				p.call(&"command_attack", e)
			else:
				p.call(&"cast_e", e)
			return m
		"kiting_shot":
			var m: Node = kiting_shooter_mode()
			if m == null:
				return null
			var shooter: Node3D = null
			for e: Variant in m.call(&"get_enemies") as Array:
				if (e as Object).has_signal(&"fired"):
					shooter = e as Node3D
			if shooter == null:
				fail_test("contrato: o Kiting deveria ter um atirador (sinal fired)")
				return m
			shooter.connect(&"fired", func(from: Vector3, _aim: Vector3) -> void: ctx["from"] = from)
			ctx["target"] = player_of(m)
			return m
		"tower_enemy", "tower_ally":
			var m: Node = wave_towers_mode()
			if m == null:
				return null
			var towers: Array = m.call(&"get_towers") as Array
			var t: Node3D = (towers[1] if kind == "tower_enemy" else towers[0]) as Node3D
			ctx["from"] = t.global_position
			ctx["tower"] = t
			return m
		_:
			var m: Node = reflexo_mode()
			if m == null:
				return null
			await wait_physics_frames(2)
			var type: String = kind.trim_prefix("reflexo_")
			# Passa por cima da heroina (em 0,0,0) e segue alem dela. O leque sai de perto:
			# com numero par de dardos nao ha dardo central, e perto todos passam por cima.
			var from: Vector3 = LEQUE_FROM if type == "leque" else REFLEXO_FROM
			var id: int = int(m.call(&"fire_skill", type, from, REFLEXO_TO))
			assert_gt(id, -1, "reflexo: fire_skill(%s) deveria lancar" % type)
			ctx["from"] = from
			ctx["target"] = player_of(m)
			return m


# --- visuais ---------------------------------------------------------------------

## Visuais de projetil VISIVEIS dentro da arvore do modo `m` (opcional: so do time `team`).
func vfx_in(m: Node, team: String = "") -> Array[Node3D]:
	var out: Array[Node3D] = []
	if m == null or not is_instance_valid(m) or not m.is_inside_tree():
		return out
	for n: Node in m.get_tree().get_nodes_in_group(GROUP_VFX):
		var n3: Node3D = n as Node3D
		if n3 == null or not m.is_ancestor_of(n3) or not n3.is_visible_in_tree():
			continue
		if team != "" and (not n3.has_method(&"get_team") or str(n3.call(&"get_team")) != team):
			continue
		out.append(n3)
	return out


## Todos os nos (visiveis ou nao) de `group` dentro da arvore de `m`.
func group_in(m: Node, group: StringName) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if m == null or not is_instance_valid(m) or not m.is_inside_tree():
		return out
	for n: Node in m.get_tree().get_nodes_in_group(group):
		if n is Node3D and m.is_ancestor_of(n):
			out.append(n as Node3D)
	return out


func visible_impacts(m: Node) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node3D in group_in(m, GROUP_IMPACT):
		if n.is_visible_in_tree():
			out.append(n)
	return out


## Espera ate aparecer um visual do time `team` (frame a frame). Falha com o motivo se nao vier.
func wait_vfx(m: Node, team: String, kind: String, max_frames: int = WAIT_FRAMES) -> Node3D:
	for i: int in max_frames:
		var found: Array[Node3D] = vfx_in(m, team)
		if not found.is_empty():
			return found[0]
		await wait_physics_frames(1)
		if not is_instance_valid(m):
			return null
	var any: int = group_in(m, GROUP_VFX).size()
	fail_test("contrato D-073 (%s): nenhum no visivel no grupo \"%s\" com get_team()==\"%s\" durante o voo (%d no grupo no modo)"
		% [kind, GROUP_VFX, team, any])
	return null


func need_vfx_api(v: Node3D, kind: String) -> bool:
	for meth: String in ["get_team", "get_core", "get_trail", "get_trail_points"]:
		if not v.has_method(meth):
			fail_test("contrato D-073 (%s): o visual %s nao tem %s()" % [kind, v.name, meth])
			return false
	return true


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


static func hue_gap_deg(a: Color, b: Color) -> float:
	var d: float = absf(a.h - b.h)
	return minf(d, 1.0 - d) * 360.0


static func ground_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Confere (a) nucleo emissivo e (b) rastro de um visual em voo. Devolve a cor da emissao.
func check_core_and_trail(v: Node3D, kind: String) -> Color:
	if not need_vfx_api(v, kind):
		return Color.BLACK
	var team: String = str(v.call(&"get_team"))
	assert_has(TEAMS, team, "%s: get_team() deve ser hero/ally/enemy" % kind)
	assert_eq(team, str(KIND_TEAM[kind]), "%s: dono do projetil" % kind)
	# (a) nucleo
	var core: GeometryInstance3D = v.call(&"get_core") as GeometryInstance3D
	var col: Color = Color.BLACK
	if core == null:
		fail_test("contrato D-073 (%s): get_core() deve devolver um GeometryInstance3D" % kind)
	else:
		assert_true(core.is_visible_in_tree(), "%s: nucleo visivel durante o voo" % kind)
		var em: Array = emission_of(material_of(core))
		assert_true(bool(em[0]), "%s: material do nucleo precisa de emissao ligada" % kind)
		assert_gte(float(em[1]), CORE_MIN_ENERGY, "%s: energia da emissao do nucleo" % kind)
		col = em[2] as Color
		assert_gte(col.s, CORE_MIN_SATURATION, "%s: cor da emissao do nucleo saturada (dono legivel), veio %s"
			% [kind, col.to_html(false)])
	# (b) rastro
	var trail: GeometryInstance3D = v.call(&"get_trail") as GeometryInstance3D
	if trail == null:
		fail_test("contrato D-073 (%s): get_trail() deve devolver MeshInstance3D ou GPUParticles3D" % kind)
	else:
		assert_true(trail is MeshInstance3D or trail is GPUParticles3D,
			"%s: rastro e MeshInstance3D (malha) ou GPUParticles3D, veio %s" % [kind, trail.get_class()])
		assert_true(trail.is_visible_in_tree(), "%s: rastro visivel durante o voo" % kind)
		if trail is GPUParticles3D:
			var gp: GPUParticles3D = trail as GPUParticles3D
			assert_false(gp.local_coords, "%s: particulas do rastro com local_coords = false (ficam para tras)" % kind)
			assert_true(gp.emitting, "%s: particulas do rastro emitindo durante o voo" % kind)
			assert_not_null(gp.process_material, "%s: particulas do rastro com process_material" % kind)
			assert_lte(gp.amount, PARTICLES_MAX_AMOUNT, "%s: quantidade de particulas do rastro" % kind)
		elif trail is MeshInstance3D:
			assert_not_null((trail as MeshInstance3D).mesh, "%s: malha do rastro" % kind)
	var pts: PackedVector3Array = v.call(&"get_trail_points") as PackedVector3Array
	assert_gte(pts.size(), 2, "%s: depois de %d frames de voo o rastro tem pelo menos 2 pontos" % [kind, TRAIL_GROW_FRAMES])
	assert_lte(pts.size(), TRAIL_MAX_POINTS, "%s: rastro limitado a %d pontos" % [kind, TRAIL_MAX_POINTS])
	if pts.size() >= 2 and core != null:
		var head: Vector3 = pts[pts.size() - 1]
		var tail: Vector3 = pts[0]
		var at: Vector3 = core.global_position
		assert_lte(head.distance_to(at), TRAIL_HEAD_EPS, "%s: o ponto mais novo do rastro acompanha o nucleo" % kind)
		assert_gt(tail.distance_to(at), head.distance_to(at), "%s: o rastro fica para tras do nucleo" % kind)
		var length: float = 0.0
		for i: int in range(1, pts.size()):
			length += pts[i].distance_to(pts[i - 1])
		assert_lte(length, TRAIL_MAX_LENGTH, "%s: comprimento do rastro" % kind)
	return col


# --- acertos -----------------------------------------------------------------------

## Liga os sinais do acerto do tipo `kind`: a cada acerto, ctx["hits"] += 1 e
## ctx["hit_at"] = ponto do acerto (posicao do alvo no instante do sinal).
func hook_hits(kind: String, m: Node, ctx: Dictionary) -> void:
	ctx["hits"] = 0
	var p: Node3D = player_of(m) if m.has_method(&"get_player") else null
	match kind:
		"hero_attack", "hero_q":
			p.connect(&"attack_landed", func(t: Node3D) -> void:
				ctx["hits"] = int(ctx["hits"]) + 1
				ctx["hit_at"] = t.global_position)
		"hero_e":
			p.connect(&"knockback_applied", func(t: Node3D, _wall: bool) -> void:
				ctx["hits"] = int(ctx["hits"]) + 1
				# O empurrao pode ja ter comecado: o ponto do acerto e onde o alvo estava.
				ctx["hit_at"] = HERO_ENEMY_POS)
		"tower_enemy", "tower_ally":
			var team: String = "ally" if kind == "tower_enemy" else "enemy"
			for u: Variant in m.call(&"get_minions", team) as Array:
				var unit: Node3D = u as Node3D
				unit.connect(&"damaged", func(_amount: float, by_player: bool) -> void:
					if not by_player:
						ctx["hits"] = int(ctx["hits"]) + 1
						ctx["hit_at"] = unit.global_position)
		_:
			p.connect(&"hit_taken", func(_amount: float, _kind: String) -> void:
				ctx["hits"] = int(ctx["hits"]) + 1
				ctx["hit_at"] = p.global_position)


## Espera ate ctx["hits"] chegar a `n` (frame a frame). Devolve se chegou.
func wait_hits(ctx: Dictionary, n: int, max_frames: int = WAIT_FRAMES) -> bool:
	for i: int in max_frames:
		if int(ctx.get("hits", 0)) >= n:
			return true
		await wait_physics_frames(1)
	return int(ctx.get("hits", 0)) >= n
