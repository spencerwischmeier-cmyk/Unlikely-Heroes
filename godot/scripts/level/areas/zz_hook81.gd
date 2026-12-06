extends RefCounted
## hook81: landing forgiveness for swing hooks and zipline ends (hook81.gd, `--no-hook81`). This file only
## carries the `--hook81-test` runner (headless, --no-title --no-bots --no-capture --save=<x>): it starts Vesk at
## the Pier C balloon-line hooks and the gardens promenade hooks and lets go early (a 0.30-0.55 s into the
## swing), holding forward, and checks that he ends standing on the landing deck. With --no-hook81 the early
## releases miss. Prints `[hook81-test] PASS|FAIL <case>` per case and `done: n/m`.

const CASES := {
	# name: [start, yaw, release (s after the last swing starts, -1 = natural), expect y, expect rect]
	docks_natural = [Vector3(90.4, 6.1, -36), -PI / 2, -1.0, 3.0, Rect2(54, -40, 8, 12)],
	docks_r45 = [Vector3(90.4, 6.1, -36), -PI / 2, 0.45, 3.0, Rect2(54, -40, 8, 12)],
	docks_r55 = [Vector3(90.4, 6.1, -36), -PI / 2, 0.55, 3.0, Rect2(54, -40, 8, 12)],
	docks_r65 = [Vector3(90.4, 6.1, -36), -PI / 2, 0.65, 3.0, Rect2(54, -40, 8, 12)],
	docks_r60 = [Vector3(90.4, 6.1, -36), -PI / 2, 0.60, 3.0, Rect2(54, -40, 8, 12)],
	docks_r70 = [Vector3(90.4, 6.1, -36), -PI / 2, 0.70, 3.0, Rect2(54, -40, 8, 12)],
	docks_r75 = [Vector3(90.4, 6.1, -36), -PI / 2, 0.75, 3.0, Rect2(54, -40, 8, 12)],
	gardens_natural = [Vector3(-50.6, 8.9, -40), PI / 2, -1.0, 7.4, Rect2(0, -57, 11, 7)],
	gardens_r65 = [Vector3(-50.6, 8.9, -40), PI / 2, 0.65, 7.4, Rect2(0, -57, 11, 7)],
}

static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--hook81-test"): return
	var n := Node.new(); n.set_script(load("res://scripts/hook81_run.gd"))
	n.process_physics_priority = -100
	L.add_child(n)
