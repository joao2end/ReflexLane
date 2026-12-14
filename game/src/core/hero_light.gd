class_name HeroLight
extends RefCounted
## D-104 (estilo B): the warm light that follows the heroine at night. One OmniLight3D named
## "LuzHeroina", child of the heroine (so it follows her with no per-frame work), above her
## head, reaching as far as she sees (the fog of war vision radius), never casting shadows
## (only the moonlight "Sol" does, D-002). Color and energy: GraphicsParams (graficos.tres).

const NODE_NAME: String = "LuzHeroina"
## Height above her feet (m) and how fast it fades toward the edge of the radius.
const HEIGHT: float = 2.4
const ATTENUATION: float = 0.8


## Adds (or reconfigures) the light under `hero`, reaching `radius` m. Returns it.
static func attach(hero: Node3D, radius: float) -> OmniLight3D:
	var p: GraphicsParams = GraphicsParams.get_params()
	var l: OmniLight3D = hero.get_node_or_null(NODE_NAME) as OmniLight3D
	if l == null:
		l = OmniLight3D.new()
		l.name = NODE_NAME
		hero.add_child(l)
	l.position = Vector3(0.0, HEIGHT, 0.0)
	l.light_color = p.hero_light_color
	l.light_energy = p.hero_light_energy
	l.omni_range = radius
	l.omni_attenuation = ATTENUATION
	l.shadow_enabled = false
	l.light_specular = 0.3
	return l
