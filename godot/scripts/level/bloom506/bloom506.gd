extends RefCounted
## bloom506: the Roof Gardens' flowers look like flowers up close (PC tier only; `--no-bloom506` = as before).
## Each head was five flat folded-paper diamonds around a smooth ball, over rosettes of flat pointed cards. Same places,
## sizes, tilts and colours; only the meshes change, and they fill the same space (petal tips at radius 1, height 0.35).
##   head    five cupped petals with rounded ends and a crease, and a ring of small ones inside
##   centre  a low dome of little buds instead of a ball
##   leaves  arched leaves with a midrib, a few short ones inside
## From another area (FAR_M from the middle of the beds) the old flat meshes are drawn instead: there they look the same.
## Built once in code, no textures, no colliders. The shade in the throat and at the leaf roots is painted on the mesh.
const G1028 := preload("res://scripts/level/g1028/g1028.gd")
const Device := preload("res://scripts/device.gd")
const G1032 := preload("res://scripts/level/g1032/g1032.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-bloom506")
const FAR_M := 75.0      # the gardens are within 50 m of the middle of their beds
static var LOG := OS.get_cmdline_user_args().has("--bloom506-log")
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

## a blade of rows [along, half width, height, edge lift, shade] from the middle outwards in direction `a`
static func _blade(st: SurfaceTool, a: float, rows: Array, up: float) -> void:
	var dir := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a))
	var round_ := G1032.on()      # g1032: light runs over the blade's half instead of stopping at every fold
	for i in rows.size() - 1:
		var p: Array = rows[i]; var q: Array = rows[i + 1]
		var pm := dir * float(p[0]) + Vector3(0, p[2], 0); var qm := dir * float(q[0]) + Vector3(0, q[2], 0)
		for s: float in [-1.0, 1.0]:
			var pe := dir * float(p[0]) + side * s * float(p[1]) + Vector3(0, float(p[2]) + float(p[3]), 0)
			var qe := dir * float(q[0]) + side * s * float(q[1]) + Vector3(0, float(q[2]) + float(q[3]), 0)
			for t in [[pm, qm, qe, p[4], q[4], q[4] * 0.94], [pm, qe, pe, p[4], q[4] * 0.94, p[4] * 0.94]]:
				var v0: Vector3 = t[0]; var v1: Vector3 = t[1]; var v2: Vector3 = t[2]
				var n := (v1 - v0).cross(v2 - v0)
				if n.length_squared() < 1e-9: continue
				var flip := n.y > 0.0                    # Godot fronts are clockwise: seen from above the cross points down
				if n.y < 0.0: n = -n
				n = (n.normalized() + Vector3.UP * up).normalized()
				var vs := [[v0, t[3]], [v1, t[4]], [v2, t[5]]]
				if flip: vs = [vs[0], vs[2], vs[1]]
				for e in vs:
					var g := float(e[1])
					if round_: n = G1032.petal_normal(rows, i if e[0] == pm or e[0] == pe else i + 1, s, dir, side, up)
					st.set_color(Color(g, g, g)); st.set_normal(n); st.add_vertex(e[0])

static func head() -> ArrayMesh:
	if _made.has("head"): return _made.head
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var w := 0.92 + 0.16 * _h(k, 1.0); var l := 0.94 + 0.06 * _h(k, 2.0)
		_blade(st, TAU * k / 5.0 + (_h(k, 3.0) - 0.5) * 0.12, [
			[0.0, 0.05, 0.0, 0.0, 0.55], [0.3 * l, 0.23 * w, 0.06, 0.05, 0.8], [0.62 * l, 0.37 * w, 0.17, 0.07, 1.0],
			[0.86 * l, 0.29 * w, 0.29, 0.04, 1.04], [1.0 * l, 0.1 * w, 0.34, 0.0, 1.04]], 0.35)
	for k in 5:
		_blade(st, TAU * (k + 0.5) / 5.0, [
			[0.05, 0.05, 0.05, 0.0, 0.6], [0.28, 0.16, 0.17, 0.04, 0.82], [0.5, 0.05, 0.32, 0.0, 0.96]], 0.35)
	var m := st.commit(); m.resource_name = "bloom506_head"
	_made["head"] = m
	return m

## unit ball's place (radius 1): buds in a spiral over a flattened dome
static func centre() -> ArrayMesh:
	if _made.has("centre"): return _made.centre
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 22
	for i in n:
		var f := (i + 0.5) / n
		var th := acos(1.0 - f * 1.05); var ph := i * 2.39996
		var o := Vector3(sin(th) * cos(ph), cos(th) * 0.75, sin(th) * sin(ph))
		var ax := Vector3(o.x, o.y * 1.3 + 0.15, o.z).normalized()
		var u := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.UP).normalized(); var w := ax.cross(u)
		var g := lerpf(1.05, 0.78, f)
		for k in 4:
			var a := TAU * k / 4.0; var b := TAU * (k + 1) / 4.0
			var p := o * 0.8 + (u * cos(a) + w * sin(a)) * 0.3; var q := o * 0.8 + (u * cos(b) + w * sin(b)) * 0.3
			var top := o * 0.8 + ax * 0.24
			var nr := ((u * cos((a + b) * 0.5) + w * sin((a + b) * 0.5)) * 0.7 + ax).normalized()
			for e in ([[p, 0.62], [top, 1.0], [q, 0.62]] if (top - p).cross(q - p).dot(nr) < 0.0 else [[p, 0.62], [q, 0.62], [top, 1.0]]):
				var c := g * float(e[1])
				st.set_color(Color(c, c * 0.92, c * 0.8)); st.set_normal(nr); st.add_vertex(e[0])
	var m := st.commit(); m.resource_name = "bloom506_centre"
	_made["centre"] = m
	return m

static func leaves() -> ArrayMesh:
	if _made.has("leaves"): return _made.leaves
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var inner := k >= 6
		var l := (0.38 if not inner else 0.25) * (0.88 + 0.2 * _h(k, 11.0))
		var hh := (0.2 if not inner else 0.27) * (0.85 + 0.3 * _h(k, 12.0))
		var w := (0.075 if not inner else 0.05)
		var a := TAU * k / 6.0 + 0.3 if not inner else TAU * (k - 6) / 3.0 + 0.9
		_blade(st, a + (_h(k, 13.0) - 0.5) * 0.4, [
			[0.0, 0.012, 0.0, 0.0, 0.5], [l * 0.3, w * 0.8, hh * 0.72, 0.012, 0.78], [l * 0.62, w, hh, 0.018, 1.0],
			[l * 0.88, w * 0.55, hh * 0.92, 0.01, 1.08], [l, 0.004, hh * 0.74, 0.0, 1.1]], 0.5)
	var m := st.commit(); m.resource_name = "bloom506_leaves"
	_made["leaves"] = m
	return m

## the kit's flower material, also reading the shade painted on the mesh. `own` = the colour comes from the instance.
static func shaded(m: StandardMaterial3D, own := false) -> StandardMaterial3D:
	var key := "%d%s" % [m.get_instance_id(), own]
	if _made.has(key): return _made[key]
	var c := m.duplicate() as StandardMaterial3D
	c.vertex_color_use_as_albedo = true; c.vertex_color_is_srgb = true
	if own: c.albedo_color = Color.WHITE
	_made[key] = c
	return c

## a second batch with the kit's old mesh and material, shown only where the first one ends
static func far(near: MultiMeshInstance3D, key: String, K, b: Dictionary) -> void:
	var mesh: Mesh = null
	if key.begins_with("petal_"): mesh = K.petal_mesh
	elif key == "dot": mesh = K.dot_mesh
	elif key == "leafy": mesh = K.leaf_mesh
	if mesh == null: return
	var a := near.multimesh; var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var light: Mesh = G1028.garden_far(a.mesh) if G1028.on() else null      # g1028: the same petals with fewer rows, in the same paint
	mm.mesh = light if light else mesh; mm.instance_count = a.instance_count
	for i in b.xf.size():
		mm.set_instance_transform(i, b.xf[i]); mm.set_instance_color(i, b.col[i])
	var m := MultiMeshInstance3D.new(); m.name = near.name + "_far"; m.multimesh = mm
	m.material_override = K._petal_mat(Color(0.3, 0.6, 0.28) if key == "leafy" else (Color(1.0, 0.82, 0.2) if key == "dot" else Color(key.trim_prefix("petal_"))))
	if light: m.material_override = near.material_override
	m.cast_shadow = near.cast_shadow
	near.visibility_range_end = FAR_M; m.visibility_range_begin = FAR_M
	near.get_parent().add_child(m)
	if LOG: print("[bloom506] %s: %d pieces, %d triangles near, %d far" % [key, a.instance_count, a.instance_count * a.mesh.get_faces().size() / 3, a.instance_count * mesh.get_faces().size() / 3])
