class_name HeroArm
extends RefCounted
## D-130: procedural overlay on the heroine's right arm (the weapon hand), applied right after
## the AnimationPlayer writes the clip pose (signal mixer_applied), so it already holds on the
## frame the clip changes (the D-072 attack blend hides the clip on its first frame):
## - hold: the hand stays at her side, a little in front of the hip, the fist upright (staff and
##   bows upright), with a damped share of the clip's arm swing (Idle/Jog/Sprint swing the right
##   hand behind the hip);
## - release: on the shot frame the arm stretches toward the target ("esticar": staff, hand and
##   throwing weapons, the tip tilted up toward the target) or raises forward to aim ("apontar":
##   bows and cannon), holds a moment and recovers back to the hold.
## Two-bone IK on upperarm_r/lowerarm_r plus the hand's rotation, in the Skeleton3D's space (the
## model faces +Z, its right is -X). Purely visual, no allocations per frame (D-002).
## Contract: tests/CONTRATO_arma_na_mao_d130.md.

const UPPER_BONE: String = "upperarm_r"
const LOWER_BONE: String = "lowerarm_r"
const HAND_BONE: String = "hand_r"
## Clips where the overlay lets go (the whole body moves: roll, jumps, death).
const FREE_CLIPS: Array[StringName] = [&"cast_q", &"death", &"jump_start", &"jump_air", &"jump_land"]

## Hand targets relative to the shoulder (upperarm_r origin), model space (m).
const HOLD_FROM_SHOULDER: Vector3 = Vector3(-0.12, -0.30, 0.17)
const AIM_FROM_SHOULDER: Vector3 = Vector3(0.0, -0.08, 0.34)
const STRETCH_FROM_SHOULDER: Vector3 = Vector3(0.07, -0.03, 0.46)
## Elbow direction hints (model space).
const HOLD_POLE: Vector3 = Vector3(-0.5, -0.3, -1.0)
const REACH_POLE: Vector3 = Vector3(-0.6, -1.0, 0.0)
## Staff tip tilt above the horizontal when stretched toward the target (degrees).
const STRETCH_TILT_DEG: float = 25.0
## Fingers of the stretched fist point inward and down (model space).
const STRETCH_FINGERS: Vector3 = Vector3(0.6, -0.8, 0.0)
## Release timeline: full reach for HOLD seconds, back to the hold over RECOVER seconds.
const REACH_HOLD_SECONDS: float = 0.16
const REACH_RECOVER_SECONDS: float = 0.32
## Share of the clip's hand swing kept around the hold point, and its smoothing per update.
const SWING_KEEP: float = 0.25
const SWING_SMOOTH: float = 0.08
const SWING_MAX: float = 0.08
## Overlay weight change per second when a free clip starts or ends.
const WEIGHT_RATE: float = 8.0
const MIN_LENGTH: float = 0.001

var _model: UnitModel
var _sk: Skeleton3D
var _upper: int = -1
var _lower: int = -1
var _hand: int = -1
## Model space -> skeleton space (rotation only; the skeleton sits unscaled under the model).
var _m2s: Basis = Basis.IDENTITY
var _weight: float = 1.0
var _reach_time: float = -1.0
var _reach_pose: String = ItemModels.POSE_AIM
var _fresh: bool = false
var _swing_mean: Vector3 = Vector3.ZERO
var _swing_ready: bool = false


## Hooks the overlay onto `model`'s skeleton and AnimationPlayer (null when either is missing).
static func attach(model: UnitModel) -> HeroArm:
	if model == null or model.model == null or model.player == null:
		return null
	var sk: Skeleton3D = model.model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return null
	var arm: HeroArm = HeroArm.new()
	arm._model = model
	arm._sk = sk
	arm._upper = sk.find_bone(UPPER_BONE)
	arm._lower = sk.find_bone(LOWER_BONE)
	arm._hand = sk.find_bone(HAND_BONE)
	if arm._upper < 0 or arm._lower < 0 or arm._hand < 0:
		return null
	var b: Basis = Basis.IDENTITY
	var n: Node = sk
	while n != null and n != model.model:
		b = (n as Node3D).basis.orthonormalized() * b
		n = n.get_parent()
	arm._m2s = b.inverse()
	model.player.mixer_applied.connect(arm.apply)
	return arm


## The shot leaves this frame: stretch ("esticar") or aim ("apontar") toward where she faces
## (the player turned her to the target just before), and hold it from this very frame.
func release(pose: String) -> void:
	_reach_pose = pose
	_reach_time = 0.0
	_fresh = true
	apply()


## Call once per physics frame (ages the release; the frame of release() does not count).
func tick(delta: float) -> void:
	if _fresh:
		_fresh = false
	elif _reach_time >= 0.0:
		_reach_time += delta
		if _reach_time > REACH_HOLD_SECONDS + REACH_RECOVER_SECONDS:
			_reach_time = -1.0
	var free: bool = _model.is_dead() or FREE_CLIPS.has(_model.current())
	_weight = move_toward(_weight, 0.0 if free else 1.0, WEIGHT_RATE * delta)
	if free:
		_reach_time = -1.0


## Weight of the release reach now (1 = fully stretched/aimed, 0 = hold).
func reach_weight() -> float:
	if _reach_time < 0.0:
		return 0.0
	if _reach_time <= REACH_HOLD_SECONDS:
		return 1.0
	return 1.0 - smoothstep(0.0, 1.0, (_reach_time - REACH_HOLD_SECONDS) / REACH_RECOVER_SECONDS)


## Writes the overlay over the pose the clip just set.
func apply() -> void:
	if _weight <= 0.0 or not is_instance_valid(_sk):
		return
	var shoulder: Vector3 = _sk.get_bone_global_pose(_upper).origin
	var anim_hand: Transform3D = _sk.get_bone_global_pose(_hand)
	# Damped swing of the clip around its running mean.
	var off: Vector3 = anim_hand.origin - shoulder
	if not _swing_ready:
		_swing_mean = off
		_swing_ready = true
	_swing_mean = _swing_mean.lerp(off, SWING_SMOOTH)
	var swing: Vector3 = ((off - _swing_mean) * SWING_KEEP).limit_length(SWING_MAX)
	var target: Vector3 = shoulder + _m2s * HOLD_FROM_SHOULDER + swing
	var basis: Basis = _m2s * _hold_basis()
	var pole: Vector3 = _m2s * HOLD_POLE
	var r: float = reach_weight()
	if r > 0.0:
		var stretch: bool = _reach_pose == ItemModels.POSE_STRETCH
		var reach: Vector3 = shoulder + _m2s * (STRETCH_FROM_SHOULDER if stretch else AIM_FROM_SHOULDER)
		target = target.lerp(reach, r)
		var reach_basis: Basis = _m2s * (_stretch_basis() if stretch else _hold_basis())
		basis = Basis(basis.get_rotation_quaternion().slerp(reach_basis.get_rotation_quaternion(), r))
		pole = pole.lerp(_m2s * REACH_POLE, r)
	if _weight < 1.0:
		target = anim_hand.origin.lerp(target, _weight)
		var q0: Quaternion = anim_hand.basis.orthonormalized().get_rotation_quaternion()
		basis = Basis(q0.slerp(basis.get_rotation_quaternion(), _weight))
	_solve(target, pole, basis)


## Fist upright at her side: fingers forward (+Y of the hand), thumb up (+Z), back outward (+X).
static func _hold_basis() -> Basis:
	var y: Vector3 = Vector3(0.0, 0.0, 1.0)
	var z: Vector3 = Vector3.UP
	return Basis(y.cross(z), y, z)


## Fist stretched: thumb (the weapon's long axis) toward the target tilted up, fingers in/down.
static func _stretch_basis() -> Basis:
	var t: float = deg_to_rad(STRETCH_TILT_DEG)
	var z: Vector3 = Vector3(0.0, sin(t), cos(t))
	var y: Vector3 = STRETCH_FINGERS - z * STRETCH_FINGERS.dot(z)
	y = y.normalized()
	return Basis(y.cross(z), y, z)


## Two-bone IK: shoulder stays, elbow bends toward `pole`, the hand reaches `target` with
## global rotation `hand_basis` (all in skeleton space).
func _solve(target: Vector3, pole: Vector3, hand_basis: Basis) -> void:
	var up_g: Transform3D = _sk.get_bone_global_pose(_upper)
	var lo_g: Transform3D = _sk.get_bone_global_pose(_lower)
	var ha_g: Transform3D = _sk.get_bone_global_pose(_hand)
	var s: Vector3 = up_g.origin
	var a: float = s.distance_to(lo_g.origin)
	var b: float = lo_g.origin.distance_to(ha_g.origin)
	if a < MIN_LENGTH or b < MIN_LENGTH:
		return
	var to: Vector3 = target - s
	var dir: Vector3 = to.normalized() if to.length() > MIN_LENGTH else Vector3.DOWN
	var d: float = clampf(to.length(), absf(a - b) + MIN_LENGTH, (a + b) * 0.999)
	var cos_s: float = clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var bend: Vector3 = pole - dir * pole.dot(dir)
	if bend.length() < MIN_LENGTH:
		bend = Vector3.DOWN - dir * dir.y
	bend = bend.normalized()
	var elbow: Vector3 = s + dir * (a * cos_s) + bend * (a * sqrt(maxf(1.0 - cos_s * cos_s, 0.0)))
	var wrist: Vector3 = s + dir * d
	_aim_bone(_upper, lo_g.origin - s, elbow - s)
	lo_g = _sk.get_bone_global_pose(_lower)
	ha_g = _sk.get_bone_global_pose(_hand)
	_aim_bone(_lower, ha_g.origin - lo_g.origin, wrist - lo_g.origin)
	_set_global_rotation(_hand, hand_basis)


## Rotates bone `i` (globally) so its child direction `from` becomes `to`.
func _aim_bone(i: int, from: Vector3, to: Vector3) -> void:
	if from.length() < MIN_LENGTH or to.length() < MIN_LENGTH:
		return
	var f: Vector3 = from.normalized()
	var t: Vector3 = to.normalized()
	if f.dot(t) > 0.99999:
		return
	var axis: Vector3 = f.cross(t)
	var q: Quaternion = Quaternion(axis.normalized(), f.angle_to(t)) if axis.length() > MIN_LENGTH else Quaternion.IDENTITY
	var g: Basis = _sk.get_bone_global_pose(i).basis.orthonormalized()
	_set_global_rotation(i, Basis(q) * g)


func _set_global_rotation(i: int, global_basis: Basis) -> void:
	var parent: int = _sk.get_bone_parent(i)
	var pb: Basis = _sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var local: Basis = pb.inverse() * global_basis.orthonormalized()
	_sk.set_bone_pose_rotation(i, local.get_rotation_quaternion())
