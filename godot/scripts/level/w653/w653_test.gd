extends Node
## `--w653-test[=<shots dir>]` on a finished save (--auto-continue --save=<copy of a --roam495-make save> --no-bots
## --no-cutscenes): walks Vesk into each area and checks the party, that it comes once, that nobody keeps a hand in the air,
## that a bot near stops it, and the single ones after. With a directory (xvfb): stills of the relief and the cheer.

const W653 := preload("res://scripts/level/w653/w653.gd")
const SPOTS := {plaza = Vector3(0, 0.3, 30), docks = Vector3(76, 0.3, 26)}
var W: Node
var fails := 0
var checks := 0
var dir := ""
var high := {}                      # crowd person's node id -> how far over the head a hand got, m
var cam: Camera3D = null
var hand_at := {}                   # the same id -> the right hand's distance from the head as drawn last, m

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--w653-test="): dir = a.substr(12)
	_run()

func _ok(v: bool, s: String) -> void:
	checks += 1
	if not v: fails += 1
	print("[w653-test] %s %s" % ["PASS" if v else "FAIL", s])

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(n: String) -> void:
	if dir == "": return
	RenderingServer.render_loop_enabled = true
	for j in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	RenderingServer.render_loop_enabled = false

func _go(p: Vector3) -> void:
	Game.player.global_position = p; Game.player.set("velocity", Vector3.ZERO)

func _watch() -> void:
	for a in W.acts:
		var m = a.m
		if m == null or not is_instance_valid(m) or m.has_meta("seen"): continue
		m.set_meta("seen", true)
		m.modification_processed.connect(func():
			var sk: Skeleton3D = m.get_skeleton()
			var at := func(b: String) -> float: return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin).y
			hand_at[m.get_instance_id()] = (sk.get_bone_global_pose(sk.find_bone("RightHand")).origin - sk.get_bone_global_pose(sk.find_bone("Head")).origin).length() * sk.global_basis.get_scale().x
			high[m.get_instance_id()] = maxf(high.get(m.get_instance_id(), -9.0), maxf(at.call("RightHand"), at.call("LeftHand")) - at.call("Head")))

func _run() -> void:
	if dir != "": RenderingServer.render_loop_enabled = false
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 90000:
		await _secs(0.5)
		if W653.inst != null and W653.inst._find() and W653.R245.level_done() and not Game.input_locked: break
	W = W653.inst
	_ok(W != null and W.lib != null and W653.R245.level_done(), "the level is done and the node has the crowd")
	if W == null or W.lib == null: _end(); return
	_go(Vector3(0, 80, -400)); Game.player.set_physics_process(false)
	await _secs(1.0)
	for a in SPOTS: Game.data.collected.erase(W653.KEY + a)
	for a in SPOTS:
		_go(SPOTS[a])
		var n0: int = W.stats.parties
		for j in 60:
			await _secs(0.25)
			if W.stats.parties > n0: break
		_ok(W.stats.parties == n0 + 1, "%s: a party starts (area %s, quiet %s, people near %d)" % [a, W.lib.area_at(SPOTS[a]), W.quiet(SPOTS[a]), W._near(SPOTS[a], 1.5, 24.0).size()])
		if W.stats.parties == n0: continue
		var who: Array = W.acts.map(func(x): return x.p)
		var mine: Array = W.acts.duplicate()
		high.clear()
		for j in 8: await _secs(0.25); _watch()
		var up: int = mine.filter(func(x): return x.i == 0 and x.w > 0.5).size()
		_ok(up >= mini(2, who.size()), "%s: %d of %d show relief first" % [a, up, who.size()])
		await _close(mine, a + "_1")
		for j in 11: await _secs(0.25); _watch()
		await _close(mine, a + "_2")
		var ch: int = mine.filter(func(x): return x.i == 1).size()
		_ok(ch >= mini(2, who.size()), "%s: %d of %d went on to cheer" % [a, ch, who.size()])
		for j in 60:
			await _secs(0.25); _watch()
			if W.acts.is_empty(): break
		var hi: Array = high.values().filter(func(h): return h > 0.05)
		_ok(hi.size() >= mini(2, ch), "%s: %d hands went up over the head" % [a, hi.size()])
		_ok(W.acts.is_empty() and who.all(func(p): return not is_instance_valid(p.get("w653")) or not p.w653.active), "%s: over, no hand left in the air" % a)
		var from: Array = who.map(func(p): return p.pos)
		var off := 0
		for j in 60:
			await _secs(0.25)
			off = range(who.size()).filter(func(i): return (who[i].pos as Vector3).distance_to(from[i]) > 0.5).size()
			if off * 2 >= who.size(): break
		_ok(off * 2 >= who.size(), "%s: they carry on (%d of %d have walked off)" % [a, off, who.size()])
		_ok(Game.data.collected.get(W653.KEY + a, false) and W.stats.parties == n0 + 1, "%s: noted in the save, no second one" % a)
	# a bot near: nothing; gone: a single one
	W._single = 0.0
	W.extra_bots = [Game.player.global_position + Vector3(8, 0, 0)]
	await _secs(2.0)
	W._single = 0.0
	var s0: int = W.stats.singles
	await _secs(3.0)
	_ok(W.stats.singles == s0, "a bot 8 m away: nobody celebrates")
	W.extra_bots = []
	for p in W.crowd.people: p.cheer_at = -1e9      # (they have all just cheered)
	for j in 80:
		await _secs(0.25)
		Game.cam.yaw += 0.2                       # (it takes someone in the picture)
		if j % 20 == 0:
			var near: Array = W._near(Game.player.global_position, 0.0, 60.0)
			if not near.is_empty(): _go(near[0].pos + Vector3(4, 0.3, 0))
		if W.stats.singles > s0: break
	_ok(W.stats.singles > s0, "the bot gone: one person does (%d)" % W.stats.singles)
	print("[w653-test] ", W.stats)
	_end()

## a close still of the first person doing each thing
func _close(mine: Array, n: String) -> void:
	if dir == "": return
	Game.hud.visible = false; Game.player.visible = false
	if cam == null: cam = Camera3D.new(); add_child(cam); cam.fov = 42.0
	var had := {}
	for x in mine:
		if x.i < 0 or x.w < 0.9 or had.size() >= 3 or x.t < 1.2 or x.t > float(x.steps[x.i][2]) - 0.9: continue
		var k: String = x.steps[x.i][0]
		if had.has(k): continue
		var c: Vector3 = x.p.pos + Vector3(0, 1.0, 0)
		cam.global_position = c + Vector3(sin(x.p.yaw + 0.5), 0.12, cos(x.p.yaw + 0.5)) * 3.4
		if not cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, cam.global_position, 1)).is_empty(): continue
		cam.look_at(c); cam.current = true
		had[k] = true
		await _secs(0.4)                          # (people outside the picture have no pose layer, crowd498: let it come on)
		print("[w653-test] still %s %s: t %.1f w %.2f active %s hand %.2f m from the head" % [n, k, x.t, x.m.w, x.m.active, hand_at.get(x.m.get_instance_id(), 9.0)])
		await _shot("%s_%s" % [n, k])

func _end() -> void:
	print("[w653-test] %s (%d of %d checks failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails, checks])
	get_tree().quit(0 if fails == 0 else 1)
