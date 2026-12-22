extends RefCounted
## perf504 (unseen smoke and spark emitters rest): see scripts/level/perf504/perf504.gd. `--no-perf504` = off.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/perf504/perf504.gd")
	if OS.get_cmdline_user_args().has("--perf504-ab"): L.add_child((load("res://scripts/level/perf504/perf504_ab.gd") as Script).new())
	if not s.wanted(): return
	var n: Node = s.new(); n.name = "Perf504"; L.add_child(n)
