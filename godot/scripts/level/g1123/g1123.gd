extends RefCounted
## g1123 (level 1, PC): the ugliest spots seen from the normal camera on 12-25. Same places, sizes and colours, nothing solid
## changed, no random numbers drawn. `--no-g1123` leaves out all of it, `--no-g1123-<part>` one part:
##   antennas  the eight panel antennas on the mast tower were bare white blocks that seemed to hang in the air: curved covers
##             with end caps and a band, clamped to a pipe with cables at the foot (mast/mast_build.gd)
##   leaves    the eight floating islands by the mast and the docks had trees like green balls and smooth lawns: a skin of
##             leaves over the crowns (leaves.res, made by manager/g1123/tools/bake.gd) and mottled turf (islet543)
##   rocks     the junk islets round Vesk's junkyard were near-black cones: isle595's layered rock in the same greys (jib535)
##   beds      bushes and grass tufts of React44 / React71 stood loose on tiles, cobbles and planks: each grows out of
##             a little earth and moss now (react44.gd)
##   bark      the boughs over the Sky Tree's and Lookout Tree's decks and the small trees' trunks were smooth brown pipes: furrows
##             and plates in the bark (garden_surface.gdshader `limb`)
const Device := preload("res://scripts/device.gd")
const LEAVES := "res://scripts/level/g1123/leaves.res"

static func on(part: String) -> bool:
	var a := OS.get_cmdline_user_args()
	return Device.tier() == "pc" and not a.has("--no-g1123") and not a.has("--no-g1123-" + part)

# ------------------------------------------------------------------ antennas
static var _kept := {}

## `pn`: the box (0.36 x 1.5 x 0.14, outward = +z); the pipe, clamps, caps and cables join `root` in the tower's own steel
static func antenna(pn: MeshInstance3D, steel: Material, red: Material) -> void:
	if not on("antennas"): return
	if not _kept.has("cover"):
		# outline of the cover seen from above: flat back, bowed front
		var out := PackedVector2Array([Vector2(-0.18, -0.07), Vector2(-0.18, -0.01)])
		for i in 9: var a := lerpf(-1.0, 1.0, i / 8.0); out.append(Vector2(a * 0.172, 0.005 + 0.065 * sqrt(maxf(0.0, 1.0 - a * a * 0.85))))
		out.append(Vector2(0.18, -0.01)); out.append(Vector2(0.18, -0.07))
		var st := _tool(); _prism(st, out, -0.69, 0.69, 1.0, true); _kept["cover"] = st.commit()
		st = _tool(); _prism(st, out, 0.36, 0.44, 1.02, true); _kept["band"] = st.commit()
		st = _tool()
		for y: float in [-0.75, 0.68]: _prism(st, out, y, y + 0.07, 1.06, true)
		_tube(st, [Vector3(0, -0.92, -0.2), Vector3(0, 0.86, -0.2)], 0.038, 8)
		for y: float in [-0.5, 0.5]:
			_box(st, Vector3(0, y, -0.115), Vector3(0.2, 0.09, 0.1)); _box(st, Vector3(0, y, -0.2), Vector3(0.14, 0.07, 0.12))
			for x: float in [-0.055, 0.055]: _tube(st, [Vector3(x, y, -0.2), Vector3(x, y, -0.29)], 0.012, 6)
		for x: float in [-0.1, 0.0, 0.1]:      # plugs in the lower cap and their cables back to the pipe
			_tube(st, [Vector3(x, -0.74, 0.0), Vector3(x, -0.81, 0.0)], 0.022, 8)
			_tube(st, [Vector3(x, -0.8, 0.0), Vector3(x * 0.95, -0.87, -0.02), Vector3(x * 0.7, -0.91, -0.08), Vector3(x * 0.45, -0.88, -0.15), Vector3(x * 0.4, -0.78, -0.165)], 0.012, 6)
		_kept["steel"] = st.commit()
		var m := StandardMaterial3D.new(); m.albedo_color = Color(0.83, 0.815, 0.77); m.roughness = 0.42; _kept["enamel"] = m
	pn.scale = Vector3.ONE; pn.mesh = _kept["cover"]; pn.material_override = _kept["enamel"]
	for e in [["steel", steel], ["band", red]]:
		var mi := MeshInstance3D.new(); mi.mesh = _kept[e[0]]; mi.material_override = e[1]; pn.get_parent().add_child(mi); mi.transform = pn.transform

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

## one triangle seen from the side `n` points to (Godot draws clockwise corners)
static func _tri(st: SurfaceTool, p: Array, n: Array) -> void:
	var turn: bool = (p[2] - p[0]).cross(p[1] - p[0]).dot(n[0]) < 0.0
	for i: int in ([0, 2, 1] if turn else [0, 1, 2]): st.set_normal(n[i]); st.add_vertex(p[i])

static func _quad(st: SurfaceTool, p: Array, n: Array) -> void:
	_tri(st, [p[0], p[1], p[2]], [n[0], n[1], n[2]]); _tri(st, [p[0], p[2], p[3]], [n[0], n[2], n[3]])

## the outline (x, z) drawn up from y0 to y1; the bowed front shades smoothly
static func _prism(st: SurfaceTool, o: PackedVector2Array, y0: float, y1: float, k: float, caps: bool) -> void:
	var n := o.size()
	for i in n:
		var a := o[i] * k; var b := o[(i + 1) % n] * k; var f := Vector3(b.y - a.y, 0, a.x - b.x).normalized()
		var mid := (a + b) * 0.5; if f.dot(Vector3(mid.x, 0, mid.y)) < 0.0: f = -f
		var na := f; var nb := f
		if i >= 2 and i < n - 3: na = Vector3(a.x * 1.2, 0, 0.12).normalized(); nb = Vector3(b.x * 1.2, 0, 0.12).normalized()
		_quad(st, [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)], [na, nb, nb, na])
	if caps:
		for y: float in [y0, y1]:
			var up := Vector3.UP if y == y1 else Vector3.DOWN
			for i in n: _tri(st, [Vector3(0, y, 0), Vector3(o[i].x * k, y, o[i].y * k), Vector3(o[(i + 1) % n].x * k, y, o[(i + 1) % n].y * k)], [up, up, up])

static func _box(st: SurfaceTool, c: Vector3, s: Vector3) -> void:
	for ax in 3: for sg: float in [-1.0, 1.0]:
		var n := Vector3.ZERO; n[ax] = sg; var u := Vector3.ZERO; u[(ax + 1) % 3] = s[(ax + 1) % 3] * 0.5; var v := Vector3.ZERO; v[(ax + 2) % 3] = s[(ax + 2) % 3] * 0.5
		var m := c + n * s[ax] * 0.5
		_quad(st, [m - u - v, m + u - v, m + u + v, m - u + v], [n, n, n, n])

static func _tube(st: SurfaceTool, path: Array, r: float, sides: int) -> void:
	var rings := []
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var u := d.cross(Vector3(0.31, 0.22, 0.92)).normalized(); var v := d.cross(u); var ring := []
		for s in sides: ring.append(u * cos(TAU * s / sides) + v * sin(TAU * s / sides))
		rings.append(ring)
	for i in path.size() - 1:
		for s in sides:
			var t := (s + 1) % sides
			_quad(st, [path[i] + rings[i][s] * r, path[i] + rings[i][t] * r, path[i + 1] + rings[i + 1][t] * r, path[i + 1] + rings[i + 1][s] * r], [rings[i][s], rings[i][t], rings[i + 1][t], rings[i + 1][s]])
	for e: int in [0, path.size() - 1]:
		var n: Vector3 = (path[e] - path[1 if e == 0 else e - 1]).normalized()
		for s in sides: _tri(st, [path[e], path[e] + rings[e][s] * r, path[e] + rings[e][(s + 1) % sides] * r], [n, n, n])

# ------------------------------------------------------------------ leaves
## islet543's shader: crowns fall back a shade under their leaves, the lawn gets clumps and bare streaks
const TURF := """	c = c;
	float green = smoothstep(0.02, 0.08, c.g - max(c.r, c.b)) * (1.0 - isrock);
	if (green > 0.01) {
		float gpx = length(fwidth(wp)); float crown = step(0.5, my);
		float a = n3(wp * 0.9); float b = mix(0.5, n3(wp * 3.7), clamp(1.6 - gpx * 5.0, 0.0, 1.0)); float d = mix(0.5, n3(wp * vec3(13.0, 5.0, 13.0)), clamp(1.6 - gpx * 16.0, 0.0, 1.0));
		vec3 lawn = c * (0.62 + 0.36 * a + 0.3 * b + 0.34 * d) * mix(vec3(1.12, 1.0, 0.85), vec3(0.86, 1.02, 0.95), smoothstep(0.35, 0.65, a));
		c = mix(c, mix(lawn, c * 0.8, crown), green);
		ROUGHNESS = mix(ROUGHNESS, 0.95, green);
	}
	ALBEDO = c;
}
"""
static func turf(code: String) -> String:
	return code.replace("	ALBEDO = c;\n}\n", TURF.trim_prefix("	c = c;\n")) if on("leaves") else code

static func leaves(mi: MeshInstance3D) -> void:
	if not on("leaves"): return
	if not _kept.has("leaf"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.8; m.metallic_specular = 0.25
		m.cull_mode = BaseMaterial3D.CULL_DISABLED; _kept["leaf"] = m
	var l := MeshInstance3D.new(); l.name = "Leaves1123"; l.mesh = load(LEAVES); l.material_override = _kept["leaf"]; mi.add_child(l)

# ------------------------------------------------------------------ rocks
static func rock(r: float, n: int) -> Mesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 11230 + n
	return load("res://scripts/level/isle595/isle595.gd")._rock(rng, r, r * 0.14, r * 1.6, 22, 7)

static func stone() -> Material:
	if not _kept.has("stone"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95
		m.albedo_color = Color(0.4, 0.38, 0.42); _kept["stone"] = m
	return _kept["stone"]

# ------------------------------------------------------------------ bark
static func bark(from: ShaderMaterial) -> Material:
	if not on("bark"): return null
	var m := from.duplicate() as ShaderMaterial; m.set_shader_parameter("limb", 1.0); return m

# ------------------------------------------------------------------ beds
## called for each bush and tuft as react44 sets it down: `list` keeps where its earth goes
static func bed(R: Node3D, list: Array, item: Dictionary) -> void:
	if not item.sub in ["shrub", "tuft"] or not on("beds"): return
	var p: Vector3 = item.home
	if p.y > 8.0 and p.x < -40.0: return      # the Roof Gardens have lawns and beds of their own
	var s: float = item.base_scale.x * (1.24 if item.sub == "shrub" else 0.66)
	for k in 6:      # a step or an edge close by: a smaller heap
		if absf(R._floor(p + Vector3(cos(k * PI / 3), 0, sin(k * PI / 3)) * 0.62 * s, item.floor_y) - item.floor_y) > 0.02: s *= 0.75; break
	list.append([Transform3D(Basis(Vector3.UP, fposmod(p.x * 3.7 + p.z * 5.3, TAU)).scaled(Vector3(s, 1.0, s)), Vector3(p.x, item.floor_y, p.z)), item.node])

## one node and one draw for all of a system's beds
static func beds(R: Node3D, list: Array) -> void:
	if list.is_empty(): return
	if not _kept.has("bed"):
		_kept["bed"] = _bed_mesh()
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.97; m.metallic_specular = 0.2; _kept["earth"] = m
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _kept["bed"]; mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i][0]); _follow(mm, i, list[i][1], list[i][0])
		if T1125: (list[i][1] as Node3D).visibility_changed.connect(_follow.bind(mm, i, list[i][1], list[i][0]))
	var mi := MultiMeshInstance3D.new(); mi.name = "Beds1123"; mi.multimesh = mm; mi.material_override = _kept["earth"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 70.0; mi.visibility_range_end_margin = 5.0
	R.add_child(mi); mi.global_transform = Transform3D()
	list.clear()

## t1125: another pass can hide a bush (vault574 clears the climb crates of what grew inside them): its earth goes with it
static var T1125: bool = not OS.get_cmdline_user_args().has("--no-t1125")
static func _follow(mm: MultiMesh, i: int, bush: Node3D, at: Transform3D) -> void:
	if T1125: mm.set_instance_transform(i, at if bush.visible else Transform3D(Basis.from_scale(Vector3.ZERO), at.origin))

static func _h(i: int, k: float) -> float: return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)

## a low heap of earth with a ragged rim, crumbs and moss, 1.2 m wide and 7 cm high
static func _bed_mesh() -> ArrayMesh:
	var st := _tool(); var n := 28; var rows := []
	var earth := Color(0.33, 0.235, 0.17); var dark := Color(0.23, 0.16, 0.125); var moss := Color(0.36, 0.45, 0.2)
	for e: Array in [[0.3, 0.07], [0.55, 0.058], [0.78, 0.036], [0.93, 0.016], [1.0, 0.002]]:
		var row := []
		for i in n:
			var a := TAU * i / n; var rim := 0.5 + 0.06 * sin(a * 3.0 + 1.0) + 0.045 * sin(a * 7.0) + 0.05 * _h(i, 3.0)
			row.append(Vector3(cos(a) * rim * e[0], maxf(0.002, e[1] + (_h(i, e[0]) - 0.5) * 0.016 * float(e[0] < 0.95)), sin(a) * rim * e[0]))
		rows.append(row)
	var col := func(p: Vector3) -> Color:
		var k := 0.5 + 0.5 * sin(p.x * 11.0 + 2.0 * sin(p.z * 7.0)) * cos(p.z * 9.0)
		return earth.lerp(dark, _h(int(p.x * 997.0) + int(p.z * 613.0) * 7, 1.0)).lerp(moss, smoothstep(0.55, 0.85, k) * 0.8)
	var top := Vector3(0, 0.075, 0)
	var put := func(p: Array, c: Array) -> void:
		var f: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]); var turn := f.y < 0.0; f = (f * (-1.0 if turn else 1.0)).normalized()
		for i: int in ([0, 2, 1] if turn else [0, 1, 2]):
			st.set_normal((f + Vector3(p[i].x, 0.6, p[i].z)).normalized()); st.set_color(c[i]); st.add_vertex(p[i])
	for i in n:
		var j := (i + 1) % n
		put.call([top, rows[0][i], rows[0][j]], [dark, col.call(rows[0][i]), col.call(rows[0][j])])
		for k in rows.size() - 1:
			var q := [rows[k][i], rows[k + 1][i], rows[k + 1][j], rows[k][j]]; var c := q.map(func(v): return col.call(v))
			put.call([q[0], q[1], q[2]], [c[0], c[1], c[2]]); put.call([q[0], q[2], q[3]], [c[0], c[2], c[3]])
	for i in 34:      # crumbs, some of them spilled over the rim
		var a := TAU * _h(i, 5.0); var d := 0.34 + 0.32 * _h(i, 6.0); var r := 0.012 + 0.02 * _h(i, 7.0); var c0 := Vector3(cos(a) * d, r * 0.4 + 0.03 * clampf((0.55 - d) * 5.0, 0.0, 1.0), sin(a) * d)
		var cc := earth.lerp(dark, _h(i, 8.0)) * (0.85 + 0.4 * _h(i, 9.0)); cc.a = 1.0; var tip := c0 + Vector3(0, r, 0); var base := []
		for k in 4: base.append(c0 + Vector3(cos(a + k * PI / 2) * r * 1.3, -r * 0.5, sin(a + k * PI / 2) * r))
		for k in 4: put.call([tip, base[k], base[(k + 1) % 4]], [cc, cc * 0.8, cc * 0.8])
	return st.commit()
