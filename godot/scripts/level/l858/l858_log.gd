extends "res://scripts/level/roam496/roam496_probe.gd"
## l858 dev probe: who talks while Vesk strolls through every area after the boss. On a copy of a finished save (roam495's
## `--roam495-make`): `--auto-continue --no-cutscenes --save=<copy> --l858-walk=<seconds> [--l858-from=<0..6>] [--l858-areas=docks,terrace] [--seed=N]`, in real time (no
## --fixed-fps: the sound runs on the clock). He walks Ping's routes from spot to spot, stands a while, looks at people and shops.
## Rows: V     seconds, area, line, player, metres away, what the line's script says
##       OVER  two voices that can both be heard at once for more than 0.3 s
##       SAME  the same line again within 120 s
var AREAS := ["junkyard", "plaza", "docks", "terrace", "gardens", "mast_climb", "yard"]
var secs := 600.0
var first := 0
var area := ""
var _ps: Array = []
var _was := {}            # player id -> [stream path, position]
var _heard := {}          # line -> when
var _ov := {}
var _text := {}
var _stuck_n := 0
var _walked := 0.0
var _voiced := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--l858-walk="): secs = float(a.substr(12))
		if a.begins_with("--l858-areas="): AREAS = Array(a.substr(13).split(","))      # l978: only these
		if a.begins_with("--l858-from="): first = int(a.substr(12))
	process_physics_priority = -55
	for k in ["AudioStreamPlayer", "AudioStreamPlayer3D"]: _ps.append_array(get_tree().root.find_children("*", k, true, false))
	get_tree().node_added.connect(func(n: Node): if n is AudioStreamPlayer or n is AudioStreamPlayer3D: _ps.append(n))
	Snd.line_started.connect(func(id, sp, tx): _text[id] = "%s: %s" % [sp, tx])
	_walk.call_deferred()

func _row(s: String) -> void: print("[l858] ", s)

func _process(dt: float) -> void:
	if area == "" or not is_instance_valid(Game.player): return
	var ear := _pp()
	var on: Array = []
	for i in range(_ps.size() - 1, -1, -1):
		var p = _ps[i]
		if not is_instance_valid(p): _ps.remove_at(i); continue
		var id: int = p.get_instance_id()
		if not p.playing or p.stream == null or not p.stream.resource_path.contains("/audio/voice"): _was.erase(id); continue
		var line: String = p.stream.resource_path.get_file().get_basename()
		var d := (p as AudioStreamPlayer3D).global_position.distance_to(ear) if p is AudioStreamPlayer3D else 0.0
		var far: bool = p is AudioStreamPlayer3D and p.max_distance > 0.0 and d > p.max_distance * 0.7
		var at: float = p.get_playback_position()
		if not _was.has(id) or _was[id][0] != line or at < float(_was[id][1]) - 0.2:
			_row("V\t%.1f\t%s\t%s\t%s\t%.0f m%s\t%s" % [t, area, line, p.get_parent().name if p is AudioStreamPlayer3D else "cast", d, " far" if far else "", _text.get(line, "")])
			if not far:
				if _heard.has(line) and t - float(_heard[line]) < 120.0: _row("SAME\t%.1f\t%s\t%s\tafter %.0f s" % [t, area, line, t - float(_heard[line])])
				_heard[line] = t
		_was[id] = [line, at]
		if not far: on.append(line)
	if not on.is_empty(): _voiced += dt
	on.sort()
	var now := {}
	for i in on.size(): for j in range(i + 1, on.size()): now[on[i] + " + " + on[j]] = true
	for k in now: _ov[k] = float(_ov.get(k, 0.0)) + dt
	for k in _ov.keys():
		if now.has(k): continue
		if _ov[k] > 0.3: _row("OVER\t%.1f\t%s\t%s\t%.1f s" % [t, area, k, _ov[k]])
		_ov.erase(k)

func _walk() -> void:
	var ms := Time.get_ticks_msec()
	while R.inst == null or R.inst.pads.is_empty():
		await get_tree().physics_frame
		if Time.get_ticks_msec() - ms > 300000: _row("the level never came"); get_tree().quit(1); return
	P.inst.bake_now(); Game.combat.invuln = 9999.0
	var t0 := t; var k := first
	while t - t0 < secs:
		area = AREAS[k % AREAS.size()]; k += 1
		_row("AREA\t%.1f\t%s" % [t, area])
		var z: Dictionary = {}
		for q in Game.story.zones: if q.id == area: z = q
		var c: Vector2 = (z.rect as Rect2).get_center()
		var here := _spot(z.rect, float(z.get("y", 0.0)))
		await _go_on(here if here != Vector3.INF else Vector3(c.x, float(z.get("y", 0.0)), c.y))
		var e := t + 80.0
		while t < e and t - t0 < secs:
			var s := _spot(z.rect, float(z.get("y", 0.0)))
			if s != Vector3.INF: await _go_on(s)
			await _shop(z.rect)
			await _wait(randf_range(2.0, 9.0))
	_row("END\t%.0f s, %.0f s with a voice, put down by hand %d times" % [t - t0, _voiced, _stuck_n]); get_tree().quit()

## a floor spot of Ping's map in this area
func _spot(r: Rect2, y: float) -> Vector3:
	for i in 40:
		var q := r.position + r.size * Vector2(randf_range(0.05, 0.95), randf_range(0.05, 0.95))
		var n: int = P.inst.node_near(Vector3(q.x, y, q.y), 2, 3.0, 3.0)
		if n >= 0: return P.inst._pos(n)
	return Vector3.INF

## a kiosk within 12 m: walk up, open it, look for a moment, close it
func _shop(r: Rect2) -> void:
	var g: Node = Game.main.find_child("Gizmart", true, false)
	if g == null or not (g.get("kiosks") is Array) or randf() < 0.5: return
	for i in g.kiosks.size():
		var at = g.kiosks[i].spot.get("pos") if g.kiosks[i].get("spot") is Dictionary else null
		if at is Vector3 and at.distance_to(_pp()) < 14.0:
			_row("SHOP\t%.1f\t%d" % [t, i]); g._open(i); await get_tree().create_timer(4.0, true, false, true).timeout; g._close(); return

func _go_on(to: Vector3) -> void:
	var way := _way(_pp(), to); var i := 0; var jt := -1.0; var still := 0.0; var lp := _pp(); var e := t + 45.0
	while not way.is_empty() and t < e and _pp().distance_to(to) > 1.2:
		while i < way.size() - 1 and Vector2(way[i].p.x - _pp().x, way[i].p.z - _pp().z).length() < (1.4 if not way[i + 1].hop else 0.8): i += 1
		if not Game.player.get("riding"): _steer(way[i].p)
		if jt < 0.0 and way[i].hop and Game.player.get("grounded"): jt = 0.0
		still = still + 1.0 / 60.0 if _pp().distance_to(lp) < 0.02 else 0.0
		_walked += _pp().distance_to(lp); lp = _pp()
		if still > 0.4 and jt < 0.0: jt = 0.0
		if still > 3.0: break
		if jt >= 0.0:
			jt += 1.0 / Engine.physics_ticks_per_second; _jump(jt < 0.25 or jt > 0.42)
			if jt > 0.6 and Game.player.get("grounded"): jt = -1.0; _jump(false)
		await get_tree().physics_frame
	_rel()
	if _pp().distance_to(to) > 4.0: _stuck_n += 1; _row("PUT\t%.1f\t%s\tstuck at %s on the way to %s\t%s" % [t, area, _pp().snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1), "standing still" if still > 3.0 else ("no way" if way.is_empty() else "out of time")]); _go(to)   # f1113: where, not only how often
