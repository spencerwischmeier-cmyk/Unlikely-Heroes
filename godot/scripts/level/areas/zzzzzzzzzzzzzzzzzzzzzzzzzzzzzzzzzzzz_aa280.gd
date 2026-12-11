extends RefCounted
## aa280: late file. Crisper thin things and cut-out leaves on PC Forward+ (scripts/level/aa280/aa280.gd, `--no-aa280`);
## `--aa280-shots=<dir>` saves before/after stills; `--aa280-scan` lists what can shimmer or ghost under TAA and quits.
const A := preload("res://scripts/level/aa280/aa280.gd")
static func build(L) -> void:
	A.install(L)
	if OS.get_cmdline_user_args().has("--aa280-scan"):
		var p: Node = load("res://scripts/level/aa280/aa280_scan.gd").new(); p.name = "Aa280Scan"
		L.add_child(p)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--aa280-shots="):
			var s: Node = load("res://scripts/level/aa280/aa280_shots.gd").new(); s.name = "Aa280Shots"; L.add_child(s)
