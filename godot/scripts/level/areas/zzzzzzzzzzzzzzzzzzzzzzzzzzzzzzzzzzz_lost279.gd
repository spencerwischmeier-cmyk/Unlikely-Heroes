extends RefCounted
## lost279: getting a lost player back on track (scripts/level/lost279/). Late file.
## `--no-lost279` leaves the fixes out; `--lost279-probe --a248-zone=<id> --o237-walk=wrongway|backtrack|circle|explore` (dev).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--lost279-probe"):
		var p: Node = load("res://scripts/level/lost279/lost279_probe.gd").new(); p.name = "Lost279Probe"
		L.add_child(p)
