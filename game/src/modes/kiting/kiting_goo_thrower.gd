class_name KitingGooThrower
extends KitingShooter
## D-105 Gosmento (enemy_type "goo"): walks into goo_attack_range, telegraphs goo_windup
## seconds (Telegraph line toward her) and lobs a goo at where she stands at the release.
## The mode throws it (signal fired -> KitingMode.fire_goo): an arc that lands after
## goo_flight_seconds on a marked spot and leaves a slowing, ticking puddle.
## Model: the Imp, full size and toxic green (readable on the dark map).

const GOO_MODEL_SCALE: float = 1.0


func _load_attack(p: EloParams) -> void:
	enemy_type = KitingRun.ENEMY_GOO
	attack_cooldown = p.goo_attack_cooldown
	attack_range = p.goo_attack_range
	windup = p.goo_windup
	projectile_speed = 0.0
	projectile_radius = p.goo_puddle_radius


func _model_scale() -> float:
	return GOO_MODEL_SCALE
