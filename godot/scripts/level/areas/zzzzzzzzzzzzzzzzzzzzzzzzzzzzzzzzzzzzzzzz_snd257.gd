extends RefCounted
## snd257: positional sound placement audit and fixes for level 1 (scripts/level/snd257/). `--no-snd257` = off;
## `--snd257-audit[=out.tsv]` = the dev audit of every positional emitter (snd257_audit.gd). Late, after every area and sound pass.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if String(a).begins_with("--snd257-audit"):
			var g: Node = load("res://scripts/level/snd257/snd257_audit.gd").new(); g.name = "Snd257Audit"; L.add_child(g)
			break
	for a in args:
		if String(a).begins_with("--snd257-shots="):
			var sh: Node = load("res://scripts/level/snd257/snd257_shots.gd").new(); sh.name = "Snd257Shots"; L.add_child(sh)
			break
	if args.has("--no-snd257") or not ResourceLoader.exists("res://scripts/level/snd257/snd257.gd"): return
	var n: Node = load("res://scripts/level/snd257/snd257.gd").new(); n.name = "Snd257"; L.add_child(n)
