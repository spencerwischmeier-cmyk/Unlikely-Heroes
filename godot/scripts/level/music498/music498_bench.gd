extends Node
## music498 bench: `--no-title --no-bots --no-cutscenes --no-capture --music498-bench`. Vesk stands in the empty plaza while each fight
## theme plays at its big-fight level; every enemy warning sounds alone, 8 m and 20 m in front of the camera, at the level the game
## plays it, with the city's own beds muted. Per warning: the loudest it gets in the speech / tell band (300-3400 Hz) over the music's mean there (duck284's taps).
const D := preload("res://scripts/level/duck284/duck284.gd")
const S496 := "res://scripts/level/sound496/sound496.gd"
## sound -> dB as its caller passes it
const WARN := {"crane_warn": -6.0, "enemy_windup_charge": 0.0, "enemy_windup_slam": 2.0, "enemy_windup_hornet": -6.0, "enemy_windup_lunge": -5.0,
	"enemy_windup_rivet": -5.0, "hook_lock": -6.0, "hornet_buzz": -3.0, "hornet_shot": -4.0, "roller_fuse": -2.0, "roller_roll": -12.0, "crew_whistle": 0.0}

func _ready() -> void: _run.call_deferred()
func _wait(s: float) -> void: await get_tree().create_timer(s).timeout

func _listen(s: float) -> Array:
	var pk := -200.0; var m := 0.0; var n := 0
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		pk = maxf(pk, D.band("SFX")); m += pow(10.0, D.band("Music") / 10.0); n += 1
		await get_tree().process_frame
	return [pk, 10.0 * log(maxf(m / maxi(n, 1), 1e-14)) / log(10.0)]

func _run() -> void:
	await _wait(3.0)
	D.ensure()
	Game.player.global_position = Game.level.debug_spots.plaza[0]
	Snd.director.set_process(false)       # the theme is the bench's
	for b in AudioServer.bus_count:
		if AudioServer.get_bus_name(b) in ["Amb", "World"]: AudioServer.set_bus_mute(b, true)       # beds and crowd: they send to SFX
	var levels := WARN.duplicate()
	var S: Script = load(S496) if ResourceLoader.exists(S496) else null
	if S: for k in ["pair_tell", "hoist", "rivet_load", "cough1", "cough2", "crew_rev"]: levels[S.CUES[k].s] = S.CUES[k].db
	for th in ["combat_a", "combat_b", "combat_c", "boss", "boss_b", "boss_chief"]:
		Snd.set_track(th, 0.3, 2.5 if th.begins_with("combat_") else 1.0)
		await _wait(10.0)      # past the themes' soft openings
		var amb: Array = await _listen(2.0)
		for k in levels:
			if OS.get_cmdline_user_args().has("--music498-new") and not k.begins_with("s496_"): continue
			if not Snd.has_sound(k): continue
			var out := ""
			for dist in [8.0, 20.0]:
				var cam := get_viewport().get_camera_3d()
				var p: Vector3 = cam.global_position - cam.global_transform.basis.z * dist
				Snd.at(k, p, levels[k], 0.0, 0.0)
				for q in Snd.pool3: if q.playing and q.get_meta("n", "") == k: q.bus = "SFX"      # (past the muted World bus)
				var r: Array = await _listen(0.7)
				out += "\t%+.1f" % (r[0] - r[1])
			print("[music498-bench] %s\t%s%s\t(left without them %+.1f)" % [th, k, out, amb[0] - amb[1]])
	print("[music498-bench] done")
	get_tree().quit()
