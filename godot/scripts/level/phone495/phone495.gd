extends RefCounted
## phone495 (H325, 2026-12-21): the crowd grid passes (clip231, crowd488) kept light on phones. PC and desktop web: only `tiles`.
## `--no-phone495` = all off; `--no-phone495-hold`, `--no-phone495-tiles`, `--no-phone495-rebuild` = one at a time.
##   hold     crowd488 let clip231's one-off grid go on during fights, so the plaza crowd stands clear of the props in
##            the first fight. On a phone that was 1.7 ms of every fight frame for minutes, and its memory came on top
##            of the fight's. Phones wait for the fight to end again (spike294's rule), for both grids.
##   tiles    phonemem344 puts one crowd layer's meshes in at a time, but layer 0 is most of the level: about 170 MB of
##            triangle shapes at once (native, boss fight), and wasm memory never shrinks. Here a layer is done in tiles
##            of TILE x TILE cells: only the pieces that reach a tile are in while its cells are asked. A mesh the next
##            tile needs keeps its shapes (reading a mesh back from WebGL stalls the GPU), the rest go, and a mesh's
##            faces go as soon as its shapes are made. Every cell sees the same pieces, so the same cells are blocked
##            (`--phone495-check` then does the grid the old way too, on the same list, and compares).
##            mem616: on PC too (`--no-mem616` there): it held about 150 MB more for the first two minutes of play.
##   rebuild  the path grids at the end of both passes: one layer in one frame on phones (mem89's patches; spike447
##            sliced only the PC's): 60 ms for layer 0 on the cloud box, twice. Now a slice at a time on a copy, put in
##            in one frame (`--phone495-check` compares each with crowd._finish_layer).
## `--phone495-log` prints the grid's tiles, reads and peak shapes. Nothing is kept by Node or Object.
const Device := preload("res://scripts/device.gd")
const S447 := preload("res://scripts/level/spike447/spike447.gd")
const P499 := preload("res://scripts/level/perf499/perf499.gd")
const S438 := preload("res://scripts/level/spike438/spike438.gd")
static var ON: bool = Device.phone() and not OS.get_cmdline_user_args().has("--no-phone495")
static var HOLD: bool = ON and not OS.get_cmdline_user_args().has("--no-phone495-hold")
static var TILES: bool = (ON or (not Device.phone() and preload("res://scripts/level/mem616/mem616.gd").ON)) and not OS.get_cmdline_user_args().has("--no-phone495-tiles")
static var REBUILD: bool = ON and not OS.get_cmdline_user_args().has("--no-phone495-rebuild")
static var CHECK := OS.get_cmdline_user_args().has("--phone495-check")
static var LOG := OS.get_cmdline_user_args().has("--phone495-log") or CHECK
const TILE := 40
const PC_TILE := 80        # mem616: as much work in all as a layer at a time (40 cost a tenth more)
const SLICE_US := 1500

## both grids: true while a phone is in a fight
static func hold() -> bool:
	return HOLD and preload("res://scripts/level/spike294/spike294.gd").hold_build()

## a layer's rebuild takes slices (clip231._fin_layers, crowd488._rebuild)
static func sliced(crowd: Node) -> bool:
	return S447.ON and (REBUILD or not crowd._m89)

static func rebuild(crowd: Node, ly: Dictionary, block: PackedInt32Array) -> S447.Rebuild:
	return Patches.new(crowd, ly, block, CHECK) if crowd._m89 else S447.Rebuild.new(ly, block)

## clip231's grid (phonemem344.grid_step's place): true once every cell of every layer has been asked; the hit cells are
## then in c._hit_cells
static func grid_step(c: Node) -> bool:
	var g: Grid = c.get_meta("p495") if c.has_meta("p495") else null
	if g == null:
		g = Grid.new(); g.log_on = LOG; c.set_meta("p495", g)
		if not ON: g.tile = PC_TILE; g.near = true      # mem616
	var t_in := Time.get_ticks_usec()
	var done := g.step(c, t_in + (600000000 if c._a.has("--clip231-now") else SLICE_US))
	c._cpu_us += Time.get_ticks_usec() - t_in
	c._note(Time.get_ticks_usec() - t_in, "p495 tile %d %s" % [g.ji, g.phase])
	if done: c.remove_meta("p495")
	return done

## `--phone495-check`: the cells hit by the tiles against the ones hit the old way
static func compare(c: Node, mine: Array) -> void:
	var a := mine.duplicate(); var b: Array = c._hit_cells.duplicate()
	a.sort(); b.sort()
	print("[phone495-check] grid: %d cells hit in tiles, %d a layer at a time: %s" % [a.size(), b.size(), "same" if a == b else "DIFF"])

## the tiles still to do, and the one in hand. The space, bodies and open body are clip231's own (its _exit_tree frees them)
class Grid extends RefCounted:
	var tile := TILE
	var near := false               # mem616 (PC): leave out the pieces no walkable cell can touch
	var cull = null                 # (the layer being read for that, and the ones done)
	var culls: Array = []
	var log_on := false             # (an inner class does not see the outer static vars)
	var phase := "index"
	var wi := 0
	var ids := {}                   # mesh instance id -> index in `meshes`
	var meshes: Array = []
	var mi := PackedInt32Array()    # c._work index -> mesh index
	var tiles := {}                 # layer -> Array of tiles (or null: nothing walkable in it)
	var across := {}                # layer -> tiles in a row
	var row: Array = []             # the layer in hand's tiles so far
	var jobs: Array = []            # [layer, cells Rect2i, piece indices]
	var ji := 0
	var k := 0
	var fresh := 0                  # triangles new to the open body
	var shapes := {}                # mesh index -> spike438 chunks
	var faces := PackedVector3Array()
	var reader = null
	var wait := 0
	var ci := 0
	var next := {}                  # mesh indices the next tile needs
	var dead: Array = []
	var n_read := 0
	var tris := 0
	var peak := 0
	var fed = null                  # o866: the next meshes' finished chunks, in `plan`'s order (null: read them here)
	var fed_n := 0
	var plan := PackedInt32Array()  # o866: a c._work index for each mesh read to come
	var uses: Array = []            # o866: the meshes of each tile { mesh index: true }

	func step(c: Object, until: int) -> bool:
		if phase == "index":
			if not _index(c, until): return false
			phase = "build"
		while ji < jobs.size():
			if Time.get_ticks_usec() >= until: return false
			var job: Array = jobs[ji]
			if phase == "build":
				if not c._space.is_valid():
					c._space = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(c._space, true)
				if not _build(c, job[2], until): return false
				if c._cur.is_valid(): PhysicsServer3D.body_set_space(c._cur, c._space); c._cur = RID()
				peak = maxi(peak, tris)
				phase = "settle"; wait = 0
			if phase == "settle":        # a physics step settles the new bodies before asking (as clip231 does)
				wait += 1
				if wait < 3: return false
				if c._q == null:
					var bx := BoxShape3D.new(); bx.size = Vector3(0.8, float(c.BAND_HI) - float(c.BAND_LO), 0.8)
					c._q = PhysicsShapeQueryParameters3D.new(); c._q.shape = bx; c._q.collide_with_areas = false
				phase = "cells"; ci = 0
			if phase == "cells":
				if not _cells(c, job, until): return false
				next = {}
				if not uses.is_empty(): next = uses[ji + 1] if ji + 1 < uses.size() else {}
				elif ji + 1 < jobs.size(): for w in jobs[ji + 1][2]: next[mi[w]] = true
				for m in shapes.keys():
					if next.has(m): continue
					for e in shapes[m]: tris -= int(e[1])
					dead.append_array(shapes[m]); shapes.erase(m)
				phase = "free"
			if phase == "free":
				while not c._bodies.is_empty():
					if Time.get_ticks_usec() >= until: return false
					PhysicsServer3D.free_rid(c._bodies.pop_back())
				while not dead.is_empty():
					if Time.get_ticks_usec() >= until: return false
					dead.pop_back()
				job[2] = null
				ji += 1; wi = 0; phase = "build"
		if c._space.is_valid(): PhysicsServer3D.free_rid(c._space); c._space = RID()
		if log_on: print("[phone495] grid: %d pieces, %d meshes, %d tiles, %d mesh reads, at most %d triangles in at once" % [c._work.size(), meshes.size(), jobs.size(), n_read, peak])
		return true

	## each piece to the tiles it reaches, by clip231's own reach rule for the layer
	func _index(c: Object, until: int) -> bool:
		var lys: Array = c.crowd.layers
		while tiles.size() < lys.size():
			if Time.get_ticks_usec() >= until: return false
			var li := tiles.size()
			var ly: Dictionary = lys[li]
			var nx := ceili(float(ly.w) / tile); var nz := ceili(float(ly.h) / tile)
			while row.size() < nx * nz:
				if Time.get_ticks_usec() >= until: return false
				var x: int = row.size() % nx; var z: int = row.size() / nx
				var r := Rect2i(x * tile, z * tile, mini(tile, int(ly.w) - x * tile), mini(tile, int(ly.h) - z * tile))
				row.append([li, r, []] if _any(ly, r) else null)
			tiles[li] = row; across[li] = nx; row = []
		while near and culls.size() < lys.size():      # mem616: perf499's rule: a piece nobody can walk near stays out
			if cull == null: cull = P499.Tiles.new(lys[culls.size()], c.BAND_LO, c.BAND_HI)
			if not cull.step(until): return false
			culls.append(cull); cull = null
		while wi < c._work.size():
			if wi % 16 == 0 and Time.get_ticks_usec() >= until: return false
			var w: Array = c._work[wi]
			var mesh: Mesh = w[0]
			if mesh == null: mi.append(-1); wi += 1; continue
			var id := mesh.get_instance_id()
			if not ids.has(id): ids[id] = meshes.size(); meshes.append(mesh)
			mi.append(ids[id])
			var ab: AABB = (w[1] as Transform3D) * mesh.get_aabb()
			for li in c._layers_near(ab):
				var o: Vector2 = (lys[li].rect as Rect2).position
				var nx: int = across[li]
				var tl: Array = tiles[li]
				if tl.is_empty(): continue
				if near and not culls[li].touches(ab): continue
				var x0 := clampi(floori((ab.position.x - o.x - 0.1) / tile), 0, nx - 1)
				var x1 := clampi(floori((ab.end.x - o.x + 0.1) / tile), 0, nx - 1)
				var z0 := clampi(floori((ab.position.z - o.y - 0.1) / tile), 0, tl.size() / nx - 1)
				var z1 := clampi(floori((ab.end.z - o.y + 0.1) / tile), 0, tl.size() / nx - 1)
				for z in range(z0, z1 + 1):
					for x in range(x0, x1 + 1):
						if tl[z * nx + x] != null: (tl[z * nx + x][2] as Array).append(wi)
			wi += 1
		for li in lys.size():        # row by row, every other row backwards: the next tile is a neighbour
			var nx: int = across[li]
			for i in tiles[li].size():
				var z: int = i / nx
				var j = tiles[li][z * nx + (i % nx if z % 2 == 0 else nx - 1 - i % nx)]
				if j != null and not (j[2] as Array).is_empty(): jobs.append(j)
		tiles.clear(); culls.clear(); wi = 0
		return true

	## o866: the reads _build will do: a tile's meshes, but for the ones the tile before it leaves in
	func _plan() -> void:
		var had := {}
		for j in jobs:
			var here := {}
			for w in j[2]:
				if here.has(mi[w]): continue
				here[mi[w]] = true
				if not had.has(mi[w]): plan.append(w)
			had = here; uses.append(here)

	func _any(ly: Dictionary, r: Rect2i) -> bool:
		for z in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if ly.walk[z * int(ly.w) + x] != 0: return true
		return false

	## phonemem344._build438 for one tile's pieces
	func _build(c: Object, list: Array, until: int) -> bool:
		while wi < list.size():
			if Time.get_ticks_usec() >= until: return false
			var w: int = list[wi]
			var m: int = mi[w]
			if not shapes.has(m) and fed != null:
				if (fed as Array).is_empty(): return false
				shapes[m] = (fed as Array).pop_front(); fed_n += 1; n_read += 1; k = 0
				for e in shapes[m]: tris += int(e[1])
			if not shapes.has(m):
				if reader == null: reader = S438.Faces.new(meshes[m]); n_read += 1
				if not (reader as S438.Faces).step(until): return false
				faces = (reader as S438.Faces).out; reader = null
				shapes[m] = S438.chunks(faces)
				tris += faces.size() / 3
				k = 0
				if Time.get_ticks_usec() >= until: return false
			var shs: Array = shapes[m]
			var xf: Transform3D = c._work[w][1]
			while k < shs.size():
				var e: Array = shs[k]        # [shape (made when first needed), triangles, not built yet, from, to]
				if e[0] == null:
					e[0] = S438.chunk_shape(faces, e[3], e[4])
					if Time.get_ticks_usec() >= until: return false
				var nw: int = int(e[1]) if e[2] else 0
				if c._cur.is_valid() and (c._cur_n >= 16 or (fresh > 0 and fresh + nw > S438.BODY_TRIS)):
					PhysicsServer3D.body_set_space(c._cur, c._space); c._cur = RID()
					if Time.get_ticks_usec() >= until: return false
				if not c._cur.is_valid():
					c._cur = PhysicsServer3D.body_create(); c._cur_n = 0; fresh = 0
					PhysicsServer3D.body_set_mode(c._cur, PhysicsServer3D.BODY_MODE_STATIC)
					c._bodies.append(c._cur)
				PhysicsServer3D.body_add_shape(c._cur, (e[0] as Shape3D).get_rid(), xf)
				c._cur_n += 1; e[2] = false; fresh += nw
				k += 1
			if not faces.is_empty(): faces = PackedVector3Array()      # (all its shapes are made)
			k = 0; wi += 1
		return true

	## the tile's cells, asked as phonemem344 asks them
	func _cells(c: Object, job: Array, until: int) -> bool:
		var ds := PhysicsServer3D.space_get_direct_state(c._space)
		var ly: Dictionary = c.crowd.layers[job[0]]
		var o: Vector2 = (ly.rect as Rect2).position
		var r: Rect2i = job[1]
		var mid: float = (float(c.BAND_LO) + float(c.BAND_HI)) * 0.5
		while ci < r.get_area():
			if ci % 4 == 0 and Time.get_ticks_usec() >= until: return false
			var x := r.position.x + ci % r.size.x; var z := r.position.y + ci / r.size.x
			var i := z * int(ly.w) + x
			ci += 1
			if ly.walk[i] == 0: continue
			c._q.transform = Transform3D(Basis(), Vector3(o.x + x + 0.5, float(ly.hgt[i]) + mid, o.y + z + 0.5))
			if not ds.intersect_shape(c._q, 1).is_empty(): c._hit_cells.append(Vector2i(int(job[0]), i))
		return true

## spike447's sliced rebuild for the phone's path grids: crowd._finish_layer with mem89's patches (_finish_patches), the same
## walk marks, patch ids, solid cells and weights
class Patches extends S447.Rebuild:
	var crowd_id := 0
	var pm := PackedByteArray()
	var grids: Array = [null]
	var stack := PackedInt32Array()
	var cells := PackedInt32Array()
	var x0 := 0
	var x1 := 0
	var z0 := 0
	var z1 := 0
	var g: AStarGrid2D = null
	var gi := 0
	var whole := false          # over 254 patches: one grid for the layer, as crowd.gd does
	var chk := false
	var before := PackedByteArray()
	func _init(crowd: Node, layer: Dictionary, blocked: PackedInt32Array, check_: bool) -> void:
		super(layer, blocked)
		crowd_id = crowd.get_instance_id()
		pm.resize(w * h)
		chk = check_
		if chk: before = (ly.walk as PackedByteArray).duplicate()
	func step(until: int) -> bool:
		if whole: return super(until)
		var n := w * h
		if stage == 0:
			while i < n:
				if walk[i] != 0:
					var cx := i % w; var cz := i / w
					if cx == 0 or cz == 0 or cx == w - 1 or cz == h - 1 or walk[i - 1] == 0 or walk[i + 1] == 0 or walk[i - w] == 0 or walk[i + w] == 0: edges.append(i)
				i += 1
				if i % 512 == 0 and Time.get_ticks_usec() >= until: return false
			for e in edges: walk[e] = 2
			stage = 1; i = 0
		while true:
			if g != null:            # the patch in hand: its cells opened
				while gi < cells.size():
					var c := Vector2i(cells[gi] % w, cells[gi] / w)
					g.set_point_solid(c, false)
					if walk[cells[gi]] == 2: g.set_point_weight_scale(c, 4.0)
					gi += 1
					if gi % 256 == 0 and Time.get_ticks_usec() >= until: return false
				grids.append(g); g = null; cells.clear()
			if stack.is_empty():     # the next patch's first cell
				while i < n and (walk[i] == 0 or pm[i] != 0):
					i += 1
					if i % 1024 == 0 and Time.get_ticks_usec() >= until: return false
				if i >= n: return true
				if grids.size() > 254: whole = true; i = 0; return false
				x0 = w; x1 = 0; z0 = h; z1 = 0
				stack.append(i); pm[i] = grids.size()
			var id := grids.size()
			while not stack.is_empty():
				var q: int = stack[stack.size() - 1]; stack.resize(stack.size() - 1)
				cells.append(q)
				var cx := q % w; var cz := q / w
				x0 = mini(x0, cx); x1 = maxi(x1, cx); z0 = mini(z0, cz); z1 = maxi(z1, cz)
				if cx > 0 and walk[q - 1] != 0 and pm[q - 1] == 0: pm[q - 1] = id; stack.append(q - 1)
				if cx < w - 1 and walk[q + 1] != 0 and pm[q + 1] == 0: pm[q + 1] = id; stack.append(q + 1)
				if cz > 0 and walk[q - w] != 0 and pm[q - w] == 0: pm[q - w] = id; stack.append(q - w)
				if cz < h - 1 and walk[q + w] != 0 and pm[q + w] == 0: pm[q + w] = id; stack.append(q + w)
				if cells.size() % 256 == 0 and not stack.is_empty() and Time.get_ticks_usec() >= until: return false
			g = AStarGrid2D.new(); gi = 0
			g.region = Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1); g.cell_size = Vector2(1, 1)
			g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
			g.update()
			g.fill_solid_region(g.region, true)
			if Time.get_ticks_usec() >= until: return false
		return true
	func apply() -> void:
		super()
		if not whole: ly.patch = pm; ly.astar = grids
		if chk: _check()
	func _check() -> void:
		var old := { w = w, h = h, walk = before, astar = null }
		for ci in block: old.walk[ci] = 0
		instance_from_id(crowd_id)._finish_layer(old)
		var same: bool = old.walk == ly.walk and (old.astar is Array) == (ly.astar is Array)
		if same and old.astar is Array:
			same = old.patch == ly.patch and old.astar.size() == ly.astar.size()
			if same:
				for j in range(1, grids.size()):
					var a0: AStarGrid2D = old.astar[j]; var a1: AStarGrid2D = ly.astar[j]
					if a0.region != a1.region: same = false; break
					for z in range(a0.region.position.y, a0.region.end.y):
						for x in range(a0.region.position.x, a0.region.end.x):
							var p := Vector2i(x, z)
							if a0.is_point_solid(p) != a1.is_point_solid(p) or a0.get_point_weight_scale(p) != a1.get_point_weight_scale(p): same = false
		elif same: same = S447.same_layer(instance_from_id(crowd_id), before, block, ly)
		print("[phone495-check] rebuild %d x %d, %d patches: %s" % [w, h, grids.size() - 1, "same" if same else "DIFF"])
