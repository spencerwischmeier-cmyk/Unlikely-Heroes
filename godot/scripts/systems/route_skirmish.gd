extends Node
## Route skirmishes: small optional fights on the transition routes that had no action. Each fires once
## per save, the first time Vesk walks onto its route, and is short:
##   lantern   Lantern Bridge (plaza -> terrace): a pair of Tin Hornets swoop in over the lanterns
##   gangway   Freight Gangway (plaza -> docks): two Scrap Rollers drop in further along the deck
##   cableway  Cableway station (gallery -> mast): a Plated Roller guards the station deck
## They never block the path (no barricades, nothing to clear before moving on): walk away and the
## leftovers break off and fizzle once Vesk is well clear. A skirmish is skipped when its area's story
## zone is already complete, while a story fight is running, and with --no-bots, traversal tests,
## enemy tests or `--no-route-skirmish`. Beating one shows a "SKIRMISH CLEAR" stamp (fight_reward.gd).
## `--skirmish-test=leave|story|chase|save` drives the other paths (see _test). `--skirmish-log` prints what happens; `--skirmish-test` also knocks the bots out 4 s in (flow test,
## e.g. with --at=lantern / --at=gangway / --at=cableway) and quits after the stamp.

## id, island (route rect in Game.level.islands), height key, story zone that makes it moot, bots, spawn
## points along the route (0..1 from the rect's west/south end), the stamp title
const SPOTS := [
	{ id = "lantern", island = "plaza_bridge_west", y = 0.0, after = "terrace", bots = ["hornet", "hornet"], at = [0.3, 0.7], title = "BRIDGE SKIRMISH CLEAR" },
	{ id = "gangway", island = "pier_gangway", y = 0.0, after = "docks", bots = ["roller", "roller"], at = [0.55, 0.8], title = "GANGWAY SKIRMISH CLEAR" },
	{ id = "cableway", island = "mast_cable_station", y = 6.6, after = "mast", bots = ["plated"], at = [0.5], title = "STATION SKIRMISH CLEAR" },
]
const LEAVE_R := 45.0

var off := false
var log_on := OS.get_cmdline_user_args().has("--skirmish-log")
var active: Dictionary = {}     # the running skirmish: spot + bots
var check_t := 0.0
var started := 0
var test_mode := ""             # --skirmish-test=leave|story|chase|save (see _test)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a in ["--no-route-skirmish", "--no-bots"] or a.begins_with("--traverse") or (a.begins_with("--enemy-test") and a != "--enemy-test=skirmish"): off = true
		if a.begins_with("--skirmish-test="): test_mode = a.substr(16)
	if off: set_process(false)

func _done(id: String) -> bool:
	var d = Game.data.get("skirmishes", {})
	return d is Dictionary and d.get(id, false)

func _mark(id: String) -> void:
	var d = Game.data.get("skirmishes", {})
	if not (d is Dictionary): d = {}
	d[id] = true; Game.data["skirmishes"] = d

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or Game.level == null or Game.input_locked: return
	if not active.is_empty(): _tick_active(pl); return
	check_t -= dt
	if check_t > 0.0: return
	check_t = 0.25
	var st: Node = Game.story
	if st and st.get("active"): return          # never on top of a story fight
	var p := pl.global_position
	for s in SPOTS:
		if _done(s.id): continue
		var r: Rect2 = Game.level.islands.get(s.island, Rect2())
		if r.size.x <= 0.0: continue
		if not r.grow(-0.5).has_point(Vector2(p.x, p.z)) or absf(p.y - float(s.y)) > 3.0: continue
		_mark(s.id)
		if Game.is_complete(s.after): continue     # the area is done: the route stays quiet
		_start(s, r, p)
		return

func _start(s: Dictionary, r: Rect2, p: Vector3) -> void:
	var along_x := r.size.x >= r.size.y
	var bots: Array = []
	# spawn ahead of Vesk along the route (the far end from where he came on), in view
	var from_low := (p.x - r.position.x < r.size.x * 0.5) if along_x else (p.z - r.position.y < r.size.y * 0.5)
	for i in s.bots.size():
		var u: float = s.at[i] if from_low else 1.0 - float(s.at[i])
		var q := Vector2(lerpf(r.position.x, r.end.x, u), r.get_center().y + (i - 0.5) * 2.0) if along_x \
			else Vector2(r.get_center().x + (i - 0.5) * 2.0, lerpf(r.position.y, r.end.y, u))
		if r.size.x < 12.0 and r.size.y < 12.0:     # the small station deck: the far side from Vesk, not on top of him
			var away := r.get_center() - Vector2(p.x, p.z)
			q = r.get_center() + (away.normalized() if away.length() > 0.5 else Vector2(1, 0)) * minf(r.size.x, r.size.y) * 0.32
		var b: Node3D = Game.main.spawn_bot(s.bots[i], Vector3(q.x, float(s.y), q.y), r.grow(-0.4))
		if b: bots.append(b)
	active = { spot = s, bots = bots, rect = r }
	started += 1
	if test_mode != "": _test.call_deferred()
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr and fr.has_method("begin_fight"): fr.begin_fight()
	var vc: Node = Game.main.get_node_or_null("VeskCalls") if Game.main else null
	if not (vc and vc.has_method("leads") and vc.leads("skirmish")) and randf() < 0.7: Snd.bark("dodger", "spawn")
	if log_on: print("[skirmish] %s started: %s" % [s.id, s.bots])
	if OS.get_cmdline_user_args().has("--skirmish-test"):
		get_tree().create_timer(4.0, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(func():
			for b in bots: if is_instance_valid(b) and not b.dead: b.die(false))

func _tick_active(pl: Node3D) -> void:
	var bots: Array = (active.bots as Array).filter(func(b): return is_instance_valid(b) and not b.dead)
	active.bots = bots
	var s: Dictionary = active.spot
	if bots.is_empty():
		var fr: Node = Game.main.get_node_or_null("FightReward")
		if fr and fr.has_method("finish_fight"): fr.finish_fight(s.title)
		if log_on: print("[skirmish] %s cleared" % s.id)
		if OS.get_cmdline_user_args().has("--skirmish-test"): get_tree().create_timer(4.0).timeout.connect(get_tree().quit)
		active = {}
		return
	# Vesk moved on (or a story fight started): the leftovers break off and fizzle out
	var r: Rect2 = active.rect
	var far := Vector2(pl.global_position.x, pl.global_position.z).distance_to(r.get_center()) > LEAVE_R + r.size.length() * 0.5
	var st: Node = Game.story
	if far or (st and st.get("active")):
		for b in bots: b.die(true)
		if log_on: print("[skirmish] %s abandoned" % s.id)
		var fr: Node = Game.main.get_node_or_null("FightReward")
		if fr: fr.set("in_fight", false)
		active = {}

## Headless checks of the paths a flow test doesn't reach (start with --at=<route> --no-cutscenes):
##   leave  Vesk is moved 70 m off: the leftovers must fizzle
##   story  Vesk is dropped into the next story fight zone: they must fizzle once it starts
##   chase  Vesk walks 25 m off the route for 6 s (hornets should follow and keep fighting), then leaves
##   save   the game is saved mid-skirmish; the save must remember the skirmish (it never refires)
func _test() -> void:
	var bad := ""                # t859: a verdict
	var pl: Node3D = Game.player
	var r: Rect2 = active.get("rect", Rect2())
	var spot: Dictionary = active.get("spot", {})
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
	match test_mode:
		"leave":
			pl.global_position = Vector3(r.get_center().x, 0.1, r.get_center().y) + Vector3(0, 0, 70)
			if not _on_floor(pl.global_position): pl.global_position = Game.level.start_pos
		"story":
			var st: Node = Game.story
			var idx := int(st.get("index"))
			var z: Dictionary = st.zones[clampi(idx, 0, st.zones.size() - 1)]
			for j in range(maxi(idx, 0), st.zones.size()):
				if st.zones[j].get("kind", "") == "": z = st.zones[j]; break
			var c: Vector2 = z.rect.get_center()
			st.index = st.zones.find(z); st.active = false
			pl.global_position = Vector3(c.x, z.get("y", 0.0) + 0.3, c.y)
			print("[skirmish-test] into story zone ", z.id)
		"chase":
			# run toward the area this route leads to (lantern: the Market Terrace) with the bots on Vesk's
			# heels, stop short of its zone, then step into its story fight: they must break off, not join the wave
			var st: Node = Game.story
			var zi := -1
			for j in st.zones.size(): if st.zones[j].id == spot.get("after", ""): zi = j
			var zr: Rect2 = st.zones[zi].rect if zi >= 0 else r
			var c3 := Vector3(zr.get_center().x, pl.global_position.y, zr.get_center().y)
			var dir := (c3 - pl.global_position).normalized()
			var gap: float = maxf(zr.size.x, zr.size.y) * 0.5 + 6.0
			for k in 12:     # a run, not a teleport, so the chasers have to keep up
				var to := c3 - dir * gap
				pl.global_position = pl.global_position.move_toward(Vector3(to.x, pl.global_position.y, to.z), 2.5)
				if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
			var near := 0
			for b in active.get("bots", []):
				if is_instance_valid(b) and not b.dead and (b as Node3D).global_position.distance_to(pl.global_position) < 22.0: near += 1
			print("[skirmish-test] at the %s edge %d of %d bots still on Vesk" % [spot.after, near, (active.get("bots", []) as Array).size()])
			if zi >= 0:
				st.index = zi; st.active = false
				pl.global_position = Vector3(c3.x, st.zones[zi].get("y", 0.0) + 0.3, c3.z)
				if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
				print("[skirmish-test] in the %s fight: story active=%s, skirmish still active=%s" % [st.zones[zi].id, st.active, not active.is_empty()])
		"save":
			Game.save()
			var d = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
			if not (d is Dictionary and (d.get("skirmishes", {}) as Dictionary).has(spot.id)): bad = "the save forgot it"
			print("[skirmish-test] saved mid-skirmish, save remembers it: ", d is Dictionary and (d.get("skirmishes", {}) as Dictionary).has(spot.id))
			# Continue from that save: the leftovers are gone (bots aren't saved), and walking the route again
			# must not restart it
			Game.data.erase("skirmishes")
			Game.load_save()
			# (Continue is only on the title, i.e. a fresh launch: no bots and no running skirmish)
			for b in active.get("bots", []): if is_instance_valid(b): b.queue_free()
			active = {}
			var fr: Node = Game.main.get_node_or_null("FightReward")
			if fr: fr.set("in_fight", false)
			var back := pl.global_position
			pl.global_position = Game.level.start_pos
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
			pl.global_position = back
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.0): return
			if started != 1: bad = "started %d times after Continue" % started
			print("[skirmish-test] after Continue and walking the route again: started %d time(s) (want 1)" % started)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 5.0): return
	if test_mode != "save" and not active.is_empty(): bad = "it did not break off"
	print("[skirmish-test] %s done, active=%s" % [test_mode, not active.is_empty()])
	print("[skirmish-test] %s" % ("ALL PASS" if bad == "" else "FAILED: " + bad))
	get_tree().quit(0 if bad == "" else 1)

func _on_floor(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5, 0), p - Vector3(0, 5, 0)); q.collision_mask = 1
	return not Game.main.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
