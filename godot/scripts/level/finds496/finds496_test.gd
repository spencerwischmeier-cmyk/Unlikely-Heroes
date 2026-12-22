extends Node
## finds496 check (`--finds496-test`, headless, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>; --fixed-fps 30 before the --):
## Vesk drops onto every spot. The lamp must light and the beat play once, the camera must come back to exactly where it was, the
## view must glint and stop once looked at, and a second visit must be quiet. Then: under and beside the spots nothing lights, and in a
## "fight" only the lamp does. Prints a row each and PASS / FAIL, quits.
var f: Node
var bad := 0
var part := 0                   # `--finds496-part=1..3`: a third of the spots each (0 = all)

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--finds496-part="): part = int(a.substr(16))
	_run.call_deferred()

func _wait(s: float) -> void:
	var e := 0.0
	while e < s: await get_tree().process_frame; e += get_process_delta_time()

func _say(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("[finds496-test] %s  %s" % ["PASS" if ok else "FAIL", what])

func _put(at: Vector3, yaw := 0.0) -> void:
	var pl: Node3D = Game.player
	pl.global_position = at; pl.velocity = Vector3.ZERO; pl.set("respawn_pos", at); Game.cam.yaw = yaw

func _run() -> void:
	await get_tree().create_timer(6.0).timeout
	Game.complete("dodger_launch")
	f = Game.level.get_node("Finds496")
	_say(f.spots.size() == f.SPOTS.size(), "%d lamps placed" % f.spots.size())
	# beside, under and above: a lamp must not light for someone who is not there
	for s in f.spots:
		_put(Vector3(s.pos.x + s.r + 0.6, s.floor + 0.1, s.pos.z)); await _wait(0.25)
		_put(Vector3(s.pos.x, s.floor + 3.0, s.pos.z + s.r * 0.5)); await _wait(0.05)
	_say(f.stats.lit == 0, "nothing lights from beside or above (%d)" % f.stats.lit)
	_put(Vector3(0, 0.2, 30)); await _wait(1.0)
	for s in f.spots:
		if part > 0 and f.spots.find(s) % 3 != part - 1: continue
		if not f.cur.is_empty(): f._end()
		_put(Vector3(0, 0.2, 30)); await _wait(0.3)
		var b0: int = f.stats.beat; var g0: int = f.stats.glint; var n0: int = f.stats.seen
		_put(Vector3(s.pos.x, s.floor + 0.05, s.pos.z + (0.0 if s.r < 3.0 else 0.6)))
		var top := 0.0
		var target := Vector3.INF
		var own := false
		var u := 0.0
		while u < 25.0 and (f.stats.beat == b0 or not f.cur.is_empty()):      # (a line being said holds the beat back, as it should)
			await get_tree().process_frame; u += get_process_delta_time()
			if f.cur.is_empty(): continue
			own = own or f._breathe
			if f._breathe: top = maxf(top, Game.cam.extra_fov)
			if f._target != Vector3.INF:
				target = f._target
				var c := get_viewport().get_camera_3d().global_position
				Game.cam.yaw = atan2(target.x - c.x, target.z - c.z); Game.cam.pitch = asin(clampf((target - c).normalized().y, -0.9, 0.9))
		var ok: bool = s.lit and f.stats.beat == b0 + 1 and f.cur.is_empty() and f._cam == Vector2.ZERO and (not own or (top > 4.0 and Game.cam.extra_fov == 0.0))
		if target != Vector3.INF: ok = ok and f.stats.glint > g0 and f.stats.seen == n0 + 1
		_say(ok, "%s lit %s, beat %d, over after %.1f s, fov +%.1f then %.2f, glints %d, seen %d%s" % [s.id, s.lit, f.stats.beat - b0, u, top, Game.cam.extra_fov, f.stats.glint - g0, f.stats.seen - n0,
			"" if target == Vector3.INF else ", view %.0f m" % target.distance_to(s.pos)])
	if part > 1: _done(); return
	var b: int = f.stats.beat
	for s in f.spots:
		if not s.lit or s.id == "w1": continue
		_put(Vector3(s.pos.x, s.floor + 0.05, s.pos.z)); await _wait(0.4)
	_say(f.stats.beat == b, "a second visit is quiet")
	# a bot near: the lamp lights, the rest holds; leaving drops it
	var s0: Dictionary = f.spots[0]
	_put(Vector3(0, 0.2, 30)); await _wait(0.3)
	s0.lit = false
	var bot := FakeBot.new(); bot.add_to_group("bots"); Game.level.add_child(bot); bot.global_position = s0.pos + Vector3(8, 0, 0)
	_put(Vector3(s0.pos.x, s0.floor + 0.05, s0.pos.z)); await _wait(1.0)
	_say(s0.lit and f.stats.beat == b and not f.wait.is_empty(), "bot near: lamp only")
	bot.dead = true
	var w := 0.0
	while w < 25.0 and f.stats.beat == b: await _wait(0.2); w += 0.2
	_say(f.stats.beat == b + 1, "bot gone: the beat plays")
	_put(Vector3(0, 0.2, 30)); await _wait(3.0)
	_say(f.cur.is_empty() and Game.cam.extra_fov == 0.0 and not f.glint.visible, "left early: all put away")
	bot.remove_from_group("bots"); bot.queue_free()
	_done()

func _done() -> void:
	print("[finds496-test] %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad))
	get_tree().quit(0 if bad == 0 else 1)

class FakeBot extends Node3D:
	var dead := false
