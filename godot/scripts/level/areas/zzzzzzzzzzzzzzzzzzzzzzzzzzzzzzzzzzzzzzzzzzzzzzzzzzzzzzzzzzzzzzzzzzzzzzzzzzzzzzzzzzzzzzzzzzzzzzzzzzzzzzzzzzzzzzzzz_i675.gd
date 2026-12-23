## i675: test hook only (`--i675-test[=<stills folder>]`); the piece itself is called from the subtitle box (hud.gd, subs322.gd).
static func build(L) -> void:
	var on := false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--i675-test"): on = true
	if on:
		var n: Node = preload("res://scripts/level/i675/i675_test.gd").new(); n.name = "I675Test"; L.add_child(n)
