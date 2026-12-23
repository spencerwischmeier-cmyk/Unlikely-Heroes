extends RefCounted
## w723: the plaza roof camera probe, only with `--w723-probe` (scripts/level/w723/).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--w723-probe"): L.add_child((load("res://scripts/level/w723/w723_probe.gd") as Script).new())
