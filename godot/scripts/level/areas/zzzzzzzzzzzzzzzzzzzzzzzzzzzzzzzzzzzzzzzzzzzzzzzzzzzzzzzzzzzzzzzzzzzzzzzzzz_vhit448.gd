extends RefCounted
## vhit448: late file. `--vhit448-probe=<tsv>` adds the hit-reaction probe (scripts/level/vhit448/vhit448_probe.gd).
## The reaction itself is in player.gd / vesk_anim.gd via scripts/level/vhit448/vhit448.gd (`--no-vhit448`).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vhit448-probe="):
			var n: Node = load("res://scripts/level/vhit448/vhit448_probe.gd").new(); n.name = "Vhit448Probe"
			L.add_child(n)
			break
