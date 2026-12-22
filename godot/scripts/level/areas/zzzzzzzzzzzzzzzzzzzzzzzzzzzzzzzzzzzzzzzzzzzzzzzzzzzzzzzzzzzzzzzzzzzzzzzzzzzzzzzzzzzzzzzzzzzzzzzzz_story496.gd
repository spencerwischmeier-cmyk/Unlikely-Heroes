extends RefCounted
## story496 (Vesk and Dodger's story talk on quiet walks), `--no-story496`; log `--story496-log`.
static func build(L) -> void:
	var M := preload("res://scripts/level/story496/story496.gd")
	if M.ON:
		var m := Node.new(); m.set_script(M); m.name = "Story496"; L.add_child.call_deferred(m)
