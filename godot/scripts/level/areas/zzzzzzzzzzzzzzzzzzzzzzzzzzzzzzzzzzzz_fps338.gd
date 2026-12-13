extends RefCounted
## fps338: late file. The fixes themselves are one-line hooks in the shared scripts (scripts/level/fps338/fps338.gd,
## `--no-fps338`). Probes: `--fps338-snap=<out>` adds the frame-aligned state snapshot (fps338_snap.gd),
## `--fps338-feel[=out.json]` the feel probe (fps338_feel.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fps338-snap="):
			var g := Node.new(); g.set_script(load("res://scripts/level/fps338/fps338_snap.gd")); g.name = "Fps338Snap"
			L.add_child(g)
		if a.begins_with("--fps338-feel"):
			var h := Node.new(); h.set_script(load("res://scripts/level/fps338/fps338_feel.gd")); h.name = "Fps338Feel"
			L.add_child(h)
