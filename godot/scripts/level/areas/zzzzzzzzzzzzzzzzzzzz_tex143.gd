extends RefCounted
## tex143: gives plain untextured surfaces proper materials (PC tier). Live part in scripts/level/tex143/tex143.gd. `--no-tex143` leaves it out.
## `--tex143-audit` prints the untextured-surface audit and quits (see level/tex143/tex143_audit.gd).
const Tex := preload("res://scripts/level/tex143/tex143.gd")

static func build(L) -> void:
	Tex.install(L)
	preload("res://scripts/level/g750/g750.gd").install(L)      # once tex143 is through
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--tex143-shots="):
			var sh: Node = load("res://scripts/level/tex143/tex143_shots.gd").new(); sh.name = "Tex143Shots"
			L.add_child(sh)
	if OS.get_cmdline_user_args().has("--tex143-audit"):
		var a: Node = load("res://scripts/level/tex143/tex143_audit.gd").new(); a.name = "Tex143Audit"
		L.add_child(a)
