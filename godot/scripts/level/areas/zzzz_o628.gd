extends RefCounted
## o628 (prop batches drawn in fewer calls): see scripts/level/o628/. `--no-o628` = off.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o628-census"): L.add_child((load("res://scripts/level/o628/o628_census.gd") as Script).new()); break
		if a.begins_with("--o628-view="): L.add_child((load("res://scripts/level/o628/o628_view.gd") as Script).new()); break
