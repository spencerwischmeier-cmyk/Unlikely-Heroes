extends Node
## props211: the reactive props answer everything Vesk does to them, once, and stay where they belong.
##
## Measured first (`--props211-probe`: every prop type on level 1 shot, swung at, run into, dashed through and landed on):
## shots, dashes and landings already got an answer from every type, but
##   MELEE  the wrench went straight through all of react44/71/73's props: no can, lantern, drum, vending machine,
##          bottle, pot, chime, bunting or awning ever noticed a swing (only crate-like targets did, through combat).
##   BUMP   running into litter at full run (8.4 m/s) did nothing: react44 only knocks a light prop when dashing or
##          above 9.5 m/s, and standing drums, sheets and vending machines only answer a dash, so Vesk ran through them.
##   CLIP   a knocked prop's flight has no collision: a can thrown by a landing could tumble through a bench or a rail
##          and settle inside it.
## So here, after the prop systems have stepped:
##   melee  when a swing lands (player.gd's melee_hit runs out, the same moment combat.melee() fires), the props in the
##          swing's reach (combat.melee's rule: 2.6 m, 3.2 m for the finisher, in front, chest high) react: litter is
##          knocked, hanging and standing things swing, pots and bottles pop, chimes ring, awnings dip.
##   bump   at a run, litter he runs into gets a small nudge and drums / sheets / vending machines wobble.
##   walls  a tumbling prop that would pass into world collision stops at it and drops; one that ends up resting
##          inside collision goes home; a throw too long for react44's 5 m travel limit is shortened, so it lands and
##          rolls to a stop instead of halting in mid-slide at the limit.
##   tails  (beta pass 41) a hit lamp, bell, chime or bunting string kept swinging 8-10 s: its spring's last few
##          seconds are a sway too small to see, and the prop stays "moving" (stepped every frame) all that
##          time. Below 15% of its own peak the swing is damped harder, so the visible swing is unchanged and the tail
##          settles in about a second. (Broken pots stay "moving" while they wait to regrow: by design.)
## Only existing reactions (the systems' own kick / hit / pop / ring / dip), sounds and FX. No new props.
## `--no-props211` turns it all off; `--no-props211-melee|bump|walls|tails` one at a time; `--props211-log` prints counts.
const RUN_MIN := 6.0
const F1036 := preload("res://scripts/level/f1036/f1036.gd")   # f1036: a prop taken away while it is still listed
const W486 := preload("res://scripts/level/whiff486/whiff486.gd")   # whiff486: the finisher doesn't clang on a whiff
const STAND := ["drum", "sheet", "vend"]
static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
var do_melee := not a("--no-props211-melee")
var do_bump := not a("--no-props211-bump")
var do_walls := not a("--no-props211-walls")
var do_tails := not a("--no-props211-tails")
const TAIL_K := 0.15            # a swing below 15% of its own peak is a tail
var stats := { melee = 0, bump = 0, walls = 0, homes = 0, trims = 0, clipped = 0 }
var L: Node
var _mh_prev := 0.0
var _log := a("--props211-log")

func _ready() -> void:
	L = get_parent()
	process_priority = 120          # after React44 / React71 / React73 (0) have stepped their props
	if _log: get_tree().root.tree_exiting.connect(func(): print("[props211] ", stats))

func _systems() -> Array:
	var out: Array = []
	for n in ["React44", "React71", "React73"]:
		var r: Node = L.get_node_or_null(n)
		if r != null and r.get("near") is Array: out.append(r)
	return out

func _process(_dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var sys := _systems()
	if sys.is_empty(): return
	if do_melee:
		var mh: float = float(pl.get("melee_hit")) if pl.get("melee_hit") != null else 0.0
		if _mh_prev > 0.0 and mh <= 0.0 and int(pl.get("slam")) == 0: _swing(pl, sys)
		_mh_prev = mh
		W486.tick(self)   # whiff486
	if do_bump: _bump(pl, sys)
	if do_tails: _tails(sys, get_process_delta_time())
	if do_walls:
		if not _scanned: _scan(sys)
		_walls(sys)

## once, after the placement passes and calm172's thinning: a loose prop whose home sits inside world collision (a
## later pass put a workbench, a crate stack or a wall over it) can only ever clip, so it goes
var _scanned := false
var _scan_f := 0
func _scan(sys: Array) -> void:
	_scan_f += 1
	if _scan_f < 60: return
	for R in sys:
		if not bool((R.stats as Dictionary).get("ready", true)): return
	var cal := L.get_node_or_null("Calm172")
	if cal != null and not bool(cal.get("_done")) and _scan_f < 4000: return
	_scanned = true
	var ss := get_viewport().world_3d.direct_space_state
	var pq := PhysicsPointQueryParameters3D.new(); pq.collision_mask = 1
	for R in sys:
		for it in (R.items as Array).duplicate():
			if not (String(it.kind) in ["knock", "pot"]) or not is_instance_valid(it.get("node")): continue
			var n: Node3D = it.node
			var inside := 0
			for y in [0.06, 0.2]:
				pq.position = n.global_position + Vector3(0, y - (float(it.half) if it.has("half") else 0.0), 0) if it.kind == "knock" else n.global_position + Vector3(0, y, 0)
				if not ss.intersect_point(pq, 1).is_empty(): inside += 1
			if inside < 2: continue
			for arr in ["items", "near", "active", "resting"]:
				var a_ = R.get(arr)
				if a_ is Array: (a_ as Array).erase(it)
			n.queue_free()
			stats.clipped += 1
			if _log: print("[props211] clipped at home, removed: %s %s at %s" % [R.name, it.sub, n.global_position.snapped(Vector3(0.1, 0.1, 0.1))])

## where a swing or a body meets the prop (the same points the systems use for shots)
static func centre(it: Dictionary) -> Vector3:
	match String(it.kind):
		"knock", "pot": return (it.node as Node3D).global_position + Vector3(0, 0.25, 0)
		"awning": return (it.h as Node3D).global_transform * Vector3(0, -0.3, 0.9)
		"swing":
			match String(it.sub):
				"lamp", "bell", "banner": return it.home + Vector3(0, -0.4, 0)
				"drum": return it.home + Vector3(0, 0.5, 0)
				"sheet": return it.home + Vector3(0, 0.55, 0)
				"vend": return it.home + Vector3(0, 1.0, 0)
				"tuft", "shrub": return it.home + Vector3(0, 0.4, 0)
	return it.home

# ---------------------------------------------------------------- the wrench
func _swing(pl, sys: Array) -> void:
	var fin: bool = int(pl.get("combo")) >= 3
	var reach := 3.2 if fin else 2.6
	var origin: Vector3 = pl.global_position
	var fy: float = float(pl.face_yaw)
	var facing := Vector3(sin(fy), 0, cos(fy))
	var power := 1.0 if fin else 0.8
	for R in sys:
		for it in (R.near as Array).duplicate():
			if it.kind == "puddle": continue
			if it.has("node") and it.node != null and not is_instance_valid(it.node): continue
			if F1036.gone(it): continue
			if it.kind in ["knock", "pot"] and not (it.node as Node3D).visible: continue
			var c := centre(it)
			var d := c - origin
			var dy := d.y - 0.8
			d.y = 0
			var l := d.length()
			if l > reach or absf(dy) > 1.8: continue
			if not (fin or l < 0.8 or d.normalized().dot(facing) > -0.1): continue
			var dir := (facing * 0.6 + (d.normalized() if l > 0.05 else facing) * 0.4).normalized()
			if W486.defer(fin, R, it, dir, power, c, l, l > 0.05 and d.normalized().dot(facing) > -0.1): continue   # whiff486: a finisher's all-round pokes wait for a hit
			if _poke(R, it, dir, power, c, true): stats.melee += 1

## one reaction through the prop's own system; false when it was busy (cool-down) or can't react now
func _poke(R: Node, it: Dictionary, dir: Vector3, power: float, at: Vector3, melee: bool) -> bool:
	if float(it.get("cd", 0.0)) > 0.0: return false
	match String(it.kind):
		"knock":
			if int(it.state) in [1, 3]: return false
			R.kick(it, dir, power * (0.75 if melee else 1.0))   # a swing knocks litter about as far as a shot
		"swing":
			R.hit(it, dir, power, at)
		"pot":
			if int(it.state) != 0 or not melee: return false
			R._pop(it, dir)
		"chime", "bunting":
			R._ring(it, dir, power)
		"awning":
			if not melee or F1036.gone(it): return false
			R._awning_kick(it, power, 1.0 if dir.dot((it.h as Node3D).global_transform.basis.x) > 0.0 else -1.0)
		_: return false
	return true

# ---------------------------------------------------------------- swing tails
var _tf := 0
func _tails(sys: Array, dt: float) -> void:
	_tf += 1
	var kd := exp(-2.5 * dt)
	var kw := exp(-4.0 * dt)
	for R in sys:
		for it in R.active:
			var k := String(it.kind)
			if not k in ["swing", "chime", "bunting"]: continue
			var amp: float = (it.D as Vector2).length() if it.get("D") is Vector2 else absf(float(it.get("D", 0.0)))
			# the swing's own peak since it was last hit (a fresh hit raises it again)
			var pk: float = maxf(float(it.get("_p211pk", 0.0)), amp)
			if float(it.get("cd", 0.0)) > float(it.get("_p211cd", 0.0)) + 0.05: pk = amp   # hit again: new swing
			if int(it.get("_p211f", -9)) < _tf - 1: pk = amp                              # just started moving: new swing
			it["_p211cd"] = float(it.get("cd", 0.0))
			it["_p211f"] = _tf
			it["_p211pk"] = pk
			if amp >= TAIL_K * pk: continue
			if it.D is Vector2:
				it.D = (it.D as Vector2) * kd; it.W = (it.W as Vector2) * kw
			else:
				it.D = float(it.D) * kd; it.W = float(it.W) * kw

# ---------------------------------------------------------------- running into things
func _bump(pl, sys: Array) -> void:
	var vel: Vector3 = pl.velocity
	var hs := Vector2(vel.x, vel.z).length()
	if hs < RUN_MIN or not bool(pl.grounded): return
	if float(pl.dash_t) > 0.0 or bool(pl.get("sliding")) or float(pl.since_dash) < 0.12: return     # react44's own brush
	var pp: Vector3 = pl.global_position
	var fwd := Vector3(vel.x, 0, vel.z) / hs
	for R in sys:
		if R.name == "React73": continue
		for it in R.near:
			var kind := String(it.kind)
			if kind == "knock":
				if not is_instance_valid(it.node) or not (it.node as Node3D).visible: continue
				var p: Vector3 = (it.node as Node3D).global_position
				var dx := p.x - pp.x; var dz := p.z - pp.z
				if dx * dx + dz * dz > 0.65 * 0.65 or absf(p.y - pp.y) > 1.2: continue
				var out := Vector3(dx, 0, dz)
				var dir := (fwd * 0.6 + (out.normalized() if out.length() > 0.05 else fwd) * 0.4).normalized()
				if _poke(R, it, dir, 0.3 * clampf(hs / RUN_MIN, 1.0, 1.4), p, false): stats.bump += 1
			elif kind == "swing" and String(it.sub) in STAND:
				var h: Vector3 = it.home
				var dx := h.x - pp.x; var dz := h.z - pp.z
				var r := 1.0 if it.sub == "vend" else 0.8
				if dx * dx + dz * dz > r * r or absf(h.y - pp.y) > 1.2: continue
				if _poke(R, it, fwd, 0.45, pp, false): stats.bump += 1

# ---------------------------------------------------------------- tumbling props and walls
func _walls(sys: Array) -> void:
	var ss := get_viewport().world_3d.direct_space_state
	for R in sys:
		if R.name == "React73": continue
		for it in R.active:
			if it.kind != "knock" or not is_instance_valid(it.node): continue
			var n: Node3D = it.node
			var p := n.global_position
			var st := int(it.state)
			if st == 1:
				# a fresh throw: react44 vets it with 80% of the air distance, so a dash throw's bounces and slide ran
				# on into its 5 m travel limit and stopped dead there; trim the throw so the whole trip fits instead
				if not it.has("p211_last"):
					var v0: Vector3 = it.v
					var hv := Vector2(v0.x, v0.z).length()
					var air := 2.0 * maxf(v0.y, 0.0) / 18.0
					var gone := Vector2(p.x - it.home.x, p.z - it.home.z).length()
					var room := 4.6 - gone
					if hv > 0.1 and air > 0.0 and hv * air * 1.35 > room:
						var k := clampf(room / (hv * air * 1.35), 0.25, 1.0)
						it.v = Vector3(v0.x * k, v0.y, v0.z * k)
						stats.trims += 1
				var last: Vector3 = it.get("p211_last", p)
				it.p211_last = p
				var mv := Vector3(p.x - last.x, 0, p.z - last.z)
				if mv.length() < 0.01: continue
				var up := Vector3(0, 0.15, 0)
				var q := PhysicsRayQueryParameters3D.create(last + up, p + up + mv.normalized() * float(it.rad), 1)
				var h := ss.intersect_ray(q)
				# only the world stops it (Vesk, bots and people are bodies too, and the systems let props fly past them)
				if h.is_empty() or (h.normal as Vector3).y > 0.7 or h.collider is CharacterBody3D or h.collider is RigidBody3D: continue
				# into a wall, a bench, a rail: stop at it, bounce back a little, and drop
				var back := last + mv.normalized() * maxf(0.0, last.distance_to(h.position) - float(it.rad) - 0.05)
				back.y = p.y
				n.global_position = back; it.p211_last = back
				var v: Vector3 = it.v
				it.v = Vector3(-v.x * 0.25, minf(v.y, 0.0), -v.z * 0.25)
				stats.walls += 1
				if _log and stats.walls <= 12: print("[props211] wall: %s stopped by %s at %s" % [it.sub, (h.collider as Node).get_path(), (h.position as Vector3).snapped(Vector3(0.1, 0.1, 0.1))])
			else:
				it.erase("p211_last")
		# a prop that came to rest inside collision goes home
		for it in (R.resting as Array).duplicate():
			if it.get("p211_ok", false) or not is_instance_valid(it.node): continue
			it.p211_ok = true
			var pq := PhysicsPointQueryParameters3D.new(); pq.position = (it.node as Node3D).global_position + Vector3(0, 0.05, 0); pq.collision_mask = 1
			if not ss.intersect_point(pq, 1).is_empty():
				(R.resting as Array).erase(it); R.send_home(it); stats.homes += 1
		for it in R.active:
			if it.kind == "knock" and int(it.state) == 1: it.erase("p211_ok")
