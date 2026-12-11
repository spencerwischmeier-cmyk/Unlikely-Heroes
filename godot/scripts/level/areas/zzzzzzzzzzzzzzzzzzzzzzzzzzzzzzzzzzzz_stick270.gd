extends RefCounted
## stick270: late file. `--stick270-probe` adds the stick feel checker (scripts/level/stick270/stick270_probe.gd).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--stick270-probe"):
		var p: Node = load("res://scripts/level/stick270/stick270_probe.gd").new(); p.name = "Stick270Probe"
		L.add_child(p)
