extends Node
## w652 (2026-12-22, `--no-w652` = off, PC only): the people at life43's spots (Dock Plaza, Cargo Docks) have small habits in
## calm times. They stood in idle / look / wave loops. No new models, clips, voices or places: a pose layer (pose_mod.gd)
## puts a hand somewhere on top of the clip they already play, and the sit clips are sitlean373's.
##   chat     one checks a watch; one points at something in the sky (a ship climbing out, a sky car) and the other looks up too
##   vendor   leans on the counter with both hands; checks a watch
##   sweeper  stops and rests both hands on the broom
##   ladder   between hammering: a hand over the eyes at the sky, a look at the watch
##   fisher   sits down on an upturned bucket (life43's own bucket mesh) for a while, gets up again
##   hoist    the signaller points at the swinging crate, checks a watch
## Fixed on the way, since the hands made it plain (`--no-w652` brings them back):
##   the broom was held upside down in the air with its brush at waist height: the brush is on the floor, in both hands
##   the fisher's rod pointed backwards, away from its line: it points out over the water, in the hand
## Gives way at once to the panic, bots near, life77's greetings and ducks. No habit starts with Vesk within NEAR.
## Rules: own RNG (never the shared one); records keyed by instance id; a person's life43 record (`it`) only gets `h77`, the
## hold life77 already uses, so life43, talk399 and vend227 leave the clip alone meanwhile.
## Cost: a list twice a second, per-frame work only for people in a habit or holding a tool within REACH.
## `--w652-log` prints each habit; `--w652-test` is the check (w652_test.gd).

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const L77 := preload("res://scripts/level/life77/life77.gd")
const Props := preload("res://scripts/level/life/life_props.gd")
const Mod := preload("res://scripts/level/w652/pose_mod.gd")
const Poses := preload("res://scripts/level/w652/poses.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-w652")
static var inst: Node = null
## t859 (`--no-t859`): g652 hangs the broom from its pivot another way and holds it in both hands. Moving the pivot here as well
## put the brush 0.8 m under the ground, so where g652 has the broom a rest only stops the sweeping.
static var T859: bool = not OS.get_cmdline_user_args().has("--no-t859")
static func g652_has(r: Dictionary) -> bool: return T859 and r.k == "sweep" and (r.n as Node3D).has_meta("g652")

const REACH := 38.0                 # m from Vesk
const NEAR := 3.5
const MAX := 4                      # habits under way at once (sitting and leaning count too)
const GAP := Vector2(9.0, 24.0)     # s between one person's habits
const BOT_R := 26.0
## kind of spot -> [habit, weight] ...
const DO := {
	chat = [["watch", 1.0], ["point", 1.0]], vendor = [["counter", 2.0], ["watch", 1.0]], sweep = [["broom", 1.0]],
	ladder = [["shade", 1.0], ["watch", 1.0]], fisher = [["sit", 1.0]], hoist = [["crate", 1.5], ["watch", 1.0]] }
const DUR := { watch = Vector2(2.2, 3.0), point = Vector2(3.2, 4.6), gaze = Vector2(3.0, 4.0), shade = Vector2(2.6, 4.0), crate = Vector2(3.0, 4.5),
	counter = Vector2(9.0, 18.0), broom = Vector2(7.0, 13.0), sit = Vector2(28.0, 55.0) }
const FAST := 4.0                   # 1/s, how quickly a hand goes up; a habit cut short comes down at twice that

var l43: Node = null
var l107: Node = null
var people := {}                    # node's instance id -> record (see _add)
var t := 0.0
var _scan := 0.0
var _last := -9.0
var _bots: Array = []
var auto := true                    # w652_test.gd starts habits itself
var extra_bots: Array = []          # w652_test.gd: places that count as a bot
var rng := RandomNumberGenerator.new()
var log_on := OS.get_cmdline_user_args().has("--w652-log") or OS.get_cmdline_user_args().has("--w652-test")
var stats := {people = 0, started = {}, cut = 0, max_on = 0, us = 0, frames = 0}

func _ready() -> void:
	inst = self
	rng.seed = 652
	process_priority = 103          # after life43 / life77 (0), life107 (100), closeup392 (101) and talk399 (102)

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	if not log_on: _tick(dt); return
	var u := Time.get_ticks_usec()
	_tick(dt)
	stats.us += Time.get_ticks_usec() - u; stats.frames += 1
	if stats.frames % 1800 == 0: print("[w652] %.1f us a frame, %s" % [stats.us / 1800.0, stats]); stats.us = 0

func _tick(dt: float) -> void:
	dt = F887.cap(dt)
	t += dt
	if l43 == null or not is_instance_valid(l43):
		l43 = get_parent().get_node_or_null("Life43")
		if l43 == null: return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.5
		_find(pp)
	var cam := get_viewport().get_camera_3d()
	for id in people:
		var r: Dictionary = people[id]
		if not r.near or not is_instance_valid(r.n): continue
		if r.h == "" and r.w <= 0.0 and not r.turned and r.sat == "":      # nothing under way: only a tool to hold, for whoever is in the picture
			if r.k != "sweep" and r.k != "fisher": continue
			if float(r.rest) <= 0.0 and cam != null and not cam.is_position_in_frustum((r.n as Node3D).global_position + Vector3(0, 0.8, 0)): continue
		if r.sat == "on" and r.w >= 1.0 and not r.cut and r.t < r.dur - 1.0 and (Engine.get_process_frames() + int(id)) % 6 != 0: r.t += dt; continue      # sitting still
		_step(r, dt, pp)

# ------------------------------------------------------------------ who
func _find(pp: Vector3) -> void:
	for id in people.keys():
		if not is_instance_valid(people[id].n): people.erase(id)
	for g in l43.groups:
		if g.root == null or not is_instance_valid(g.root) or not (g.root as Node).is_inside_tree(): continue
		var k := String(g.d.k)
		if not DO.has(k): continue
		var near: bool = (g.root as Node3D).global_position.distance_to(pp) < REACH
		var who: Array = g.p.who if k == "chat" else [g.p.sig if k == "hoist" else g.p.who]
		var ids: Array = []
		for it in who:
			if it.ap == null: continue
			var id: int = (it.node as Node3D).get_instance_id()
			ids.append(id)
			if not people.has(id): _add(it, g, k)
			people[id].near = near
			people[id].calm = bool(g.built_calm)
		if ids.size() == 2:
			for i in 2: people[ids[i]].mate = ids[1 - i]
	stats.people = people.size()
	_bots = extra_bots.duplicate()
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead"): _bots.append((b as Node3D).global_position)
	# start something?
	var on := 0
	for id in people: if people[id].h != "": on += 1
	stats.max_on = maxi(stats.max_on, on)
	if not auto or on >= MAX or t - _last < 1.2: return
	var ids2 := people.keys()
	var at := rng.randi() % maxi(ids2.size(), 1)
	for i in ids2.size():
		var r: Dictionary = people[ids2[(i + at) % ids2.size()]]
		if r.near and t >= r.next and can(r, pp):
			start(r, _choose(r)); return

func _add(it: Dictionary, g: Dictionary, k: String) -> void:
	var n: Node3D = it.node
	var r := {n = n, m = n.get_child(0), it = it, p = g.p, root = g.root, k = k, mod = null, h = "", t = 0.0, dur = 0.0, w = 0.0, cut = false, last = "",
		next = t + rng.randf_range(1.5, GAP.y), yaw0 = n.rotation.y, yaw = n.rotation.y, yaw_to = n.rotation.y, turned = false, at = Vector3.INF, mate = 0, near = true, calm = true,
		tool = 0.0, held = 0.0, sat = "", st = 0.0, sit_at = Vector3.ZERO, stool = null, rig = null, rest = 0.0}
	people[n.get_instance_id()] = r
	if k == "fisher":
		_rod(r)
		if _mod(r): _seat(r)
	if k == "sweep": r.rest = 0.0; r.rig = false

func _mod(r: Dictionary) -> bool:
	if r.mod != null and is_instance_valid(r.mod): return r.mod.ok
	var sks: Array = (r.n as Node).find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return false
	r.mod = Mod.new(); r.mod.name = "W652"
	(sks[0] as Node).add_child(r.mod)
	r.mod.fat = Poses.FAT.get(String(r.it.sp), 0.0)
	return r.mod.setup()

## life107's record of this person (its gaze and talking hand rest during a habit), or {} (sweepers and fishers have none)
func _rig(r: Dictionary) -> Dictionary:
	if l107 == null or not is_instance_valid(l107): l107 = get_parent().get_node_or_null("Life107")
	if l107 != null:
		for q in l107.rigs: if is_same(q.n, r.n): return q
	return {}

# ------------------------------------------------------------------ may they, and what
func _reacting(r: Dictionary) -> bool:
	var c: Dictionary = (r.n as Node).get_meta("c77", {})
	if String(c.get("kind", "")) != "": return true
	return float(r.it.get("h77", 0.0)) > maxf(L77.now(), float(r.held) + 0.01)      # held by someone else

func _danger(r: Dictionary) -> bool:
	if not r.calm: return true
	var q: Vector3 = (r.n as Node3D).global_position
	for b in _bots: if (b as Vector3).distance_squared_to(q) < BOT_R * BOT_R: return true
	return false

func can(r: Dictionary, pp: Vector3) -> bool:
	if r.h != "" or r.w > 0.01 or r.turned or _danger(r) or _reacting(r) or Game.input_locked: return false
	if not (r.n as Node3D).is_visible_in_tree() or (r.n as Node3D).global_position.distance_to(pp) < NEAR: return false
	if r.k == "ladder" and int(r.p.mode) == 1: return false                # hammering
	if r.k == "vendor" and not String(r.it.clip) in ["idle", "look"]: return false
	return true

func _choose(r: Dictionary) -> String:
	var sum := 0.0
	var o: Array = (DO[r.k] as Array).filter(func(e): return e[0] != r.last or (DO[r.k] as Array).size() == 1)
	for e in o: sum += float(e[1])
	var x := rng.randf() * sum
	for e in o:
		x -= float(e[1])
		if x <= 0.0: return e[0]
	return o[0][0]

func start(r: Dictionary, h: String, at := Vector3.INF) -> void:
	if not _mod(r): r.next = INF; return
	if h in ["point", "shade"] and at == Vector3.INF: at = sky_point(r)
	r.h = h; r.last = h; r.t = 0.0; r.cut = false; r.at = at
	r.dur = rng.randf_range(DUR[h].x, DUR[h].y)
	_last = t
	stats.started[h] = int(stats.started.get(h, 0)) + 1
	if h != "sit" and not g652_has(r): l43._clip(r.it, "idle")
	if h == "broom" and not g652_has(r):                                         # crowd145 has him in a slow walk behind life43's back
		var ap: AnimationPlayer = r.it.ap
		r.back = String(ap.current_animation); r.back_sp = ap.speed_scale
		if r.back != "idle": ap.play("idle", 0.4); ap.speed_scale = r.it.rate
	var q := _rig(r)
	r.rig = q if not q.is_empty() else null
	r.yaw = (r.n as Node3D).rotation.y; r.yaw_to = r.yaw0
	if at != Vector3.INF and r.k in ["chat", "ladder"]:
		# the body comes part of the way round, so that the arm goes out past the face and not across it
		var d: Vector3 = at - (r.n as Node3D).global_position
		var az := atan2(d.x, d.z) - ((r.n as Node3D).get_parent() as Node3D).global_rotation.y
		var off := angle_difference(r.yaw0, az + (0.5 if h == "point" else 0.0))
		r.yaw_to = r.yaw0 + clampf(off, -1.4, 1.4) * (1.0 if h != "gaze" else 0.55)
		r.turned = true
	if h == "sit": _sit(r)
	if h == "point" and people.has(r.mate):
		r.call_t = 0.7                                       # the other one looks up a moment later
	if log_on: print("[w652] t %.1f %s at %s: %s %.1f s%s" % [t, r.k, (r.n as Node3D).global_position.snapped(Vector3.ONE * 0.1), h, r.dur, (" -> %s" % at.snapped(Vector3.ONE)) if at != Vector3.INF else ""])

## something up in the sky worth pointing at, seen from here: a ship climbing out or a sky car, else a bit of open sky
func sky_point(r: Dictionary) -> Vector3:
	var from: Vector3 = (r.n as Node3D).global_position + Vector3(0, 1.4, 0)
	var py: float = ((r.n as Node3D).get_parent() as Node3D).global_rotation.y + float(r.yaw0)
	var ok := func(q: Vector3) -> bool:
		var d := q - from
		var flat := Vector2(d.x, d.z).length()
		var el := atan2(d.y, maxf(flat, 0.1))
		return flat < 260.0 and el > 0.16 and el < 1.0 and absf(angle_difference(py, atan2(d.x, d.z))) < 1.9
	var tr: Node = get_parent().get_node_or_null("Panic/Traffic")
	if tr != null and (tr as Node3D).is_visible_in_tree():
		for s in tr.ships:
			if is_instance_valid(s.node) and (s.node as Node3D).visible and ok.call((s.node as Node3D).global_position): return (s.node as Node3D).global_position
		for i in mini(24, tr.cars.size()):
			var c: Dictionary = tr.cars[rng.randi() % tr.cars.size()]
			if c.mode != "lane": continue
			var q: Vector3 = tr._lane_xf(c).origin
			if ok.call(q): return q
	var a := py + rng.randf_range(-1.1, 1.1)
	return from + Vector3(sin(a), rng.randf_range(0.4, 0.75), cos(a)) * 80.0

# ------------------------------------------------------------------ per frame
func _step(r: Dictionary, dt: float, pp: Vector3) -> void:
	var n: Node3D = r.n
	if r.k == "sweep": _broom(r, dt)
	if r.h == "" and r.w <= 0.0 and not r.turned and r.sat == "":
		if r.k == "fisher" and _mod(r):
			r.mod.active = true; r.mod.w = 1.0; _rod_hand(r)
		elif r.k == "sweep" and not g652_has(r) and _mod(r):
			r.mod.active = true; r.mod.w = 1.0; _broom_hands(r)
		return
	var it: Dictionary = r.it
	var taken := _reacting(r)
	if r.h != "":
		r.t += dt
		if not r.cut and (taken or _danger(r)):
			r.cut = true; stats.cut += 1
		if r.get("call_t", 0.0) > 0.0 and not r.cut:
			r.call_t -= dt
			if r.call_t <= 0.0 and people.has(r.mate) and can(people[r.mate], pp): start(people[r.mate], "gaze" if rng.randf() < 0.65 else "shade", r.at)
	var live: bool = r.h != "" and not r.cut and r.t < r.dur
	# the clip is held for as long as the hand is up (and the body sat)
	if (live or r.w > 0.05 or r.sat != "") and not taken:
		r.held = L77.now() + 1.0
		it.h77 = r.held
	if r.sat != "": _sitting(r, live, dt)
	r.w = move_toward(r.w, 1.0 if live else 0.0, dt * (FAST if not r.cut else FAST * 2.0) * 0.5)
	# facing
	if r.turned:
		if taken: r.turned = false
		else:
			var want: float = r.yaw_to if live else r.yaw0
			r.yaw = lerp_angle(r.yaw, want, 1.0 - exp(-4.5 * dt))
			if not live and absf(angle_difference(r.yaw, r.yaw0)) < 0.01: r.yaw = r.yaw0; r.turned = false
			n.rotation.y = r.yaw
			if r.rig != null: r.rig.sy = r.yaw; r.rig.tgt = r.yaw; r.rig.w = n.rotation.y; r.rig.om = 0.0     # (life107 eases from here, not back)
	if r.rig is Dictionary:
		r.rig.gest_v = 0.0; r.rig.gest_t = maxf(float(r.rig.gest_t), 1.0)
		if not r.h in ["counter", "sit"]: r.rig.gv = false; r.rig.gn = false; r.rig.gt = maxf(float(r.rig.gt), 0.3)
	var m = r.mod
	if m != null and is_instance_valid(m):
		var k := smoothstep(0.0, 1.0, float(r.w))
		var h: String = r.h
		match h:
			"counter": _counter(r)
			"crate":
				var c: Node3D = r.p.crate
				Poses.apply(m, "point", r.t, c.global_position + Vector3(0, 0.5, 0) if is_instance_valid(c) else n.global_position + Vector3(0, 9, 0))
			"broom", "": pass
			"sit": pass
			_: Poses.apply(m, h, r.t, r.at)
		if r.k == "fisher": m.w = 1.0; _rod_hand(r)
		elif r.k == "sweep" and g652_has(r): m.w = 0.0
		elif r.k == "sweep": m.w = 1.0; _broom_hands(r)
		else: m.w = k
		m.active = m.w > 0.001
	if r.h != "" and not live and r.w <= 0.0 and r.sat == "":
		if r.h == "broom" and not g652_has(r) and not taken and String(r.back) != "idle" and (it.ap as AnimationPlayer).has_animation(r.back):
			(it.ap as AnimationPlayer).play(r.back, 0.3); (it.ap as AnimationPlayer).speed_scale = r.back_sp
		r.h = ""
		r.next = t + rng.randf_range(GAP.x, GAP.y)
		if not taken and float(it.get("h77", 0.0)) == float(r.held): it.h77 = 0.0
		r.held = 0.0; r.rig = null

# ------------------------------------------------------------------ the counter
func _counter(r: Dictionary) -> void:
	var m = r.mod
	var root: Node3D = r.root
	var x: float = (r.n as Node3D).position.x
	for i in 2:
		var side := 0.27 if i == 1 else -0.27
		m.arms[i] = {ref = "world", v = root.global_transform * Vector3(x + side, 0.9, -0.42), pole = Vector3(1.0, 0.1, -0.5), hand = Vector3(-0.25, -0.12, 1.0)}
	m.look = Vector3.INF; m.dip = -0.12; m.lean = 0.26 + 0.02 * sin(r.t * 0.9)

# ------------------------------------------------------------------ the broom
## life43 turns the broom's pivot at waist height with the brush on it: the pivot goes to the floor in front, tipped toward the
## sweeper, and swings with life43's own stroke; a rest stands it up (`rest` 0..1)
func _broom(r: Dictionary, dt: float) -> void:
	r.rest = move_toward(float(r.rest), 1.0 if r.h == "broom" and not r.cut and r.t < r.dur else 0.0, dt * 1.6)
	r.p.w652 = r.rest > 0.0
	if g652_has(r):
		if r.rest > 0.0: (r.p.piv as Node3D).rotation = (r.p.piv as Node3D).rotation.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * dt))
		return
	var e := smoothstep(0.0, 1.0, float(r.rest))
	var piv: Node3D = r.p.piv
	var s := sin(l43.t * 3.3) * (1.0 - e)
	piv.position = Vector3(s * 0.22, 0.115 + 0.03 * maxf(0.0, cos(l43.t * 3.3)) * (1.0 - e), lerpf(0.8, 0.46, e))
	piv.rotation = Vector3(lerpf(0.36, 0.5, e), 0.0, -s * 0.12)

func _broom_hands(r: Dictionary) -> void:
	var m = r.mod
	var br: Node3D = (r.p.piv as Node3D).get_child(0)
	var e := smoothstep(0.0, 1.0, float(r.rest))
	var y: float = _shoulder(r)
	var tr := br.global_transform
	m.arms[0] = {ref = "world", v = tr * Vector3(0, clampf(y * lerpf(0.62, 0.78, e), 0.45, 1.3), 0), pole = Vector3(1.0, -0.7, -0.2), hand = Vector3(-1.0, -0.5, 0.6)}
	m.arms[1] = {ref = "world", v = tr * Vector3(0, clampf(y * lerpf(0.84, 0.88, e), 0.55, 1.4), 0), pole = Vector3(1.0, -0.7, -0.2), hand = Vector3(-1.0, -0.3, 0.6)}
	m.look = Vector3.INF; m.lean = lerpf(0.08, 0.14, e); m.dip = lerpf(0.12, 0.0, e)

func _shoulder(r: Dictionary) -> float:
	if not r.has("sh"):
		var sk: Skeleton3D = r.mod.get_skeleton()
		r.sh = (r.n as Node3D).to_local(sk.global_transform * sk.get_bone_global_rest(r.mod.b.LeftArm).origin).y
	return r.sh

# ------------------------------------------------------------------ the rod, and a seat
func _rod(r: Dictionary) -> void:
	var rod: Node3D = (r.p.piv as Node3D).get_child(0)
	rod.rotation.y = PI

func _rod_hand(r: Dictionary) -> void:
	var m = r.mod
	m.arms = [{ref = "world", v = (r.p.piv as Node3D).global_position, pole = Vector3(1.0, -0.8, -0.2), hand = Vector3(-0.3, 0.2, 1.0)}, {}]
	m.look = Vector3.INF; m.lean = 0.0; m.dip = 0.0

const SEAT_R := 0.2
func _sit(r: Dictionary) -> void:
	var ap: AnimationPlayer = r.it.ap
	if not _seat(r): r.h = ""; r.next = INF; return
	r.sit_at = Vector3(0, -float(r.foot), -0.5 - float(r.hz))
	r.sat = "down"; r.st = 0.0
	ap.speed_scale = 1.0
	ap.play("sl/sit_down", 0.3); r.it.clip = "sl/sit_down"

## the sit clips and his seat, there from when the spot is built (it doesn't pop up when he sits)
func _seat(r: Dictionary) -> bool:
	var ap: AnimationPlayer = r.it.ap
	var path := "res://models/citizens/sitlean_%s.res" % String(r.it.sp)
	if not ap.has_animation_library(&"sl"):
		if not ResourceLoader.exists(path): return false
		ap.add_animation_library(&"sl", load(path))
	var lib := ap.get_animation_library(&"sl")
	var fit: Dictionary = (lib.get_meta("fit") as Dictionary).get("sit", {})
	if r.stool == null or not is_instance_valid(r.stool):
		# his hips over the middle of it, his weight on it, his feet where they stand
		var a := lib.get_animation("sit")
		var hz := 0.0
		var sk: Skeleton3D = r.mod.get_skeleton()
		for i in a.get_track_count():
			if a.track_get_type(i) == Animation.TYPE_POSITION_3D and String(a.track_get_path(i)).ends_with(":Hips"): hz = (r.m as Node3D).to_local(sk.global_transform * a.position_track_interpolate(i, 1.0)).z
		var under: PackedFloat32Array = fit.under
		var h := 0.0
		for i in under.size():
			var z := -1.0 + (i + 0.5) * 0.05
			if absf(z - hz) < SEAT_R and under[i] < 90.0: h = maxf(h, 0.0); h = minf(under[i], h) if h > 0.0 else under[i]
		var foot := 9.0                 # the clip's feet hang a little over the floor (made for a higher bench): all down by that
		for i in under.size(): foot = minf(foot, under[i])
		foot = clampf(foot, 0.0, 0.2)
		h = clampf(h - foot, 0.18, 0.42)
		var s := Props.bucket(); (r.root as Node3D).add_child(s)
		s.name = "W652Stool"
		s.rotation = Vector3(PI, 0.6, 0); s.scale = Vector3(1, h / 0.34, 1)
		s.position = (r.n as Node3D).position + Vector3(0, h, -0.5)
		r.stool = s; r.hz = hz; r.foot = foot
	return true

func _sitting(r: Dictionary, live: bool, dt: float) -> void:
	var ap: AnimationPlayer = r.it.ap
	var lib := ap.get_animation_library(&"sl")
	var fits: Dictionary = lib.get_meta("fit")
	var m: Node3D = r.m
	r.st += dt
	var e := 0.0
	match String(r.sat):
		"down":
			var ri: Vector2 = fits.sit_down.get("rise", Vector2(0.3, 2.1))
			e = smoothstep(ri.x, ri.y, r.st)
			if r.st >= lib.get_animation("sit_down").length - 0.3:
				r.sat = "on"; ap.play("sl/sit", 0.4); r.it.clip = "sl/sit"
		"on":
			e = 1.0
			if not live:
				var q := 2.2 if r.cut else 1.0
				r.sat = "up"; r.st = 0.0; r.q = q
				ap.play("sl/sit_up", 0.25, q); r.it.clip = "sl/sit_up"
		"up":
			var ru: Vector2 = fits.sit_up.get("rise", Vector2(0.5, 2.3))
			e = 1.0 - smoothstep(ru.x, ru.y, r.st * float(r.q))
			if r.st * float(r.q) >= lib.get_animation("sit_up").length - 0.05:
				r.sat = ""; e = 0.0
				ap.speed_scale = 1.0; ap.play("idle", 0.3); r.it.clip = "idle"
	m.position = (r.sit_at as Vector3) * e
	# the rod's grip comes down with him
	(r.p.piv as Node3D).position = Vector3(0.28, 0.85, 0.3).lerp(Vector3(0.24, 0.62, 0.16), e)
