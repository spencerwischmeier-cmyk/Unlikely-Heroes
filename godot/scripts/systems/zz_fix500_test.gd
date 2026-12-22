extends Node
## fix500 dev test (`--fix500-test` with `--no-title --no-bots --no-cutscenes`): stands Vesk on a pretend rail ride 11 to 16 m from
## up to 40 standing people in turn and prints how many of them end up facing him. `--no-fix500` shows the old state, and should FAIL.
const F := preload("res://scripts/level/flake265/flake265.gd")
func _ready() -> void:
	if OS.get_cmdline_user_args().has("--fix500-test"): _run.call_deferred()

func _run() -> void:
	var D: Node = null
	for i in 3000:
		if not await F.frame(self): return
		if D == null:
			for n in Game.main.find_children("*", "", true, false):
				if n.get_script() and (n.get_script() as Script).resource_path.ends_with("/life134.gd"): D = n; break
		elif Game.player != null and D._crowd_ok() and D.crowd.people.size() >= 10: break
	var pl: Node3D = Game.player
	pl.set_physics_process(false); Game.input_locked = false; D.boss = false
	var errs: Array = []; var seen := {}
	for p in D.crowd.people:
		if errs.size() >= 40: break
		if p.state != "react" or not p.active or not is_instance_valid(p.node) or p.has("sl") or p.get("keeper", false) or p.anim == "cower" or seen.has(p.node.get_instance_id()): continue
		seen[p.node.get_instance_id()] = true
		p.t = 99.0
		var t0: float = D.t; var z := -4.0
		pl.riding = true
		D.watch.clear(); D.cd.clear()
		while D.t - t0 < 1.5:
			z += 8.0 * minf(get_process_delta_time(), 0.05)          # rides past, 13 m off to the side
			pl.global_position = (p.pos as Vector3) + Vector3(-13.0, 4.0, z)
			if not await F.frame(self): return
			if p.state != "react": break
		var on := false
		for w in D.watch: if w.has("p") and is_same(w.p, p): on = true
		if on: errs.append(absf(angle_difference(p.yaw, atan2(pl.global_position.x - p.pos.x, pl.global_position.z - p.pos.z))))
		pl.riding = false; p.t = 0.5
	var off := errs.filter(func(e): return e > 0.35).size()
	var worst := 0.0
	for e in errs: worst = maxf(worst, e)
	var ok := errs.size() >= 5 and off == 0
	print("[fix500] %s %d of %d rail watchers more than 20 degrees off him (worst %.0f)" % ["PASS" if ok else "FAIL", off, errs.size(), rad_to_deg(worst)])
	get_tree().quit(0 if ok else 1)
