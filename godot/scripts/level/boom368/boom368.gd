extends Node
## boom368 (H167, 2026-12-13): big moments sound big. `--no-boom368` = off (phones: off; nothing new runs there).
## See /mnt/project-files/manager/boom368/report.md.
##
## Every 3D big hit (explosions, blown bots, Crane Bot slams and its defeat, quake crashes, volt blasts, cargo and crate
## crashes, the wrench slam, far crashes and ship take-offs) goes through Snd._play3; this pass looks at each one as it
## starts (one hook, after occl363's):
##   attack   files whose hit comes late (relay_destroy 94 ms, crate_break_2 175 ms in) start just before the hit, so the
##            shake / hit-stop / flash fired on the same frame land with it
##   low end  hits recorded with almost no low end (the wrench slam's slam_impact_1) get the explode_sub layer under them
##   space    the hit plays through a tail bus whose reverb is set by where the listener stands (4 Hz): open sky = a long,
##            sparse, late tail; a walled alley = a short bright slap; under a deck or a roof = a short, dark, dense tail
##   distance past 25 m a big hit starts late by the sound's travel time (d / 343 m/s, at most 0.35 s) and is darker
##            (the 3D roll-off filter cut-off falls from 9 kHz at 25 m to 1.6 kHz at 120 m)
##   stacking a big hit that starts inside 0.3 s of another (any spot) starts 45 ms later and ducked: -7 dB for the second,
##            -10 the third, -12 after, so a stack stays within ~3 dB of one boom and under 0 dBFS (sub/debris layers of
##            the same hit are not counted)
## Existing sounds only. Cost: a dictionary look-up per 3D one-shot; a few players re-bussed or held for < 0.35 s.
const Device := preload("res://scripts/device.gd")
const W365 := preload("res://scripts/level/windsnd365/windsnd365.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-boom368")
static var inst: Node = null

## big sounds (keys as Snd plays them; a key starting with one of these)
const BIG := ["explode_big", "explode_small", "explode_sub", "lobber_explode", "relay_destroy", "crane_slam", "boss_defeat",
	"quake_crash", "quake_rumble", "hz_volt_blast", "hz_cargo_crash", "slam_impact", "crate_break", "panic_far_crash",
	"panic_ship_takeoff", "debris", "boss_armor_clang", "s50_crate_thud"]
## where the hit really starts in the file (s): measured offline (-6 dB of the peak), started 10 ms before it
const LEAD := {"relay_destroy": 0.084, "crate_break_2": 0.165}
## extra low end: key -> [layer, dB under the hit]
const SUB := {"slam_impact": ["explode_sub", -9.0]}
const STACK_WIN := 0.3
const STAGGER := 0.045
const NEAR := 25.0
const SRC := ["World", "World363L", "World363H"]
const SPACES := {   # room, damping, predelay ms, wet, spread
	"open": [0.85, 0.45, 90.0, 0.16, 1.0],
	"alley": [0.45, 0.3, 14.0, 0.3, 0.7],
	"under": [0.32, 0.85, 6.0, 0.36, 0.5],
	"hall": [0.9, 0.4, 28.0, 0.38, 0.8],    # space386: warehouse / depot bay
	"tight": [0.18, 0.6, 3.0, 0.3, 0.4],    # space386: lift car / tunnel
}

var space := "open"
var held: Array = []          # [time left, player, stream, key, from, position]
var wrapped: Array = []       # players on a tail bus
var recent_big: Array = []   # start times of the near big hits inside STACK_WIN
var mains: Array = []        # [time, position, duck dB, beat s, sub taken, debris taken] of the last 0.5 s of near big hits
var _t := 0.0
var _tick := 0.0
var stats := {big = 0, trimmed = 0, subs = 0, delayed = 0, staggered = 0, tails = 0}
var cost_us := 0
var calls := 0
var log_on := OS.get_cmdline_user_args().has("--boom368-log")
var _subp: Array = []

static func usable() -> bool:
	return ON and not Device.phone()

static func big(key: String) -> bool:
	for b in BIG: if key.begins_with(b): return true
	return false

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for src in SRC: _bus(src)

func _exit_tree() -> void:
	if inst == self: inst = null
	for p in wrapped: if is_instance_valid(p): _unwrap(p)

func _bus(src: String) -> void:
	var nm := "B368_" + src
	if AudioServer.get_bus_index(nm) >= 0 or AudioServer.get_bus_index(src) < 0: return
	AudioServer.add_bus(AudioServer.bus_count)
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, nm)
	AudioServer.set_bus_send(i, src)
	var r := AudioEffectReverb.new()
	r.dry = 1.0; r.hipass = 0.05
	AudioServer.add_bus_effect(i, r)
	_apply(i)

func _apply(i: int) -> void:
	var r := AudioServer.get_bus_effect(i, 0) as AudioEffectReverb
	if r == null: return
	var s: Array = SPACES[space]
	r.room_size = s[0]; r.damping = s[1]; r.predelay_msec = s[2]; r.wet = s[3]; r.spread = s[4]

## Snd._play3 calls this after occl363 has picked the bus; true = boom368 starts the player itself (now or later)
static func at_play(p: AudioStreamPlayer3D) -> bool:
	if inst == null or not is_instance_valid(inst): return false
	return inst._at(p)

func _at(p: AudioStreamPlayer3D) -> bool:
	var t0 := Time.get_ticks_usec()
	calls += 1
	var key := String(p.get_meta("n", ""))
	if String(p.bus).begins_with("B368_"): _unwrap(p)
	if not p.has_meta("b368_cut"): p.set_meta("b368_cut", p.attenuation_filter_cutoff_hz)
	p.attenuation_filter_cutoff_hz = float(p.get_meta("b368_cut"))
	if not big(key):
		cost_us += Time.get_ticks_usec() - t0
		return false
	stats.big += 1
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(p.global_position) if cam else 0.0
	# the tail of the space the listener stands in
	var b := "B368_" + String(p.bus)
	if AudioServer.get_bus_index(b) < 0 and SRC.has(String(p.bus)): _bus(String(p.bus))   # occl363 adds its buses after us
	if AudioServer.get_bus_index(b) >= 0:
		p.bus = StringName(b); wrapped.append(p); stats.tails += 1
	# far: darker and later
	var delay := 0.0
	if d > NEAR:
		p.attenuation_filter_cutoff_hz = lerpf(9000.0, 1600.0, clampf((d - NEAR) / 95.0, 0.0, 1.0))
		delay = minf(d / 343.0, 0.35)
	# big hits stacked inside one hit's loud part (STACK_WIN): each later one a beat later and ducked under the ones
	# already sounding (-7 dB for the second, -10 the third, -12 after), from any spot: two booms read as two, the sum
	# stays within ~3 dB of one boom and under 0 dBFS, and a lone boom is untouched (fix-back, beta pass 50)
	# The layers Snd adds to a hit (explode_big: explode_sub at once, debris 0.14 s later) take their own hit's duck and
	# beat, so a ducked boom is ducked whole (its sub layer alone is nearly as loud as the boom)
	var pos := p.global_position
	while not mains.is_empty() and _t - float(mains[0][0]) > 0.5: mains.pop_front()
	if key.begins_with("explode_sub") or key.begins_with("debris"):
		var slot := 4 if key.begins_with("explode_sub") else 5
		for m in mains:
			if not m[slot] and (m[1] as Vector3).distance_to(pos) < 1.5 and _t - float(m[0]) < 0.3:
				m[slot] = true
				if float(m[2]) < 0.0: p.volume_db += float(m[2]); delay += float(m[3]); stats.staggered_layers = int(stats.get("staggered_layers", 0)) + 1
				break
	elif d <= NEAR:
		while not recent_big.is_empty() and _t - float(recent_big[0]) > STACK_WIN: recent_big.pop_front()
		var n := recent_big.size()
		var duck := 0.0; var beat := 0.0
		if n > 0:
			duck = [-10.0, -12.0, -14.0][mini(n, 3) - 1]; beat = STAGGER
			delay += beat; p.volume_db += duck; stats.staggered += 1
		recent_big.append(_t)
		mains.append([_t, pos, duck, beat, false, false])
	# where the hit really starts
	var from := 0.0
	var file := preload("res://scripts/level/mix496/mix496.gd").file_of(p.stream)   # mix496: PCM copies too
	if LEAD.has(file): from = LEAD[file]; stats.trimmed += 1
	# extra low end
	for k in SUB:
		if key.begins_with(k) and Snd.has_sound(SUB[k][0]):
			_sub(SUB[k][0], pos, p.volume_db + float(SUB[k][1]), p.bus, delay)
	if delay > 0.0:
		stats.delayed += 1
		_hold(p, delay, key, from)
		if log_on: print("[boom368] %s at %.0f m held %.2f s" % [key, d, delay])
	else:
		p.play(from)
	cost_us += Time.get_ticks_usec() - t0
	return true

func _sub(n: String, pos: Vector3, db: float, bus: StringName, delay: float) -> void:
	var sp: AudioStreamPlayer3D = null
	for q in _subp: if not q.playing: sp = q; break
	if sp == null:
		if _subp.size() >= 2: sp = _subp[0]
		else:
			sp = AudioStreamPlayer3D.new(); sp.name = "Sub%d" % _subp.size(); sp.unit_size = 10.0; sp.max_distance = 120.0
			sp.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			add_child(sp); _subp.append(sp)
	sp.stream = Snd.stream(Snd.pick(n)); sp.volume_db = db; sp.bus = bus; sp.global_position = pos
	sp.set_meta("n", n)
	stats.subs += 1
	if delay > 0.0: _hold(sp, delay, n, 0.0)
	else: sp.play()

## a held hit plays out of earshot (100 km up) from its start point until its time comes (so Snd's pool sees the player busy and does not
## hand it to another sound), then it is turned up and put back to the start point
func _hold(p: AudioStreamPlayer3D, delay: float, key: String, from: float) -> void:
	held.append([delay, p, p.stream, key, from, p.global_position])
	p.global_position += Vector3(0.0, 100000.0, 0.0)   # out of reach (others, e.g. mix233, may still set its volume)
	p.play(from)

func _unwrap(p: AudioStreamPlayer3D) -> void:
	var b := String(p.bus)
	if b.begins_with("B368_"): p.bus = StringName(b.substr(5))
	wrapped.erase(p)

func _process(dt: float) -> void:
	_t += dt
	if not held.is_empty():
		var keep: Array = []
		for h in held:
			h[0] -= dt
			if h[0] > 0.0: keep.append(h); continue
			var p: AudioStreamPlayer3D = h[1]
			# the pool may have handed the player to another sound meanwhile: then this one is dropped
			if is_instance_valid(p) and p.stream == h[2] and String(p.get_meta("n", "")) == h[3]:
				p.global_position = h[5]
				if p.playing: p.seek(h[4])
				else: p.play(h[4])
				preload("res://scripts/level/ears326/ears326.gd").again(p)      # o696: its real start: the follower looks at it again
		held = keep
	if not wrapped.is_empty():
		var keep2: Array = []
		for p in wrapped:
			if not is_instance_valid(p): continue
			if p.playing or _is_held(p): keep2.append(p)
			else:
				var b := String(p.bus)
				if b.begins_with("B368_"): p.bus = StringName(b.substr(5))
		wrapped = keep2
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		var s := _space()
		if s != space:
			space = s
			for src in SRC:
				var i := AudioServer.get_bus_index("B368_" + src)
				if i >= 0: _apply(i)
			if log_on: print("[boom368] space ", space)

func _is_held(p: Node) -> bool:
	for h in held: if h[1] == p: return true
	return false

## open / alley / under from where the listener stands (windsnd365's side rays when it runs, audio_space's cover)
func _space() -> String:
	var s386 := preload("res://scripts/level/space386/space386.gd").boom_space(); if s386 != "": return s386   # space386
	var cover: float = float(Snd.director.get("cover")) if Snd.director and Snd.director.get("cover") != null else 0.0
	if cover >= 0.55: return "under"
	var open := 1.0
	var w = W365.inst
	if w != null and is_instance_valid(w): open = float(w.open)
	else: open = _open_rays()
	return "alley" if open <= 0.55 else "open"

var _ray_i := 0
var _hits := [false, false, false, false, false, false, false, false]
func _open_rays() -> float:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return 1.0
	for k in 2:
		var a := float(_ray_i) * TAU / 8.0
		var from := pl.global_position + Vector3(0, 1.6, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0, sin(a)) * 14.0, 1)
		if pl is CollisionObject3D: q.exclude = [(pl as CollisionObject3D).get_rid()]
		_hits[_ray_i] = not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		_ray_i = (_ray_i + 1) % 8
	var n := 0
	for h in _hits: if h: n += 1
	return 1.0 - n / 8.0
