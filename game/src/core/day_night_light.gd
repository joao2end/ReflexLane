class_name DayNightLight
extends Resource
## D-125: one lighting key of the day and night cycle (res://data/dia_noite.tres): the sun /
## moon ("Sol"), sky, ambient, volumetric fog and the heroine's warm light at one moment.
## DayNight blends two keys; only lighting, never materials.

@export var sun_color: Color = Color.WHITE
@export var sun_energy: float = 1.0
## Elevation of the light above the horizon (degrees).
@export var sun_elevation_deg: float = 30.0
@export var sky_top_color: Color = Color.SKY_BLUE
@export var sky_horizon_color: Color = Color.LIGHT_CYAN
@export var ambient_color: Color = Color.WHITE
@export var ambient_energy: float = 1.0
@export var fog_color: Color = Color.WHITE
@export var fog_density: float = 0.006
## OmniLight3D "LuzHeroina" energy (0 = off).
@export var hero_light_energy: float = 0.0


## Writes the blend of `a` and `b` (w in [0, 1]) into this key (no allocation).
func blend(a: DayNightLight, b: DayNightLight, w: float) -> void:
	sun_color = a.sun_color.lerp(b.sun_color, w)
	sun_energy = lerpf(a.sun_energy, b.sun_energy, w)
	sun_elevation_deg = lerpf(a.sun_elevation_deg, b.sun_elevation_deg, w)
	sky_top_color = a.sky_top_color.lerp(b.sky_top_color, w)
	sky_horizon_color = a.sky_horizon_color.lerp(b.sky_horizon_color, w)
	ambient_color = a.ambient_color.lerp(b.ambient_color, w)
	ambient_energy = lerpf(a.ambient_energy, b.ambient_energy, w)
	fog_color = a.fog_color.lerp(b.fog_color, w)
	fog_density = lerpf(a.fog_density, b.fog_density, w)
	hero_light_energy = lerpf(a.hero_light_energy, b.hero_light_energy, w)


func to_dictionary() -> Dictionary:
	return {
		"sun_color": sun_color, "sun_energy": sun_energy, "sun_elevation_deg": sun_elevation_deg,
		"sky_top_color": sky_top_color, "sky_horizon_color": sky_horizon_color,
		"ambient_color": ambient_color, "ambient_energy": ambient_energy,
		"fog_color": fog_color, "fog_density": fog_density, "hero_light_energy": hero_light_energy,
	}
