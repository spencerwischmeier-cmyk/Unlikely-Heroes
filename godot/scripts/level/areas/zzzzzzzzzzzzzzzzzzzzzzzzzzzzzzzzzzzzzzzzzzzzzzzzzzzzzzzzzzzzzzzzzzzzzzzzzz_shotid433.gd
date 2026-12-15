extends RefCounted
## shotid433: every weapon shot looks and sounds like it came from that gun (scripts/level/shotid433/shotid433.gd).
## `--no-shotid433` turns it off; `--shotid433-probe=<tsv>` adds the probe (shotid433_probe.gd).

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotid433-probe="):
			var pr: Node = preload("res://scripts/level/shotid433/shotid433_probe.gd").new(); pr.name = "ShotId433Probe"; L.add_child(pr)
			break
