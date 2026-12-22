extends MeshInstance3D
## pond505 (`--no-pond505` = off, PC only): the plaza fountain's pool and big upper basin look like water.
## Its water is part of the fountain model: a flat painted teal surface that never moves and stops dead at the stone. A thin ring
## just over each (shaders/pool505.gdshader) adds small waves, light on the tiles, the sky at a low angle and froth at the stone;
## the painted surface shows through as the bottom. Drawing only: splash218's floor, rings and splashes keep their places.
const Device := preload("res://scripts/device.gd")
const S218 := preload("res://scripts/level/splash218/splash218.gd")
## the sculpted surface, [metres from the axis, height], measured on fountain.glb at its size in the level (24 rays a ring)
const PROFILE := [[2.4, 0.942], [2.6, 0.932], [2.75, 0.922], [2.9, 0.905], [3.0, 0.89], [3.15, 0.862], [3.22, 0.845], [3.27, 0.835]]
## the big basin above it, the same way
const BASIN := [[0.74, 1.8], [1.6, 1.797], [2.56, 1.8]]
const LIFT := 0.012
const SEG := 96
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pond505")

func _ready() -> void:
	name = "Pond505"
	position = S218.C
	_water(self, PROFILE, 0.19)
	var up := MeshInstance3D.new(); up.name = "Basin"
	_water(up, BASIN, 0.02); add_child(up)

static func _water(mi: MeshInstance3D, prof: Array, froth_in: float) -> void:
	mi.mesh = ring(prof)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/pool505.gdshader"); m.render_priority = -1    # under the splash rings
	m.set_shader_parameter("width_m", prof[-1][0] - prof[0][0])
	m.set_shader_parameter("froth_in", froth_in)
	mi.material_override = m

static func ring(prof: Array) -> ArrayMesh:
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var r0: float = prof[0][0]; var w: float = prof[-1][0] - r0
	for p in prof:
		for i in SEG + 1:
			var a := TAU * i / SEG
			v.append(Vector3(cos(a) * p[0], p[1] + LIFT, sin(a) * p[0])); nn.append(Vector3.UP); uv.append(Vector2((p[0] - r0) / w, float(i) / SEG))
	for k in prof.size() - 1:
		for i in SEG:
			var a := k * (SEG + 1) + i; var b := a + SEG + 1
			ix.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
