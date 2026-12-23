extends Node3D
## notice195 (2026-12-10, priority 2 "the world comes to life"): citizens notice Vesk outside fights. Existing people and existing
## clips only (no new props, no new voice lines, no sounds). Fills the gaps left by what is already there: life107 (heads glance at
## him), life134 (step aside from a run, startle at a dash or big landing, watch a rail ride, follow after a liberation), life77
## (ambient people greet him in freed areas) and liberation.gd (freed crowd people wave and cheer).
##   SWING     a wrench swing near people (no bots around): the ones within ~4.5 m flinch (hop clip) and take a half step back,
##             people a bit further off turn to see what the noise was.
##   JUMP      a jump takes off near people: a few within ~7 m turn to watch it; when he lands, a freed local close by may copy
##             him with a little hop of their own (calm areas only).
##   HOPEFUL   in an area that still panics, when no bot is near, a citizen he walks past now and then gives him a quick wave
##             (they know who is here to help); rare, never the ones cowering, queueing or boarding.
##   KIDS      the kid chasing a pet round the fountain (and the one on the docks) leaves the loop when he passes, runs after him
##             for a few seconds, stops to wave, then runs back to the pet. Never more than one at a time.
## Never during fights (any live bot within 26 m), the boss, cutscenes or the pause. Budget: a handful of reactions in any two
## seconds, per-person cooldowns, the kid follow uses two short rays a fifth of a second. Phones: smaller budget; the kids are
## PC-only already (life43 `lite = false`). Fight-time crowd panic is not touched (crowd.gd's threat/cower logic runs as before).
## Flags: --no-notice195 (all off; --no-notice195-swing|jump|hopeful|kids one by one), --notice195-test (headless check),
## --notice195-debug (prints counts every 5 s).
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const Life77 := preload("res://scripts/level/life77/life77.gd")
const LibS := preload("res://scripts/systems/liberation.gd")

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-notice195")
static func part(n: String) -> bool: return on() and not a("--no-notice195-" + n)

const FIGHT_R := 26.0
const SWING_R := 4.5
const SWING_LOOK_R := 10.0
const JUMP_R := 7.0
const HOPE_R := 7.0
const L1065 := preload("res://scripts/level/l1065/l1065.gd")
const KID_R := 6.5
const KID_LEASH := 6.0          # m past the kid's loop
const KID_SPEED := 4.6          # m/s
const KID_FOLLOW := 4.5         # s

var debug := a("--notice195-debug")
var on_swing := part("swing")
var on_jump := part("jump")
var on_hope := part("hopeful")
var on_kids := part("kids")

var crowd: Node
var l77: Node
var l43: Node
var l134: Node
var lib: Node
var t := 0.0
var tick := 0.0
var dbg_t := 5.0
var cd := {}                    # instance id * 8 + kind -> time it may react again
var budget: Array = []          # times of recent reactions (rolling 2 s window)
var max_budget := Device.scale(5, 2)
var fights := false
var boss := false
var prev_ground := true
var prev_melee := 0.0
var pp_last := Vector3.ZERO
var have_last := false
var vel := Vector3.ZERO
var kid: Dictionary = {}        # the kid following now: { g, w, n, ap, phase, until, pos, yaw }
var kid_cd := 0.0
var kid_retry_t := 8.0
var kid_spots_done := false
var _ray := PhysicsRayQueryParameters3D.new()
var rng := RandomNumberGenerator.new()
var stats := {swing_flinch = 0, swing_look = 0, jump_watch = 0, jump_copy = 0, hopeful = 0, kid_follow = 0, kid_wave = 0, kid_back = 0, kid_retry = 0, skipped_fight = 0}

func _ready() -> void:
	process_priority = 150          # after the owners, life77/134 (90), life107 (100) and crowd145 (110) have written this frame
	_ray.collision_mask = 1
	rng.seed = 19501
	if Game.has_signal("boss_started"):
		Game.boss_started.connect(func(_n): boss = true)
		Game.boss_defeated.connect(func(_n): boss = false)

static func now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

func _nodes() -> bool:
	var lv := get_parent()
	if lv == null: return false
	if crowd == null or not is_instance_valid(crowd): crowd = lv.get_node_or_null("Panic/Crowd")
	if l77 == null or not is_instance_valid(l77): l77 = lv.get_node_or_null("Life77")
	if l43 == null or not is_instance_valid(l43): l43 = lv.get_node_or_null("Life43")
	if not kid_spots_done and on_kids: _kid_spots()
	if l134 == null or not is_instance_valid(l134): l134 = lv.get_node_or_null("Life134")
	if lib == null or not is_instance_valid(lib): lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	return crowd != null and crowd.get("ready_") == true

## outside fights: no live bot near him, no boss, no cutscene, not paused
func _quiet(pp: Vector3) -> bool:
	if boss or Game.input_locked or get_tree().paused: return false
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead") and b.get("dead") != true:
			if (b as Node3D).global_position.distance_squared_to(pp) < FIGHT_R * FIGHT_R: return false
	return true

func _spend() -> bool:
	var keep: Array = []
	for x in budget: if x > t - 2.0: keep.append(x)
	budget = keep
	if budget.size() >= max_budget: return false
	budget.append(t)
	return true

func _ready_to(n: Object, gap: float, kind: int) -> bool:
	var id := n.get_instance_id() * 8 + kind
	if cd.get(id, 0.0) > t: return false
	cd[id] = t + gap
	if cd.size() > 200:
		for k in cd.keys(): if cd[k] < t: cd.erase(k)
	return true

func _face_to(pos: Vector3, pp: Vector3) -> float: return atan2(pp.x - pos.x, pp.z - pos.z)

## crowd people who can react (not hiding, queueing, boarding, gone or far)
func _crowd_ok(p: Dictionary) -> bool:
	if p.state != "react" and p.state != "walk": return false
	if not p.active or not is_instance_valid(p.node) or not (p.node as Node3D).visible: return false
	if p.get("creep", false) or p.get("tipper", false) or p.flee_from != Vector3.ZERO: return false
	if p.role == "evac" and p.slot >= 0: return false          # on the way to a boarding queue slot: leave them to it
	if l134 != null:
		for f in l134.get("follow"): if is_same(f.p, p): return false
	return true

func _amb_ok(e: Dictionary) -> bool:
	return not e.is_empty() and e.it != null and e.kind == "" and e.hold <= Life77.now() and is_instance_valid(e.n)

## everyone near pp: [{p | e, pos, d}]
func _near(pp: Vector3, r: float, dy: float) -> Array:
	var out: Array = []
	var r2 := r * r
	for p in crowd.people:
		if not _crowd_ok(p): continue
		var dx: float = p.pos.x - pp.x; var dz: float = p.pos.z - pp.z
		var d2 := dx * dx + dz * dz
		if d2 < r2 and absf(p.pos.y - pp.y) < dy: out.append({p = p, pos = p.pos, d = sqrt(d2)})
	if l77 != null:
		for n in get_tree().get_nodes_in_group(Life77.GROUP):
			if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree() or not n.has_meta("c77"): continue
			var e: Dictionary = n.get_meta("c77")
			if not _amb_ok(e): continue
			var g := (n as Node3D).global_position
			var dx := g.x - pp.x; var dz := g.z - pp.z
			var d2 := dx * dx + dz * dz
			if d2 < r2 and absf(g.y - pp.y) < dy: out.append({e = e, pos = g, d = sqrt(d2)})
	out.sort_custom(func(x, y): return x.d < y.d)
	return out

func _key(r: Dictionary) -> Object: return (r.p.node if r.has("p") else r.e.n) as Object

func _liberated_at(pos: Vector3) -> bool:
	if crowd.get("calm") == true: return true
	if lib == null or not lib.has_method("area_at"): return false
	var ar: String = lib.area_at(pos)
	return ar != "" and LibS.AREAS.has(ar) and Game.is_complete(LibS.AREAS[ar].zone)

## a reaction on one person: clip "" only turns them to face pp
func _react(r: Dictionary, clip: String, pp: Vector3, dur: float, back := 0.0) -> void:
	if r.has("p") and (r.p as Dictionary).has("sl"): return       # sitlean373: people on a seat or a wall stay put
	var face := _face_to(r.pos, pp)
	if r.has("p"):
		var p: Dictionary = r.p
		crowd._react(p, clip if clip != "" else "look", dur)
		p.yaw = p.yaw + clampf(angle_difference(p.yaw, face), -0.6, 0.6)   # crowd.gd eases the rest (it faces him within 9 m)
		if back > 0.0 and l134 != null and l134.has_method("_crowd_step"):
			var away: Vector3 = r.pos - pp; away.y = 0.0
			if away.length() > 0.05: l134._crowd_step(p, away.normalized(), back)
	else:
		var e: Dictionary = r.e
		l77._start(e, clip, face, dur, "greet")
		if back > 0.0 and l134 != null and l134.has_method("_amb_step"):
			var away2: Vector3 = r.pos - pp; away2.y = 0.0
			if away2.length() > 0.05: l134._amb_step(e, away2.normalized() * back, dur)

# ------------------------------------------------------------------ frame
func _physics_process(dt: float) -> void:
	if kid.is_empty() or kid.phase != "go" or not kid.has("probe"): return
	kid.chk = float(kid.chk) - dt
	if kid.chk > 0.0: return
	kid.chk = 0.2
	kid.ok = _kid_clear(kid.probe)

func _process(dt: float) -> void:
	dt = F887.cap(dt)
	if dt <= 0.0: return
	t += dt
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	if have_last:
		var raw := (pp - pp_last) / dt
		vel = Vector3.ZERO if raw.length() > 45.0 else vel.lerp(raw, 1.0 - exp(-12.0 * dt))
	have_last = true; pp_last = pp
	if not kid.is_empty(): _kid_drive(dt, pp)
	if debug:
		dbg_t -= dt
		if dbg_t <= 0.0: dbg_t = 5.0; print("[notice195] ", stats, " fights ", fights)
	# edges (read every frame so a short swing or hop is never missed)
	var grounded: bool = pl.get("grounded") == true
	var mt := float(pl.get("melee_t")) if pl.get("melee_t") != null else 0.0
	var swing_edge: bool = mt > 0.0 and prev_melee <= 0.0
	prev_melee = mt
	var vy: float = maxf(vel.y, (pl.get("velocity") as Vector3).y if pl.get("velocity") is Vector3 else 0.0)
	var took_off: bool = not grounded and prev_ground and vy > 2.0 and pl.get("riding") != true
	var landed: bool = grounded and not prev_ground
	prev_ground = grounded
	var any_edge: bool = swing_edge or took_off or landed
	tick -= dt
	if not any_edge and tick > 0.0: return
	if not _nodes(): return
	if tick <= 0.0:
		tick = 0.2
		fights = not _quiet(pp)
		if fights:
			if not kid.is_empty() and kid.phase == "go": _kid_wave(pp)
			return
		if on_hope: _hopeful(pp)
		if on_kids and kid.is_empty(): _kid_scan(pp)
		if on_kids and t > kid_retry_t: _kid_retry()
	if fights: stats.skipped_fight += int(any_edge); return
	if swing_edge and on_swing: _swing(pp)
	if took_off and on_jump: _jump_watch(pp)
	if landed and on_jump: _jump_copy(pp)

# ------------------------------------------------------------------ SWING
func _swing(pp: Vector3) -> void:
	var n := 0
	for r in _near(pp, SWING_LOOK_R, 2.5):
		if n >= 4: break
		var k := _key(r)
		if r.d < SWING_R:
			if not _ready_to(k, 5.0, 0) or not _spend(): continue
			_react(r, "hop", pp, 1.0, 0.55)
			stats.swing_flinch += 1
		else:
			if not _ready_to(k, 6.0, 1) or not _spend(): continue
			_react(r, "", pp, 1.4)
			stats.swing_look += 1
		n += 1

# ------------------------------------------------------------------ JUMP
func _jump_watch(pp: Vector3) -> void:
	var n := 0
	for r in _near(pp, JUMP_R, 3.0):
		if n >= 3: break
		if r.d < 1.2: continue
		if r.has("p") and r.p.state == "walk" and rng.randf() < 0.5: continue       # walkers mostly keep walking
		if not _ready_to(_key(r), 6.0, 2) or not _spend(): continue
		_react(r, "", pp, 1.6)
		stats.jump_watch += 1
		n += 1

func _jump_copy(pp: Vector3) -> void:
	if rng.randf() > 0.35: return
	for r in _near(pp, 6.0, 1.5):
		if r.d < 1.5 or not _liberated_at(r.pos): continue
		if not _ready_to(_key(r), 20.0, 3) or not _spend(): continue
		# a beat later, as if they had just seen it
		var rr: Dictionary = r
		get_tree().create_timer(rng.randf_range(0.25, 0.5), not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
			if not is_instance_valid(_key(rr)) or fights: return
			if rr.has("p") and not _crowd_ok(rr.p): return
			if rr.has("e") and not _amb_ok(rr.e): return
			_react(rr, "hop", pp, 1.1))
		stats.jump_copy += 1
		return

# ------------------------------------------------------------------ HOPEFUL (panicking areas, no bots near)
func _hopeful(pp: Vector3) -> void:
	var hv := Vector2(vel.x, vel.z)
	if hv.length() < 1.0 or hv.length() > 9.5: return            # walking or running past, not standing or racing
	if rng.randf() > 0.25: return
	for p in crowd.people:
		if not _crowd_ok(p) or p.get("lib", false) or crowd.get("calm") == true: continue
		if p.state != "react": continue
		var d := Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		if d < 2.0 or d > HOPE_R or absf(p.pos.y - pp.y) > 2.0: continue
		# only people already facing him (crowd.gd turns standing people to him within 9 m)
		var f := Vector2(sin(p.yaw), cos(p.yaw))
		if f.dot(Vector2(pp.x - p.pos.x, pp.z - p.pos.z) / d) < 0.5: continue
		if not _ready_to(p.node, 50.0, 4) or not _spend(): return
		crowd._react(p, "wave" if rng.randf() < 0.7 else "look", rng.randf_range(1.2, 1.9))
		stats.hopeful += 1
		return

# ------------------------------------------------------------------ KIDS
func _kid_scan(pp: Vector3) -> void:
	if t < kid_cd or l43 == null or not _ready_kid_speed(): return
	for g in l43.get("groups"):
		if String(g.d.k) != "kids" or g.root == null or not is_instance_valid(g.root) or not (g.p as Dictionary).has("who"): continue
		var w: Dictionary = g.p.who
		var n: Node3D = w.node
		if not is_instance_valid(n) or not n.is_visible_in_tree() or w.ap == null: continue
		var gp := n.global_position
		if Vector2(gp.x - pp.x, gp.z - pp.z).length() > KID_R or absf(gp.y - pp.y) > 1.5: continue
		if Life77.held(w): continue
		if not _ready_to(n, 40.0, 5) or not _spend(): return
		kid = {g = g, w = w, n = n, ap = w.ap, phase = "go", until = t + KID_FOLLOW, pos = n.position, yaw = n.rotation.y, chk = 0.0, ok = true, clip = ""}
		kid_cd = t + 25.0
		stats.kid_follow += 1
		if debug: print("[notice195] kid follows from ", gp)
		return

## life43 gives a spot one try: a kid loop tried while the level is still settling (or with Vesk standing on it) is lost for
## good. Let it try again a few times, a while apart.
func _kid_retry() -> void:
	kid_retry_t = t + 12.0
	if l43 == null: return
	for g in l43.get("groups"):
		if String(g.d.k) != "kids" or not g.failed: continue
		var n: int = g.get("n195_retry", 0)
		if n >= 4: continue
		g.n195_retry = n + 1
		g.failed = false
		stats.kid_retry += 1

## the kid loops never fitted: life43's loop check reused its ray after _ground (fixed in life.gd), and since then the fountain
## grew and the docks filled up. Widen the loop round the fountain (8 m: clear of the basin and of the crates past 8.5 m, checked
## along the whole path at three heights) and move the docks loop a little east where the floor is open
## (found with --notice195-kidprobe). life43's data stays as it is (look64/68 keep their dressing clear of it); only the live
## spot moves.
func _kid_spots() -> void:
	if l43 == null or kid_spots_done: return
	kid_spots_done = true
	for g in l43.get("groups"):
		if String(g.d.k) != "kids" or g.root != null: continue
		var d: Dictionary = (g.d as Dictionary).duplicate()
		if String(d.zone) == "plaza": d.rad = 8.0
		elif String(d.zone) == "turbines": d.at = Vector3(72, 0, 26); d.rad = 6.0; g.at = d.at
		g.d = d
		g.failed = false
		stats.kid_retry += 1

func _ready_kid_speed() -> bool:
	var s := Vector2(vel.x, vel.z).length()
	return s < 9.0 and Game.player.get("riding") != true

func _kid_play(clip: String, speed := 1.0) -> void:
	var ap: AnimationPlayer = kid.ap
	if not is_instance_valid(ap): return
	ap.speed_scale = speed
	if kid.clip == clip: return
	kid.clip = clip
	if ap.has_animation(clip): ap.play(clip, 0.2)

func _kid_wave(pp: Vector3) -> void:
	kid.phase = "wave"; kid.until = t + 1.6
	var root: Node3D = kid.g.root
	var gp: Vector3 = root.global_transform * kid.pos
	kid.face = _face_to(gp, pp)
	_kid_play("wave")
	stats.kid_wave += 1

## floor under `lp` (root-local) and nothing between the kid and it
func _kid_clear(lp: Vector3) -> bool:
	var sp := get_world_3d().direct_space_state
	if sp == null:
		if debug: print("[notice195] kid check: no space state")
		return false
	var root: Node3D = kid.g.root
	var from: Vector3 = root.global_transform * (kid.pos as Vector3) + Vector3(0, 0.7, 0)
	var to: Vector3 = root.global_transform * lp + Vector3(0, 0.7, 0)
	_ray.from = from; _ray.to = to + (to - from).normalized() * 0.4
	var pl = Game.player
	_ray.exclude = [pl.get_rid()] if pl is CollisionObject3D else []
	var hit := sp.intersect_ray(_ray)
	if hit.is_empty():                                   # and low things (kerbs, crates, planters)
		_ray.from = from - Vector3(0, 0.45, 0); _ray.to = to - Vector3(0, 0.45, 0) + (to - from).normalized() * 0.4
		hit = sp.intersect_ray(_ray)
	if not hit.is_empty():
		if debug: print("[notice195] kid path blocked by ", hit.collider, " at ", hit.position)
		return false
	_ray.from = to + Vector3(0, 0.2, 0); _ray.to = to - Vector3(0, 1.5, 0)
	var h := sp.intersect_ray(_ray)
	var gy: float = (kid.n as Node3D).global_position.y      # the loop's floor (life43's `y` is NaN when the centre is the fountain)
	if debug and (h.is_empty() or absf(h.position.y - gy) >= 0.35): print("[notice195] kid floor ", h.get("position", "none"), " vs ", gy)
	return not h.is_empty() and absf(h.position.y - gy) < 0.35

func _kid_drive(dt: float, pp: Vector3) -> void:
	var n: Node3D = kid.n if is_instance_valid(kid.n) else null
	var root: Node3D = kid.g.root if is_instance_valid(kid.g.root) else null
	if not is_instance_valid(n) or not is_instance_valid(root) or not n.is_inside_tree():
		kid = {}; return
	var w: Dictionary = kid.w
	w.h77 = Life77.now() + 0.3                     # holds life43's clip calls and crowd145's feet layer while we steer
	var loop_pos := n.position                    # life43 put the kid back on its loop this frame; that is home
	var cur: Vector3 = kid.pos
	var tgt := cur
	var spd := 0.0
	var lpp := root.global_transform.affine_inverse() * pp
	match kid.phase:
		"go":
			var dir := Vector3(vel.x, 0, vel.z)
			dir = dir.normalized() if dir.length() > 0.8 else (Vector3(cur.x - lpp.x, 0, cur.z - lpp.z)).normalized() * -1.0
			var want := lpp - dir * 2.2
			want.y = 0.0
			var lim := Vector2(want.x, want.z)
			var leash: float = float(kid.g.d.get("rad", 6.0)) + KID_LEASH
			if lim.length() > leash: want = Vector3(lim.normalized().x, 0, lim.normalized().y) * leash
			var gap := Vector2(lpp.x - cur.x, lpp.z - cur.z).length()
			var dist_home := Vector2(cur.x, cur.z).length()
			if t > kid.until or gap > 11.0 or dist_home >= leash - 0.3 or not kid.ok:
				if debug: print("[notice195] kid stops: time %s gap %.1f home %.1f leash %.1f clear %s" % [t > kid.until, gap, dist_home, leash, kid.ok], " ", kid.keys())
				_kid_wave(pp)
			elif gap > 2.0:
				tgt = want; spd = KID_SPEED
		"wave":
			if t > kid.until:
				kid.phase = "back"; stats.kid_back += 1
		"back":
			tgt = L1065.back(kid, cur, loop_pos) if L1065.ON else loop_pos; spd = KID_SPEED
			if Vector2(loop_pos.x - cur.x, loop_pos.z - cur.z).length() < 0.25:
				# home: hand the kid back to its loop, running again
				w.h77 = 0.0
				n.position = loop_pos
				if is_instance_valid(kid.ap):
					(kid.ap as AnimationPlayer).play("run", 0.25); (kid.ap as AnimationPlayer).speed_scale = 0.95 * float(w.get("rate", 1.0))
				w.clip = "run"
				kid = {}
				return
	# move
	var mv := Vector3(tgt.x - cur.x, 0, tgt.z - cur.z)
	if spd > 0.0 and mv.length() > 0.05:
		var step := minf(mv.length(), spd * dt)
		var nxt := cur + mv.normalized() * step
		kid.probe = cur + mv.normalized() * minf(mv.length(), 1.0)     # checked in _physics_process (the space is only readable there)
		if kid.ok or kid.phase == "back":
			if L1065.ON and kid.phase == "go": L1065.out(kid, cur)
			kid.pos = nxt
			kid.yaw = float(kid.yaw) + clampf(angle_difference(float(kid.yaw), atan2(mv.x, mv.z)), -7.0 * dt, 7.0 * dt)
			_kid_play("run", clampf(step / dt / (5.0 * maxf(n.scale.x, 0.6)), 0.4, 1.6))
	elif kid.phase == "wave":
		kid.yaw = float(kid.yaw) + clampf(angle_difference(float(kid.yaw), float(kid.face)), -6.0 * dt, 6.0 * dt)
	else:
		kid.yaw = float(kid.yaw) + clampf(angle_difference(float(kid.yaw), atan2(lpp.x - cur.x, lpp.z - cur.z)), -5.0 * dt, 5.0 * dt)
		if kid.phase == "go": _kid_play("idle")
	n.position = Vector3(kid.pos.x, loop_pos.y, kid.pos.z)
	n.rotation.y = kid.yaw
