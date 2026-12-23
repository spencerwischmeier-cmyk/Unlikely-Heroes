extends RefCounted
## l916 (2026-12-23, `--no-l916` = off, PC only): townsfolk only pick places they can walk to.
## Once clip231 and crowd488 have closed the cells with props in them, a walk layer has one path grid for all its separate
## pieces of floor, and a path to a place in another piece ends at the nearest cell that can be reached. In the docks, where homes reach over container
## walls, one goal after another ended in the same dead-end corner by (94.5, 0, 35.5), and somebody carrying a crate pushed
## against the wall there until they gave up. The pieces are numbered once, when the grid is final, a little a frame;
## random goals, prop spots, chats and crates in another piece are left out.
## Somebody whose own piece is only a few cells (the grid closed round them) goes on as somebody a little further on in their
## home, once Vesk sees neither place; until then they use what floor they have.
## `--l916-log` prints the pieces and, every 10 s, how many walks were cut short of their goal.
const Device := preload("res://scripts/device.gd")
const SLICE_US := 900
const SMALL := 24           # cells (1 m): nothing to walk about on
const UNSEEN_D := 25.0      # m from Vesk
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l916") and not Device.phone()
static var LOG: bool = OS.get_cmdline_user_args().has("--l916-log")
static var stats := {walks = 0, short = 0, skipped = 0, moved = 0}
static var _said := 0.0

## crowd488: the grid is final
static func grid_done(c: Node) -> void:
	if not ON and not LOG: return
	var tree := c.get_tree(); var id := c.get_instance_id()
	var t0 := Time.get_ticks_usec(); var worst := 0
	for li in c.layers.size():
		var ly: Dictionary = c.layers[li]
		if ly.astar == null or ly.astar is Array: continue      # (an Array: ly.patch has the numbers already)
		var walk: PackedByteArray = ly.walk; var w: int = ly.w; var n: int = walk.size()
		var pm := PackedInt32Array(); pm.resize(n)
		var stack := PackedInt32Array(); var k := 0; var sizes := []
		for i0 in n:
			if (i0 & 1023) == 0 and Time.get_ticks_usec() - t0 > SLICE_US:
				worst = maxi(worst, Time.get_ticks_usec() - t0)
				await tree.process_frame
				if not is_instance_id_valid(id) or not c.is_inside_tree(): return
				t0 = Time.get_ticks_usec()
			if walk[i0] == 0 or pm[i0] != 0: continue
			var pid := sizes.size() + 1; var size := 0
			stack.append(i0); pm[i0] = pid
			while not stack.is_empty():
				var i: int = stack[-1]; stack.resize(stack.size() - 1)
				size += 1
				var cx := i % w
				if cx > 0 and walk[i - 1] != 0 and pm[i - 1] == 0: pm[i - 1] = pid; stack.append(i - 1)
				if cx < w - 1 and walk[i + 1] != 0 and pm[i + 1] == 0: pm[i + 1] = pid; stack.append(i + 1)
				if i >= w and walk[i - w] != 0 and pm[i - w] == 0: pm[i - w] = pid; stack.append(i - w)
				if i + w < n and walk[i + w] != 0 and pm[i + w] == 0: pm[i + w] = pid; stack.append(i + w)
				k += 1
				if (k & 63) == 0 and Time.get_ticks_usec() - t0 > SLICE_US:
					worst = maxi(worst, Time.get_ticks_usec() - t0)
					await tree.process_frame
					if not is_instance_id_valid(id) or not c.is_inside_tree(): return        # back to the title meanwhile
					t0 = Time.get_ticks_usec()
			sizes.append(size)
		ly["l916"] = pm; ly["l916_n"] = sizes.duplicate()
		if LOG: sizes.sort(); sizes.reverse(); print("[l916] layer %s: %d pieces, biggest %s, longest step %.1f ms" % [ly.name, sizes.size(), sizes.slice(0, 8), worst / 1000.0])

## the piece a cell is in (0: not known, or not floor)
static func piece(ly: Dictionary, cl: Vector2i) -> int:
	if cl.x < 0 or cl.y < 0 or cl.x >= int(ly.w) or cl.y >= int(ly.h): return 0
	if ly.astar is Array: return ly.patch[cl.y * int(ly.w) + cl.x]
	return ly.l916[cl.y * int(ly.w) + cl.x] if ly.has("l916") else 0

## the piece p stands in (0: any will do)
static func of(c, p: Dictionary) -> int:
	if not ON: return 0
	var ly: Dictionary = c.layers[p.layer]
	if not ly.has("l916") and not ly.astar is Array: return 0
	return piece(ly, c._nearest_walk(ly, p.pos))

## crowd._go: somebody on a tiny piece of floor is moved to a proper one of their home, unseen
static func leave(c, p: Dictionary, area: Rect2) -> void:
	var from: int = c._piece
	var ly: Dictionary = c.layers[p.layer]
	if from == 0 or not ly.has("l916_n") or int(ly.l916_n[from - 1]) >= SMALL: return
	if p.role == "evac" or p.get("keeper", false) or p.get("tipper", false) or p.has("l495c") or p.has("sl") or p.flee_from != Vector3.ZERO or not _unseen(c, p.pos): return
	c._piece = 0
	for k in 8:
		var cl: Vector2i = c._random_cell(ly, area)
		if cl.x < 0: break
		var to := piece(ly, cl); var at: Vector3 = c._world(ly, cl)
		if to == 0 or int(ly.l916_n[to - 1]) < SMALL * 3 or not _unseen(c, at): continue
		p.pos = at; p.node.position = at; c._piece = to
		stats.moved += 1
		return
	c._piece = from

static func _unseen(c, at: Vector3) -> bool:
	if at.distance_to(c._pp) < UNSEEN_D: return false
	var cam: Camera3D = c.get_viewport().get_camera_3d()
	return cam != null and not cam.is_position_in_frustum(at + Vector3(0, 0.2, 0)) and not cam.is_position_in_frustum(at + Vector3(0, 1.8, 0))

## a goal on the person's own piece when it has no open cell in their home: one at the edge of it will do
static func near(c, p: Dictionary, ly: Dictionary) -> Vector2i:
	var me: Vector2i = c._nearest_walk(ly, p.pos)
	var got: Array = []
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			var cl := me + Vector2i(dx, dz)
			if absi(dx) + absi(dz) > 1 and c._walk_at(ly, cl) != 0 and piece(ly, cl) == c._piece: got.append(cl)
	return got[c.rng.randi() % got.size()] if got.size() else Vector2i(-1, -1)

## can someone standing in piece `from` walk to this cell?
static func ok(ly: Dictionary, from: int, cl: Vector2i) -> bool:
	if from == 0: return true
	var to := piece(ly, cl)
	if to == 0 or to == from: return true
	stats.skipped += 1
	return false

static func walk(c, p: Dictionary) -> void:
	if not LOG: return
	stats.walks += 1
	var ly: Dictionary = c.layers[p.layer]
	if p.path.is_empty() or c._cell(ly, p.path[p.path.size() - 1]) != p.dest:
		stats.short += 1
		var w: Vector3 = c._world(ly, p.dest)
		if p.path.size() and w.distance_to(p.path[-1]) > 3.0: print("[l916-short] #%d ends at %s, wanted %s, %s" % [p.node.get_instance_id() % 100000, p.path[-1].snapped(Vector3.ONE * 0.1), w.snapped(Vector3.ONE * 0.1), "crate" if p.has("l495c") else ("prop" if p.has("u371") else ("chat" if p.has("l495") else "roam"))])
	if c.t - _said > 10.0: _said = c.t; print("[l916] t=%.0f %s" % [c.t, stats])
