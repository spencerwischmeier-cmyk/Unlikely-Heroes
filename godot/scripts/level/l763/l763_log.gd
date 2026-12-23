extends Node
## l763 logger (`--l763-log=<out.tsv>`): townsfolk in free roam, on a finished save (roam495_probe.gd `--roam495-make`, use a
## copy): `--auto-continue --no-cutscenes --save=X --l763-log=out.tsv [--l763-areas=plaza,docks] [--l763-secs=50]`, or live after a
## boss kill. Vesk stands at two spots by people in each area for `secs`; everyone with a skeleton within NEAR m is watched:
##   FROZEN   shown, the clip's time stood still for 1.5 s
##   GLIDE    travelled over 0.4 m/s for 0.6 s in a clip without steps
##   MARCH    a clip with steps, but under 0.15 m covered in 1.5 s
##   JITTER   over 1 m of way in 3 s for under 0.3 m gained, or over 400 degrees of turning for under 60
##   GESTURE  one canned gesture (hop, wave, shout, cower) for over 6 s on end
##   REPEAT   the same gesture begun 5 times in 20 s
##   PACE     six stops in a row at the same two spots within 100 s
##   NOPATH   a crowd person in state "walk" that gained under 0.3 m in 4 s
## l795, during the panic: `--l763-panic` (a new game: `--no-title --no-cutscenes --no-bots`) stands in each area before anything is
## freed; `--l763-fight` (`--enemy-test=zone --story-from=<area> --et-bot --et-god`) watches the fight in that area. Both add:
##   RUNSPOT  a crowd person in state "walk" with a path, in a clip with steps, under 0.3 m from where they were 1 s ago
##   WALL     moving, on a cell the walk grid calls blocked, for over 0.5 s (queue slots left out)
##   THROUGH  two crowd people on the move within 0.35 m of each other for over 0.4 s
##   BOT      within 0.9 m of a live bot for over 0.3 s
## l1006, always on:
##   PAIR     within 0.4 m of another shown person for over 2 s (`with` names the other)
##   SOLID    standing still for over 2 s with the middle of the body (0.15 m round, 0.7-1.2 m up) inside a solid
##   AIR      standing still for over 2 s with nothing solid or drawn floor within 0.35 m under the feet
## One row per spell: time, area, kind, how long, who (system, species, id), place, distance, on screen, what they were doing.
const NEAR := 45.0
const P245 := preload("res://scripts/level/roam245/roam245_probe.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
const STEPS := ["run", "walk", "sneak", "gait"]
const GEST := ["hop", "wave", "shout", "cower"]
var out := ""
var areas: Array = ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard"]
var secs := 50.0
var t := 0.0
var f: FileAccess
var who := {}          # AnimationPlayer instance id -> record
var crowd: Node = null
var by_node := {}      # node instance id -> crowd person
var area := ""
var settle := 0.0
var spots: Array = []       # l827
var spot_t := 0.0
var goals := OS.get_cmdline_user_args().has("--l763-goals")      # l915: every stop, and what they went there for
var watched := {}      # area -> person seconds
var counts := {}       # area:kind -> [spells, seconds]
var scan_t := 0.0
var panic := false     # --l763-panic
var fight := false     # --l763-fight
var over := false      # ... and it ended

func _ready() -> void:
	process_priority = 90000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--l763-log="): out = a.substr(11)
		if a.begins_with("--l763-areas="): areas = Array(a.substr(13).split(","))
		if a.begins_with("--l763-secs="): secs = a.substr(12).to_float()
		if a.begins_with("--l763-at="):      # l827: x,y,z,x,y,z ...: map of the walk grid round each point and everyone within 4.5 m, ten times a second, while Vesk is within 32 m
			var v := a.substr(10).split_floats(",")
			for k in range(0, v.size() - 2, 3): spots.append(Vector3(v[k], v[k + 1], v[k + 2]))
		if a == "--l763-panic": panic = true
		if a == "--l763-fight": fight = true
		if a.begins_with("--story-from=") and OS.get_cmdline_user_args().has("--l763-fight"): areas = [a.substr(13)]
	f = FileAccess.open(out, FileAccess.WRITE)
	f.store_line("t\tarea\tkind\tsecs\twho\tpos\tdist\tseen\twhat")
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout

func _run() -> void:
	while not (Game.story != null and (panic or fight or Game.is_complete("yard")) and not Game.input_locked and Game.player != null): await _wait(0.5)
	if not fight: await _wait(12.0)
	crowd = Game.level.get_node_or_null("Panic/Crowd")
	if fight: await _fight(); return
	var pr := P245.new()
	for a in areas:
		var z := {}
		for q in (Game.level.zones if panic else Game.story.zones): if q.id == a: z = q
		if z.is_empty(): print("[l763] no zone ", a); continue
		var mid: Vector3 = pr._floor_spot(z)
		for k in 2:
			var to := mid if k == 0 else _by_people(mid)
			Game.player.global_position = to; Game.player.velocity = Vector3.ZERO
			area = a; settle = 3.0
			_close_all()
			await _wait(secs)
	pr.free()
	_close_all()
	_summary()
	get_tree().quit()

## the fight in one zone, from its first wave to a few seconds after the last
func _fight() -> void:
	while crowd.get("ready_") != true or not Game.story.active or Game.story.current_id() != areas[0]: await _wait(0.1)
	area = areas[0]; settle = 2.0
	Game.zone_cleared.connect(func(id): if id == areas[0]: over = true)
	var t1 := t
	while not over and t - t1 < secs: await _wait(0.5)
	await _wait(4.0)
	print("[l763] fight %s: %s after %.0f s" % [areas[0], "cleared" if over else "still on", t - t1])
	_close_all(); _summary()
	get_tree().quit()

## the crowd person with the most others within 12 m, among those within 60 m of mid: stand 3 m from them
func _by_people(mid: Vector3) -> Vector3:
	var best := mid; var bn := -1
	for p in crowd.people:
		if p.state == "gone" or p.pos.distance_to(mid) > 60.0 or p.pos.distance_to(mid) < 14.0: continue
		var n := 0
		for q in crowd.people: if q.state != "gone" and q.pos.distance_to(p.pos) < 12.0: n += 1
		if n > bn: bn = n; best = p.pos + Vector3(0, 0.3, 0)
	return best

func _scan() -> void:
	by_node.clear()
	if crowd: for p in crowd.people: by_node[p.node.get_instance_id()] = p
	for ap in get_tree().root.find_children("*", "AnimationPlayer", true, false):
		var id: int = ap.get_instance_id()
		if who.has(id) or (Game.player and Game.player.is_ancestor_of(ap)): continue
		var root: Node3D = ap.get_node_or_null(ap.root_node) as Node3D
		if root == null or root.find_children("*", "Skeleton3D", true, false).is_empty(): continue
		var sys := str(root.get_path()).trim_prefix("/root/Main/").get_slice("/", 0)
		if sys == "Level": sys = "/".join(str(root.get_path()).trim_prefix("/root/Main/Level/").split("/").slice(0, 2))
		who[id] = { ap = ap, root = root, sys = sys, h = [], acts = [], stops = [], on = {}, clip = "", at = -1.0, still = 0.0, gest = 0.0, halt = 0.0 }

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	if area == "": return
	scan_t -= dt
	if scan_t <= 0.0: scan_t = 2.0; _scan()
	settle -= dt
	_spots(dt)
	var cam := get_viewport().get_camera_3d()
	if cam == null or settle > 0.0: return
	var pp: Vector3 = Game.player.global_position
	for id in who.keys():
		var s: Dictionary = who[id]
		if not is_instance_valid(s.ap) or not is_instance_valid(s.root): who.erase(id); continue
		var r: Node3D = s.root
		var at := r.global_position
		if not r.is_visible_in_tree() or at.distance_to(pp) > NEAR:
			if not s.h.is_empty(): _close(s); s.h = []; s.acts = []; s.stops = []; s.still = 0.0; s.gest = 0.0; s.halt = 0.0
			continue
		_one(s, at, r.global_rotation.y, dt, cam, pp)

## l915: --l763-goals
func _goal(p: Dictionary, at: Vector3) -> void:
	var src := "random"
	if p.has("u371"): src = "prop:" + String(U371.inst.spots[int(p.u371)].kind)
	elif p.has("l495"): src = "chat"
	elif p.has("l495c"): src = "crate"
	elif p.get("tipper", false): src = "tip"
	elif p.pi < p.path.size(): src = "gave up"
	print("[l763-goal] t=%.1f %s id=%d at=%.2f,%.2f src=%s keeper=%s home=%.1f,%.1f,%.1f,%.1f" % [t, area, p.node.get_instance_id(), at.x, at.z, src, p.get("keeper", false), p.home.position.x, p.home.position.y, p.home.size.x, p.home.size.y])

## l827: --l763-at
func _spots(dt: float) -> void:
	if spots.is_empty() or crowd == null: return
	spot_t -= dt
	if spot_t > 0.0: return
	if not has_meta("mapped"): set_meta("mapped", 1); for c in spots: _map(c)
	spot_t = 0.1
	for k in spots.size():
		for p in crowd.people:
			if p.state == "gone" or p.pos.distance_to(spots[k]) > 4.5 or p.pos.distance_to(Game.player.global_position) > 32.0: continue
			print("[l763-at] %d t=%.1f #%d (%.2f, %.2f) y%.2f yaw%.1f st=%s react=%s t=%.1f pi=%d/%d want=%s home=%s end=%s d=%.0f" % [k, t, p.node.get_instance_id() % 100000, p.pos.x, p.pos.z, p.pos.y, p.yaw, p.state, p.react, p.t, p.pi, p.path.size(), p.get("want"), p.get("home"), str(p.path[p.path.size() - 1].snapped(Vector3.ONE * 0.1)) if p.path.size() else "-", p.pos.distance_to(Game.player.global_position)])

func _map(c: Vector3) -> void:
	for ly in crowd.layers:
		if absf(float(ly.y) - c.y) > 2.0: continue
		var o: Vector2i = crowd._cell(ly, c)
		if not (ly.rect as Rect2).grow(-10.0).has_point(Vector2(c.x, c.z)): continue
		print("[l763-at] grid %s y%.1f round %s; rows are z, columns x" % [ly.name, ly.y, c])
		for z in range(-9, 10):
			var row := ""
			for x in range(-14, 15): row += "@" if x == 0 and z == 0 else ("." if crowd._walk_at(ly, o + Vector2i(x, z)) != 0 else "#")
			print("[l763-at] ", row)

func _one(s: Dictionary, at: Vector3, yaw: float, dt: float, cam: Camera3D, pp: Vector3) -> void:
	watched[area] = float(watched.get(area, 0.0)) + dt
	var ap: AnimationPlayer = s.ap
	var clip := String(ap.current_animation)
	var pos := ap.current_animation_position if clip != "" else -1.0
	s.still = float(s.still) + dt if clip == s.clip and pos == s.at else 0.0
	var gest := GEST.any(func(g): return clip.contains(g))
	s.gest = float(s.gest) + dt if gest and clip == s.clip else 0.0
	if gest and clip != s.clip:
		s.acts.append([t, clip])
		while t - float(s.acts[0][0]) > 20.0: s.acts.pop_front()
	if clip != s.clip: s.clip_t = t
	var ct: float = t - float(s.get("clip_t", t))      # how long this clip has run: the windows below lie inside it
	s.clip = clip; s.at = pos
	var h: Array = s.h
	var l: Array = h[h.size() - 1] if not h.is_empty() else [t, at, yaw, 0.0, 0.0, 0.0]
	var d := Vector2(at.x - l[1].x, at.z - l[1].z).length()
	var tn := angle_difference(l[2], yaw)
	h.append([t, at, yaw, float(l[3]) + d, float(l[4]) + absf(tn), float(l[5]) + tn])
	while t - float(h[0][0]) > 4.1: h.pop_front()
	var steps := STEPS.any(func(g): return clip.contains(g))
	var info := { at = at, dist = at.distance_to(pp), seen = cam.is_position_in_frustum(at + Vector3(0, 0.9, 0)) }
	_mark(s, "FROZEN", float(s.still) > 1.5, info)
	var a6 := _back(h, 0.6); var a15 := _back(h, 1.5); var a3 := _back(h, 3.0); var a4 := _back(h, 4.0)
	_mark(s, "GLIDE", ct > 0.8 and not a6.is_empty() and not steps and _net(a6, at) > 0.24, info)
	_mark(s, "MARCH", ct > 1.5 and not a15.is_empty() and steps and _net(a15, at) < 0.15 and ap.speed_scale > 0.2, info)
	var last: Array = h[h.size() - 1]
	_mark(s, "JITTER", not a3.is_empty() and ((last[3] - a3[3] > 1.0 and _net(a3, at) < 0.3) or (last[4] - a3[4] > TAU * 400.0 / 360.0 and absf(last[5] - a3[5]) < PI / 3.0)), info)
	_mark(s, "GESTURE", float(s.gest) > 6.0, info)
	_mark(s, "REPEAT", s.acts.filter(func(x): return x[1] == clip).size() >= 5, info)
	var p = _person(s)
	var wk: bool = p != null and p.state == "walk"
	s.walk_t = float(s.get("walk_t", 0.0)) + dt if wk else 0.0
	_mark(s, "NOPATH", s.walk_t > 4.0 and not a4.is_empty() and _net(a4, at) < 0.3, info)
	if (panic or fight) and p != null: _panic(s, p, at, dt, steps, wk, info)
	# stops: 1 s without moving, after having moved off
	var hm := _back(h, 1.0)
	if not hm.is_empty():
		if _net(hm, at) < 0.1:
			if s.stops.is_empty() or (s.stops[s.stops.size() - 1][1] as Vector3).distance_to(at) > 1.5:
				s.stops.append([t, at])
				if goals and p != null: _goal(p, at)
				if s.stops.size() > 6: s.stops.pop_front()
	var pace := false
	if s.stops.size() == 6 and t - float(s.stops[0][0]) < 100.0:
		pace = true
		for k in range(2, 6): if (s.stops[k][1] as Vector3).distance_to(s.stops[k - 2][1]) > 1.5: pace = false
	_mark(s, "PACE", pace, info)
	_odd(s, at, dt, r_still(h, at), info)

func r_still(h: Array, at: Vector3) -> bool:
	var a1 := _back(h, 1.0)
	return not a1.is_empty() and _net(a1, at) < 0.1

## l1006: checked five times a second per person, spread by who it is
var _sph: SphereShape3D
func _odd(s: Dictionary, at: Vector3, dt: float, still: bool, info: Dictionary) -> void:
	s.odd_t = float(s.get("odd_t", randf() * 0.2)) + dt
	if s.odd_t >= 0.2:
		var e: float = s.odd_t; s.odd_t = 0.0
		var near := ""
		for id in who:
			var o: Dictionary = who[id]
			if is_same(o, s) or not is_instance_valid(o.root) or o.h.is_empty(): continue
			var q: Vector3 = o.h[o.h.size() - 1][1]
			if absf(q.y - at.y) < 0.8 and Vector2(q.x - at.x, q.z - at.z).length() < 0.4: near = "%s#%d %.2f m %s" % [o.sys, o.root.get_instance_id() % 100000, Vector2(q.x - at.x, q.z - at.z).length(), o.clip]; break
		s.pair = near; s.pair_t = float(s.get("pair_t", 0.0)) + e if near != "" else 0.0
		var solid := ""; var air := false
		if still:
			var sp := get_viewport().world_3d.direct_space_state
			if _sph == null: _sph = SphereShape3D.new(); _sph.radius = 0.15
			for y in [0.7, 1.2]:
				var qp := PhysicsShapeQueryParameters3D.new(); qp.shape = _sph; qp.transform = Transform3D(Basis(), at + Vector3(0, y, 0)); qp.collision_mask = 1
				for c in sp.intersect_shape(qp, 4):
					if c.collider is CharacterBody3D or s.root.is_ancestor_of(c.collider): continue
					solid = str(c.collider.get_path()).right(60); break
			var rq := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at - Vector3(0, 0.35, 0)); rq.collision_mask = 0xFFFF
			air = sp.intersect_ray(rq).is_empty()
		s.solid = solid; s.solid_t = float(s.get("solid_t", 0.0)) + e if solid != "" else 0.0
		s.air_t = float(s.get("air_t", 0.0)) + e if air else 0.0
	_mark(s, "PAIR", float(s.get("pair_t", 0.0)) > 2.0, info)
	_mark(s, "SOLID", float(s.get("solid_t", 0.0)) > 2.0, info)
	_mark(s, "AIR", float(s.get("air_t", 0.0)) > 2.0, info)

func _panic(s: Dictionary, p: Dictionary, at: Vector3, dt: float, steps: bool, wk: bool, info: Dictionary) -> void:
	var h: Array = s.h
	var a1 := _back(h, 1.0); var a05 := _back(h, 0.5)
	s.run_t = float(s.get("run_t", 0.0)) + dt if wk and steps and not p.want_path else 0.0
	_mark(s, "RUNSPOT", float(s.run_t) > 1.0 and not a1.is_empty() and _net(a1, at) < 0.3, info)
	var moving: bool = wk and not a05.is_empty() and _net(a05, at) > 0.15
	var ly: Dictionary = crowd.layers[p.layer]
	var blocked: bool = moving and crowd._walk_at(ly, crowd._cell(ly, p.pos)) == 0 and not crowd.queue_slots.any(func(q): return q.distance_to(p.pos) < 2.0)
	s.wall_t = float(s.get("wall_t", 0.0)) + dt if blocked else 0.0
	_mark(s, "WALL", float(s.wall_t) > 0.5, info)
	var thr := false
	if moving:
		for q in crowd.people:
			if not is_same(q, p) and q.layer == p.layer and q.state != "gone" and q.pos.distance_squared_to(p.pos) < 0.1225: thr = true; break
	s.thr_t = float(s.get("thr_t", 0.0)) + dt if thr else 0.0
	_mark(s, "THROUGH", float(s.thr_t) > 0.4, info)
	var nb: bool = crowd.bots.any(func(b): return absf(b.y - p.pos.y) < 1.5 and Vector2(b.x - p.pos.x, b.z - p.pos.z).length() < 0.9)
	s.bot_t = float(s.get("bot_t", 0.0)) + dt if nb else 0.0
	_mark(s, "BOT", float(s.bot_t) > 0.3, info)

func _back(h: Array, sec: float) -> Array:
	if h.is_empty() or t - float(h[0][0]) < sec: return []
	var lo := 0; var hi := h.size() - 1
	while lo < hi:
		var m := (lo + hi + 1) / 2
		if t - float(h[m][0]) >= sec: lo = m
		else: hi = m - 1
	return h[lo]

func _net(a: Array, at: Vector3) -> float:
	return Vector2(at.x - a[1].x, at.z - a[1].z).length()

func _person(s: Dictionary):
	var n: Node = s.root
	for k in 3:
		if n == null: return null
		if by_node.has(n.get_instance_id()): return by_node[n.get_instance_id()]
		n = n.get_parent()
	return null

func _mark(s: Dictionary, kind: String, now: bool, info: Dictionary) -> void:
	if now:
		if not s.on.has(kind): s.on[kind] = { t0 = t, info = info, what = _what(s), seen = 0, n = 0 }
		s.on[kind].n += 1
		if info.seen: s.on[kind].seen += 1
	elif s.on.has(kind): _end(s, kind)

func _what(s: Dictionary) -> String:
	var w := "clip=%s x%.2f" % [s.clip, s.ap.speed_scale]
	if String(s.get("pair", "")) != "": w += " with " + String(s.pair)
	if String(s.get("solid", "")) != "": w += " in " + String(s.solid)
	if s.h.size() > 1:      # what they did in the last 3 s: way gone, all turning, turning left over
		var l: Array = s.h[-1]; var b := _back(s.h, 3.0)
		if not b.is_empty(): w += " 3s=%.1fm/%d/%d" % [l[3] - b[3], roundi(rad_to_deg(l[4] - b[4])), roundi(rad_to_deg(l[5] - b[5]))]
	var p = _person(s)
	if p != null:
		w += " st=%s react=%s t=%.1f sp=%.1f role=%s lib=%s act=%s near=%s off=%s pi=%d/%d want=%s" % [p.state, p.react, p.t, p.speed, p.role, p.get("lib", false), p.active, p.near, p.off, p.pi, p.path.size(), p.want_path]
		var nb := []
		for q in crowd.people:
			if not is_same(q, p) and q.layer == p.layer and q.state != "gone" and q.pos.distance_to(p.pos) < 1.4: nb.append("%s%.2f" % [q.state, q.pos.distance_to(p.pos)])
		w += " lag=%.2f nb=%s" % [s.root.global_position.distance_to(p.pos), nb]
		for k in ["u371", "sl", "l495", "l495c", "keeper", "tipper", "s490", "creep"]: if p.has(k): w += " " + k
	return w

func _end(s: Dictionary, kind: String) -> void:
	var o: Dictionary = s.on[kind]
	s.on.erase(kind)
	var dur: float = t - float(o.t0)
	var i: Dictionary = o.info
	f.store_line("%.1f\t%s\t%s\t%.1f\t%s#%d\t%s\t%.0f\t%d%%\t%s" % [o.t0, area, kind, dur, s.sys, s.root.get_instance_id() % 100000 if is_instance_valid(s.root) else 0, (i.at as Vector3).snapped(Vector3.ONE * 0.1), i.dist, 100 * o.seen / maxi(1, o.n), o.what])
	var c: Array = counts.get_or_add(area + "\t" + kind, [0, 0.0])
	c[0] += 1; c[1] += dur

func _close(s: Dictionary) -> void:
	for k in s.on.keys(): _end(s, k)

func _close_all() -> void:
	for id in who:
		var s: Dictionary = who[id]
		if is_instance_valid(s.ap): _close(s)
		s.on = {}; s.h = []; s.acts = []; s.stops = []; s.still = 0.0; s.gest = 0.0
	f.flush()

func _summary() -> void:
	for a in watched: print("[l763] %s watched %.0f person s" % [a, watched[a]])
	var ks := counts.keys(); ks.sort()
	for k in ks: print("[l763] %s\t%d spells\t%.0f s" % [k, counts[k][0], counts[k][1]])
	print("[l763] done")
