extends RefCounted
## spike447 (H247, 2026-12-15): the one-off hitches spike438 found and left: Dodger's goal search after a teleport
## (dodger.gd 40-54 ms in free roam), hazards' placement and the occasional 22-31 ms clip231 frame.
## `--no-spike447` turns every fix off.
##   fix354      Dodger's goal search (dodger_life -> fix354.goal -> _search) when his goal is inside fly339's map:
##               three passes of up to 280/480/480 spots round Vesk's head, each asked the map (blocked_at's seven
##               cells), the way from Dodger, then a ray and a ball query. After roam245 drops Vesk in the yard it took
##               40-69 ms in one frame. Now the same spots in the same order at the same costs, so the same answer:
##               the tests (all pure yes/no on a spot) are asked cheapest first (the picture, then the map, then the
##               way and the physics), the map is read off fly339's columns directly (the same sums), a spot's answers
##               are kept for the search's other passes, and the third pass (the second's spots without the way test,
##               run only when the second found nothing) goes over just the spots the second found in the picture
##               and off the map. `--spike447-check` runs every pass the old way too and compares the spot.
##   hazards     the placement of the fight pieces (39 of them) in one physics frame: 14-17 ms, most of it the pieces'
##               own set-up as they enter the tree. Now a few pieces a frame (2.5 ms), the same sets and pieces in the
##               same order, each fitted just before it goes in as before; the hazards' tick starts once all are in.
##               `--spike447-check` prints each piece's zone, kind, spot and yaw hashed (compare a --no-spike447 run).
##   clip231     its "occasional" 22-31 ms frame: the end of the crowd grid, where each crowd layer is rebuilt in one
##               frame (crowd._finish_layer: edge marks and a new path grid; layer 0 is the big one). Now a slice at a
##               time on a copy, put in at the end in one frame (see Rebuild). `--spike447-check` rebuilds the layer
##               the old way too and compares the walk grid, solid cells and weights.
## Nothing is kept by Node or Object.
static var ON := not OS.get_cmdline_user_args().has("--no-spike447")
const SLICE_US := 2500

## `--spike447-check`: each fixed step is also done the old way, and the two compared; one line per difference,
## and at the quit "[spike447-check] N checks, M differences {kind: count}"
static var CHECK := OS.get_cmdline_user_args().has("--spike447-check")
static var checks := 0
static var diffs := 0
static var _kinds := {}
static var _hooked := false
static func check(what: String, same: bool, detail := "") -> void:
	checks += 1
	_kinds[what] = int(_kinds.get(what, 0)) + 1
	if not same:
		diffs += 1
		print("[spike447-check] DIFF %s %s" % [what, detail])
	if not _hooked:
		_hooked = true
		var t := Engine.get_main_loop() as SceneTree
		if t: t.root.tree_exiting.connect(func(): print("[spike447-check] %d checks, %d differences %s" % [checks, diffs, str(_kinds)]))

## clip231's rebuild of one crowd layer after the grid (crowd._finish_layer: the edge marks, then a new AStarGrid2D;
## layer 0 is about 40,000 cells of script loops in one frame), a slice at a time, on a copy: the layer keeps its old
## walk grid and paths till the end, then the blocked cells and edges are written into it and the new grid put in, in
## one frame, as before ("a layer is never half new"). The PC path only (crowd's mem89 patches on phones as before).
class Rebuild extends RefCounted:
	const T1128 := preload("res://scripts/level/t1128/t1128.gd")
	var ly: Dictionary
	var block: PackedInt32Array
	var walk: PackedByteArray
	var was: PackedByteArray      # t1128: the walk grid as it was when this began
	var edges := PackedInt32Array()
	var a: AStarGrid2D = null
	var w := 0
	var h := 0
	var i := 0
	var stage := 0
	func _init(layer: Dictionary, blocked: PackedInt32Array) -> void:
		ly = layer; block = blocked; w = ly.w; h = ly.h
		walk = (ly.walk as PackedByteArray).duplicate(); was = walk.duplicate()
		for ci in block: walk[ci] = 0
	## true once the new grid is made (then apply())
	func step(until: int) -> bool:
		var n := w * h
		if stage == 0:      # the edge cells: walkable, next to the border or a cell that is not
			while i < n:
				if walk[i] != 0:
					var cx := i % w; var cz := i / w
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var nx: int = cx + d.x; var nz: int = cz + d.y
						if nx < 0 or nz < 0 or nx >= w or nz >= h or walk[nz * w + nx] == 0:
							edges.append(i); break
				i += 1
				if i % 512 == 0 and Time.get_ticks_usec() >= until: return false
			for e in edges: walk[e] = 2
			stage = 1; i = 0
			if Time.get_ticks_usec() >= until: return false
		if stage == 1:
			a = AStarGrid2D.new()
			a.region = Rect2i(0, 0, w, h); a.cell_size = Vector2(1, 1)
			a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
			a.update()
			stage = 2
			if Time.get_ticks_usec() >= until: return false
		while i < n:
			var c := Vector2i(i % w, i / w)
			if walk[i] == 0: a.set_point_solid(c, true)
			elif walk[i] == 2: a.set_point_weight_scale(c, 4.0)
			i += 1
			if i % 512 == 0 and Time.get_ticks_usec() >= until: return false
		return true
	func apply() -> void:
		var late := T1128.closed_since(ly, was) if T1128.ON else PackedInt32Array()      # t1128: closed by somebody else meanwhile
		for ci in block: ly.walk[ci] = 0
		for e in edges: ly.walk[e] = 2
		ly.astar = a
		for ci in late:
			ly.walk[ci] = 0
			if a != null: a.set_point_solid(Vector2i(ci % w, ci / w), true)

## --spike447-check: a layer rebuilt the old way (crowd._finish_layer on a copy of it, blocked the same way) against
## the sliced one: the same walk grid and the same solid cells and weights
static func same_layer(crowd: Node, before: PackedByteArray, block: PackedInt32Array, ly: Dictionary) -> bool:
	var old := { w = ly.w, h = ly.h, walk = before.duplicate(), astar = null }
	for ci in block: old.walk[ci] = 0
	crowd._finish_layer(old)
	if old.walk != ly.walk: return false
	var oa: AStarGrid2D = old.astar; var na: AStarGrid2D = ly.astar
	if oa == null or na == null or oa.region != na.region or oa.diagonal_mode != na.diagonal_mode: return false
	for k in int(ly.w) * int(ly.h):
		var c := Vector2i(k % int(ly.w), k / int(ly.w))
		if oa.is_point_solid(c) != na.is_point_solid(c) or oa.get_point_weight_scale(c) != na.get_point_weight_scale(c): return false
	return true
