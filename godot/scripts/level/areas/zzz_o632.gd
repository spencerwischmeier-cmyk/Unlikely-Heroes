extends RefCounted
## o632 (groups that vanished as a whole while a piece was close): see scripts/level/o632/o632.gd. `--no-o632` = off.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--o632-probe"): L.add_child((load("res://scripts/level/o632/o632_probe.gd") as Script).new())
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o632-shots="): L.add_child((load("res://scripts/level/o632/o632_shots.gd") as Script).new())
