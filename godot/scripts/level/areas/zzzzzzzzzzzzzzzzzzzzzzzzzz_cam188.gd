extends RefCounted
## cam188: late file. `--no-cam188` = off (the plaza fight-camera additions in scripts/level/cam188/ and cam187.gd's post units); `--cam188-spot=...` adds the dev probe.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam188-spot=") or a == "--cam188-water" or a == "--cam188-watch" or a == "--cam188-fountain" or a.begins_with("--cam188-ring="):
			var t: Node = load("res://scripts/level/cam188/cam188_probe.gd").new(); t.name = "Cam188Probe"
			L.add_child(t)
