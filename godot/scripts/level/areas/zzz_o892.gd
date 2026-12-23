extends RefCounted
## o892 (a light model for the far sky towers): see scripts/level/o892/. Starts it and its measuring run.
const O892 := preload("res://scripts/level/o892/o892.gd")
static func build(L) -> void:
	if O892.wanted(): var n := O892.new(); n.name = "O892"; L.add_child(n)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o892-look"): L.add_child((load("res://scripts/level/o892/o892_look.gd") as Script).new()); return
