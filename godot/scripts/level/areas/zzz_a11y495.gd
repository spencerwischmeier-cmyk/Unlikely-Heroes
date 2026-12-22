extends RefCounted
## a11y495: late file (scripts/level/a11y495/). The HOLD / TOGGLE latch node; `--no-a11y495` = off.
## Dev: `--a11y495-log[=<secs>]` (flash census), `--a11y495-test` (hold / toggle and rebind checks, then quits).
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if load("res://scripts/level/a11y495/a11y495.gd").ON:
		var h: Node = load("res://scripts/level/a11y495/a11y495_hold.gd").new(); h.name = "A11y495Hold"; L.add_child(h)
	for s in a:
		if s == "--a11y495-log" or s.begins_with("--a11y495-log="):
			var p: Node = load("res://scripts/level/a11y495/a11y495_probe.gd").new(); p.name = "A11y495Probe"; L.add_child(p)
	if a.has("--a11y495-test"):
		var t: Node = load("res://scripts/level/a11y495/a11y495_test.gd").new(); t.name = "A11y495Test"; L.add_child(t)
