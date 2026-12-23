extends Node
## life495 CARGO: dock workers move crates about, hand to hand. In the freed or calm Cargo Docks (the crowd's pier and berth
## homes) a few crates stand on the boards. Now and then a calm worker heading off walks to one, bends to it and picks it up
## (carry), takes it to a workmate standing about (or straight to a new place), and hands it over: both reach (carry), the
## crate goes from one pair of hands to the other, the giver nods and goes; the one who took it carries it off a few metres
## and sets it down. A crate on the boards closes its one walk cell (as use371 does under the drinks machines) so nobody walks
## through it; the cell opens again when it is picked up. Crates are made when Vesk comes within WAKE of their pier and freed
## (cells reopened) when he is far and nobody holds one. A carrier taken by a scare puts the crate down where they are.
## One shared box mesh and material (code-built, like life43's props), no lights, no bodies.

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const L916 := preload("res://scripts/level/l916/l916.gd")   # l916: only places that can be walked to
const U371 := preload("res://scripts/level/use371/use371.gd")
const Device := preload("res://scripts/device.gd")
const WAKE := 60.0
const SLEEP := 85.0
const ZONES := {"berth": 2, "pier_a": 1, "pier_d": 1, "pier_b": 1}     # crowd home -> crates
const PICK_P := 0.4
const PICK_R := 16.0
const HAND_R := Vector2(3.0, 14.0)
const REACH := 0.75               # m from a crate's middle to where its carrier stands
const HAND_GAP := 1.05
const COOL := Vector2(30.0, 60.0)

var l5: Node                      # life495
var crowd: Node
var rng := RandomNumberGenerator.new()
var crates: Array = []            # {zone, rect, layer, node, pos, cell, closed, holder: p|null, by: p|null (on the way), st}
var t := 0.0
var _chk := 1.0
var _mesh: BoxMesh
var _band: BoxMesh
var _mat: StandardMaterial3D
var _mat2: StandardMaterial3D
var _ball := SphereShape3D.new()

func _ready() -> void:
	rng.seed = 4951
	_ball.radius = 0.36
	process_priority = 51

func _calm_zone(z: Dictionary) -> bool:
	if crowd.calm: return true
	for p in crowd.people:
		if p.home == z.rect and p.get("lib", false): return true
	return false

# ------------------------------------------------------------------ crates: made near Vesk, freed far
func _process(dt: float) -> void:
	dt = F887.cap(dt)
	t += dt
	if crowd == null or not crowd.ready_ or crowd.paused: return
	_chk -= dt
	if _chk <= 0.0:
		_chk = 1.0
		_wake()
	for c in crates:
		if c.node != null: _crate_step(c, dt)

func _wake() -> void:
	var vp: Vector3 = l5._vesk()
	if crates.is_empty():
		for z in crowd.zones:
			if not ZONES.has(String(z.name)): continue
			var nk := int(ZONES[String(z.name)])
			if Device.phone(): nk = 1 if String(z.name) == "berth" else 0      # phones: one crate, on the berth
			for k in nk:
				crates.append({zone = z, rect = z.rect, layer = int(z.layer), node = null, pos = Vector3.ZERO, cell = Vector2i(-1, -1), closed = -1, holder = null, by = null, st = "none", t = 0.0, to = null, drop = Vector3.ZERO, spot = Vector3.ZERO})
	for c in crates:
		var r: Rect2 = c.rect
		var cen := Vector3(r.get_center().x, float(crowd.layers[c.layer].y), r.get_center().y)
		var d := Vector2(cen.x - vp.x, cen.z - vp.z).length()
		if c.node == null:
			if d < WAKE and _calm_zone(c.zone) and not l5._bot_near(cen): _make(c)
		elif d > SLEEP and c.holder == null and c.by == null and c.st == "ground":
			_free(c)

func _make(c: Dictionary) -> void:
	var ly: Dictionary = crowd.layers[c.layer]
	for k in 40:
		var cell: Vector2i = crowd._random_cell(ly, (c.rect as Rect2).grow(-1.5), 8)
		if cell.x < 0: continue
		var at: Vector3 = crowd._world(ly, cell)
		if not _drop_ok(c.layer, cell, at): continue
		if _mesh == null: _make_mesh()
		var n := Node3D.new(); n.name = "L495Crate"
		var mi := MeshInstance3D.new(); mi.mesh = _mesh; mi.material_override = _mat; n.add_child(mi)
		var bi := MeshInstance3D.new(); bi.mesh = _band; bi.material_override = _mat2; n.add_child(bi)
		crowd.add_child(n)
		c.node = n
		_put(c, cell, at)
		return

func _make_mesh() -> void:
	_mesh = BoxMesh.new(); _mesh.size = Vector3(0.56, 0.44, 0.44)
	_band = BoxMesh.new(); _band.size = Vector3(0.58, 0.07, 0.46)
	_mat = StandardMaterial3D.new(); _mat.albedo_color = Color(0.58, 0.42, 0.26); _mat.roughness = 0.85
	_mat2 = StandardMaterial3D.new(); _mat2.albedo_color = Color(0.3, 0.3, 0.32); _mat2.roughness = 0.5; _mat2.metallic = 0.4

func _free(c: Dictionary) -> void:
	_open(c)
	if c.node != null and is_instance_valid(c.node): c.node.queue_free()
	c.node = null; c.st = "none"; c.holder = null; c.by = null

## a crate can stand here: the cell and the eight round it walkable (it never closes a lane), level floor, no prop, nobody,
## nobody's prop spot (use371), off the other crates and Vesk
func _drop_ok(li: int, cell: Vector2i, at: Vector3) -> bool:
	var ly: Dictionary = crowd.layers[li]
	var h0: float = float(ly.hgt[cell.y * ly.w + cell.x])
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var nc := Vector2i(cell.x + dx, cell.y + dz)
			if crowd._walk_at(ly, nc) == 0: return false
			if absf(float(ly.hgt[nc.y * ly.w + nc.x]) - h0) > 0.12: return false
	at.y = h0
	for p in crowd.people:
		if p.state != "gone" and absf(float(p.pos.y) - at.y) < 1.5 and Vector2(p.pos.x - at.x, p.pos.z - at.z).length() < 1.0: return false
	for o in crates:
		if o.node != null and o.st == "ground" and (o.pos as Vector3).distance_to(at) < 2.5: return false
	for sp in _spots_near(li):
		if Vector2(sp.x - at.x, sp.z - at.z).length() < 1.8: return false
	var vp: Vector3 = l5._vesk()
	if Vector2(vp.x - at.x, vp.z - at.z).length() < 1.5: return false
	if not l5.clear_of_props(at): return false
	var space := get_viewport().get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _ball; q.collision_mask = 0xFFFFFFFF
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.62, 0))
	return space.intersect_shape(q, 1).is_empty()

## use371's prop spots on a layer (cached once they are built)
var _sp_cache := {}
func _spots_near(li: int) -> PackedVector3Array:
	if _sp_cache.has(li): return _sp_cache[li]
	var out := PackedVector3Array()
	var u: Node = U371.inst
	if u == null or not u.ready_: return out
	for s in u.spots: if s.layer == li: out.append(s.pos)
	_sp_cache[li] = out
	return out

## on the boards at cell (closes the cell)
func _put(c: Dictionary, cell: Vector2i, at: Vector3) -> void:
	var ly: Dictionary = crowd.layers[c.layer]
	at.y = float(ly.hgt[cell.y * ly.w + cell.x])
	var n: Node3D = c.node
	if n.get_parent() != crowd: n.reparent(crowd, false)
	n.scale = Vector3.ONE
	n.position = at + Vector3(0, 0.22, 0)
	n.rotation = Vector3(0, rng.randf() * TAU, 0)
	c.pos = at; c.cell = cell; c.st = "ground"; c.holder = null
	c.closed = int(ly.walk[cell.y * ly.w + cell.x])
	ly.walk[cell.y * ly.w + cell.x] = 0
	_solid(ly, cell, true)
	# anyone whose path runs through it plans again
	for p in crowd.people:
		if p.state != "walk" or p.want_path or p.layer != c.layer: continue
		for k in range(p.pi, p.path.size()):
			if crowd._cell(ly, p.path[k]) == cell: p.want_path = true; break

func _open(c: Dictionary) -> void:
	if c.closed < 0: return
	var ly: Dictionary = crowd.layers[c.layer]
	var cell: Vector2i = c.cell
	ly.walk[cell.y * ly.w + cell.x] = c.closed
	if c.closed != 0: _solid(ly, cell, false)
	c.closed = -1

func _solid(ly: Dictionary, cell: Vector2i, on: bool) -> void:
	var gs: Array = ly.astar if ly.astar is Array else [ly.astar]
	for g in gs:
		if g is AStarGrid2D and (g as AStarGrid2D).is_in_boundsv(cell): (g as AStarGrid2D).set_point_solid(cell, on)

## into someone's arms (the evacuees' luggage place: in front of the chest)
func _hold(c: Dictionary, p: Dictionary) -> void:
	_open(c)
	var n: Node3D = c.node
	n.reparent(p.node, false)
	n.position = Vector3(0, 0.95, 0.42); n.rotation = Vector3.ZERO; n.scale = Vector3.ONE * 0.92
	c.holder = p; c.st = "carry"
	p.l495c = c

# ------------------------------------------------------------------ crowd hooks (through life495's go / arrive)
## crowd._go: a worker sometimes goes for a crate; a carrier goes where its crate is taken. The cell, or (-1, -1).
func go(p: Dictionary) -> Vector2i:
	if p.has("l495c"):
		var c: Dictionary = p.l495c
		if c.holder != null and is_same(c.holder, p) and c.st == "carry":
			var cl := _next_for(c, p)
			p.speed = rng.randf_range(1.6, 1.9)
			return cl
		p.erase("l495c")
	if crates.is_empty() or t < float(p.get("l495_kc", 0.0)) or rng.randf() > PICK_P: return Vector2i(-1, -1)
	if not l5.ok_person(p): return Vector2i(-1, -1)
	var best = null; var bd := PICK_R
	for c in crates:
		if c.node == null or c.st != "ground" or c.by != null or c.layer != p.layer: continue
		if not (p.home as Rect2).grow(2.0).has_point(Vector2(c.pos.x, c.pos.z)): continue
		var d := Vector2(c.pos.x - p.pos.x, c.pos.z - p.pos.z).length()
		if d < bd: bd = d; best = c
	if best == null: return Vector2i(-1, -1)
	var cb: Dictionary = best
	var s := _stand_by(cb, p.pos)
	if s == Vector3.INF or not L916.ok(crowd.layers[p.layer], L916.of(crowd, p), crowd._cell(crowd.layers[p.layer], s)): return Vector2i(-1, -1)
	cb.by = p; cb.spot = s; cb.st = "fetch"
	p.l495c = cb
	l5.stats.picks += 1
	return crowd._cell(crowd.layers[p.layer], s)

## a place to stand by a crate (or a drop cell) at `at`, on the side toward `from`
func _stand_by(c: Dictionary, from: Vector3) -> Vector3:
	var at: Vector3 = c.pos if c.st == "ground" else c.drop
	var ly: Dictionary = crowd.layers[c.layer]
	var dir: Vector3 = from - at; dir.y = 0
	dir = dir.normalized() if dir.length() > 0.1 else Vector3(1, 0, 0)
	for ang in [0.0, 0.8, -0.8, 1.6, -1.6, PI]:
		var s: Vector3 = at + dir.rotated(Vector3.UP, ang) * REACH
		var cl: Vector2i = crowd._cell(ly, s)
		if crowd._walk_at(ly, cl) == 0: continue
		s.y = crowd._floor_y(ly, s)
		if not _open_by(ly, s, crowd._cell(ly, at)) or not l5.clear_of_props(s) or not l5.body_clear(s): continue
		return s
	return Vector3.INF

## the carrier's next walk: to a workmate standing about for a hand-over, or to a new place to set it down
func _next_for(c: Dictionary, p: Dictionary) -> Vector2i:
	var ly: Dictionary = crowd.layers[p.layer]
	if c.to == null and not p.get("l495c_took", false):
		var rc := _receiver(c, p)
		if rc.x >= 0: return rc
	return _drop_for(c, p)

## life495.open_body, but the crate's own cell (closed while it stands there) counts as open: the body stands by it
func _open_by(ly: Dictionary, s: Vector3, own: Vector2i) -> bool:
	for o in [Vector3(0.35, 0, 0.35), Vector3(-0.35, 0, 0.35), Vector3(0.35, 0, -0.35), Vector3(-0.35, 0, -0.35)]:
		var cl: Vector2i = crowd._cell(ly, s + o)
		if cl != own and crowd._walk_at(ly, cl) == 0: return false
	return true

## a workmate standing about (or looking out over a rail) to hand it to: their reach spot's cell, or (-1, -1)
func _receiver(c: Dictionary, p: Dictionary) -> Vector2i:
	var ly: Dictionary = crowd.layers[p.layer]
	if true:
		var best: Array = []
		for q in crowd.people:
			if is_same(q, p) or q.layer != p.layer or q.state != "react" or q.has("l495c"): continue
			# someone standing about, or looking out over a rail (they turn round for it; not a bench sitter or a rail leaner)
			if not l5.ok_person(q) and not l5._at_rail(q): continue
			if float(q.t) < 0.8 or t < float(q.get("l495_kc", 0.0)) or q.anim == "cower": continue
			if not (c.rect as Rect2).grow(3.0).has_point(Vector2(q.pos.x, q.pos.z)): continue
			var d := Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z).length()
			if d < HAND_R.x or d > HAND_R.y: continue
			if not l5.stand_ok(q): continue
			best.append([d, q])
		best.sort_custom(func(x, y): return x[0] < y[0])
		for e in best.slice(0, 3):
			var q: Dictionary = e[1]
			var dir: Vector3 = p.pos - q.pos; dir.y = 0; dir = dir.normalized()
			for ang in [0.0, 0.5, -0.5]:
				var s: Vector3 = l5._spot_ok(p, q.pos + dir.rotated(Vector3.UP, ang) * HAND_GAP, [q])
				if s == Vector3.INF: continue
				if q.has("u371"): U371._release(q)           # off the rail spot (given back to use371)
				c.to = q; c.spot = s; c.st = "carry"; c.t = 0.0
				preload("res://scripts/level/l796/l796.gd").hold(q)     # l796: waits calmly
				q.l495c = c; q.t = maxf(float(q.t), 22.0)
				return crowd._cell(ly, s)
	return Vector2i(-1, -1)

func _drop_for(c: Dictionary, p: Dictionary) -> Vector2i:
	var ly: Dictionary = crowd.layers[p.layer]
	# nobody to hand it to (or just taken over): a new place to set it down, a few metres off
	for k in 24:
		var r := Rect2(p.pos.x - 12, p.pos.z - 12, 24, 24).intersection((c.rect as Rect2).grow(-1.0))
		var cell: Vector2i = crowd._random_cell(ly, r, 6)
		if cell.x < 0: continue
		var at: Vector3 = crowd._world(ly, cell)
		if Vector2(at.x - p.pos.x, at.z - p.pos.z).length() < 5.0: continue
		if not L916.ok(ly, L916.of(crowd, p), cell): continue
		if not _drop_ok(p.layer, cell, at): continue
		c.drop = at; c.drop_cell = cell; c.to = null
		var s := _stand_by(c, p.pos)
		if s == Vector3.INF: continue
		c.spot = s
		return crowd._cell(ly, s)
	c.drop = p.pos; c.spot = p.pos; c.to = null; c.erase("drop_cell")
	return crowd._cell(ly, p.pos)        # nowhere: stays, sets it down by them (arrive: the nearest good cell)

## crowd._follow at the end of a path. True when handled.
func arrive(p: Dictionary) -> bool:
	if not p.has("l495c"): return false
	var c: Dictionary = p.l495c
	var mine: bool = (c.by != null and is_same(c.by, p)) or (c.holder != null and is_same(c.holder, p))
	if not mine: return false
	var to: Vector3 = (c.spot as Vector3) - p.pos; to.y = 0
	if to.length() > 0.1 and not p.get("l495_last", false):
		p.path = PackedVector3Array([l5.last_stretch(p, c.spot)]); p.pi = 0; p.l495_last = true
		return true
	p.erase("l495_last")
	crowd._react(p, "carry", 999.0)
	c.t = 0.0
	if c.st == "fetch": c.st = "lift"                     # bend to it, then up
	elif c.to != null: c.st = "hand"                       # reach it over
	else: c.st = "set"                                     # bend, set it down
	return true

# ------------------------------------------------------------------ per frame
## off with the crate (straight onto a walk: not through crowd._go, where a prop spot could be picked)
func _walk(p: Dictionary, cell: Vector2i) -> void:
	p.dest = cell; p.want_path = true; p.state = "walk"; p.path = PackedVector3Array(); p.pi = 0
	p.speed = rng.randf_range(1.6, 1.9)
	crowd._play(p, "carry", 0.25)

func _crate_step(c: Dictionary, dt: float) -> void:
	c.t = float(c.t) + dt
	match String(c.st):
		"fetch":
			if not _ok(c.by, "walk"): _drop_reserve(c); return
		"lift":
			var p: Dictionary = c.by
			if not _ok(p, "react"): _drop_reserve(c); return
			l5._turn(p, c.pos - p.pos, dt, 6.0)
			if float(c.t) > 0.7:
				c.by = null
				_hold(c, p)
				l5.stats.lifts += 1
				p.l495c_took = false
				_walk(p, _next_for(c, p))
		"carry":
			var p: Dictionary = c.holder
			if not _carrier_ok(p, c): _set_here(c); return
			if p.state == "walk":
				if p.anim != "carry": crowd._play(p, "carry", 0.25)
				p.speed = minf(float(p.speed), 1.9)
				# on the way to set it down: a workmate turns up near the way, hand it to them instead
				c.rt = float(c.get("rt", 0.0)) - dt
				if c.to == null and not p.get("l495c_took", false) and float(c.rt) <= 0.0:
					c.rt = 1.0
					var rc := _receiver(c, p)
					if rc.x >= 0: p.dest = rc; p.want_path = true
			var q = c.to
			if q != null:
				var qd: Dictionary = q
				if not is_same(qd.get("l495c"), c) or qd.state != "react" or qd.flee_from != Vector3.ZERO or float(c.t) > 20.0:
					if is_same(qd.get("l495c"), c): _unhold(qd)
					c.to = null
					if p.state == "walk": _walk(p, _next_for(c, p))       # somewhere to set it down instead
				else:
					var dv: Vector3 = p.pos - qd.pos
					if dv.length() < 7.0: l5._turn(qd, dv, dt, 4.0)
		"hand":
			var p: Dictionary = c.holder
			var q = c.to
			if not _carrier_ok(p, c) or q == null or not _ok(q, "react"):
				if q != null and is_same((q as Dictionary).get("l495c"), c): _unhold(q)
				c.to = null
				if _carrier_ok(p, c): c.st = "carry"; _walk(p, _next_for(c, p))
				else: _set_here(c)
				return
			var qd: Dictionary = q
			l5._turn(p, qd.pos - p.pos, dt, 5.0); l5._turn(qd, p.pos - qd.pos, dt, 5.0)
			qd.t = 999.0
			if qd.anim != "carry": crowd._play(qd, "carry", 0.25)
			if float(c.t) > 0.75:
				# over to the other one
				p.erase("l495c")
				_hold(c, qd)
				qd.l495c_took = true
				c.to = null; c.st = "handed"; c.t = 0.0; c.giver = p
				l5.stats.hands += 1
				crowd._react(p, "idle", rng.randf_range(1.0, 1.8))
				p.l495_kc = t + rng.randf_range(COOL.x, COOL.y)
				l5.nod(p)
		"handed":
			var qd: Dictionary = c.holder
			if not _carrier_ok(qd, c): _set_here(c); return
			var g = c.get("giver")
			if g != null and (g as Dictionary).state == "react": l5._turn(qd, (g as Dictionary).pos - qd.pos, dt, 5.0)
			if float(c.t) > 0.6:
				c.st = "carry"; c.t = 0.0; c.giver = null
				_walk(qd, _next_for(c, qd))                       # off to set it down
		"set":
			var p: Dictionary = c.holder
			if not _carrier_ok(p, c): _set_here(c); return
			var at: Vector3 = c.drop
			l5._turn(p, at - p.pos, dt, 6.0)
			if float(c.t) > 0.7:
				p.erase("l495c"); p.erase("l495c_took")
				var ly: Dictionary = crowd.layers[c.layer]
				var cell: Vector2i = c.get("drop_cell", crowd._cell(ly, at))
				if Vector2(at.x - p.pos.x, at.z - p.pos.z).length() > 0.5 and _drop_ok_here(c, cell, at): _put(c, cell, at)
				else: _set_here(c, p)
				l5.stats.sets += 1
				crowd._react(p, "idle", rng.randf_range(0.8, 1.6))
				p.l495_kc = t + rng.randf_range(COOL.x, COOL.y)

## the drop cell may have filled meanwhile (someone stepped in): checked again, without counting the carrier
func _drop_ok_here(c: Dictionary, cell: Vector2i, at: Vector3) -> bool:
	var ly: Dictionary = crowd.layers[c.layer]
	if crowd._walk_at(ly, cell) == 0: return false
	for p in crowd.people:
		if p.state == "gone" or is_same(p, c.holder): continue
		if absf(float(p.pos.y) - at.y) < 1.5 and Vector2(p.pos.x - at.x, p.pos.z - at.z).length() < 0.8: return false
	return true

func _ok(p, st: String) -> bool:
	if p == null: return false
	var pd: Dictionary = p
	return pd.state == st and pd.flee_from == Vector3.ZERO and l5._calm_p(pd) and pd.anim != "cower"

func _carrier_ok(p, c: Dictionary) -> bool:
	if p == null: return false
	var pd: Dictionary = p
	if not is_same(pd.get("l495c"), c) or pd.state == "gone" or pd.flee_from != Vector3.ZERO or pd.anim == "cower" or not l5._calm_p(pd): return false
	return pd.state == "walk" or pd.state == "react"

## someone let go of mid-job stands no longer on a job's long timer
func _unhold(p) -> void:
	if p == null: return
	var pd: Dictionary = p
	pd.erase("l495c"); pd.erase("l495_last"); pd.erase("l495c_took")
	if pd.state == "react" and float(pd.t) > 100.0: pd.t = rng.randf_range(0.3, 1.0)

func _drop_reserve(c: Dictionary) -> void:
	_unhold(c.by)
	c.by = null
	if c.st == "fetch" or c.st == "lift": c.st = "ground"

## put down where the carrier is (a scare, or the place it was meant for filled): the nearest good cell round them
func _set_here(c: Dictionary, p = null) -> void:
	if p == null: p = c.holder
	var ly: Dictionary = crowd.layers[c.layer]
	if c.to != null and is_same((c.to as Dictionary).get("l495c"), c): _unhold(c.to)
	c.to = null
	_unhold(p)
	var from: Vector3 = (p as Dictionary).pos if p != null else c.pos
	var c0: Vector2i = crowd._cell(ly, from)
	for ring in range(1, 4):
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring: continue
				var cell := c0 + Vector2i(dx, dz)
				var at: Vector3 = crowd._world(ly, cell)
				if _drop_ok(c.layer, cell, at) or (ring == 3 and crowd._walk_at(ly, cell) != 0 and _drop_ok_here(c, cell, at)):
					_put(c, cell, at); l5.stats.dropped += 1; return
	# nowhere to put it: it goes (made again later)
	_free(c)
