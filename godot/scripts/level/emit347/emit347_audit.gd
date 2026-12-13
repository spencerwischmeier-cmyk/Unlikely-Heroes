extends Node
## emit347 audit (dev only): `--emit347-audit=<dir>/<tag>` with --no-title --no-cutscenes --no-bots --no-capture
## [--no-emit347 for the before]. Visits every story zone (Vesk parked at the zone centre for 3 s, the listener there),
## and at each stop checks every playing 3D world sound (AmbientEmitters beds, loop emitters, machinery, docks, mast...):
##   SPOT   the emitter against what you see: metres to the nearest visible mesh / multimesh instance box (> 3 m =
##          floating), and whether it is under a walkable floor (a floor top above it within 3 m, nothing it sits in)
##   REACH  unit size and max distance (unit < 1 m or max < 6 m = a 1 m bubble; max > 150 m on a non-event loop =
##          heard across the island)
##   PHASE  two or more copies of one loop playing in step (start offsets within 30 ms) in earshot of each other
##   DUPE   the same sound playing twice within 1.5 m (stacked copies)
##   GONE   a loop playing for something hidden (its parent or owner is not visible), switched off or freed
##   PAN    a world loop on a non-positional player (it has no place, so it cannot pan with the source)
## Writes <tag>.tsv (one row per emitter and problem, first time seen) and prints a summary; then quits.
## Uses snd257_audit.gd's emitter lister (names) and its mesh-box index.
const Audit := preload("res://scripts/level/snd257/snd257_audit.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
var out := ""
var seen := {}        # key -> row
var A: Node
var boxes: Array = []
var events := ["panic_", "evac", "siren", "ship", "traffic", "Panic", "Evac", "Traffic"]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--emit347-audit="): out = a.substr(16)
	_go.call_deferred()

func _go() -> void:
	while Game.level == null or Game.player == null:
		if not await F.frame(self): return
	for i in 600:
		if not await F.frame(self): return
	A = Audit.new(); A.set_meta("lib", true); add_child(A)
	var L = Game.level
	var pl: Node3D = Game.player
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	# first pass: build everything lazily made, then index the visible meshes once
	for z in L.zones:
		var c0: Vector2 = z.rect.get_center()
		pl.global_position = Vector3(c0.x, float(z.get("y", 0.0)) + 1.2, c0.y)
		for i in 30:
			if not await F.frame(self): return
	boxes = A._boxes(L) + _mm_boxes(L)
	print("[emit347] %d mesh boxes" % boxes.size())
	for z in L.zones:
		var c: Vector2 = z.rect.get_center()
		pl.global_position = Vector3(c.x, float(z.get("y", 0.0)) + 1.2, c.y)
		if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
		for i in 180:
			if not await F.frame(self): return
		_check(String(z.id), pl.global_position)
	_write()
	get_tree().quit(0)

## multimesh instances (batched dressing): one box per instance
func _mm_boxes(L: Node) -> Array:
	var res: Array = []
	for m in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := m as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.mesh == null or not mmi.is_visible_in_tree(): continue
		var mm := mmi.multimesh
		var ab := mm.mesh.get_aabb()
		if ab.size.length() > 45.0: continue
		var n := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in mini(n, 4000):
			var bb: AABB = (mmi.global_transform * mm.get_instance_transform(i)) * ab
			res.append([bb, "mm:" + String(mmi.name)])
	return res

func _name(p: Node) -> String:
	if p.has_meta("n"): return String(p.get_meta("n"))
	var s: AudioStream = p.stream
	if s == null: return "?"
	if s.resource_path != "": return s.resource_path.get_file().get_basename()
	for c in Snd._loop_streams: if Snd._loop_streams[c] == s: return String(c)
	var q = s.get("packet_sequence")
	if q != null and A._by_seq.has(q.get_instance_id()): return String(A._by_seq[q.get_instance_id()])
	var bed = p.get_meta("bed") if p.has_meta("bed") else null
	if bed != null: return String(bed.s[0])
	return "?" + str(snappedf(s.get_length(), 0.01))

## the sound data a player plays (two players play the same sound only if this matches; names can fall back to lengths)
func _data(p: Node):
	var s: AudioStream = p.stream
	var q = s.get("packet_sequence")
	if q != null: return q.get_instance_id()
	if s.resource_path != "": return s.resource_path
	return s.get_instance_id()

func _is_loop(p: Node) -> bool:
	var s: AudioStream = p.stream
	if s == null: return false
	if s.get("loop") == true: return true
	return s.get("loop_mode") != null and int(s.get("loop_mode")) != 0

func _event(p: Node) -> bool:
	var path := str(p.get_path())
	for e in events: if path.contains(e) or _name(p).contains(e): return true
	return false

func _add(kind: String, p: Node, zone: String, what: String, extra := {}) -> void:
	var key := kind + "|" + _name(p) + "|" + (str((p as Node3D).global_position.snapped(Vector3.ONE)) if p is Node3D else str(p.get_path()))
	if seen.has(key): return
	var row := {kind = kind, sound = _name(p), zone = zone, what = what, path = str(p.get_path()).replace("/root/", "").right(60),
		pos = (p as Node3D).global_position if p is Node3D else Vector3.ZERO, unit = p.get("unit_size"), maxd = p.get("max_distance")}
	row.merge(extra)
	seen[key] = row
	print("[emit347] %-5s %-24s %-14s %s  (%s)" % [kind, row.sound, zone, what, row.path])

func _check(zone: String, ear: Vector3) -> void:
	var root := get_tree().root
	var space := (Game.level as Node3D).get_world_3d().direct_space_state
	var ps: Array = []
	for p in root.find_children("*", "AudioStreamPlayer3D", true, false):
		if not p.playing or p.stream == null or Snd.pool3.has(p): continue
		ps.append(p)
	for p3 in ps:
		var p := p3 as AudioStreamPlayer3D
		var pos := p.global_position
		var loop := _is_loop(p)
		# SPOT: nearest visible box
		var nb: Array = A._nearest(boxes, pos)
		var cd := _craft_d(pos)   # (the panic traffic's craft move: measured live, sky cars from their records)
		if cd < nb[0]: nb = [cd, "traffic craft"]
		if nb[0] > 3.0: _add("SPOT", p, zone, "%.1f m from the nearest visible thing (%s)" % [nb[0], nb[1]], {src = nb[0]})
		# under a floor: a walkable top above it (ray down from 3 m up hits a floor above it) while it is not inside a mesh box
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 3, 0), pos); q.collision_mask = 1
		var h := space.intersect_ray(q)
		if not h.is_empty() and (h.normal as Vector3).y > 0.7 and (h.position as Vector3).y > pos.y + 0.3 and nb[0] > 0.05:
			_add("SPOT", p, zone, "under a floor (top %.1f m above it)" % [(h.position as Vector3).y - pos.y], {src = nb[0]})
		# REACH
		if loop and (p.unit_size < 1.0 or (p.max_distance > 0.0 and p.max_distance < 6.0)):
			_add("REACH", p, zone, "bubble: unit %.1f max %.0f" % [p.unit_size, p.max_distance])
		if loop and not _event(p) and not String(p.name).contains("Flyby") and p != _ae_flyby(p) and (p.max_distance <= 0.0 or p.max_distance > 150.0):
			_add("REACH", p, zone, "heard across the island: max %.0f" % p.max_distance)
		# GONE: playing for something hidden
		var par := p.get_parent()
		if loop and par is Node3D and not (par as Node3D).is_visible_in_tree() and p.volume_db > -50.0:
			_add("GONE", p, zone, "playing for a hidden %s" % par.name)
	# PHASE / DUPE between loops in earshot of the ear
	for i in ps.size():
		var a := ps[i] as AudioStreamPlayer3D
		if not _is_loop(a): continue
		for j in range(i + 1, ps.size()):
			var b := ps[j] as AudioStreamPlayer3D
			if str(_data(a)) != str(_data(b)) or not _is_loop(b): continue
			var d := a.global_position.distance_to(b.global_position)
			if d < 1.5 and a.volume_db > -50.0 and b.volume_db > -50.0:
				_add("DUPE", b, zone, "same sound %.1f m from another copy (%s)" % [d, str(a.get_path()).right(40)])
				continue
			var heard := func(p: AudioStreamPlayer3D) -> bool: return p.max_distance <= 0.0 or ear.distance_to(p.global_position) < p.max_distance
			if not heard.call(a) or not heard.call(b) or a.volume_db < -50.0 or b.volume_db < -50.0: continue
			var ln: float = a.stream.get_length()
			if ln <= 0.0: continue
			var off := absf(fposmod(a.get_playback_position() - b.get_playback_position() + ln * 0.5, ln) - ln * 0.5)
			if off < 0.03 and absf(a.pitch_scale - b.pitch_scale) < 0.01:
				_add("PHASE", b, zone, "in step with a copy %.0f m away (offset %.0f ms)" % [d, off * 1000.0])
	# PAN: world loops on non-positional players
	for p in root.find_children("*", "AudioStreamPlayer", true, false):
		if not p.playing or p.stream == null or not _is_loop(p): continue
		if p == Snd.voice_player or Snd.music_players.has(p): continue
		var bus := String(p.bus)
		if bus in ["Amb", "World", "SFX"] and not str(p.get_path()).contains("Snd/") and not str(p.get_path()).contains("AudioDirector"):
			_add("PAN", p, zone, "loop on a non-positional player (bus %s)" % bus)

func _craft_d(pos: Vector3) -> float:
	var tr: Node = Game.level.find_child("Traffic", true, false)
	if tr == null: return 999.0
	var best := 999.0
	for sh in tr.get("ships") if tr.get("ships") != null else []:
		if is_instance_valid(sh.node) and (sh.node as Node3D).visible:
			best = minf(best, maxf(0.0, (sh.node as Node3D).global_position.distance_to(pos) - float(sh.len) * 0.5))
	for c in tr.get("cars") if tr.get("cars") != null else []:
		if String(c.mode) != "down": best = minf(best, maxf(0.0, (c.pos as Vector3).distance_to(pos) - 2.6))
	return best

## (a flyby is a craft passing in the sky: a long reach is right for it)
func _ae_flyby(p: Node):
	var par := p.get_parent()
	return par.get("flyby_player") if par != null and par.get("flyby_player") != null else null

func _write() -> void:
	var cnt := {}
	for k in seen: cnt[seen[k].kind] = int(cnt.get(seen[k].kind, 0)) + 1
	print("[emit347] summary %s, %d rows" % [cnt, seen.size()])
	if out == "": return
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var f := FileAccess.open(out + ".tsv", FileAccess.WRITE)
	f.store_string("kind\tsound\tzone\twhat\tx\ty\tz\tunit\tmaxd\tpath\n")
	for k in seen:
		var r: Dictionary = seen[k]
		f.store_string("%s\t%s\t%s\t%s\t%.1f\t%.1f\t%.1f\t%s\t%s\t%s\n" % [r.kind, r.sound, r.zone, r.what, r.pos.x, r.pos.y, r.pos.z, str(r.unit), str(r.maxd), r.path])
	f.close()
