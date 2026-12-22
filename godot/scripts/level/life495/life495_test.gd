extends Node
## `--life495-test` (headless, with --no-title --no-bots --no-cutscenes --liberate=all --save=<name>): Vesk stands in the freed
## plaza for TEST_S s. Checks: meetings start and end on their own, greetings happen, two chatting stand 0.9-1.8 m apart and
## face each other (within 40 deg once settled), nobody is left holding a chat timer after their group is gone, and a blast
## by a chatting group (danger364) ends it within a second. Prints [life495-test] lines and PASS / FAIL, then quits.
const TEST_S := 150.0
const DOCK_S := 180.0
const L495 := preload("res://scripts/level/life495/life495.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")

var fails: Array = []
var gap_bad := 0; var gap_n := 0; var face_bad := 0; var face_n := 0
var gap_min := 99.0; var gap_max := 0.0

func _wait(s: float) -> bool:
	var t := 0.0
	while t < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
		t += get_process_delta_time()
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
	return true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	if not await _wait(25.0): return
	var spot: String = "pz_busker"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--life495-at="): spot = a.substr(13)
	var s: Array = Game.level.debug_spots[spot]
	var pl = Game.player
	pl.global_position = (s[0] as Vector3) + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO
	var l5: Node = Game.level.get_node_or_null("Life495")
	if l5 == null: print("[life495-test] FAIL no Life495 node"); get_tree().quit(1); return
	var t := 0.0
	while t < TEST_S:
		if not await _wait(0.25): return
		t += 0.25
		_check(l5)
	var st: Dictionary = l5.stats
	print("[life495-test] stats %s" % str(st))
	print("[life495-test] chat gap %.2f-%.2f m, %d of %d samples out of 0.9-1.8 m; facing off >40 deg %d of %d" % [gap_min, gap_max, gap_bad, gap_n, face_bad, face_n])
	if int(st.chats) < 1: fails.append("no chat started")
	if int(st.ends) < 1: fails.append("no chat ended on its own")
	if int(st.greets) < 1: fails.append("no greeting")
	if gap_n > 0 and float(gap_bad) / gap_n > 0.05: fails.append("chat spacing")
	if face_n > 0 and float(face_bad) / face_n > 0.1: fails.append("chat facing")
	# stuck: a chat timer with no group
	var crowd: Node = U371.find_crowd(get_tree())
	var stuck := 0
	for p in crowd.people:
		if p.state == "react" and float(p.t) > 100.0 and not p.has("l495") and not p.has("l495c") and not p.has("u371"): stuck += 1
	print("[life495-test] stuck (chat timer, no group): %d" % stuck)
	if stuck > 0: fails.append("stuck %d" % stuck)
	# life495_spots.gd: clip231's freight-rail spot at (-1.46, 0, -29.63) (reached through the rail) is retired, and nobody uses it
	var sv: Node = l5.get_node_or_null("Spots")
	if sv != null:
		var bad := 0; var users := 0
		if U371.inst != null:
			for k in U371.inst.spots.size():
				var us: Dictionary = U371.inst.spots[k]
				if (us.pos as Vector3).distance_to(Vector3(-1.46, 0, -29.63)) < 0.3 and us.rest_until != INF: bad += 1
		for p in crowd.people:
			if p.has("u371") and p.get("u371_on", false) and U371.inst != null and U371.inst.spots[int(p.u371)].rest_until == INF: users += 1
		print("[life495-test] spots: %d retired %s; freight-rail spot still open %d; users at retired spots %d" % [sv.retired, str(sv.names), bad, users])
		if sv.retired < 1 or bad > 0: fails.append("freight-rail spot not retired")
	# a blast by a group ends it
	var g: Dictionary = {}
	var wt := 0.0
	while g.is_empty() and wt < 150.0:      # (a chat starts every 20-40 s here: a minute with none happens)
		for og in l5.groups:
			if og.phase == "chat" and og.mem.size() >= 2: g = og; break
		if g.is_empty():
			if not await _wait(0.5): return
			wt += 0.5
	if g.is_empty():
		fails.append("no group for the blast check")
	else:
		var mem: Array = g.mem.duplicate()
		D364.boom((mem[0].pos as Vector3) + Vector3(3, 0, 0), 1.0)
		if not await _wait(1.0): return
		var still := 0
		for m in mem: if m.has("l495"): still += 1
		print("[life495-test] blast by a group of %d: %d still chatting after 1 s" % [mem.size(), still])
		if still > 0: fails.append("blast did not end the chat")
	# the docks: crates picked up, handed over, set down; nobody inside a crate on the boards
	if not OS.get_cmdline_user_args().has("--no-life495-cargo"):
		var ds: Array = Game.level.debug_spots["docks_plaza"]
		pl.global_position = (ds[0] as Vector3) + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO
		var st0: Dictionary = (l5.stats as Dictionary).duplicate()
		var inside := 0; var samples := 0; var open_cells := 0; var n_crates := 0
		t = 0.0
		while t < DOCK_S:
			if not await _wait(0.25): return
			t += 0.25
			for c in l5.cargo.crates:
				if c.node == null or c.st != "ground": continue
				samples += 1
				var ly: Dictionary = crowd.layers[c.layer]
				if crowd._walk_at(ly, c.cell) != 0: open_cells += 1
				for p in crowd.people:
					if p.state == "gone": continue
					if absf(float(p.pos.y) - float(c.pos.y)) < 1.0 and Vector2(p.pos.x - c.pos.x, p.pos.z - c.pos.z).length() < 0.4: inside += 1
		for c in l5.cargo.crates: if c.node != null: n_crates += 1
		var st1: Dictionary = l5.stats
		var dd := func(k: String) -> int: return int(st1[k]) - int(st0[k])
		print("[life495-test] docks: %d crates, picks %d lifts %d hands %d sets %d dropped %d; chats %d greets %d; person inside a crate %d of %d crate samples; open cell under a crate %d" % [n_crates, dd.call("picks"), dd.call("lifts"), dd.call("hands"), dd.call("sets"), dd.call("dropped"), dd.call("chats"), dd.call("greets"), inside, samples, open_cells])
		if n_crates < 1: fails.append("no crates at the docks")
		if dd.call("lifts") < 1: fails.append("no crate lifted")
		if dd.call("hands") + dd.call("sets") < 1: fails.append("no crate handed or set down")
		if samples > 0 and float(inside) / samples > 0.02: fails.append("people inside crates")
		if open_cells > 0: fails.append("crate on an open cell")
		var stuck2 := 0
		for p in crowd.people:
			if p.state == "react" and float(p.t) > 100.0 and not p.has("l495") and not p.has("l495c") and not p.has("u371"): stuck2 += 1
		print("[life495-test] docks stuck (job timer, no job): %d" % stuck2)
		if stuck2 > 0: fails.append("docks stuck %d" % stuck2)
	print("[life495-test] %s %s" % ["PASS" if fails.is_empty() else "FAIL", str(fails)])
	get_tree().quit(0 if fails.is_empty() else 1)

func _check(l5: Node) -> void:
	for g in l5.groups:
		if g.phase != "chat" or g.mem.size() != 2: continue
		var a: Dictionary = g.mem[0]; var b: Dictionary = g.mem[1]
		var d := Vector2(a.pos.x - b.pos.x, a.pos.z - b.pos.z).length()
		gap_n += 1; gap_min = minf(gap_min, d); gap_max = maxf(gap_max, d)
		if d < 0.9 or d > 1.8: gap_bad += 1
		if float(g.get("age", 0.0)) < 2.0 or a.has("l495_wave") or b.has("l495_wave"): continue
		for e in [[a, b], [b, a]]:
			var to: Vector3 = e[1].pos - e[0].pos
			var off := absf(angle_difference(float((e[0].node as Node3D).rotation.y), atan2(to.x, to.z)))
			face_n += 1
			if off > deg_to_rad(40.0):
				face_bad += 1
				var pe: Dictionary = e[0]
				var kk := []
				for k in pe.keys():
					if String(k).begins_with("u371") or String(k) == "sl" or String(k).begins_with("l495_") or String(k).begins_with("d364") or String(k) == "react": kk.append("%s=%s" % [k, str(pe[k]) if not (pe[k] is Dictionary or pe[k] is Object) else "{}"])
				if face_bad <= 16:
					var po: Dictionary = e[1]
					print("[life495-test] facing off %.0f deg: state %s anim %s yaw-off %.0f t %.1f phase-age %.1f vnear %s spk %d at %s other at %s (other yaw %.2f to %.2f state %s) mine same group %s other same %s keys %s" % [rad_to_deg(off), pe.state, pe.anim, rad_to_deg(absf(angle_difference(float(pe.yaw), atan2(to.x, to.z)))), float(pe.t), float(g.get("age", 0.0)), g.get("vnear"), int(g.spk), (pe.pos as Vector3).snapped(Vector3.ONE * 0.01), (po.pos as Vector3).snapped(Vector3.ONE * 0.01), float(po.yaw), float(po.get("l495_to", -9)), po.state, is_same(pe.get("l495"), g), is_same(po.get("l495"), g), kk])
