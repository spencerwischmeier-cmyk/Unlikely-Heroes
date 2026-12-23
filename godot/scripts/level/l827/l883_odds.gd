extends Node
## l883 probe (`--l883-odds`, best with `--liberate=all`): everyone in a freed area picks N goals in a row from their own home,
## with BACK_R's rule off and on, and the six-stops-at-two-places of l763_log.gd's PACE are counted. Nobody is moved. Quits.
const L827 := preload("res://scripts/level/l827/l827.gd")
const N := 3000

func _ready() -> void:
	await get_tree().create_timer(12.0, false).timeout
	var c: Node = Game.level.get_node("Panic/Crowd")
	var st: int = c.rng.state
	var was: bool = L827.BACK_ON
	for on in [false, true]:
		L827.BACK_ON = on
		var pace := 0; var stops := 0; var folk := 0; var paced := 0
		var t0 := Time.get_ticks_usec()
		for p in c.people:
			if p.state == "gone" or p.role == "evac" or not p.get("lib", false): continue
			var ly: Dictionary = c.layers[p.layer]
			var q := {pos = p.pos, layer = p.layer, lib = true, flee_from = Vector3.ZERO, role = p.role, home = p.home}
			var last: Array = []; var n := 0
			for i in N:
				var to: Vector2i = L827.pick(c, q, ly, p.home, c._random_cell(ly, p.home))
				if to.x < 0: continue
				q.pos = c._world(ly, to)
				last.append(q.pos); stops += 1
				if last.size() > 6: last.pop_front()
				var hit := last.size() == 6
				for k in range(2, 6): if hit and (last[k] as Vector3).distance_to(last[k - 2]) > 1.5: hit = false
				if hit: n += 1
			folk += 1; pace += n
			if n > 0: paced += 1
			if not on and n * 400 > N: print("[l883] to and fro 1 in %d stops: home %s near %s" % [N / n, p.home, p.pos.snapped(Vector3.ONE)])
		print("[l883] rule %s: %d people, %d stops, %d to and fro (%d people), %.1f us a pick" % ["on" if on else "off", folk, stops, pace, paced, float(Time.get_ticks_usec() - t0) / maxi(stops, 1)])
	L827.BACK_ON = was
	c.rng.state = st
	get_tree().quit()
