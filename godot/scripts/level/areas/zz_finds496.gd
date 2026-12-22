extends RefCounted
## finds496 (late file: in final coordinates, after the washers have their last places): reaching a secret spot feels like finding it (scripts/level/finds496/finds496.gd; `--no-finds496` = off).
## Dev: `--finds496-test`, `--finds496-shots=<dir>`, `--finds496-fit`.
static func build(L) -> void:
	var F := preload("res://scripts/level/finds496/finds496.gd")
	if F.ON:
		var f := F.new(); f.name = "Finds496"; f.setup(L); L.add_child(f)
	for a in OS.get_cmdline_user_args():
		var s := ""
		if a.begins_with("--finds496-shots="): s = "shots"
		elif a == "--finds496-test": s = "test"
		elif a == "--finds496-fit": s = "fit"
		if s != "":
			var t: Node = load("res://scripts/level/finds496/finds496_%s.gd" % s).new(); t.name = "Finds496_" + s; L.add_child(t)
