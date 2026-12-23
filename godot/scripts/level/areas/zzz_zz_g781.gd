extends RefCounted
## g781: the last of the panic goes once the city is free (level/g781/g781.gd). PC tier, `--no-g781`.
## Its census (test tool): `--g781-census=<file>`.
static func build(L) -> void:
	if preload("res://scripts/level/g781/g781.gd").ON:
		var n: Node = preload("res://scripts/level/g781/g781.gd").new(); n.name = "G781"; n.L = L; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g781-census="):
			var t: Node = load("res://scripts/level/g781/g781_census.gd").new(); t.out = a.substr(14); L.add_child(t)
	if OS.get_cmdline_user_args().has("--g781-test"):
		var t: Node = load("res://scripts/level/g781/g781_test.gd").new(); t.L = L; L.add_child(t)
