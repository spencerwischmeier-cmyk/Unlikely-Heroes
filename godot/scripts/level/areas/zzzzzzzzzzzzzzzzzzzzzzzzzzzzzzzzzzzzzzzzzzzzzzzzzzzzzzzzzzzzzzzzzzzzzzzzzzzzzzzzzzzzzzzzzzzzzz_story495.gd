extends RefCounted
## story495 (story moments wait for the talk and the fight before them), `--no-story495`; log `--story495-log`.
static func build(L) -> void:
	var M := preload("res://scripts/level/story495/story495.gd")
	if M.ON:
		M.beats(L)
		var m := Node.new(); m.set_script(M); m.name = "Story495"; L.add_child.call_deferred(m)
