extends RefCounted
## a11y217: late file. Accessibility check of the new effects (flashing, subtitles, colour, shake).
## Reduced flashing: soft hit glow (level/a11y217/a11y217.gd, hooked in enemy.gd, cranebot.gd, crew_barricade.gd).
## LARGE / SOLID subtitles: a backing behind cutscene text that rises past the letterbox (a11y217_subs.gd).
## `--no-a11y217` turns all of it off. `--a11y217-probe[=<secs>]`: flash / flicker probe. `--a11y217-subs-log`.

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-a11y217"):
		var s: Node = load("res://scripts/level/a11y217/a11y217_subs.gd").new(); s.name = "A11y217Subs"; L.add_child(s)
	for a in args:
		if a == "--a11y217-probe" or a.begins_with("--a11y217-probe="):
			var n: Node = load("res://scripts/level/a11y217/a11y217_probe.gd").new(); n.name = "A11y217Probe"; L.add_child(n)
