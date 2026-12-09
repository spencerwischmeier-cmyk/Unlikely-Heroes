extends RefCounted
## calm172: late file. Thins the loose floor litter near the plaza / terrace route and spreads the Pier A idlers
## (scripts/level/calm172/calm172.gd). `--no-calm172` leaves it out; `--calm172-dump` prints the litter near the route (dev).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--calm172-dump"):
		var d: Node = load("res://scripts/level/calm172/dump.gd").new(); L.add_child(d)
	if args.has("--calm172-probe"):
		var pr: Node = load("res://scripts/level/calm172/probe.gd").new(); L.add_child(pr)
	for a in args:
		if a.begins_with("--calm172-shots="):
			var sh: Node = load("res://scripts/level/calm172/shots.gd").new(); L.add_child(sh)
	if args.has("--no-calm172"): return
	var C: Node = load("res://scripts/level/calm172/calm172.gd").new(); C.name = "Calm172"; L.add_child(C)
