extends Node
## deck518 (`--no-deck518` leaves it out; PC only): in its last stand the Crane Bot runs current through every other floor
## plate. A plate about to go live was one flat see-through blue film. It now has a crisp edge and arcs crawling over it
## (shaders/deck518.gdshader). Same plates, colour, timing and strength: crane_polish.gd still sets each set's opacity on
## its old material, and this node passes it on. With reduced flashing the arcs drift instead of jumping.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-deck518") and preload("res://scripts/device.gd").tier() == "pc"
var src: Array = []      # crane_polish's two old materials
var out: Array[ShaderMaterial] = []

## `host` is crane_polish, its plates and materials just built.
static func dress(host: Node) -> void:
	if not ON: return
	var n: Node = load("res://scripts/level/deck518/deck518.gd").new(); n.name = "Deck518"
	n.src = host.mats
	var size: Vector2 = ((host.bands[0] as MeshInstance3D).mesh as PlaneMesh).size
	for s in 2:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/deck518.gdshader"); m.set_shader_parameter("size", size)
		n.out.append(m)
	for i in host.bands.size(): (host.bands[i] as MeshInstance3D).material_override = n.out[i % 2]
	host.add_child(n)

func _process(_dt: float) -> void:
	var calm: bool = preload("res://scripts/level/a11y217/a11y217.gd").on()
	for s in 2:
		var c: Color = (src[s] as StandardMaterial3D).albedo_color      # its colour turns white for the zap
		out[s].set_shader_parameter("tint", Color(c.r, c.g, c.b)); out[s].set_shader_parameter("level", c.a)
		out[s].set_shader_parameter("rate", 0.6 if calm else 11.0)
