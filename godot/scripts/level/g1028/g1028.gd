extends RefCounted
## g1028 (2026-12-23): things that change to a lighter shape at a distance no longer change colour as they do (PC, `--no-g1028`).
## The Roof Gardens' flowers and leaves gave way, 75 m from the middle of their beds, to the kit's old flat cards in unshaded
## paint: every bed turned from red, pink and purple to pale yellow, all at once. Their far shapes are now cut from the same
## petals, buds and leaves (fewer rows, no inner ring), with the same paint and the same shade painted on the mesh.
const Device := preload("res://scripts/device.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-g1028")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

## a flat blade of rows [along, half width, height, shade] outwards in direction `a`; two triangles a row
static func _blade(st: SurfaceTool, a: float, rows: Array, up: float) -> void:
	var dir := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a))
	for i in rows.size() - 1:
		var p: Array = rows[i]; var q: Array = rows[i + 1]
		var pm := dir * float(p[0]) + Vector3(0, p[2], 0); var qm := dir * float(q[0]) + Vector3(0, q[2], 0)
		var n := ((qm - pm).cross(side)).normalized()
		if n.y < 0.0: n = -n
		n = (n + Vector3.UP * up).normalized()
		var c := [[pm - side * float(p[1]), p[3]], [qm - side * float(q[1]), q[3]], [qm + side * float(q[1]), q[3]], [pm + side * float(p[1]), p[3]]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			var g := float(c[k][1]); st.set_color(Color(g, g, g)); st.set_normal(n); st.add_vertex(c[k][0])

static func head() -> ArrayMesh:
	if _made.has("head"): return _made.head
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5: _blade(st, TAU * k / 5.0, [[0.0, 0.06, 0.05, 0.62], [0.62, 0.37, 0.2, 0.94], [0.97, 0.14, 0.33, 1.0]], 0.35)
	return _keep("head", st)

static func centre() -> ArrayMesh:
	if _made.has("centre"): return _made.centre
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := TAU * k / 5.0; var b := TAU * (k + 1) / 5.0
		for e in [[Vector3(cos(a), 0.05, sin(a)), 0.6], [Vector3(0, 0.95, 0), 0.9], [Vector3(cos(b), 0.05, sin(b)), 0.6]]:
			var g := float(e[1]); st.set_color(Color(g, g * 0.92, g * 0.8)); st.set_normal(Vector3(cos((a + b) * 0.5) * 0.6, 0.8, sin((a + b) * 0.5) * 0.6)); st.add_vertex(e[0])
	_keep("centre", st); _made.centre = preload("res://scripts/level/g1117/g1117.gd").turn(_made.centre, "small"); return _made.centre

static func leaves() -> ArrayMesh:
	if _made.has("leaves"): return _made.leaves
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6: _blade(st, TAU * k / 6.0 + 0.3, [[0.0, 0.02, 0.0, 0.55], [0.24, 0.078, 0.2, 0.93], [0.4, 0.02, 0.17, 1.09]], 0.5)
	return _keep("leaves", st)

static func _keep(k: String, st: SurfaceTool) -> ArrayMesh:
	var m := st.commit(); m.resource_name = "g1028_" + k; _made[k] = m; return m

## the far shape for one of the gardens' batches, null when it isn't flowers or leaves
static func garden_far(near: Mesh) -> ArrayMesh:
	match String(near.resource_name):
		"bloom506_head": return head()
		"bloom506_centre": return centre()
		"bloom506_leaves": return leaves()
	return null
