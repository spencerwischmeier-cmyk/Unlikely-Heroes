extends RefCounted
## vfx255: late file. Effects cleanliness on the PC, Forward+ only (level/vfx255/vfx255.gd): soft particles, near-camera
## fade, back-to-front smoke, visibility boxes that fit, draw-distance fade, fight smoke cap. `--no-vfx255` turns it
## off (A/B on the PC), `--vfx255-log` prints every change, `--vfx255-force` runs it on gl_compatibility.
## `--vfx255-probe[=<secs>] [--vfx255-quit]` adds the per-effect probe (vfx255_probe.gd).

static func build(L) -> void:
	var V = load("res://scripts/level/vfx255/vfx255.gd")
	if V.wanted():
		var n: Node = V.new(); n.name = "Vfx255"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--vfx255-probe" or a.begins_with("--vfx255-probe="):
			var p: Node = load("res://scripts/level/vfx255/vfx255_probe.gd").new(); p.name = "Vfx255Probe"; L.add_child(p)
