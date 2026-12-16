extends RefCounted
## D-134: apoio dos testes do chefe (nao e teste). Contrato: tests/CONTRATO_chefe_d134.md.
## Usado tambem pelos testes travados que antes venciam a fase so matando os inimigos comuns:
## agora a fase so termina quando o chefe cai, entao eles matam o chefe tambem.

const META: StringName = &"chefe"


## O no e o chefe (marca meta "chefe" verdadeira).
static func is_boss(n: Variant) -> bool:
	if not (n is Object) or not is_instance_valid(n):
		return false
	var o: Object = n as Object
	return o.has_meta(META) and bool(o.get_meta(META))


## Os inimigos de `list` que nao sao o chefe.
static func regulars(list: Array) -> Array:
	var out: Array = []
	for e: Variant in list:
		if not is_boss(e):
			out.append(e)
	return out


## Os chefes de `list` (no maximo um, pelo contrato).
static func bosses(list: Array) -> Array:
	var out: Array = []
	for e: Variant in list:
		if is_boss(e):
			out.append(e)
	return out


## Mata (pela heroina) todo inimigo vivo do modo, chefe incluido. Devolve quantos.
static func kill_living(m: Node) -> int:
	var n: int = 0
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		var u: Node = e as Node
		if u == null or not is_instance_valid(u):
			continue
		if u.has_method(&"is_dead") and bool(u.call(&"is_dead")):
			continue
		u.call(&"take_damage", 1.0e9, true)
		n += 1
	return n


## Mata so o chefe vivo, se houver. Devolve true se matou.
static func kill_boss(m: Node) -> bool:
	for e: Variant in (m.call(&"get_enemies") as Array).duplicate():
		if is_boss(e):
			(e as Node).call(&"take_damage", 1.0e9, true)
			return true
	return false


## Vence a fase atual: mata os inimigos comuns e, quando surgir, o chefe, quadro a quadro,
## ate a fase mudar ou a partida acabar (no maximo `frames` quadros de fisica). Funciona com e
## sem chefe (sem chefe, a fase muda logo ao matar os comuns). Devolve true se a fase acabou.
static func clear_phase(tree: SceneTree, m: Node, frames: int = 600) -> bool:
	var run: Object = m.call(&"get_run") as Object
	var phase0: int = int(run.get("phase"))
	for i: int in frames:
		if int(run.get("phase")) != phase0 or str(run.get("state")) != "running":
			return true
		kill_living(m)
		if int(run.get("phase")) != phase0 or str(run.get("state")) != "running":
			return true
		await tree.physics_frame
	return int(run.get("phase")) != phase0 or str(run.get("state")) != "running"
