extends RefCounted
## hurt298: late file. Knowing when Vesk is hurt (scripts/level/hurt298/, `--no-hurt298`); `--hurt298-log[=tag]` adds the hit logger.
static func build(L) -> void:
	if preload("res://scripts/level/hurt298/hurt298.gd").ON:
		var h: Node = load("res://scripts/level/hurt298/hurt298.gd").new(); h.name = "Hurt298"
		L.add_child(h)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hurt298-log"):
			var n: Node = load("res://scripts/level/hurt298/hurt298_log.gd").new(); n.name = "Hurt298Log"
			L.add_child(n)
			break
