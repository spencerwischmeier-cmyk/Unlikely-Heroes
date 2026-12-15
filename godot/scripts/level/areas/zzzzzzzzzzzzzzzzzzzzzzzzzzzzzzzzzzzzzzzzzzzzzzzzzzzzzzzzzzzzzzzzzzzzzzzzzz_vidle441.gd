extends RefCounted
## vidle441: late file. `--vidle441-probe=<tsv>` adds the idle probe (scripts/level/vidle441/vidle441_probe.gd).
## The idle life itself is in scripts/vesk_anim.gd via scripts/level/vidle441/vidle441.gd (`--no-vidle441`).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vidle441-probe="):
			var n: Node = load("res://scripts/level/vidle441/vidle441_probe.gd").new(); n.name = "Vidle441Probe"
			L.add_child(n)
			break
