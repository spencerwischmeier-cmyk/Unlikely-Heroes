extends Node
## finds247 probe (`--finds247-probe[=out]`, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>): every washer and
## page in Game.level.pickup_spots (side-job reward washers are handed out, never placed: listed only), one row each:
##   clip      a 0.35 m sphere at the find overlaps collision (inside a wall / prop); which bodies
##   guard     the bodies it overlaps (0.9 m) include an edge / fall guard (late197, *guard*, invisible walls)
##   inside    it sits inside the bounds of a drawn prop (mesh AABB, props of 0.3-12 m): seen only when the camera hides it
##   floor     metres from the find down to the floor under it (a find in the air is fine only on a ride / glide line)
##   sight     of 8 views (6 m out, 2.5 m up, all round) how many see it (rays against collision)
##   clutter   drawn props within 1.5 m (busy dressing swallows the glint)
##   reach     the autopilot from the floor near it (run at it, double jump when close; then from straight under it): got it or not;
##             finds the traversal test collects on its own routes count as "route" (c[7] keys of traversal cases)
##   ping      with only this find left (finds499: also of roam495's side jobs and one-off finds, which a Ping leads to as well), a Ping
##             30-40 m away in the open: trail dots laid, dots over a void, last dot to the find
## Prints "[finds247]" rows and a summary, writes them to out, quits. Collecting during the probe goes into the scratch save.
const VIEW_N := 8

var out := ""
var rows: Array = []
var spots: Array = []
var i := -1
var phase := ""
var pt := 0.0
var cur: Dictionary = {}
var res: Dictionary = {}
var route_keys := {}
var col: Node
var ping: Node
var _wait := 2.0
var _meshes: Array = []

func _shape_size(co: CollisionObject3D, idx: int) -> Vector3:
	var owner_id := co.shape_find_owner(idx)
	if owner_id < 0: return Vector3.ZERO
	var shp := co.shape_owner_get_shape(owner_id, 0)
	var sc := (co.shape_owner_get_owner(owner_id) as Node3D).global_transform.basis.get_scale() if co.shape_owner_get_owner(owner_id) is Node3D else Vector3.ONE
	if shp is BoxShape3D: return (shp as BoxShape3D).size * sc
	if shp is CylinderShape3D: return Vector3((shp as CylinderShape3D).radius * 2, (shp as CylinderShape3D).height, (shp as CylinderShape3D).radius * 2) * sc
	if shp is CapsuleShape3D: return Vector3((shp as CapsuleShape3D).radius * 2, (shp as CapsuleShape3D).height, (shp as CapsuleShape3D).radius * 2) * sc
	if shp is SphereShape3D: return Vector3.ONE * (shp as SphereShape3D).radius * 2 * sc
	return Vector3.ZERO

func _ready() -> void:
	process_physics_priority = -90
	for a in OS.get_cmdline_user_args(): if a.begins_with("--finds247-probe="): out = a.substr(17)
	var moves := { dj = [], dj_short = [], glide = [], sj = [], hooks2 = [], run = [], vault = [] }
	for f in preload("res://scripts/level/areas.gd").files():
		var sc: Script = load(f)
		if sc.has_method("traversal_cases"):
			var cs: Dictionary = sc.traversal_cases(moves)
			for k in cs:
				var c: Array = cs[k]
				if c.size() > 7: for key in c[7]: route_keys[String(key)] = k

func _row(s: String) -> void:
	rows.append(s); print("[finds247] ", s)

func _rel() -> void:
	for a in ["move_forward", "jump", "hook", "move_left", "move_right", "dash", "move_back"]: Input.action_release(a)

func _physics_process(dt: float) -> void:
	if Game.player == null or Game.level == null: return
	_wait -= dt
	if _wait > 0.0: return
	if i < 0:
		col = Game.main.get_node_or_null("Collectibles"); ping = Game.main.get_node_or_null("DodgerPing")
		Game.complete("yard")   # the Ping's free-roam trail (roam245) is what leads to a find: put the scratch save past the level
		for s in Game.level.pickup_spots: spots.append(s)
		_row("%d pickup spots (washers %d, pages %d, side-job rewards %d)" % [spots.size(), spots.filter(func(s): return s.kind == "washer").size(),
			spots.filter(func(s): return s.kind == "page").size(), spots.filter(func(s): return s.get("reward", false)).size()])
		i = 0; _begin(); return
	pt += dt
	match phase:
		"reach1", "reach2": _drive(dt)
		"ping": if pt > 0.3: _ping_read()
		"pen": if pt > 1.2: _reach_start(1)

func _begin() -> void:
	while i < spots.size() and spots[i].get("reward", false):
		_row("%-12s %-6s side-job reward: handed out, never placed" % [spots[i].id, spots[i].kind]); i += 1
	if i >= spots.size(): _done(); return
	cur = spots[i]; res = { id = cur.id, kind = cur.kind, pos = cur.pos }
	_item()   # make sure there is a node to pick up (locked ones are not placed)
	_static_checks()
	tries = _floors_near(cur.pos, 2.5, 6.0).slice(0, 4)   # the autopilot tries up to 4 sides
	if cur.id == "yard_w2":   # in the last holding-pen cage: its door lifts when the pen is released (the lever), so release it first
		var yl := Game.level.find_child("YardLife", true, false)
		if yl and yl.has_method("release_pen"):
			yl.call("release_pen"); res.note = "pen released first, run in through the door"
			var best: Dictionary = {}
			for c in yl.get("pen_cages"):
				if best.is_empty() or (c.node as Node3D).global_position.distance_to(cur.pos) < (best.node as Node3D).global_position.distance_to(cur.pos): best = c
			if not best.is_empty():
				var dp: Vector3 = (best.door as Node3D).global_position
				var outv: Vector3 = (best.node as Node3D).global_basis.z.normalized()
				tries = [Vector3(dp.x, 0.1, dp.z) + outv * 3.0]
			phase = "pen"; pt = 0.0; return
	_reach_start(1)

func _item() -> Dictionary:
	for it in col.items:
		if it.id == cur.id and it.kind == cur.kind and is_instance_valid(it.node): return it
	Game.data.collected.erase("%s:%s:%s" % [Game.data.level, cur.kind, cur.id])
	col.call("_spawn", cur.kind, cur.id, cur.pos)
	return col.items[col.items.size() - 1]

func _static_checks() -> void:
	var p: Vector3 = cur.pos
	var ss := Game.main.get_world_3d().direct_space_state
	var sh := SphereShape3D.new(); sh.radius = 0.35
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis(), p); q.collision_mask = 0xFFFFFFFF
	q.exclude = [Game.player.get_rid()]
	var hits := ss.intersect_shape(q, 8)
	var names := []
	for h in hits: if h.collider is Node and not (h.collider is Area3D): names.append(String((h.collider as Node).name))
	res.clip = names
	sh.radius = 0.9; q.shape = sh
	var gu := []
	for h in ss.intersect_shape(q, 16):
		var n: Node = h.collider
		if n is Area3D or not (n is CollisionObject3D): continue
		var nm := String(n.name)
		var drawn := n.find_children("*", "MeshInstance3D", true, false).size() > 0 or (n.get_parent() is MeshInstance3D)
		var ext := _shape_size(n as CollisionObject3D, int(h.shape))
		# an edge / fall guard: named so, or an undrawn thin wall (an invisible wall the player bumps into)
		var thin := ext != Vector3.ZERO and minf(ext.x, ext.z) < 0.5 and maxf(ext.x, ext.z) >= 1.0 and ext.y >= 0.8
		if nm.contains("Late197") or nm.to_lower().contains("guard") or nm.to_lower().contains("edge") or (not drawn and thin):
			gu.append("%s %.1fx%.1fx%.1f" % [nm, ext.x, ext.y, ext.z])
	res.guard = gu
	# floor under it
	var rq := PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 40, 0)); rq.exclude = [Game.player.get_rid()]
	var fh := ss.intersect_ray(rq)
	res.floor = (p.y - (fh.position as Vector3).y) if not fh.is_empty() else 99.0
	# sightlines
	var seen := 0
	for k in VIEW_N:
		var a := TAU * k / VIEW_N
		var e := p + Vector3(sin(a) * 6.0, 2.5, cos(a) * 6.0)
		var lq := PhysicsRayQueryParameters3D.create(e, p); lq.exclude = [Game.player.get_rid()]
		var lh := ss.intersect_ray(lq)
		if lh.is_empty() or (lh.position as Vector3).distance_to(p) < 0.5: seen += 1
	res.sight = seen
	# from the floor near it at eye height (1.6 m), 5 m and 14 m out: what a player walking by sees
	var fy := p.y - float(res.floor) if float(res.floor) < 90.0 else p.y
	for rr in [5.0, 14.0]:
		var sn := 0
		for k in VIEW_N:
			var a := TAU * (k + 0.5) / VIEW_N
			var e := Vector3(p.x + sin(a) * rr, fy + 1.6, p.z + cos(a) * rr)
			var lq := PhysicsRayQueryParameters3D.create(e, p); lq.exclude = [Game.player.get_rid()]
			var lh := ss.intersect_ray(lq)
			if lh.is_empty() or (lh.position as Vector3).distance_to(p) < 0.5: sn += 1
		res["eye%d" % int(rr)] = sn
	# inside / clutter: drawn props near it
	var inside := []
	var clutter := 0
	var roots := []
	for it in col.items: if is_instance_valid(it.node): roots.append(it.node)
	if _meshes.is_empty(): _meshes = Game.level.find_children("*", "MeshInstance3D", true, false)
	for mi in _meshes:
		if not is_instance_valid(mi): continue
		var m := mi as MeshInstance3D
		if not m.is_visible_in_tree() or m.mesh == null or m.layers == 0: continue
		if roots.any(func(r): return (r as Node).is_ancestor_of(m)): continue
		var bb := m.global_transform * m.get_aabb()
		var big := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		if big > 12.0 or big < 0.3: continue
		if bb.grow(1.5).has_point(p): clutter += 1
		var shr := Vector3(minf(0.1, bb.size.x * 0.5), minf(0.1, bb.size.y * 0.5), minf(0.1, bb.size.z * 0.5))   # pop493: thin boxes shrink to a plane, not a negative size (57,965 errors in health493)
		if AABB(bb.position + shr, bb.size - shr * 2.0).has_point(p): inside.append("%s/%s %.1fx%.1fx%.1f" % [m.get_parent().name, m.name, bb.size.x, bb.size.y, bb.size.z])
	res.inside = inside; res.clutter = clutter

# ---------------------------------------------------------------- reach: the autopilot
var stand := Vector3.ZERO
var jumped := 0
func _floor_near(p: Vector3, rmin: float, rmax: float) -> Variant:
	var l := _floors_near(p, rmin, rmax)
	return null if l.is_empty() else l[0]

## floor spots round p (12 bearings, 3 rings), best (lowest climb, nearest) first, at most one per bearing
func _floors_near(p: Vector3, rmin: float, rmax: float) -> Array:
	var ss := Game.main.get_world_3d().direct_space_state
	var per := {}
	for ring in [rmin, (rmin + rmax) * 0.5, rmax]:
		for k in 12:
			var a := TAU * k / 12.0
			var c := p + Vector3(sin(a) * ring, 0, cos(a) * ring)
			var rq := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c - Vector3(0, 7.0, 0)); rq.exclude = [Game.player.get_rid()]
			var h := ss.intersect_ray(rq)
			if h.is_empty() or (h.normal as Vector3).y < 0.8: continue
			var fy: float = (h.position as Vector3).y
			if fy > p.y + 0.2: continue
			# room to stand
			var sh := CapsuleShape3D.new(); sh.radius = 0.4; sh.height = 1.6
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis(), h.position + Vector3(0, 0.95, 0)); q.exclude = [Game.player.get_rid()]
			if not ss.intersect_shape(q, 1).is_empty(): continue
			var score: float = (p.y - fy) * 2.0 + float(ring)
			if not per.has(k) or score < per[k][0]: per[k] = [score, h.position + Vector3(0, 0.1, 0)]
	var l: Array = per.values()
	l.sort_custom(func(a, b): return a[0] < b[0])
	return l.map(func(e): return e[1])

var tries: Array = []
func _reach_start(n: int) -> void:
	_rel()
	var s = _floor_near(cur.pos, 0.0, 1.2) if n == 2 else (tries.pop_front() if not tries.is_empty() else null)
	if s == null:
		res["reach%d" % n] = "no floor"
		if n == 1: _reach_start(2)
		else: _after_reach()
		return
	stand = s
	var p: CharacterBody3D = Game.player
	p.riding = false; p.swing_hook = null
	p.global_position = stand; p.velocity = Vector3.ZERO; p.respawn_pos = stand
	var d := Vector2(cur.pos.x - stand.x, cur.pos.z - stand.z)
	var yaw := atan2(d.x, d.y) if d.length() > 0.1 else 0.0
	p.face_yaw = yaw; Game.cam.yaw = yaw
	phase = "reach%d" % n; pt = 0.0; jumped = 0

func _drive(_dt: float) -> void:
	var p: CharacterBody3D = Game.player
	var got := Game.is_collected(cur.kind, cur.id)
	var n := 1 if phase == "reach1" else 2
	if got or pt > 3.2:
		_rel()
		res["reach%d" % n] = "got" if got else "missed (closest %.1f m)" % p.global_position.distance_to(cur.pos)
		if got or n == 2: _after_reach()
		elif not tries.is_empty(): _reach_start(1)
		else: _reach_start(2)
		return
	var d := Vector2(cur.pos.x - p.global_position.x, cur.pos.z - p.global_position.z)
	Game.cam.yaw = atan2(d.x, d.y) if d.length() > 0.3 else Game.cam.yaw
	if d.length() > 0.5: Input.action_press("move_forward")
	else: Input.action_release("move_forward")
	var high: float = cur.pos.y - p.global_position.y
	if high > 0.9 and d.length() < 3.0 and jumped == 0 and p.get("grounded"): Input.action_press("jump"); jumped = 1; pt = maxf(pt, 0.0); set_meta("jt", pt)
	elif jumped == 1 and pt - float(get_meta("jt", 0.0)) > 0.26: Input.action_release("jump"); jumped = 2; set_meta("jt", pt)
	elif jumped == 2 and pt - float(get_meta("jt", 0.0)) > 0.08 and high > 0.6: Input.action_press("jump"); jumped = 3; set_meta("jt", pt)
	elif jumped == 3 and pt - float(get_meta("jt", 0.0)) > 0.15: Input.action_release("jump"); jumped = 4

func _after_reach() -> void:
	var key := "%s:%s" % [cur.kind, cur.id]
	res.route = route_keys.get(key, "")
	# ping: only this find left, a Ping from the open ground 30-40 m away
	var it := _item()
	for o in col.items: if is_instance_valid(o.node): (o.node as Node3D).visible = (o == it)
	var s = _floor_near(cur.pos, 32.0, 40.0)
	if s == null or ping == null or not ping.has_method("_lay_trail"):
		res.ping = "no open spot 32-40 m away" if s == null else "-"; _next(); return
	Game.player.global_position = s; Game.player.velocity = Vector3.ZERO
	ping_from = s
	_others(true)
	phase = "ping"; pt = 0.0

## finds499: everything else a free-roam Ping would lead to counts as done while this find is pinged, and is put back after
var _held := {}
func _others(on: bool) -> void:
	if not on:
		Game.data.collected = _held.collected; Game.data.side_jobs = _held.jobs; _held = {}
		return
	_held = { collected = Game.data.collected, jobs = Game.data.get("side_jobs", {}) }
	var c: Dictionary = (Game.data.collected as Dictionary).duplicate()
	for s in spots: if s.id != cur.id: c["%s:%s:%s" % [Game.data.level, s.kind, s.id]] = true
	for a in preload("res://scripts/systems/menus.gd").FIND_AREAS: for k in (a.keys as Array) + (a.get("more", []) as Array): c[k] = true
	c.erase("%s:%s:%s" % [Game.data.level, cur.kind, cur.id])
	Game.data.collected = c
	var j: Dictionary = (_held.jobs as Dictionary).duplicate(true)
	for r in preload("res://scripts/systems/side_jobs.gd").active(): j[r.id] = { done = true, gold = true }
	Game.data.side_jobs = j

var ping_from := Vector3.ZERO
var ping_wait := 0
func _ping_read() -> void:
	var from: Vector3 = ping_from
	var ok: bool = ping.call("_lay_trail", from)
	if ok and not (ping.get("pend") as Dictionary).is_empty():   # ping273: the route comes from a worker thread
		pt = 0.0; ping_wait += 1
		if ping_wait < 200: phase = "ping"; return
	ping_wait = 0
	var dots: Array = (ping.get("trail") as Array).filter(func(m): return is_instance_valid(m) and m.visible)
	var void_n := 0
	var ss := Game.main.get_world_3d().direct_space_state
	for m in dots:
		var mp: Vector3 = (m as Node3D).global_position
		var rq := PhysicsRayQueryParameters3D.create(mp + Vector3(0, 0.2, 0), mp - Vector3(0, 3.0, 0)); rq.exclude = [Game.player.get_rid()]
		if ss.intersect_ray(rq).is_empty(): void_n += 1
	var last := INF
	if not dots.is_empty():
		var lp: Vector3 = (dots[dots.size() - 1] as Node3D).global_position
		last = Vector2(lp.x - cur.pos.x, lp.z - cur.pos.z).length()
	res.ping = "trail %s, %d dots, %d over a void, last dot %.0f m short, %.0f m up" % ["yes" if ok else "NO", dots.size(), void_n, last, cur.pos.y - from.y] if ok else "NO trail (from %.0f m)" % from.distance_to(cur.pos)
	for o in col.items: if is_instance_valid(o.node): (o.node as Node3D).visible = true
	_others(false)
	_next()

func _next() -> void:
	var issues := []
	if not (res.clip as Array).is_empty(): issues.append("CLIP " + ",".join(res.clip))
	if not (res.guard as Array).is_empty(): issues.append("GUARD " + ",".join(res.guard))
	if not (res.inside as Array).is_empty(): issues.append("INSIDE " + ",".join((res.inside as Array).slice(0, 3)))
	if int(res.sight) <= 2 and int(res.eye5) <= 2: issues.append("SIGHT %d/8 above, %d/8 eye" % [res.sight, res.eye5])
	if int(res.eye14) == 0 and int(res.sight) <= 4: issues.append("FAR 0/8")
	if int(res.clutter) >= 12: issues.append("CLUTTER %d" % res.clutter)
	var reached: bool = String(res.get("reach1", "")) == "got" or String(res.get("reach2", "")) == "got"
	if not reached and String(res.route) == "": issues.append("REACH?")
	if String(res.get("ping", "")).begins_with("NO"): issues.append("PING")
	var lk := " lock " + String(cur.lock) if cur.has("lock") else ""
	_row("%-12s %-6s %s%s | floor %.1f m | sight %d/8 eye %d/8 far %d/8 | clutter %d | reach: %s / %s%s | ping: %s | %s" % [cur.id, cur.kind,
		(cur.pos as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), lk, res.floor, res.sight, res.eye5, res.eye14, res.clutter, res.get("reach1", "-"), res.get("reach2", "-"),
		(" | route " + String(res.route)) if String(res.route) != "" else "", res.get("ping", "-"), ("OK" if issues.is_empty() else "ISSUES: " + "; ".join(issues)) + ((" (" + String(res.note) + ")") if res.has("note") else "")])
	i += 1
	phase = ""
	if i >= spots.size(): _done(); return
	_begin()

func _done() -> void:
	var bad := rows.filter(func(r): return String(r).contains("ISSUES")).size()
	_row("summary: %d finds with issues" % bad)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()
