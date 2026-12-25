extends SceneTree
## Bakes g1146's meshes from the shipped models: godot --headless --path . -s res://scripts/level/g1146/g1146_bake.gd
## Run it again if hornet.glb or crew_roller.glb (or seam501's crew cap) changes.
const C := preload("res://scripts/level/g1146/g1146.gd")
const B := preload("res://scripts/level/seam501/seam501_bake.gd")
const S501 := preload("res://scripts/level/seam501/seam501.gd")
const PIVOT := Vector3(0.12, 0.25, -0.32)       # art/meshy/build_chars.py hornet(): where the left wing's own middle is; the right one's is mirrored
# the clean cut: through the ball the wing sits on, at right angles to the blade (left side)
const JOINT := Vector3(0.18, 0.27, -0.17)
const BLADE := Vector3(0.45, 0.55, -0.70)
const DEEP := 0.05

func _initialize() -> void:
	hornet()
	helmet()
	quit()

static func key(p: Vector3) -> Vector3i: return Vector3i((p / 0.0003).round())
static func side_key(a: Vector3, b: Vector3) -> Array:
	var x := key(a); var y := key(b)
	return [x, y] if x < y else [y, x]

## counts how many triangles meet at each edge: 1 is an open rim
static func edges(s: Array) -> Dictionary:
	var out := {}
	for i in range(0, s.size(), 3):
		for k in 3:
			var e := side_key(s[i + k][0], s[i + (k + 1) % 3][0])
			if not out.has(e): out[e] = []
			out[e].append(i)
	return out

func hornet() -> void:
	var src := C.wing_meshes(); var body := B.soup(src.body); var before := body.size(); var taken := {}
	var by_edge := edges(body); var wings := {}
	for part: String in ["wing_L", "wing_R"]:
		var sx := 1.0 if part == "wing_L" else -1.0
		var off := PIVOT * Vector3(sx, 1, 1); var blade := (BLADE * Vector3(sx, 1, 1)).normalized()
		var from := JOINT * Vector3(sx, 1, 1) - blade * DEEP
		var wing := B.soup(src[part])
		for c: Array in wing: c[0] += off
		# from the torn rim the wing shares with the body, over the body's triangles down to the cut
		var todo: Array = []; var rim := edges(wing)
		for e: Array in rim:
			if rim[e].size() == 1 and by_edge.has(e): todo.append_array(by_edge[e])
		var mine := {}
		while not todo.is_empty():
			var i: int = todo.pop_back()
			if mine.has(i) or ((body[i][0] + body[i + 1][0] + body[i + 2][0]) / 3.0 - from).dot(blade) < 0.0: continue
			mine[i] = true; taken[i] = true
			for k in 3: todo.append_array(by_edge[side_key(body[i + k][0], body[i + (k + 1) % 3][0])])
		var piece := []
		for i: int in mine: piece.append_array(body.slice(i, i + 3))
		var cut := cap(piece, body_rest(body, mine), blade)
		wing.append_array(piece); wing.append_array(cut)
		for c: Array in wing: c[0] -= off
		wings[part] = wing
		print(part, ": ", mine.size(), " triangles moved from the body, ", cut.size() / 3, " to close the joint")
		body.append_array(turned(cut, blade))         # the same patch, seen from the other side, closes the socket
	var rest := []
	for i in range(0, body.size(), 3):
		if not taken.has(i): rest.append_array(body.slice(i, i + 3))
	print("body: ", before / 3, " triangles, now ", rest.size() / 3)
	save(src.body, rest, "body")
	for part: String in wings: save(src[part], wings[part], part)

static func body_rest(body: Array, mine: Dictionary) -> Array:
	var out := []
	for i in range(0, body.size(), 3):
		if not mine.has(i): out.append_array(body.slice(i, i + 3))
	return out

## a fan over the hole that the cut leaves in `piece`: from the edges it shares with `rest`, to a middle a little inside the joint
static func cap(piece: Array, rest: Array, blade: Vector3) -> Array:
	var there := edges(rest); var open := []; var mid := Vector3.ZERO
	var mine := edges(piece)
	for i in range(0, piece.size(), 3):
		for k in 3:
			var a: Array = piece[i + k]; var b: Array = piece[i + (k + 1) % 3]; var e := side_key(a[0], b[0])
			if mine[e].size() == 1 and there.has(e): open.append([a, b]); mid += (a[0] + b[0]) * 0.5
	if open.is_empty(): return []
	mid /= open.size(); mid -= blade * 0.012
	var t := blade.cross(Vector3.UP).normalized(); var out := []
	for e: Array in open:       # runs the other way along the shared edge, so it faces out of the wing
		for c: Array in [e[1], e[0], [mid, 0, 0, e[0][3]]]: out.append([c[0], -blade, Plane(t.x, t.y, t.z, 1), e[0][3]])
	return out

static func turned(s: Array, blade: Vector3) -> Array:
	var out := []
	for i in range(0, s.size(), 3):
		for k: int in [0, 2, 1]:
			var c: Array = s[i + k].duplicate(); c[1] = blade; out.append(c)
	return out

func save(was: ArrayMesh, s: Array, part: String) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Array in s:
		st.set_normal(c[1]); st.set_tangent(c[2]); st.set_uv(c[3]); st.add_vertex(c[0])
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	im.generate_lods(60.0, 25.0, [])
	var m := im.get_mesh()
	m.set_meta("print", S501.print_of(was))
	print("  %s: size %s (was %s), %d levels, %s" % [part, m.get_aabb(), was.get_aabb(), m.get("_surfaces")[0].get("lods", []).size(), error_string(ResourceSaver.save(m, C.path_of(part), ResourceSaver.FLAG_COMPRESS))])

## the name on the helmet: two bent sheets, 3 mm off the shell between its brim and its ridge, one on each side
func helmet() -> void:
	S501.warm()
	var shell := B.soup(S501.meshes_of("crew_roller").cap)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 24; var ny := 8; var base := 0
	for sx: float in [1.0, -1.0]:
		for j in ny + 1:
			for i in nx + 1:
				var u := float(i) / nx; var v := float(j) / ny
				var a := deg_to_rad(78.0 + (u - 0.5) * 64.0 * sx) * sx         # reads left to right from outside on both sides
				var y := lerpf(0.988, 0.878, v)
				var d := Vector3(sin(a), 0, cos(a)); var hit := outside(shell, y, d)
				st.set_normal(hit[1]); st.set_uv(Vector2(u, v)); st.add_vertex(hit[0] + hit[1] * 0.003)
		for j in ny:
			for i in nx:
				var q := base + j * (nx + 1) + i
				for k: int in [0, 1, nx + 2, 0, nx + 2, nx + 1]: st.add_index(q + k)
		base += (nx + 1) * (ny + 1)
	var m := st.commit()
	print("name: ", m.get_aabb(), " ", error_string(ResourceSaver.save(m, C.DIR % "chief.res", ResourceSaver.FLAG_COMPRESS)))

static func outside(shell: Array, y: float, d: Vector3) -> Array:
	var o := Vector3(0, y, 0) + d * 2.0; var best := [o, d]; var far := INF
	for i in range(0, shell.size(), 3):
		var p: Variant = Geometry3D.ray_intersects_triangle(o, -d, shell[i][0], shell[i + 1][0], shell[i + 2][0])
		if p == null or o.distance_to(p) >= far or Vector2(p.x, p.z).length() > 0.34: continue       # not the aerial, which stands off the shell
		far = o.distance_to(p)
		var b := Geometry3D.get_triangle_barycentric_coords(p, shell[i][0], shell[i + 1][0], shell[i + 2][0])
		best = [p, (shell[i][1] * b.x + shell[i + 1][1] * b.y + shell[i + 2][1] * b.z).normalized()]
	return best
