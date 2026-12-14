extends Node
## windsnd365 logger (`--windsnd365-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --fixed-fps 60;
## add --no-windsnd365 for the before). Visits four kinds of spot in every story zone and logs, 10 times a second for
## one full gust band period (14 s), the visible gust at the listener (wind225.strength_at on the shaders' clock) against
## the wind you hear there (every playing wind sound, 2D and 3D, summed at the ear: volume, unit size, inverse distance, occl363 muffle-bus gain):
##   OPEN   the zone's centre (ground)
##   HIGH   the highest open floor in the zone at least 6 m over its ground (roofs, decks, the Mast, the viaduct)
##   ALLEY  the ground spot with the most walls round it (8 side rays) that still has open sky
##   UNDER  a ground spot under a roof (3 of audio_space's 5 cover rays)
## Per spot: mean wind level, swing (p90 - p10), correlation of the level with the visible gust (best within +-1.5 s,
## and the lag), where the moving gust sounds (swell, os_gust, Mast gusts) come from while a band is coming (+1 = from upwind), how many swaying things are
## within 15 m, process time, and the playing 3D voice count. `--windsnd365-only=zone,zone` limits zones;
## `--windsnd365-test` passes when OPEN+HIGH spots follow the gust (median r >= 0.5), HIGH is louder than OPEN and
## ALLEY/UNDER quieter, quiet spots (walls on half the sides or more, or a roof) with nothing moving sit 6 dB or more under OPEN (the bed: wind_loop + swell +
## route wind; placed emitters such as a cable tower next to an alley are real sources and only reported), and the swell comes from upwind.
const FL := preload("res://scripts/level/flake265/flake265.gd")
const W := preload("res://scripts/level/windsnd365/windsnd365.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const NAMES := ["wind_loop", "amb_route_wind", "s50_cable_wind", "mast_flag_loop", "mast_wind_gust", "mk_wind_canvas",
	"os_flagsnap", "os_gust", "os_leaves", "s83_kite_flap", "s50_foliage_rustle"]
const SECS := 14.0
const SETTLE := 2.0

var out := ""
var only: PackedStringArray = []
var rows: Array = []
var res: Array = []           # per spot dicts
var proc: Array = []
var voices: Array = []
var aspace: Node
var movers: Array = []        # [pos, kind]
var _now := {}
const BED := ["wind_loop(bed)", "w365:Swell", "amb_route_wind(route)"]   # the wind that is everywhere (not a placed emitter)
var _src := {}                # wind sound -> summed power over a spot's samples

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--windsnd365-probe="): out = a.substr(19)
		if a.begins_with("--windsnd365-only="): only = a.substr(18).split(",")
	_run.call_deferred()

func _run() -> void:
	while Engine.get_physics_frames() < 16 * Engine.physics_ticks_per_second:
		if not await FL.frame(self, true): return
	var L = Game.level
	var pl: Node3D = Game.player
	for n in get_tree().root.find_children("*", "Node", true, false):
		var sc = n.get_script()
		if sc and String(sc.resource_path).ends_with("audio_space.gd"): aspace = n; break
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		var k: String = W._kind(gi)
		if k != "": movers.append([(gi as GeometryInstance3D).global_transform * (gi as GeometryInstance3D).get_aabb().get_center(), k])
	print("[windsnd365] probe: %d swaying meshes, pass %s" % [movers.size(), "ON" if W.inst != null else "OFF"])
	pl.process_mode = Node.PROCESS_MODE_DISABLED
	for z in L.zones:
		if not only.is_empty() and not only.has(String(z.id)): continue
		var r: Rect2 = z.rect
		var y0 := float(z.get("y", 0.0))
		var c := r.get_center()
		var spots := {"OPEN": _floor(Vector3(c.x, y0 + 4.0, c.y), y0 - 3.0)}
		spots["HIGH"] = _high(r, y0)
		spots["ALLEY"] = _alley(r, y0)
		spots["UNDER"] = _roofed(r, y0)
		for kind in ["OPEN", "HIGH", "ALLEY", "UNDER"]:
			var at: Vector3 = spots[kind]
			if at == Vector3.INF: continue
			pl.global_position = at + Vector3(0, 1.1, 0)
			if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
			if not await _measure("%s_%s" % [z.id, kind.to_lower()], kind, pl): return
	_report()
	get_tree().quit(0)

func _measure(spot: String, kind: String, pl: Node3D) -> bool:
	var f := 0
	while f < int(SETTLE * 60.0):
		if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
		if not await FL.frame(self): return false
		f += 1
	_src = {}
	var bl: Array = []
	var gs: Array = []; var lv: Array = []; var dirs: Array = []; var offs: Array = []
	var n := int(SECS * 10.0)
	var cover: float = float(Snd.director.cover) if Snd.director else -1.0
	for i in n:
		for k in 6:
			if not await FL.frame(self): return false
			proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		var cam := get_viewport().get_camera_3d()
		var ear := cam.global_position
		var m := _level(ear)
		gs.append(W.gust01(ear)); lv.append(m[0]); dirs.append(m[1]); offs.append(W.crest_offset(ear))
		voices.append(m[2]); bl.append(m[3])
	var st := _stats(lv)
	var best := [-2.0, 0]
	for lag in range(-15, 16):
		var rr := _corr(gs, lv, lag)
		if rr > best[0]: best = [rr, lag]
	var up := 0.0; var upn := 0
	for i in n:
		if offs[i] > -25.0 and offs[i] < -3.0 and dirs[i] != null: up += float(dirs[i]); upn += 1
	var open := _open(pl.global_position)
	var near := 0
	for mv in movers: if (mv[0] as Vector3).distance_to(pl.global_position) < 15.0: near += 1
	var d := {spot = spot, kind = kind, y = pl.global_position.y, mean = st[0], bed = _stats(bl)[0], swing = st[2] - st[1], r = best[0], lag = best[1] / 10.0,
		up = (up / upn) if upn > 0 else 0.0, upn = upn, open = open, cover = cover, near = near}
	var top: Array = _src.keys()
	top.sort_custom(func(a, b): return _src[a] > _src[b])
	var tops: PackedStringArray = []
	for i in mini(3, top.size()): tops.append("%s %.0f" % [top[i], linear_to_db(_src[top[i]] / n)])
	d.top = ", ".join(tops)
	res.append(d)
	rows.append("SPOT %-22s %-5s y %5.1f  wind %6.1f dB (bed %6.1f)  swing %4.1f  r %5.2f lag %+4.1fs  from-upwind %+.2f (%d)  open %.2f cover %.2f  swaying %d  | %s" % [
		spot, kind, d.y, d.mean, d.bed, d.swing, d.r, d.lag, d.up, upn, open, cover, near, d.top])
	print(rows[-1])
	return true

## [total wind dB at the ear, power-weighted cos of the 3D wind's direction with upwind (null: none), 3D voices playing]
func _level(ear: Vector3) -> Array:
	var pw := 0.0; var dsum := 0.0; var dw := 0.0; var nv := 0
	var upw := -W.down3()
	for a in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		var p := a as AudioStreamPlayer
		if not p.playing or p.stream == null: continue
		var wn := _wname(p)
		if wn == "": continue
		pw += db_to_linear(p.volume_db); _src[wn] = float(_src.get(wn, 0.0)) + db_to_linear(p.volume_db); _now[wn] = float(_now.get(wn, 0.0)) + db_to_linear(p.volume_db)
	for a in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false):
		var p := a as AudioStreamPlayer3D
		if not p.playing: continue
		nv += 1
		if p.stream == null: continue
		var wn := _wname(p)
		if wn == "": continue
		var dist := ear.distance_to(p.global_position)
		if p.max_distance > 0.0 and dist > p.max_distance: continue
		var bus := String(p.bus)
		var est := p.volume_db - (2.5 if bus.ends_with("363L") else (7.0 if bus.ends_with("363H") else 0.0)) - 20.0 * log(maxf(dist, p.unit_size) / p.unit_size) / log(10.0)
		var lin := db_to_linear(est)
		pw += lin; _src[wn] = float(_src.get(wn, 0.0)) + lin; _now[wn] = float(_now.get(wn, 0.0)) + lin
		var v := p.global_position - ear; v.y = 0.0
		if v.length() > 1.0 and (wn.begins_with("w365:Swell") or wn.begins_with("os_gust") or wn.begins_with("mast_wind_gust")): dsum += lin * v.normalized().dot(upw); dw += lin
	var bw := 0.0
	for k in BED: bw += float(_now.get(k, 0.0))
	_now = {}
	return [linear_to_db(maxf(pw, 1e-6)), (dsum / dw) if dw > 1e-6 else null, nv, linear_to_db(maxf(bw, 1e-6))]

func _is_wind(p: Node) -> bool:
	return _wname(p) != ""

func _wname(p: Node) -> String:
	var nm := ""
	if p.has_meta("n"): nm = String(p.get_meta("n"))
	elif p.has_meta("bed"): nm = String((p.get_meta("bed").s as Array)[0])
	if nm == "":
		var s: AudioStream = p.stream
		nm = s.resource_path.get_file().get_basename()
		if nm == "":
			if W.inst and p.get_parent() == W.inst: return "w365:" + String(p.name)
			if Snd.loops.get("wind_loop") == p: return "wind_loop(bed)"
			if aspace and aspace.beds.get("amb_route_wind") == p: return "amb_route_wind(route)"
			for k in Snd._loop_streams: if Snd._loop_streams[k] is AudioStream and Snd._loop_streams[k] == s: nm = k
			var par := p.get_parent()
			if nm == "" and par and "streams" in par and par.streams is Dictionary:
				for k in par.streams: if par.streams[k] is AudioStream and par.streams[k] == s: nm = String(k).trim_suffix("_loop")
	for w in NAMES: if nm.begins_with(w): return nm
	return ""

func _stats(a: Array) -> Array:
	var b := a.duplicate(); b.sort()
	var s := 0.0
	for x in a: s += float(x)
	return [s / maxf(1.0, a.size()), b[int(b.size() * 0.1)], b[int(b.size() * 0.9)]]

func _corr(x: Array, y: Array, lag: int) -> float:
	var xs: Array = []; var ys: Array = []
	for i in x.size():
		var j := i + lag
		if j < 0 or j >= y.size(): continue
		xs.append(x[i]); ys.append(y[j])
	var n := xs.size()
	if n < 10: return 0.0
	var mx := 0.0; var my := 0.0
	for i in n: mx += xs[i]; my += ys[i]
	mx /= n; my /= n
	var sxy := 0.0; var sxx := 0.0; var syy := 0.0
	for i in n:
		sxy += (xs[i] - mx) * (ys[i] - my); sxx += (xs[i] - mx) ** 2; syy += (ys[i] - my) ** 2
	if sxx < 1e-9 or syy < 1e-6: return 0.0
	return sxy / sqrt(sxx * syy)

func _space() -> PhysicsDirectSpaceState3D:
	return Game.player.get_world_3d().direct_space_state

func _floor(from: Vector3, to_y: float) -> Vector3:
	var h := _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, Vector3(from.x, to_y, from.z), 1))
	return h.position if not h.is_empty() else Vector3.INF

func _sky(f: Vector3) -> bool:
	var h := _space().intersect_ray(PhysicsRayQueryParameters3D.create(f + Vector3(0, 2.5, 0), f + Vector3(0, 30.0, 0), 1))
	return h.is_empty()

func _open(p: Vector3) -> float:
	var miss := 0
	for i in 8:
		var a := float(i) * TAU / 8.0
		var from := p + Vector3(0, 1.6, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0, sin(a)) * W.SIDE, 1)
		if Game.player is CollisionObject3D: q.exclude = [(Game.player as CollisionObject3D).get_rid()]
		if _space().intersect_ray(q).is_empty(): miss += 1
	return miss / 8.0

func _high(r: Rect2, y0: float) -> Vector3:
	var best := Vector3.INF
	var x := r.position.x + 3.0
	while x < r.end.x:
		var z := r.position.y + 3.0
		while z < r.end.y:
			var f := _floor(Vector3(x, y0 + 45.0, z), y0 + 5.0)
			if f != Vector3.INF and f.y >= y0 + 6.0 and (best == Vector3.INF or f.y > best.y) and _room(f): best = f
			z += 6.0
		x += 6.0
	return best

func _room(f: Vector3) -> bool:
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(f + Vector3(0, 0.3, 0), f + Vector3(0, 2.4, 0), 1)).is_empty()

func _alley(r: Rect2, y0: float) -> Vector3:
	var best := Vector3.INF; var bo := 0.6
	var x := r.position.x + 3.0
	while x < r.end.x:
		var z := r.position.y + 3.0
		while z < r.end.y:
			var f := _floor(Vector3(x, y0 + 4.0, z), y0 - 3.0)
			if f != Vector3.INF and _room(f) and _sky(f):
				var o := _open(f)
				if o < bo: bo = o; best = f
			z += 6.0
		x += 6.0
	return best

## the first floor point (6 m grid) in the zone with a roof 2.5-9 m over it on at least 3 of audio_space's 5 cover rays
func _roofed(r: Rect2, y0: float) -> Vector3:
	var x := r.position.x + 3.0
	while x < r.end.x:
		var z := r.position.y + 3.0
		while z < r.end.y:
			var f := _floor(Vector3(x, y0 + 4.0, z), y0 - 3.0)
			if f != Vector3.INF:
				var hits := 0
				for rv in [Vector3(0, 1, 0), Vector3(0.45, 1, 0), Vector3(-0.45, 1, 0), Vector3(0, 1, 0.45), Vector3(0, 1, -0.45)]:
					var from := f + Vector3(0, 3.1, 0)
					var h := _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (rv as Vector3).normalized() * 9.0, 1))
					if not h.is_empty() and (h.normal as Vector3).y < -0.3: hits += 1
				if hits >= 3 and _room(f): return f
			z += 6.0
		x += 6.0
	return Vector3.INF

func _med(a: Array) -> float:
	if a.is_empty(): return 0.0
	var b := a.duplicate(); b.sort()
	return float(b[b.size() / 2])

func _report() -> void:
	var by := {}
	for d in res: (by.get_or_add(d.kind, []) as Array).append(d)
	var lines: PackedStringArray = []
	var meds := {}
	for k in ["OPEN", "HIGH", "ALLEY", "UNDER"]:
		var a: Array = by.get(k, [])
		var m := []; var rr := []; var sw := []; var up := []; var bb := []
		for d in a:
			m.append(d.mean); bb.append(d.bed); rr.append(d.r); sw.append(d.swing)
			if d.upn > 0: up.append(d.up)
		meds[k] = {mean = _med(m), bed = _med(bb), r = _med(rr), swing = _med(sw), up = _med(up), n = a.size()}
		lines.append("CLASS %-5s spots %2d  wind %6.1f dB (bed %6.1f)  swing %4.1f dB  r %5.2f  from-upwind %+.2f" % [k, a.size(), meds[k].mean, meds[k].bed, meds[k].swing, meds[k].r, meds[k].up])
	# quiet spots: walled or roofed, nothing swaying within 15 m
	var q := []; var qt := []
	for d in res: if d.near == 0 and ((d.kind == "ALLEY" and d.open <= 0.5) or d.kind == "UNDER" or d.cover >= 0.6): q.append(d.bed); qt.append(d.mean)
	var qm := _med(q)
	lines.append("QUIET (walls on half the sides or a roof, nothing swaying near) spots %d  bed wind %6.1f dB (%+.1f vs OPEN bed), all wind %6.1f dB (%+.1f vs OPEN)" % [
		q.size(), qm, qm - float(meds.OPEN.bed), _med(qt), _med(qt) - float(meds.OPEN.mean)])
	var s := 0.0
	for x in proc: s += float(x)
	var vs := 0.0; var vmax := 0
	for v in voices: vs += v; vmax = maxi(vmax, v)
	var own := ""
	if W.inst != null and is_instance_valid(W.inst) and W.inst.frames > 0:
		own = " | windsnd365 own %.3f ms/frame, swaying spots %d, gusts timed %d, rustles %d, cloth assigns %d, fixed loops %d" % [
			W.inst.cost_us / 1000.0 / W.inst.frames, W.inst.recs.size(), W.inst.stats.fires, W.inst.stats.rustles, W.inst.stats.assigns, W.inst.fixed.size()]
	lines.append("[windsnd365] SUMMARY %s | spots %d | process %.2f ms/frame | 3D voices playing mean %.1f max %d%s" % [
		"ON" if W.inst != null else "OFF", res.size(), s / maxf(1.0, proc.size()), vs / maxf(1.0, voices.size()), vmax, own])
	for l in lines: print(l)
	if OS.get_cmdline_user_args().has("--windsnd365-test"):
		var bad: PackedStringArray = []
		var follow := []
		for d in res: if d.kind == "OPEN" or d.kind == "HIGH": follow.append(d.r)
		if _med(follow) < 0.5: bad.append("open/high r %.2f" % _med(follow))
		if meds.HIGH.n > 0 and meds.HIGH.bed <= meds.OPEN.bed: bad.append("high not louder")
		if meds.ALLEY.n > 0 and meds.ALLEY.bed >= meds.OPEN.bed: bad.append("alley not quieter")
		if meds.UNDER.n > 0 and meds.UNDER.bed >= meds.OPEN.bed: bad.append("under not quieter")
		if q.size() > 0 and qm > float(meds.OPEN.bed) - 6.0: bad.append("quiet spots' bed only %.1f dB under" % (float(meds.OPEN.bed) - qm))
		if float(meds.OPEN.up) < 0.2: bad.append("swell not from upwind (%.2f)" % meds.OPEN.up)
		lines.append("[windsnd365] TEST %s %s" % ["PASS" if bad.is_empty() else "FAIL", ", ".join(bad)])
		print(lines[-1])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			for r in rows: f.store_line(r)
			for l in lines: f.store_line(l)
