class_name ReflexoRoadCamera
extends Node
## D-091: the Reflexo camera with the road on. Perspective (fov = road_camera_fov of
## res://data/terreno_reflexo.tres), behind and above the heroine, looking down the road
## toward its horizon: the floor and the elements converge to the horizon and grow as they come.
## It follows her along the road (and part of the way across, so the road stays centered) with
## a soft ease, on physics frames: with physics interpolation the drawn camera is as smooth as
## the drawn heroine. Contract: tests/CONTRATO_terreno_reflexo.md, section "D-091".

const NODE_NAME: String = "CameraEstrada"
## Height over the ground (m), distance behind the heroine along the road (m) and how much the
## view looks down (degrees). Framing (16:9 and square): the spawn line near the top of the
## screen, the heroine in the lower third (D-112: her feet ~13 degrees under the center of a
## 65 degree view), ~5 m of road visible behind her. D-112: ~10% farther than before (10,5 /
## 9 / 38) so the 22,5 m road fits; the sky carriers (D-095) stay above the top edge.
const HEIGHT: float = 11.5
const BACK: float = 10.0
const PITCH_DEG: float = 36.0
## Fraction of her across position the camera follows (0 = road always centered). D-112: with
## her at a rail, 0.3 keeps both rails on a 16:9 screen and her (and her jump peak) on a square
## one.
const FOLLOW_ACROSS: float = 0.3
## Ease rate (1/s) of the follow (exponential).
const FOLLOW_RATE: float = 6.0

var _cam: Camera3D
var _follow: Node3D
var _terrain: ReflexoTerrain
var _s: float = 0.0
var _c: float = 0.0
var _placed: bool = false


## Turns `cam` into the road camera and adds the follower under `parent`.
static func attach(parent: Node, cam: Camera3D, follow: Node3D, terrain: ReflexoTerrain, fov: float) -> ReflexoRoadCamera:
	var rc: ReflexoRoadCamera = ReflexoRoadCamera.new()
	rc.name = NODE_NAME
	rc._cam = cam
	rc._follow = follow
	rc._terrain = terrain
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	var dir: Vector3 = terrain.get_road_direction()
	cam.rotation_degrees = Vector3(-PITCH_DEG, rad_to_deg(atan2(dir.x, dir.z)), 0.0)
	parent.add_child(rc)
	rc._place(true)
	return rc


func _physics_process(delta: float) -> void:
	_place(false, delta)


## Puts the camera behind/above the followed point (`snap`: at once, no interpolated smear).
func _place(snap: bool, delta: float = 0.0) -> void:
	if _cam == null or _follow == null or _terrain == null or not _follow.is_inside_tree():
		return
	var p: Vector3 = _follow.global_position
	var ts: float = _terrain.along(p)
	var tc: float = _terrain.across(p) * FOLLOW_ACROSS
	if snap or not _placed:
		_s = ts
		_c = tc
	else:
		var k: float = 1.0 - exp(-FOLLOW_RATE * delta)
		_s += (ts - _s) * k
		_c += (tc - _c) * k
	_cam.global_position = _terrain.road_point(_s + BACK, _c) + Vector3.UP * HEIGHT
	if snap or not _placed:
		_cam.reset_physics_interpolation()
	_placed = true
