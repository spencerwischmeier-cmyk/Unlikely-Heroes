extends RefCounted
## o834 (lighter versions for the heaviest single meshes): see scripts/level/o834/o834.gd. Here only its measuring run.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o834-look"): L.add_child((load("res://scripts/level/o834/o834_look.gd") as Script).new()); return
