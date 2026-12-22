extends RefCounted
## jet532 (`--no-jet532` leaves it out; PC only): each of Vesk's jet flames was two plain cones, one inside the other, and
## the tow line a plain glowing rod. The flame is now one tapering shape that is white-hot in the middle and soft and blue
## at the edge, with the bright knots of a real jet; the line is two twisted strands. Same size, place, colours and timing
## (player.gd and jetfx425 still drive them), and nothing on Vesk himself changes.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-jet532") and preload("res://scripts/device.gd").tier() == "pc"
static var _mat: ShaderMaterial
static var _mesh: Mesh

## One flame: `core` and `outer` are player._build_flames' two cones.
static func flame(core: MeshInstance3D, outer: MeshInstance3D) -> void:
	if not ON: return
	if _mesh == null:
		var line: Array[Vector2] = [Vector2(0, 0.375), Vector2(0.062, 0.374)]
		for i in 15:
			var k := (i + 0.5) / 15.0
			line.append(Vector2(0.084 * pow(1.0 - k, 0.62) * (0.78 + 0.22 * smoothstep(0.0, 0.16, k)), lerpf(0.37, -0.375, k)))
		line.append(Vector2(0, -0.375))
		_mesh = preload("res://scripts/level/kit511/kit511.gd")._lathe(line)
		_mat = ShaderMaterial.new(); _mat.shader = preload("res://shaders/jet532_flame.gdshader")
	core.visible = false
	outer.mesh = _mesh; outer.material_override = _mat

## jetfx425 dims a flame that crosses the crosshair.
static func dim(k: float) -> void:
	if _mat != null: _mat.set_shader_parameter("dim", k)

static func line(rope: MeshInstance3D) -> void:
	if not ON: return
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/jet532_line.gdshader"); rope.material_override = m
