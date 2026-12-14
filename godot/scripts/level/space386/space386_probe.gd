extends Node
## space386 probe: `--space386-probe=<dir>` (with --no-title --no-cutscenes --no-bots --no-capture; add --no-space386
## for the before run). One Godot run, about 10 minutes.
##   1. survey   a 5 m grid over the level; every floor with 2 m of headroom (decks, the ground under them, lift cars,
##               bays) is a spot. Its true space comes from all 32 side rays, audio_space's 5 roof rays and the ceiling
##               at once (space386.classify), labelled with the island and the roof's node.
##   2. dwell    up to ~150 spread spots (every space), Vesk stands there 2.2 s; the probe reads what the mix does:
##               World reverb (room, damping, predelay, wet), the near bus for Vesk's own sounds, the Amb low-pass
##               (muffled beds), the wind bed level, boom368's space and the runtime space.
##   3. doorways up to 30 walks at run speed from a covered spot to a nearby spot of another space: the largest change
##               of wet / room in any 0.1 s, and the time to settle.
## Writes <dir>/probe.log (SPOT / TRANS / SUM lines) and quits.
const S := preload("res://scripts/level/space386/space386.gd")
const AS := preload("res://scripts/systems/audio_space.gd")
const B368 := preload("res://scripts/level/boom368/boom368.gd")
const STEP := 3.0
const DWELL := 2.2
const CAP := {"open": 30, "alley": 30, "under": 40, "hall": 30, "tight": 30}
const SPREAD := 9.0
const RUN := 6.5

var dir := ""
var f: FileAccess
var st := 0.0
var phase := "wait"
var cols: Array = []
var ci := 0
var cand: Array = []
var spots: Array = []
var si := -1
var rd: Array = []
var trans: Array = []
var ti := -1
var tr_t := 0.0
var tr: Dictionary = {}
var t0 := 0
var n_box := 0
var n_tight_fit := 0
var proc_sum := 0.0
var proc_n := 0
var capsule := CapsuleShape3D.new()
var only := PackedInt32Array()

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--space386-probe"): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 600
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--space386-probe="): dir = a.substr(17)
		if a.begins_with("--space386-only="): for x in a.substr(16).split(","): only.append(int(x))
	if dir == "": dir = "user://space386"
	DirAccess.make_dir_recursive_absolute(dir)
	f = FileAccess.open(dir.path_join("probe.log"), FileAccess.WRITE)
	t0 = Time.get_ticks_msec()

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _process(dt: float) -> void:
	if Game.level == null or Game.player == null or not is_instance_valid(Game.player): return
	st += dt
	match phase:
		"wait":
			if st < 12.0: return
			_w("RUN space386=%s" % ["on" if S.ON else "off"])
			_voice_check()
			_grid(); phase = "survey"
		"survey":
			_survey(300)
			if ci >= cols.size():
				_pick(); phase = "dwell"; _next_spot()
		"dwell":
			_hold()
			proc_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1e6; proc_n += 1
			if st >= DWELL - 0.5: rd.append(_read())
			if st >= DWELL: _spot_done(); _next_spot()
		"trans":
			_trans(dt)

# ------------------------------------------------------------------ survey
func _grid() -> void:
	var isl: Dictionary = Game.level.get("islands") if Game.level.get("islands") != null else {}
	var bb := Rect2()
	var first := true
	for k in isl:
		var r: Rect2 = isl[k]
		bb = r if first else bb.merge(r); first = false
	bb = bb.grow(12.0)
	var x := bb.position.x
	while x <= bb.end.x:
		var z := bb.position.y
		while z <= bb.end.y: cols.append(Vector2(x, z)); z += STEP
		x += STEP
	_w("GRID %d columns  box %s" % [cols.size(), bb])

func _survey(n: int) -> void:
	var ss: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if Game.player is CollisionObject3D: ex.append((Game.player as CollisionObject3D).get_rid())
	for k in n:
		if ci >= cols.size(): return
		var c: Vector2 = cols[ci]; ci += 1
		var y := 90.0
		for layer in 6:
			var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, y, c.y), Vector3(c.x, -30.0, c.y), 1, ex)
			var h := ss.intersect_ray(q)
			if h.is_empty(): break
			var p: Vector3 = h.position
			y = p.y - 0.25
			if (h.normal as Vector3).y < 0.7: continue
			var up := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.15, 0), p + Vector3(0, 2.1, 0), 1, ex)
			if not ss.intersect_ray(up).is_empty(): continue
			var tv := _truth(ss, p, ex)
			if tv.is_empty(): continue
			cand.append(tv)

func _truth(ss: PhysicsDirectSpaceState3D, p: Vector3, ex: Array[RID]) -> Dictionary:
	var a1: Array = []; var a4: Array = []
	for i in 32:
		var a := float(i % 16) * TAU / 16.0
		var from := p + Vector3(0, 1.2 if i < 16 else 4.0, 0)
		var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0, sin(a)) * S.RAY_L, 1, ex))
		var d := S.RAY_L if h.is_empty() else from.distance_to(h.position)
		if i < 16: a1.append(d)
		else: a4.append(d)
	if a1.min() < 0.45: return {}   # inside or against a wall
	if _blocked(ss, p, ex): n_tight_fit += 1; return {}   # Vesk's capsule does not fit there (physics pushes him out)
	var hits := 0
	var roof := "-"
	var from2 := p + Vector3(0, 1.9, 0)
	for r in AS.COVER_RAYS:
		var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(from2, from2 + (r as Vector3).normalized() * AS.COVER_H, 1, ex))
		if not h.is_empty() and (h.normal as Vector3).y < -0.3:
			hits += 1
			if roof == "-": roof = _name(h.collider)
	var cover := clampf((hits - 1) / 3.0, 0.0, 1.0)
	var f2 := p + Vector3(0, 1.0, 0)
	var hu := ss.intersect_ray(PhysicsRayQueryParameters3D.create(f2, f2 + Vector3.UP * S.RAY_L, 1, ex))
	var top := S.RAY_L if hu.is_empty() else f2.distance_to(hu.position) + 1.0
	var sealed := true
	for d in a1: if d >= S.RAY_L - 0.01: sealed = false
	if sealed and cover >= 0.5 and a1.max() < 12.0 and a4.max() < 12.0: n_box += 1; return {}   # inside a closed box (a building's shell): not a place Vesk goes
	return {p = p, cls = S.classify(a1, a4, cover, top), cover = cover, top = top, a1 = a1, a4 = a4, roof = roof,
		isl = _island(p), sealed = sealed and cover >= 0.5}

func _blocked(ss: PhysicsDirectSpaceState3D, p: Vector3, ex: Array[RID]) -> bool:
	capsule.radius = 0.42; capsule.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule; q.collision_mask = 1; q.exclude = ex
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	return not ss.intersect_shape(q, 1).is_empty()

func _name(o: Object) -> String:
	var n := o as Node
	var out := ""
	for k in 4:
		if n == null: break
		var s := String(n.name)
		if not s.begins_with("@") and not s.begins_with("StaticBody") and not s.begins_with("CollisionShape") and s != "Main":
			out = s if out == "" else out + "<" + s
			if out.count("<") >= 1: break
		n = n.get_parent()
	return out if out != "" else "-"

func _island(p: Vector3) -> String:
	var isl: Dictionary = Game.level.get("islands") if Game.level.get("islands") != null else {}
	var hts: Dictionary = Game.level.get("heights") if Game.level.get("heights") != null else {}
	var best := "-"; var bd := 1e9
	for k in isl:
		var r: Rect2 = isl[k]
		var d := 0.0 if r.has_point(Vector2(p.x, p.z)) else r.get_center().distance_to(Vector2(p.x, p.z)) * 3.0
		d += absf(float(hts.get(k, 0.0)) - p.y)
		if d < bd: bd = d; best = String(k)
	return best

func _pick() -> void:
	var by := {}
	for c in cand:
		var k: String = c.cls
		if not by.has(k): by[k] = []
		by[k].append(c)
	var tot := ""
	for k in by: tot += " %s %d" % [k, by[k].size()]
	_w("SURVEY %d floors:%s  (closed boxes skipped %d, too tight for Vesk %d)" % [cand.size(), tot, n_box, n_tight_fit])
	for k in ["tight", "hall", "under", "alley", "open"]:
		var n := 0
		var lst: Array = by.get(k, [])
		# deterministic spread: walk in grid order, keep the ones at least SPREAD from a kept one of the same space
		var step := maxi(1, int(lst.size() / float(CAP[k] * 3)))
		for i in range(0, lst.size(), 1 if k != "open" else step):
			var c: Dictionary = lst[i]
			var ok := true
			for s in spots: if s.cls == k and (s.p as Vector3).distance_to(c.p) < SPREAD: ok = false; break
			if ok: spots.append(c); n += 1
			if n >= CAP[k]: break
	_w("PICK %d spots" % spots.size())

# ------------------------------------------------------------------ dwell
func _hold() -> void:
	var pl: Node3D = Game.player
	var s: Dictionary = spots[si] if phase == "dwell" else {}
	if not s.is_empty(): pl.global_position = s.p + Vector3(0, 0.08, 0)
	if "velocity" in pl: pl.velocity = Vector3.ZERO

func _next_spot() -> void:
	si += 1; st = 0.0; rd.clear()
	while not only.is_empty() and si < spots.size() and not only.has(si): si += 1
	if si >= spots.size() and not only.is_empty(): _sum(); return
	if si >= spots.size():
		_plan_trans(); phase = "trans"; _next_trans(); return
	_hold()
	if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(Game.player)

func _read() -> Dictionary:
	var rv := Snd.bus_fx("World", "AudioEffectReverb") as AudioEffectReverb
	var lp := Snd.bus_fx("Amb", "AudioEffectLowPassFilter") as AudioEffectLowPassFilter
	var nw := 0.0
	var ni := AudioServer.get_bus_index("Near386")
	if ni >= 0 and AudioServer.is_bus_effect_enabled(ni, 0): nw = (AudioServer.get_bus_effect(ni, 0) as AudioEffectReverb).wet
	var bs := "-"
	if B368.inst != null and is_instance_valid(B368.inst): bs = String(B368.inst._space())
	return {room = rv.room_size if rv else -1.0, damp = rv.damping if rv else -1.0, pre = rv.predelay_msec if rv else -1.0,
		wet = rv.wet if rv else -1.0, nw = nw, lp = lp.cutoff_hz if lp else -1.0,
		wind = float(Snd.loop_extra.get("wind_loop", 0.0)), boom = bs,
		rt = String(S.inst.space) if S.inst != null and is_instance_valid(S.inst) else "-",
		cover = float(Snd.director.get("cover")) if Snd.director else -1.0,
		pd = Game.player.global_position.distance_to(spots[si].p) if phase == "dwell" and si < spots.size() else 0.0}

func _spot_done() -> void:
	var s: Dictionary = spots[si]
	if rd.is_empty(): return
	var m := {}
	for k in ["room", "damp", "pre", "wet", "nw", "lp", "wind", "cover", "pd"]:
		var a := 0.0
		for r in rd: a += float(r[k])
		m[k] = a / rd.size()
	var last: Dictionary = rd[rd.size() - 1]
	s.read = m; s.boom = last.boom; s.rt = last.rt
	var ex: Array[RID] = []
	if Game.player is CollisionObject3D: ex.append((Game.player as CollisionObject3D).get_rid())
	var now := _truth(Game.player.get_world_3d().direct_space_state, s.p, ex)
	s.now = String(now.get("cls", "box")) + "/" + String(now.get("roof", "-"))
	if not only.is_empty():
		var pl: Node3D = Game.player
		_w("DBG pl %s p %s rid %s" % [pl.global_position, s.p, (pl as CollisionObject3D).get_rid() if pl is CollisionObject3D else "-"])
		if S.inst: _w("DBG rt pos %s h1 %s h4 %s ceil %.1f cover %.2f" % [S.inst.last_pos, str(S.inst.h1), str(S.inst.h4), S.inst.ceil_h, S.inst._cover()])
		_w("DBG tr a1 %s a4 %s top %.1f cover %.2f" % [str(now.get("a1")), str(now.get("a4")), float(now.get("top", 0)), float(now.get("cover", 0))])
		var from2 := pl.global_position + Vector3(0, 1.9, 0)
		var h := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from2, from2 + Vector3.UP * 9.0, 1, ex))
		_w("DBG up from player: %s" % [str(h.get("collider")) + " " + str(h.get("normal")) + " " + str(h.get("position")) if not h.is_empty() else "none"])
	var p: Vector3 = s.p
	_w("SPOT %3d %-5s rt %-5s boom %-5s  room %.2f damp %.2f pre %4.1f wet %.3f near %.3f  lp %5.0f wind %5.1f cover %.2f drift %.1f  | truth cover %.2f top %4.1f side1 %4.1f/%2d<6 sealed %s  %-10s %.1f %.1f %.1f  roof %s  now %s" % [
		si, s.cls, s.rt, s.boom, m.room, m.damp, m.pre, m.wet, m.nw, m.lp, m.wind, m.cover, m.pd, s.cover, s.top,
		_median(s.a1), _count(s.a1, 6.0), s.sealed, s.isl, p.x, p.y, p.z, s.roof, s.now])

func _median(a: Array) -> float:
	var b := a.duplicate(); b.sort(); return b[b.size() / 2]

func _count(a: Array, lim: float) -> int:
	var n := 0
	for d in a: if d < lim: n += 1
	return n

# ------------------------------------------------------------------ doorways
func _plan_trans() -> void:
	var ss: PhysicsDirectSpaceState3D = Game.player.get_world_3d().direct_space_state
	var used := {}
	for a in spots:
		if a.cls == "open" or trans.size() >= 30: continue
		var best = null; var bd := 1e9
		for b in cand:
			if b.cls == a.cls: continue
			var d := (a.p as Vector3).distance_to(b.p)
			if d < 6.0 or d > 16.0 or absf((a.p as Vector3).y - (b.p as Vector3).y) > 0.5: continue
			var q := PhysicsRayQueryParameters3D.create(a.p + Vector3(0, 1.2, 0), b.p + Vector3(0, 1.2, 0), 1)
			if not ss.intersect_ray(q).is_empty(): continue
			if d < bd: bd = d; best = b
		if best != null and not used.has(best.p):
			used[best.p] = true
			trans.append({a = a, b = best})
	_w("DOORWAYS %d" % trans.size())

func _next_trans() -> void:
	ti += 1; tr_t = 0.0
	if ti >= trans.size(): _sum(); return
	tr = trans[ti]
	tr.samples = []
	Game.player.global_position = tr.a.p + Vector3(0, 0.08, 0)

func _trans(dt: float) -> void:
	var pl: Node3D = Game.player
	tr_t += dt
	var a: Vector3 = tr.a.p; var b: Vector3 = tr.b.p
	var walk := a.distance_to(b) / RUN
	var u := clampf((tr_t - 2.2) / walk, 0.0, 1.0)
	pl.global_position = a.lerp(b, u) + Vector3(0, 0.08, 0)
	if "velocity" in pl: pl.velocity = Vector3.ZERO
	if tr_t >= 2.0:
		var r := _read(); r.t = tr_t
		tr.samples.append(r)
	if tr_t >= 2.2 + walk + 2.5:
		_trans_done(walk); _next_trans()

func _trans_done(walk: float) -> void:
	var sm: Array = tr.samples
	var jw := 0.0; var jr := 0.0; var jn := 0.0; var jl := 0.0
	for i in sm.size():
		for j in range(i + 1, sm.size()):
			if float(sm[j].t) - float(sm[i].t) > 0.1: break
			jw = maxf(jw, absf(float(sm[j].wet) - float(sm[i].wet)))
			jr = maxf(jr, absf(float(sm[j].room) - float(sm[i].room)))
			jn = maxf(jn, absf(float(sm[j].nw) - float(sm[i].nw)))
			jl = maxf(jl, absf(log(maxf(float(sm[j].lp), 1.0)) - log(maxf(float(sm[i].lp), 1.0))) / log(2.0))
	var w0: float = sm[0].wet if not sm.is_empty() else 0.0
	var w1: float = sm[sm.size() - 1].wet if not sm.is_empty() else 0.0
	var settle := 0.0
	for i in range(sm.size() - 1, -1, -1):
		if absf(float(sm[i].wet) - w1) > 0.01: settle = float(sm[i].t) - (2.2 + walk); break
	_w("TRANS %2d %-5s -> %-5s %4.1f m  wet %.3f -> %.3f  max step/0.1s wet %.3f room %.3f near %.3f lp %.2f oct  settle %+.2f s  %s -> %s" % [
		ti, tr.a.cls, tr.b.cls, (tr.a.p as Vector3).distance_to(tr.b.p), w0, w1, jw, jr, jn, jl, settle, tr.a.isl, tr.b.isl])
	tr.res = {jw = jw, jr = jr, jn = jn, jl = jl}

# ------------------------------------------------------------------ summary
func _voice_check() -> void:
	var vi := AudioServer.get_bus_index("Voice")
	var fx := []
	for k in AudioServer.get_bus_effect_count(vi): fx.append(AudioServer.get_bus_effect(vi, k).get_class())
	_w("VOICE bus %s -> %s  fx %s" % [vi, AudioServer.get_bus_send(vi), ",".join(fx)])

func _sum() -> void:
	var by := {}
	var agree := 0; var nread := 0
	for s in spots:
		if not s.has("read"): continue
		nread += 1
		if s.rt == s.cls: agree += 1
		if not by.has(s.cls): by[s.cls] = []
		by[s.cls].append(s)
	_w("SUM spots %d  runtime space = truth %d (%.0f%%)" % [nread, agree, 100.0 * agree / maxf(1.0, nread)])
	for k in ["open", "alley", "under", "hall", "tight"]:
		var lst: Array = by.get(k, [])
		if lst.is_empty(): continue
		var m := {}
		for c in ["room", "damp", "pre", "wet", "nw", "lp", "wind", "cover"]:
			var a := 0.0
			for s in lst: a += float(s.read[c])
			m[c] = a / lst.size()
		var bc := {}
		for s in lst: bc[s.boom] = int(bc.get(s.boom, 0)) + 1
		_w("SUM %-5s n %3d  room %.2f damp %.2f pre %4.1f wet %.3f near %.3f  lp %5.0f wind %5.1f cover %.2f  boom %s" % [
			k, lst.size(), m.room, m.damp, m.pre, m.wet, m.nw, m.lp, m.wind, m.cover, bc])
	var jw := 0.0; var jr := 0.0; var jn := 0.0
	for t in trans:
		if t.has("res"): jw = maxf(jw, t.res.jw); jr = maxf(jr, t.res.jr); jn = maxf(jn, t.res.jn)
	_w("SUM doorways %d  worst step per 0.1 s: wet %.3f room %.3f near %.3f" % [trans.size(), jw, jr, jn])
	if S.inst != null and is_instance_valid(S.inst):
		_w("SUM cost %.1f us/frame over %d frames" % [S.inst.us_sum / maxf(1.0, S.inst.frames), S.inst.frames])
	_w("SUM frame process time during dwells %.0f us (%d frames)" % [proc_sum / maxf(1.0, proc_n), proc_n])
	_w("SUM wall %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("[space386] probe done")
	get_tree().quit(0)
