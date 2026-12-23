extends RefCounted
## g873: the tiled floors up close, on PC. Every tile, plank and tread plate had a tiny copy of the whole floor
## (joints, nails and all) laid over it as "detail", so a plank of the barge looked like a small brick floor. Now each
## shows the grain of what it is made of: clay or stone, wood, or scuffed steel. The code is the `g873` part of
## shaders/ground.gdshader. Same textures, colours, tile size and colliders. `--no-g873` leaves it out.
const Device := preload("res://scripts/device.gd")
const NAMES := ["g873", "g873s"]
const STONE := 1.0
const WOOD := 2.0
const STEEL := 3.0
## texture layer -> what it shows. Layers left out (deck, junkyard, cobbles) keep the detail they have.
const KIND := { 3: STONE, 4: STONE, 5: WOOD, 6: STEEL, 7: STONE, 8: STONE, 9: STONE }

static func wanted() -> bool:
	return Device.tier() == "pc" and not Device.lite() and not OS.get_cmdline_user_args().has("--no-g873")

static func apply(mats: Dictionary) -> void:
	var on := wanted()
	for m: ShaderMaterial in mats.values():
		if on:
			m.set_shader_parameter("g873", KIND.get(int(m.get_shader_parameter("layer")), 0.0))
			m.set_shader_parameter("g873s", KIND.get(int(m.get_shader_parameter("side_layer")), 0.0))
			continue
		for n: String in NAMES:   # nothing of it left in the shader
			m.shader.code = m.shader.code.replace("uniform float %s = 0.0;" % n, "const float %s = 0.0;" % n)

## the road barriers (models/chaos/sawhorse) stood on upside-down legs: apart at the top, together on the ground. The
## legs change sides, so they meet at the board and stand apart, and the low rail is nailed to one pair of them
static func stand(mi: MeshInstance3D, part: String) -> void:
	if part.begins_with("leg"): mi.position.z = -signf(mi.position.z) * 0.2
	elif part == "rail_lo": mi.position.z = 0.17
