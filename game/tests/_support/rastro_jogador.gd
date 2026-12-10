extends RefCounted
## D-064: rastro da posicao do jogador (chao, x/z) por quadro de fisica.
## O empurrao do orbe (orbe_knockback) tira o jogador da origem, entao os testes de
## lancamento automatico medem a mira contra a posicao do jogador NO AVISO.
## Grava no sinal SceneTree.physics_frame, que vem ANTES dos _physics_process do passo:
## e a mesma posicao que o modo le ao lancar, e Engine.get_physics_frames() ali e o
## mesmo "frame" que o Log grava no reflexo/warn desse passo.
##
## Uso:
##     var rastro := Rastro.new(get_tree(), player, Vector2.ZERO)
##     ...
##     var me: Vector2 = rastro.at(int(entry.get("frame", -1)))
##     rastro.stop()

var _tree: SceneTree
var _player: Node3D
var _fallback: Vector2
var _frames: PackedInt64Array = []
var _positions: PackedVector2Array = []


## `fallback`: posicao configurada (player_pos) para avisos anteriores ao inicio do
## rastro; antes do primeiro acerto nada empurra o jogador.
func _init(tree: SceneTree, player: Node3D, fallback: Vector2 = Vector2.ZERO) -> void:
	_tree = tree
	_player = player
	_fallback = fallback
	if _tree != null and _player != null:
		_tree.physics_frame.connect(_on_physics_frame)
		_on_physics_frame()


func stop() -> void:
	if _tree != null and _tree.physics_frame.is_connected(_on_physics_frame):
		_tree.physics_frame.disconnect(_on_physics_frame)


## Posicao do jogador no inicio do quadro `frame` (ultima gravada ate ele).
func at(frame: int) -> Vector2:
	var out: Vector2 = _fallback
	for i: int in _frames.size():
		if _frames[i] > frame:
			break
		out = _positions[i]
	return out


func _on_physics_frame() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	var f: int = Engine.get_physics_frames()
	var pos: Vector2 = Vector2(_player.global_position.x, _player.global_position.z)
	if not _frames.is_empty() and _frames[_frames.size() - 1] == f:
		_positions[_positions.size() - 1] = pos
		return
	_frames.append(f)
	_positions.append(pos)
