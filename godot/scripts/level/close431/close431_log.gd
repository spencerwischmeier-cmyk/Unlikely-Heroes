extends Node
## close431 logger (`--close431-log=<file>`): every physics tick, every live bot within NEAR (4 m across, 4 m up or down)
## of Vesk, and what it looks like up close. Cases, per bot kind (ticks while near, events = separate spells):
##   OVERLAP_VESK  its body inside Vesk's (across distance under the two radii less 0.15 m, heights overlapping)
##   OVERLAP_BOT   two near bots inside each other (across distance under 70 % of their radii added)
##   STUCK_VESK    moving into Vesk's capsule (a slide collision with him) and getting nowhere (< 0.15 m in 0.6 s),
##                 not in an attack state
##   JITTER        its travel turns round (speed > 0.6 m/s, heading against the one 0.1 s ago) 3+ times in 1.5 s
##   ORBIT         a full turn (360 deg) round Vesk within ORBIT_R without starting an attack
##   SNAP          the drawn body (model) turns more than 15 deg in one tick (> ~900 deg/s) while not dead/knocked
##   FREEZE_UPDOWN Vesk 1.5 m+ above or below it, 3.5 m or less across, and it hasn't moved 0.15 m in 1 s (not attacking)
##   THROUGH       a fuse/charge attack hit Vesk while another body stood between (not logged: see report)
## and while Vesk dashes or swings, which near bots his body passes through (DASH_THROUGH / SWING_OVERLAP).
## The SUM lines are per kind. `close431_sum.py` pools several logs.

const NEAR := 4.0
const ORBIT_R := 5.0
const R := { roller = 0.55, plated = 0.6, hornet = 0.45, crew_roller = 0.55, chief = 1.0, crew = 0.0, welder = 0.6, patch = 0.5, hoarder = 0.9 }
const VR := 0.4                 # Vesk's capsule radius
const ATTACK := ["fuse", "charge", "rev", "fan", "fan_wind", "dazed", "launched", "drop"]

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--close431-log"): return true
	return false

var path := "user://close431.log"
var f: FileAccess
var bt := {}          # bot id -> track
var cnt := {}         # kind -> case -> [ticks, events]
var near_t := {}      # kind -> ticks near
var t := 0.0
var player: Node3D

func _ready() -> void:
	process_physics_priority = 900      # after every bot's own move
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--close431-log="): path = a.get_slice("=", 1)
		if a.begins_with("--close431-trace="): trace = a.get_slice("=", 1)
		if a.begins_with("--close431-perch"): perch_at = float(a.get_slice("=", 1)) if a.contains("=") else 20.0
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("# close431 %s on=%s" % [Time.get_datetime_string_from_system(), str(preload("res://scripts/level/close431/close431.gd").ON)])

static func kind_of(b: Node) -> String:
	var k: String = b.kind() if b.has_method("kind") else "?"
	if k == "roller" and b.get("plated"): return "plated"
	return k

func _rad(k: String) -> float:
	return R.get(k, 0.55)

func _state(b: Node) -> String:
	for p in ["brain", "state"]:
		var s = b.get(p)
		if s is String: return s
	return ""

func _yaw(b: Node3D) -> float:
	# the drawn facing: a roller's / crew roller's / the Chief's cap (head), else the model
	var m: Node3D = b.get("cap") if b.get("cap") is Node3D else b.get("model") if b.get("model") is Node3D else b
	var fw := -m.global_basis.z; fw.y = 0
	if fw.length() < 0.2: fw = m.global_basis.x.cross(Vector3.UP)
	return atan2(fw.x, fw.z)

func _hit(k: String, c: String, b_id: int, on: bool) -> void:
	var tr: Dictionary = bt[b_id]
	var key := "on_" + c
	if not cnt.has(k): cnt[k] = {}
	if not cnt[k].has(c): cnt[k][c] = [0, 0, 0.0]
	if on:
		cnt[k][c][0] += 1
		if not tr.get(key, false):
			cnt[k][c][1] += 1
			var b: Node3D = instance_from_id(b_id)
			var pp := player.global_position
			var ex := ""
			if b is CharacterBody3D:
				for i in (b as CharacterBody3D).get_slide_collision_count():
					var co = (b as CharacterBody3D).get_slide_collision(i).get_collider()
					ex += " hit:%s" % (str(co.name) + "<" + str(co.get_parent().name) if co is Node and co.get_parent() else str(co))
			for p in ["committed", "detour_t", "backoff", "daze"]:
				if b.get(p) != null: ex += " %s:%s" % [p, str(b.get(p)).left(5)]
			f.store_line("%.2f %s %s %s d %.2f dy %.2f st %s v %.2f%s" % [t, c, k, str(b_id), Vector2(b.global_position.x - pp.x, b.global_position.z - pp.z).length(), b.global_position.y - pp.y, _state(b), Vector2(b.velocity.x, b.velocity.z).length() if b is CharacterBody3D else (b.get("velocity") as Vector3).length() if b.get("velocity") is Vector3 else 0.0, ex])
	tr[key] = on

func _physics_process(dt: float) -> void:
	t += dt
	if player == null or not is_instance_valid(player):
		player = Game.player
		if player == null: return
	if perch_at > 0.0 and t >= perch_at and not perched: _perch()
	var pp := player.global_position
	var dash: bool = player.get("dash_t") is float and float(player.get("dash_t")) > 0.0
	var swing: bool = player.get("melee_t") is float and float(player.get("melee_t")) > 0.0
	var near: Array = []
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or not (b as Node3D).is_inside_tree() or b.get("model") == null and not (b is CharacterBody3D): continue
		var bp := (b as Node3D).global_position
		var dh := Vector2(bp.x - pp.x, bp.z - pp.z).length()
		var dy := bp.y - pp.y
		var id := b.get_instance_id()
		if not bt.has(id): bt[id] = {"hist": [], "rev": [], "orb": 0.0, "oa": INF, "yaw": INF}
		var tr: Dictionary = bt[id]
		var k := kind_of(b)
		if k == "crew": continue
		var st := _state(b)
		var v: Vector3 = b.velocity if b is CharacterBody3D else (b.get("velocity") if b.get("velocity") is Vector3 else Vector3.ZERO)
		var hv := Vector2(v.x, v.z)
		# history (0.1 s steps of heading, 1 s of position)
		tr.hist.append([t, bp, hv]); while tr.hist.size() > 0 and t - tr.hist[0][0] > 1.05: tr.hist.pop_front()
		var yaw := _yaw(b)
		var dyaw := absf(angle_difference(tr.yaw, yaw)) if tr.yaw != INF else 0.0
		tr.yaw = yaw
		# orbit: angle swept round Vesk while within ORBIT_R, reset by an attack or by leaving
		var a := atan2(bp.z - pp.z, bp.x - pp.x)
		if dh < ORBIT_R and absf(dy) < 3.0 and not st in ATTACK:
			if tr.oa != INF: tr.orb += angle_difference(tr.oa, a)
			tr.oa = a
		else: tr.orb = 0.0; tr.oa = INF
		var is_near := dh < NEAR and absf(dy) < NEAR
		if not is_near:
			for c in ["OVERLAP_VESK", "STUCK_VESK", "JITTER", "SNAP", "FREEZE_UPDOWN", "OVERLAP_BOT", "DASH_THROUGH", "SWING_OVERLAP"]: tr["on_" + c] = false
			continue
		near.append(b)
		if trace != "" and k == trace and b is CharacterBody3D:
			f.store_line("T %.2f %s p %s v %s wall %s n %s hold %s" % [t, str(id).right(4), str(bp.snapped(Vector3.ONE * 0.01)), str(v.snapped(Vector3.ONE * 0.01)), str((b as CharacterBody3D).is_on_wall()), str((b as CharacterBody3D).get_wall_normal().snapped(Vector3.ONE * 0.01)), str(b.get_meta("c431", {}).get("until", 0.0) > Time.get_ticks_msec() / 1000.0)])
		near_t[k] = near_t.get(k, 0) + 1
		var r := _rad(k)
		var inside := dh < r + VR - 0.15 and dy > -1.0 - (r if k in ["hornet"] else 0.0) and dy < 1.6
		_hit(k, "OVERLAP_VESK", id, inside and not dash and not swing)
		_hit(k, "DASH_THROUGH", id, inside and dash)
		_hit(k, "SWING_OVERLAP", id, inside and swing)
		# stuck on his capsule
		var on_vesk := false
		if b is CharacterBody3D:
			for i in (b as CharacterBody3D).get_slide_collision_count():
				if (b as CharacterBody3D).get_slide_collision(i).get_collider() == player: on_vesk = true
		var moved := 9.0
		var moved1 := 9.0
		if tr.hist.size() > 0:
			var old_i := 0
			for i in tr.hist.size():
				if t - tr.hist[i][0] <= 0.62: old_i = i; break
			moved = ((tr.hist[old_i][1] as Vector3) - bp).length()
			moved1 = ((tr.hist[0][1] as Vector3) - bp).length() if t - tr.hist[0][0] > 0.95 else 9.0
		if on_vesk: tr["vesk_t"] = t
		_hit(k, "STUCK_VESK", id, t - float(tr.get("vesk_t", -9.0)) < 0.2 and moved < 0.15 and t - tr.hist[0][0] > 0.6 and not st in ATTACK)
		# jitter: heading reversals
		var prev_hv := Vector2.ZERO
		for h in tr.hist:
			if t - h[0] >= 0.1: prev_hv = h[2]
		if hv.length() > 0.6 and prev_hv.length() > 0.6 and hv.dot(prev_hv) < -0.3 * hv.length() * prev_hv.length() and t - float(tr.get("last_rev", -9.0)) > 0.12:
			tr.rev.append(t); tr["last_rev"] = t
		while tr.rev.size() > 0 and t - tr.rev[0] > 1.5: tr.rev.pop_front()
		_hit(k, "JITTER", id, tr.rev.size() >= 3)
		_hit(k, "SNAP", id, dyaw > deg_to_rad(15.0) and float(b.get("knocked_t") if b.get("knocked_t") is float else 0.0) <= 0.0 and float(b.get("stun") if b.get("stun") is float else 0.0) <= 0.0)
		if absf(tr.orb) >= TAU:
			_hit(k, "ORBIT", id, true); tr.orb = 0.0; tr["on_ORBIT"] = false
		_hit(k, "FREEZE_UPDOWN", id, absf(dy) > 1.5 and dh < 3.5 and moved1 < 0.15 and not st in ATTACK)
	# bots inside each other (each bot once a tick: inside any other near bot)
	var ins := {}
	for i in near.size():
		for j in range(i + 1, near.size()):
			var a: Node3D = near[i]; var b2: Node3D = near[j]
			var d := Vector2(a.global_position.x - b2.global_position.x, a.global_position.z - b2.global_position.z).length()
			if d < 0.7 * (_rad(kind_of(a)) + _rad(kind_of(b2))) and absf(a.global_position.y - b2.global_position.y) < 1.0:
				ins[a.get_instance_id()] = true; ins[b2.get_instance_id()] = true
	for a in near:
		_hit(kind_of(a), "OVERLAP_BOT", a.get_instance_id(), ins.has(a.get_instance_id()))

## `--close431-perch[=s]` (test driver, idle runs): at s game seconds (default 20) Vesk is put up on something 1.8-4.5 m
## above the floor within 2-6 m of where he stands (a stall roof, crates, a ledge), to see what the bots below do.
var perch_at := -1.0
var trace := ""
var perched := false
func _perch() -> void:
	perched = true
	var space := player.get_world_3d().direct_space_state
	var pp := player.global_position
	for r: float in [2.5, 3.5, 4.5, 5.5, 7.0, 8.5, 10.0]:
		for i in 16:
			var a := TAU * i / 16.0
			var o: Vector3 = pp + Vector3(cos(a), 0, sin(a)) * r
			var q := PhysicsRayQueryParameters3D.create(o + Vector3(0, 6.0, 0), o + Vector3(0, -0.5, 0)); q.collision_mask = 1
			var h := space.intersect_ray(q)
			if h.is_empty() or h.normal.y < 0.8: continue
			var y: float = h.position.y - pp.y
			if y < 1.5 or y > 5.0: continue
			# room to stand: a capsule's worth of head room and a little floor all round
			var ok := true
			for d: Vector3 in [Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)]:
				var q2 := PhysicsRayQueryParameters3D.create(h.position + d + Vector3(0, 0.5, 0), h.position + d + Vector3(0, -0.3, 0)); q2.collision_mask = 1
				if space.intersect_ray(q2).is_empty(): ok = false
			var q3 := PhysicsRayQueryParameters3D.create(h.position + Vector3(0, 0.1, 0), h.position + Vector3(0, 2.0, 0)); q3.collision_mask = 1
			if not space.intersect_ray(q3).is_empty(): ok = false
			if not ok: continue
			player.global_position = h.position + Vector3(0, 0.05, 0); player.velocity = Vector3.ZERO
			f.store_line("# perch at %s, %.1f m up" % [str(h.position), y])
			return
	f.store_line("# perch: no spot")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE: _sum()

func _exit_tree() -> void:
	_sum()

var summed := false
func _sum() -> void:
	if f == null or summed: return
	summed = true
	f.store_line("# player %s bots seen %d" % [str(player != null), bt.size()])
	var hz := float(Engine.physics_ticks_per_second)
	for k in near_t:
		var line := "SUM %s near_s %.1f" % [k, near_t[k] / hz]
		for c in ["OVERLAP_VESK", "OVERLAP_BOT", "STUCK_VESK", "JITTER", "ORBIT", "SNAP", "FREEZE_UPDOWN", "DASH_THROUGH", "SWING_OVERLAP"]:
			var e: Array = cnt.get(k, {}).get(c, [0, 0])
			line += " %s %.2f/%d" % [c, e[0] / hz, e[1]]
		f.store_line(line)
	f.flush()
