extends Node
## crowd488 (H288): citizens standing inside props. Found by health487 with clip231's probe in the story run (plaza
## 1,216 samples against 65 after clip231). `--no-crowd488` turns all of it off, `--crowd488-log` prints what it did.
##  - The panic crowd's walk grid (crowd.gd) blocks a cell only when a ray down its centre hits a collider, and
##    clip231 added the still visible meshes. A collider that misses the centre of a cell (a stall's or a fence's body,
##    a bench, snag320's gap fillers, which are invisible) still let people stand half inside it: the plaza evacuees
##    at (4, 0, -8), the market lanes in MarketBuildUp, Look64 at the docks. Same rule as clip231's meshes: after
##    clip231's pass, every walkable cell is asked for a static collider in the box 0.8 m wide from BAND_LO to
##    BAND_HI above that cell's floor (BAND_LO is knee height here, not clip231's 0.25: a box that low met the next
##    floor's lip on uneven decks). Hits on a floor-like face (normal up) don't count. A cell is blocked only if a
##    body-wide box (BODY) there meets the prop too; one that only the wide box meets is soft: it stays open, so a
##    narrow lane keeps its way through (blocking those cut the plaza off from the docks queue at the gangway by
##    (-3, 0, 5), and the evacuees heading there piled up at the nearest cell they could reach), but separation
##    shoves and path jitter keep bodies by its middle. A use371 / sitlean373 spot
##    keeps its cell open (its own check put the spot clear of the prop); cells left with no open neighbour are
##    blocked too, spot cells included (a pocket, once stepped into, couldn't be left: the plaza evacuees at (-2.5, 6.5)),
##    and a spot whose cell that closes is retired. Blocked cells go in, each layer's path grid is rebuilt (spike447's sliced rebuild on PC), people
##    standing in one step out and walkers re-path. A slice of work a frame.
##  - crowd.gd's separation shoves (sep_ok) keep a body near the middle of an edge cell, or let it move only away
##    from the blocked cells next to it, and keep it by the middle of a soft cell; path jitter (jit_ok) goes only
##    into open cells.
##  - Both grids (clip231's and this) go on during fights. spike294 held clip231's grid back while a fight was on,
##    and the story fights chain from 10 s in, so clip231's grid only went in at about 265 s, after the plaza fight
##    that health487 counted. These are one-off builds in 1.5-2.5 ms slices.
##  - Citizens placed by the life passes (life48 market keepers, life43's docks loiterers ...) are put at fixed spots
##    by their own clearance checks, which don't know every collider and the reactive props: a keeper stood inside
##    MarketBuildUp's body all game, a docks loiterer in react71 dressing. Once the level has settled, a still
##    citizen whose knee or chest (clip231's probe spheres) is inside a static collider moves to the nearest clear spot
##    up to 0.6 m away with floor under it (its own system's record moves too); a react44 / react71 prop whose drawn
##    size reaches a still citizen moves out of the way, home and all (clip231 only moved ones with their home
##    within 0.6 m of the feet; a shrub or a lamp reaches further). The life passes sleep hidden while Vesk is far, so
##    this looks every WATCH_S s at the citizens within NEAR m who have stood still for 3 s, each one once.
## Dev: `--crowd488-now` (or clip231's `--clip231-now`) does the grid in one go, `--crowd488-at=x,z[;x,z]` prints what
## the cell test meets there, `--crowd488-quit` quits once the grid is in, `--crowd488-watch=x,z` prints the crowd people
## within 1.5 m of a spot every 3 s (state, cell, path, queue slot).
## Nothing is kept by Node or Object: people are the crowd's own dicts, citizens are instance ids.
static var ON := not OS.get_cmdline_user_args().has("--no-crowd488")
const T1128 := preload("res://scripts/level/t1128/t1128.gd")
const EDGE_OFF := 0.2
const SOFT_OFF := 0.1

## crowd.gd's separation (people shoving each other apart, and away from Vesk): a shove may land anywhere in an open
## cell; in an edge cell (next to a blocked one, where the props are) only within EDGE_OFF of its middle, or else
## when it takes the body no nearer to any blocked neighbour (so a knot of people round a rail can still spread out
## along it and away from it, but never into it). Before, a crowd standing round a rail or a stall got shoved into
## it (the plaza evacuees at the rail by (-2.9, 0, 6.5)).
static func sep_ok(c: Node, ly: Dictionary, p: Vector3, from: Vector3) -> bool:
	var cl: Vector2i = c._cell(ly, p)
	var w: int = c._walk_at(ly, cl)
	if w == 0: return false
	if not ON: return true
	var soft := _soft(ly, cl)
	if w == 1 and not soft: return true
	var m: Vector3 = c._world(ly, cl)
	if soft:      # only by its middle: a shove may not take a body further out of it
		var dp := Vector2(p.x - m.x, p.z - m.z).length()
		return dp <= SOFT_OFF or dp <= Vector2(from.x - m.x, from.z - m.z).length()
	if absf(p.x - m.x) <= EDGE_OFF and absf(p.z - m.z) <= EDGE_OFF: return true
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nc := cl + Vector2i(dx, dz)
			if (dx == 0 and dz == 0) or c._walk_at(ly, nc) != 0: continue
			var bc: Vector3 = c._world(ly, nc)
			var dn := Vector2(p.x - bc.x, p.z - bc.z).length()
			if dn < Vector2(from.x - bc.x, from.z - bc.z).length() - 0.0001: return false
	return true
## crowd.gd's path jitter (points of a path nudged up to 0.35 m so a crowd doesn't walk in single file) only into
## open cells, not edge or soft ones
static func jit_ok(c: Node, ly: Dictionary, p: Vector3) -> bool:
	var cl: Vector2i = c._cell(ly, p)
	var w: int = c._walk_at(ly, cl)
	if w == 0: return false
	if not ON: return true
	return w == 1 and not _soft(ly, cl)

## a soft cell: the 0.8 m box at its middle meets a prop but a body-wide one does not (a narrow lane, such as the
## gangway between the plaza rails): left open, so the way through stays, but walked only by its middle
static func _soft(ly: Dictionary, cl: Vector2i) -> bool:
	if not ly.has("soft488"): return false
	var i: int = cl.y * int(ly.w) + cl.x
	var sb: PackedByteArray = ly.soft488
	return i >= 0 and i < sb.size() and sb[i] != 0

const BAND_LO := 0.45
const BAND_HI := 1.7
const BOX := 0.8
const BODY := 0.45          # the narrow test: a body (0.4 m) and a little
const SLICE_US := 1500
const P495 := preload("res://scripts/level/phone495/phone495.gd")      # phone495: phones: not in fights, sliced rebuild
const O866 := preload("res://scripts/level/o866/o866.gd")
const S447 := preload("res://scripts/level/spike447/spike447.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
const L492 := preload("res://scripts/level/left492/left492.gd")

var _a := OS.get_cmdline_user_args()
var log_on := _a.has("--crowd488-log")
var now := _a.has("--clip231-now") or _a.has("--crowd488-now")
var t := 0.0
var stage := 0
var crowd: Node = null
var _q := PhysicsShapeQueryParameters3D.new()
var _qn := PhysicsShapeQueryParameters3D.new()
var _soft_by := {}          # layer index -> PackedInt32Array of soft cells
var _n_soft := 0
var _li := 0
var _ci := 0
var _by_layer := {}         # layer index -> PackedInt32Array of cells to block
var _fin: Array = []
var _rb = null
var _n_test := 0
var _n_block := 0
var _keep := {}             # "layer:cell" -> true: a use371 / sitlean373 spot's cell (the spot itself was checked clear)
var _n_pocket := 0
var _n_spots := 0
var _cpu_us := 0
var _max_us := 0
var _why := {}              # collider name -> cells (log)
var _watch := ""            # (dev, `--crowd488-watch=x,z`) who of the crowd stands within 1.5 m of a spot, every 3 s
var _wt2 := 0.0

func _ready() -> void:
	for a in _a: if String(a).begins_with("--crowd488-watch="): _watch = String(a).substr(17)
	var b := BoxShape3D.new(); b.size = Vector3(BOX, BAND_HI - BAND_LO, BOX)
	_q.shape = b; _q.collision_mask = 0xFFFFFFFF; _q.collide_with_areas = false
	var bn := BoxShape3D.new(); bn.size = Vector3(BODY, BAND_HI - BAND_LO, BODY)
	_qn.shape = bn; _qn.collision_mask = 0xFFFFFFFF; _qn.collide_with_areas = false
	if L492.ON: get_tree().node_added.connect(_l492_added)

func _process(dt: float) -> void:
	t += dt
	var c231: Node = get_parent().get_node_or_null("Clip231")
	if _watch != "" and crowd != null: _watch_tick(dt)
	if (stage == 1 or stage == 2) and P495.hold(): return
	match stage:
		0:      # wait for clip231's grid (or, with clip231 off, the crowd's own scan) and use371's spots
			if t < 10.0: return
			if c231 != null and c231.is_processing() and int(c231.get("stage")) != 4 and t < 600.0: return    # (clip231 stages run 0 1 2 5 3 4)
			crowd = c231.get("crowd") if c231 != null else null
			if crowd == null or not is_instance_valid(crowd): crowd = U371.find_crowd(get_tree())
			if crowd == null or not is_instance_valid(crowd):
				if t > 120.0: set_process(false)
				return
			for ly in crowd.layers:
				if ly.astar == null: return
			if U371.ON and U371.inst != null and not U371.inst.ready_ and t < 200.0: return
			_c231_id = c231.get_instance_id() if c231 != null else 0
			_keep_spots()
			if log_on: print("[crowd488] start at %.1f s: clip231 %s stage %s processing %s" % [t, c231 != null, c231.get("stage") if c231 else "-", c231.is_processing() if c231 else false])
			for a in _a: if String(a).begins_with("--crowd488-at="): _debug_at(String(a).substr(14))
			stage = 1
		1:
			if _cells(): stage = 2
		2:
			if _rebuild():
				_tail(); stage = 3
				for a in _a: if String(a).begins_with("--crowd488-at="): _debug_at(String(a).substr(14))
				if _a.has("--crowd488-quit"): get_tree().quit()
		3:      # the life passes' people, area by area as Vesk comes near (they sleep hidden while he is far)
			_wt -= dt
			if _wt > 0.0: return
			_wt = WATCH_S
			_keepers()
			if t > WATCH_FOR: set_process(false)

## use371 / sitlean373 spots keep their cells (their own check put the spot clear of the prop)
func _keep_spots() -> void:
	if not U371.ON or U371.inst == null: return
	for sp in U371.inst.spots:
		var ly: Dictionary = crowd.layers[int(sp.layer)]
		_keep["%d:%d" % [int(sp.layer), (sp.cell as Vector2i).y * int(ly.w) + (sp.cell as Vector2i).x]] = true

## use371 / sitlean373 spots whose cell got blocked after all (a pocket) are not picked again (one in use finishes)
func _spots() -> void:
	if not U371.ON or U371.inst == null: return
	for sp in U371.inst.spots:
		var ly: Dictionary = crowd.layers[int(sp.layer)]
		if crowd._walk_at(ly, sp.cell) == 0: sp.rest_until = 1e12; _n_spots += 1

func _cells() -> bool:
	var t_in := Time.get_ticks_usec()
	var until := t_in + (600000000 if now else SLICE_US)
	var space := get_viewport().world_3d.direct_space_state
	var lys: Array = crowd.layers
	while _li < lys.size():
		var ly: Dictionary = lys[_li]
		var n: int = int(ly.w) * int(ly.h)
		var blk: PackedInt32Array = _by_layer.get(_li, PackedInt32Array())
		var sft: PackedInt32Array = _soft_by.get(_li, PackedInt32Array())
		while _ci < n:
			var i := _ci; _ci += 1
			if ly.walk[i] == 0 or _keep.has("%d:%d" % [_li, i]): continue
			var w: Vector3 = crowd._world(ly, Vector2i(i % int(ly.w), i / int(ly.w)))
			_q.transform = Transform3D(Basis(), w + Vector3(0, (BAND_LO + BAND_HI) * 0.5, 0))
			_n_test += 1
			if _hit(space, w.y, _q, false):
				_qn.transform = _q.transform
				if _hit(space, w.y, _qn, true): blk.append(i); _n_block += 1
				else: sft.append(i); _n_soft += 1
			if (_ci & 31) == 0 and Time.get_ticks_usec() >= until:
				_by_layer[_li] = blk      # (a packed array is a value: put the copy back)
				_soft_by[_li] = sft
				_note(t_in); return false
		_by_layer[_li] = _pockets(ly, blk)
		_soft_by[_li] = sft
		_li += 1; _ci = 0
	_note(t_in)
	for li in _by_layer: if not (_by_layer[li] as PackedInt32Array).is_empty(): _fin.append(li)
	return true

func _hit(space: PhysicsDirectSpaceState3D, floor_y: float, q: PhysicsShapeQueryParameters3D, note: bool) -> bool:
	var rs := space.intersect_shape(q, 8)
	if rs.is_empty(): return false
	# a floor-like face met low in the box (the lip of a raised deck next to the cell) is not a prop
	var lip := 0
	var ri := space.get_rest_info(q)
	if not ri.is_empty() and (ri.normal as Vector3).y > 0.8 and (ri.point as Vector3).y < floor_y + BAND_LO + 0.15: lip = int(ri.collider_id)
	for r in rs:
		var col: Object = r.collider
		if col == null or not (col is StaticBody3D) or col is AnimatableBody3D: continue   # (lifts and platforms move)
		if col == Game.player or (col as Node).is_in_group("bots") or (col as Node).is_in_group("crate"): continue
		if T1128.ON and T1128.passing(col): continue      # t1128: gone after the fight
		if col.get_instance_id() == lip: continue
		if log_on and note:
			var nm := String((col as Node).name) if (col as Node).get_parent() == null else String((col as Node).get_parent().name) + "/" + String((col as Node).name)
			_why[nm] = int(_why.get(nm, 0)) + 1
		return true
	return false

## cells left with no open neighbour once `blk` is blocked are blocked too (one stepped into couldn't be left)
func _pockets(ly: Dictionary, blk: PackedInt32Array) -> PackedInt32Array:
	if blk.is_empty(): return blk
	var w: int = ly.w; var h: int = ly.h
	var shut := {}
	for ci in blk: shut[ci] = true
	var out := blk.duplicate()
	var seen := {}
	for ci in blk:
		var cx := ci % w; var cz := ci / w
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var nx: int = cx + dx; var nz: int = cz + dz
				if nx < 0 or nz < 0 or nx >= w or nz >= h: continue
				var ni: int = nz * w + nx
				if ly.walk[ni] == 0 or shut.has(ni) or seen.has(ni): continue
				seen[ni] = true
				var open := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var mx: int = nx + d.x; var mz: int = nz + d.y
					if mx < 0 or mz < 0 or mx >= w or mz >= h: continue
					var mi: int = mz * w + mx
					if ly.walk[mi] != 0 and not shut.has(mi): open = true; break
				if not open: out.append(ni); _n_pocket += 1
	return out

func _note(t_in: int) -> void:
	var us := Time.get_ticks_usec() - t_in
	_cpu_us += us; _max_us = maxi(_max_us, us)

## block and rebuild one layer a frame (spike447's sliced rebuild on PC, phone495's on phones)
func _rebuild() -> bool:
	var t_in := Time.get_ticks_usec()
	var until := t_in + (600000000 if now else S447.SLICE_US)
	var lys: Array = crowd.layers
	if _fin.is_empty(): return true
	var li: int = _fin[0]
	var ly: Dictionary = lys[li]
	if P495.sliced(crowd):
		if _rb == null: _rb = P495.rebuild(crowd, ly, _by_layer[li])
		if not (_rb as S447.Rebuild).step(until): _note(t_in); return false
		(_rb as S447.Rebuild).apply(); _rb = null
	else:
		for ci in _by_layer[li]: ly.walk[ci] = 0
		ly.astar = null
		crowd._finish_layer(ly)
	_fin.pop_front()
	if O866.ON and not _fin.is_empty(): _repath(li)
	_note(t_in)
	return _fin.is_empty()

## o866: the other layers take a frame or more each, and this layer's walkers kept their old paths through the cells just
## blocked until the last one was in (crowd145-test caught it now and then); as clip231._repath_layer does for its own
func _repath(li: int) -> void:
	for p in crowd.people:
		if int(p.layer) == li and p.state == "walk": p.want_path = true

func _tail() -> void:
	for li in _soft_by:
		var ly: Dictionary = crowd.layers[li]
		var sb := PackedByteArray(); sb.resize(int(ly.w) * int(ly.h))
		for ci in _soft_by[li]: if ly.walk[ci] != 0: sb[ci] = 1
		ly["soft488"] = sb
	_spots()
	preload("res://scripts/level/l828/l828.gd").grid_done(crowd)
	var lys: Array = crowd.layers
	var moved := 0
	for p in crowd.people:
		if p.state == "gone" or p.state == "queue" or p.state == "board": continue
		if not _by_layer.has(int(p.layer)) or (_by_layer[int(p.layer)] as PackedInt32Array).is_empty(): continue
		if p.has("sl") or p.get("u371_on", false): continue      # on a use spot (its cell stays open anyway)
		var ly: Dictionary = lys[p.layer]
		if crowd._walk_at(ly, crowd._cell(ly, p.pos)) == 0:
			var c: Vector2i = crowd._nearest_walk(ly, p.pos)
			if c.x >= 0 and not preload("res://scripts/level/l998/l998.gd").walks_out(crowd, p):   # l998
				var w: Vector3 = crowd._world(ly, c)
				p.pos = Vector3(w.x, p.pos.y, w.z); p.node.position = p.pos; moved += 1
		if p.state == "walk": p.want_path = true
	preload("res://scripts/level/l916/l916.gd").grid_done(crowd)      # l916: which places can be reached from where
	if log_on:
		var per := {}
		for li in _by_layer: per[li] = (_by_layer[li] as PackedInt32Array).size()
		var top := _why.keys(); top.sort_custom(func(x, y): return int(_why[x]) > int(_why[y]))
		print("[crowd488] grid at %.1f s: %d cells tested, %d blocked (%d of them left as pockets) %s, %d soft, %d use spots retired, %d people stepped out, %d ms of work (longest slice %.1f ms); top: %s" % [t, _n_test, _n_block + _n_pocket, _n_pocket, per, _n_soft, _n_spots, moved, _cpu_us / 1000, _max_us / 1000.0, ", ".join(top.slice(0, 10).map(func(k): return "%s %d" % [k, _why[k]]))])

# ---------------------------------------------------------------- still citizens of the life passes
const R := 0.2
const HS := [0.45, 1.05]
const WATCH_S := 2.0
const WATCH_FOR := 1500.0
const NEAR := 60.0
var _wt := 0.0
var _c231_id := 0
var _last := {}             # citizen instance id -> [position, seen at t]
var _done_ids := {}         # citizen instance id -> true (checked)
var _n_still := 0
var _n_moved := 0
var _n_props := 0
func _keepers() -> void:
	var c231 = instance_from_id(_c231_id) if _c231_id != 0 else null
	if c231 == null or not is_instance_valid(c231) or Game.player == null: return
	var ids: Array = c231.get("_cw_out") if c231.get("_cw_out") != null and not (c231.get("_cw_out") as Array).is_empty() else (c231.get("first") as Dictionary).keys()
	var pp: Vector3 = Game.player.global_position
	var still: Array = []      # [id, position]
	if L492.ON and not _born.is_empty():      # left492: the people a life pass built after clip231 listed them
		var seen := {}
		for id in ids: seen[int(id)] = true
		ids = ids.duplicate()
		var keep: Array = []
		for id in _born:
			if _done_ids.has(id) or instance_from_id(id) == null: continue
			keep.append(id)
			if not seen.has(id): ids.append(id)
		_born = keep
	for id in ids:
		if _done_ids.has(int(id)): continue
		var n = instance_from_id(int(id))
		if n == null or not is_instance_valid(n) or not (n as Node).is_inside_tree() or not (n as Node3D).is_visible_in_tree(): continue
		if crowd != null and is_instance_valid(crowd) and crowd.is_ancestor_of(n): _done_ids[int(id)] = true; continue   # the panic crowd walks: the grid
		var p: Vector3 = (n as Node3D).global_position
		if p.distance_to(pp) > NEAR: continue
		var l = _last.get(int(id))
		_last[int(id)] = [p, t] if l == null or Vector2(p.x - (l[0] as Vector3).x, p.z - (l[0] as Vector3).z).length() > 0.05 else l
		if l == null or t - float(_last[int(id)][1]) < 3.0: continue
		if Vector2(p.x - (l[0] as Vector3).x, p.z - (l[0] as Vector3).z).length() > 0.05: continue
		still.append([int(id), p])
		_done_ids[int(id)] = true
		_last.erase(int(id))
	if still.is_empty(): return
	var space := get_viewport().world_3d.direct_space_state
	var ball := SphereShape3D.new(); ball.radius = R
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = ball; q.collision_mask = 0xFFFFFFFF
	_n_still += still.size()
	for e in still:
		var n: Node3D = instance_from_id(int(e[0]))
		var p: Vector3 = e[1]
		var sc: float = n.global_transform.basis.get_scale().y
		var what := _in_static(space, q, p, sc)
		if what == "": continue
		var to := Vector3.INF
		for d in [0.1, 0.2, 0.3, 0.4, 0.5, 0.6]:
			for k in 12:
				var dir := Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0))
				var c: Vector3 = p + dir * float(d)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.5, 0), c + Vector3(0, -0.4, 0)))
				if hit.is_empty() or absf((hit.position as Vector3).y - p.y) > 0.12: continue
				c.y = (hit.position as Vector3).y
				if _in_static(space, q, c, sc) == "": to = c; break
			if to != Vector3.INF: break
		if to == Vector3.INF:
			if log_on: print("[crowd488] citizen at %s is in %s, no clear spot within 0.6 m" % [p.snapped(Vector3.ONE * 0.1), what])
			continue
		_move(n, to - p)
		e[1] = to
		_n_moved += 1
		if log_on: print("[crowd488] citizen %s -> %s (was in %s)" % [p.snapped(Vector3.ONE * 0.01), to.snapped(Vector3.ONE * 0.01), what])
	_n_props += _react(still)
	if log_on: print("[crowd488] t %.0f: still citizens checked %d (in all %d), %d moved out of colliders, %d react props moved off them" % [t, still.size(), _n_still, _n_moved, _n_props])

## left492: life43 builds a spot's people only when Vesk comes near (and frees them when he goes), so the docks
## loiterers were never in clip231's list, made once at 8 s; every citizen made later is watched too
var _born: Array = []      # instance ids
func _l492_added(n: Node) -> void:
	if t > WATCH_FOR or not is_processing():
		get_tree().node_added.disconnect(_l492_added); return
	if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"): _born.append(n.get_instance_id())

## the name of the static collider round the knee or chest ball at p ("" none)
func _in_static(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, p: Vector3, sc: float) -> String:
	for h in HS:
		q.transform = Transform3D(Basis(), p + Vector3(0, float(h) * sc, 0))
		for r in space.intersect_shape(q, 4):
			var col: Object = r.collider
			if col == null or not (col is StaticBody3D) or col is AnimatableBody3D or col == Game.player: continue
			if (col as Node).is_in_group("crate"): continue
			return String((col as Node).get_parent().name) + "/" + String((col as Node).name) if (col as Node).get_parent() else String((col as Node).name)
	return ""

## move a placed citizen, and the spot its own system keeps for it (life passes keep `pos` in their item dicts)
func _move(n: Node3D, by: Vector3) -> void:
	n.global_position += by
	var sys := n.get_parent()
	while sys != null and not ("items" in sys or "people" in sys): sys = sys.get_parent()
	if sys == null: return
	for arr_name in ["items", "people"]:
		if not arr_name in sys: continue
		var arr = sys.get(arr_name)
		if not (arr is Array): continue
		for it in arr:
			if not (it is Dictionary): continue
			var node = it.get("n", it.get("node"))
			if node == null or not is_instance_valid(node): continue
			if node != n and not (node as Node).is_ancestor_of(n): continue
			for key in ["pos", "home", "base_pos", "spot"]:
				if it.get(key) is Vector3: it[key] = (it[key] as Vector3) + by
			return

## react44 / react71 props (decoration, no collision) whose drawn size reaches a still citizen move out, home and all
func _react(still: Array) -> int:
	var n := 0
	var space := get_viewport().world_3d.direct_space_state
	for r in get_parent().get_children():
		if not (r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd")): continue
		for it in r.items:
			if not it.has("home") or not (it.get("node") is Node3D) or it.kind == "vend" or it.kind == "puddle": continue
			var nd: Node3D = it.node
			var root: Node3D = L492.prop_root(it) if L492.ON else nd     # left492: a swing lamp is its whole post
			var rad := _radius(root)
			var h: Vector3 = root.global_position if root != nd else it.home
			var bx: Array = L492.boxes(root) if L492.ON else []
			for e in still:
				var p: Vector3 = e[1]
				var d := Vector2(h.x - p.x, h.z - p.z)
				if L492.ON:
					var cn = instance_from_id(int(e[0]))
					var ch: float = 1.7 * ((cn as Node3D).global_transform.basis.get_scale().y if cn is Node3D else 1.0)
					if not L492.hits(bx, p, ch): continue
				elif absf(p.y - h.y) > 1.2 or d.length() > rad + 0.3: continue
				var away := d.normalized() if d.length() > 0.01 else Vector2(1, 0)
				var to := Vector3.INF
				for ang in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.6, -2.6, PI]:
					var dir := away.rotated(ang)
					var q := Vector3(p.x + dir.x * (rad + 0.5), h.y, p.z + dir.y * (rad + 0.5))
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.5, 0), q + Vector3(0, -0.4, 0)))
					if hit.is_empty() or absf((hit.position as Vector3).y - h.y) > 0.15: continue
					var busy := false
					for e2 in still:
						if Vector2(q.x - (e2[1] as Vector3).x, q.z - (e2[1] as Vector3).z).length() < rad + 0.4: busy = true; break
					if busy: continue
					to = q; break
				if to == Vector3.INF: break
				root.global_position += to - h
				if root != nd: it.home = (it.home as Vector3) + (to - h)
				else: it.home = to
				n += 1
				if log_on: print("[crowd488] %s %s prop %s (r %.2f) -> %s (a citizen stands at %s)" % [r.name, it.kind, h.snapped(Vector3.ONE * 0.1), rad, to.snapped(Vector3.ONE * 0.1), p.snapped(Vector3.ONE * 0.1)])
				break
	return n

## a prop's drawn half-width on the ground (its meshes' boxes)
func _radius(nd: Node3D) -> float:
	var ab := AABB()
	var first := true
	for m in nd.find_children("*", "VisualInstance3D", true, false):
		if m is GPUParticles3D or m is CPUParticles3D: continue
		var b: AABB = (m as Node3D).global_transform * (m as VisualInstance3D).get_aabb()
		if first: ab = b; first = false
		else: ab = ab.merge(b)
	if nd is VisualInstance3D:
		var b2: AABB = nd.global_transform * (nd as VisualInstance3D).get_aabb()
		ab = b2 if first else ab.merge(b2)
		first = false
	if first: return 0.3
	return clampf(maxf(ab.size.x, ab.size.z) * 0.5, 0.15, 1.2)

## (debug, `--crowd488-at=x,z[;x,z]`) what the cell test meets at a spot: the floor under it and every body in the box
func _debug_at(arg: String) -> void:
	var space := get_viewport().world_3d.direct_space_state
	var keep_n := 0
	for sp in (U371.inst.spots if U371.ON and U371.inst != null else []):
		if Vector2(sp.pos.x, sp.pos.z).distance_to(Vector2(float(arg.split(";")[0].split(",")[0]), float(arg.split(";")[0].split(",")[1]))) < 3.0:
			print("[crowd488-at] use spot %s at %s cell %s rest_until %s" % [sp.kind, sp.pos, sp.cell, sp.rest_until]); keep_n += 1
	for part in arg.split(";"):
		var xz := part.split(",")
		if xz.size() < 2: continue
		var p := Vector3(float(xz[0]), 0, float(xz[1]))
		for li in crowd.layers.size():
			var ly: Dictionary = crowd.layers[li]
			var c: Vector2i = crowd._cell(ly, p)
			if crowd._walk_at(ly, c) == 0 and not (c.x >= 0 and c.y >= 0 and c.x < int(ly.w) and c.y < int(ly.h)): continue
			var w: Vector3 = crowd._world(ly, c)
			var fl := space.intersect_ray(PhysicsRayQueryParameters3D.create(w + Vector3(0, 2.2, 0), w + Vector3(0, -0.8, 0)))
			_q.transform = Transform3D(Basis(), w + Vector3(0, (BAND_LO + BAND_HI) * 0.5, 0))
			var ri := space.get_rest_info(_q)
			var hits := []
			for r in space.intersect_shape(_q, 16):
				var col: Node = r.collider
				hits.append("%s(%s)" % [col.get_path() if col else "?", col.get_class() if col else "?"])
			print("[crowd488-at] %s layer %d cell %s walk %d centre %s floor %s rest %s hits %s" % [p, li, c, crowd._walk_at(ly, c), w, (fl.collider as Node).get_path() if fl else "-", ri, hits])

func _watch_tick(dt: float) -> void:
	_wt2 -= dt
	if _wt2 > 0.0: return
	_wt2 = 3.0
	var xz := _watch.split(",")
	var w := Vector3(float(xz[0]), 0, float(xz[1]))
	var out := []
	for p in crowd.people:
		var d: Vector3 = p.pos - w; d.y = 0
		if d.length() > 1.5 or p.state == "gone": continue
		var ly: Dictionary = crowd.layers[p.layer]
		var c: Vector2i = crowd._cell(ly, p.pos)
		out.append("%s st=%s an=%s role=%s cell=%s w=%d sl=%s u=%s path=%s slot=%s at %s dest=%s" % [str(p.pos).replace(" ", ""), p.state, p.get("anim", "-"), p.get("role", "-"), c, crowd._walk_at(ly, c), p.has("sl"), p.get("u371_on", false), (p.path as PackedVector3Array).size() if p.has("path") else -1, p.get("slot", -9), crowd.queue_slots[p.slot] if int(p.get("slot", -1)) >= 0 else "-", p.get("dest", "-")])
	if out.size() > 0: print("[crowd488-watch] t %.0f n %d\n  %s" % [t, out.size(), "\n  ".join(out)])
