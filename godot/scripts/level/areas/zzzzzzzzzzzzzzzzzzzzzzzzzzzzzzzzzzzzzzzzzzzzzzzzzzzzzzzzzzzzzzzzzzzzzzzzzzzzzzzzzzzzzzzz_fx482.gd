extends RefCounted
## fx482: late file (scripts/level/fx482/). The fix itself is two lines in fx.gd _emit (fx482.gd: FX bursts drew their
## dead/unborn billboard particles at the burst point; `--no-fx482`). Dev only here: `--fx482-probe` (compat, stills of
## bursts at the burst point, `--fx482-kinds=`, `--fx482-reps=`, `--fx482-shot=`) and `--fx482-cost` (what black481's
## preprocess costs on an emitter's restart frame, worst first) and `--fx482-story` (with --story-auto and
## --spike294-log: the frames that restart one, then quits at the boss).
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--fx482-probe"):
		var p: Node = load("res://scripts/level/fx482/fx482_probe.gd").new(); p.name = "Fx482Probe"; L.add_child(p)
	if a.has("--fx482-cost"):
		var c: Node = load("res://scripts/level/fx482/fx482_cost.gd").new(); c.name = "Fx482Cost"; L.add_child(c)
	if a.has("--fx482-story"):
		var s: Node = load("res://scripts/level/fx482/fx482_story.gd").new(); s.name = "Fx482Story"; L.add_child(s)
