extends Node
## voice176 dev test: `--voice176-mabbet` (use a fresh `--save=` name; run with and without `--no-voice176`). Stands Vesk by Mabbet's stall with
## two live Scrap Rollers around him for 14 s, then lets them go, and prints when her side-job intro (Teach key job_cams) is shown.
## Expected with voice176: not while a bot is alive nearby, and shortly (a few seconds) after the last one is down.
var t := 0.0
var phase := 0
var bots: Array = []
var shown_at := -1.0
var killed_at := -1.0

func _process(dt: float) -> void:
	var sj: Node = Game.main.get_node_or_null("SideJobs") if Game.main else null
	if sj == null or Game.player == null or not is_instance_valid(Game.player) or sj.lay.is_empty() or Game.input_locked: return
	t += dt
	var Teach = load("res://scripts/systems/teach.gd")
	if phase == 0 and t > 6.0:
		phase = 1; t = 0.0
		sj.quiet = false
		var s: Vector3 = sj.lay.cams.npc
		Game.player.global_position = s + Vector3(0, 0.3, 4.5)
		for i in 2:
			bots.append(Game.main.spawn_bot("roller", s + Vector3(5 + i * 2, 0, 8), Game.level.islands.plaza))
		print("[v176-mabbet] stage set at %s with %d bots" % [s, bots.size()])
	elif phase == 1:
		Game.player.global_position = (sj.lay.cams.npc as Vector3) + Vector3(0, 0.3, 4.5)   # (stay by her)
		var alive := bots.filter(func(b): return is_instance_valid(b) and not b.dead).size()
		if shown_at < 0.0 and Teach.inst and Teach.inst.shown_log.any(func(e): return e[1] == "job_cams"):
			shown_at = t; print("[v176-mabbet] job_cams SHOWN at +%.1f s with %d bots alive" % [t, alive])
		if t > 14.0 and killed_at < 0.0:
			killed_at = t
			for b in bots: if is_instance_valid(b) and not b.dead: b.die(true)
			print("[v176-mabbet] bots down at +%.1f s (job_cams shown yet: %s)" % [t, shown_at >= 0.0])
		if shown_at >= 0.0 and killed_at >= 0.0 or t > 40.0:
			print("[v176-mabbet] RESULT shown_at=%.1f killed_at=%.1f => %s" % [shown_at, killed_at, "HELD until the fight was over" if shown_at >= killed_at else "SPOKE DURING THE FIGHT"])
			get_tree().quit(0)
