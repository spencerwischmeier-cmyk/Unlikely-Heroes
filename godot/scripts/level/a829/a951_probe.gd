extends Node
## a951 dev tool (`--a951=out.tsv [--a951-smash]`, with --no-title --no-bots --no-cutscenes; real time): goes to every looping 3D sound in the level
## and writes what it belongs to there: its level at 3 m, the shown meshes and running emitters within 3 m of it, and whether its owner is shown.
## --a951-smash first breaks everything that can break (targets, bots, crates). Two files are compared by manager/a951/cmp.py.
const FL := preload("res://scripts/level/flake265/flake265.gd")
var file := ""; var smash := false
var cam: Camera3D
var beds := false          # --a951-beds: the pooled emitters' own list (AmbientEmitters.beds / bursts) and every one-shot heard on the way
var meshes: Array = []; var ems: Array = []
var held := false          # --a951-held: Vesk's own held loops and riding loops when he is frozen (cutscene, setpiece camera), a hornet dies, a washer is taken
var shots := {}; var was := {}
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a951="): file = a.substr(7)
		if a == "--a951-smash": smash = true
		if a == "--a951-beds": beds = true
		if a == "--a951-held": held = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_go.call_deferred()

func _looped(s: AudioStream) -> bool:
	if s == null: return false
	if s is AudioStreamWAV: return s.loop_mode != AudioStreamWAV.LOOP_DISABLED
	return s.get("loop") == true

func _go() -> void:
	while Game.level == null or Game.player == null: if not await FL.frame(self): return
	if not await FL.wait(self, 20.0): return
	var pl: Node3D = Game.player
	if held: await _held(); return
	cam = Camera3D.new(); add_child(cam)
	if smash:
		for round in 3:
			for n in get_tree().get_nodes_in_group("targets") + get_tree().get_nodes_in_group("bots"):
				if not is_instance_valid(n) or n == pl: continue
				if n.has_method("smash"): n.smash()
				elif n.has_method("damage"): n.damage(500.0, (n as Node3D).global_position + Vector3.UP * 0.5, Vector3.RIGHT)
			if not await FL.wait(self, 1.5): return
		if not await FL.wait(self, 6.0): return
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	var ps: Array = []
	for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		if _looped(p.stream): ps.append(p)
	print("[a951] loops ", ps.size())
	for m in Game.level.find_children("*", "MeshInstance3D", true, false): meshes.append(m)
	ems = Game.level.find_children("*", "GPUParticles3D", true, false) + Game.level.find_children("*", "CPUParticles3D", true, false)
	var fo := FileAccess.open(file, FileAccess.WRITE)
	fo.store_line("sound\tpath\tx\ty\tz\tplaying\tdb\tbus\townshown\tmeshes\temitters\trunning\tnames")
	if beds: await _beds(fo); return
	for p in ps:
		if not is_instance_valid(p): continue
		var at: Vector3 = p.global_position
		for i in 3:      # the camera and Vesk stand beside it while the things that watch his distance catch up
			if not is_instance_valid(p): break
			at = p.global_position
			pl.global_position = at + Vector3(2.0, 0.5, 2.0); pl.reset_physics_interpolation()
			cam.global_position = at + Vector3(0, 1.5, 3.0); cam.look_at(at); cam.make_current()
			if not await FL.wait(self, 0.45): return
		if not is_instance_valid(p): fo.store_line("%s\tfreed" % at); continue
		var q: Node = p.get_parent(); var shown := true
		while q and q != Game.level:
			if q is Node3D and not q.visible: shown = false
			q = q.get_parent()
		var nm := 0; var names := {}
		for m in meshes:
			if not is_instance_valid(m) or not m.is_inside_tree() or not m.is_visible_in_tree() or m.mesh == null: continue
			var b: AABB = m.global_transform * m.get_aabb()
			if b.grow(3.0).has_point(at) and b.get_longest_axis_size() < 25.0:
				nm += 1
				if names.size() < 5: names[String(m.get_path()).get_slice("/", 6) + "/" + String(m.name)] = 1
		var ne := 0; var nr := 0
		for e in ems:
			if not is_instance_valid(e) or not e.is_inside_tree() or e.global_position.distance_to(at) > 3.5: continue
			ne += 1; nr += int(e.emitting and e.is_visible_in_tree())
		fo.store_line("%s\t%s\t%.2f\t%.2f\t%.2f\t%d\t%.1f\t%s\t%d\t%d\t%d\t%d\t%s" % [p.stream.resource_path.get_file() if p.stream.resource_path != "" else Snd.streams.find_key(p.stream) if Snd.streams.find_key(p.stream) else "?%.2fs" % p.stream.get_length(), str(Game.level.get_path_to(p)), at.x, at.y, at.z, int(p.playing and not p.stream_paused), p.volume_db, p.bus, int(shown), nm, ne, nr, ",".join(names.keys())])
		fo.flush()
	fo.close(); print("[a951] done"); get_tree().quit(0)

## shown meshes and running / all emitters within r of a spot, with some names
func _there(at: Vector3, r: float) -> Array:
	var nm := 0; var names := {}
	for m in meshes:
		if not is_instance_valid(m) or not m.is_inside_tree() or not m.is_visible_in_tree() or m.mesh == null: continue
		if at.distance_squared_to(m.global_position) > 900.0: continue
		var b: AABB = m.global_transform * m.get_aabb()
		if b.grow(r).has_point(at) and b.get_longest_axis_size() < 25.0:
			nm += 1
			if names.size() < 4: names[String(m.get_path()).get_slice("/", 5) + "/" + String(m.name)] = 1
	var ne := 0; var nr := 0
	for e in ems:
		if not is_instance_valid(e) or not e.is_inside_tree() or e.global_position.distance_to(at) > r + 0.5: continue
		ne += 1; nr += int(e.emitting and e.is_visible_in_tree())
	return [nm, nr, ne, ",".join(names.keys())]

func _process(_dt: float) -> void:
	if not beds or cam == null or meshes.is_empty(): return
	for p in Snd.pool3:
		var id: int = p.get_instance_id(); var pos: float = p.get_playback_position() if p.playing else -1.0
		if p.playing and (not was.has(id) or pos + 0.02 < was[id][0] or was[id][1] != p.stream) and p.global_position.y < 5000.0:
			var n := String(p.get_meta("n", "")); var c: Vector3 = p.global_position.snapped(Vector3.ONE * 0.1)
			var k := "%s %s" % [n, p.global_position.snapped(Vector3.ONE * 2.0)]
			if not shots.has(k): shots[k] = [n, c, 0, _there(c, 2.0)]
			shots[k][2] += 1
		was[id] = [pos, p.stream]

func _beds(fo: FileAccess) -> void:
	var s5: Node = load("res://scripts/level/sound495/sound495.gd").inst      # its walk of the level takes half a minute: the fires, smelters and drips come last
	while s5 != null and is_instance_valid(s5) and (s5._wait > 0.0 or not s5._todo.is_empty()): if not await FL.frame(self): return
	if not await FL.wait(self, 1.0): return
	var ae: Node = Game.level.get_node_or_null("AmbientEmitters")
	var rows: Array = []
	for b in ae.beds: rows.append(["bed", b])
	for b in ae.bursts: rows.append(["burst", b])
	print("[a951] beds %d bursts %d" % [ae.beds.size(), ae.bursts.size()])
	for r in rows:
		var b: Dictionary = r[1]; var at: Vector3 = b.pos
		Game.player.global_position = at + Vector3(2.0, 0.5, 2.0); cam.global_position = at + Vector3(0, 1.5, 3.0); cam.look_at(at); cam.make_current()
		if not await FL.wait(self, 0.55): return
		var t := _there(at, 2.5)
		fo.store_line("%s\t%s\t%s\t%.1f\t%.1f\t%.1f\t%d\t%d\t%d\t%d\t%s" % [r[0], "+".join(b.s), b.tag, at.x, at.y, at.z, int(b.on and not b.get("dead", false)), t[0], t[1], t[2], t[3]])
	for k in shots:
		var q: Array = shots[k]
		fo.store_line("shot\t%s\t%d\t%.1f\t%.1f\t%.1f\t1\t%d\t%d\t%d\t%s" % [q[0], q[2], q[1].x, q[1].y, q[1].z, q[3][0], q[3][1], q[3][2], q[3][3]])
	fo.close(); print("[a951] done"); get_tree().quit(0)

func _loops() -> String:
	var o: Array = []
	for n in Snd.loops:
		if n in ["wind_loop", "city_loop"]: continue
		var p: AudioStreamPlayer = Snd.loops[n]
		if p.playing: o.append("%s %.0f dB" % [n, p.volume_db])
	return ", ".join(o) if not o.is_empty() else "-"

## up in the air over the plaza, jump, jump again and keep it held: the glide
func _glide() -> bool:
	var pl: Node3D = Game.player
	pl.global_position = Vector3(0, 60, 30); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
	Input.action_release("jump"); if not await FL.wait(self, 0.15): return false
	pl.jumps = 2; Input.action_press("jump")
	return await FL.wait(self, 0.8)

func _held() -> void:
	var pl: Node3D = Game.player
	for how in ["frozen (setpiece camera / cutscene)", "locked only"]:
		if not await _glide(): return
		print("[a951] gliding: ", _loops())
		Game.input_locked = true
		if how.begins_with("frozen"): pl.process_mode = Node.PROCESS_MODE_DISABLED
		for t in 3:
			if not await FL.wait(self, 0.8): return
			print("[a951]   %s +%.1f s: %s" % [how, 0.8 * (t + 1), _loops()])
		Input.action_release("jump")
		if not await FL.wait(self, 0.8): return
		print("[a951]   jump let go +0.8 s: ", _loops())
		pl.process_mode = Node.PROCESS_MODE_INHERIT; Game.input_locked = false
		if not await FL.wait(self, 0.8): return
		print("[a951]   back in play +0.8 s: ", _loops())
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--a951-cut="): continue      # a real cutscene that starts while Vesk glides (with --no-cut-intro, not --no-cutscenes)
		if not await _glide(): return
		Game.cutscene_started.emit(a.substr(11)); print("[a951] cutscene %s starts, gliding: %s" % [a.substr(11), _loops()])
		for t in 8:
			if not await FL.wait(self, 1.0): return
			var hum: AudioStreamPlayer3D = Game.main.get_node_or_null("DodgerDrone/SndLoop")
			print("[a951]   +%d s, locked %s, Vesk frozen %s: %s | Dodger shown %s, hum %s" % [t + 1, Game.input_locked, not pl.can_process(), _loops(), hum != null and hum.is_visible_in_tree(), "%.0f dB" % hum.volume_db if hum else "none"])
		print("[a951] done"); get_tree().quit(0); return
	var col: Node = Game.main.get_node_or_null("Collectibles")
	pl.global_position = Vector3(0, 1, 30)
	for i in 2:
		var it: Dictionary = col.items[i]; var at: Vector3 = it.node.global_position
		var lp: Node = it.node.get_node_or_null("SndLoop"); var id: int = lp.get_instance_id() if lp else 0
		pl.velocity = Vector3.ZERO; pl.global_position = at - Vector3(0, 0.8, 0)
		var t0 := Time.get_ticks_msec(); var gone := -1.0
		while Time.get_ticks_msec() - t0 < 5000:
			if id != 0 and not is_instance_id_valid(id): gone = (Time.get_ticks_msec() - t0) / 1000.0; break
			if not await FL.frame(self): return
		print("[a951] %s taken, sparkle loop there: %s, gone after %.1f s" % [it.kind, id != 0, gone])
	pl.global_position = Vector3(0, 1, 30)
	for i in 4:
		var b: Node3D = load("res://scripts/enemy_hornet.gd").new(); b.combat = Game.combat; b.player = pl
		Game.level.add_child(b); b.global_position = Vector3(3.0 * i, 5, 24)
		if not await FL.wait(self, 1.0): return
		var lp2: Node = b.get_node_or_null("SndLoop"); var id2: int = lp2.get_instance_id() if lp2 else 0
		b.die(false)
		var t1 := Time.get_ticks_msec(); var gone2 := -1.0
		while Time.get_ticks_msec() - t1 < 6000:
			if id2 != 0 and not is_instance_id_valid(id2): gone2 = (Time.get_ticks_msec() - t1) / 1000.0; break
			if not await FL.frame(self): return
		print("[a951] hornet killed, hum there: %s, gone after %.1f s" % [id2 != 0, gone2])
	print("[a951] done"); get_tree().quit(0)
