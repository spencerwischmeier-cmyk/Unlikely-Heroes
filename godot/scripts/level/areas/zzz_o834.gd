extends RefCounted
## o834 (lighter versions for the heaviest single meshes, then for every shape made in code): see scripts/level/o834/. Starts the late pass and the measuring runs.
const LATE := preload("res://scripts/level/o834/o834_late.gd")
static func build(L) -> void:
	if LATE.wanted(): var n := LATE.new(); n.name = "O834Late"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--o834-census"): L.add_child((load("res://scripts/level/o834/o834_census.gd") as Script).new())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o834b-look"): L.add_child((load("res://scripts/level/o834/o834b_look.gd") as Script).new()); return
		if a.begins_with("--o834-look"): L.add_child((load("res://scripts/level/o834/o834_look.gd") as Script).new()); return
