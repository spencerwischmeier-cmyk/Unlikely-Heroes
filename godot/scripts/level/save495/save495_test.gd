extends "res://scripts/level/save207/save207_test.gd"
## save495 sweep (`--save495-test=<case,case>`, with --no-capture --save=<name>; NOT --no-title, --no-bots or
## --no-cutscenes; --fixed-fps 60 before the `--` makes it quicker). The save207 test's quits, over every story zone,
## every checkpoint and the gaps between two saves:
##   mid:<zone>   the zone started, some of it done, soft quit: the zone starts over, the fight's sprockets are not kept
##   clr:<zone>   the zone just cleared (its pay partly picked up, partly in the air), hard quit at once: all of it is kept
##   cp:<i>       everything done, Continue from checkpoint i: free roam, on solid floor, nothing started
##   once         a secret cache and a mast sprocket taken mid-fight, soft quit: their pay stays, the fight's doesn't
##   air          a fight started with 5 sprockets still in the air from before it, soft quit: those 5 stay
##   bossgap      the Crane Bot down, hard quit 1 s later (before the outro starts): Continue plays it, the pile is kept
##   close        the window closed mid-walk: what was earned since the last save is in the file
##   closetitle   the window closed on the title: the save is untouched
##   laid         laid sprockets picked up in the docks, terrace and gardens, soft quit: paid once, gone after Continue
##   laidfight    the same during a fight: their pay stays, the fight's doesn't
## `mid` / `clr` / `cp` alone run every zone / checkpoint. Row per case: "[save495] ROW ...".
var arg := ""

func _cases() -> Array:
	var want: Array = ["mid", "clr", "cp", "once", "air", "bossgap", "close", "closetitle", "laid", "laidfight"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save495-test="): want = Array(a.substr(15).split(",", false))
	var out: Array = []
	for w in want:
		if w in ["mid", "clr"]:
			for z in Game.level.zones: if z.get("kind", "") != "reach" and not (w == "clr" and z.get("kind", "") == "boss"): out.append(w + ":" + z.id)
		elif w == "cp": for i in Game.level.checkpoints.size(): out.append("cp:%d" % i)
		elif w.begins_with("cp:") and w.contains("-"):
			for i in range(int(w.substr(3).get_slice("-", 0)), mini(int(w.get_slice("-", 1)) + 1, Game.level.checkpoints.size())): out.append("cp:%d" % i)
		else: out.append(w)
	return out

func _run() -> void:
	while not is_inside_tree() or Game.level == null or Game.player == null or Game.story == null or Game.main == null or Game.main.get_node_or_null("Menus") == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if Game.SAVE_PATH == "user://save.json": Game.SAVE_PATH = "user://save495_test.json"
	if not Game.has_meta(KEY): Game.set_meta(KEY, { i = 0, step = "setup", fails = 0, failed = [], t0 = Time.get_ticks_msec(), snap = {} })
	st = Game.get_meta(KEY)
	for i in 20:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var cs := _cases()
	if int(st.i) >= cs.size(): _finish(); return
	st.cur = cs[int(st.i)]
	var k: String = str(st.cur).get_slice(":", 0)
	arg = str(st.cur).get_slice(":", 1) if str(st.cur).contains(":") else ""
	print("[save495] ---- %s (%s)" % [st.cur, st.step])
	if st.step == "setup": await Callable(self, "_setup_" + k).call()
	else:
		await _continue()
		await Callable(self, "_check_" + k).call()
		_next()

# ---------------------------------------------------------------- helpers
func _before(zid: String) -> Dictionary:
	var o := {}
	for z in Game.level.zones:
		if z.id == zid: break
		o["skyharbor:" + z.id] = true
	return o

func _near_cp(zid: String) -> Array:
	var z: Dictionary = Game.level.zones[_zi(zid)]
	var c: Vector2 = z.rect.get_center()
	var best := 0; var bd := INF
	for i in Game.level.checkpoints.size():
		var p: Vector3 = Game.level.checkpoints[i].pos
		var d := Vector3(p.x, p.y, p.z).distance_to(Vector3(c.x, float(z.get("y", 0.0)), c.y))
		if d < bd: bd = d; best = i
	return _cp(best)

func _air() -> int:
	return Game.combat.pickups.filter(func(p): return p.kind == "nut").size() * 10

func _story_ready() -> void:
	var s: Node = Game.story
	await _wait_until(func(): return s.index >= 0 and _playing() == "", 60.0)

## some of the zone done: up to n bots scrapped (they drop their sprockets), or one switch thrown
func _some(n: int) -> int:
	var s: Node = Game.story
	var k := 0
	await _wait_until(func(): return not (s.alive as Array).filter(func(b): return is_instance_valid(b) and not b.dead).is_empty(), 18.0)
	for b in s.alive.duplicate():
		if k >= n: break
		if is_instance_valid(b) and not b.dead:
			Game.player.global_position = b.global_position + Vector3(0, 0.5, 0); Game.player.velocity = Vector3.ZERO
			b.die(); k += 1
			await _secs(0.2)
	return k

# ---------------------------------------------------------------- mid-zone, soft quit
func _enter(zid: String) -> bool:
	_write({ nuts = 500, completed = _before(zid), checkpoint_pos = _near_cp(zid) })
	await _start_continue()
	await _story_ready()
	var s: Node = Game.story
	_ok("the story is at the zone", s.index == _zi(zid) or _zi(zid) == 0, "index %d want %d" % [s.index, _zi(zid)])
	_into(zid)
	var z: Dictionary = Game.level.zones[_zi(zid)]
	return await _wait_until(func():
		if not s.active: Game.player.global_position = Vector3(z.rect.get_center().x, float(z.get("y", 0.0)) + 0.3, z.rect.get_center().y); Game.player.velocity = Vector3.ZERO
		return s.active and s.index == _zi(zid), 25.0)

func _setup_mid() -> void:
	var up := await _enter(arg)
	_ok("the zone starts", up)
	Game.combat.invuln = 999.0
	var kind: String = Game.level.zones[_zi(arg)].get("kind", "")
	if kind == "boss": await _wait_until(func(): return _playing() == "", 60.0)
	var n := 0
	if kind == "" or not (Game.level.zones[_zi(arg)].get("guards", []) as Array).is_empty(): n = await _some(2)
	if kind == "activate" and Game.story.switches.size() > 1:
		var sw = Game.story.switches[0]
		if is_instance_valid(sw): sw.damage(1.0, sw.center(), Vector3.ZERO)
	await _secs(2.5)
	st.snap.paid = Game.nuts() - 500 + _air()
	st.snap.n = n
	if not Game.story.active: _ok("still mid-zone at the quit", false)
	_quit(true)

func _check_mid() -> void:
	await _story_ready()
	await _safe()
	_kept(500)
	var s: Node = Game.story
	var zi := _zi(arg)
	_ok("the story is back at the zone", s.index == zi, "index %d want %d" % [s.index, zi])
	_into(arg)
	var again := await _wait_until(func(): return s.active and s.index == zi, 25.0)
	_ok("walking in starts it again", again)
	print("[save495] ROW mid %s scrapped %d, paid %d at the quit, wallet after Continue checked 500 (now %d)" % [arg, int(st.snap.get("n", 0)), int(st.snap.get("paid", 0)), Game.nuts()])

# ---------------------------------------------------------------- just cleared, the game closed
func _setup_clr() -> void:
	var up := await _enter(arg)
	_ok("the zone starts", up)
	Game.combat.invuln = 999.0
	var kind: String = Game.level.zones[_zi(arg)].get("kind", "")
	if kind == "" or not (Game.level.zones[_zi(arg)].get("guards", []) as Array).is_empty(): await _some(2)
	else: Game.combat.drop_nuts(Game.player.global_position + Vector3(0, 1, 0), 6)
	await _wait_until(func(): return Game.nuts() > 500, 8.0)
	Game.combat.drop_nuts(Game.player.global_position + Vector3(0, 2, 0), 3)      # (some still in the air at the clear)
	var s: Node = Game.story
	s._clear(Game.level.zones[_zi(arg)])
	st.snap.want = Game.nuts() + _air()
	_quit(false)

func _check_clr() -> void:
	await _story_ready()
	var cut := _playing() != ""
	await _safe("", false)
	_kept(int(st.snap.want))
	var s: Node = Game.story
	_ok("the story is past the zone", s.index > _zi(arg), "index %d" % s.index)
	print("[save495] ROW clr %s want %d have %d cutscene %s" % [arg, int(st.snap.want), Game.nuts(), cut])

# ---------------------------------------------------------------- free roam, every checkpoint
func _setup_cp() -> void:
	var all := {}
	for z in Game.level.zones: all["skyharbor:" + z.id] = true
	_write({ nuts = 1500, completed = all, checkpoint_pos = _cp(int(arg)) })
	st.snap.file = _file()
	st.step = "check"
	await _continue(false)
	await _story_ready()
	await _safe()
	var S := preload("res://scripts/level/save495/save495.gd")     # (a laid sprocket within reach of the checkpoint is picked up, once)
	S.note_laid()
	var by := 0
	for k in (Game.data.laid if Game.data.get("laid") is Array else []): by += int(S._laid_value.get(k, 0))
	_kept(1500 + by)
	var s: Node = Game.story
	_ok("free roam: nothing started", s.finished and not s.active and _playing() == "", "finished %s active %s" % [s.finished, s.active])
	var p: Vector3 = Game.player.global_position
	var want: Vector3 = Game.level.checkpoints[int(arg)].pos
	_ok("on the checkpoint that was saved", p.distance_to(want) < 1.5, "%.1f m" % p.distance_to(want))
	var yaw := float(Game.cam.yaw)
	print("[save495] ROW cp %s at %s clear ahead/behind %.2f, %d live bots" % [arg, want.snapped(Vector3(0.1, 0.1, 0.1)), _room(p, yaw), get_tree().get_nodes_in_group("targets").filter(func(b): return "hp" in b and not b.dead and b.has_method("die")).size()])
	_next()

func _room(p: Vector3, yaw: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(sin(yaw) * 3.0, 1.2, cos(yaw) * 3.0)); q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
	var h := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
	return 3.0 if h.is_empty() else (p + Vector3(0, 1.2, 0)).distance_to(h.position)

# ---------------------------------------------------------------- one-time pay inside a fight
func _setup_once() -> void:
	var up := await _enter("plaza")
	_ok("the plaza fight starts", up)
	Game.combat.invuln = 999.0
	await _some(2)
	await _wait_until(func(): return _air() == 0, 10.0)
	st.snap.fight = Game.nuts() - 500
	var before := Game.nuts()
	Game.collect("cache", "sec_flue"); Game.combat.drop_nuts(Game.player.global_position + Vector3(0, 1, 0), 14)     # (as w_secrets does)
	Game.collect("mast_sprocket", "s495"); Game.add_nuts(10)                                                         # (as mast_fx does)
	(Game.data.collected as Dictionary)["plaza:busker"] = true; Game.combat.drop_nuts(Game.player.global_position + Vector3(0, 1, 0), 12)
	st.snap.once = _air() + Game.nuts() - before
	await _secs(1.0)
	_ok("still in the fight", Game.story.active)
	_quit(true)

func _check_once() -> void:
	await _safe()
	_kept(500 + int(st.snap.once))
	print("[save495] ROW once fight paid %d, one-time finds %d, kept %d" % [int(st.snap.fight), int(st.snap.once), Game.nuts() - 500])

func _setup_air() -> void:
	_write({ nuts = 500, completed = _before("plaza"), checkpoint_pos = _cp(0) })     # (not in the plaza: the fight mustn't start yet)
	await _start_continue()
	await _story_ready()
	_ok("no fight yet", not Game.story.active)
	_into("plaza")
	Game.combat.drop_nuts(Game.player.global_position + Vector3(0, 9, 0), 5)
	_ok("the plaza fight starts", await _wait_until(func(): return Game.story.active, 20.0))
	st.snap.left = _air()
	Game.combat.invuln = 999.0
	await _some(1)
	await _secs(2.0)
	_quit(true)

func _check_air() -> void:
	await _safe()
	_kept(550)
	print("[save495] ROW air %d still in the air at the fight's start, kept %d of 50" % [int(st.snap.left), Game.nuts() - 500])

# ---------------------------------------------------------------- between the Crane Bot's end and the outro
func _setup_bossgap() -> void:
	_write({ nuts = 2000, completed = _before("yard"), checkpoint_pos = _cp(15) })
	await _start_continue()
	await _story_ready()
	var s: Node = Game.story
	s._boss_down(Game.level.zones[_zi("yard")], Game.player.global_position + Vector3(0, 1, 3))
	await _secs(1.0)
	_ok("the outro hasn't started at the quit", _playing() == "")
	st.snap.want = Game.nuts() + _air()
	_quit(false)

func _check_bossgap() -> void:
	var on := await _wait_until(func(): return _playing() == "outro", 8.0)
	_ok("Continue plays the outro", on, "playing '%s'" % _playing())
	await _safe(" after it", not on)
	_kept(int(st.snap.want))
	_ok("free roam", Game.story.finished and not Game.story.active)
	_ok("the save no longer waits on it", not _file().has("s207_cut"))

# ---------------------------------------------------------------- the window closed
func _setup_close() -> void:
	_write({ nuts = 500, completed = _before("docks"), checkpoint_pos = _cp(1) })
	await _start_continue()
	await _story_ready()
	Game.add_nuts(120)
	Game.combat.wdata["arc_lancer"].xp = 7; Game.combat._store()
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_quit(false)

func _check_close() -> void:
	await _safe()
	_kept(620)
	_ok("weapon XP kept", int(Game.combat.wdata["arc_lancer"].xp) >= 7, str(Game.combat.wdata["arc_lancer"].xp))

func _setup_closetitle() -> void:
	_write({ nuts = 777, completed = _before("docks"), checkpoint_pos = _cp(1) })
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(3)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_quit(false)

func _check_closetitle() -> void:
	await _safe()
	_kept(777)

# ---------------------------------------------------------------- laid sprockets
const G400 := preload("res://scripts/level/grab400/grab400.gd")

func _left(nm: String) -> Array:
	var o: Node = Game.level.find_child(nm, true, false)
	return G400.items(o).filter(func(s): return not s.get("taken", false) and G400.node_of(s) != null) if o else []

func _take(nm: String, n: int) -> void:
	for k in n:
		var l := _left(nm)
		if l.is_empty(): return
		var at: Vector3 = G400.node_of(l[0]).global_position
		for f in 12:
			Game.player.global_position = at - Vector3(0, 0.6, 0); Game.player.velocity = Vector3.ZERO
			await get_tree().physics_frame

func _laid(fight: bool) -> void:
	if fight: _ok("the fight starts", await _enter("plaza"))
	else:
		_write({ nuts = 500, completed = _before("yard"), checkpoint_pos = _cp(1) })
		await _start_continue(); await _story_ready()
	Game.combat.invuln = 999.0
	if fight:
		await _some(2)
		await _wait_until(func(): return _air() == 0, 10.0)
	var w := Game.nuts()
	st.snap.n0 = {}; st.snap.left = {}
	for nm in ["DocksAnim", "TerraceLife", "GardenLife"]:
		st.snap.n0[nm] = _left(nm).size()
		await _take(nm, 3)
	await _secs(0.5)
	for nm in st.snap.n0: st.snap.left[nm] = _left(nm).size()
	st.snap.got = Game.nuts() - w
	_ok("some picked up", int(st.snap.got) > 0, "%d" % int(st.snap.got))
	_quit(true)

func _setup_laid() -> void: await _laid(false)
func _setup_laidfight() -> void: await _laid(true)

func _check_laid() -> void:
	var left := {}
	for nm in st.snap.n0: left[nm] = _left(nm).size()
	_ok("the ones picked up are gone, the rest are there", str(left) == str(st.snap.left), "%s, at the quit %s, at first %s" % [left, st.snap.left, st.snap.n0])
	await _safe()
	_kept(500 + int(st.snap.got))
	print("[save495] ROW %s picked up %d, left %s of %s" % [st.cur, int(st.snap.got), left, st.snap.n0])
func _check_laidfight() -> void: await _check_laid()
