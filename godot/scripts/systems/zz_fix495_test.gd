extends Node
## fix495 dev test (`--fix495-test=<mode>`), prints "[fix495] PASS/FAIL ..." and quits:
##   hud:<shift|broadcast|outro>  with `--title --auto-continue --save=<name>` (cutscenes on): writes a save whose cutscene was cut
##                off, lets Continue replay it, skips it after 3 s and checks the HUD is back
##   boss         with `--no-title --no-cutscenes --enemy-test=boss --et-god --et-secs=300` (no --et-bot): drops between the lens
##                and Vesk, and the magnet crates' glow with reduced flashing off and on
## `--fix495-stats` (any Crane Bot fight): frames a landed drop covered Vesk while drawn, printed at exit.
const F := preload("res://scripts/level/fix495/fix495.gd")
const AFTER := {"shift": "turbines", "broadcast": "mast", "outro": "yard"}
var bad := 0
var stats := false
var n_cov := 0; var n_hid := 0; var n_run := 0; var max_run := 0; var n_fr := 0; var n_drop := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 3000
	stats = OS.get_cmdline_user_args().has("--fix495-stats")
	set_process(stats)
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--fix495-test="): continue
		var m := a.substr(14)
		if m.begins_with("hud:"): _hud.call_deferred(m.substr(4))
		elif m == "boss": _boss.call_deferred()

func _ok(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("[fix495] %s %s %s" % ["PASS" if ok else "FAIL", what, more])

func _secs(s: float) -> void: await get_tree().create_timer(s, true).timeout
func _done() -> void: print("[fix495] done, %d failed" % bad); get_tree().quit(1 if bad else 0)

func _hud(id: String) -> void:
	var done := {}
	for z in Game.level.zones:
		done["%s:%s" % [Game.data.level, z.id]] = true
		if z.id == AFTER[id]: break
	var d: Dictionary = Game.FRESH.duplicate(true); d.completed = done; d["s207_cut"] = id
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	var cs: Node = Game.main.get_node("Cutscenes")
	var t := 0.0
	while str(cs.playing) != id and t < 20.0: await get_tree().process_frame; t += get_process_delta_time()
	_ok("Continue replays the cut-off cutscene", str(cs.playing) == id, id)
	await _secs(3.0)
	_ok("the HUD is hidden while it plays", not Game.hud.visible)
	cs._skip()
	t = 0.0
	while str(cs.playing) == id and t < 30.0: await get_tree().process_frame; t += get_process_delta_time()
	_ok("it ends", str(cs.playing) != id)
	await _secs(3.0)
	_ok("the HUD is back 3 s after it", Game.hud.visible, "alpha %.2f" % (Game.hud.root as CanvasItem).modulate.a)
	_done()

func _lens() -> Vector3: return get_viewport().get_camera_3d().global_position
func _drawn(n: Node) -> bool:
	for m in n.find_children("*", "MeshInstance3D", true, false): if (m as MeshInstance3D).layers != 0: return true
	return false
func _aabb_covers(n: Node3D) -> bool:      # measured here on its own, so it reads the same with the fix off
	var hit := 0
	for y in F.BODY:
		var p: Vector3 = Game.player.global_position + Vector3(0, y, 0)
		var inv := n.global_transform.affine_inverse()
		if AABB(Vector3.ONE * -0.65, Vector3.ONE * 1.3).intersects_segment(inv * _lens(), inv * p): hit += 1
	return hit >= 2

func _boss() -> void:
	var yl: Node = Game.level.get_node("Spread_yard/YardLife")
	var t := 0.0
	while get_tree().get_nodes_in_group("magnet_crate").is_empty() and t < 60.0: await get_tree().process_frame; t += get_process_delta_time()
	await _secs(1.0)
	t = 0.0
	while t < 90.0 and yl.drops.filter(func(d): return d.landed).is_empty(): await get_tree().process_frame; t += get_process_delta_time()
	var ds: Array = yl.drops.filter(func(d): return d.landed)
	_ok("a drop landed", not ds.is_empty())
	if not ds.is_empty():
		var d: Dictionary = ds[0]; var n: Node3D = d.node; d.life = 60.0
		await _hold(n, 0.5, 0.0, 1.0)
		_ok("a drop on the line from the lens to Vesk is not drawn", not _drawn(n), "covers %s" % _aabb_covers(n))
		await _hold(n, 0.8, 0.0, 1.5)      # close to Vesk: past the ~3 m that cam269 looked at before
		_ok("nor one close in front of him", not _drawn(n), "covers %s, %.1f m from the lens (Vesk %.1f m)" % [_aabb_covers(n), n.global_position.distance_to(_lens()), Game.player.global_position.distance_to(_lens())])
		await _hold(n, 1.0, 3.0, 1.5)
		_ok("beside the line it is drawn", _drawn(n), "covers %s" % _aabb_covers(n))
		await _hold(n, 1.6, 0.0, 1.0)
		_ok("behind Vesk it is drawn", _drawn(n))
	# the boss writes every crate's charge as it slams (1.0, 0.6, 0.0): it stands still while the test drives one crate
	var boss: Node = get_tree().get_first_node_in_group("boss")
	if boss == null: _ok("the Crane Bot is there (run with --enemy-test=boss)", false); _done(); return      # t685: hung until the time limit
	boss.set_physics_process(false)
	for calm in [false, true]:
		Game.reduce_flash = calm
		var c: Node = get_tree().get_nodes_in_group("magnet_crate").filter(func(x): return not x.dead)[0]
		c.charge = 0.0; await _secs(1.0)
		var g: StandardMaterial3D = c.glow_mats[0]
		var turns := 0; var last := 0.0; var dir := 0.0; var peak := 0.0; var at_half := -1.0; var k := 0.0; var wrote := 0
		while k < 1.0:
			c.charge = 1.0
			await get_tree().physics_frame
			if not is_equal_approx(c.charge, 1.0): wrote += 1
			k += get_physics_process_delta_time()
			var v := g.emission_energy_multiplier; peak = maxf(peak, v)
			if at_half < 0.0 and v >= 1.0: at_half = k
			if absf(v - last) > 0.01:
				var s := signf(v - last)
				if dir != 0.0 and s != dir: turns += 1
				dir = s
			last = v
		print("[fix495] reduce_flash %s: peak %.2f, end %.2f, direction changes in 1 s %d, over 1.0 after %.2f s" % [calm, peak, last, turns, at_half])
		_ok("nothing else drove the crate meanwhile", wrote == 0, "%d ticks" % wrote)
		if calm: _ok("with reduced flashing the crate glow is steady and still there", turns == 0 and last > 1.5)
		else: _ok("without it the pulse is as before", turns >= 6 and peak > 3.0)
	Game.reduce_flash = false
	boss.set_physics_process(true)
	_done()

## keeps the drop `f` of the way from the lens to Vesk's chest, `side` m off the line, for `secs`
func _hold(n: Node3D, f: float, side: float, secs: float) -> void:
	var k := 0.0
	while k < secs:
		var l := _lens(); var ch: Vector3 = Game.player.global_position + Vector3(0, 1.0, 0)
		var p := l.lerp(ch, f) + (ch - l).cross(Vector3.UP).normalized() * side
		n.global_position = p
		await get_tree().process_frame
		k += get_process_delta_time()

func _process(_dt: float) -> void:
	var yl: Node = Game.level.get_node_or_null("Spread_yard/YardLife") if Game.level else null
	if yl == null or Game.player == null or get_viewport().get_camera_3d() == null: return
	n_fr += 1
	var cov := false
	for d in yl.drops:
		if not d.landed or not is_instance_valid(d.node): continue
		n_drop[(d.node as Node).get_instance_id()] = true
		if _aabb_covers(d.node):
			if _drawn(d.node): cov = true
			else: n_hid += 1
	if cov: n_cov += 1; n_run += 1; max_run = maxi(max_run, n_run)
	else: n_run = 0

func _exit_tree() -> void:
	if stats: print("[fix495] stats: frames %d, drops %d, frames a drawn drop covered Vesk %d (longest run %d), hidden instead %d" % [n_fr, n_drop.size(), n_cov, max_run, n_hid])
