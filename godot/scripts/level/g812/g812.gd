extends RefCounted
## g812 (`--no-g812` = off, PC only): Container Row up close.
##   - the colour bands on the containers were flat see-through strips hung in front of the ribs, like tape. container_crisp.gdshader
##     paints them now, so they run in and out of the ribs and wear with the rust. Same places, sizes and colours.
##   - thin crane-yard steel (0.35 m posts) was bare, lumpy metal over half its width: the worn edge had one width for every size of
##     beam. painted_steel.gdshader now fits it to the piece.
const Device := preload("res://scripts/device.gd")
const S182 := preload("res://scripts/level/sharp182/sharp182.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g812")
static var _boxes := []        # { c, sides: [[outward direction, colour, middle, half length]], v, half }

static func on() -> bool: return ON and not Device.lite()
## the bands need sharp182's container mesh and paint
static func bands() -> bool: return on() and S182.on()

static func clear() -> void: _boxes.clear()

## Remember a container's band: middle `at` on the side facing `n`, `wide` metres long, `tall` high.
static func band(c: Vector3, n: Vector3, col: Color, at: Vector3, wide: float, tall: float) -> void:
	var b = null
	for e in _boxes: if e.c.is_equal_approx(c): b = e
	if b == null: b = { c = c, sides = [] }; _boxes.append(b)
	b.sides.append([n, col, at - c, Vector2(wide, tall) * 0.5])

## sharp182 is giving `mi` its paint `m`: a container with bands gets a copy of its own
static func paint(mi: MeshInstance3D, m: ShaderMaterial) -> ShaderMaterial:
	if _boxes.is_empty() or not bands(): return m
	var o := mi.global_transform * mi.mesh.get_aabb().get_center()
	for b in _boxes:
		if o.distance_to(b.c) > 0.3: continue
		var out := m.duplicate() as ShaderMaterial
		var x := mi.global_basis.x.normalized(); var z := mi.global_basis.z.normalized()
		for s in b.sides:
			var k := "band_a" if z.dot(s[0]) > 0.0 else "band_b"
			out.set_shader_parameter(k, s[1])
			out.set_shader_parameter(k + "_at", Vector4(x.dot(s[2]), s[2].y, s[3].x, s[3].y))
		return out
	return m
