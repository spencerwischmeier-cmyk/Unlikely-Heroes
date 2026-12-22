extends RefCounted
## hurt495: late file. How it feels when Vesk gets hurt (scripts/level/hurt495/, `--no-hurt495`).
## Dev: `--hurt495-log=<tsv>` logs every hit, low spell and knockout; `--hurt495-drive` makes a fixed set of them and quits.
static func build(L) -> void:
	if preload("res://scripts/level/hurt495/hurt495.gd").ON:
		var h: Node = load("res://scripts/level/hurt495/hurt495.gd").new(); h.name = "Hurt495"; L.add_child(h)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hurt495-log="):
			var n: Node = load("res://scripts/level/hurt495/hurt495_log.gd").new(); n.name = "Hurt495Log"; L.add_child(n)
		if a == "--hurt495-drive" or a.begins_with("--hurt495-shots="):
			var d: Node = load("res://scripts/level/hurt495/hurt495_drive.gd").new(); d.name = "Hurt495Drive"; L.add_child(d)
