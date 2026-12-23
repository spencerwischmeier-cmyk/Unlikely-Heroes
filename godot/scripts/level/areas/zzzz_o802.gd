extends RefCounted
## o802 (scrap bursts stand ready, death blasts take turns): see scripts/level/o802/o802.gd. `--no-o802` = off.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/o802/o802.gd")
	if s.ON:
		# beside the level, where a burst made for one throw goes too: the level's own passes (far fades, shadows) must not take its bits for props
		var n: Node = s.new(); n.name = "O802"; L.get_parent().add_child.call_deferred(n)
