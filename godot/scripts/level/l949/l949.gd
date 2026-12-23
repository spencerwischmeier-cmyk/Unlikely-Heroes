extends RefCounted
## l949 (PC only, `--no-l949` = off): the first minute after an area is freed. Found by standing at the end of five fights for 60 s with
## a turning view (report and watch.gd: /mnt/project-files/manager/l949/). Existing people, clips, sounds and confetti only.
##   CHEER    life77's celebration looked at the street scenes only, which had just run from the fight: in nearly every recording confetti
##            and a crowd's cheer went off with nobody cheering. The people of the panic crowd near Vesk join in now, also those on
##            the floor below; with nobody about there is no confetti and no crowd noise (the lamps, stalls and music still come back).
##   RETURN   stall keepers and chatters who ducked out of a fight all stood there again 1.5 s after it, in view or not: each comes
##            back in their own time, once nobody looks and Vesk isn't right there, as return234's people do.
##   KIDS     the sweeper and the child with the pet, who only come out in a freed area, appeared in view.
##   TIP      the grateful citizen appeared 6 to 12 m away, often in view: out of sight first, then they jog over.
##   WAVES    a fifth of the freed people's waves and hops went to nobody (facing a wall or an empty street): they turn to Vesk
##            or to the nearest person first; with nobody near they look about instead.
##   HEIGHT   people and birds of the street scenes over 24 m below Vesk are not drawn: on the mast every jump switched those on the
##            gallery off and on again. Shown ones stay until 32 m.
const Device := preload("res://scripts/device.gd")
const R234 := preload("res://scripts/level/return234/return234.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l949") and Device.tier() == "pc"
const CHEER_R := 32.0
const CHEER_DY := 15.0         # m up or down: the plaza's fight ends on the balconies, its people are on the square
const WAIT := 40.0             # s: a street scene of the freed area comes out in view after this
const NOTICE_V := 14.0         # m: near enough to wave to Vesk
const NOTICE_P := 7.0          # m: ... to somebody else

static var stats := { cheer = 0, held = 0, tips_moved = 0, turned = 0, quiet = 0 }
static var _tip_no := 0
static var _cheer: Array = []      # the crowd people of the last celebration

## in the camera's view (or right beside Vesk or the lens)?
static func seen(at: Vector3) -> bool:
	var n := R234.node()
	var cam: Camera3D = n.get_viewport().get_camera_3d() if n != null else null
	return cam != null and n.seen(cam, at)

static func far_y() -> float: return 32.0 if ON else 24.0

# ------------------------------------------------------------------ CHEER (life77._cele)
## up to `most` people of the panic crowd near Vesk cheer, each in their own moment; how many
static func cheer(host: Node, area: String, pp: Vector3, most: int) -> int:
	_cheer = []
	if not ON or most <= 0: return 0
	var crowd: Node = Game.level.get_node_or_null("Panic/Crowd") if Game.level else null
	if crowd == null or crowd.get("ready_") != true: return 0
	var near: Array = []
	for p in crowd.people:
		if p.get("area", "") != area or p.role == "evac" or not p.active or p.get("tipper", false) or p.get("creep", false) or p.has("sl"): continue
		if not p.state in ["react", "walk", "cower"] or absf(p.pos.y - pp.y) > CHEER_DY: continue
		var d := Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
		if d < CHEER_R: near.append([d, p])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(most, near.size()):
		var p: Dictionary = near[i][1]
		_cheer.append(p)
		host.get_tree().create_timer(randf_range(0.0, 3.0), false).timeout.connect(_one.bind(crowd, p, i))
	stats.cheer += _cheer.size()
	return _cheer.size()

static func _one(crowd, p: Dictionary, i: int) -> void:
	if not is_instance_valid(crowd) or not is_instance_valid(p.node) or Game.player == null or p.has("sl") or not p.state in ["react", "walk", "cower"]: return
	if p.flee_from != Vector3.ZERO and crowd.bots.any(func(b): return (b as Vector3).distance_to(p.pos) < 12.0): return
	p.flee_from = Vector3.ZERO; p.want_path = false
	var s := randf_range(2.6, 4.4)
	_look(p, (Game.player as Node3D).global_position, crowd.t + s)
	crowd._react(p, ["hop", "wave", "shout", "wave", "hop"][(i + randi() % 2) % 5], s)

## where the confetti may go off: over a cheering person of the crowd
static func spots() -> Array:
	var out: Array = []
	for p in _cheer: if is_instance_valid(p.node) and p.state == "react" and p.react in ["hop", "wave", "shout"]: out.append(p.pos)
	return out

## nobody at all to cheer: no crowd noise, no confetti
static func quiet(n: int) -> bool:
	if not ON or n > 0: return false
	stats.quiet += 1
	return true

# ------------------------------------------------------------------ RETURN (crowd123._drive) and KIDS (life43)
## may this one, hidden since the fight, stand there again? e: their record; since: s since the fight ended
static func back(e: Dictionary, at: Vector3, since: float) -> bool:
	if not ON: return true
	if not e.has("l949"): e.l949 = randf_range(1.5, 9.0); stats.held += 1
	return since > float(e.l949) and _look_now(e, at)

static func _look_now(e: Dictionary, at: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	if now < int(e.get("l949_t", 0)): return false      # four looks a second each
	e.l949_t = now + 250
	return not seen(at)

## life43: a street scene of the freed area only (`calm`) waits until nobody looks. dist: m to Vesk; t: the scene director's clock
static func scene_ok(g: Dictionary, dist: float, t: float) -> bool:
	if not ON or not g.d.get("calm", false) or t < 20.0 or dist > 38.0: return true      # (at once behind the title, after a Continue, and far off as Vesk walks up)
	if not g.has("l949"): g.l949 = t
	if t - float(g.l949) < WAIT:
		var r: float = g.d.get("rad", 6.0) if g.d.get("k", "") == "kids" else 0.0      # (they run round their spot)
		for o: Vector3 in ([Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)] if r > 0.0 else [Vector3.ZERO]):
			if seen(g.at + o): return false
	g.erase("l949")
	return true

# ------------------------------------------------------------------ TIP (liberation._tips)
## may the citizen with the tip start from here? On a small deck there may be no hidden spot: then behind the camera, then anywhere
static func tip_ok(at: Vector3) -> bool:
	if not ON: return true
	var bad := seen(at)
	if bad and _tip_no >= 8:
		var cam: Camera3D = Game.level.get_viewport().get_camera_3d()
		bad = cam != null and cam.is_position_in_frustum(at + Vector3(0, 1, 0))
	if bad and _tip_no < 40: _tip_no += 1; stats.tips_moved += 1; return false
	_tip_no = 0
	return true

# ------------------------------------------------------------------ WAVES (danger364.pick, use371.face)
static func _look(p: Dictionary, at: Vector3, until: float) -> void: p.l949 = [at, until]

## the gesture a freed person was about to make: turned to somebody, or a look round when there is nobody
static func aim(c, p: Dictionary, act: String) -> String:
	if not ON or not act in ["wave", "hop"] or not (p.get("lib", false) or c.calm) or p.role == "evac": return act
	var to := Vector3.INF; var bd := NOTICE_P
	for q in c.people:
		if is_same(q, p) or q.layer != p.layer or q.state == "gone" or not q.active: continue
		var d: float = (q.pos as Vector3).distance_to(p.pos)
		if d < bd and d > 0.4: bd = d; to = q.pos
	var v: float = (c._pp as Vector3).distance_to(p.pos)
	if v < NOTICE_V and absf(c._pp.y - p.pos.y) < 3.0 and (v < bd * 2.0 or to == Vector3.INF): to = c._pp
	if to == Vector3.INF: return "look"
	stats.turned += 1
	_look(p, to, c.t + 4.0)
	return act

## use371.face: the way they turn while standing (dir: as before)
static func face(p: Dictionary, dir: Vector3) -> Vector3:
	var l: Array = p.l949
	if p.react == "look" or Game.level == null or float(l[1]) < float(Game.level.get_node("Panic/Crowd").t): p.erase("l949"); return dir
	return (l[0] as Vector3) - (p.pos as Vector3)
