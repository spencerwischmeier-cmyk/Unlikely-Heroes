extends Node
## `--react71-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): react71's clusters in the Dock Plaza,
## Cargo Docks and Container Row are placed, and each answers a dash (light props tumble), a shot (a lantern swings) and a
## landing (a puddle splashes), with no collision under them.

var R: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[react71-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

## t823: waits in 60ths of a second, not in frames (react44_test.gd says why)
func _sixtieth() -> float:
	return clampf(get_process_delta_time() * 60.0, 0.01, 1.0)

func _frames(n: int) -> void:
	var c := 0.0
	while c < n - 0.001:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		c += _sixtieth()

func _area_items(rect: Rect2, pred: Callable) -> Array:
	var out := []
	for it in R.items:
		var h: Vector3 = it.home
		if rect.grow(2.0).has_point(Vector2(h.x, h.z)) and pred.call(it): out.append(it)
	return out

## t701: which lantern to shoot and from which side (react44_test.gd's _clear_shot, kept to the area's own lanterns): the first
## that a bolt reaches from 3 m off, along combat's bolt ray (mask 1|4, Vesk excluded) to 0.6 m past it, with nothing between.
## Container Row's first lantern has Y_smelter west of it, where every shot came from. With no clear line anywhere it is the old
## shot, so the check still fails.
func _clear_shot(lamps: Array) -> Dictionary:
	var space := (self as Node).get_viewport().world_3d.direct_space_state
	for it in lamps:
		var at: Vector3 = it.home + Vector3(0, -0.4, 0)
		for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var rq := PhysicsRayQueryParameters3D.create(at - d * 3.0, at + d * 0.6); rq.collision_mask = 1 | 4
			rq.exclude = [Game.player.get_rid()]
			if space.intersect_ray(rq).is_empty(): return { it = it, at = at, dir = d }
	return { it = lamps[0], at = lamps[0].home + Vector3(0, -0.4, 0), dir = Vector3(1, 0, 0) }

func _run() -> void:
	for i in 600:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_check("placed %d props (%d skipped)" % [R.stats.placed, R.stats.skipped], R.stats.placed > 60 and R.stats.ready)
	var L = R.get_parent()
	for i in 3600:   # props211: calm172 thins some props a while after placement; pick ours after it (it freed the test's can)
		if L.get_node_or_null("Calm172") == null or bool(L.get_node("Calm172").get("_done")): break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var areas := { plaza = L.islands.plaza, pier_a = L.islands.pier_a, yard_row = L.islands.yard_row }
	for k in areas:
		var n := _area_items(areas[k], func(it): return true).size()
		var kn := _area_items(areas[k], func(it): return it.kind == "knock").size()
		_check("%s has props (%d, %d knockable)" % [k, n, kn], n >= 8 and kn >= 3)
	# f1171: arena406 makes the vending machines solid on purpose; nothing else here may be
	var solid := R.find_children("*", "CollisionObject3D", true, false).filter(func(c): return not (c.name == "Arena406Solid" and c.get_parent().has_node("Swing")))
	for c in solid: print("[react71-test] solid: ", R.get_path_to(c), " at ", c.global_position)
	_check("no collision under the props but the vending machines", solid.is_empty())
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	var dir := Vector3(1, 0, 0.2).normalized()
	for k in areas:
		var kn: Array = _area_items(areas[k], func(it): return it.kind == "knock" and it.sub in ["can_red", "can_blue", "bucket", "bucket_o", "scrap", "bottle", "cone"])
		if kn.is_empty(): _check("%s: a light prop to dash through" % k, false); continue
		var it: Dictionary = kn[0]
		var kp: Vector3 = it.home
		pl.global_position = kp - dir * 4.0 + Vector3(0, 0.1, 0)
		await _frames(40)
		var c := 0.0
		while c < 29.999:
			var st := _sixtieth(); c += st
			pl.global_position += dir * 0.28 * st
			pl.velocity = dir * 16.0; pl.dash_t = 0.1; pl.since_dash = 0.0; pl.grounded = true
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var moved: float = (it.node as Node3D).global_position.distance_to(it.home)
		_check("%s: a dash knocks a %s (moved %.2f m)" % [k, it.sub, moved], moved > 0.15)
		pl.dash_t = 0.0; pl.velocity = Vector3.ZERO
		# a shot rings a lantern
		var lamps: Array = _area_items(areas[k], func(i2): return i2.sub == "lamp")
		if not lamps.is_empty():
			var pick := _clear_shot(lamps)
			var lp: Dictionary = pick.it
			var at: Vector3 = pick.at
			var sd: Vector3 = pick.dir
			print("[react71-test] %s: shooting lantern %d of %d along %s" % [k, lamps.find(lp) + 1, lamps.size(), sd])
			pl.global_position = at - sd * 6.0 + Vector3(0, 0.1 - at.y + lp.floor_y, 0)
			lp.cd = 0.0
			# the lantern list refreshes every 0.3 s of frame time and bolts move on physics ticks: wait on physics ticks
			# (not rendered frames, which headless runs far faster than 60 Hz)
			for i in 40:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
			await _frames(2)
			var nd := Node3D.new(); Game.combat.add_child(nd); nd.global_position = at - sd * 3.0
			Game.combat.bolts.append({ node = nd, vel = sd * 55.0, life = 0.3, dmg = 1.0, wpn = "scatter_bloom", kind = "pellet", pierce = 0, o = nd.global_position })
			var swung := false
			for i in 90:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				if (lp.D as Vector2).length() > 0.02 or (lp.W as Vector2).length() > 0.05: swung = true; break
			_check("%s: a shot sets a lantern swinging" % k, swung)
	var pud: Array = _area_items(areas.plaza, func(it): return it.kind == "puddle")
	if pud.is_empty(): pud = R.items.filter(func(it): return it.kind == "puddle")
	var s0: int = R.stats.splashes
	pl.global_position = (pud[0].home as Vector3) + Vector3(0.5, 0.1, 0)
	await _frames(30)
	R.shock(pud[0].home + Vector3(0.5, 0, 0), 0.8)
	_check("a landing splashes a puddle", R.stats.splashes > s0)
	var settled := false
	var c2 := 0.0
	while c2 < 899.999:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		c2 += _sixtieth()
		if R.active.is_empty(): settled = true; break
	_check("everything settles and sleeps (active %d)" % R.active.size(), settled)
	print("[react71-test] %s (%d failed)" % ["ALL PASS" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(0 if _fails == 0 else 1)
