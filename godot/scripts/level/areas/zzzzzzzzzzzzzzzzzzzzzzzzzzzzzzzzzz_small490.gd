extends RefCounted
## small490: late file. The plaza notice corner fillers (level/small490/; `--no-small490` off, `--small490-log`
## prints), and the dev tools (`--small490-who=`, `--small490-still=`). The crowd's start stagger is hooked in
## panic/crowd.gd.

static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-small490"):
		var n: Node = load("res://scripts/level/small490/small490_snag.gd").new(); n.name = "Small490Snag"; L.add_child(n)
	var dev := false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--small490-") and a != "--small490-log": dev = true
	if dev:
		var d: Node = load("res://scripts/level/small490/small490_dev.gd").new(); d.name = "Small490Dev"; L.add_child(d)
