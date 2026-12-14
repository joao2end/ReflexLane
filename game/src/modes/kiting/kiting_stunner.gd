class_name KitingStunner
extends KitingShooter
## D-105 Atordoador (enemy_type "stunner"): walks into stun_attack_range, telegraphs a long
## stun_windup (wide magenta line toward her) and fires a slow straight bolt at where she
## stands at the release (signal fired -> KitingMode.fire_stun). A hit stuns her for
## stun_seconds (no damage). Model: the Imp, small and electric magenta.

const STUNNER_MODEL_SCALE: float = 0.72


func _load_attack(p: EloParams) -> void:
	enemy_type = KitingRun.ENEMY_STUNNER
	attack_cooldown = p.stun_attack_cooldown
	attack_range = p.stun_attack_range
	windup = p.stun_windup
	projectile_speed = p.stun_projectile_speed
	projectile_radius = p.stun_projectile_radius


func _model_scale() -> float:
	return STUNNER_MODEL_SCALE
