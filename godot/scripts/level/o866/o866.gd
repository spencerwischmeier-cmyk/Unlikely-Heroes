extends RefCounted
## o866 (2026-12-23): the crowd's walking map (clip231's grid of cells with a prop in them) made mostly on a worker thread.
## It was finished, but late: 4.6 s of work in 1.5 ms slices, so about 1 ms of nearly every frame of the first two minutes
## of play, all the early fights with it, and the crowd walked through props until then. Most of it was reading the props'
## triangles out in script and the physics engine sorting 4 million of them (Jolt makes a shape's tree the first time
## the shape is used). Both have to happen for the answer to stay the same, but not on the main thread:
##   worker   which props reach which tile (on a copy of the crowd's layers), the triangles cut into spike438's
##            pieces, and the trees: each new shape is asked about once in an empty space of our own, which makes its tree.
##   main     reading the meshes' arrays (from a worker that would wait for the renderer), making the shapes, putting them
##            in (their trees are there already), asking the cells. phone495's Grid does all that as before, in the same
##            order, SLICE_US a frame at most (one read can take longer).
## The physics server's own calls stay on the main thread: from a worker they are only queued up for it.
## `--no-o866` = as before. Phones and the web keep the old way. `--phone495-check` compares the cells with the old way's.
const P495 := preload("res://scripts/level/phone495/phone495.gd")
const S438 := preload("res://scripts/level/spike438/spike438.gd")
static var ON: bool = P495.TILES and not P495.ON and S438.ON and not OS.has_feature("web") and not OS.get_cmdline_user_args().has("--no-o866")
const SLICE_US := 600
const AHEAD := 40        # meshes read but not yet put in, at most

## clip231, before the grid's first step: phone495.grid_step then finds this one
static func begin(c: Node) -> void:
	if ON: c.set_meta("p495", Far.new(c))

## clip231 leaves the tree (quit, back to the title): the worker stops first
static func end(c: Node) -> void:
	var g = c.get_meta("p495") if c.has_meta("p495") else null
	if not (g is Far): return
	var t0 := Time.get_ticks_usec()
	(g as Far).halt(); c.remove_meta("p495")
	if P495.LOG: print("[o866] stopped at tile %d (%s) in %.1f ms" % [g.ji, g.phase, (Time.get_ticks_usec() - t0) / 1000.0])

## what the Grid's index asks of clip231, for the worker alone
class Side extends RefCounted:
	var crowd := {}                 # { layers }: copies (a packed array is a value)
	var _work: Array
	var BAND_LO := 0.0
	var BAND_HI := 0.0
	var near: Callable              # clip231._layers_near: script code over its own packed bounds
	func _layers_near(ab: AABB) -> PackedInt32Array: return near.call(ab)

class Far extends P495.Grid:
	var side := Side.new()
	var task := -1
	var stop := false
	var at := 0                     # next in `plan` to read
	var ahead := 0
	var open: Array = []            # the surfaces read so far of the mesh in hand
	var raw: Array = []             # read: [mesh, its surfaces' arrays]
	var cut: Array = []             # cut: [spike438's chunks, each one's triangles]
	var made: Array = []            # shapes made, no trees yet: chunks
	var w_raw: Array = []           # (the worker's, while its task runs)
	var w_cut: Array = []
	var w_made: Array = []
	var room := RID()               # the empty space
	var asker: PhysicsDirectSpaceState3D
	func _init(c: Node) -> void:
		log_on = P495.LOG; tile = P495.PC_TILE; near = true; fed = []
		side._work = c._work; side.BAND_LO = c.BAND_LO; side.BAND_HI = c.BAND_HI; side.near = c._layers_near
		c._layers_near(AABB())      # (its bounds are made on the first call)
		side.crowd.layers = (c.crowd.layers as Array).map(func(ly): return { rect = ly.rect, w = ly.w, h = ly.h, walk = ly.walk, hgt = ly.hgt })
		room = PhysicsServer3D.space_create()
		asker = PhysicsServer3D.space_get_direct_state(room)
	func step(c: Object, until: int) -> bool:
		var now: bool = c._a.has("--clip231-now")
		if not now: until = Time.get_ticks_usec() + SLICE_US
		while true:
			if _turn(c, until): return true
			if not now or Time.get_ticks_usec() >= until: return false
			OS.delay_usec(50)
		return false
	func _turn(c: Object, until: int) -> bool:
		if task != -1 and WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task); task = -1
			if side != null: side = null; phase = "build"      # the index is in
			fed.append_array(w_made); cut.append_array(w_cut)
			w_raw = []; w_made = []; w_cut = []
		if side != null:
			if task == -1: task = WorkerThreadPool.add_task(_sort, false, "o866 crowd map")
			return false
		if super.step(c, until):
			halt()
			return true
		_make(until)
		_read(c, until)
		if task == -1 and not (raw.is_empty() and made.is_empty()):
			w_raw = raw; w_made = made; raw = []; made = []
			task = WorkerThreadPool.add_task(_run, false, "o866 crowd map")
		return false
	func _read(c: Object, until: int) -> void:
		while at < plan.size() and ahead - fed_n < AHEAD and Time.get_ticks_usec() < until:
			var mesh: Mesh = c._work[plan[at]][0]
			var s := open.size()
			if s < mesh.get_surface_count():      # (one surface at a time)
				var skip := mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES
				open.append([] if skip else mesh.surface_get_arrays(s))
			if open.size() >= mesh.get_surface_count():
				raw.append([mesh, open]); open = []; at += 1; ahead += 1
	func _make(until: int) -> void:
		while not cut.is_empty() and Time.get_ticks_usec() < until:
			var e: Array = cut[0]
			while not (e[1] as Array).is_empty():
				var i: int = (e[1] as Array).size() - 1
				var cs := ConcavePolygonShape3D.new(); cs.backface_collision = true
				cs.set_faces((e[1] as Array).pop_back()); e[0][i][0] = cs
				if Time.get_ticks_usec() >= until: break
			if (e[1] as Array).is_empty(): made.append(e[0]); cut.pop_front()
	## (worker)
	func _sort() -> void:
		while not stop and not _index(side, Time.get_ticks_usec() + 3000): pass
		if not stop: _plan()
	func _run() -> void:
		var q := PhysicsShapeQueryParameters3D.new()
		for sh in w_made:
			for e in sh:
				if stop: return
				q.shape = e[0]; asker.intersect_shape(q, 1); e[2] = false      # (its tree is made)
		for r in w_raw:
			if stop: return
			var rd := S438.Faces.new(r[0]); rd.given = r[1]
			while not rd.step(Time.get_ticks_usec() + 1000000): pass
			var sh := S438.chunks(rd.out)
			w_cut.append([sh, sh.map(func(e): return rd.out.slice(int(e[3]) * 3, int(e[4]) * 3))])
	func halt() -> void:
		stop = true
		if task != -1: WorkerThreadPool.wait_for_task_completion(task); task = -1
		asker = null
		if room.is_valid(): PhysicsServer3D.free_rid(room); room = RID()
