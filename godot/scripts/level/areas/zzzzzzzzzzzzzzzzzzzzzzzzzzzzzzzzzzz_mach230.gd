extends RefCounted
## mach230: late file. Existing machinery that stood frozen runs (scripts/level/mach230/mach230.gd). PC only.
## `--no-mach230` turns it off; `--mach230-scan` / `--mach230-models` list machinery and whether it moves (dev);
## `--mach230-shots=<prefix>` saves frame strips (dev).
const M := preload("res://scripts/level/mach230/mach230.gd")
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if M.on() and not Device.phone():
		var n: Node = M.new(); n.name = "Mach230"; n.L = L
		L.add_child(n)
	if "--mach230-scan" in args:
		var S: Node = load("res://scripts/level/mach230/mach230_scan.gd").new(); S.name = "Mach230Scan"; L.add_child(S)
	for a in args:
		if a.begins_with("--mach230-shots="):
			var Sh: Node = load("res://scripts/level/mach230/mach230_shots.gd").new(); Sh.name = "Mach230Shots"; L.add_child(Sh)
