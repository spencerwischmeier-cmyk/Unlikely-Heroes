extends Node
## musicint389 idle driver: `--musicint389-idle=<seconds>` (with --no-title --no-cutscenes --no-bots --no-capture and
## --musicint389-log=<file>). After the level settles, stands Vesk in the plaza for <seconds>, then walks him a few
## metres (velocity) for 6 s, stands again 20 s, and quits.
var secs := 90.0
var st := 0.0
var phase := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--musicint389-idle="): secs = float(a.substr(19))

func _physics_process(dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	st += dt
	match phase:
		0:
			if st > 12.0:
				pl.global_position = preload("res://scripts/level/layout/spread.gd").at(Vector3(-3, 0.3, 40))
				phase = 1; st = 0.0; print("[musicint389] idle start")
		1:
			if st > secs: phase = 2; st = 0.0; print("[musicint389] walk")
		2:
			pl.velocity = Vector3(3.0, pl.velocity.y, 0.0)
			if st > 6.0: phase = 3; st = 0.0; pl.velocity = Vector3.ZERO
		3:
			if st > 20.0: print("[musicint389] idle done"); get_tree().quit(0)
