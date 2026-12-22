extends RefCounted
## g664: late file, after under500 and everything that hangs poles. Soft cloud where piers, poles, trunks and hanging rocks end
## above the cloud sea or go into it (level/g664/g664.gd). PC tier, `--no-g664`.
static func build(L) -> void:
	if preload("res://scripts/device.gd").tier() != "pc" or OS.get_cmdline_user_args().has("--no-g664"): return
	var u5: Node = L.get_node_or_null("Under500")
	if u5 == null: return
	var n: Node3D = preload("res://scripts/level/g664/g664.gd").new(); n.name = "G664"
	L.add_child(n)
	n.build(L, u5)
