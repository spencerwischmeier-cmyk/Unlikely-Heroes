extends Node3D
## life134: the townsfolk are aware of Vesk (priority 2: the world comes to life). Existing people and existing clips only, no new
## props. A thin director over the panic crowd (crowd.gd people) and the ambient citizens (life77 group "ambient_citizens").
##   step aside  when Vesk runs straight at someone (about 5+ m/s, within ~6 m ahead, inside his body width) they take a quick
##               sidestep out of his line, turning to look at him, instead of being run through. Crowd walkers already bend their
##               route (rails31); this covers people standing, glancing or chatting, and clears the last metre for walkers too.
##   startle     when he lands a big jump or starts a dash within ~2.5 m, those people flinch (the hop clip) and lean a step away.
##   watch       while he rides a rail fast, people standing within ~16 m turn to follow him with their eyes and body.
##   follow      after he frees an area, the smallest one or two freed locals run after him a few steps (about 6 s), then stop and
##               wave goodbye (they give up if he is too far or racing off).
## Cheap: nothing is scanned while he is slow and nothing is happening; otherwise one pass at 8 Hz over people within ~16 m. No
## per-event nodes, no allocation per frame beyond small dictionaries per reaction, no lights, no instance uniforms.
## Turning goes through life107's eased yaw (never over its 6.5 rad/s limit) and life77's hold on ambient people.
## Flags: --no-life134 (off), --life134-test (headless check), --life134-debug.

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const L1147 := preload("res://scripts/level/l1147/l1147.gd")
const Life77 := preload("res://scripts/level/life77/life77.gd")
const LibS := preload("res://scripts/systems/liberation.gd")

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-life134")

const RUN_V := 5.0              # m/s, Vesk faster than this "runs at" people
const STEP_R := 2.6             # m, base look-ahead (plus 0.45 s of travel)
const LAT := 1.35               # m, how far off his line a person ends up
const SCAN_R := 16.0
const FOLLOW_DELAY := 5.0

var debug := OS.get_cmdline_user_args().has("--life134-debug")
var crowd: Node
var l77: Node
var t := 0.0
var tick := 0.0
var pp_last := Vector3.ZERO
var have_last := false
var vel := Vector3.ZERO
var speed := 0.0
var vy_min := 0.0
var prev_ground := true
var prev_dash := 0.0
var cd := {}                    # node instance id -> time it may react again
var steps: Array = []           # crowd sidesteps { p, d, left }
var amb: Array = []             # ambient offsets { e, n, cur, tgt, until }
var watch: Array = []           # { p or e, n, until, nxt }
var follow: Array = []          # { p, n, nxt, until }
var pending: Array = []         # [time, area] follower launches
var boss := false
var stats := {steps = 0, startles = 0, watches = 0, follows = 0, waves = 0}
var reach := Device.reach()
var max_watch := Device.scale(8, 3)
var max_follow := Device.scale(2, 1)

func _ready() -> void:
	process_priority = 90          # after the crowd (0) and life77 have written this frame, before life107 (100) eases the yaw
	Game.objective_done.connect(_on_done)
	if Game.has_signal("boss_started"):
		Game.boss_started.connect(func(_n): boss = true)
		Game.boss_defeated.connect(func(_n): boss = false)

static func now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

func _on_done(id: String) -> void:
	for a in LibS.AREAS:
		if LibS.AREAS[a].zone == id and a != "yard": pending.append([t + FOLLOW_DELAY, a])

func _crowd_ok() -> bool:
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv else null
		if lv and (l77 == null or not is_instance_valid(l77)): l77 = lv.get_node_or_null("Life77")
	return crowd != null and crowd.get("ready_") == true

func _calm(pl: Node3D) -> bool:
	if boss or Game.input_locked or get_tree().paused: return false
	if l77 != null and is_instance_valid(l77) and l77.get("fights") == true: return false
	return true

# ------------------------------------------------------------------ frame
func _process(dt: float) -> void:
	dt = F887.cap(dt)
	if dt <= 0.0: return
	t += dt
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	if have_last:
		var raw := (pp - pp_last) / dt
		if raw.length() > 45.0: vel = Vector3.ZERO           # a teleport, not a run
		else: vel = vel.lerp(raw, 1.0 - exp(-12.0 * dt))
	have_last = true; pp_last = pp
	var hv := Vector3(vel.x, 0, vel.z)
	speed = hv.length()
	# landing and dash edges
	var grounded: bool = pl.get("grounded") == true
	var impact := 0.0
	if not grounded: vy_min = minf(vy_min, vel.y)
	elif not prev_ground:
		impact = -vy_min; vy_min = 0.0
	prev_ground = grounded
	var dd: float = float(pl.get("dash_t"))
	var dash_edge := dd > 0.0 and prev_dash <= 0.0
	prev_dash = dd
	var ok := _crowd_ok() and _calm(pl)
	if ok and (dash_edge or impact > 7.0): _startle(pp, 3.0 if impact > 7.0 else 2.5)
	if not steps.is_empty() or not amb.is_empty() or not watch.is_empty() or not follow.is_empty(): _drive(dt, pp)
	tick -= dt
	if tick > 0.0: return
	tick = 0.125
	if not ok: return
	var riding: bool = pl.get("riding") == true and speed > 6.0
	if speed > RUN_V and not riding: _scan_steps(pp, hv)
	if riding: _scan_watch(pp)
	if not pending.is_empty() or not follow.is_empty(): _follow_tick(pp, hv)

# ------------------------------------------------------------------ helpers
func _perp(dir: Vector3) -> Vector3: return Vector3(-dir.z, 0, dir.x)

func _ready_to(id: int, gap: float, kind := 0) -> bool:
	id = id * 4 + kind
	if cd.get(id, 0.0) > t: return false
	cd[id] = t + gap
	if cd.size() > 160:
		for k in cd.keys(): if cd[k] < t: cd.erase(k)
	return true

func _amb_entry(n: Node) -> Dictionary:
	return n.get_meta("c77", {}) if n.has_meta("c77") else {}

func _near_people(pp: Vector3, r: float, dy: float) -> Array:
	var out: Array = []
	var r2 := r * r
	for p in crowd.people:
		if p.state == "gone" or not p.active or not is_instance_valid(p.node) or not (p.node as Node3D).visible: continue
		var dx: float = p.pos.x - pp.x; var dz: float = p.pos.z - pp.z
		if dx * dx + dz * dz < r2 and absf(p.pos.y - pp.y) < dy: out.append({p = p, pos = p.pos})
	for n in get_tree().get_nodes_in_group(Life77.GROUP):
		if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree(): continue
		var e := _amb_entry(n)
		if e.is_empty() or e.it == null: continue
		var g := (n as Node3D).global_position
		var dx := g.x - pp.x; var dz := g.z - pp.z
		if dx * dx + dz * dz < r2 and absf(g.y - pp.y) < dy: out.append({e = e, pos = g})
	return out

func _face_to(pos: Vector3, pp: Vector3) -> float: return atan2(pp.x - pos.x, pp.z - pos.z)

## step a crowd person sideways: `d` a unit vector, `m` metres, at a quick pace
func _crowd_step(p: Dictionary, d: Vector3, m: float) -> void:
	for s in steps:
		if is_same(s.p, p): s.d = d; s.left = maxf(s.left, m); return
	steps.append({p = p, d = d, left = m})

func _amb_step(e: Dictionary, off: Vector3, hold: float) -> void:
	var o: Vector3 = l77._clear_step(e, off) if l77 != null and l77.has_method("_clear_step") else Vector3.ZERO
	if o == Vector3.ZERO: return
	for a in amb:
		if is_same(a.e, e): return
	amb.append({e = e, n = e.n, cur = Vector3.ZERO, tgt = o, until = t + hold})

# ------------------------------------------------------------------ step aside
func _scan_steps(pp: Vector3, hv: Vector3) -> void:
	var dir := hv / maxf(speed, 0.01)
	var perp := _perp(dir)
	var ahead := STEP_R + 0.45 * speed
	var done := 0
	for r in _near_people(pp, ahead + 1.0, 2.5):
		var rel: Vector3 = r.pos - pp; rel.y = 0.0
		var along := rel.dot(dir); var lat := rel.dot(perp)
		if along < 0.2 or along > ahead or absf(lat) > 1.15: continue
		var side := signf(lat)
		var key := (r.p.node if r.has("p") else r.e.n) as Node3D
		if side == 0.0 or absf(lat) < 0.15: side = 1.0 if (key.get_instance_id() & 1) == 0 else -1.0
		var amt := LAT - absf(lat) + 0.15
		var d := perp * side
		if r.has("p"):
			var p: Dictionary = r.p
			if p.state == "queue" or p.state == "board" or p.state == "cower": continue
			if not _ready_to(key.get_instance_id(), 2.5, 0): continue
			_crowd_step(p, d, amt)
		else:
			var e: Dictionary = r.e
			if e.kind == "flinch" or e.kind == "cheer" or e.hold > Life77.now(): continue
			if not _ready_to(key.get_instance_id(), 3.0, 0): continue
			_amb_step(e, d * amt, 1.3)
			if l77 != null: l77._start(e, "", _face_to(r.pos, pp), 1.5, "greet")
		stats.steps += 1
		done += 1
		if done >= 4: break

# ------------------------------------------------------------------ startle (big landing, dash past)
func _startle(pp: Vector3, rad: float) -> void:
	var n := 0
	for r in _near_people(pp, rad, 2.0):
		var away: Vector3 = r.pos - pp; away.y = 0.0
		if away.length() < 0.05: away = Vector3(1, 0, 0)
		away = away.normalized()
		if r.has("p"):
			var p: Dictionary = r.p
			if p.state == "queue" or p.state == "board" or p.state == "cower": continue
			if not _ready_to((p.node as Node3D).get_instance_id(), 4.0, 1): continue
			crowd._react(p, "hop", 0.8)
			p.yaw = _face_to(r.pos, pp)
			_crowd_step(p, away, 0.45)
		else:
			var e: Dictionary = r.e
			if e.kind == "flinch" or e.hold > Life77.now(): continue
			if not _ready_to((e.n as Node3D).get_instance_id(), 4.0, 1): continue
			if l77 != null: l77._start(e, "hop", _face_to(r.pos, pp), 1.1, "greet")
			_amb_step(e, away * 0.45, 0.9)
		stats.startles += 1
		n += 1
		if n >= 4: break

# ------------------------------------------------------------------ watch him zip along a rail
func _scan_watch(pp: Vector3) -> void:
	if watch.size() >= max_watch: _refresh_watch(pp); return
	for r in _near_people(pp, SCAN_R * minf(reach, 1.0), 8.0):
		if watch.size() >= max_watch: break
		var held := false
		for w in watch:
			if (r.has("p") and w.has("p") and is_same(w.p, r.p)) or (r.has("e") and w.has("e") and is_same(w.e, r.e)): held = true
		if held: continue
		if r.has("p"):
			var p: Dictionary = r.p
			if p.state != "react" or p.anim == "cower": continue
			if not _ready_to((p.node as Node3D).get_instance_id(), 6.0, 2): continue
			watch.append({p = p, until = t + 3.0, nxt = 0.0})
		else:
			var e: Dictionary = r.e
			if e.kind != "" or e.hold > Life77.now(): continue
			if not _ready_to((e.n as Node3D).get_instance_id(), 6.0, 2): continue
			watch.append({e = e, until = t + 3.0, nxt = 0.0})
		stats.watches += 1
	_refresh_watch(pp)

func _refresh_watch(pp: Vector3) -> void:
	for w in watch: w.until = maxf(w.until, t + 0.4) if _still_near(w, pp) else w.until

func _still_near(w: Dictionary, pp: Vector3) -> bool:
	var g: Vector3 = w.p.pos if w.has("p") else (w.e.n as Node3D).global_position
	return Vector2(g.x - pp.x, g.z - pp.z).length() < SCAN_R * 1.4

# ------------------------------------------------------------------ follow after liberation
func _follow_tick(pp: Vector3, hv: Vector3) -> void:
	for pe in pending.duplicate():
		if t < pe[0]: continue
		pending.erase(pe)
		_start_followers(pp, String(pe[1]))
	var dir := hv / speed if speed > 1.0 else (-Game.player.global_transform.basis.z * Vector3(1, 0, 1)).normalized()
	for f in follow.duplicate():
		var p: Dictionary = f.p
		if not is_instance_valid(p.node) or p.state == "gone": follow.erase(f); continue
		var d := Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		if t > f.until or d > 15.0 or f.n >= 5 or absf(p.pos.y - pp.y) > 3.0:
			follow.erase(f)
			crowd._react(p, "wave", 2.6); stats.waves += 1
			continue
		if d < 3.2 or t < f.nxt: continue
		f.nxt = t + 1.3; f.n += 1
		var ly: Dictionary = crowd.layers[p.layer]
		var to: Vector3 = pp - dir * 2.4 + _perp(dir) * (0.9 if (f.n & 1) == 0 else -0.9)
		var c: Vector2i = crowd._nearest_walk(ly, to)
		if debug: print("[life134] retarget cell ", c, " gap ", crowd._world(ly, c).distance_to(to) if c.x >= 0 else -1.0)
		if c.x < 0 or crowd._world(ly, c).distance_to(to) > 3.0: continue
		p.flee_from = Vector3.ZERO
		p.dest = c; p.want_path = true; p.state = "walk"
		p.speed = 4.2
		crowd._play(p, "run2", 0.25, p.speed / 4.8)

func _start_followers(pp: Vector3, area: String) -> void:
	if follow.size() >= max_follow: return
	var cands: Array = []
	for p in crowd.people:
		if p.state != "react" and p.state != "walk": continue
		if not p.get("lib", false) or p.get("tipper", false) or p.get("keeper", false) or p.get("creep", false) or not p.active: continue
		if absf(p.pos.y - pp.y) > 2.0: continue
		var d := Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		if d < 3.0 or d > 16.0: continue
		cands.append(p)
	cands.sort_custom(func(a, b): return a.node.scale.x < b.node.scale.x)
	for p in cands:
		if follow.size() >= max_follow: break
		follow.append({p = p, n = 0, nxt = 0.0, until = t + 7.0})
		stats.follows += 1
		if debug: print("[life134] follower from ", area, " scale ", p.node.scale.x)

# ------------------------------------------------------------------ per-frame drivers (few entries)
func _drive(dt: float, pp: Vector3) -> void:
	# crowd sidesteps
	var keep: Array = []
	for s in steps:
		var p: Dictionary = s.p
		if not is_instance_valid(p.node) or p.state == "gone" or s.left <= 0.0: continue
		if preload("res://scripts/level/g1150/g1150.gd").seated(crowd, p): continue      # g1150: not off a bench
		var mv := minf(s.left, 4.2 * dt)
		var np: Vector3 = p.pos + (s.d as Vector3) * mv
		var ly: Dictionary = crowd.layers[p.layer]
		if crowd._walk_at(ly, crowd._cell(ly, np)) == 0: continue          # something is there: stay put
		p.pos = np
		(p.node as Node3D).position = np
		s.left -= mv
		var want := _face_to(p.pos, pp)
		if p.state != "walk": p.yaw += clampf(angle_difference(p.yaw, want), -3.5 * dt, 3.5 * dt)
		keep.append(s)
	steps = keep
	# ambient offsets: out, hold, then back
	var ak: Array = []
	for a in amb:
		if not is_instance_valid(a.n): continue
		var tgt: Vector3 = a.tgt if t < a.until else Vector3.ZERO
		if a.cur != tgt:
			var nxt: Vector3 = (a.cur as Vector3).move_toward(tgt, (3.6 if t < a.until else 1.3) * dt)
			(a.n as Node3D).global_position += nxt - a.cur
			if L1147.ON: L1147.scene(a, nxt - a.cur, dt)
			a.cur = nxt
		elif L1147.ON: L1147.scene(a, Vector3.ZERO, dt)
		if a.cur != Vector3.ZERO or t < a.until: ak.append(a)
		elif L1147.ON: L1147.scene(a, Vector3.ZERO, dt)
	amb = ak
	# watchers follow him with body and eyes
	var wk: Array = []
	for w in watch:
		if t > w.until: continue
		if w.has("p"):
			var p: Dictionary = w.p
			if not is_instance_valid(p.node) or p.state != "react": continue
			p.t = maxf(p.t, 0.4)
			preload("res://scripts/level/fix500/fix500.gd").hold(p)
			var want := _face_to(p.pos, pp)
			p.yaw += clampf(angle_difference(p.yaw, want), -4.0 * dt, 4.0 * dt)
			(p.node as Node3D).rotation.y = p.yaw
		else:
			var e: Dictionary = w.e
			if not is_instance_valid(e.n): continue
			if t >= w.nxt and l77 != null:
				w.nxt = t + 0.25
				l77._start(e, "", _face_to((e.n as Node3D).global_position, pp), 0.9, "greet")
		wk.append(w)
	watch = wk
