extends RefCounted
## guard553 (`--no-guard553` leaves it out; PC only): the plain safety railings on most deck edges (level_skyharbor.gd
## railing(), the sloped and tall ones in x_geo23, x_geo26 and edge97_lift). They were a square bar and a square glowing strip
## on eight-sided sticks. The bar is a round handrail with domed ends and a slim knee rail under it, the glowing strip a thin
## rod, each post round with a foot plate, a collar and a saddle. Same nodes, materials, places and colliders, so the
## batcher still folds them into the same draws; light meshes, since there are hundreds.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-guard553") and preload("res://scripts/device.gd").tier() == "pc"
const KNEE := -0.52       # the knee rail, under the bar
static var _kept := {}

## A straight railing's bar (`knee` off for the second rail of a tall fence) or, with `glow`, its strip.
static func bar(mi: MeshInstance3D, along_x: bool, glow := false, knee := true) -> void:
	if not ON: return
	var s: Vector3 = (mi.mesh as BoxMesh).size; var len: float = s.x if along_x else s.z
	mi.mesh = _line(len, glow, knee)
	if along_x: mi.rotation.y = PI / 2

## The same for a bar made of a stretched unit box whose own Z runs along the railing.
static func sloped(mi: MeshInstance3D, glow: bool, knee := true) -> void:
	if not ON: return
	var len := mi.transform.basis.z.length()
	mi.mesh = _line(len, glow, knee); mi.transform.basis = mi.transform.basis.orthonormalized()

## A post 1 m tall round its middle; `foot` off where it stands on another railing.
static func post(mi: MeshInstance3D, foot := true) -> void:
	if not ON: return
	var key := "post %s" % foot
	if not _kept.has(key):
		var st := _tool()
		_cyl(st, 0.036, 0.042, 1.0, Vector3.ZERO, 14); _cyl(st, 0.05, 0.05, 0.05, Vector3(0, 0.1 if foot else -0.46, 0), 14); _cyl(st, 0.034, 0.056, 0.06, Vector3(0, 0.44, 0), 14)
		if foot:
			_cyl(st, 0.05, 0.075, 0.07, Vector3(0, -0.44, 0), 14); _cyl(st, 0.1, 0.105, 0.03, Vector3(0, -0.485, 0), 16)
			for i in 4: _cyl(st, 0.013, 0.013, 0.014, Vector3(sin((i + 0.5) * PI / 2) * 0.082, -0.465, cos((i + 0.5) * PI / 2) * 0.082), 6)
		_kept[key] = st.commit(); _kept[key].set_meta("made556", true)
	mi.mesh = _kept[key]

## Along Z, `len` long.
static func _line(len: float, glow: bool, knee: bool) -> Mesh:
	var key := "%.3f %s %s" % [len, glow, knee]
	if not _kept.has(key):
		var st := _tool()
		if glow: _rod(st, 0.02, len, 0.0, 8, false)
		else:
			_rod(st, 0.05, len, 0.0, 16, true)
			if knee: _rod(st, 0.02, len, KNEE, 10, false)
		_kept[key] = st.commit(); _kept[key].set_meta("made556", true)
	return _kept[key]

static func _rod(st: SurfaceTool, r: float, len: float, y: float, sides: int, domed: bool) -> void:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = len; c.radial_segments = sides; c.rings = 1; c.cap_top = not domed; c.cap_bottom = not domed
	var lie := Basis(Vector3.RIGHT, PI / 2)
	st.append_from(c, 0, Transform3D(lie, Vector3(0, y, 0)))
	if not domed: return
	var s := SphereMesh.new(); s.radius = r; s.height = r; s.is_hemisphere = true; s.radial_segments = sides; s.rings = 3
	st.append_from(s, 0, Transform3D(lie, Vector3(0, y, len * 0.5))); st.append_from(s, 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, y, -len * 0.5)))

static func _cyl(st: SurfaceTool, rt: float, rb: float, h: float, at: Vector3, sides: int) -> void:
	var c := CylinderMesh.new(); c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = sides; c.rings = 1
	st.append_from(c, 0, Transform3D(Basis.IDENTITY, at))

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st
