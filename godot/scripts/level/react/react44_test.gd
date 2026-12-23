extends Node
## `--react-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): the reactive props
## (react44.gd) answer a dash, a hard landing and a shot, settle again, go home, and never end up on a route
## (no collision anywhere, nothing past its travel limit, floor under every resting prop).

var R: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[react-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

const FIX327_DOC := "react327: --no-react327 runs the old steps"
var FIX327: bool = not OS.get_cmdline_user_args().has("--no-react327")

## t823: how much of a 60th of a second the last frame took, at most 1. The waits below count these, not frames: 25 frames are
## 0.4 s at 60 a second but 0.17 s at 144, shorter than the 0.3 s react44 takes to list the props near Vesk, so a fast machine
## landed beside a puddle that wasn't listening yet. At 60 frames a second or fewer nothing changed.
func _sixtieth() -> float:
	return clampf(get_process_delta_time() * 60.0, 0.01, 1.0)

func _frames(n: int) -> void:
	var c := 0.0
	while c < n - 0.001:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		c += _sixtieth()

func _near_item(pred: Callable, from: Vector3) -> Dictionary:
	var best := {}; var bd := 1e9
	for it in R.items:
		if not pred.call(it) or not is_instance_valid(it.node): continue   # phone426: a prop props211 removed
		var d: float = (it.home as Vector3).distance_to(from)
		if d < bd: bd = d; best = it
	return best

## flake443: the prop of kind `sub` nearest `from` that a bolt can reach, and the way to shoot it: from 3 m out on one of
## four sides, along combat's bolt ray (mask 1|4, Vesk excluded), to 0.6 m past it, with nothing in between.
## Falls back to the nearest prop shot along +x (the old shot), so a level with no clear line still fails loudly.
func _clear_shot(sub: String, from: Vector3) -> Dictionary:
	var c: Array = R.items.filter(func(i): return i.sub == sub and is_instance_valid(i.node))
	c.sort_custom(func(a, b): return (a.home as Vector3).distance_to(from) < (b.home as Vector3).distance_to(from))
	var space := (self as Node).get_viewport().world_3d.direct_space_state
	for it in c.slice(0, 8):
		var at: Vector3 = it.home + (Vector3(0, 0.5, 0) if sub == "drum" else Vector3(0, -0.4, 0))
		for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var rq := PhysicsRayQueryParameters3D.create(at - d * 3.0, at + d * 0.6); rq.collision_mask = 1 | 4
			rq.exclude = [Game.player.get_rid()]
			if space.intersect_ray(rq).is_empty(): return { it = it, at = at, dir = d }
	var it0: Dictionary = c[0] if not c.is_empty() else {}
	return { it = it0, at = it0.home + (Vector3(0, 0.5, 0) if sub == "drum" else Vector3(0, -0.4, 0)), dir = Vector3(1, 0, 0) }

func _run() -> void:
	for i in 600:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check("placed %d props (%d skipped)" % [R.stats.placed, R.stats.skipped], R.stats.placed > 100 and R.stats.ready)
	var kinds := {}
	# phone497: what was PLACED (react44 counts it). vis189 takes the blank cloth banners out again as soon as the placing is
	# done, and whether that came before this line changed from build to build (the web copy "missed" the banners)
	kinds = R.stats.by
	print("[react-test] by kind: ", kinds)
	var need := ["lamp", "bell", "banner", "drum", "sheet", "tuft", "shrub", "vend", "water", "oil", "scrap", "can_red"]
	var missing := []
	for k in need: if not kinds.has(k): missing.append(k)
	_check("every prop type was placed (missing %s)" % [missing], missing.is_empty())
	var cols := R.find_children("*", "CollisionObject3D", true, false)
	_check("no collision anywhere under the props (%d)" % cols.size(), cols.is_empty())
	# phone426: props211 removes the props that sit clipped inside something at home, once, when calm172 is done (or
	# after 4000 frames). The test used to pick its props before that and race it: a picked can freed mid-dash ("Trying
	# to cast a freed object"), or a picked drum removed before its shot. Wait for that one pass first.
	var p211: Node = R.get_parent().get_node_or_null("Props211")
	for i in 4200:
		if p211 == null or not is_instance_valid(p211) or bool(p211.get("_scanned")): break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	# (phone497) ... and vis189 did take them out: none left standing
	var va := OS.get_cmdline_user_args()
	if not va.has("--no-vis189") and not va.has("--no-vis189-banners"):
		var left: int = R.items.filter(func(it): return it.sub == "banner").size()
		_check("the blank banners are taken out again (%d left)" % left, left == 0)
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	# --- a dash through light props
	var kn := _near_item(func(it): return it.kind == "knock" and it.sub in ["scrap", "can_red", "bucket"], Vector3(0, 0, 135))
	var kp: Vector3 = kn.home
	var dir := Vector3(1, 0, 0.2).normalized()
	pl.global_position = kp - dir * 4.0 + Vector3(0, 0.1, 0)
	await _frames(40)
	var hits0: int = R.stats.hits
	var c := 0.0
	while c < 29.999:
		var st := _sixtieth(); c += st
		pl.global_position += dir * 0.28 * st
		pl.velocity = dir * 16.0; pl.dash_t = 0.1; pl.since_dash = 0.0; pl.grounded = true
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var moved: bool = (kn.node as Node3D).global_position.distance_to(kn.home) > 0.15
	_check("dash knocks a light prop (%s moved %.2f m)" % [kn.sub, (kn.node as Node3D).global_position.distance_to(kn.home)], R.stats.hits > hits0 and moved)
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
	# --- a dash through foliage and a lantern swing
	var tf := _near_item(func(it): return it.sub in ["tuft", "shrub"], Vector3(-60, 8.8, -5))
	pl.global_position = (tf.home as Vector3) - dir * 3.0 + Vector3(0, 0.1, 0)
	await _frames(40)
	var bent := false
	c = 0.0
	while c < 23.999:
		var st := _sixtieth(); c += st
		pl.global_position += dir * 0.25 * st
		pl.velocity = dir * 15.0; pl.dash_t = 0.1; pl.since_dash = 0.0
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if (tf.D as Vector2).length() > 0.05: bent = true
	_check("foliage bends as he dashes through", bent)
	pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
	# --- a hard landing hops light props
	pl.set_physics_process(true)
	var kn2 := _near_item(func(it): return it.kind == "knock" and it.state == 0 and it.sub in ["can_red", "scrap", "bucket", "pipe", "gear"], Vector3(30, 0, 130))
	var lp: Vector3 = kn2.home
	pl.velocity = Vector3.ZERO
	pl.global_position = lp + Vector3(1.0, 5.0, 0.0)
	var hits1: int = R.stats.hits
	var hopped := false
	for i in 150:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		if (kn2.node as Node3D).global_position.distance_to(kn2.home) > 0.1 or kn2.state == 1: hopped = true
		if hopped: break
	_check("a hard landing hops a prop beside it (%s)" % kn2.sub, hopped and R.stats.hits > hits1)
	pl.set_physics_process(false)
	# --- a shot rings a lamp, a drum and a vending machine (a real combat bolt)
	var shot_ok := true
	for sub in ["lamp", "drum", "bell"]:
		# flake443: the phone's nearest drum stands 1.75 m east of a scrap heap (Spread_junk), so a bolt fired along +x from
		# 3 m west of it always hit the heap first (combat is right: the heap is solid). Shoot each prop from a side with a
		# clear line, nearest prop first, checked with combat's own ray (mask 1|4, Vesk excluded).
		var pick := _clear_shot(sub, Vector3(0, 0, 135))
		var it: Dictionary = pick.it
		var at: Vector3 = pick.at
		var sd: Vector3 = pick.dir
		pl.global_position = at - sd * 6.0 + Vector3(0, 0.1 - at.y + it.floor_y, 0)
		it.cd = 0.0
		await _frames(25)
		var nd := Node3D.new(); Game.combat.add_child(nd); nd.global_position = at - sd * 3.0
		Game.combat.bolts.append({ node = nd, vel = sd * 55.0, life = 0.3, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
		var h0: int = R.stats.hits
		var swung := false
		c = 0.0
		while c < 19.999:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			c += _sixtieth()
			if (it.D as Vector2).length() > 0.02 or (it.W as Vector2).length() > 0.05: swung = true
		print("[react-test] shot at %s: swung %s" % [sub, swung])
		if not swung:   # phone426: name what stood in the bolt's path (the same ray and mask as combat's bolts)
			var rq := PhysicsRayQueryParameters3D.create(at - sd * 3.0, at + sd * 0.6); rq.collision_mask = 1 | 4
			rq.exclude = [Game.player.get_rid()]
			var bh := (self as Node).get_viewport().world_3d.direct_space_state.intersect_ray(rq)
			print("[react-test]   %s at %s from %s: hits %d -> %d, in the bolt's path now: %s" % [sub, it.home, -sd, h0, R.stats.hits, (str(bh.collider.get_path()) + " at " + str(bh.position)) if bh else "nothing"])
		if not (swung and R.stats.hits > h0): shot_ok = false
	_check("a shot sets a lantern, a drum and a bell moving", shot_ok)
	# a puddle splashes under a landing
	var pud := _near_item(func(it): return it.kind == "puddle", Vector3(0, 0, 135))
	var s0: int = R.stats.splashes
	if FIX327:   # react327: land where the puddle is (blob262 pinned the layout; the last bell is 33 m from it, past NEAR_R)
		pl.global_position = pud.home + Vector3(0.5, 0.1, 0)
		await _frames(25)   # react44 rebuilds its near list every 0.3 s
	R.shock(pud.home + Vector3(0.5, 0, 0), 0.8)
	_check("a landing splashes a puddle", R.stats.splashes > s0)
	# the vending machine drops its can when thumped
	var vend := _near_item(func(it): return it.sub == "vend", Vector3(0, 0, 135))
	pl.global_position = vend.home + (vend.front as Vector3) * 3.0 + Vector3(0, 0.1, 0)
	await _frames(25)
	vend.cd = 0.0
	R.hit(vend, -(vend.front as Vector3), 1.0, vend.home)
	await _frames(5)
	_check("vending machine drops a can", (vend.can.node as Node3D).visible and vend.can.state != 0)
	# --- everything settles (sleeps) and nothing is left past its travel limit or off its floor
	var settled := false
	c = 0.0
	while c < 899.999:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		c += _sixtieth()
		if R.active.is_empty(): settled = true; break
	_check("everything settles and sleeps (active %d, resting %d)" % [R.active.size(), R.resting.size()], settled)
	for it in R.active: print("[react-test] still active: ", it.sub, " state ", it.get("state"), " D ", it.get("D"), " W ", it.get("W"), " v ", it.get("v"), " t ", it.get("t"))
	var strays := 0
	for it in R.items:
		if it.kind != "knock": continue
		var n: Node3D = it.node
		if not n.visible: continue
		if n.global_position.distance_to(it.home) > R.MAX_TRAVEL + 0.5: strays += 1; print("[react-test] stray far ", it.sub, n.global_position, it.home)
		elif it.state == 4 and not R._floor_at(n.global_position, it.floor_y): strays += 1; print("[react-test] stray floor ", it.sub, n.global_position, it.home, it.floor_y)
	_check("no prop past its travel limit or off its floor (%d strays)" % strays, strays == 0)
	# --- knocked props go home once Vesk is far away
	var far := Vector3(5000, 0, 5000)
	if FIX327:   # react327: Vesk (and so the camera) really leaves; rest274 keeps a prop put while the camera can see it
		pl.global_position = far + Vector3(0, 50, 0)
		pl.cam.snap(pl)   # (Vesk's physics is off in this test, so the camera only follows when told)
		await _frames(30)
	for it in R.resting.duplicate(): it.t = 60.0
	R._check_resting(far)
	await _frames(40)
	var home_ok := true
	for it in R.items:
		if it.kind == "knock" and (it.node as Node3D).visible and (it.node as Node3D).global_position.distance_to(it.home) > 0.05: home_ok = false
	_check("knocked props are back home and asleep (active %d)" % R.active.size(), home_ok and R.active.is_empty())
	print("[react-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(0 if _fails == 0 else 1)
