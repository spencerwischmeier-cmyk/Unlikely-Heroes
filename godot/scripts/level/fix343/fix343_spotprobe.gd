extends Node
## fix343 spot probe (`--fix343-spot-probe`, with --no-title --no-bots --no-cutscenes --save=<name>; add `--no-fix343` for the "before"
## numbers). The beta's case: a respawn with a bot 3.9 m from the checkpoint and two more near. For every checkpoint of the level and 4
## turns (0, 90, 180, 270 deg) three stand-in bots (one side of it: -35 to +30 deg of the turn) (members of the "bots" group, as the enemy tests use) are put round it at 3.9 / 5.0 /
## 5.8 m, Vesk is respawned there for real (player.respawn()) and the nearest bot, the number within 6 m and the distance he was moved
## are read. Prints "[fix343-spot] RESULT": mean nearest bot, worst nearest bot, mean count within 6 m, cases with a bot under 4 m, the
## largest move, and cases where he ended on no floor (must be 0).
func _ready() -> void: _go.call_deferred()

func _go() -> void:
	while Game.level == null or Game.player == null or not Game.level.is_inside_tree(): await get_tree().physics_frame
	for i in 120: await get_tree().physics_frame
	var L = Game.level; var pl: CharacterBody3D = Game.player
	var ss := pl.get_world_3d().direct_space_state
	Game.input_locked = false
	var n := 0; var sum_d := 0.0; var worst := 999.0; var sum_n := 0; var under4 := 0; var maxmove := 0.0; var nofloor := 0; var moved := 0
	for c in L.checkpoints:
		var cp: Vector3 = c.pos
		for t in 4:
			var fakes: Array = []
			for i in 3:
				var a: float = t * PI / 2.0 + [0.0, 0.5, -0.6][i]
				var r: float = [3.9, 5.0, 5.8][i]
				var f := Node3D.new(); f.add_to_group("bots"); Game.level.add_child(f)
				f.global_position = cp + Vector3(sin(a) * r, 0, cos(a) * r)
				fakes.append(f)
			pl.respawn_pos = cp
			pl.respawn()
			var at := pl.global_position
			var rr := preload("res://scripts/level/fix343/fix343_spot.gd").rate(fakes, at)
			n += 1; sum_d += minf(rr.x, 20.0); worst = minf(worst, rr.x); sum_n += int(rr.y)
			if rr.x < 4.0: under4 += 1
			var mv := at.distance_to(cp); maxmove = maxf(maxmove, mv)
			if mv > 0.3: moved += 1
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at + Vector3(0, -1.0, 0)); q.collision_mask = 1
			if ss.intersect_ray(q).is_empty(): nofloor += 1
			for f in fakes: f.free()
			await get_tree().physics_frame
	print("[fix343-spot] RESULT fix343 %s: %d respawns, mean nearest bot %.2f m, worst %.2f m, mean within 6 m %.2f, under 4 m %d, moved %d, largest move %.1f m, no floor %d" % ["off" if OS.get_cmdline_user_args().has("--no-fix343") else "on", n, sum_d / n, worst, float(sum_n) / n, under4, moved, maxmove, nofloor])
	get_tree().quit()
