extends RefCounted
## dodgerctx405: Dodger's lines fit what just happened (scripts/level/dodgerctx405/dodgerctx405.gd, a gate in
## Snd._voice_now; `--no-dodgerctx405` turns it off). `--dodgerctx405-log=<tsv>` adds the logger (dodgerctx405_log.gd).

static func build(L) -> void:
	var C = load("res://scripts/level/dodgerctx405/dodgerctx405.gd")
	if C.ON:
		var n: Node = C.new(); n.name = "Dodgerctx405"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodgerctx405-log="):
			var lg: Node = preload("res://scripts/level/dodgerctx405/dodgerctx405_log.gd").new(); lg.name = "Dodgerctx405Log"; L.add_child(lg)
			break
