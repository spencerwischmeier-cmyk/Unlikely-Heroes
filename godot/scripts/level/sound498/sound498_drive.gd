extends "res://scripts/level/sound497/sound497_drive.gd"
## sound498 / sound499 drives (same run flags as sound497_drive.gd):
##   --sound498-drive   quick moves one after another on the longest stone and wood runs, as in a chase: jump + double jump + landing
##                      x30 each, dashes x24 each, running back and forth 60 s: how soon a take comes round (tools/sound498_sum.py)
##   --sound499-walk[=<island>,...]  runs 2 s on every floor set of every island (surf221's tag of the spot he starts from) and logs what is
##                      heard under him; rows "M t walk <island> <set> <metres>" in the sound497 log (tools/sound499_sum.py)
const L497 := preload("res://scripts/level/sound497/sound497_log.gd")
var by_isl := {}           # "island set" -> [length, position, yaw, island]

func _ready() -> void:
	process_physics_priority = -1000
	_go.call_deferred()

func _go() -> void:
	if not await F.wait(self, 14.0): return
	if Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--sound499-walk")): await _walk()
	else: await _quick()
	_rel()
	print("[sound498] drive done")
	get_tree().quit()

func _quick() -> void:
	want = ["stone", "wood"]
	await _find()
	for s in want:
		if not spots.has(s): print("[sound498] no spot for ", s); continue
		var sp: Array = spots[s]
		_mark(s + " jumps"); await _put(sp)
		for i in 30:
			await _tap("jump"); await _wait(0.22); await _tap("jump"); await _wait(0.75)
			if i % 6 == 5: await _put(sp)
		_mark(s + " dashes")
		for i in 24:
			if i % 3 == 0: await _put(sp)
			await _tap("dash"); await _wait(0.75)
		_mark(s + " runs")
		for i in 20:
			await _put(sp); Input.action_press("move_forward"); await _wait(clampf(float(sp[0]) / 9.0 - 0.4, 0.6, 2.2)); _rel()

func _walk() -> void:
	var L = Game.level
	Game.player.set_physics_process(false)
	var isls: Array = L.islands.keys(); isls.sort()
	var only := []
	for a in OS.get_cmdline_user_args(): if a.begins_with("--sound499-walk="): only = a.substr(16).split(",")
	for isl in isls:
		if not only.is_empty() and not only.has(isl): continue
		var r: Rect2 = L.islands[isl]
		var h: float = float(L.heights.get(isl, 0.0))
		Snd.director.cur_island = isl
		var x := r.position.x + 1.5
		while x < r.end.x:
			var z := r.position.y + 1.5
			while z < r.end.y:
				var hit := _ray(Vector3(x, h + 5.0, z), Vector3(x, h - 3.0, z))
				if not hit.is_empty() and hit.normal.y > 0.97:
					var k := "%s %s" % [isl, _tag(hit.position)]
					var b: Array = by_isl.get(k, [0.0])
					if float(b[0]) < 12.0:
						for q in 4:
							var a := TAU * q / 4.0
							var n := _run_len(hit.position, Vector3(sin(a), 0, cos(a)), k.get_slice(" ", 1))
							if n > float(b[0]): b = [n, hit.position, a, isl]
						if float(b[0]) > 0.0: by_isl[k] = b
				z += 3.0
			x += 3.0
		if not await F.frame(self, true): return
	Game.player.set_physics_process(true)
	spots = by_isl
	print("[sound499] %d island floors to run" % by_isl.size())
	for k in by_isl:
		var sp: Array = by_isl[k]
		if float(sp[0]) < 3.0: continue
		await _put(sp)
		_mark("walk %s %.1f" % [k, sp[0]])
		var from: Vector3 = Game.player.global_position
		Input.action_press("move_forward"); await _wait(clampf(float(sp[0]) / 9.0 - 0.1, 0.35, 1.6)); _rel()
		if not only.is_empty(): print("[sound499] %s: %s -> %s speed %.1f grounded %s anim %s" % [k, from, Game.player.global_position, Game.player.velocity.length(), Game.player.grounded, Game.player.cur_anim])
		await _wait(0.1); _mark("end")
