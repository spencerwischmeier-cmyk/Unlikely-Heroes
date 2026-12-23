extends "res://scripts/level/wedge350/wedge350_probe.gd"
## stuck496 deck tour (dev): snag320's route runner heads for the story beacon and can't glide, climb tiers or swing, so it never
## got through Roof Gardens, Container Row, the relay pylon or the Crane Yard. This one runs the floors themselves.
## `--stuck496-tour=<island ids with commas, or list> --stuck496-style=run|weave|hug|strafe [--stuck496-secs=n] [--stuck496-seed=n] --snag320-log=<out> --snag320-tag=<name>`,
##   headless --fixed-fps 60 with --no-title --no-cutscenes --no-bots --no-capture --stuck495-quiet.
## The floors of the island are read on a 1 m grid and joined where he can walk from one to the next. On every deck of 12 cells or
## more he is sent to one unvisited cell after another until 95% have been passed, straight lines wherever nothing taller than
## 0.5 m is in the way (so he runs into the low things a player runs into), in snag320_walk's styles.
## snag320's logger counts the snags. Here: STUCK = under 0.5 m made in 1.5 s with the stick held; then he hops, and `hop out` says
## whether that freed him. FELL = off the deck. UNREACHED = cells never passed.
## `--stuck496-map=x,y,z,r;...`: where Vesk's body fits round a point, every 0.2 m (`.` fits, `o` only 0.5 m up, `#` solid, ` ` no floor), and the solids there.
const CR := preload("res://scripts/systems/crates.gd")
const UP := 0.5             # m between two cells he can run up (stuck495's step) and down
const STUCK_S := 1.5
var style := "run"
var cells := {}             # Vector3i(x, layer * , z) -> floor position
var seen := {}
var _hst := { stuck = 0, freed = 0, fell = 0, cells = 0, passed = 0, decks = 0 }

func _go() -> void:
	while Game.player == null or Game.cam == null or Game.level == null:
		if not await _frame(): return
	var bt = Game.main.get_node_or_null("ZzzBatcher")
	for i in 6000:
		if not await _frame(): return
		if i > 360 and (bt == null or not ("done" in bt) or bt.done): break
	p = Game.player; mask = p.collision_mask; Game.input_locked = false
	rng.seed = 496
	var sd := _arg("--stuck496-seed"); if sd != "\u0000": rng.seed = int(sd)
	var st := _arg("--stuck496-style"); if st != "\u0000": style = st
	var L = Game.level
	for i in L.rails.size(): L.set_rail_locked(i, false)
	for g in L.gates.keys(): L.open_gate(g)
	for i in 240: if not await _frame(): return
	var ms := _arg("--stuck496-map")
	if ms != "\u0000": _map(ms); get_tree().quit(); return
	if _arg("--stuck498-drop") != "\u0000": await _drops(_arg("--stuck498-drop")); get_tree().quit(); return
	if args.has("--stuck498-check"): await _crates(L); return
	var id := _arg("--stuck496-tour")
	if id == "list":
		for k in L.islands: print("[s496] island %s %s y %.1f" % [k, L.islands[k], float(L.heights.get(k, 0.0))])
		get_tree().quit(); return
	for one in id.split(","): await _island(L, one)
	_release_all()
	get_tree().quit()

## `--stuck498-check` (with --stuck496-tour=list): every supply crate with a filler beside it is smashed; its fillers must be gone 0.25 s later, the rest up.
## t715: Vesk stands by each crate in turn as it goes, and only the fillers within NEAR of him count for it: since o610 the far ones, which nobody
## but him can touch, are looked at less often. `--stuck498-break` (dev) keeps one filler from ever being looked at: the check must fail (exit code 1).
const NEAR := 10.0           # m (o610's own promise)
func _crates(L) -> void:
	var s497 = L.get_node("Stuck497")
	var mine: Array = []; var rest: Array = []; var cr := {}; var by := {}      # by: crate -> its fillers
	for e in s497._kept:
		var c := [e[1], e[3]].filter(func(o): return o is CR.Crate)
		if c.is_empty(): rest.append(e[0])
		else:
			mine.append(e[0])
			for o in c:
				cr[o.get_instance_id()] = o
				if not by.has(o.get_instance_id()): by[o.get_instance_id()] = []
				by[o.get_instance_id()].append(e[0])
	var up := func(a: Array) -> int: return a.filter(func(cs): return not cs.disabled).size()
	var was_down: int = rest.size() - int(up.call(rest))
	print("[s498] %d crates, fillers beside them %d up of %d, others %d up of %d" % [cr.size(), up.call(mine), mine.size(), up.call(rest), rest.size()])
	# who meets the filler layer: every mask that holds it, and rays down through each filler as enemies, shots and cameras cast them
	var S = load("res://scripts/level/snag320/snag320.gd"); var st: Array = [get_tree().root]; var who: Array = []; var other := 0
	while not st.is_empty():
		var n: Node = st.pop_back(); st.append_array(n.get_children())
		if n is CollisionObject3D:
			if n.collision_mask & S.SLOT_LAYER: who.append(n.name)
			if (n.collision_layer & S.SLOT_LAYER) and not n.has_meta("snag320"): other += 1
		elif (n is RayCast3D or n is ShapeCast3D or n is SpringArm3D) and n.collision_mask & S.SLOT_LAYER: who.append(n.name)
	var hits := [0, 0, 0]
	for e in s497._kept:
		var c := Vector3.ZERO; var pts: PackedVector3Array = e[0].shape.points
		for v in pts: c += v
		c = e[0].global_transform * (c / pts.size())
		var ms := [1, 0xFFFFF, S.SLOT_LAYER]
		for i in 3:
			var h := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 6, 0), c, ms[i]))
			if not h.is_empty() and (h.collider as Node).has_meta("snag320"): hits[i] += 1
	print("[s498] masks with the filler layer %s, others on it %d; rays that met a filler: world mask %d, all 20 game layers %d, filler layer %d of %d" % [who, other, hits[0], hits[1], hits[2], s497._kept.size()])
	# floor the fillers take from him: spots 0.1 m apart where his body fitted without them (rounding off a corner costs a few)
	var took: Array = []
	for e in s497._kept:
		var o: Vector3 = e[0].global_position; var bb := Rect2(0, 0, 0, 0); var n := 0
		for v in e[0].shape.points: bb = bb.expand(Vector2(v.x, v.z))
		bb = bb.grow(0.4)
		for i in floori(bb.size.x / 0.1) + 1:
			for j in floori(bb.size.y / 0.1) + 1:
				var at := o + Vector3(bb.position.x + i * 0.1, 0.0, bb.position.y + j * 0.1)
				mask = p.collision_mask
				if _fits(at): continue
				mask = p.collision_mask & ~S.SLOT_LAYER
				if _fits(at) and not _ray(at + Vector3(0, 0.5, 0), at - Vector3(0, 0.3, 0)).is_empty(): n += 1
		took.append([n * 0.01, _s(o)])
	mask = p.collision_mask
	took.sort_custom(func(a, b): return a[0] > b[0])
	print("[s498] floor taken, m2: total %.1f, most %s" % [took.reduce(func(t, e): return t + e[0], 0.0), took.slice(0, 12)])
	if args.has("--stuck498-break"): s497._kept = s497._kept.filter(func(e): return e[0] != mine[0])
	var late := {}; var near := {}      # fillers (one between two crates counts once)
	for id in cr:
		if not is_instance_valid(cr[id]): continue
		var at: Vector3 = cr[id].global_position
		_place(at + Vector3(0, 2.0, 0), 0.0)
		for i in 15: if not await _frame(): return
		cr[id].smash()              # (it is freed by the time we look)
		for i in 15: if not await _frame(): return
		for cs in by[id]:
			if cs.global_position.distance_to(at) > NEAR: continue
			near[cs] = true
			if not cs.disabled: late[cs] = _s(cs.global_position)
	var far: int = mine.filter(func(cs): return not cs.disabled and not late.has(cs)).size()
	var down: int = rest.size() - int(up.call(rest))
	var ok := late.is_empty() and not near.is_empty() and down == was_down
	print("[s498] %d crates smashed with him beside them; 0.25 s later %d of their %d fillers near him still up %s; further off still up %d; others down %d of %d: %s" % [cr.size(), late.size(), near.size(), late.values().slice(0, 5), far, down, rest.size(), "PASS" if ok else "FAIL"])
	get_tree().quit(0 if ok else 1)

## `--stuck498-drop=<file>` (lines x,y,z,height, one a gap; with --stuck496-tour=list): he is let go over each gap and 0.4 m to four sides of it,
## stick held toward the gap; where he comes to rest he hops with the stick to eight sides: TRAP = none of them gets him 0.8 m away
func _drops(file: String) -> void:
	var n := 0; var traps := 0
	for ln in FileAccess.get_file_as_string(file).split("\n", false):
		var v := ln.split_floats(","); var m := Vector3(v[0], v[1], v[2])
		for d in [Vector3.ZERO, Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)]:
			var at: Vector3 = m + d + Vector3(0, v[3] + 0.5, 0)
			if not _fits(at): continue
			n += 1; _place(at, 0.0)
			for i in 70:
				var dv := m - p.global_position; dv.y = 0.0
				if i > 5 and dv.length() > 0.05: _steer(dv, 0.0, true)
				if not await _frame(): return
			_release_all()
			for i in 10: if not await _frame(): return
			var rest := p.global_position
			if rest.distance_to(m) > 4.0: continue
			var free := false
			for k in 8:
				var dir := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))
				_hold("jump", true)
				for i in 50:
					_steer(dir, 0.0, true)
					if i == 20: _hold("jump", false)
					if not await _frame(): return
				if p.global_position.distance_to(rest) > 0.8: free = true; break
				_release_all(); for i in 25: if not await _frame(): return
			_release_all()
			if not free:
				traps += 1; print("[s498] TRAP over gap %s, rests at %s |%s" % [_s(m), _s(rest), _touch()])
	print("[s498] %d drops, traps %d" % [n, traps])

func _island(L, id: String) -> void:
	cells = {}; links = {}
	_hst = { stuck = 0, freed = 0, fell = 0, cells = 0, passed = 0, decks = 0 }
	var r: Rect2 = L.islands[id]
	var y0 := float(L.heights.get(id, 0.0))
	r = r.grow(4.0)
	for x in range(ceili(r.position.x), floori(r.end.x) + 1):
		if not await _frame(): return
		for z in range(ceili(r.position.y), floori(r.end.y) + 1):
			for f in _floors(x, z, y0 + 14.0, y0 - 3.0):
				if _fits(f): cells[Vector3i(x, roundi(f.y * 10.0), z)] = f
	var decks := _decks()
	print("[s496] %s %s: %d floor cells, decks %s" % [id, style, cells.size(), decks.map(func(d): return d.size())])
	var ts := _arg("--stuck496-secs"); var t_max := float(ts) if ts != "\u0000" else 600.0
	var tot := 0
	for d in decks: tot += d.size()
	for d in decks:
		if d.size() < 12: continue
		_hst.decks += 1
		await _tour(d, t_max * d.size() / tot)
	_release_all()
	print("[s496-sum] %s %s fix %s: decks %d, cells passed %d of %d, stuck %d (hopped out %d), fell %d" % [id, style, "off" if args.has("--no-stuck496") else "on",
		_hst.decks, _hst.passed, _hst.cells, _hst.stuck, _hst.freed, _hst.fell])

func _near(k: Vector3i) -> Array:
	var out: Array = []
	var a: Vector3 = cells[k]
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if dx == 0 and dz == 0: continue
			for dy in range(-5, 6):
				var n := Vector3i(k.x + dx, k.y + dy, k.z + dz)
				if cells.has(n) and _clear(a, cells[n], 0.5): out.append(n)
	return out

## his body slid from floor a to floor b, `lift` over them, touches nothing
func _clear(a: Vector3, b: Vector3, lift: float) -> bool:
	return not p.test_move(Transform3D(Basis(), a + Vector3(0, lift + 0.05, 0)), b - a)

var links := {}
func _decks() -> Array:
	for k in cells: links[k] = _near(k)
	var done := {}; var out: Array = []
	for k in cells:
		if done.has(k): continue
		var d: Array = []; var q: Array = [k]; done[k] = true
		while not q.is_empty():
			var c = q.pop_back(); d.append(c)
			for n in links[c]: if not done.has(n): done[n] = true; q.append(n)
		out.append(d)
	out.sort_custom(func(a, b): return a.size() > b.size())
	return out

func _path(from: Vector3i, to: Vector3i) -> Array:
	var prev := { from: from }; var q: Array = [from]; var i := 0
	while i < q.size() and not prev.has(to):
		for n in links[q[i]]: if not prev.has(n): prev[n] = q[i]; q.append(n)
		i += 1
	if not prev.has(to): return []
	var out: Array = [to]
	while out[-1] != from: out.append(prev[out[-1]])
	out.reverse()
	return out

func _cell_at(at: Vector3, deck: Dictionary) -> Variant:
	var best = null; var bd := 4.0
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for dy in range(-8, 9):
				var k := Vector3i(roundi(at.x) + dx, roundi(at.y * 10.0) + dy, roundi(at.z) + dz)
				if deck.has(k) and (cells[k] as Vector3).distance_to(at) < bd: bd = (cells[k] as Vector3).distance_to(at); best = k
	return best

## a straight run from where he is to floor b: floor all the way (a hole or a step over UP ends it), nothing over 0.5 m high in it
func _straight(a: Vector3, b: Vector3) -> bool:
	if not _clear(a, b, 0.5): return false
	var n := maxi(2, ceili(a.distance_to(b) / 0.5)); var y := a.y
	var side := (b - a).cross(Vector3.UP).normalized() * 0.35
	for i in range(1, n + 1):
		for s in [-1.0, 1.0]:
			var c: Vector3 = a.lerp(b, float(i) / n) + side * float(s)
			var h := _ray(Vector3(c.x, y + 0.7, c.z), Vector3(c.x, y - 0.7, c.z))
			if h.is_empty(): return false
			if s > 0.0: y = h.position.y
	return true

func _tour(d: Array, t_max: float) -> void:
	var deck := {}; var left := {}
	for k in d: deck[k] = true; left[k] = true
	_hst.cells += d.size()
	_place(cells[d[0]], 0.0)
	for i in 20: if not await _frame(): return
	var t := 0.0; var bad := {}
	while left.size() > d.size() * 0.05 and t < t_max:
		var here = _cell_at(p.global_position, deck)
		if here == null: _place(cells[left.keys()[0]], 0.0); await _frame(); here = _cell_at(p.global_position, deck)
		if here == null: left.erase(left.keys()[0]); continue
		var ks := left.keys()
		var goal: Vector3i = ks[rng.randi() % ks.size()]
		for i in 6:          # (mostly far ones: longer runs)
			var o: Vector3i = ks[rng.randi() % ks.size()]
			if (cells[o] as Vector3).distance_to(p.global_position) > (cells[goal] as Vector3).distance_to(p.global_position): goal = o
		var path := _path(here, goal)
		var i := 0; var st := 0.0; var mark := p.global_position; var mt := 0.0; var look := 0
		while i < path.size() and t < t_max:
			var pos := p.global_position
			for k in range(path.size() - 1, i, -1):
				if k - i > 12: continue
				if p.grounded and look % 6 == 0 and _straight(pos, cells[path[k]]): i = k; break
			look += 1
			var g: Vector3 = cells[path[i]]
			var dv := g - pos; dv.y = 0.0
			if dv.length() < 0.6:
				i += 1
				if i >= path.size(): break
				continue
			_steer(dv, st)
			if not await _frame(): return
			var dt := get_physics_process_delta_time()
			t += dt; st += dt; mt += dt
			var c = _cell_at(p.global_position, deck)
			if c != null:
				for dx in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						for dy in range(-3, 4): left.erase(Vector3i(c.x + dx, c.y + dy, c.z + dz))
			if p.global_position.distance_to(mark) > 0.5: mark = p.global_position; mt = 0.0
			if p.global_position.y < g.y - 2.5 and p.global_position.y < pos.y - 0.01 and not p.grounded:
				_hst.fell += 1
				print("[s496] FELL toward %s from about %s" % [_s(g), _s(mark)])
				_place(g, 0.0); break
			if mt > STUCK_S:
				var at := p.global_position; var tc := _touch()
				_hst.stuck += 1
				_hold("jump", true)
				for f in 60:
					_steer(g - p.global_position, 0.0, true)
					if f == 20: _hold("jump", false)
					if not await _frame(): return
				var free := p.global_position.distance_to(at) > 0.8
				if free: _hst.freed += 1
				print("[s496] STUCK at %s toward %s, hop out %s |%s" % [_s(at), _s(g), free, tc])
				bad[goal] = int(bad.get(goal, 0)) + 1
				if not free: _place(g, 0.0)
				if bad[goal] > 1: left.erase(goal)
				break
		left.erase(goal)
	_hst.passed += d.size() - left.size()
	for k in left: seen[k] = true

func _steer(dv: Vector3, st: float, plain := false) -> void:
	var h := atan2(dv.x, dv.z); var side := 0
	if not plain and dv.length() > 2.5:
		if style == "weave" and _edge_ok(h + deg_to_rad(35.0) * sin(st * 1.3)): h += deg_to_rad(35.0) * sin(st * 1.3)
		elif style == "hug": h = _hug(h)
	if style == "strafe" and not plain: side = 1 if fmod(st, 12.0) < 6.0 else -1
	Game.cam.yaw = h + PI / 2.0 * side
	_hold("move_forward", side == 0); _hold("move_right", side == 1); _hold("move_left", side == -1)
	if style == "run": _hold("dash", fmod(st, 2.5) > 2.42 and dv.length() > 5.0 and p.grounded)

func _edge_ok(h: float) -> bool:
	var a := p.global_position + Vector3(sin(h), 0, cos(h)) * 1.6
	return not _ray(a + Vector3(0, 0.6, 0), a - Vector3(0, 0.8, 0)).is_empty()

func _hug(h: float) -> float:
	var from := p.global_position + Vector3(0, 0.5, 0)
	var best := 3.0; var out := h
	for s in [-1.0, 1.0]:
		var hit := _ray(from, from + Vector3(sin(h + s * PI / 2.0), 0, cos(h + s * PI / 2.0)) * 3.0)
		if hit.is_empty() or (hit.normal as Vector3).y > 0.5: continue
		var dd := from.distance_to(hit.position)
		if dd < best: best = dd; out = h + s * deg_to_rad(15.0 if dd < 1.2 else 30.0)
	return out if _edge_ok(out) else h

func _map(spots: String) -> void:
	for sp in spots.split(";"):
		var v := sp.split_floats(","); var c := Vector3(v[0], v[1], v[2]); var n := roundi(v[3] / 0.2)
		print("[s496] map %s, x right, z down, X the middle" % _s(c))
		for j in range(-n, n + 1):
			var ln := ""
			for i in range(-n, n + 1):
				var at := c + Vector3(i * 0.2, 0, j * 0.2)
				if i == 0 and j == 0: ln += "X"; continue
				if _fits(at): ln += "." if not _ray(at + Vector3(0, 0.5, 0), at - Vector3(0, 0.6, 0)).is_empty() else " "
				else: ln += "o" if _fits(at + Vector3(0, 0.5, 0)) else "#"
			print("[s496] |%s|" % ln)
		var q := PhysicsShapeQueryParameters3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(v[3] * 2.0, 1.6, v[3] * 2.0)
		q.shape = bx; q.transform = Transform3D(Basis(), c + Vector3(0, 1.0, 0)); q.collision_mask = mask; q.exclude = [p.get_rid()]
		for h in p.get_world_3d().direct_space_state.intersect_shape(q, 32):
			var b: Node3D = h.collider; var o := ""
			for k in b.find_children("*", "CollisionShape3D", true, false):
				var sh: Shape3D = k.shape
				o += " %s%s at %s yaw %.2f" % [sh.get_class().trim_suffix("Shape3D"), " " + str(sh.size.snapped(Vector3.ONE * 0.01)) if sh is BoxShape3D else "", str(k.global_position.snapped(Vector3.ONE * 0.01)), k.global_rotation.y]
			print("[s496]   %s |%s" % [_nm(b), o.left(260)])

## (wedge350's test_move version calls a spot inside a solid free: a body that starts embedded is pushed out, not reported)
func _fits(at: Vector3) -> bool:
	var cs: CollisionShape3D = null
	for c in p.get_children(): if c is CollisionShape3D and not c.disabled: cs = c; break
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = cs.shape; q.collision_mask = mask; q.exclude = [p.get_rid()]
	q.transform = Transform3D(Basis(), at + Vector3(0, 0.05, 0)) * cs.transform
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
