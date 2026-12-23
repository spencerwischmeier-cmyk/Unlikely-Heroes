extends "res://scripts/level/mix233/mix233_log.gd"
## a829 dev tool (`--a829=out.tsv [--a829-part=i/n] [--a829-secs=20]`, with --no-title --no-bots --no-cutscenes; add --liberate=all for
## the city after the boss): stands Vesk at 12 spots, 20 s each, and writes every sound heard there (mix233_log's estimate: file level,
## volume, buses, distance): mean level over the whole time, share of the time it is heard, starts, and starts that
## doubled (the same file from two players within 0.06 s, both heard). Compare two builds with manager/a829/total.py.
## Run it in real time (no --fixed-fps): files play in real time, so a faster game would hear them longer.
const SPOTS := ["start", "plaza", "docks", "pier_c", "terrace", "glide", "gardens", "gallery", "dish", "yard", "arena", "gizmart"]   # level_skyharbor's debug spots
var hold := Vector3.ZERO
var put_back := 0
const SETTLE := 6.0
const FLOOR := -60.0
var secs := 20.0
var part := [0, 1]
var pls := {}         # instance id -> weakref of a player
var idx := -1
var st := 0.0
var n := 0
var got := {}         # name -> [power sum, samples heard, starts, doubled, bus]
var lastst := {}      # name -> [time, player id]
var rows: Array = []
var busp := {}
var _r := 0.0

func _ready() -> void:
	super()
	out = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a829="): out = a.substr(7)
		if a.begins_with("--a829-secs="): secs = float(a.substr(12))
		if a.begins_with("--a829-part="): part = [int(a.substr(12).get_slice("/", 0)), int(a.substr(12).get_slice("/", 1))]
	get_tree().node_added.connect(_added)

func _added(x: Node) -> void:
	if x is AudioStreamPlayer or x is AudioStreamPlayer3D: pls[x.get_instance_id()] = weakref(x)

func report() -> void:
	pass

func _next() -> void:
	if idx >= 0:
		var id: String = SPOTS[idx]
		for b in busp: rows.append("%s\tBUS\t%s\t%.1f\t%d\t0\t0" % [id, b, _db(busp[b] / maxf(n, 1)), n])
		for k in got: rows.append("%s\t%s\t%s\t%.1f\t%d\t%d\t%d" % [id, k, got[k][4], _db(got[k][0] / maxf(n, 1)), roundi(100.0 * got[k][1] / maxf(n, 1)), got[k][2], got[k][3]])
		print("[a829] %s: %d sounds, %d samples, player at %s, put back %d" % [id, got.size(), n, Game.player.global_position.snapped(Vector3.ONE * 0.1), put_back])
	idx = part[0] if idx < 0 else idx + int(part[1])
	st = 0.0; n = 0; got = {}; busp = {}; lastst = {}
	if idx >= SPOTS.size():
		_done = true
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string("spot\tsound\tbus\tdb\tshare\tstarts\tdoubled\n" + "\n".join(rows) + "\n"); f.close()
		get_tree().quit(0)
		return
	hold = _floor(Game.level.debug_spots[SPOTS[idx]][0]); put_back = 0
	Game.player.global_position = hold
	Game.player.velocity = Vector3.ZERO

## the nearest standing place to a spot
func _floor(c: Vector3) -> Vector3:
	var sp: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	for r in 9:
		for k in (1 if r == 0 else 12):
			var o := c + Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * r
			var q := PhysicsRayQueryParameters3D.create(o + Vector3.UP * 1.5, o + Vector3.DOWN * 4.0, 1, [Game.player.get_rid()])
			var h := sp.intersect_ray(q)
			if h and h.normal.y > 0.8: return h.position + Vector3.UP * 0.1
	return c

func _physics_process(dt: float) -> void:
	if _done or Game.player == null or Game.story == null: return
	t += dt; st += dt; _r += dt
	if idx < 0:
		if st < 12.0: return     # the level's own late builders
		for q in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _added(q)
		_next(); return
	if Game.player.global_position.distance_to(hold) > 3.0:      # fell, or was sent to a checkpoint
		Game.player.global_position = hold; Game.player.velocity = Vector3.ZERO; put_back += 1
	_hear(st > SETTLE)
	if st >= SETTLE + secs: _next()

func _hear(count: bool) -> void:
	var cam := get_viewport().get_camera_3d()
	var ear: Vector3 = cam.global_position if cam else Game.player.global_position
	if count: n += 1
	var per := {}
	for id in pls.keys():
		var p = pls[id].get_ref()
		if p == null: pls.erase(id); _seen.erase(id); _pos.erase(id); continue
		if not p.playing or p.stream == null: _seen.erase(id); continue
		var s: AudioStream = p.stream
		var pos: float = p.get_playback_position()
		var fresh: bool = _seen.get(id) != s or pos + 0.01 < float(_pos.get(id, 0.0))
		_seen[id] = s; _pos[id] = pos
		if not count: continue
		var b := top_bus(p.bus)
		var nm := _name(p, s)
		var looped: bool = s.get("loop") == true or (s is AudioStreamWAV and s.loop_mode != AudioStreamWAV.LOOP_DISABLED)
		var db: float = p.volume_db + _bus_db(p.bus) + float((rms.get(nm, [-22.0]) as Array)[0])
		if p is AudioStreamPlayer3D:
			var d: float = maxf(ear.distance_to(p.global_position), 0.1)
			var g := (p as AudioStreamPlayer3D).unit_size / d
			if p.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / p.max_distance)
			if g <= 0.0: continue
			if p.attenuation_model != AudioStreamPlayer3D.ATTENUATION_DISABLED: db += minf(linear_to_db(g), 0.0)
		if db < FLOOR: continue
		var e: Array = got.get_or_add(nm, [0.0, 0, 0, 0, b])
		var pw := pow(10.0, db / 10.0)
		e[0] += pw; e[1] += 1
		per[b] = float(per.get(b, 0.0)) + pw
		if fresh and not looped:
			e[2] += 1
			var l: Array = lastst.get(nm, [-9.0, 0])
			if st - float(l[0]) < 0.06 and l[1] != id: e[3] += 1
			lastst[nm] = [st, id]
	for b in per: busp[b] = float(busp.get(b, 0.0)) + per[b]
