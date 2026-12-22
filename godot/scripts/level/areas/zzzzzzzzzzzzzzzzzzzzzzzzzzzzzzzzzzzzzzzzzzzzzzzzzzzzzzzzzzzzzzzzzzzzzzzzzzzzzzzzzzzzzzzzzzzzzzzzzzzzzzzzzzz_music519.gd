extends RefCounted
## music519: late file: the themes set up while the title is up (scripts/level/music519/)
static func build(L) -> void:
	var M := preload("res://scripts/level/music519/music519.gd")
	if M.ON:
		var m := Node.new(); m.set_script(M); m.name = "Music519"; L.add_child(m)
