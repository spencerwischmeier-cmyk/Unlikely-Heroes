extends RefCounted
## contact445: late file. Contact cues on decks, on moving lifts/decks and for landing birds (scripts/level/contact445/
## contact445.gd has the list; it works through contact434's dots and jumpcue275's dot). `--no-contact445` turns it off
## (contact445.gd reads the flag). `--contact445-log=<tsv>` (dev, headless) logs the dots against each moving deck;
## `--contact445-birds=<tsv>` (dev, headless) startles birds and logs the dot under them.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--contact445-log="):
			var n: Node = load("res://scripts/level/contact445/contact445_log.gd").new(); n.name = "Contact445Log"; L.add_child(n)
		if a.begins_with("--contact445-birds="):
			var nb: Node = load("res://scripts/level/contact445/contact445_birds.gd").new(); nb.name = "Contact445Birds"; L.add_child(nb)
