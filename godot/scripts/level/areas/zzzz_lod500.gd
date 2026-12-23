extends RefCounted
## lod500 (wide groups of small props drawn a patch at a time): see scripts/level/lod500/lod500.gd. `--no-lod500` = off.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/lod500/lod500.gd")
	if s.wanted():
		var n: Node = s.new(); n.name = "Lod500"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o896-probe"): L.add_child((load("res://scripts/level/o896/o896_probe.gd") as Script).new()); continue
		if a.begins_with("--lod500-census"): L.add_child((load("res://scripts/level/lod500/lod500_census.gd") as Script).new()); break
		if s.wanted() and a.begins_with("--lod500-look"): L.add_child((load("res://scripts/level/lod500/lod500_look.gd") as Script).new()); break
