extends Node
## hurt495 logger (`--hurt495-log=<tsv>`): one row per hit Vesk takes, one per low-hull spell and one per knockout, in any run.
##   hit  t, zone, src (who called combat.hurt_player), lost (cells), hull, tier the code gave it, dist / height of the source (for a shot: where it was fired from),
##        seen (source in the picture), err (worst angle between the HUD arrow as drawn and the true flat bearing, deg), arrows
##        (most on screen at once) and stack (arrows within 25 deg of each other), vig (red edge peak), vig_s (s above 0.1), shake
##        (peak camera trauma), snd (hurt sound dB at 0.05 s), layer (extra hit sounds), gap (s since the last hit), scene (locked)
##   low  hull it sat at, length, how it ended, red edge range, heartbeat dB / pitch
##   ko   real s to black, slow-mo held (share of the fade's frames at 0.3), music low-pass at black, sounds started, fov change
## `--hurt495-drive` (hurt495_drive.gd) makes a fixed set of hits, low spells and knockouts; story and enemy-test runs give real ones.
const H := preload("res://scripts/level/hurt495/hurt495.gd")
var f: FileAccess
var t := 0.0
var _pend: Array = []
var _from = null
var _last := -9.0
var _taken := 0
var _low = null
var _ko = null

func _ready() -> void:
	process_priority = 400
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hurt495-log="): f = FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
	if f == null: set_process(false); return
	_row(["kind", "t", "zone", "src", "lost", "hull", "tier", "dist", "height", "seen", "err", "arrows", "stack", "vig", "vig_s", "shake", "snd", "layer", "gap", "scene"])
	Game.player_hurt.connect(_on_hurt)
	Game.player_hit_from.connect(func(p): if not _pend.is_empty() and _pend[-1].t == t: _pend[-1].from = p)
	Game.player_downed.connect(_on_ko)

func _row(a: Array) -> void:
	f.store_line("\t".join(a.map(func(x): return ("%.2f" % x) if x is float else str(x)))); f.flush()

func _zone() -> String:
	var st = Game.story
	if st and st.get("active") and st.index >= 0 and st.index < st.zones.size(): return str(st.zones[st.index].get("id", "?"))
	return "-"

func _on_hurt(hull: int) -> void:
	var src := "?"
	var st := get_stack()
	for i in st.size():
		if String(st[i].function) == "hurt_player" and i + 1 < st.size():
			src = "%s:%d" % [String(st[i + 1].source).get_file().get_basename(), int(st[i + 1].line)]; break
	var tk := int(Game.combat.dmg_taken)
	_pend.append({ t = t, src = src, lost = tk - _taken, hull = hull, from = null, zone = _zone(), err = -1.0, arrows = 0, stack = 0, vig = 0.0, vig_s = 0.0,
		shake = 0.0, snd = -80.0, layer = 0, gap = t - _last, scene = Game.input_locked, seen = false, dist = -1.0, height = 0.0, tier = "-", real = H.launch if H.launch != Vector3.INF else null })
	_taken = tk; _last = t

static func hud_angle(cam: Camera3D, pl: Node3D, pos: Vector3) -> float:
	return H.angle(cam, pl, pos)

static func true_angle(cam: Camera3D, pl: Node3D, pos: Vector3) -> float:
	var to := pos - pl.global_position; to.y = 0.0
	var fw := -cam.global_basis.z; fw.y = 0.0
	if to.length() < 0.3 or fw.length() < 0.01: return NAN
	return fw.normalized().signed_angle_to(to.normalized(), Vector3.DOWN)

func _process(dt: float) -> void:
	t += dt
	var hud = Game.hud; var pl = Game.player; var cam := get_viewport().get_camera_3d()
	if hud == null or pl == null or cam == null: return
	var vig: float = hud.vignette.modulate.a
	for e in _pend.duplicate():
		var age: float = t - e.t
		if e.from is Vector3:
			if e.dist < 0.0:
				if e.real == null: e.real = e.from
				var d: Vector3 = e.real - pl.global_position
				e.height = d.y; e.dist = Vector2(d.x, d.z).length()
				var p2: Vector3 = e.real + Vector3(0, 0.6, 0)
				e.seen = not cam.is_position_behind(p2) and get_viewport().get_visible_rect().has_point(cam.unproject_position(p2))
			if age > 0.05 and age < 0.9:     # (the arrow fades from 0.6 to 1.4 s)
				var ta := true_angle(cam, pl, e.real)
				if not is_nan(ta): e.err = maxf(e.err, rad_to_deg(absf(angle_difference(ta, hud_angle(cam, pl, e.from)))))
		if e.tier == "-": e.tier = H.tier_name() if H.ON else "one"
		var live: Array = hud.dmg_arrows.filter(func(d): return d.t < 1.2)
		e.arrows = maxi(e.arrows, live.size())
		var near := 0
		for i in live.size(): for j in range(i + 1, live.size()):
			if absf(angle_difference(hud_angle(cam, pl, live[i].pos), hud_angle(cam, pl, live[j].pos))) < deg_to_rad(25.0): near += 1
		e.stack = maxi(e.stack, near)
		e.vig = maxf(e.vig, vig)
		if vig > 0.1: e.vig_s += dt
		if Game.cam: e.shake = maxf(e.shake, float(Game.cam.shake))
		if age < 0.1:
			var n := 0
			for p in Snd.pool:
				if not p.playing or p.get_playback_position() > 0.15: continue
				var k := String(p.get_meta("n", ""))
				if k == "hurt": e.snd = maxf(e.snd, p.volume_db)
				elif k in H.LAYERS: n += 1
			e.layer = maxi(e.layer, n)
		if age >= 1.0:
			_pend.erase(e)
			_row(["hit", e.t, e.zone, e.src, e.lost, e.hull, e.tier, e.dist, e.height, int(e.seen), e.err, e.arrows, e.stack, e.vig, e.vig_s, e.shake, e.snd, e.layer, e.gap, int(e.scene)])
	_low_step(vig)
	_ko_step()

func _low_step(vig: float) -> void:
	var h := int(Game.combat.hull)
	if _low != null and (h != _low.h):
		if t - _low.t0 > 1.5: _row(["low", _low.t0, _zone(), "hull%d" % _low.h, "secs", t - _low.t0, "to%d" % h, "edge", _low.lo, _low.hi, "beat_db", _low.db, "pitch", _low.pitch])
		_low = null
	if _low == null and h > 0 and h <= 2: _low = { t0 = t, h = h, lo = 9.0, hi = 0.0, db = -80.0, pitch = 1.0 }
	if _low != null and t - _low.t0 > 1.2:
		_low.lo = minf(_low.lo, vig); _low.hi = maxf(_low.hi, vig)
		var lp = Snd.loops.get("lowhp_beat")
		if lp and lp.playing: _low.db = maxf(_low.db, lp.volume_db); _low.pitch = lp.pitch_scale

func _on_ko() -> void:
	_ko = { r0 = Time.get_ticks_msec(), frames = 0, slow = 0, lp = -1.0, snds = {}, fov = 0.0, fov0 = get_viewport().get_camera_3d().fov, lean = 0.0 }

func _ko_step() -> void:
	if _ko == null: return
	var kn: Node = Game.main.get_node_or_null("Knockout")
	if kn == null: return
	var el := (Time.get_ticks_msec() - int(_ko.r0)) / 1000.0
	for p in Snd.pool: if p.playing and p.get_playback_position() < 0.2: _ko.snds[String(p.get_meta("n", ""))] = true
	if kn.fade.color.a < 0.99 and el < 3.0 and int(Game.combat.hull) <= 0:
		_ko.frames += 1
		if absf(Engine.time_scale - 0.3) < 0.02: _ko.slow += 1
		var lp = Snd.bus_fx("Music", "AudioEffectLowPassFilter")
		if lp: _ko.lp = lp.cutoff_hz
		_ko.fov = get_viewport().get_camera_3d().fov - _ko.fov0
		_ko.lean = maxf(_ko.lean, rad_to_deg(Vector3.UP.angle_to(Game.player.body.global_basis.y))) if Game.player.get("body") else 0.0
		return
	_row(["ko", t, _zone(), "real_s", el, "slow", float(_ko.slow) / maxf(1.0, _ko.frames), "lp", _ko.lp, "fov", _ko.fov, "lean", _ko.lean, "snds", ",".join(_ko.snds.keys())])
	_ko = null
