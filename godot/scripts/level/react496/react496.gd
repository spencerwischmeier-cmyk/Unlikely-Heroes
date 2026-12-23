extends Node
## react496 (H345, level 1, PC tier): the city is used, and answers. `--no-react496` = off (phones: off).
## Report: /mnt/project-files/manager/react496/report.md. Follows react495 (soft and hanging things).
##
##   PIPES     a shot or a wrench on a wall pipe: it clanks and a thin jet of steam hisses out of the spot for a second (shorter
##             in a fight). The forge press's gauge needle jumps with its pipe; the dock standpipe's valve wheel spins and it
##             spits; a conduit run throws a few sparks
##   VENTS     louvres buzz in their frame and cough out a breath of steam
##   SHUTTERS  window shutters swing off the wall and bang back; the slats of Depot 7's bay doors rattle
##   BIN       its lid hops and clatters back
##   BELL      the plaza clock tower's bell rings and swings when a shot finds it
##   BEADS     a bead curtain hangs in the Market Terrace arch, long at the posts and high in the middle; it parts round Vesk
##             (react495's touch push) and clicks as he goes through
##   BIRDS     birds too far off to take flight (birds377) hop and turn to look at a hard landing, a dash or a hit
## Vesk's landings and dashes set off what stands beside him, more softly. Vending machines, small bells and puddles already
## answered (react44, react73, water351) and are left alone.
## Existing sounds and effects only. No colliders, lights or instance uniforms; no cover, route, reward or damage changes.
## `--no-react496-pipes|vents|shutters|bin|bell|beads|birds` = off one by one; `--react496-log`; `--react496-test`;
## `--react496-cost`; `--react496-shots=<prefix>`.
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const Device := preload("res://scripts/device.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const REC := preload("res://scripts/level/react496/react496_rec.gd")
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const A4 := preload("res://scripts/level/env402/env402_air.gd")
const R495 := preload("res://scripts/level/react495/react495.gd")
const B377 := preload("res://scripts/level/birds377/birds377.gd")
const B394 := preload("res://scripts/level/break394/break394.gd")
const L64 := preload("res://scripts/level/look64/look64.gd")

const READY_F := 430             # the areas, the batcher and the env rounds have placed everything by now
const SLICE_US := 350
const NEAR_R := 9.0              # m: his landings and dashes look this far
const JETS := 3

static func on() -> bool: return not REC.OFF and not Device.phone()
static func part(n: String) -> bool: return on() and not OS.get_cmdline_user_args().has("--no-react496-" + n)

var L: Node
var log_on := OS.get_cmdline_user_args().has("--react496-log")
var stats := { ready = false, shots = 0, answers = 0, jets = 0, hops = 0, brushes = 0 }
var kicked := {}                  # kind -> answers so far
var things: Array = []            # { kind, a, b (a segment), r, n (out of the wall), cd, t, amp, live, ps: [[MultiMesh, index, transform]] }
var live: Array = []
var _frames := 0
var _clock := 0.0                 # s: a thing with cd > _clock is still busy with its last answer
var _walk: RefCounted = null
var _mms := {}                    # batch key -> the MultiMeshInstance3Ds made from it
var _doors: Array = []
var _bell_host: Node = null
var _jets: Array = []             # { node, t }
var _hops: Array = []             # { b, t, base }
var _was_ground := true
var _was_dash := false
var _vy := 0.0
var _swing_prev := 0.0
var _voice_f := -1
var beads: MeshInstance3D = null
var _bead_box := AABB()
var _bead_cd := 0.0
const O633 := preload("res://scripts/level/o633/o633.gd")
const STAMP_NO := ["bell", "pipe", "conduit", "valve", "gauge"]
const O714 := preload("res://scripts/level/o714/o714.gd")
var _mid := PackedVector3Array()      # o714: per thing: the middle of it, and how far from there a blow can still reach it (squared)
var _far2 := PackedFloat64Array()
var _soft: Array = []          # o633: the things a stamp or a dash can shake, sorted out once (asked every frame of a dash)
var us := 0

func _ready() -> void:
	REC.inst = self
	process_priority = 241        # after the scripts that pose the bell, the birds and the doors
	if part("beads"): _make_beads()

func _exit_tree() -> void:
	if REC.inst == self: REC.inst = null
	if log_on: print("[react496] totals ", stats, " ", kicked)

# ------------------------------------------------------------------ what is there
func _visit(d: Node) -> void:
	if d is MultiMeshInstance3D:
		var nm := String(d.name)
		if nm.begins_with("E361_") and d.has_meta("xforms"):
			var k := nm.substr(5)
			if not _mms.has(k): _mms[k] = []
			_mms[k].append(d)
	elif d.get_script() != null:
		if "cranes" in d and "belts" in d and "doors" in d and d.doors is Array: _doors = d.doors
		elif "bell" in d and "ring" in d and "clock_hands" in d: _bell_host = d

func _thing(kind: String, a: Vector3, b: Vector3, r: float, n: Vector3, ps := []) -> Dictionary:
	var e := { kind = kind, a = a, b = b, r = r, n = n, cd = 0.0, t = 0.0, amp = 0.0, live = false, ps = ps }
	things.append(e)
	return e

## the batch instance a noted piece became: [MultiMesh, index, transform], or [] if it isn't drawn
func _piece(g: Array) -> Array:
	for mi in _mms.get(String(g[1]).replace("|", "_").validate_node_name(), []):
		if not is_instance_valid(mi) or mi.multimesh == null: continue
		var i: int = (mi.get_meta("xforms") as Array).find(g[2])
		if i >= 0 and i < mi.multimesh.instance_count: return [mi.multimesh, i, g[2]]
	return []

func _collect() -> void:
	var by := {}
	for g in REC.rec.values():
		if not by.has(g[0]): by[g[0]] = []
		var p := _piece(g)
		if not p.is_empty(): by[g[0]].append(p)
	_mms.clear()
	if part("pipes"):
		for p in by.get("pipe_", []): _pipe(p, "pipe")
		for p in by.get("pipeh_", []): _pipe(p, "conduit")
		for p in by.get("sp_wheel", []):
			var x: Transform3D = p[2]
			_thing("valve", x.origin - Vector3(0, 0.7, 0), x.origin + Vector3(0, 0.15, 0), 0.4, x.basis.y.normalized(), [p])
		for p in by.get("gauge_needle", []):
			for q in by.get("gauge_rim", []):
				var c: Vector3 = (q[2] as Transform3D).origin
				if c.distance_to((p[2] as Transform3D).origin) < 0.4:
					var e := _thing("gauge", c - Vector3(0, 0.9, 0), c, 0.45, (q[2] as Transform3D).basis.y.normalized(), [p]); e.c = c
	if part("vents"):
		for p in by.get("ventbox", []):
			var x: Transform3D = p[2]
			var ps: Array = []
			for k in ["ventframe", "ventslat"]:
				for q in by.get(k, []): if (q[2] as Transform3D).origin.distance_to(x.origin) < x.basis.y.length() * 0.75: ps.append(q)
			_thing("vent", x.origin, x.origin, x.basis.x.length() * 0.75, x.basis.z.normalized(), ps)
		for w in L64._placed.get("vent", []): _thing("vent", w + Vector3(0, 0.9, 0), w + Vector3(0, 1.7, 0), 0.5, Vector3.ZERO)
	if part("shutters"):
		var sh: Array = by.get("shut", [])        # the kit adds them left, right, left, right
		for i in sh.size():
			var x: Transform3D = sh[i][2]
			var j := i ^ 1
			if j >= sh.size(): continue
			var inward: Vector3 = ((sh[j][2] as Transform3D).origin - x.origin).normalized()
			var ps: Array = [sh[i]]
			for q in by.get("shutslat", []):
				var d: Vector3 = (q[2] as Transform3D).origin - x.origin
				if absf(d.y) < x.basis.y.length() * 0.5 and Vector2(d.x, d.z).length() < 0.2: ps.append(q)
			var h := Vector3(0, x.basis.y.length() * 0.3, 0)
			var e := _thing("shutter", x.origin - h, x.origin + h, 0.5, x.basis.z.normalized(), ps)
			e.hinge = x.origin + inward * x.basis.x.length() * 0.5 - e.n * x.basis.z.length() * 0.5
			e.sgn = signf(Vector3.UP.cross(-inward).dot(e.n))
		for w in L64._placed.get("shutter", []): _thing("shutter", w + Vector3(0, 1.3, 0), w + Vector3(0, 2.5, 0), 0.95, Vector3.ZERO)
		for d in _doors:
			if not String(d.id).begins_with("bay") or not is_instance_valid(d.node): continue
			var kids: Array = []
			var box := AABB((d.node as Node3D).global_position, Vector3.ZERO)
			for c in d.node.get_children():
				if not c is MeshInstance3D: continue
				box = box.merge(c.global_transform * c.get_aabb())
				if c.find_children("*", "CollisionObject3D", true, false).is_empty(): kids.append([c, c.position])     # the solid slab never moves
			var e := _thing("bay", box.position, box.end, 0.4, Vector3.RIGHT if box.size.x < box.size.z else Vector3.BACK)
			e.kids = kids; e.node = d.node; e.box = AABB(box.position - (d.node as Node3D).global_position, box.size)
	if part("bin"):
		for p in by.get("bin_lid", []):
			var o: Vector3 = (p[2] as Transform3D).origin
			_thing("bin", o - Vector3(0, 0.7, 0), o, 0.5, Vector3.UP, [p])
	if part("bell") and _bell_host != null and is_instance_valid(_bell_host) and _bell_host.bell is Node3D:
		var c: Vector3 = (_bell_host.bell as Node3D).global_position - Vector3(0, 0.3, 0)
		_thing("bell", c, c, 2.9, Vector3.ZERO)      # the bell hangs between four stone piers: a hit on those counts
	_soft = things.filter(func(e: Dictionary) -> bool: return not e.kind in STAMP_NO)
	_mid.clear(); _far2.clear()
	for e in things:      # o714: a ball round each: outside it a blow can't reach the thing (the bay doors move: always looked at)
		_mid.append((e.a + e.b) * 0.5)
		_far2.append(INF if e.has("box") else pow((e.a as Vector3).distance_to(e.b) * 0.5 + float(e.r) + 0.01, 2.0))
	stats.ready = true
	if log_on: print("[react496] ready at frame ", _frames, ": ", counts())

func _pipe(p: Array, kind: String) -> void:
	var x: Transform3D = p[2]
	var h := x.basis.y * 0.5
	var out: Vector3 = (x.basis.z if kind == "pipe" else -x.basis.z).normalized()
	_thing(kind, x.origin - h, x.origin + h, x.basis.x.length() * 0.5 + 0.28, out)

func counts() -> Dictionary:
	var o := {}
	for e in things: o[e.kind] = int(o.get(e.kind, 0)) + 1
	return o

# ------------------------------------------------------------------ what Vesk does
## the nearest point of a thing to p
func _nearest(e: Dictionary, p: Vector3) -> Vector3:
	if e.has("box"):
		var b := AABB((e.box as AABB).position + (e.node as Node3D).global_position, (e.box as AABB).size) if is_instance_valid(e.node) else AABB(Vector3.INF, Vector3.ZERO)
		return p.clamp(b.position, b.end)
	if e.a == e.b: return e.a
	return Geometry3D.get_closest_point_to_segment(p, e.a, e.b)

## a shot hit the world at p (weapon_feel.impact)
func shot(p: Vector3, n: Vector3) -> void:
	if not stats.ready: return
	stats.shots += 1
	_strike(p, 1.0, n)
	_birds(p, 6.0, 11.0)

## the thing nearest to a blow at p answers it (one blow, one thing)
func _strike(p: Vector3, power: float, n: Vector3) -> void:
	var best = null; var bd := INF; var bq := p
	var kept: bool = O714.ON and _mid.size() == things.size()
	for i in things.size():
		if kept and _mid[i].distance_squared_to(p) > _far2[i]: continue
		var e: Dictionary = things[i]
		var q := _nearest(e, p)
		var d := q.distance_to(p) / float(e.r)
		if d < 1.0 and d < bd: bd = d; best = e; bq = q
	if O714.CHECK:
		var was = null; var wd := INF
		for e in things:
			var d := _nearest(e, p).distance_to(p) / float(e.r)
			if d < 1.0 and d < wd: wd = d; was = e
		O714.note("struck", is_same(was, best), str(p))
	if best != null: _answer(best, bq, power, n)

func _near(p: Vector3, r: float, power: float) -> void:
	for e in (_soft if O633.ON else things):
		if e.cd > _clock or (not O633.ON and e.kind in STAMP_NO): continue      # a stamp doesn't burst a pipe
		var q := _nearest(e, p)
		if absf(q.y - p.y) < 3.0 and q.distance_to(p) < r: _answer(e, q, power, Vector3.ZERO)

func _voice(n: String, p: Vector3, db: float, pitch: float, gap: float) -> void:
	if _voice_f == _frames: return               # one new voice a frame
	if AE.play3(n, p, db, pitch, 0.06, gap): _voice_f = _frames

func _answer(e: Dictionary, at: Vector3, power: float, n: Vector3) -> void:
	if e.cd > _clock: return
	stats.answers += 1
	kicked[e.kind] = int(kicked.get(e.kind, 0)) + 1
	e.t = 0.0; e.amp = clampf(power, 0.2, 1.0) * (0.6 if Game.calm() else 1.0); e.cd = _clock + 0.35
	var out: Vector3 = e.n if e.n != Vector3.ZERO else n
	match String(e.kind):
		"pipe":
			e.cd = _clock + 4.0
			_steam(at + out * 0.12, (out + Vector3(0, 0.35, 0)).normalized(), 1.0)
			_voice("os_hiss", at, -11.0, 1.05, 0.3)
			for g in things: if g.kind == "gauge" and (g.c as Vector3).distance_to(at) < 5.0: g.cd = 0.0; _wake(g, 1.0)
		"valve":
			e.cd = _clock + 3.0; _wake(e, e.amp)
			_steam(e.b, (out + Vector3(0, 0.6, 0)).normalized(), 1.0)
			_voice("hz_vent_hiss", at, -10.0, 0.95, 0.3)
		"gauge":
			_wake(e, e.amp); _voice("armor_tink", at, -13.0, 1.2, 0.2)
		"conduit":
			e.cd = _clock + 1.2
			FX.sparks(at + n * 0.05, Color(1.0, 0.85, 0.5), 4, 3.0)
			_voice("armor_tink", at, -14.0, 0.85, 0.2)
		"vent":
			e.cd = _clock + 1.4; _wake(e, e.amp)
			if power > 0.6 and out != Vector3.ZERO: _steam(at + out * 0.36, (out + Vector3(0, 0.15, 0)).normalized(), 0.5)
			_voice("a35_rattle", at, -14.0 + 4.0 * power, 1.35, 0.25)
		"shutter":
			e.cd = _clock + 0.5; _wake(e, e.amp)
			_voice("impact_wood", at, -15.0 + 5.0 * power, 1.25, 0.2)
		"bay":
			e.cd = _clock + 0.5; _wake(e, e.amp); e.hit = at
			_voice("a35_rattle", at, -10.0 + 4.0 * power, 0.75, 0.25)
		"bin":
			e.cd = _clock + 1.2; _wake(e, e.amp)
			_voice("os_clank", at, -16.0 + 4.0 * power, 1.4, 0.3)
		"bell":
			e.cd = _clock + 1.6
			if is_instance_valid(_bell_host): _bell_host.ring = 1.0       # plaza_life swings it
			_voice("os_bell", at, 2.0, 0.62, 0.5)

func _wake(e: Dictionary, amp: float) -> void:
	e.amp = maxf(amp, 0.15); e.t = 0.0
	if not e.live: e.live = true; live.append(e)

## a thin jet out of the spot. In a fight it is a short spit, so it never hangs in front of a bot
func _steam(p: Vector3, d: Vector3, k: float) -> void:
	if _jets.size() < JETS: _jets.append({ node = _jet(), t = 0.0 })
	var s: Dictionary = _jets[0]
	for x in _jets: if float(x.t) < float(s.t): s = x
	var c: CPUParticles3D = s.node
	c.global_position = p; c.direction = d
	c.emitting = true; c.restart()
	s.t = (0.3 if B394.in_fight() else 1.1) * k
	stats.jets += 1

func _jet() -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.name = "R496_jet"
	var q := QuadMesh.new(); q.size = Vector2(0.42, 0.42); p.mesh = q
	p.material_override = A4.mat(false)          # env402's soft alpha billboard: not additive, nothing for the glow to pick up
	p.local_coords = false; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 48; p.lifetime = 0.7; p.spread = 6.0
	p.initial_velocity_min = 2.6; p.initial_velocity_max = 3.8; p.damping_min = 2.6; p.damping_max = 3.6
	p.gravity = Vector3(0, 1.1, 0)
	p.angle_min = -180.0; p.angle_max = 180.0
	var sc := Curve.new(); sc.max_value = 2.4; sc.add_point(Vector2(0, 0.3)); sc.add_point(Vector2(1, 2.2)); p.scale_amount_curve = sc
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.08, 0.5, 1.0])
	var c := Color(0.96, 0.97, 0.98)
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.62), Color(c, 0.26), Color(c, 0.0)]); p.color_ramp = g
	p.emitting = false
	add_child(p)
	return p

## birds between the distance that makes them fly and `r1` hop once and look round
func _birds(p: Vector3, r0: float, r1: float) -> void:
	var B = B377.inst
	if B == null or not is_instance_valid(B) or not part("birds"): return
	for b in B._near:
		if int(b.st) != B377.REST or not is_instance_valid(b.n): continue
		var d := (b.pos as Vector3).distance_to(p)
		if d < r0 or d > r1 or _hops.size() >= 6: continue
		var busy := false
		for h in _hops: if h.n == b.n: busy = true; break
		if busy: continue
		var to: Vector3 = p - b.pos
		b.yaw_to = atan2(to.x, to.z); b.idle_t = maxf(float(b.idle_t), 1.5)
		_hops.append({ b = b, n = b.n, t = -randf() * 0.18 })
		stats.hops += 1

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick(F887.cap(dt))
	us = Time.get_ticks_usec() - t0

func _tick(dt: float) -> void:
	_frames += 1
	if _frames == READY_F: _walk = S435.Walk.new(L)
	if _walk != null:
		if _walk.step(Time.get_ticks_usec() + SLICE_US, _visit): _walk = null; _collect()
		return
	if not stats.ready: return
	_clock += dt
	for s in _jets:
		if float(s.t) > 0.0:
			s.t = float(s.t) - dt
			if float(s.t) <= 0.0: (s.node as CPUParticles3D).emitting = false
	var pl = Game.player
	if pl != null and is_instance_valid(pl): _moves(pl, pl.global_position, dt)
	for i in range(live.size() - 1, -1, -1): if not _pose(live[i], dt): live[i].live = false; live.remove_at(i)
	for i in range(_hops.size() - 1, -1, -1): if not _hop(_hops[i], dt): _hops.remove_at(i)

func _moves(pl, pp: Vector3, dt: float) -> void:
	if not pl.grounded: _vy = minf(_vy, pl.velocity.y)
	elif not _was_ground:
		var hit := -_vy; _vy = 0.0
		if hit > 8.0:
			var k := clampf(hit / 20.0, 0.35, 0.9)
			_near(pp, 2.0 + 2.0 * k, k * 0.7)
			_birds(pp, 8.5, 14.0)
	_was_ground = pl.grounded
	var dashing: bool = pl.dash_t > 0.0
	if dashing:
		if not _was_dash: _birds(pp, 7.0, 12.0)
		_near(pp + Vector3(0, 0.9, 0), 1.3, 0.55)
	_was_dash = dashing
	var mh: float = pl.melee_hit                    # the moment the wrench lands, as props211
	if _swing_prev > 0.0 and mh <= 0.0:
		var f := Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
		_strike(pp + f * 1.3 + Vector3(0, 1.0, 0), 1.0, -f)
	_swing_prev = mh
	if beads == null: return
	_bead_cd -= dt
	if _bead_cd <= 0.0 and Vector2(pl.velocity.x, pl.velocity.z).length() > 1.5 and _in_beads(pp):
		_bead_cd = 0.28; stats.brushes += 1
		_voice("a35_rattle", pp + Vector3(0, 1.2, 0), -19.0, 2.1, 0.15)

## a damped shake or swing each; false once it is over (the piece is back exactly where it was)
func _pose(e: Dictionary, dt: float) -> bool:
	e.t = float(e.t) + dt
	var t: float = e.t; var amp: float = e.amp
	match String(e.kind):
		"vent":
			if t > 0.8: return _rest(e)
			var k := amp * exp(-t * 5.0) * 0.012
			for i in e.ps.size(): _shift(e.ps[i], (e.n as Vector3) * (k * sin(t * 95.0 + i * 1.9)) + Vector3(0, k * 0.6 * sin(t * 81.0 + i * 2.7), 0))
		"shutter":
			if t > 1.7 or not e.has("hinge"): return _rest(e)
			var a := amp * 0.55 * exp(-t * 2.4) * absf(sin(t * 7.5))         # off the wall, and back against it
			var o: Vector3 = e.hinge
			var R := Transform3D(Basis(Vector3.UP, a * float(e.sgn)), Vector3.ZERO)
			R.origin = o - R.basis * o
			for p in e.ps: D506.put(p[0], p[1], R * (p[2] as Transform3D))
		"bin":
			if t > 1.0: return _rest(e)
			var up := 4.0 * 0.32 * amp * (t / 0.42) * (1.0 - t / 0.42) if t < 0.42 else 0.05 * amp * absf(sin((t - 0.42) * 16.0)) * exp(-(t - 0.42) * 7.0)
			var tilt := amp * 0.45 * (sin(PI * t / 0.42) if t < 0.42 else 0.12 * sin((t - 0.42) * 32.0) * exp(-(t - 0.42) * 7.0))
			for p in e.ps:
				var x: Transform3D = p[2]
				D506.put(p[0], p[1], Transform3D(Basis(Vector3(0.8, 0, 0.6), tilt) * x.basis, x.origin + Vector3(0, up, 0)))
		"valve", "gauge":
			if t > 2.6: return _rest(e)
			var o: Vector3 = e.c if e.has("c") else (e.ps[0][2] as Transform3D).origin
			var a := amp * (9.0 * (1.0 - exp(-t * 1.6)) if e.kind == "valve" else -0.9 * exp(-t * 2.6) * sin(t * 19.0))
			var R := Transform3D(Basis(e.n, a), Vector3.ZERO); R.origin = o - R.basis * o
			for p in e.ps: D506.put(p[0], p[1], R * (p[2] as Transform3D))
		"bay":
			if t > 0.9 or not is_instance_valid(e.node): return _rest(e)
			var k := amp * exp(-t * 4.5) * 0.022
			for i in e.kids.size():
				var c: Node3D = e.kids[i][0]
				if is_instance_valid(c): c.position = (e.kids[i][1] as Vector3) + (e.n as Vector3) * (k * sin(t * 74.0 - i * 1.3))
		_: return false
	return true

func _shift(p: Array, d: Vector3) -> void:
	D506.put(p[0], p[1], (p[2] as Transform3D).translated(d))

func _rest(e: Dictionary) -> bool:
	for p in e.ps: D506.put(p[0], p[1], p[2])
	for k in e.get("kids", []): if is_instance_valid(k[0]): (k[0] as Node3D).position = k[1]
	return false

func _hop(h: Dictionary, dt: float) -> bool:
	h.t = float(h.t) + dt
	var b: Dictionary = h.b
	if not is_instance_valid(h.n) or int(b.st) != B377.REST: return false     # it took off: birds377 has it
	if float(h.t) < 0.0: return true
	var u: float = float(h.t) / 0.26
	(h.n as Node3D).global_position = (b.pos as Vector3) + Vector3(0, 0.13 * 4.0 * u * (1.0 - u) if u < 1.0 else 0.0, 0)
	return u < 1.0

# ------------------------------------------------------------------ the bead curtain
const ARCH := Vector3(-28.6, 0, 33.0)          # terrace_layout's entrance arch, before the level is spread
const HALF := 3.72                              # m to the inside of the posts
const TOP := 5.36                               # just under the beam
const BEAD_SH := """
shader_type spatial;
render_mode diffuse_burley;
uniform bool srgb = true;
//HELPER
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float low = UV.x;                                   // metres below the beam
	vec3 o = vec3(sin(TIME * 1.3 + UV.y * 5.0) * 0.010, 0.0, sin(TIME * 0.9 + UV.y * 9.0) * 0.005) * low;
	//PUSH
	VERTEX += inverse(mat3(MODEL_MATRIX)) * o;
}
void fragment() {
	// close to the lens the beads thin out (a fixed dither), so the camera can pass through the curtain
	float near = smoothstep(0.5, 1.6, length(VERTEX));
	if (fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) > near) discard;
	ALBEDO = COLOR.rgb;
	// true557: the bead colours are written as they should look; Forward+ read them as linear light (pastel beads)
	if (srgb && !OUTPUT_IS_SRGB) { ALBEDO = mix(pow((ALBEDO + 0.055) / 1.055, vec3(2.4)), ALBEDO / 12.92, lessThan(ALBEDO, vec3(0.04045))); }
	ROUGHNESS = 0.45; SPECULAR = 0.4;
}
"""
static var _bead_mat: ShaderMaterial

static func bead_material() -> ShaderMaterial:
	if _bead_mat != null: return _bead_mat
	var code := BEAD_SH
	if R495.part("touch"):                      # react495's body and pulse pushes: the strands part round him
		R495.ensure()
		code = code.replace("//HELPER", R495.HELPER).replace("//PUSH", "o += r495_at(wp) * smoothstep(0.0, 1.8, low) * 1.1;")
	var sh := Shader.new(); sh.code = code
	_bead_mat = ShaderMaterial.new(); _bead_mat.shader = sh
	if OS.get_cmdline_user_args().has("--no-true557"): _bead_mat.set_shader_parameter("srgb", false)
	return _bead_mat

## how high a strand ends: near the floor by the posts, up over everyone's head in the middle
static func bead_end(z: float) -> float:
	return lerpf(4.3, 0.75, smoothstep(0.42, 0.95, absf(z) / HALF))

func _make_beads() -> void:
	var at: Vector3 = preload("res://scripts/level/layout/spread.gd").at(ARCH) + Vector3(-0.42, 0, 0)
	var C := preload("res://scripts/level/terrace/tkit.gd").CLOTH
	var cols: Array = [C.saffron, C.teal, C.cream, C.crimson, C.teal, C.saffron, C.cream]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 36
	for i in n:
		var z := lerpf(-HALF + 0.08, HALF - 0.08, float(i) / (n - 1))
		var ln := TOP - bead_end(z)
		var ph := float((i * 37) % 19)
		_bead(st, Vector3(0, TOP - ln * 0.5, z), Vector3(0.009, ln * 0.5, 0.009), Color(0.25, 0.18, 0.12), ph)      # the cord
		var k := i % 5; var y := 0.1
		while y < ln:
			var big := k % 5 == 4
			_bead(st, Vector3(0, TOP - y, z), Vector3.ONE * (0.055 if big else 0.036), cols[(i / 3 + k / 5) % cols.size()], ph)
			y += 0.13; k += 1
	st.generate_normals()
	beads = MeshInstance3D.new(); beads.name = "R496_beads"
	beads.mesh = st.commit(); beads.material_override = bead_material()
	beads.visibility_range_end = 90.0; beads.visibility_range_end_margin = 8.0
	preload("res://scripts/level/pop589/pop589.gd").soft(beads)
	beads.extra_cull_margin = 0.6
	beads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beads.position = at
	add_child(beads)
	_bead_box = AABB(at + Vector3(-0.7, -0.5, -HALF), Vector3(1.4, 5.5, HALF * 2.0))

## an eight-sided bead; UV = (metres below the beam, the strand's own phase)
static func _bead(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, ph: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var t := [Vector3(sx * h.x, 0, 0), Vector3(0, sy * h.y, 0), Vector3(0, 0, sz * h.z)]
				if sx * sy * sz > 0.0: t.reverse()
				for v: Vector3 in t:
					st.set_color(col); st.set_uv(Vector2(TOP - c.y - v.y, ph)); st.add_vertex(c + v)

## his body touches a strand: inside the arch, and the strands here reach down to him
func _in_beads(p: Vector3) -> bool:
	return _bead_box.has_point(p) and bead_end(p.z - beads.position.z) < p.y - beads.position.y + 1.8
