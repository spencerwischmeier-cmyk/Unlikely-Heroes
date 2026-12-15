extends Node
## reach418 spot probe (`--reach418-probe=<tsv>`, with --no-title --no-bots --no-cutscenes --no-capture --no-audio-guard
## --save=<scratch> --reach418-routes=<dir of reach418_route.gd files>; `--reach418-only=id,id` for a few spots).
## Every placed find in level 1, one row each: washers and pages (Game.level.pickup_spots), secret caches, laid sprockets
## (DocksAnim / MastFX / TerraceLife / GardenLife). Level 1 lays no wrench (Gizmart) parts. Columns:
##   seen     from the recorded routes (story-auto and snag320's run / weave walks of every zone): AHEAD = on screen in the play
##            camera's view (16:9, a clear line from the lens, within 30 m, 20 m for a sprocket) for at least 0.5 s; TURN = never
##            in view but a clear line from Vesk's head within 20 m of the route (turn the camera and it is there); HIDDEN = neither
##   ahead_s  seconds on screen (sum over the route files), turn_s seconds with a clear line from the head
##   near     of 12 walk-ups from 5 m out, or from 10 m (the better ring) (camera 4 m behind, 2.5 m over his feet), how many have a clear line from the lens;
##            HIDDEN is flagged only when the route never shows it and 3 or fewer walk-ups do
##   graph    ping273's walk graph (walk, jump, drop, glide, rails, swing hooks) from the nearest route point: a way there or not
##   reach    the autopilot from the floor near it (run, double jump; up to 4 sides, then from under it): got / missed
##   exit     after the pick-up: back to the floor it set off from within 6 s (no fall)
##   void     bearings (of 12, 1 m and 2 m round the floor under it) with no floor in 20 m below (a fall)
##   fell     falls during the reach / exit
##   risk     the find is worth less than a fall costs (sprocket or cache) and the way to it falls or stands by a void
## Prints "[reach418]" rows, writes the tsv, quits. Collecting goes into the scratch save.
const VIEW_FR := 2          # route samples (0.25 s each) on screen to count as seen ahead
const RANGE := 30.0
const RANGE_SPR := 20.0
const TURN_R := 20.0

var out := ""
var only := {}
var rows: Array = []
var spots: Array = []
var route: Array = []       # [ppos, cpos, fwd, tan_h, tan_v]
var i := -1
var phase := ""
var pt := 0.0
var cur: Dictionary = {}
var res: Dictionary = {}
var col: Node
var _wait := 3.5
var falls := 0
var tries: Array = []
var stand := Vector3.ZERO
var jumped := 0
var _ex: Array[RID] = []

func _ready() -> void:
	process_physics_priority = -90
	var rdir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--reach418-probe="): out = a.substr(17)
		elif a.begins_with("--reach418-routes="): rdir = a.substr(18)
		elif a.begins_with("--reach418-only="): for s in a.substr(16).split(","): only[s] = true
	if rdir != "": _load_routes(rdir)
	Game.player_fell.connect(func(): falls += 1)

func _load_routes(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for fn in d.get_files():
		if not fn.ends_with(".tsv"): continue
		var f := FileAccess.open(dir.path_join(fn), FileAccess.READ)
		if f == null: continue
		f.get_line()
		while not f.eof_reached():
			var c := f.get_line().split("\t")
			if c.size() < 11: continue
			var fov := deg_to_rad(float(c[10]))
			var tv := tan(fov * 0.5)
			route.append([Vector3(float(c[1]), float(c[2]), float(c[3])), Vector3(float(c[4]), float(c[5]), float(c[6])),
				Vector3(float(c[7]), float(c[8]), float(c[9])).normalized(), tv * 16.0 / 9.0 * 0.92, tv * 0.92])

func _row(s: String) -> void:
	rows.append(s); print("[reach418] ", s)

func _rel() -> void:
	for a in ["move_forward", "jump", "hook", "move_left", "move_right", "dash", "move_back"]: Input.action_release(a)

func _physics_process(dt: float) -> void:
	if Game.player == null or Game.level == null: return
	_wait -= dt
	if _wait > 0.0: return
	if i < 0:
		_ex = [Game.player.get_rid()]
		col = Game.main.get_node_or_null("Collectibles")
		Game.complete("yard")
		var P273 := preload("res://scripts/level/ping273/ping273.gd")
		if P273.inst and P273.inst.has_method("bake_now"): P273.inst.call("bake_now")
		_list()
		_row("id\tkind\tx\ty\tz\tvalue\tseen\tahead_s\tturn_s\tgraph\treach\texit\tvoid1\tvoid2\tfell\tflags\tnear\tride\tnudge")
		print("[reach418] %d spots, %d route samples" % [spots.size(), route.size()])
		i = 0; _begin(); return
	pt += dt
	match phase:
		"reach1", "reach2": _drive()
		"exit": _drive_exit()
		"exit2": _drive_exit2()

# ---------------------------------------------------------------- the spot list
func _list() -> void:
	for s in Game.level.pickup_spots:
		if s.get("reward", false): continue
		spots.append({ id = s.id, kind = s.kind, pos = s.pos, value = 0 })
	var sec: Node = Game.level.find_child("Secrets", true, false)
	if sec == null:
		for c in Game.level.get_children(): if "caches" in c: sec = c; break
	if sec and "caches" in sec:
		for c in sec.caches: spots.append({ id = "sec_" + str(c.id), kind = "cache", pos = c.pos, value = 140, ref = c })
	for hn in ["DocksAnim", "MastFX", "TerraceLife", "GardenLife"]:
		var h: Node = Game.level.find_child(hn, true, false)
		if h == null or not ("sprockets" in h): continue
		var k := 0
		for s in h.sprockets:
			var n = s.get("node", s.get("n"))
			if n is Node3D and is_instance_valid(n):
				spots.append({ id = "%s_%s" % [hn, s.get("id", str(k))], kind = "sprocket", pos = (n as Node3D).global_position, value = int(s.get("value", 5 if hn == "TerraceLife" else 10)), ref = s, node = n, host = h })
			k += 1
	if not only.is_empty(): spots = spots.filter(func(s): return only.has(s.id) or only.keys().any(func(k): return String(k).ends_with("*") and String(s.id).begins_with(String(k).trim_suffix("*"))))

func _got() -> bool:
	match String(cur.kind):
		"washer", "page": return Game.is_collected(cur.kind, cur.id)
		"cache": return bool(cur.ref.get("open", false))
		_:
			var n = cur.get("node")
			return not is_instance_valid(n) or (n as Node).is_queued_for_deletion() or bool(cur.ref.get("taken", false))

## the other laid sprockets are lifted 1000 m out of the way while one is tested (so a run at one never takes another)
func _park(on: bool) -> void:
	for s in spots:
		if s.kind != "sprocket" or s == cur: continue
		if not is_instance_valid(s.get("node")): continue
		var r: Dictionary = s.ref
		if on and not r.has("_r418"): r._r418 = true; r.pos = (r.pos as Vector3) + Vector3(0, 1000, 0)
		elif not on and r.has("_r418"): r.erase("_r418"); r.pos = (r.pos as Vector3) - Vector3(0, 1000, 0)
		var h: Node = s.host
		if is_instance_valid(h) and "_spr_n" in h: h.set("_spr_n", -1)   # DocksAnim (phys303) keeps a box round its sprockets

func _item() -> void:
	if cur.kind != "washer" and cur.kind != "page": return
	for it in col.items:
		if it.id == cur.id and it.kind == cur.kind and is_instance_valid(it.node): return
	Game.data.collected.erase("%s:%s:%s" % [Game.data.level, cur.kind, cur.id])
	col.call("_spawn", cur.kind, cur.id, cur.pos)

func _begin() -> void:
	if i >= spots.size(): _done(); return
	cur = spots[i]
	res = { flags = [], note = "" }
	cur.glint = cur.has("node") and is_instance_valid(cur.node) and (cur.node as Node).has_node("Glint418")
	falls = 0
	_item()
	_park(true)
	if _got():
		res.reach = "taken already"; res.exit = "-"; _static(); _finish(); return
	_static()
	tries = _floors_near(cur.pos, 2.5, 6.0).slice(0, 4)
	_reach_start(1)

# ---------------------------------------------------------------- static checks: seen from the route, graph, void
func _static() -> void:
	var p: Vector3 = cur.pos
	var ss := Game.main.get_world_3d().direct_space_state
	var rng := RANGE_SPR if cur.kind == "sprocket" else RANGE
	var ahead := 0; var turn := 0
	var rays := 0
	for r in route:
		if ahead >= 40 and turn >= 40: break   # (10 s of each is plenty)
		var c: Vector3 = r[1]
		var v := p - c
		var dd := v.length()
		if dd < rng and dd > 0.5:
			var f: Vector3 = r[2]
			var z := v.dot(f)
			if z > 0.3:
				var rt := f.cross(Vector3.UP).normalized()
				var up := rt.cross(f)
				if ahead < 40 and absf(v.dot(rt) / z) < float(r[3]) and absf(v.dot(up) / z) < float(r[4]):
					rays += 1
					if _clear(ss, c, p): ahead += 1; continue
		var h: Vector3 = (r[0] as Vector3) + Vector3(0, 1.5, 0)
		if turn < 40 and h.distance_to(p) < TURN_R and rays < 6000:
			rays += 1
			if _clear(ss, h, p): turn += 1
	res.ahead_s = ahead * 0.25; res.turn_s = turn * 0.25
	res.seen = "AHEAD" if ahead >= VIEW_FR else ("TURN" if turn >= 2 else "HIDDEN")
	# near: walking up to it from 12 sides (floor 10 m out, the play camera 4 m behind and 2 m over Vesk, looking at it):
	# how many see it on screen through a clear line from the lens
	var near := 0
	for ring in [5.0, 10.0]:
		var nr := 0
		for k in 12:
			var a := TAU * k / 12.0
			var fp := Vector3(p.x + sin(a) * ring, p.y + 2.0, p.z + cos(a) * ring)
			var dq := PhysicsRayQueryParameters3D.create(fp, fp - Vector3(0, 8.0, 0)); dq.exclude = _ex; dq.collision_mask = 1
			var dh := ss.intersect_ray(dq)
			if dh.is_empty(): continue
			var vesk: Vector3 = (dh.position as Vector3) + Vector3(0, 1.5, 0)
			var dirh := Vector3(p.x - vesk.x, 0, p.z - vesk.z).normalized()
			var lens := vesk - dirh * 4.0 + Vector3(0, 1.0, 0)
			if _clear(ss, lens, p): nr += 1
		near = maxi(near, nr)
	res.near = near
	# the walk graph from the nearest route point
	res.graph = "-"
	var P273 := preload("res://scripts/level/ping273/ping273.gd")
	var g: Node = P273.inst
	if g and g.get("ready_") and not route.is_empty():
		var best: Vector3 = Vector3.INF; var bd := INF
		for r in route:
			var q: Vector3 = r[0]
			var d := Vector2(q.x - p.x, q.z - p.z).length() + absf(q.y - p.y) * 1.5
			if d < bd: bd = d; best = q
		var a: int = g.call("node_near", best, 3, 3.0, 2.0)
		var b: int = g.call("node_near", p, 2, 2.0, 3.0)
		if a < 0 or b < 0: res.graph = "no node (%s)" % ("route" if a < 0 else "spot")
		else:
			var path: PackedInt32Array = g.call("find_path", a, b, 60000, true)
			var partial: bool = g.get("partial")
			if path.size() >= 1 and not partial:
				var ln := 0.0
				for k in range(1, path.size()): ln += (g.call("_pos", path[k - 1]) as Vector3).distance_to(g.call("_pos", path[k]))
				res.graph = "yes %.0fm from %.0fm" % [ln, bd]
				var back: PackedInt32Array = g.call("find_path", b, a, 60000, true)
				if back.is_empty() or bool(g.get("partial")): res.graph += " NO WAY BACK"
			else:
				var lb: int = g.get("last_best")
				res.graph = "NO (stuck %.0fm short, from %.0fm)" % [(g.call("_pos", lb) as Vector3).distance_to(p) if lb >= 0 else -1.0, bd]
	# a grind rail / swing hook it hangs on (reached by riding it)
	var rd := INF
	for r in Game.level.get("rails"):
		var cv: Curve3D = r.curve
		var xf := Transform3D()
		if is_instance_valid(r.path): xf = (r.path as Node3D).global_transform
		var pts := cv.get_baked_points()
		for q in pts: rd = minf(rd, (xf * q).distance_to(p))
	var hd := INF
	for h in Game.level.get("hooks"): if is_instance_valid(h): hd = minf(hd, (h as Node3D).global_position.distance_to(p))
	res.ride = ("rail %.1fm" % rd) if rd < 2.5 else (("hook %.1fm" % hd) if hd < 6.0 else "-")
	var tl: Node = Game.level.find_child("TerraceLife", true, false)
	if tl and "fans" in tl:
		for f in tl.fans:
			for fp in [f.pos as Vector3, (tl as Node3D).to_global(f.pos)]:   # (stored in its own space or the world's)
				var dy: float = (tl as Node3D).to_global(f.pos).y - (f.pos as Vector3).y if fp != f.pos else 0.0
				if Vector2(p.x - fp.x, p.z - fp.z).length() < float(f.r) + 0.5 and p.y > fp.y - 0.5 and p.y < float(f.top) + dy + 1.0: res.ride = "updraft"
	# void round the floor under it
	var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, 30, 0)); rq.exclude = _ex
	var fh := ss.intersect_ray(rq)
	var fy: float = (fh.position as Vector3).y if not fh.is_empty() else p.y - 1.0
	res.floor = p.y - fy
	for rr in [1, 2]:
		var nv := 0
		for k in 12:
			var a := TAU * k / 12.0
			var c := Vector3(p.x + sin(a) * rr, fy + 0.6, p.z + cos(a) * rr)
			var q := PhysicsRayQueryParameters3D.create(c, c - Vector3(0, 20.6, 0)); q.exclude = _ex
			if ss.intersect_ray(q).is_empty(): nv += 1
		res["void%d" % rr] = nv

## the smallest move (0.5-1.5 m, same floor within 0.3 m, Vesk fits) that leaves no lethal drop within 1 m and fewest within 2 m
func _nudge() -> String:
	var p: Vector3 = cur.pos
	var fy: float = p.y - float(res.floor)
	var ss := Game.main.get_world_3d().direct_space_state
	var best := ""; var bs := INF
	for r in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 2.5]:
		for k in 16:
			var a := TAU * k / 16.0
			var c := Vector3(p.x + sin(a) * r, fy, p.z + cos(a) * r)
			var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c - Vector3(0, 1.0, 0)); q.exclude = _ex; q.collision_mask = 1
			var h := ss.intersect_ray(q)
			if h.is_empty() or absf((h.position as Vector3).y - fy) > 0.4 or (h.normal as Vector3).y < 0.8: continue
			var cap := CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.6
			var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = cap; sq.transform = Transform3D(Basis(), (h.position as Vector3) + Vector3(0, 0.95, 0)); sq.exclude = _ex; sq.collision_mask = 1
			if not ss.intersect_shape(sq, 1).is_empty(): continue
			var v1 := _voids(ss, h.position, 1.0); var v2 := _voids(ss, h.position, 2.0)
			if v1 > 0: continue
			var sc: float = v2 * 2.0 + float(r)
			if sc < bs: bs = sc; best = "%.2f,0,%.2f v2=%d" % [sin(a) * r, cos(a) * r, v2]
	return best if best != "" else "none"

func _voids(ss: PhysicsDirectSpaceState3D, f: Vector3, rr: float) -> int:
	var nv := 0
	for k in 12:
		var a := TAU * k / 12.0
		var c := Vector3(f.x + sin(a) * rr, f.y + 0.6, f.z + cos(a) * rr)
		var q := PhysicsRayQueryParameters3D.create(c, c - Vector3(0, 20.6, 0)); q.exclude = _ex
		if ss.intersect_ray(q).is_empty(): nv += 1
	return nv

func _clear(ss: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to); q.exclude = _ex; q.collision_mask = 1
	var h := ss.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).distance_to(to) < 0.6

# ---------------------------------------------------------------- reach: the autopilot (as finds247's)
func _floor_near(p: Vector3, rmin: float, rmax: float) -> Variant:
	var l := _floors_near(p, rmin, rmax)
	return null if l.is_empty() else l[0]

func _floors_near(p: Vector3, rmin: float, rmax: float) -> Array:
	var ss := Game.main.get_world_3d().direct_space_state
	var per := {}
	for ring in [rmin, (rmin + rmax) * 0.5, rmax]:
		for k in 12:
			var a := TAU * k / 12.0
			var c := p + Vector3(sin(a) * ring, 0, cos(a) * ring)
			var rq := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c - Vector3(0, 7.0, 0)); rq.exclude = _ex
			var h := ss.intersect_ray(rq)
			if h.is_empty() or (h.normal as Vector3).y < 0.8: continue
			var fy: float = (h.position as Vector3).y
			if fy > p.y + 0.2: continue
			var sh := CapsuleShape3D.new(); sh.radius = 0.4; sh.height = 1.6
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis(), h.position + Vector3(0, 0.95, 0)); q.exclude = _ex
			if not ss.intersect_shape(q, 1).is_empty(): continue
			var score: float = (p.y - fy) * 2.0 + float(ring)
			if not per.has(k) or score < per[k][0]: per[k] = [score, h.position + Vector3(0, 0.1, 0)]
	var l: Array = per.values()
	l.sort_custom(func(a, b): return a[0] < b[0])
	return l.map(func(e): return e[1])

func _place(at: Vector3, look: Vector3) -> void:
	var p: CharacterBody3D = Game.player
	p.set("riding", false); p.set("swing_hook", null)
	p.global_position = at; p.velocity = Vector3.ZERO; p.set("respawn_pos", at)
	var d := Vector2(look.x - at.x, look.z - at.z)
	var yaw := atan2(d.x, d.y) if d.length() > 0.1 else 0.0
	p.set("face_yaw", yaw); Game.cam.set("yaw", yaw)

func _reach_start(n: int) -> void:
	_rel()
	var s = _floor_near(cur.pos, 0.0, 1.2) if n == 2 else (tries.pop_front() if not tries.is_empty() else null)
	if s == null:
		res["reach%d" % n] = "no floor"
		if n == 1: _reach_start(2)
		else: _after_reach()
		return
	stand = s
	_place(stand, cur.pos)
	phase = "reach%d" % n; pt = 0.0; jumped = 0

func _jumper(goal: Vector3) -> void:
	var p: CharacterBody3D = Game.player
	var d := Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z)
	Game.cam.set("yaw", atan2(d.x, d.y) if d.length() > 0.3 else float(Game.cam.get("yaw")))
	if d.length() > 0.5: Input.action_press("move_forward")
	else: Input.action_release("move_forward")
	var high: float = goal.y - p.global_position.y
	var jt := float(get_meta("jt", 0.0))
	if high > 0.9 and d.length() < 3.0 and jumped == 0 and p.get("grounded"): Input.action_press("jump"); jumped = 1; set_meta("jt", pt)
	elif jumped == 1 and pt - jt > 0.26: Input.action_release("jump"); jumped = 2; set_meta("jt", pt)
	elif jumped == 2 and pt - jt > 0.08 and high > 0.6: Input.action_press("jump"); jumped = 3; set_meta("jt", pt)
	elif jumped == 3 and pt - jt > 0.15: Input.action_release("jump"); jumped = 4
	elif jumped == 4 and p.get("grounded") and pt - jt > 0.6 and high > 0.9: jumped = 0   # landed short: try again

func _drive() -> void:
	var n := 1 if phase == "reach1" else 2
	var got := _got()
	if got or pt > 3.5:
		_rel()
		res["reach%d" % n] = "got" if got else "missed (closest %.1f m)" % Game.player.global_position.distance_to(cur.pos)
		if got: _exit_start(); return
		if n == 1 and not tries.is_empty(): _reach_start(1)
		elif n == 1: _reach_start(2)
		else: _after_reach()
		return
	_jumper(cur.pos)

var exit_from := Vector3.ZERO
func _exit_start() -> void:
	res.reach_falls = falls
	exit_from = Game.player.global_position
	phase = "exit"; pt = 0.0; jumped = 0; over = 1.2 if float(res.get("floor", 9.0)) < 2.0 else 0.0   # first carry on onto where the find was (a player overruns it; not one hung over a gap), then back

var over := 0.0

func _drive_exit() -> void:
	var p: CharacterBody3D = Game.player
	var at := p.global_position
	if over > 0.0:
		over -= get_physics_process_delta_time()
		_jumper(Vector3(cur.pos.x, at.y, cur.pos.z))
		if over <= 0.0: _rel(); pt = 0.0; jumped = 0; exit_from = at
		return
	var dh := Vector2(stand.x - at.x, stand.z - at.z).length()
	if (dh < 1.3 and absf(stand.y - at.y) < 1.0 and p.get("grounded")) or falls > int(res.get("reach_falls", 0)) or pt > 6.0:
		_rel()
		if falls > int(res.get("reach_falls", 0)): res.exit = "FELL"
		elif pt > 6.0:
			res.exit = "STUCK (%.1f m from where he set off, %.1f m from the find)" % [dh, at.distance_to(exit_from)]
			if _exit2_start(): return
		else: res.exit = "ok %.1fs" % pt
		_after_reach(); return
	_jumper(stand)

## straight back failed: follow the walk graph's way from here to the nearest route point (as a player who looks round would)
var wps: Array = []
var wpi := 0
func _exit2_start() -> bool:
	var g: Node = preload("res://scripts/level/ping273/ping273.gd").inst
	if g == null or not g.get("ready_") or route.is_empty(): return false
	var at: Vector3 = Game.player.global_position
	var best := Vector3.INF; var bd := INF
	for r in route:
		var q: Vector3 = r[0]
		var d := q.distance_to(at)
		if d < bd: bd = d; best = q
	var a: int = g.call("node_near", at, 3, 2.0, 2.0)
	var b: int = g.call("node_near", best, 3, 3.0, 2.0)
	if a < 0 or b < 0: return false
	var path: PackedInt32Array = g.call("find_path", a, b, 60000, true)
	if path.is_empty() or bool(g.get("partial")): res.exit += ", no way back in the graph"; return false
	wps.clear()
	for k in range(0, path.size(), 3): wps.append(g.call("_pos", path[k]))
	wps.append(g.call("_pos", path[path.size() - 1]))
	wpi = 0; phase = "exit2"; pt = 0.0; jumped = 0
	return true

func _drive_exit2() -> void:
	var p: CharacterBody3D = Game.player
	var at := p.global_position
	if falls > int(res.get("reach_falls", 0)) or pt > 25.0:
		_rel(); res.exit = ("FELL" if falls > int(res.get("reach_falls", 0)) else res.exit + ", graph way back not walked in 25 s"); _after_reach(); return
	var w: Vector3 = wps[wpi]
	if Vector2(w.x - at.x, w.z - at.z).length() < 1.2 and absf(w.y - at.y) < 1.6:
		wpi += 1; jumped = 0
		if wpi >= wps.size(): _rel(); res.exit = "ok by the graph's way back %.1fs" % pt; _after_reach(); return
		w = wps[wpi]
	_jumper(w)

func _after_reach() -> void:
	var r1 := String(res.get("reach1", "-")); var r2 := String(res.get("reach2", "-"))
	res.reach = "got" if (r1 == "got" or r2 == "got") else "%s / %s" % [r1, r2]
	if not res.has("exit"): res.exit = "-"
	_finish()

func _finish() -> void:
	_park(false)
	var fl: Array = res.flags
	if not String(res.reach).begins_with("got") and String(res.reach) != "taken already": fl.append("REACH")
	if String(res.exit).begins_with("STUCK") and String(res.ride) != "-": res.exit = "carried on (%s): %s" % [res.ride, res.exit]   # a rail / updraft took him on
	if String(res.exit).begins_with("FELL") or String(res.exit).begins_with("STUCK"): fl.append("EXIT")
	if String(res.seen) == "HIDDEN" and int(res.near) <= 3:
		fl.append("HIDDEN+GLINT" if cur.get("glint", false) else "HIDDEN")
	var cheap: bool = cur.kind == "sprocket"
	var ride := String(res.ride) != "-"
	if ride and fl.has("REACH"): fl.erase("REACH"); fl.append("RIDE")   # on a rail / under a hook: had by riding it (ping273's graph)
	if cheap and int(res.void1) >= 4 and not String(res.ride).begins_with("rail") and String(res.ride) != "updraft":
		fl.append("RISK")
		res.nudge = _nudge()
	if falls > 0: fl.append("FELL%d" % falls)
	var p: Vector3 = cur.pos
	_row("%s\t%s\t%.1f\t%.1f\t%.1f\t%d\t%s\t%.1f\t%.1f\t%s\t%s\t%s\t%d\t%d\t%d\t%s\t%s\t%s\t%s" % [cur.id, cur.kind, p.x, p.y, p.z, cur.value, res.seen,
		res.ahead_s, res.turn_s, res.graph, res.reach, res.exit, res.void1, res.void2, falls, ",".join(fl) if not fl.is_empty() else "OK", res.near, res.ride, res.get("nudge", "")])
	phase = ""
	i += 1
	_begin.call_deferred()

func _done() -> void:
	var bad := rows.filter(func(r): return not String(r).contains("\tOK\t")).size() - 1
	print("[reach418] summary: %d of %d spots flagged" % [bad, spots.size()])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()
