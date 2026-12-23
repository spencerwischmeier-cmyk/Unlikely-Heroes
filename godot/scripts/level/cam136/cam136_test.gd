extends Node
## `--cam136-test`: while the Crane Bot is up, every 9 s the view is swung to face away from it and left alone (look_idle high,
## nothing firing); prints how long it takes for the boss to be back on screen, and that moving the view yourself
## (look_idle reset) is not fought. Run with `--enemy-test=boss --et-god --et-secs=300`: with
## --et-bot the bot turns the view to the boss by itself. Six goes, then a verdict (t859).
var _t := 6.0
var _watch := false
var _since := 0.0
var _mode := 0
var _res: Array = []

func _process(dt: float) -> void:
	var cam = Game.cam; var pl = Game.player
	if cam == null or pl == null: return
	var boss: Node3D = null
	for b in get_tree().get_nodes_in_group("boss"):
		if b is Node3D and b.get("dead") == false and str(b.get("state")) not in ["off", "intro", "dying"]: boss = b
	if boss == null: return
	var to: Vector3 = boss.center() - pl.global_position; to.y = 0.0
	var bear := atan2(to.x, to.z)
	if not _watch:
		_t -= dt
		if _t <= 0.0:
			_t = 9.0; _watch = true; _since = 0.0
			cam.yaw = bear + (2.4 if _mode % 2 == 0 else -2.0)
			cam.look_idle = 3.0; pl.aim_hold = 0.0
		return
	_since += dt
	# a "player" mode: keep nudging the view (look_idle reset every frame) and check the camera does not pull
	if _mode % 3 == 2:
		cam.look_idle = 0.0
		if _since > 3.0:
			print("[cam136-test] mouse held: yaw off the boss by %.2f rad after 3 s (must stay about 2.0)" % absf(angle_difference(cam.yaw, bear)))
			_res.append(absf(angle_difference(cam.yaw, bear)) > 1.2)
			_watch = false; _mode += 1; _judge()
		return
	pl.aim_hold = 0.0
	var dd := absf(angle_difference(cam.yaw, bear))
	if dd < 0.6 or _since > 6.0:
		print("[cam136-test] view turned away (mode %d): boss back within %.2f rad in %s (%.1f s)" % [_mode, dd, "OK" if dd < 0.6 else "TIMEOUT", _since])
		_res.append(dd < 0.6)
		_watch = false; _mode += 1; _judge()

func _judge() -> void:
	if _res.size() < 6: return
	var bad: int = _res.count(false)
	print("[cam136-test] %s" % ("ALL PASS" if bad == 0 else "%d of %d FAILED" % [bad, _res.size()]))
	set_process(false); get_tree().quit(1 if bad else 0)
