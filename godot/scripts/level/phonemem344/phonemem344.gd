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
const P499 := preload("res://scripts/level/perf499/perf499.gd")
const P495 := preload("res://scripts/level/phone495/phone495.gd")
const S438 := preload("res://scripts/level/spike438/spike438.gd")
static var _stub := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])

## clip231 _scan_step: what to keep for a mesh's faces (the scene walk only needs to know it has some)
static func keep(f: PackedVector3Array) -> PackedVector3Array:
	if not ON: return f
	return _stub if f.size() >= 3 else PackedVector3Array()

## clip231 _grid_step, layer by layer. Same slices, same physics space, same cell query and the same end (the hit
## cells, then the per-layer rebuild in clip231's own _grid_tail). State lives on clip231's node (c).
static func grid_step(c: Node) -> bool:
	if c._cells_done: return c._grid_tail()
	if P495.TILES and not c.has_meta("pm344"):      # phone495: phones: a tile of a layer at a time
		if not P495.grid_step(c): return false
		if not P495.CHECK: return _asked(c)
		c.set_meta("p495_hits", c._hit_cells.duplicate()); c._hit_cells.clear()      # (the old way next, then compared)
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
			if S438.ON:      # spike438: the faces read a slice at a time, the shapes split, bodies kept small
				if not _build438(c, st, li, until): break
			while not S438.ON and Time.get_ticks_usec() < until and int(st.wi) < c._work.size():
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
			if S438.CHECK or P499.CHECK: _old438(st, null, Transform3D(), PackedVector3Array(), true)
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
				if (S438.CHECK or P499.CHECK) and st.has("osp"):   # spike438: the same cell asked of the old build too
					var o := PhysicsServer3D.space_get_direct_state(st.osp).intersect_shape(c._q, 1).is_empty()
					if o != ds.intersect_shape(c._q, 1).is_empty(): st.odiff = int(st.get("odiff", 0)) + 1
				if ds.intersect_shape(c._q, 1).is_empty(): continue
				c._hit_cells.append(Vector2i(li, ci))
			if c._ci < n: break
			# this layer is done: its shapes come out before the next layer's go in
			if S438.ON:      # spike438: the bodies freed a slice at a time (layer 0's took 24 ms at once)
				while not c._bodies.is_empty() and Time.get_ticks_usec() < until: PhysicsServer3D.free_rid(c._bodies.pop_back())
				if not c._bodies.is_empty(): break
				if not st.has("dead"): st.dead = st.shapes.values(); st.shapes.clear()     # (then the shapes, as they go)
				var dead: Array = st.dead
				while not dead.is_empty() and Time.get_ticks_usec() < until: dead.pop_back()
				if not dead.is_empty(): break
				st.erase("dead")
			for b in c._bodies: PhysicsServer3D.free_rid(b)
			c._bodies.clear(); st.shapes.clear()
			PhysicsServer3D.free_rid(c._space); c._space = RID()
			if (S438.CHECK or P499.CHECK) and st.has("osp"):
				if P499.CHECK: P499.check("clip231 layer cells", int(st.get("odiff", 0)) == 0)
				if S438.CHECK: S438.check("pm344 cells", int(st.get("odiff", 0)) == 0, "layer %d: %d cells differ" % [li, int(st.get("odiff", 0))])
				for b in st.obodies: PhysicsServer3D.free_rid(b)
				PhysicsServer3D.free_rid(st.osp)
				for k in ["osp", "obodies", "ocur", "oshapes", "odiff"]: st.erase(k)
			st.li = li + 1; st.wi = 0; st.phase = "build"; c._ci = 0
	c._cpu_us += Time.get_ticks_usec() - t_in
	c._note(Time.get_ticks_usec() - t_in, "pm344 layer %d %s" % [int(st.li), st.phase])
	if int(st.li) < lys.size(): return false
	if S438.CHECK:   # the blocked cells, to compare between a --no-spike438 run and a spike438 run
		print("[spike438-check] clip231 grid %d blocked cells, hash %d" % [c._hit_cells.size(), hash(c._hit_cells)])
	c.remove_meta("pm344")
	if c.has_meta("p495_hits"): P495.compare(c, c.get_meta("p495_hits")); c.remove_meta("p495_hits")
	return _asked(c)

## every cell asked: the hit cells per layer, then clip231's tail rebuilds the layers
static func _asked(c: Node) -> bool:
	c._faces.clear()
	c._li = c.crowd.layers.size()
	c._cells_done = true
	for h: Vector2i in c._hit_cells:
		if not c._by_layer.has(h.x): c._by_layer[h.x] = PackedInt32Array()
		c._by_layer[h.x].append(h.y)
		c._blocked[h.x] = int(c._blocked.get(h.x, 0)) + 1
	c._fin = c._blocked.keys()
	if not P289.ON or c._a.has("--clip231-now"):
		c._fin_layers(c._fin.size()); return c._grid_tail()
	return false

## spike438: grid_step's build for one layer, resumable: true once every piece of the work list is in (the same pieces in
## the same order, each mesh's same triangles). st.fr is the mesh whose faces are being read; st.k the next of a
## piece's shapes; st.fresh the triangles in the open body whose shapes are new (built when the body goes in).
static func _build438(c: Node, st: Dictionary, li: int, until: int) -> bool:
	var mine := PackedInt32Array(); var tiles: P499.Tiles = null      # perf499: this layer's own pieces, and where people can walk
	if P499.ON:
		if not c._reach.is_empty(): mine = c._reach[li]
		if st.get("tl") != li:
			st.tiles = P499.Tiles.new(c.crowd.layers[li], c.get_script().BAND_LO, c.get_script().BAND_HI); st.tl = li
		tiles = st.tiles
		if not tiles.step(until): return false
	var total: int = mine.size() if P499.ON else c._work.size()
	while int(st.wi) < total:
		if Time.get_ticks_usec() >= until: return false
		var w: Array = c._work[mine[st.wi] if P499.ON else st.wi]
		var mesh: Mesh = w[0]
		if mesh == null: st.wi = int(st.wi) + 1; continue
		var xf: Transform3D = w[1]
		if int(st.get("k", 0)) == 0:
			if tiles != null:
				if not tiles.touches(xf * mesh.get_aabb()):
					st.wi = int(st.wi) + 1
					if P499.CHECK: _old438(st, mesh, xf, M319.faces(mesh), false)     # (the old build has it: the cells must still agree)
					continue
			elif not c._layers_near(xf * mesh.get_aabb()).has(li): st.wi = int(st.wi) + 1; continue
		var shs = st.shapes.get(mesh)
		if shs == null:
			var f: PackedVector3Array = st.faces.get(mesh, PackedVector3Array())
			if f.is_empty():
				if M319.ON:
					if st.get("fr") == null: st.fr = S438.Faces.new(mesh)
					if not (st.fr as S438.Faces).step(until): return false
					f = (st.fr as S438.Faces).out; st.fr = null
					if S438.CHECK: S438.check("pm344 faces", f == M319.faces(mesh), "%d points" % f.size())
				else: f = mesh.get_faces()
				st.faces[mesh] = f
			shs = S438.chunks(f)         # [shape (made when first needed), triangles, not built yet, from, to]
			st.shapes[mesh] = shs
			if Time.get_ticks_usec() >= until: return false
		var k: int = st.get("k", 0)
		while k < (shs as Array).size():
			var e: Array = shs[k]
			if e[0] == null:
				e[0] = S438.chunk_shape(st.faces[mesh], e[3], e[4])
				if Time.get_ticks_usec() >= until: st.k = k; return false
			var nw: int = int(e[1]) if e[2] else 0
			if c._cur.is_valid() and (c._cur_n >= 16 or (int(st.get("fresh", 0)) > 0 and int(st.get("fresh", 0)) + nw > S438.BODY_TRIS)):
				PhysicsServer3D.body_set_space(c._cur, c._space); c._cur = RID(); st.fresh = 0
				if Time.get_ticks_usec() >= until: st.k = k; return false
			if not c._cur.is_valid():
				c._cur = PhysicsServer3D.body_create(); c._cur_n = 0; st.fresh = 0
				PhysicsServer3D.body_set_mode(c._cur, PhysicsServer3D.BODY_MODE_STATIC)
				c._bodies.append(c._cur)
			PhysicsServer3D.body_add_shape(c._cur, (e[0] as Shape3D).get_rid(), xf)
			c._cur_n += 1; e[2] = false; st.fresh = int(st.get("fresh", 0)) + nw
			k += 1
		st.k = 0; st.wi = int(st.wi) + 1
		if S438.CHECK or P499.CHECK: _old438(st, mesh, xf, st.faces.get(mesh, PackedVector3Array()), false)
	if P499.ON: st.wi = c._work.size()      # (grid_step reads this as "all pieces in")
	return true

## --spike438-check: the layer also built the old way (a whole-mesh shape, 16 to a body) in a space of its own, and
## each cell asked of both (end: the last body goes in)
static func _old438(st: Dictionary, mesh: Mesh, xf: Transform3D, f: PackedVector3Array, end: bool) -> void:
	if not st.has("osp"):
		st.osp = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(st.osp, true)
		st.obodies = []; st.ocur = RID(); st.oshapes = {}; st.odiff = 0
	if end:
		if (st.ocur as RID).is_valid(): PhysicsServer3D.body_set_space(st.ocur, st.osp); st.ocur = RID()
		return
	var sh: Shape3D = st.oshapes.get(mesh)
	if sh == null:
		var cs := ConcavePolygonShape3D.new(); cs.backface_collision = true
		cs.set_faces(f); sh = cs; st.oshapes[mesh] = sh
	if not (st.ocur as RID).is_valid() or int(st.get("on", 0)) >= 16:
		if (st.ocur as RID).is_valid(): PhysicsServer3D.body_set_space(st.ocur, st.osp)
		st.ocur = PhysicsServer3D.body_create(); st.on = 0
		PhysicsServer3D.body_set_mode(st.ocur, PhysicsServer3D.BODY_MODE_STATIC)
		st.obodies.append(st.ocur)
	PhysicsServer3D.body_add_shape(st.ocur, sh.get_rid(), xf)
	st.on = int(st.on) + 1
