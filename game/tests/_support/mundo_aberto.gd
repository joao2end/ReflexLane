extends RefCounted
## D-115: apoio dos testes do mundo aberto (tests/CONTRATO_mundo_aberto.md). Nao e teste.
## Grade de amostras (centro de cada celula de `step` m) sobre um retangulo XZ; mascaras em
## PackedByteArray (1 = sim); distancias por chanfro (1 / raiz 2) em metros; geodesica com fila
## de baldes (pesos 2/3 em meios metros: ortogonal 1 m, diagonal 1,5 m).

const SQRT2: float = 1.41421356
const BIG: float = 1.0e9
const N8: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const N4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## {nx, nz, rect, step, walk: PackedByteArray} com `map.is_walkable` no centro de cada celula.
static func sample(map: Object, rect: Rect2, step: float) -> Dictionary:
	var nx: int = int(floor(rect.size.x / step))
	var nz: int = int(floor(rect.size.y / step))
	var walk: PackedByteArray = PackedByteArray()
	walk.resize(nx * nz)
	for j: int in nz:
		var z: float = rect.position.y + (float(j) + 0.5) * step
		for i: int in nx:
			var x: float = rect.position.x + (float(i) + 0.5) * step
			walk[j * nx + i] = 1 if bool(map.call(&"is_walkable", x, z)) else 0
	return {"nx": nx, "nz": nz, "rect": rect, "step": step, "walk": walk}


static func pos(g: Dictionary, k: int) -> Vector2:
	var nx: int = g["nx"]
	var r: Rect2 = g["rect"]
	var s: float = g["step"]
	return Vector2(r.position.x + (float(k % nx) + 0.5) * s, r.position.y + (float(k / nx) + 0.5) * s)


static func index_of(g: Dictionary, p: Vector2) -> int:
	var r: Rect2 = g["rect"]
	var s: float = g["step"]
	var i: int = floori((p.x - r.position.x) / s)
	var j: int = floori((p.y - r.position.y) / s)
	if i < 0 or j < 0 or i >= int(g["nx"]) or j >= int(g["nz"]):
		return -1
	return j * int(g["nx"]) + i


## Componentes conexos de `mask`: {labels (-1 fora), sizes}. eight = 8 vizinhos.
static func components(g: Dictionary, mask: PackedByteArray, eight: bool) -> Dictionary:
	var nx: int = g["nx"]
	var nz: int = g["nz"]
	var labels: PackedInt32Array = PackedInt32Array()
	labels.resize(nx * nz)
	labels.fill(-1)
	var sizes: PackedInt32Array = PackedInt32Array()
	var nb: Array[Vector2i] = N8 if eight else N4
	var stack: PackedInt32Array = PackedInt32Array()
	for k0: int in nx * nz:
		if mask[k0] == 0 or labels[k0] >= 0:
			continue
		var lab: int = sizes.size()
		var n: int = 0
		stack.clear()
		stack.append(k0)
		labels[k0] = lab
		while not stack.is_empty():
			var k: int = stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			n += 1
			var i: int = k % nx
			var j: int = k / nx
			for d: Vector2i in nb:
				var a: int = i + d.x
				var b: int = j + d.y
				if a < 0 or b < 0 or a >= nx or b >= nz:
					continue
				var q: int = b * nx + a
				if mask[q] == 1 and labels[q] < 0:
					labels[q] = lab
					stack.append(q)
		sizes.append(n)
	return {"labels": labels, "sizes": sizes}


static func largest(sizes: PackedInt32Array) -> int:
	var best: int = -1
	var bs: int = -1
	for i: int in sizes.size():
		if sizes[i] > bs:
			bs = sizes[i]
			best = i
	return best


## Distancia (m, chanfro) de cada celula ate a celula-semente mais perto (`seeds[k] == 1`).
## outside_is_seed: fora da grade conta como semente (a borda fica a meia celula).
## Devolve {dist: PackedFloat32Array, label: PackedInt32Array} (label = indice da semente mais perto).
static func distance(g: Dictionary, seeds: PackedByteArray, outside_is_seed: bool) -> Dictionary:
	var nx: int = g["nx"]
	var nz: int = g["nz"]
	var s: float = g["step"]
	var d: PackedFloat32Array = PackedFloat32Array()
	d.resize(nx * nz)
	var lab: PackedInt32Array = PackedInt32Array()
	lab.resize(nx * nz)
	for k: int in nx * nz:
		if seeds[k] == 1:
			d[k] = 0.0
			lab[k] = k
		else:
			lab[k] = -1
			d[k] = BIG
			if outside_is_seed:
				var i: int = k % nx
				var j: int = k / nx
				d[k] = float(mini(mini(i, j), mini(nx - 1 - i, nz - 1 - j)) + 1) * s
	var diag: float = s * SQRT2
	# Passe para frente.
	for j: int in nz:
		for i: int in nx:
			var k: int = j * nx + i
			var best: float = d[k]
			var bl: int = lab[k]
			if i > 0 and d[k - 1] + s < best:
				best = d[k - 1] + s
				bl = lab[k - 1]
			if j > 0:
				var u: int = k - nx
				if d[u] + s < best:
					best = d[u] + s
					bl = lab[u]
				if i > 0 and d[u - 1] + diag < best:
					best = d[u - 1] + diag
					bl = lab[u - 1]
				if i < nx - 1 and d[u + 1] + diag < best:
					best = d[u + 1] + diag
					bl = lab[u + 1]
			d[k] = best
			lab[k] = bl
	# Passe para tras.
	for j: int in range(nz - 1, -1, -1):
		for i: int in range(nx - 1, -1, -1):
			var k: int = j * nx + i
			var best: float = d[k]
			var bl: int = lab[k]
			if i < nx - 1 and d[k + 1] + s < best:
				best = d[k + 1] + s
				bl = lab[k + 1]
			if j < nz - 1:
				var dn: int = k + nx
				if d[dn] + s < best:
					best = d[dn] + s
					bl = lab[dn]
				if i < nx - 1 and d[dn + 1] + diag < best:
					best = d[dn + 1] + diag
					bl = lab[dn + 1]
				if i > 0 and d[dn - 1] + diag < best:
					best = d[dn - 1] + diag
					bl = lab[dn - 1]
			d[k] = best
			lab[k] = bl
	return {"dist": d, "label": lab}


## Folga C(p) (m) de cada celula andavel ate a borda do andavel: distancia ate a celula nao
## andavel mais perto menos meia celula (0 nas nao andaveis).
static func clearance(g: Dictionary) -> PackedFloat32Array:
	var walk: PackedByteArray = g["walk"]
	var blocked: PackedByteArray = PackedByteArray()
	blocked.resize(walk.size())
	for k: int in walk.size():
		blocked[k] = 1 - walk[k]
	var d: PackedFloat32Array = distance(g, blocked, true)["dist"]
	var half: float = float(g["step"]) * 0.5
	for k: int in d.size():
		d[k] = maxf(d[k] - half, 0.0) if walk[k] == 1 else 0.0
	return d


static func threshold(walk: PackedByteArray, c: PackedFloat32Array, at_least: float) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(c.size())
	for k: int in c.size():
		out[k] = 1 if walk[k] == 1 and c[k] >= at_least - 0.0001 else 0
	return out


## Distancia andando (m) de cada celula andavel ate `sources`, por dentro do andavel (8 vizinhos,
## ortogonal 1 passo, diagonal 1,5), ate `max_m`; alem disso (ou sem caminho) fica INF.
static func geodesic(g: Dictionary, sources: PackedByteArray, max_m: float) -> PackedFloat32Array:
	var nx: int = g["nx"]
	var nz: int = g["nz"]
	var s: float = g["step"]
	var walk: PackedByteArray = g["walk"]
	var maxu: int = int(ceil(max_m / s * 2.0)) + 1
	var du: PackedInt32Array = PackedInt32Array()
	du.resize(nx * nz)
	du.fill(maxu + 10)
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(maxu + 4)
	for b: int in buckets.size():
		buckets[b] = PackedInt32Array()
	for k: int in nx * nz:
		if sources[k] == 1 and walk[k] == 1:
			du[k] = 0
			buckets[0].append(k)
	for b: int in maxu + 1:
		var list: PackedInt32Array = buckets[b]
		var idx: int = 0
		while idx < list.size():
			var k: int = list[idx]
			idx += 1
			if du[k] != b:
				continue
			var i: int = k % nx
			var j: int = k / nx
			for d: Vector2i in N8:
				var a: int = i + d.x
				var c: int = j + d.y
				if a < 0 or c < 0 or a >= nx or c >= nz:
					continue
				var q: int = c * nx + a
				if walk[q] == 0:
					continue
				var w: int = 3 if d.x != 0 and d.y != 0 else 2
				var nd: int = b + w
				if nd <= maxu and nd < du[q]:
					du[q] = nd
					buckets[nd].append(q)
		buckets[b] = list
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(nx * nz)
	for k: int in nx * nz:
		out[k] = float(du[k]) * s * 0.5 if du[k] <= maxu else INF
	return out
