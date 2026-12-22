extends RefCounted
## lane517 (`--no-lane517` leaves it out; PC only): the Crew Chief's charge lane was one flat see-through red slab. It now
## has crisp side lines and a fill that runs down the lane as the charge comes, like tell508's circles. chief495's chevrons
## and end bar stay. Same width, length, colour, timing and strength.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-lane517") and preload("res://scripts/device.gd").tier() == "pc"

## Shows the lane at the old slab's opacity `a`, the charge `k` (0 to 1) of the way through its wind-up.
static func paint(lane: MeshInstance3D, a: float, k: float) -> void:
	if not ON: return
	var m := lane.material_override as ShaderMaterial
	if m == null:
		m = ShaderMaterial.new(); m.shader = load("res://shaders/lane517.gdshader"); lane.material_override = m
	m.set_shader_parameter("width", (lane.mesh as BoxMesh).size.x)
	m.set_shader_parameter("glow", a); m.set_shader_parameter("grow", k)
