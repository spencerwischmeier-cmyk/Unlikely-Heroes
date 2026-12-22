extends RefCounted
## finds497: the washer / page pickup moment (scripts/level/finds497/finds497.gd; `--no-finds497` = off). Dev: `--finds497-test`, `--finds497-shots=<dir>`.
static func build(L) -> void:
	var F := preload("res://scripts/level/finds497/finds497.gd")
	if F.ON:
		var f := F.new(); f.name = "Finds497"; L.add_child(f)
	if OS.get_cmdline_user_args().has("--finds497-test"):
		var t: Node = load("res://scripts/level/finds497/finds497_test.gd").new(); t.name = "Finds497_test"; L.add_child(t)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds497-shots="):
			var s: Node = load("res://scripts/level/finds497/finds497_shots.gd").new(); s.set("dir", a.substr(17)); L.add_child(s)
