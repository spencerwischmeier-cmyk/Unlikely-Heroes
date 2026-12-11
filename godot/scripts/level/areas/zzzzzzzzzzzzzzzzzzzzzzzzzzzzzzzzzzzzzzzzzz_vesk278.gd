extends RefCounted
## vesk278: late file. Vesk's movement transitions (level/vesk278/). `--vesk278-log` adds the per-frame logger,
## `--vesk278-drive[=<reps>]` the movement cases (adds the logger too); the fix is on unless `--no-vesk278`.

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	var drive := false
	for a in args: if a == "--vesk278-drive" or a.begins_with("--vesk278-drive="): drive = true
	if args.has("--vesk278-log") or drive:
		var lg: Node = load("res://scripts/level/vesk278/vesk278_log.gd").new(); lg.name = "Vesk278Log"; L.add_child(lg)
	if drive:
		var d: Node = load("res://scripts/level/vesk278/vesk278_drive.gd").new(); d.name = "Vesk278Drive"; L.add_child(d)
