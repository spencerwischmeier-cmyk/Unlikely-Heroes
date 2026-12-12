extends RefCounted
## spike294: late file. Frame spikes in fights (level/spike294/). `--spike294-log[=ms]` adds the spike logger.

static func build(L) -> void:
	# spike294: load the fight's first-use models, music and sounds on worker threads (PC; `--no-spike294` = off)
	if preload("res://scripts/level/spike294/spike294.gd").ON and preload("res://scripts/device.gd").tier() == "pc":
		var w: Node = load("res://scripts/level/spike294/spike294.gd").new(); w.name = "Spike294Prewarm"; L.add_child(w)
	for a in OS.get_cmdline_user_args():
		if a == "--spike294-log" or a.begins_with("--spike294-log="):
			var n: Node = load("res://scripts/level/spike294/spike294_log.gd").new(); n.name = "Spike294Log"; L.add_child(n)
		if a == "--spike294-spawn" or a.begins_with("--spike294-spawn="):
			var s: Node = load("res://scripts/level/spike294/spike294_spawn.gd").new(); s.name = "Spike294Spawn"; L.add_child(s)
