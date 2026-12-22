extends RefCounted
## ride495: lifts, moving decks and rides (scripts/level/ride495/). Late file. `--no-ride495` = off.
## Dev: `--ride495-hit[=mover]`, `--ride495-wait`, `--ride495-log` (ride495_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ride495-hit") or a.begins_with("--ride495-wait") or a.begins_with("--ride495-shot=") or a == "--ride495-log":
			var g := Node.new(); g.set_script(load("res://scripts/level/ride495/ride495_probe.gd")); g.name = "Ride495Probe"
			L.add_child(g)
			break
	preload("res://scripts/level/ride495/ride495.gd").build(L)
