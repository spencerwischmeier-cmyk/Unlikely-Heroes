extends RefCounted
## boss133: Crane Bot fight look and feel (visual/audio only). The feedback itself is scripts/level/boss133/boss133.gd
## (`--no-boss133` = off); the recorder `--boss133-rec=<prefix>[,every=<sec>]` saves a frame every <sec> game seconds
## (default 0.7) while the Crane Bot is up, and on each state change (dev tool, used for the before/after sheets).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-boss133"):
		var n: Node = load("res://scripts/level/boss133/boss133.gd").new(); n.name = "Boss133"
		L.add_child(n)
	for a in args:
		if a.begins_with("--boss133-rec="):
			var r: Node = load("res://scripts/level/boss133/boss133_rec.gd").new(); r.name = "Boss133Rec"
			var s: PackedStringArray = a.substr(14).split(",")
			r.prefix = s[0]
			for k in range(1, s.size()):
				if s[k].begins_with("every="): r.every = float(s[k].substr(6))
			L.add_child(r)
