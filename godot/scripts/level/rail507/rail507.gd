extends RefCounted
## rail507: the grind rails hold up under Vesk's feet. PC only; `--no-rail507` = off.
## The rail was a ten-sided tube with open flat ends, a glow line hanging free under it and posts that stopped short of it.
## Now the tube is round, bolted couplings join its lengths, small clips carry the glow line, a buffer closes each end and
## every post has a saddle that holds the tube. Looks only: the line, the glow, the locks and the grinding are untouched.
## Couplings and clips are one multimesh each per rail; the saddle hangs under its post, so it goes where the post goes.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")
const R := 0.13           # the tube
const JOINT := 10.0       # m between couplings: few, and the tube's own colour, so nothing strobes past at grinding speed
const CLIP := 2.5         # m between clips
static var ON: bool = not OS.get_cmdline_user_args().has("--no-rail507") and Device.tier() == "pc"
static var _kits := {}
static var _mats := {}

static func sides() -> int: return 18 if ON else 10

static func _mat(k: String) -> Material:
	if not _mats.has(k): _mats[k] = M.std(Color(0.62, 0.66, 0.7), 0.85, 0.3) if k == "steel" else M.std(Color(0.14, 0.16, 0.19), 0.6, 0.45)
	return _mats[k]

static func _kit(id: String, make: Callable) -> Mesh:
	if not _kits.has(id):
		var s := J500.Shapes500.new(); make.call(s); _kits[id] = s.meshes().m
	return _kits[id]

## a coupling, its axis Y: two flanges and the bolts through them
static func _coupling(s) -> void:
	s.turn("m", [[R - 0.005, -0.09], [R + 0.014, -0.082], [R + 0.014, -0.022], [R + 0.03, -0.018], [R + 0.03, -0.003], [R + 0.02, 0.0], [R + 0.03, 0.003], [R + 0.03, 0.018],
		[R + 0.014, 0.022], [R + 0.014, 0.082], [R - 0.005, 0.09]], Transform3D.IDENTITY, 20)

## a clip in the rail's own frame (Y along it, Z up): under the tube only, out of the rider's sight: the foot that holds the glow line
static func _clip(s) -> void:
	for sx in [-1.0, 1.0]:
		s.tube("m", [Vector3(sx * 0.075, 0, -0.105), Vector3(sx * 0.056, 0, -0.16), Vector3(sx * 0.03, 0, -0.205)], 0.013, 6)
	s.tube("m", [Vector3(-0.034, 0, -0.205), Vector3(0.034, 0, -0.205)], 0.013, 6)

static func _frame(c: Curve3D, u: float, l: float) -> Transform3D:
	var a := c.sample_baked(maxf(0.0, u - 0.1)); var b := c.sample_baked(minf(l, u + 0.1))
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.98 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), c.sample_baked(u))

static func _row(to: Node3D, mesh: Mesh, mat: Material, xfs: Array, nm: String) -> void:
	if xfs.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new(); mi.name = nm; mi.multimesh = mm; mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it never moves
	to.add_child(mi)

## `path` = the rail's Path3D, `c` its curve
static func fit(path: Node3D, c: Curve3D) -> void:
	if not ON: return
	var l := c.get_baked_length()
	if l < 1.0: return
	var joints := []; var clips := []; var ends := []
	var n := maxi(1, roundi(l / JOINT))
	for i in range(1, n): joints.append(_frame(c, l * i / n, l))
	var k := maxi(1, roundi(l / CLIP))
	for i in k: clips.append(_frame(c, l * (i + 0.5) / k, l))
	for e in [0.0, l]:
		var f := _frame(c, e, l)
		ends.append(f if e > 0.0 else Transform3D(Basis(-f.basis.x, -f.basis.y, f.basis.z), f.origin))
	_row(path, _kit("coupling", _coupling), _mat("steel"), joints, "Rail507Joints")
	_row(path, _kit("clip", _clip), _mat("dark"), clips, "Rail507Clips")
	_row(path, _kit("end", func(s):      # a rubber buffer with a collar, out past the end of the tube
		s.turn("m", [[R - 0.004, -0.13], [R + 0.022, -0.12], [R + 0.022, -0.02], [R + 0.03, -0.01], [R + 0.03, 0.03], [R + 0.012, 0.075], [R * 0.6, 0.105], [0.0, 0.112]], Transform3D.IDENTITY, 24)), _mat("dark"), ends, "Rail507Ends")

## the saddle on a post (a cylinder `h` high whose top stops under the rail at `c`'s offset `u`)
static func saddle(post: Node3D, c: Curve3D, u: float) -> void:
	if not ON: return
	var f := _frame(c, u, c.get_baked_length())
	var mesh := _kit("saddle", func(s):
		s.turn("m", [[R - 0.004, -0.11], [R + 0.018, -0.1], [R + 0.018, 0.1], [R - 0.004, 0.11]], Transform3D.IDENTITY, 20)
		s.tube("m", [Vector3(0.1, 0, -0.1), Vector3(0.075, 0, -0.2), Vector3(0, 0, -0.27)], 0.03, 8)
		s.tube("m", [Vector3(-0.1, 0, -0.1), Vector3(-0.075, 0, -0.2), Vector3(0, 0, -0.27)], 0.03, 8))
	var cap := _kit("cap", func(s):      # upright on the post's own top (15 m over its middle), whatever the rail's slope
		s.turn("m", [[0.1, -0.24], [0.125, -0.22], [0.125, -0.02], [0.1, 0.01], [0.0, 0.01]], Transform3D.IDENTITY, 18))
	for e in [[mesh, Transform3D(f.basis, f.origin - post.position)], [cap, Transform3D(Basis.IDENTITY, Vector3(0, 15.0, 0))]]:
		var mi := MeshInstance3D.new(); mi.name = "Rail507Saddle"; mi.mesh = e[0]; mi.material_override = _mat("dark"); mi.transform = e[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 90.0
		mi.set_meta("rail507", true)      # (rod557 knows them by it)
		post.add_child(mi)
