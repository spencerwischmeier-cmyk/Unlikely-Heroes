extends RefCounted
## keep494: late file. Particle keep-scale on for every billboard-particle emitter (scripts/level/keep494/keep494.gd),
## FX's bursts hooked in fx.gd _emit. `--no-keep494` = off. Dev: `--keep494-survey=<tsv>`, `--keep494-shots=<dir>`, `--keep494-log`.
static func build(L) -> void:
	var survey := false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--keep494-survey="): survey = true
	if survey:
		var s := Node.new(); s.set_script(load("res://scripts/level/keep494/keep494_survey.gd")); s.name = "Keep494Survey"; L.add_child(s)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--keep494-shots="):
			var t := Node.new(); t.set_script(load("res://scripts/level/keep494/keep494_shots.gd")); t.name = "Keep494Shots"; L.add_child(t)
	if preload("res://scripts/level/keep494/keep494.gd").ON and not survey:
		var p := Node.new(); p.set_script(load("res://scripts/level/keep494/keep494_pass.gd")); p.name = "Keep494"; L.add_child(p)
