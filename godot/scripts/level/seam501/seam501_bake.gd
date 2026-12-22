extends SceneTree
## Bakes seam501's roller and work crew meshes from the shipped models: godot --headless --path . -s res://scripts/level/seam501/seam501_bake.gd
## Run it again if roller.glb or crew_roller.glb changes. What art/meshy/build_chars.py left behind when it split them into ball and head:
## the ball's two halves were cut along whole triangles, so they met in a saw-tooth (or an open slit), and scraps of the ball's upper
## shell stayed on the head and stood still while the ball rolled under them.
const C := preload("res://scripts/level/seam501/seam501.gd")
const UP := Vector3.UP
# a corner is [point, normal, tangent (Plane: xyz + side), uv]; a mesh is a flat list of corners, three to a triangle

func _initialize() -> void:
	for k: String in C.KINDS:
		var src := C.meshes_of(k)
		var red := func(_u: Vector2) -> bool: return false
		if k == "roller":
			var im := (src.ball.surface_get_material(0) as BaseMaterial3D).albedo_texture.get_image(); im.decompress()
			red = func(u: Vector2) -> bool:
				var c := im.get_pixel(int(fposmod(u.x, 1.0) * im.get_width()) % im.get_width(), int(fposmod(u.y, 1.0) * im.get_height()) % im.get_height())
				return c.r > 0.3 and c.g < c.r * 0.45
		var r: float = C.KINDS[k].r
		var ball := soup(src.ball); var cap := soup(src.cap)
		var low := pick(ball, func(c: Vector3, _t: Array) -> bool: return c.y < 0.0)
		save(k, "ball", src.ball, whole_ball(low, r, C.KINDS[k].cut, C.KINDS[k].flat))
		save(k, "cap", src.cap, roller_head(cap, low, r, red) if k == "roller" else crew_head(cap, r))
	quit()

static func soup(m: ArrayMesh) -> Array:
	var a := m.surface_get_arrays(0); var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]; var out := []
	for i: int in a[Mesh.ARRAY_INDEX]:
		out.append([a[Mesh.ARRAY_VERTEX][i], a[Mesh.ARRAY_NORMAL][i], Plane(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2], tg[i * 4 + 3]), a[Mesh.ARRAY_TEX_UV][i]])
	return out

static func pick(s: Array, keep: Callable) -> Array:
	var out := []
	for i in range(0, s.size(), 3):
		var t := s.slice(i, i + 3)
		if keep.call((t[0][0] + t[1][0] + t[2][0]) / 3.0, t): out.append_array(t)
	return out

static func lerp_corner(a: Array, b: Array, f: float) -> Array:
	var ta: Plane = a[2]; var tb: Plane = b[2]
	var t := ta.normal.lerp(tb.normal, f).normalized()
	return [a[0].lerp(b[0], f), a[1].lerp(b[1], f).normalized(), Plane(t.x, t.y, t.z, ta.d), a[3].lerp(b[3], f)]

## keeps the part of every triangle where `side` (a signed distance) is at or below zero
static func clip(s: Array, side: Callable) -> Array:
	var out := []
	for i in range(0, s.size(), 3):
		var poly := []
		for k in 3:
			var a: Array = s[i + k]; var b: Array = s[i + (k + 1) % 3]
			var da: float = side.call(a[0]); var db: float = side.call(b[0])
			if da <= 0.0: poly.append(a)
			if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0): poly.append(lerp_corner(a, b, da / (da - db)))
		for k in range(1, poly.size() - 1): out.append_array([poly[0], poly[k], poly[k + 1]])
	return out

static func lat(p: Vector3) -> float: return atan2(p.y, Vector2(p.x, p.z).length())

## the lower half cut cleanly `cut` radians below the middle, eased up to the middle (every point moves by at most `cut`), then mirrored:
## both halves share their rim exactly. Parts that stand proud of the ball are pressed in by `flat`, so they pass under the head's shell.
static func whole_ball(low: Array, r: float, cut: float, flat: float) -> Array:
	var s := clip(low, func(p: Vector3) -> float: return lat(p) + cut)
	var out := []
	var half := PI / 2.0
	for i in s.size():
		var c: Array = s[i]; var p: Vector3 = c[0]
		var f := lat(p); var g := minf(-half + (f + half) * half / (half - cut), 0.0)
		var ax := Vector3(p.x, 0, p.z)
		ax = ax.normalized().cross(UP) if ax.length_squared() > 1e-10 else Vector3.RIGHT
		var q := p.rotated(ax, g - f)
		var d := q.length()
		if d > r: q *= (r + (d - r) * flat) / d
		if g > -1e-4: q.y = 0.0
		var t: Plane = c[2]; var tn := t.normal.rotated(ax, g - f)
		s[i] = [q, (c[1] as Vector3).rotated(ax, g - f), Plane(tn.x, tn.y, tn.z, t.d), c[3]]
	out.append_array(s)
	var m := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	for i in range(0, s.size(), 3):
		for k: int in [0, 2, 1]:
			var c: Array = s[i + k]; var tn: Vector3 = m.call((c[2] as Plane).normal)
			out.append([m.call(c[0]), m.call(c[1]), Plane(tn.x, tn.y, tn.z, -(c[2] as Plane).d), c[3]])
	return out

## the roller's head keeps its shoulder shell. The strip of the red trim that went to the ball comes back to it, the side panels end in
## a straight hem, loose scraps and the inner wall go, and the shell sits a little proud so the ball no longer cuts through it.
static func roller_head(cap: Array, low: Array, r: float, red: Callable) -> Array:
	var is_trim := func(c: Vector3, t: Array) -> bool: return c.length() > r * 1.09 or (c.length() > r * 1.045 and red.call((t[0][3] + t[1][3] + t[2][3]) / 3.0))
	var trim := pick(low, func(c: Vector3, t: Array) -> bool: return c.y > -0.06 and is_trim.call(c, t))
	var shell := func(c: Vector3) -> bool: return c.y < 0.3 and c.length() < r * 1.16
	var keep := pick(cap, func(c: Vector3, t: Array) -> bool: return not shell.call(c) or is_trim.call(c, t))
	var rest := pick(cap, func(c: Vector3, t: Array) -> bool: return shell.call(c) and not is_trim.call(c, t) and c.length() > r * 0.96)
	rest = clip(rest, func(p: Vector3) -> float: return 0.012 - p.y)
	var out := drop_scraps(keep + trim + rest, 0.12)
	for i in out.size():
		var p: Vector3 = out[i][0]
		if p.length() < r * 1.2: out[i] = [p * (1.0 + 0.03 * (1.0 - smoothstep(0.34, 0.5, p.y))), out[i][1], out[i][2], out[i][3]]
	return out

## loose pieces shorter than `size` go
static func drop_scraps(s: Array, size: float) -> Array:
	var up := PackedInt32Array(); up.resize(s.size() / 3)
	for i in up.size(): up[i] = i
	var top := func(i: int) -> int:
		while up[i] != i: i = up[i]
		return i
	var at := {}
	for i in s.size():
		var q := Vector3i(((s[i][0] as Vector3) * 20000.0).round())
		if at.has(q): up[top.call(i / 3)] = top.call(at[q])
		else: at[q] = i / 3
	var box := {}
	for i in s.size():
		var o: int = top.call(i / 3)
		box[o] = (box[o] as AABB).expand(s[i][0]) if box.has(o) else AABB(s[i][0], Vector3.ZERO)
	var out := []
	for i in s.size():
		if (box[top.call(i / 3)] as AABB).size.length() >= size: out.append(s[i])
	return out

## the work crew's head loses every scrap of the ball's old upper shell: the ball is whole without it
static func crew_head(cap: Array, r: float) -> Array:
	return pick(cap, func(c: Vector3, _t: Array) -> bool: return c.length() > r * 1.03 or c.y > r * 0.97)

func save(k: String, part: String, was: ArrayMesh, s: Array) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Array in s:
		st.set_normal(c[1]); st.set_tangent(c[2]); st.set_uv(c[3]); st.add_vertex(c[0])
	st.index()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	im.generate_lods(60.0, 25.0, [])
	var m := im.get_mesh()
	m.set_meta("print", C.print_of(was))
	print("%s %s: %d triangles (was %d), %d levels, size %s (was %s), %s" % [k, part, s.size() / 3, was.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3, m.get("_surfaces")[0].get("lods", []).size(), m.get_aabb().size.snapped(Vector3.ONE * 0.001), was.get_aabb().size.snapped(Vector3.ONE * 0.001), error_string(ResourceSaver.save(m, C.path_of(k, part), ResourceSaver.FLAG_COMPRESS))])
