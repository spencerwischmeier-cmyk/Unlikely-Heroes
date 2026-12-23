extends RefCounted
## l828 (`--no-l828` = off): nobody of the crowd stops in a prop that tips when it is hit (i656, i761) or in the gardens' water.
## Flat things (suitcases, sacks, cones, spilled crates) are too low for clip231's and crowd488's walk grid, so people stood in
## them for minutes, and since those things answer hits it shows. The cells there become the grid's own "edge" cells: people go
## round them where they can and cross where they must, but never pick one to stop in. Nothing is closed, so no lane is cut.
## Done once, when both the grid (crowd488's _tail) and i656's list are ready. Existing spots to sit or work at are left alone.
const BODY := 0.6               # m from the prop to a cell's middle: people stop up to 0.45 m short of the middle
const SLICE_US := 700
const KINDS := ["props", "sacks", "light"]
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l828")
static var _crowd := 0          # instance id of the crowd whose grid is final

static func grid_done(crowd: Node) -> void:
	_crowd = crowd.get_instance_id()
	_try()

static func _try() -> void:
	if not ON or _crowd == 0: return
	var c = instance_from_id(_crowd)
	var i656 = preload("res://scripts/level/i656/i656_rec.gd").inst
	if c == null or not is_instance_valid(i656) or not i656.stats.ready: return
	_crowd = 0
	var work: Array = []           # [a prop's inverse transform, its box]
	for e: Dictionary in i656.things:
		if not e.has("line") and e.w[1] in KINDS: work.append([e.inv, (e.boxes[0] as AABB).grow(-0.05)])
	for w: MeshInstance3D in c.get_tree().get_nodes_in_group(&"l828_water"): work.append([w.global_transform.affine_inverse(), w.get_aabb()])
	preload("res://scripts/level/l882/l882.gd").spots(i656.things)      # l882: lookout spots inside a prop
	_run(c, work)

static func _run(c: Node, work: Array) -> void:
	var tree := c.get_tree(); var id := c.get_instance_id()
	var n := 0; var worst := 0; var t0 := Time.get_ticks_usec()
	for q: Array in work:
		n += _mark(c, q[0], q[1])
		var us := Time.get_ticks_usec() - t0
		worst = maxi(worst, us)
		if us > SLICE_US:
			await tree.process_frame
			if not is_instance_id_valid(id) or not c.is_inside_tree(): return        # back to the title meanwhile
			t0 = Time.get_ticks_usec()
	var sent := 0
	for p: Dictionary in c.people:                 # whoever stands there now moves on
		if p.state != "react" or p.has("sl") or p.get("u371_on", false): continue
		var ly: Dictionary = c.layers[p.layer]
		if c._walk_at(ly, c._cell(ly, p.pos)) == 2: p.t = 0.0; sent += 1
	if OS.get_cmdline_user_args().has("--l828-log"): print("[l828] %d things, %d cells kept clear, %d people sent on, longest slice %.1f ms" % [work.size(), n, sent, worst / 1000.0])

## life495: not a place to stand and chat
static func no_stop(ly: Dictionary, cl: Vector2i) -> bool:
	return ly.has("l828") and ly.l828.has(cl.y * int(ly.w) + cl.x)

static func _mark(c: Node, inv: Transform3D, box: AABB) -> int:
	var x := inv.affine_inverse(); var sc := x.basis.get_scale(); var wb: AABB = x * box
	var n := 0
	for ly: Dictionary in c.layers:
		if ly.astar == null or not (ly.rect as Rect2).grow(1.0).has_point(Vector2(wb.get_center().x, wb.get_center().z)): continue
		var a: Vector2i = c._cell(ly, wb.position - Vector3.ONE * BODY); var b: Vector2i = c._cell(ly, wb.end + Vector3.ONE * BODY)
		for z in range(a.y, b.y + 1):
			for cx in range(a.x, b.x + 1):
				var cl := Vector2i(cx, z)
				if c._walk_at(ly, cl) != 1: continue
				var at: Vector3 = c._world(ly, cl)
				if wb.position.y > at.y + 0.6 or wb.end.y < at.y - 0.3: continue        # overhead, or on another floor
				var p := inv * at
				var off := Vector2(maxf(maxf(box.position.x - p.x, p.x - box.end.x), 0.0) * sc.x, maxf(maxf(box.position.z - p.z, p.z - box.end.z), 0.0) * sc.z)
				if off.length() >= BODY: continue
				var i: int = z * int(ly.w) + cx
				ly.walk[i] = 2; n += 1
				if not ly.has("l828"): ly["l828"] = {}
				ly.l828[i] = true
				var g: AStarGrid2D = ly.astar[ly.patch[i]] if ly.astar is Array else ly.astar
				if g != null: g.set_point_weight_scale(cl, 4.0)
	return n
