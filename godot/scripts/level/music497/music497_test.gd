extends Node
## music497's own check: `--no-title --no-bots --no-cutscenes --no-capture --music497-test`. Feeds a made-up side job's phases to the real
## audio director (Vesk stood in the plaza, then the docks) and listens to what the music does. Prints "[music497-test] ALL PASS".
const M := preload("res://scripts/level/music497/music497.gd")

class Job extends Node:      # stands in for side_jobs.gd
	var run := {}

var fails := 0
var play_s := 0.0        # seconds of play so far

func _process(dt: float) -> void: play_s += dt

func _ready() -> void: _run.call_deferred()

func _check(ok: bool, s: String) -> void:
	if not ok: fails += 1
	print("[music497-test] %s %s (track %s)" % ["PASS" if ok else "FAIL", s, Snd.track])

func _wait(s: float) -> void: await get_tree().create_timer(s).timeout

func _at(spot: String) -> void:
	Game.player.global_position = Game.level.debug_spots[spot][0]; Game.player.velocity = Vector3.ZERO

## t946: `s` is over once that much play AND that much real time has passed. music497's holds count play, music239's count real time,
## and on a busy box 6 real seconds can be 3 of play: the theme was on its way and the check had given up
func _until(area: String, s: float) -> bool:
	var end := Time.get_ticks_msec() + int(s * 1000.0); var end_play := play_s + s
	while Time.get_ticks_msec() < end or play_s < end_play:
		if Snd.track.begins_with("area_" + area): return true
		await _wait(0.1)
	return false

func _run() -> void:
	await _wait(3.0)
	var J := Job.new(); add_child(J)
	if M.inst: M.inst.J = J
	_at("plaza")
	_check(await _until("plaza", 30.0), "standing in the plaza: its theme")
	J.run = { id = "sprint", phase = "go" }
	await _wait(0.3)
	_at("docks"); await _wait(17.0)      # past music239's and music495's own holds (14 s)
	_check(Snd.track.begins_with("area_plaza"), "17 s into the docks on a run: the theme it started with")
	J.run = {}
	await _wait(2.0)
	_check(Snd.track.begins_with("area_plaza"), "2 s after the end: still that one")
	_check(await _until("docks", 6.0), "a moment later: the docks theme")
	_at("plaza"); await _wait(0.3)
	J.run = { id = "sprint", phase = "count" }
	_check(await _until("plaza", 3.0), "back in the plaza on a 3-2-1: its theme before GO")
	J.run = {}
	Snd.sting_t = 0.0
	Snd.play("job_finish", -3, 0.0, 0.0); await _wait(0.2)
	_check(Snd.sting_t > 0.5 and Snd.sting_depth == M.DUCK, "the finish jingle dips the music")
	print("[music497-test] %s (%d failed)" % ["ALL PASS" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)
