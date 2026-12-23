extends Node
## `--l917-test` (dev only; --no-title --no-bots --no-cutscenes, with --liberate=plaza or a finished save): what the people round a
## crate that bursts, a prop that tips and nothing at all do in the next 2 s. In real time (no --fixed-fps: the crowd's helpers read
## the clock). `--l917-n=<tries of each kind>`. Rows: kind, distance, kind of person, jumped, turned to it, ran, clips.
const SECS := 2.0
var N: Node
var C: Node
var I656: Node
var crates: Array = []
var sum := {}
var _tries := 10

func _ready() -> void: _run.call_deferred()

func _wait(s: float) -> bool:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
	return true

func _run() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--l917-n="): _tries = int(a.substr(9))
	if not await _wait(25.0): return
	N = get_parent().get_node_or_null("Notice195"); C = get_parent().get_node_or_null("Panic/Crowd")
	for n in get_tree().get_nodes_in_group("targets"):
		if n.has_method("smash") and n.get("hp") != null and n.get("big") != null: crates.append(n)
	I656 = preload("res://scripts/level/i656/i656_rec.gd").inst
	print("[l917] crowd %s calm %s, %d crates, props %s" % [N != null and N._nodes(), C.get("calm"), crates.size(), I656 != null])
	Game.player.set_physics_process(false)
	var used := {}
	for i in _tries * 3:
		var kind: String = ["none", "crate", "tip"][i % 3]
		if not await _try(kind, used, i): return
	for k in sum:
		var s: Dictionary = sum[k]
		print("[l917] SUM %s: %d people, jumped %d, turned to it %d, ran off %d" % [k, s.n, s.jump, s.turn, s.ran])
	print("[l917] stats ", get_parent().get_node_or_null("L917").stats if get_parent().has_node("L917") else {})
	get_tree().quit()

func _yaw(r: Dictionary) -> float: return float(r.p.yaw) if r.has("p") else (r.e.n as Node3D).global_rotation.y
func _clip(r: Dictionary) -> String: return String(r.p.anim) if r.has("p") else String(r.e.it.get("h77c", r.e.it.get("clip", "")) if r.e.kind != "" else r.e.it.get("clip", ""))
func _pos(r: Dictionary) -> Vector3: return r.p.pos if r.has("p") else (r.e.n as Node3D).global_position

func _try(kind: String, used: Dictionary, i: int) -> bool:
	var pl: Node3D = Game.player
	# someone standing who has not been used yet
	var who := {}
	var all: Array = N._near(pl.global_position, 400.0, 60.0)
	for r in all:
		var id: int = N._key(r).get_instance_id()
		if used.has(id) or (r.has("p") and (r.p.state != "react" or r.p.has("sl"))): continue
		if r.pos.distance_to(pl.global_position) < 12.0 and i > 0: continue
		used[id] = true; who = r; break
	if who.is_empty(): used.clear(); return await _wait(0.5)
	var ang := i * 2.4
	var ev := _pos(who) + Vector3(sin(ang), 0, cos(ang)) * (1.6 if i % 2 == 0 else 3.0)
	pl.global_position = _pos(who) + Vector3(sin(ang + 2.0), 0.02, cos(ang + 2.0)) * 7.0
	pl.velocity = Vector3.ZERO
	if not await _wait(1.2): return false
	var ppl: Array = N._near(ev, 9.0, 2.5)
	var rec: Array = []
	for r in ppl:
		var p := _pos(r)
		rec.append({ r = r, d = Vector2(p.x - ev.x, p.z - ev.z).length(), clip = _clip(r), p = p, off = absf(angle_difference(_yaw(r), atan2(ev.x - p.x, ev.z - p.z))), best = 9.0, clips = {}, far = 0.0, st = String(r.p.state) if r.has("p") else "ambient" })
	match kind:
		"crate":
			while not crates.is_empty() and not is_instance_valid(crates.back()): crates.pop_back()
			if crates.is_empty(): print("[l917] no crates left"); return true
			var c: Node3D = crates.pop_back()
			c.global_position = ev
			c.damage(999.0, ev + Vector3(0, 0.5, 0), Vector3.FORWARD)
		"tip":
			for e in I656.near + I656.things:
				if e.w[1] != "wires" and not e.live: e.cd = 0.0; I656._answer(e, Vector3.FORWARD, 1.0, ev); break
	var end := Time.get_ticks_msec() + int(SECS * 1000.0)
	while Time.get_ticks_msec() < end:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
		for x in rec:
			if not is_instance_valid(N._key(x.r)): continue
			var p := _pos(x.r)
			x.clips[_clip(x.r)] = true
			x.best = minf(x.best, absf(angle_difference(_yaw(x.r), atan2(ev.x - p.x, ev.z - p.z))))
			x.far = maxf(x.far, p.distance_to(x.p))
	for x in rec:
		var key := "%s %s %s" % [kind, "<3.5m" if x.d < 3.5 else "3.5-9m", "person" if x.st != "walk" else "walker"]
		if not sum.has(key): sum[key] = { n = 0, jump = 0, turn = 0, ran = 0 }
		var s: Dictionary = sum[key]
		var jump: bool = x.clips.has("hop") and x.clip != "hop"
		var turn: bool = x.best < 0.45 and x.off > 0.6
		var ran: bool = x.far > 2.5 and x.st != "walk"
		s.n += 1; s.jump += int(jump); s.turn += int(turn or x.off <= 0.6 and x.best < 0.45); s.ran += int(ran)
		print("[l917] %s %.1f m %s from %s: jump %s off %.1f best %.1f moved %.1f clips %s" % [kind, x.d, x.st, x.clip, jump, x.off, x.best, x.far, ",".join(PackedStringArray(x.clips.keys()))])
	return true
