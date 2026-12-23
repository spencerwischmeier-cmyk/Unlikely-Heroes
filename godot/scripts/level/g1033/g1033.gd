extends RefCounted
## g1033 (`--no-g1033` = off, PC only): the docks and the Sky Berth up close, on the build with the night's pieces joined. Same places, no
## collider touched, no new props.
##   - the steel tread plate (the berth's boarding ramp, the Signal Mast's deck): its studs met end to end and read as rows of flowers.
##     Now they are separate, turned by turns (textures/g1033, made by art/g1033_tread.py)
##   - the heaps of broken concrete lay on a clean floor as if pasted on it: crumbs lie round their feet
##   - oil puddles shone in broad candy-coloured bands: the film's colours are narrower and duller (puddle502.gdshaderinc `film1033`)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1033") and preload("res://scripts/device.gd").tier() == "pc"

## ground.gd: the folder a floor's pictures come from
static func dir(layer: String, usual: String) -> String:
	return "res://textures/g1033/" if ON and layer == "tread" else usual

# ------------------------------------------------------------------ rubble
const CRUMBS := 110
const SECTORS := 24

## chaos.gd mesh_of(): `root` is the prop's model before its parts are merged. One more part in the chunks' own concrete, so it costs no
## draw, and goes when the heap is tidied away
static func crumbs(root: Node, name_: String) -> void:
	if not ON or name_ != "rubble": return
	var mat: Material = null; var mid := Vector2.ZERO; var low := PackedVector2Array()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not String(mi.name).begins_with("chunk"): continue
		if mat == null: mat = mi.get_active_material(0)
		var x := mi.transform; var up := mi.get_parent()
		while up is Node3D: x = (up as Node3D).transform * x; up = up.get_parent()
		for v in mi.mesh.get_faces():
			var p := x * v
			if p.y < 0.2: low.append(Vector2(p.x, p.z)); mid += Vector2(p.x, p.z)
	if low.is_empty(): return
	mid /= low.size()
	var reach := PackedFloat32Array(); reach.resize(SECTORS)      # how far the heap goes in each direction, at the floor
	for p in low:
		var k := posmod(floori((p - mid).angle() / TAU * SECTORS), SECTORS); reach[k] = maxf(reach[k], (p - mid).length())
	var rng := RandomNumberGenerator.new(); rng.seed = 1033
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in CRUMBS:
		var a := rng.randf() * TAU; var far := pow(rng.randf(), 2.2)      # most lie close to the heap
		var at := mid + Vector2.from_angle(a) * (reach[floori(a / TAU * SECTORS) % SECTORS] - 0.05 + far * 0.55)
		_crumb(st, Vector3(at.x, 0.015, at.y), lerpf(0.085, 0.022, sqrt(far)) * rng.randf_range(0.6, 1.5), rng)
	st.generate_normals(); st.index()      # the chunks are indexed: loose triangles would get lost in the merge
	var part := MeshInstance3D.new(); part.name = "crumbs"; part.mesh = st.commit(); part.material_override = mat
	root.add_child(part)

## a broken bit of concrete, `r` in size, lying on the floor: four corners and a slanting ridge, six faces
static func _crumb(st: SurfaceTool, at: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var turn := rng.randf() * TAU; var b: Array[Vector3] = []
	for k in 4: b.append(at + Vector3(0, -0.03, 0) + Vector3.RIGHT.rotated(Vector3.UP, turn + (k + rng.randf_range(-0.25, 0.25)) * TAU / 4.0) * r * rng.randf_range(0.75, 1.25))
	var mid := at + Vector3(0, r * 0.45, 0)
	var t := mid.lerp(b[0].lerp(b[1], 0.5), 0.45); var u := mid.lerp(b[2].lerp(b[3], 0.5), 0.45)      # the ridge's ends
	t.y = at.y + r * rng.randf_range(0.3, 0.7); u.y = at.y + r * rng.randf_range(0.15, 0.6)
	for v: Vector3 in [t, b[1], b[0], t, u, b[1], u, b[2], b[1], u, b[3], b[2], u, t, b[3], t, b[0], b[3]]: st.add_vertex(v)
