extends RefCounted
## phonemem344: the browser heap creep (`--no-phonemem344` = as before).
## clip231's crowd grid pass (citizens walk round props with no collider) put a triangle copy of every still mesh near
## any crowd layer into a physics space of its own, kept every mesh's faces from the scene walk, and freed it all only
## once every layer's cells had been asked. It runs a 1.5 ms slice a frame, so at phone/browser frame rates it lasted
## many minutes (the "creep": ~5 MB a minute in the boss fight, through the whole intro), and on the web the wasm heap
## never shrinks, so its peak stayed: 351 -> 368+ MB (intro), 401 MB (boss), past the 360 MB step to a 432 MB heap.
## Now the scene walk keeps no faces (a 3-point stub marks a mesh as usable), and the grid is done one crowd layer at a
## time: the shapes for the meshes that reach that layer go in, its cells are asked, they come out again, next layer.
## A mesh that reaches two layers is built twice (a little more CPU, in the same 1.5 ms slices); each cell sees exactly
## the meshes it saw before that reach its own layer (clip231's own reach rule), so the blocked cells match
## (`--clip231-log` prints them per layer).
static var ON := not OS.get_cmdline_user_args().has("--no-phonemem344")

const M319 := preload("res://scripts/level/mem319/mem319.gd")
const P289 := preload("res://scripts/level/perf289/perf289.gd")
static var _stub := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])

## clip231 _scan_step: what to keep for a mesh's faces (the scene walk only needs to know it has some)
static func keep(f: PackedVector3Array) -> PackedVector3Array:
	if not ON: return f
	return _stub if f.size() >= 3 else PackedVector3Array()

## clip231 _grid_step, layer by layer. Same slices, same physics space, same cell query and the same end (the hit
## cells, then the per-layer rebuild in clip231's own _grid_tail). State lives on clip231's node (c).
static func grid_step(c: Node) -> bool:
	if c._cells_done: return c._grid_tail()
	var lys: Array = c.crowd.layers
	var t_in := Time.get_ticks_usec()
	var until := t_in + (600000000 if c._a.has("--clip231-now") else 1500)
	var st: Dictionary = c.get_meta("pm344", {})
	if st.is_empty():
		st = { li = 0, wi = 0, phase = "build", faces = {}, shapes = {}, wait = 0 }
		c.set_meta("pm344", st)
	while Time.get_ticks_usec() < until and int(st.li) < lys.size():
		var li: int = st.li
		if st.phase == "build":
			if not c._space.is_valid():
				c._space = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(c._space, true)
			while Time.get_ticks_usec() < until and int(st.wi) < c._work.size():
				var w: Array = c._work[st.wi]; st.wi = int(st.wi) + 1
				var mesh: Mesh = w[0]
				if mesh == null: continue
				var xf: Transform3D = w[1]
				if not c._layers_near(xf * mesh.get_aabb()).has(li): continue
				var sh: Shape3D = st.shapes.get(mesh)
				if sh == null:
					var f: PackedVector3Array = st.faces.get(mesh, PackedVector3Array())
					if f.is_empty():
						f = M319.faces(mesh) if M319.ON else mesh.get_faces(); st.faces[mesh] = f
					var cs := ConcavePolygonShape3D.new(); cs.backface_collision = true
					cs.set_faces(f); sh = cs; st.shapes[mesh] = sh
				if c._cur_n >= (16 if P289.ON else 128) or not c._cur.is_valid():
					if c._cur.is_valid(): PhysicsServer3D.body_set_space(c._cur, c._space)
					c._cur = PhysicsServer3D.body_create(); c._cur_n = 0
					PhysicsServer3D.body_set_mode(c._cur, PhysicsServer3D.BODY_MODE_STATIC)
					c._bodies.append(c._cur)
				PhysicsServer3D.body_add_shape(c._cur, sh.get_rid(), xf)
				c._cur_n += 1
			if int(st.wi) < c._work.size(): break
			if c._cur.is_valid(): PhysicsServer3D.body_set_space(c._cur, c._space); c._cur = RID()
			st.faces.clear()
			st.phase = "settle"; st.wait = 0
		if st.phase == "settle":
			# let a physics step settle the new bodies before asking (as clip231 does)
			st.wait = int(st.wait) + 1
			if int(st.wait) < 3: break
			if c._q == null:
				var S: Script = c.get_script()
				var bx := BoxShape3D.new(); bx.size = Vector3(0.8, float(S.BAND_HI) - float(S.BAND_LO), 0.8)
				c._q = PhysicsShapeQueryParameters3D.new(); c._q.shape = bx; c._q.collide_with_areas = false
			st.phase = "cells"; c._ci = 0
		if st.phase == "cells":
			var ds := PhysicsServer3D.space_get_direct_state(c._space)
			var ly: Dictionary = lys[li]
			var n: int = int(ly.w) * int(ly.h)
			var r: Rect2 = ly.rect
			var w2: int = ly.w
			var S2: Script = c.get_script()
			var _mid: float = (float(S2.BAND_LO) + float(S2.BAND_HI)) * 0.5
			while c._ci < n and Time.get_ticks_usec() < until:
				var ci: int = c._ci; c._ci += 1
				if ly.walk[ci] == 0: continue
				var cx := ci % w2; var cz := ci / w2
				c._q.transform = Transform3D(Basis(), Vector3(r.position.x + cx + 0.5, float(ly.hgt[ci]) + _mid, r.position.y + cz + 0.5))
				if ds.intersect_shape(c._q, 1).is_empty(): continue
				c._hit_cells.append(Vector2i(li, ci))
			if c._ci < n: break
			# this layer is done: its shapes come out before the next layer's go in
			for b in c._bodies: PhysicsServer3D.free_rid(b)
			c._bodies.clear(); st.shapes.clear()
			PhysicsServer3D.free_rid(c._space); c._space = RID()
			st.li = li + 1; st.wi = 0; st.phase = "build"; c._ci = 0
	c._cpu_us += Time.get_ticks_usec() - t_in
	c._note(Time.get_ticks_usec() - t_in, "pm344 layer %d %s" % [int(st.li), st.phase])
	if int(st.li) < lys.size(): return false
	c.remove_meta("pm344")
	c._faces.clear()
	c._li = lys.size()
	c._cells_done = true
	for h: Vector2i in c._hit_cells:
		if not c._by_layer.has(h.x): c._by_layer[h.x] = PackedInt32Array()
		c._by_layer[h.x].append(h.y)
		c._blocked[h.x] = int(c._blocked.get(h.x, 0)) + 1
	c._fin = c._blocked.keys()
	if not P289.ON or c._a.has("--clip231-now"):
		c._fin_layers(c._fin.size()); return c._grid_tail()
	return false
