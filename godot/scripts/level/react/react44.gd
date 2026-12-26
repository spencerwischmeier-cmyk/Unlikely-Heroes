extends Node3D
## react44 (2026-12-05): reactive props, so the world answers Vesk. A small reusable system (any level can add
## clusters with `add_cluster`, see areas/x_react44.gd for Skyharbor's) that places light props on the real floor
## and lets them react to what Vesk does:
##   - dashes and slides: light props (cans, buckets, small crates, cones, scrap) are knocked and tumble, then
##     settle where they land; hanging lanterns, bells and banners swing; foliage bends and rustles; a vending
##     machine thumped by a dash drops a can; puddles splash.
##   - hard landings and wrench slams: a shockwave hops light props off the floor, shakes the hanging things and
##     splashes puddles (the bigger the drop, the wider the ring).
##   - shots: bolts passing a lantern, bell, drum, sheet, bush or vending machine set it ringing or swinging
##     (metal pings with a spark and a tink).
## Props are decoration only: no collision, never on a route, max travel 5 m from home, and a knocked prop returns
## home a while after Vesk has left. Nothing runs per frame unless Vesk is within 30 m of a prop: props sleep
## when still (only the moving ones are stepped), the tracking loop reads the player's state and the combat bolts
## once per frame. Phones get fewer physics props (Device tier) and no extra lights anywhere.
## Existing SFX (Snd) and FX particles only. `--no-react44` turns all of it off; `--react-test` runs the headless
## check (react44_test.gd); `--react-log` prints placement and reaction counts.

const G908 := preload("res://scripts/level/g908/g908.gd")     # g908: knocked props stay on the side they fell on
const Props := preload("res://scripts/level/react/react44_props.gd")
const PropSnd := preload("res://scripts/level/react/prop_sounds.gd")   # snd50: a sound per prop kind
const Device := preload("res://scripts/device.gd")

const P499 := preload("res://scripts/level/perf499/perf499.gd")
const G1123 := preload("res://scripts/level/g1123/g1123.gd")
const G811 := preload("res://scripts/level/g811/g811.gd")
const G := 18.0
const R274 := preload("res://scripts/level/rest274/rest274.gd")
const NEAR_R := 30.0
const MAX_TRAVEL := 5.0
const FOOT := { knock = 0.5, bend = 0.5, puddle = 1.0, lamp = 0.5, bell = 0.5, banner = 2.2, drum = 0.8, vend = 1.0 }

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-react44")

const F1036 := preload("res://scripts/level/f1036/f1036.gd")   # f1036: a prop taken away while it is still listed
var _left1036 := 0             # frames until the lists are looked through (0: nothing left)
func left1036() -> void: _left1036 = 1
var items: Array = []          # every prop (Dictionary, see react44_props.gd)
var _beds: Array = []         # g1123: where the earth under bushes and tufts goes
var near: Array = []           # items within NEAR_R of Vesk (rebuilt a few times a second)
var active: Array = []         # items that are moving right now
var resting: Array = []        # knocked props waiting to go home
var plan: Array = []           # clusters not placed yet
var stats := { placed = 0, skipped = 0, hits = 0, tumbles = 0, splashes = 0, ready = false, by = {} }   # by: placed, per sub
var _log := OS.get_cmdline_user_args().has("--react-log")
var rng := RandomNumberGenerator.new()
var _dice := preload("res://scripts/level/g995/g995.gd").new()
var _near_t := 0.0
var _rest_t := 0.0
var _frames := 0
var _prev_grounded := true
var _prev_vy := 0.0
var _prev_slam := 0
var _bolt_prev := {}           # bolt instance id -> [last position, velocity]
var _phone := false
var _cl_i := 0
var p79 := not OS.get_cmdline_user_args().has("--no-perf79")

func _init() -> void:
	name = "React44"
	rng.seed = 4404
	G811.fresh()

## clusters: { c: Vector3 (final coordinates, y = floor), r: radius, items: [[kind, sub, count], ...] }
func add_cluster(c: Vector3, r: float, its: Array) -> void:
	plan.append({ c = c, r = r, items = its })

func _ready() -> void:
	_phone = Device.phone()
	preload("res://scripts/level/o633/o633.gd").add_react(self)      # o633: life497 / life498 ask for the react systems

# ---------------------------------------------------------------- placement (spread over physics frames)
func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames < 3 or plan.is_empty(): return
	_place(plan.pop_front())
	if plan.is_empty():
		stats.ready = true
		G1123.beds(self, _beds)
		if _log: print("[react44] placed %d, skipped %d" % [stats.placed, stats.skipped])
		Game.mem_mark("react44")

func _place(cl: Dictionary) -> void:
	_cl_i += 1
	var placed_here: Array = []
	for it in cl.items:
		var kind: String = it[0]; var sub: String = it[1]; var n: int = it[2]
		if _phone and kind in ["knock", "bend"]: n = int(ceil(n * (0.3 if p79 else 0.45)))
		# perf79: on phone every other cluster skips its puddles, lamps and banners (extra nodes, meshes and materials)
		if _phone and p79 and kind in ["puddle", "lamp", "banner"] and _cl_i % 2 == 1: continue
		for i in n:
			_dice.deal(name, rng, cl.c, kind, sub, i)      # g995: each prop its own dice
			var ok := false
			for attempt in 60:
				if not preload("res://scripts/level/g1164/g1164.gd").again(attempt): break
				var a := rng.randf() * TAU; var d := sqrt(rng.randf()) * float(cl.r)
				var p: Vector3 = cl.c + Vector3(cos(a) * d, 0, sin(a) * d)
				var f: float = FOOT.get(kind, 0.8)
				var fy := _floor(p, cl.c.y)
				if fy == INF: continue
				p.y = fy
				var yaw := rng.randf() * TAU
				if kind == "vend":
					var ws := _wall_spot(p)
					if ws.is_empty(): continue
					p = ws.pos; yaw = ws.yaw
				if not _clear(p, f, kind): continue
				var tooclose := false
				for q in placed_here:
					if q.distance_to(p) < (0.7 if kind in ["knock", "bend"] else 2.0): tooclose = true; break
				if tooclose: continue
				var at := p      # g811: beside what already stands there; the dice below still go by p
				if kind in ["knock", "bend", "drum"]: at = G811.apart(sub if sub else kind, p, func(q: Vector3) -> float: return _spot(q, p.y, f, kind))
				var item := Props.make(kind, self, at, yaw, rng, sub)
				if item.is_empty(): continue
				_register(item, at.y)
				placed_here.append(p)
				ok = true; stats.placed += 1; stats.by[item.sub] = stats.by.get(item.sub, 0) + 1
				break
			if not ok: stats.skipped += 1

## the floor at p for a thing of this kind, INF when it doesn't fit there
func _spot(p: Vector3, want_y: float, f: float, kind: String) -> float:
	var y := _floor(p, want_y)
	return y if y != INF and _clear(Vector3(p.x, y, p.z), f, kind) else INF

func _register(item: Dictionary, floor_y: float) -> void:
	item.floor_y = floor_y
	if item.kind == "swing":
		item.up = item.sub in ["tuft", "shrub", "drum", "sheet", "vend"]
		item.base_basis = (item.node as Node3D).basis
	items.append(item)
	G1123.bed(self, _beds, item)      # g1123: earth under bushes and tufts
	F1036.watch(self, item)
	if item.has("can"): item.can.floor_y = floor_y

func _floor(p: Vector3, want_y: float) -> float:
	var ss := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 4.0, 0), p + Vector3(0, -3.0, 0))
	var h := ss.intersect_ray(q)
	if h.is_empty(): return INF
	if absf(h.position.y - want_y) > 0.45 or h.normal.y < 0.9: return INF
	return h.position.y

## floor all round the footprint and nothing standing in it (tall things also need headroom)
func _clear(p: Vector3, f: float, kind: String) -> bool:
	if kind == "vend": return true       # flush to a wall: _wall_spot already checked the front
	if preload("res://scripts/level/g1164/g1164.gd").taken(p, f): return false
	var half := f * 0.5 + 0.1
	for o in [Vector3(half, 0, half), Vector3(-half, 0, half), Vector3(half, 0, -half), Vector3(-half, 0, -half)]:
		if absf(_floor(p + o, p.y) - p.y) > 0.2: return false
	var ss := get_world_3d().direct_space_state
	var tall := kind in ["lamp", "bell", "banner", "vend"]
	var sh := BoxShape3D.new(); sh.size = Vector3(f + 0.3, 2.6 if tall else 0.7, f + 0.3)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.45 if tall else 0.55, 0))
	q.collide_with_areas = false
	return ss.intersect_shape(q, 1).is_empty()

## a spot flush against a wall (the machine's back to it) with room in front; { pos, yaw } or {}
func _wall_spot(p: Vector3) -> Dictionary:
	var ss := get_world_3d().direct_space_state
	for k in 4:
		var d := Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5))
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, 1.0, 0) + d * 2.2); q.exclude = preload("res://scripts/level/g1164/g1164.gd").ghosts
		var h := ss.intersect_ray(q)
		if h.is_empty() or absf(h.normal.y) > 0.2 or preload("res://scripts/level/g1164/g1164.gd").parked(h.collider): continue      # g1164: not against a forklift
		var pos: Vector3 = h.position + h.normal * 0.36; pos.y = p.y
		var front: Vector3 = h.normal
		var q2 := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.0, 0), pos + Vector3(0, 1.0, 0) + front * 1.6)
		if not ss.intersect_ray(q2).is_empty(): continue
		return { pos = pos, yaw = atan2(front.x, front.z) }
	return {}

# ---------------------------------------------------------------- the per-frame loop
func _process(dt: float) -> void:
	if items.is_empty(): return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	if _left1036 > 0:
		_left1036 -= 1
		if _left1036 == 0 and F1036.tidy(self): _left1036 = F1036.AGAIN
	var pp: Vector3 = pl.global_position
	_near_t -= dt
	if _near_t <= 0.0:
		_near_t = 0.3
		near.clear()
		var r2 := NEAR_R * NEAR_R
		for it in items:
			var h: Vector3 = it.home
			var dx := h.x - pp.x; var dz := h.z - pp.z
			if dx * dx + dz * dz < r2 and absf(h.y - pp.y) < 14.0: near.append(it)
		if P499.ON: _near499()
	if not near.is_empty() or not active.is_empty():
		_track(pl, pp, dt)
		_bolts(pp, dt)
	elif not _bolt_prev.is_empty(): _bolt_prev.clear()
	if not active.is_empty(): _step_active(dt, pp)
	_rest_t -= dt
	if _rest_t <= 0.0:
		_rest_t = 0.5
		if not resting.is_empty(): _check_resting(pp)

## what Vesk is doing: dash/slide brushes, running brushes, landings
func _track(pl, pp: Vector3, dt: float) -> void:
	var vel: Vector3 = pl.velocity
	var hs := Vector2(vel.x, vel.z).length()
	var grounded: bool = pl.grounded
	var dashing: bool = pl.dash_t > 0.0 or pl.sliding or pl.since_dash < 0.12
	var fwd := Vector3(vel.x, 0, vel.z).normalized() if hs > 0.5 else Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
	# landings: a real drop, a wrench slam
	if grounded and not _prev_grounded and _prev_vy < -6.5:
		shock(pp, clampf(-_prev_vy / 22.0, 0.3, 1.0))
	if _prev_slam == 2 and pl.slam == 0 and grounded:
		shock(pp, 1.0)
	_prev_slam = pl.slam
	if not grounded: _prev_vy = vel.y
	_prev_grounded = grounded
	for it in near:
		if it.cd > 0.0: it.cd -= dt
		if not P499.ON and it.has("vend_cd") and it.vend_cd > 0.0: it.vend_cd -= dt
	if P499.ON:
		for it in _vends: if it.vend_cd > 0.0: it.vend_cd -= dt
	var brush := dashing and hs > 5.0
	var run := hs > 6.0
	if not (brush or run): return
	if P499.ON and _home.size() != near.size(): _near499()      # (break394 takes a broken prop out between refreshes)
	for i in near.size():
		if i >= near.size(): break
		if P499.ON and _reach2[i] >= 0.0:      # perf499: out of its own reach (nothing below would happen)
			var q := _home[i]; var qx := q.x - pp.x; var qz := q.z - pp.z
			if qx * qx + qz * qz >= _reach2[i]:
				if P499.CHECK: _check_reach(near[i], pp)
				continue
		var it: Dictionary = near[i]
		var h: Vector3 = it.home
		if absf(pp.y - it.floor_y) > 2.6 and it.sub != "vend": continue
		var dx := h.x - pp.x; var dz := h.z - pp.z
		var d2 := dx * dx + dz * dz
		match it.kind:
			"knock":
				if it.state == 3 or it.cd > 0.0 or not (it.node as Node3D).visible: continue
				var p: Vector3 = (it.node as Node3D).global_position
				dx = p.x - pp.x; dz = p.z - pp.z; d2 = dx * dx + dz * dz
				var reach: float = it.reach if brush else 0.9
				if brush or hs > 9.5:
					if d2 < reach * reach and absf(p.y - pp.y) < 1.8: kick(it, _dir_of(fwd, dx, dz, 0.5), (1.0 if brush else 0.35) * clampf(hs / 16.0, 0.5, 1.2))
			"swing":
				if it.cd > 0.0: continue
				var reach: float = it.reach if brush else float(it.brush)
				if reach > 0.0 and d2 < reach * reach:
					hit(it, _dir_of(fwd, dx, dz, 0.35), (1.0 if brush else 0.45) * clampf(hs / 14.0, 0.4, 1.2), pp)
			"puddle":
				if it.cd > 0.0 or not grounded: continue
				var reach: float = it.rad + 0.2
				if d2 < reach * reach and hs > 5.0: splash(it, clampf(hs / 18.0, 0.4, 1.0))

func _dir_of(fwd: Vector3, dx: float, dz: float, outward: float) -> Vector3:
	var out := Vector3(dx, 0, dz)
	out = out.normalized() if out.length() > 0.05 else fwd
	return (fwd * (1.0 - outward) + out * outward).normalized()

## a landing ring: props within the ring hop off the floor, hanging things shake, puddles splash
func shock(pos: Vector3, imp: float) -> void:
	var R := 2.4 + 4.2 * imp
	var R2 := R * R
	for it in near:
		var h: Vector3 = (it.node as Node3D).global_position if it.kind == "knock" else it.home
		var dx := h.x - pos.x; var dz := h.z - pos.z
		var d2 := dx * dx + dz * dz
		if d2 > R2 or absf(h.y - pos.y) > 3.2: continue
		var fall := 1.0 - sqrt(d2) / R
		var out := Vector3(dx, 0, dz)
		out = out.normalized() if out.length() > 0.05 else Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized()
		match it.kind:
			"knock":
				if it.state != 3 and absf(h.y - pos.y) < 1.4: kick(it, out, (0.35 + 0.65 * fall) * imp, true)
			"swing": hit(it, out, (0.35 + 0.65 * fall) * imp, pos, true)
			"puddle": splash(it, (0.4 + 0.6 * fall) * imp)
	stats.shock = stats.get("shock", 0) + 1

# ---------------------------------------------------------------- reactions
## knock a light prop: hops and tumbles away along `dir`, then settles
func kick(it: Dictionary, dir: Vector3, power: float, hop := false) -> void:
	if it.state == 3: return
	it.cd = 0.3
	var n: Node3D = it.node
	n.visible = true
	var heavy := 0.6 if not it.light else 1.0
	var sp := (2.2 + 4.8 * power) * heavy
	var up := (2.4 + 3.6 * power) * (1.2 if hop else 1.0)
	var d := dir
	if hop: d = dir * 0.5 + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	d = d.normalized()
	# keep it on its floor: look where it would come to rest, and tone the throw down if there is no floor
	var air := 2.0 * up / G
	var land: Vector3 = n.global_position + d * sp * air
	if not _floor_at(land, it.floor_y) or n.global_position.distance_to(it.home) + sp * air * 0.8 > MAX_TRAVEL:
		sp *= 0.2
		land = n.global_position + d * sp * air
		if not _floor_at(land, it.floor_y): sp = 0.0
	it.v = d * sp + Vector3.UP * up
	it.spin = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(4.0, 11.0) * (0.5 + power)
	it.state = 1; it.t = 0.0
	_wake(it)
	stats.hits += 1; stats.tumbles += 1
	_sound(it, power)

func _floor_at(p: Vector3, fy: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.0, 0), p + Vector3(0, -2.5, 0))
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return not h.is_empty() and absf(h.position.y - fy) < 0.35 and h.normal.y > 0.85

## poke a hanging / springy prop: `dir` is where its free end gets pushed
func hit(it: Dictionary, dir: Vector3, power: float, at: Vector3, quiet := false) -> void:
	if it.kind != "swing": return
	it.cd = 0.25 if it.fx != "leaf" else 0.12
	var kick_w: Vector2 = Vector2(dir.x, dir.z) * power * float(it.gain) * 3.2
	it.W += kick_w
	_wake(it)
	stats.hits += 1
	match it.fx:
		"leaf":
			if power > 0.5 and rng.randf() < 0.6 and not quiet: FX.puff(it.home + Vector3(0, 0.5, 0), Color(0.5, 0.78, 0.35))
			if not PropSnd.hit(it, power): _snd("os_leaves", -16, 0.5)
		"bell": _snd("os_bell", -9, 0.4)
		"creak":
			if not PropSnd.hit(it, power): _snd("a35_rope_creak", -14, 0.8); _snd("armor_tink", -16, 0.4)
		"flap": _snd("os_flagsnap", -14, 0.6)
		"ping":
			var sp: Vector3 = it.home + Vector3(0, 0.6, 0)
			FX.sparks(sp, Color(1.0, 0.85, 0.5), 5, 3.5)
			_snd("impact_metal", -9, 0.15)
		"vend":
			var sp2: Vector3 = it.home + Vector3(0, 1.0, 0) + (it.front as Vector3) * 0.4
			FX.sparks(sp2, Color(1.0, 0.85, 0.5), 4, 3.0)
			_snd("impact_metal", -8, 0.15)
			if it.vend_cd <= 0.0 and power > 0.5:
				it.vend_cd = 14.0
				var c: Dictionary = it.can
				var cn: Node3D = c.node
				cn.visible = true; cn.global_position = c.home; cn.global_rotation = Vector3.ZERO
				if not items.has(c): items.append(c); F1036.watch(self, c)
				c.state = 0; c.cd = 0.0
				kick(c, ((it.front as Vector3) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))).normalized(), 0.55)
				_snd("debris", -10, 0.3)

func splash(it: Dictionary, power: float) -> void:
	it.cd = 0.35
	var p: Vector3 = it.home + Vector3(0, 0.04, 0)
	var c := Color(0.55, 0.8, 0.95) if it.sub == "water" else Color(0.45, 0.35, 0.6)
	FX.ring(p, c, 0.2 + 0.25 * power * float(it.rad))
	FX.sparks(p + Vector3(0, 0.1, 0), c, int(4 + 6 * power), 2.5 + 3.0 * power)
	if not PropSnd.splash(it, power): _snd("step_metal", -14 + 6 * power, 0.25)
	stats.splashes += 1; stats.hits += 1

func _snd(n: String, db: float, gap: float) -> void:
	if Snd.has_sound(n): Snd.play(n, db, 0.1, gap)

func _sound(it: Dictionary, power: float) -> void:
	if PropSnd.knock(it, power): return
	var n := "impact_metal" if it.sub in ["can_red", "can_blue", "bucket", "bucket_o", "scrap", "pipe", "gear", "can_vend"] else "impact_wood"
	if not Snd.has_sound(n): n = "debris"
	_snd(n, -13.0 + 6.0 * power, 0.12)

func _wake(it: Dictionary) -> void:
	if it.kind == "knock":
		resting.erase(it)
	if not active.has(it): active.append(it)

# ---------------------------------------------------------------- bolts
func _bolts(pp: Vector3, dt: float) -> void:
	var cb = Game.combat
	if cb == null or not is_instance_valid(cb):
		return
	_pts_ok = false
	var seen := {}
	for b in cb.bolts:
		var nd = b.node
		if not is_instance_valid(nd): continue
		var bp: Vector3 = nd.global_position
		var id: int = nd.get_instance_id()
		seen[id] = true
		var prev: Array = _bolt_prev.get(id, [bp - (b.vel as Vector3) * dt, b.vel])
		_bolt_seg(prev[0], bp, b.vel)
		_bolt_prev[id] = [bp, b.vel]
	# a bolt that vanished this frame hit something: check one more step of its path
	for id in _bolt_prev.keys():
		if seen.has(id): continue
		var pr: Array = _bolt_prev[id]
		_bolt_seg(pr[0], pr[0] + (pr[1] as Vector3) * 0.03, pr[1])
		_bolt_prev.erase(id)

func _bolt_seg(a: Vector3, b: Vector3, vel: Vector3) -> void:
	if a.distance_squared_to(b) < 0.0001: return
	var ab := b - a
	var l2 := ab.length_squared()
	var dir := Vector3(vel.x, 0, vel.z).normalized()
	if P499.ON:
		if not _pts_ok or _pts.size() != near.size(): _read_pts()
		var box := AABB(a, Vector3.ZERO).expand(b).grow(1.1)      # (the widest reach below is 1 m)
		if P499.CHECK: _check_seg(a, ab, l2, box)
		for i in _pts.size():
			if i >= near.size(): break
			if not box.has_point(_pts[i]): continue
			var it: Dictionary = near[i]
			if it.cd > 0.0 or it.kind == "puddle": continue
			var c := _pts[i]
			var k := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
			var r := _bolt_r(it)
			if (a + ab * k).distance_squared_to(c) < r * r:
				if it.kind == "knock": kick(it, dir, 0.6)
				else: hit(it, dir, 0.9, c)
				_read_pts()         # (a hit can put a can somewhere new)
		return
	for it in near:
		if it.cd > 0.0 or it.kind == "puddle": continue
		var c: Vector3 = it.home
		if it.kind == "knock": c = (it.node as Node3D).global_position
		elif it.sub == "lamp" or it.sub == "bell" or it.sub == "banner": c = it.home + Vector3(0, -0.4, 0)
		elif it.sub == "drum": c = it.home + Vector3(0, 0.5, 0)
		elif it.sub == "sheet": c = it.home + Vector3(0, 0.55, 0)
		elif it.sub == "vend": c = it.home + Vector3(0, 1.0, 0)
		elif it.sub == "tuft" or it.sub == "shrub": c = it.home + Vector3(0, 0.4, 0)
		var k := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
		var r: float = 0.7 if it.sub in ["lamp", "bell", "banner", "drum", "sheet", "vend"] else 0.55
		if it.sub == "banner": r = 1.0
		if (a + ab * k).distance_squared_to(c) < r * r:
			if it.kind == "knock": kick(it, dir, 0.6)
			else: hit(it, dir, 0.9, c)

# ---------------------------------------------------------------- perf499: what is near, in packed arrays
var _home := PackedVector3Array()       # near[i].home
var _reach2 := PackedFloat32Array()     # the widest reach of near[i] for a running or dashing Vesk, squared (-1: look at it)
var _vends: Array = []                  # the ones with a vend_cd
var _pts := PackedVector3Array()        # where a bolt would hit near[i] this frame
var _pts_ok := false

func _near499() -> void:
	_home.clear(); _reach2.clear(); _vends.clear(); _pts_ok = false
	for it in near:
		_home.append(it.home)
		var r := -1.0                     # (knock props move: read where they are)
		match it.kind:
			"swing": r = maxf(float(it.reach), float(it.brush)) + 0.01
			"puddle": r = float(it.rad) + 0.21
		_reach2.append(r * r if r >= 0.0 else -1.0)
		if it.has("vend_cd"): _vends.append(it)

func _read_pts() -> void:
	_pts.resize(near.size()); _pts_ok = true
	for i in near.size(): _pts[i] = _bolt_at(near[i])

func _bolt_at(it: Dictionary) -> Vector3:
	if it.kind == "knock": return (it.node as Node3D).global_position
	if it.kind == "puddle": return it.home
	match it.sub:
		"lamp", "bell", "banner": return it.home + Vector3(0, -0.4, 0)
		"drum": return it.home + Vector3(0, 0.5, 0)
		"sheet": return it.home + Vector3(0, 0.55, 0)
		"vend": return it.home + Vector3(0, 1.0, 0)
		"tuft", "shrub": return it.home + Vector3(0, 0.4, 0)
	return it.home

func _bolt_r(it: Dictionary) -> float:
	match it.sub:
		"banner": return 1.0
		"lamp", "bell", "drum", "sheet", "vend": return 0.7
	return 0.55

## (--perf499-check) the old bolt loop's hits against the new one's, before either acts
func _check_seg(a: Vector3, ab: Vector3, l2: float, box: AABB) -> void:
	for i in near.size():
		var it: Dictionary = near[i]
		if it.cd > 0.0 or it.kind == "puddle": continue
		var c: Vector3 = it.home
		if it.kind == "knock": c = (it.node as Node3D).global_position
		elif it.sub == "lamp" or it.sub == "bell" or it.sub == "banner": c = it.home + Vector3(0, -0.4, 0)
		elif it.sub == "drum": c = it.home + Vector3(0, 0.5, 0)
		elif it.sub == "sheet": c = it.home + Vector3(0, 0.55, 0)
		elif it.sub == "vend": c = it.home + Vector3(0, 1.0, 0)
		elif it.sub == "tuft" or it.sub == "shrub": c = it.home + Vector3(0, 0.4, 0)
		var r: float = 0.7 if it.sub in ["lamp", "bell", "banner", "drum", "sheet", "vend"] else 0.55
		if it.sub == "banner": r = 1.0
		var was := (a + ab * clampf((c - a).dot(ab) / l2, 0.0, 1.0)).distance_squared_to(c) < r * r
		var p := _pts[i]; var r2 := _bolt_r(it)
		var now := box.has_point(p) and (a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0)).distance_squared_to(p) < r2 * r2
		P499.check("react44 bolts", was == now)
		if was: P499.check("react44 bolt hits", now)

func _check_reach(it: Dictionary, pp: Vector3) -> void:
	var h: Vector3 = it.home; var d2 := (h.x - pp.x) * (h.x - pp.x) + (h.z - pp.z) * (h.z - pp.z)
	var r: float = maxf(it.reach, it.brush) if it.kind == "swing" else float(it.rad) + 0.2
	P499.check("react44 reach", it.kind != "knock" and d2 >= r * r)

# ---------------------------------------------------------------- stepping the moving ones
func _step_active(dt: float, pp: Vector3) -> void:
	var i := active.size() - 1
	while i >= 0:
		var it: Dictionary = active[i]
		var done := false
		if not is_instance_valid(it.node): active.remove_at(i); i -= 1; continue
		if it.kind == "knock": done = _step_knock(it, dt)
		else: done = _step_swing(it, dt)
		if done: active.remove_at(i)
		i -= 1

## Knock props integrate in fixed substeps (<= 1/60 s, at most 8 per frame). One big step on a slow phone or a busy
## machine used to carry a tumbling prop metres past where its throw was vetted (bounces were one dt too long and
## the landing test only ran once per frame), so it could end past MAX_TRAVEL or over an edge.
func _step_knock(it: Dictionary, dt: float) -> bool:
	var left := minf(dt, 8.0 / 60.0)
	while left > 0.0:
		var h := minf(left, 1.0 / 60.0)
		left -= h
		if _step_knock1(it, h): return true
	return false

func _step_knock1(it: Dictionary, dt: float) -> bool:
	var n: Node3D = it.node
	match it.state:
		1:
			it.t += dt
			it.v.y -= G * dt
			var p: Vector3 = n.global_position + it.v * dt
			var low: float = it.floor_y + (G908.foot(it, n) if G908.tips(it) else (it.half if it.upright else minf(it.half, it.rad * 0.5)))
			var hs := Vector2(it.v.x, it.v.z).length()
			# hard travel limit: never further than MAX_TRAVEL from home, whatever the frame rate did
			var off := Vector3(p.x - it.home.x, 0, p.z - it.home.z)
			if off.length() > MAX_TRAVEL:
				off = off.normalized() * MAX_TRAVEL
				p.x = it.home.x + off.x; p.z = it.home.z + off.z
				it.v.x = 0.0; it.v.z = 0.0
			if p.y <= low:
				if not _floor_at(p, it.floor_y):      # landing over an edge or a lip: stop short, drop where it was
					p.x = n.global_position.x; p.z = n.global_position.z
					it.v.x = 0.0; it.v.z = 0.0
				p.y = low
				if it.v.y < -1.6:
					it.v.y = -it.v.y * 0.38
					it.v.x *= 0.65; it.v.z *= 0.65
					it.spin *= 0.6
					if it.v.y > 1.2: _sound(it, 0.15)
				else:
					it.v.y = 0.0
					var f := exp(-5.5 * dt)
					it.v.x *= f; it.v.z *= f
					it.spin *= exp(-6.0 * dt)
					hs = Vector2(it.v.x, it.v.z).length()
					if hs < 0.25:
						it.state = 2; it.t = 0.0
						it.v = Vector3.ZERO
			n.global_position = p
			if it.spin.length() > 0.05:
				n.global_basis = (Basis(it.spin.normalized(), it.spin.length() * dt) * n.global_basis).orthonormalized()
			if it.t > 6.0: it.state = 2; it.t = 0.0; it.v = Vector3.ZERO     # safety: never tumble forever
		2:
			# settle: ease to a resting pose (upright, or on its side when it has a side), then sleep
			it.t += dt
			if it.t <= dt * 1.5: it.g908q = G908.side(it, n) if G908.tips(it) else Quaternion(Vector3.UP, n.global_basis.get_euler().y)     # g908: on the side it is nearest to
			var target: Quaternion = it.g908q if it.has("g908q") else Quaternion(Vector3.UP, n.global_basis.get_euler().y)
			var q := n.global_basis.get_rotation_quaternion().slerp(target, 1.0 - exp(-14.0 * dt))
			n.global_basis = Basis(q)
			var py: float = it.floor_y + (G908.foot(it, n) if G908.tips(it) else (it.half if it.upright else minf(it.half, it.rad * 0.5)))
			n.global_position.y = py if G908.tips(it) else lerpf(n.global_position.y, py, 1.0 - exp(-14.0 * dt))
			if it.t > 0.35:
				n.global_basis = Basis(target)
				n.global_position.y = it.floor_y + G908.foot(it, n) if G908.tips(it) else py
				if not _floor_at(n.global_position, it.floor_y):
					# it came to rest somewhere odd (a lip, a slope): straight home instead
					n.global_position = it.home; n.quaternion = it.home_q
					if it.get("hide_home", false): n.visible = false; it.state = 0; return true
					n.scale = Vector3.ONE * 0.2; it.state = 3; it.t = 0.0
					return false
				it.state = 4; it.t = 0.0
				resting.append(it)
				return true
		3:
			# returning home: a small pop-in
			it.t += dt
			var k := clampf(it.t / 0.25, 0.0, 1.0)
			n.scale = Vector3.ONE * (0.2 + 0.8 * k)
			if k >= 1.0:
				n.scale = Vector3.ONE; it.state = 0
				return true
	return false

func _step_swing(it: Dictionary, dt: float) -> bool:
	var D: Vector2 = it.D; var W: Vector2 = it.W
	var w0: float = it.w0
	# semi-implicit spring: D'' = -w0^2 D - damp W
	W += (-w0 * w0 * D - float(it.damp) * W) * dt
	D += W * dt
	var m := D.length()
	var maxa: float = it.maxa
	if m > maxa: D = D * (maxa / m); W *= 0.5; m = maxa
	it.D = D; it.W = W
	var n: Node3D = it.node
	if m < 0.01 and W.length() < 0.08:
		it.D = Vector2.ZERO; it.W = Vector2.ZERO
		n.basis = it.base_basis
		return true
	# a hanging prop's free end moves toward D: rotate about (-Dz, 0, Dx); a standing one's top moves the other way
	var axis := Vector3(-D.y, 0, D.x)
	axis = axis.normalized() if axis.length() > 1e-6 else Vector3.UP
	if it.up: axis = -axis
	var b := Basis(axis, m)
	# in the prop's parent frame (the pivot sits in a yawed root): D is a world direction
	var par := n.get_parent() as Node3D
	if par != null:
		var pb := par.global_basis
		var wb := Basis(axis, m)
		b = pb.inverse() * wb * pb
	b = b * (it.base_basis as Basis)
	if it.sub == "shrub" or it.sub == "tuft": b = b * Basis.from_scale(Vector3(1.0 + 0.1 * m, 1.0 - 0.15 * m, 1.0 + 0.1 * m))
	n.basis = b
	return false

## knocked props go home a while after Vesk has left (never popped in right under his feet)
func _check_resting(pp: Vector3) -> void:
	var i := resting.size() - 1
	while i >= 0:
		var it: Dictionary = resting[i]
		if not is_instance_valid(it.node): resting.remove_at(i); i -= 1; continue
		it.t += 0.5
		var n: Node3D = it.node
		var d := Vector2(n.global_position.x - pp.x, n.global_position.z - pp.z).length()
		var far: bool = d > 14.0 or absf(n.global_position.y - pp.y) > 6.0
		if ((it.t > 10.0 and far) or (it.t > 45.0 and d > 5.0)) and not (it.t < 120.0 and (R274.seen(it.home) or R274.seen(n.global_position))):     # rest274: not in the picture
			resting.remove_at(i)
			send_home(it)
		i -= 1

func send_home(it: Dictionary) -> void:
	var n: Node3D = it.node
	n.global_position = it.home
	n.quaternion = it.home_q
	if it.get("hide_home", false):
		n.visible = false; it.state = 0
		return
	n.scale = Vector3.ONE * 0.2
	it.state = 3; it.t = 0.0
	if not active.has(it): active.append(it)
