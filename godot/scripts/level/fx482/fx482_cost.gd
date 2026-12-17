extends Node
## fx482 cost (dev, `--fx482-cost`, headless is fine): what black481's whole-lifetime preprocess costs on the frame an
## emitter restarts. For every looping level CPU emitter with a billboard-particles material: COPIES copies of it are
## made off in the sky and each one's restart() is timed (the restart steps the emitter at once, preprocess included;
## median of the copies, median of 3 rounds): plain (black481 as it was) and fx482.warm_restart (capped). Worst first.
## Then quits.
const COPIES := 8
func _ready() -> void: _run.call_deferred()

## restart() steps the emitter right away (CPUParticles3D::_set_emitting -> _update_internal at time 0), preprocess
## included, so the cost of a restart is the wall time of the call. Median of COPIES copies.
func _round(src: CPUParticles3D, capped: bool) -> float:
	var L: Node = Game.level
	var cs: Array = []
	for i in COPIES:
		var c := src.duplicate(0) as CPUParticles3D
		for ch in c.get_children(): ch.free()
		c.emitting = false
		c.visible = true
		L.add_child(c)
		c.global_position = Vector3(i * 30.0, 900.0, 900.0)
		cs.append(c)
	await get_tree().process_frame   # (black481 looks at them once at the end of this frame)
	for c in cs: (c as CPUParticles3D).preprocess = src.preprocess
	const X := preload("res://scripts/level/fx482/fx482.gd")
	var v: Array = []
	for c in cs:
		var t0 := Time.get_ticks_usec()
		if capped: X.warm_restart(c)
		else: (c as CPUParticles3D).restart()
		v.append((Time.get_ticks_usec() - t0) / 1000.0)
	for c in cs: c.queue_free()
	await get_tree().process_frame
	v.sort()
	return v[COPIES / 2]

func _run() -> void:
	while Game.player == null or Game.level == null: await get_tree().process_frame
	for i in 300: await get_tree().process_frame
	var rows: Array = []
	var seen := {}
	for n in Game.level.find_children("*", "CPUParticles3D", true, false):
		var p := n as CPUParticles3D
		if p.one_shot or p.preprocess <= 0.0: continue
		if not preload("res://scripts/level/black481/black481.gd")._billboard(p): continue
		var key := "%s|%d|%.1f" % [String(p.name).rstrip("0123456789_@"), p.amount, p.preprocess]
		if seen.has(key): continue
		seen[key] = true
		var a: Array = []; var z: Array = []
		for r in 3:
			a.append(await _round(p, false)); z.append(await _round(p, true))
		a.sort(); z.sort()
		rows.append([a[1], z[1], p])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows:
		var p := r[2] as CPUParticles3D
		print("[fx482] restart %6.3f ms, capped (fx482) %6.3f ms  %s  amount %d, preprocess %.1f s = %d steps" % [r[0], r[1], p.get_path(), p.amount, p.preprocess, ceili(p.preprocess * 30.0)])
	get_tree().quit()
