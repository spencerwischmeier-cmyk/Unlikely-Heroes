extends Node
## snd257 audit (dev only, `--snd257-audit[=out.tsv]`, with --no-title --no-cutscenes --no-bots --no-capture): logs every positional
## emitter in level 1: the persistent 3D players (machinery, mast, docks, patches, sprinklers...), the AmbientEmitters beds and bursts
## (vending hums, water, crowd, wind, birds...). Per emitter: where it is, the nearest mesh (is it at its visible source?), unit size,
## max distance, bus, volume, and how much of the story route hears it (metres of route with an estimated level above -48 dBFS, and
## how many of those metres are behind solid collision (a ray from the ear to the emitter hits world geometry) or on another level
## (more than 9 m up or down)). Then quits. `--snd257-pass=after` just names the table column (run it again with the fixes on).
const Walk := preload("res://scripts/level/amb196/amb196_walk.gd")
const STEP := 3.0
const EAR_UP := 2.5
var out := ""
var rows: Array = []

func _ready() -> void:
	if has_meta("lib"): return      # used by snd257_shots.gd for _emitters()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snd257-audit="): out = a.substr(15)
	_go.call_deferred()

func _go() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 600:   # beds 1 s, vending 4 s, docks / mast loops on first update
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L = Game.level
	var R0: Node = L.get_node_or_null("React44")
	if R0 and "items" in R0:
		var nv := 0
		for it in R0.items:
			if it.get("fx", "") == "vend": nv += 1; print("[snd257] vending machine at ", (it.home as Vector3).snapped(Vector3.ONE * 0.1))
		print("[snd257] react44 items %d, vending %d, plan left %d" % [R0.items.size(), nv, R0.plan.size()])
	# visit every zone so the lazily built emitters (docks, mast) exist
	var pl0: Node3D = Game.player
	pl0.process_mode = Node.PROCESS_MODE_DISABLED
	for z in L.zones:
		var c0: Vector2 = z.rect.get_center()
		pl0.global_position = Vector3(c0.x, float(z.get("y", 0.0)) + 1.2, c0.y)
		for i in 40:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var ems := _emitters()
	var boxes := _boxes(L)
	# the story route
	var pts: Array = []
	for z in L.zones:
		var c: Vector2 = z.rect.get_center()
		pts.append(Vector3(c.x, float(z.get("y", 0.0)) + 1.2, c.y))
	var route: Array = []
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]; var b: Vector3 = pts[i]
		var n := maxi(1, int(a.distance_to(b) / STEP))
		for k in n: route.append(a.lerp(b, float(k) / n))
	print("[snd257] %d emitters, %d meshes, route %d samples (%.0f m)" % [ems.size(), boxes.size(), route.size(), route.size() * STEP])
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var space := (L as Node3D).get_world_3d().direct_space_state
	for e in ems:
		var pos: Vector3 = e.pos
		var src := _nearest(boxes, pos)
		var aud := 0; var occ := 0; var lvl := 0
		var maxd: float = e.maxd
		var rms := _rms(e.sound)
		for r in route:
			var d: float = r.distance_to(pos)
			if maxd > 0.0 and d > maxd: continue
			var g := minf(float(e.unit) / maxf(d, 0.1), 1.0)
			if maxd > 0.0: g *= maxf(0.0, 1.0 - d / maxd)
			var db: float = float(e.vol) + rms + linear_to_db(maxf(g, 1e-5))
			if db < -48.0: continue
			aud += 1
			var ear: Vector3 = r + Vector3(0, EAR_UP, 0)
			var q := PhysicsRayQueryParameters3D.create(ear, pos)
			q.collision_mask = 1
			var h := space.intersect_ray(q)
			if not h.is_empty() and (h.position as Vector3).distance_to(pos) > 1.2: occ += 1
			if absf(r.y - pos.y) > 9.0: lvl += 1
		e["src"] = src
		e["aud"] = aud * STEP; e["occ"] = occ * STEP; e["lvl"] = lvl * STEP
		rows.append(e)
		print("[snd257] %-9s %-22s %s %-34s src=%.1fm(%s) unit=%.1f maxd=%.0f bus=%s vol=%.1f heard=%.0fm blocked=%.0fm other_level=%.0fm" % [e.kind, e.sound, (pos).snapped(Vector3.ONE * 0.1), e.id, src[0], src[1], e.unit, maxd, e.bus, e.vol, e.aud, e.occ, e.lvl])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string("kind\tsound\tid\tx\ty\tz\tsrc_dist\tsrc_name\tunit\tmaxd\tbus\tvol\theard_m\tblocked_m\tother_level_m\n")
		for e in rows:
			f.store_string("%s\t%s\t%s\t%.1f\t%.1f\t%.1f\t%.1f\t%s\t%.1f\t%.0f\t%s\t%.1f\t%.0f\t%.0f\t%.0f\n" % [e.kind, e.sound, e.id, e.pos.x, e.pos.y, e.pos.z, e.src[0], e.src[1], e.unit, e.maxd, e.bus, e.vol, e.aud, e.occ, e.lvl])
	print("[snd257] audit done")
	get_tree().quit(0)

func _rms(sound: String) -> float:
	var r: Dictionary = Walk.RMS
	if r.has(sound): return float(r[sound])
	return -22.0

var _by_len := {}
var _by_seq := {}
func _emitters() -> Array:
	for n in Snd.streams.keys():
		var s: AudioStream = Snd.stream(n)
		if s == null: continue
		var q = s.get("packet_sequence")
		if q != null: _by_seq[q.get_instance_id()] = n
		_by_len[snappedf(s.get_length(), 0.001)] = n
	var res: Array = []
	var root := get_tree().root
	var skip: Array = Snd.pool3.duplicate()
	var ae: Node = Game.level.get_node_or_null("AmbientEmitters")
	if ae:
		skip += ae.pool
		for b in ae.beds:
			res.append({kind = "bed", sound = String(b.s[0]), id = "bed:" + String(b.tag) + str(b.s), pos = b.pos, unit = b.unit, maxd = b.maxd, bus = "Amb", vol = b.db})
		for b in ae.bursts:
			res.append({kind = "burst", sound = String(b.s[0]), id = "burst:" + str(b.s), pos = b.pos, unit = 8.0, maxd = b.maxd, bus = "World", vol = b.db})
	for p in root.find_children("*", "AudioStreamPlayer3D", true, false):
		if skip.has(p) or p.stream == null: continue
		var nm := ""
		if p.has_meta("n"): nm = String(p.get_meta("n"))
		elif p.stream.resource_path != "": nm = p.stream.resource_path.get_file().get_basename()
		if nm == "":
			for c in Snd._loop_streams: if Snd._loop_streams[c] == p.stream: nm = c
		if nm == "":
			var q = p.stream.get("packet_sequence")
			if q != null and _by_seq.has(q.get_instance_id()): nm = _by_seq[q.get_instance_id()]
		if nm == "":
			var sl := snappedf(p.stream.get_length(), 0.001)
			nm = String(_by_len.get(sl, "?" + str(sl)))
		res.append({kind = "node" if p.playing else "node-idle", sound = nm, id = str(p.get_path()).replace("/root/", "").right(34), pos = p.global_position, unit = p.unit_size, maxd = p.max_distance, bus = String(p.bus), vol = p.volume_db})
	return res

func _boxes(L: Node) -> Array:
	var out_: Array = []
	for m in L.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.size.length() > 45.0 or bb.size.length() < 0.15: continue
		out_.append([bb, String(mi.get_parent().name) + "/" + String(mi.name)])
	return out_

func _nearest(boxes: Array, p: Vector3) -> Array:
	var best := 999.0; var nm := "-"
	for b in boxes:
		var bb: AABB = b[0]
		var c: Vector3 = p.clamp(bb.position, bb.end)
		var d := c.distance_to(p)
		if d < best: best = d; nm = b[1]
	return [best, nm.left(34)]
