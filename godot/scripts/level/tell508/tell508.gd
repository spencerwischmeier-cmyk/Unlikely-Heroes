extends RefCounted
## tell508 (`--no-tell508` leaves it out; PC only): the danger circle FX.warn_ring puts on the floor (a roller's fuse, the
## Crane Bot's stomp and sweep, crates, zappers) was a 40-sided disc inside a thin torus: corners up close, a flat film
## over everything standing in it. Now one flat plane draws it with smooth edges and a visible front to the fill,
## a little lighter in the middle. Same radius, height, colours, timing and strength, so a hit is as easy or hard to
## read as before; one draw instead of two.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-tell508") and preload("res://scripts/device.gd").tier() == "pc"
const SH := preload("res://shaders/tell508.gdshader")
static var _planes := {}      # radius -> plane, shared

## Fill `root` (already placed) and run it for `time` seconds; it frees itself.
static func build(root: Node3D, radius: float, time: float, color: Color) -> void:
	var r := snappedf(radius, 0.05)
	if not _planes.has(r):
		var p := PlaneMesh.new(); p.size = Vector2.ONE * (r * 2.0 + 0.2); _planes[r] = p
	var m := ShaderMaterial.new(); m.shader = SH
	m.set_shader_parameter("tint", color); m.set_shader_parameter("radius", r)
	m.set_shader_parameter("grow", 0.05); m.set_shader_parameter("fill", 0.28)
	var mi := MeshInstance3D.new(); mi.mesh = _planes[r]; mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var tw := root.create_tween().set_parallel()
	tw.tween_property(m, "shader_parameter/grow", 1.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(m, "shader_parameter/fill", 0.5, time)
	tw.chain().tween_callback(root.queue_free)
