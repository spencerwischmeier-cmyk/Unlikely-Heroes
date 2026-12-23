extends RefCounted
## g872: the Yard Gate and the Relay Pylon's deck up close, worst five (areas/yard.gd, mast/mast_build.gd, env451/env451_kit.gd).
## PC only; `--no-g872` = off.
##   crates    two loot crates on the pylon's deck: one stood half a metre inside the generator, one had a sign's leg through its lid
##   barrier   the guard booth's raised arm hung 11 cm above and beside its post: it sits on a pin between two cheek plates
##   posts     the overhead chain's two yellow posts were bare sticks under corky rust: g635's corner angles, splices and
##             base plate, and a calmer coat of the same paint
##   pennants  env451's flags were cut out of a 64 px picture, so their edges were stairs: the taper is in the mesh now, with a hem
## No new props; nothing the player can touch moves but the two crates.
const K := preload("res://scripts/level/yard/yard_kit.gd")
const G635 := preload("res://scripts/level/g635/g635.gd")
const AL := preload("res://scripts/level/yard/arena_look.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g872") and preload("res://scripts/device.gd").tier() == "pc"

## the pylon deck's two loot crates, in layout coordinates
static func crates(old: Array[Vector3]) -> Array[Vector3]:
	if not ON: return old
	return [Vector3(41.05, old[0].y, -56.15), Vector3(47.2, old[1].y, old[1].z)]

# ------------------------------------------------------------------ the barrier arm
const PIN := Vector3(0, 0.2, 0)

static func barrier(boom: Node3D, arm: Node3D) -> void:
	if not ON: return
	arm.position = PIN + Basis(Vector3.BACK, arm.rotation.z) * Vector3(0, 2.1, 0)
	for s: float in [-1.0, 1.0]: K.bx(boom, Vector3(0, 0.16, s * 0.13), Vector3(0.34, 0.36, 0.05), "steel")
	K.cy(boom, PIN, 0.05, 0.4, "chrome", Vector3(PI / 2, 0, 0), 16)
	K.bx(boom, Vector3(0, -0.975, 0), Vector3(0.7, 0.05, 0.7), "steel")

# ------------------------------------------------------------------ the chain's posts
static var _coat: ShaderMaterial

## yard/arena_look.gd's weathered yellow with less rust, so its deep pits don't cover a whole face
static func _paint() -> ShaderMaterial:
	if _coat == null:
		var from := AL.steel_mat("yellow", false)
		_coat = ShaderMaterial.new(); _coat.shader = from.shader
		for u: Dictionary in from.shader.get_shader_uniform_list():
			var v = from.get_shader_parameter(u.name)
			if v != null: _coat.set_shader_parameter(u.name, v)
		_coat.set_shader_parameter("rust", 0.25); _coat.set_shader_parameter("streaks", 0.45)
	return _coat

static func post(L: Node3D, mi: MeshInstance3D, size: Vector3) -> void:
	if not ON or not AL.on(): return
	mi.material_override = _paint()
	preload("res://scripts/level/compat_slots.gd").set_box_half(mi, size * 0.5)
	G635.leg(L, mi.position - Vector3(0, size.y * 0.5, 0), size.x, size.y, 0.27, K.mat("yellow"), K.mat("dark"))

# ------------------------------------------------------------------ pennants
static var _flags := {}       # colour -> Mesh
static var _cloth: StandardMaterial3D

static func cloth() -> StandardMaterial3D:
	if _cloth == null:
		_cloth = StandardMaterial3D.new(); _cloth.vertex_color_use_as_albedo = true; _cloth.vertex_color_is_srgb = true
		_cloth.cull_mode = BaseMaterial3D.CULL_DISABLED; _cloth.roughness = 0.9
	return _cloth

## env451's pennant, 1.5 x 0.6 round its middle: cream hoist band, `col`, one darker stripe, a hem, a slight belly in the cloth
static func pennant(col: Color) -> Mesh:
	var key := col.to_html(false)
	if _flags.has(key): return _flags[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var us: Array[float] = [0.0, 0.05, 0.1, 0.2, 0.3, 0.4, 0.49, 0.55, 0.61, 0.7, 0.8, 0.9, 0.985]
	var vs: Array[float] = [-1.0, -0.88, 0.0, 0.88, 1.0]
	for i in us.size() - 1:
		var mid := (us[i] + us[i + 1]) * 0.5
		var c := Color(0.95, 0.92, 0.84) if mid < 0.1 else (col.darkened(0.25) if absf(mid - 0.55) < 0.06 else col)
		for j in vs.size() - 1:
			var cc := c.darkened(0.14) if j == 0 or j == vs.size() - 2 else c
			var q := [[us[i], vs[j]], [us[i + 1], vs[j]], [us[i + 1], vs[j + 1]], [us[i], vs[j + 1]]]
			for n: int in [0, 2, 1, 0, 3, 2]:
				var u: float = q[n][0]; var v: float = q[n][1]
				st.set_color(cc); st.set_normal(Vector3(-_dz(u), 0, 1).normalized())
				st.add_vertex(Vector3((u - 0.5) * 1.5, v * 0.3 * (1.0 - u * 0.92), _z(u)))
	st.index()
	_flags[key] = st.commit()
	return _flags[key]

static func _z(u: float) -> float: return 0.055 * u * sin(u * 9.0)
static func _dz(u: float) -> float: return 0.055 * (sin(u * 9.0) + u * 9.0 * cos(u * 9.0)) / 1.5
