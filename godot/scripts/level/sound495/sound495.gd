extends Node
## sound495 (H307, 2026-12-21): area soundscapes round. `--no-sound495` = off (also drops the new files). PC only: browsers and
## phones keep their sounds as they were (they only get the new variants of old one-shots). Measured with sound495_probe.gd
## (every island recorded from the real mix, in the panic and after the Crane Bot) and tools/sound495_sum.py.
## Report: /mnt/project-files/manager/sound495/report.md.
##  1. DETAILS: things on screen that made no sound get one, on the thing itself: street and barrel fires (until liberation puts
##     them out), steam vents and plumes, the jammed scrap press, the foundry's smelters and hoists, the leaking dock pipe,
##     water towers and the wash tub dripping, spinning anemometers, the tea house. Found once by node name in a sliced walk of
##     the level; handed to AmbientEmitters (its 8-voice budget, fight dip, buses), switched off with the thing they sit on.
##  2. BEDS: the area / route / wind / city beds are loops of 6-13 s that came round note for note. Each now wanders: a voice plays
##     a stretch, then crossfades to another random spot of the same file at a slightly different pitch, so no pass is heard
##     twice in a row. The owner's player keeps its volume / start / stop control but holds a silent clip; the voices follow it.
##  3. SHOTS: the director's random one-shots of things (a clank, a creak, a kettle) came from any point in the air. They now
##     come off the nearest solid surface that way; bird song comes from birds377's perches.
##  4. RATES: worker bots' servo tick (45-75 a minute beside each one, two clips) is spaced out and has more clips; evacuation
##     ships' takeoff roar, the loudest thing in the calm level, sits lower once the Crane Bot is down.
##  5. CITY: in places at peace, now and then a far clock bell, a tram, a carpenter from the city around.
static var ON := not OS.get_cmdline_user_args().has("--no-sound495")
static var inst: Node = null
const Device := preload("res://scripts/device.gd")
const A672 := preload("res://scripts/level/a672/a672.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")

## every file of the pass (dropped by --no-sound495, snd.gd _ready)
const FILES := ["gull_call_1", "gull_call_2", "gull_call_3", "os_clank_1", "os_clank_2", "os_bird1_1", "os_bird1_2", "os_bird1_3",
	"s83_bot_servo_3", "s83_bot_servo_4", "s495_steam", "s495_drum_fire", "s495_press", "s495_drip_1", "s495_drip_2", "s495_drip_3",
	"s495_spray", "s495_foundry", "s495_yard_work_1", "s495_yard_work_2", "s495_yard_work_3", "s495_city_1", "s495_city_2",
	"s495_city_3", "s495_glasshouse", "s495_tea_1", "s495_tea_2"]

static func usable() -> bool: return ON and not Device.lite()

# ------------------------------------------------------------------ one-line hooks in shared files
## snd83: seconds until a worker bot's next servo tick
static func servo_wait(was: float) -> float:
	return randf_range(2.2, 4.4) if usable() else was

## traffic.gd: the takeoff roar once the city is safe
static func takeoff_db() -> float:
	return -6.0 if usable() and _calm() else 0.0

## audio_director _update_oneshots: where a random one-shot comes from (INF = nothing there to make it: skip it)
static func shot_pos(n: String, pos: Vector3, ear: Vector3) -> Vector3:
	if A672.silent(n): return Vector3.INF     # a672: no power for it
	if not usable() or inst == null: return pos
	return inst._shot_pos(n, pos, ear)

static func _calm() -> bool:
	return Snd.director != null and is_instance_valid(Snd.director) and Snd.director.calm

# ------------------------------------------------------------------ data
## node name (or its start) -> what it sounds like; `grid` = metres within which copies count as one
const DETAILS := [
	{names = ["E361_steam", "E402_near_plume", "E451_near_plume", "E477_near_plume", "E422_near_steam"], kind = "steam", grid = 5.0},
	{names = ["Steamer"], kind = "pot", grid = 4.0},
	{names = ["E402_near_press_sparks"], kind = "press", grid = 5.0},
	{names = ["E422_near_spray"], kind = "spray", grid = 3.0, exact = true},
	{names = ["E451_anemo"], kind = "anemo", grid = 3.0},
	{names = ["smelter"], kind = "smelter", grid = 6.0},
	{names = ["Ladle"], kind = "hoist", grid = 20.0},
	{names = ["water_tower"], kind = "drip", grid = 6.0},
	{names = ["tea_house"], kind = "tea", grid = 6.0},
]
## kind -> emitter (AmbientEmitters bed or burst)
const KINDS := {
	"steam": {bed = "s495_steam", db = -2.0, unit = 2.5, maxd = 18.0},
	"pot": {bed = "s495_steam", db = -8.0, unit = 2.0, maxd = 10.0},
	"fire": {bed = "s495_drum_fire", db = 4.0, unit = 2.5, maxd = 18.0},
	"spray": {bed = "s495_spray", db = -4.0, unit = 2.5, maxd = 16.0},
	"smelter": {bed = "s495_foundry", db = -5.0, unit = 7.0, maxd = 42.0, work = true},
	"press": {burst = "s495_press", db = 1.0, every = Vector2(9.0, 20.0), maxd = 34.0},
	"hoist": {burst = "s495_yard_work", db = 5.0, every = Vector2(9.0, 20.0), maxd = 75.0, radius = 5.0},
	"drip": {burst = "s495_drip", db = -3.0, every = Vector2(2.5, 8.0), maxd = 13.0, radius = 0.8},
	"anemo": {burst = "s83_pinwheel", db = -9.0, every = Vector2(5.0, 12.0), maxd = 14.0},
	"tea": {burst = "s495_tea", db = -4.0, every = Vector2(7.0, 17.0), maxd = 20.0, radius = 3.0, calm = "terrace"},
	"green": {bed = "s495_glasshouse", db = -6.0, unit = 6.0, maxd = 24.0},
}
## places (island, kind, height over its floor): leafy corners and the wash tub, which are batched meshes with no node of their own
const PLACES := [["conservatory", "green", 1.6], ["plaza_park", "green", 1.6], ["promenade", "green", 1.6], ["wash_nook", "drip", 0.6]]
const YARD_WORK := ["smelter", "hoist"]     # silent while the Crane Bot is fought beside them

## one-shots of things that stand somewhere (the rest are of the sky or the far city, which may come from anywhere)
const THINGS := ["os_clank", "os_creak", "os_scrap_fall", "os_cart", "os_kettle", "os_leaves", "os_bees", "os_winch", "os_antenna",
	"os_flagsnap", "os_hiss", "os_hammer"]
const BIRDS := ["os_bird1", "os_bird2"]
const CITY := [["s495_city_1", 0.7], ["s495_city_2", 2.6], ["s495_city_3", 4.6]]    # clip, compass bearing it always comes from

var L: Node
var log_on := OS.get_cmdline_user_args().has("--sound495-log")
var ae: Node
var recs: Array = []            # {src, kind, b (emitter record), chaos, f}
var stats := {anchored = 0, floor = 0, skipped = 0, perched = 0, swaps = 0, city = 0, frames = 0, us = 0, max_us = 0}
var _todo: Array = []
var _chaos: Array = []
var _found := {}                # kind -> [positions]
var _wait := 14.0
var _tick := 0.0
var _city_t := 25.0
var _boss := false
var _garden: Node
var _terrace_audio: Node
var _birds: Node

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS     # the beds it follows run on under the pause menu
	process_priority = 500                      # after every owner that sets a bed's volume this frame
	Game.boss_started.connect(_on_boss.bind(true))
	Game.boss_defeated.connect(_on_boss.bind(false))
	if log_on: tree_exiting.connect(func(): print("[sound495] ", stats))

func _on_boss(n: String, on_: bool) -> void:
	if n == "CRANE BOT": _boss = on_

func _exit_tree() -> void:
	if inst == self: inst = null
	for w in wander: _give_back(w)
	wander.clear()

func _process(dt: float) -> void:
	if not log_on: _step(dt); return
	var t0 := Time.get_ticks_usec()
	_step(dt)
	var u := Time.get_ticks_usec() - t0
	stats.frames += 1; stats.us += u; stats.max_us = maxi(stats.max_us, u)
	if u > 1500: print("[sound495] %d us at %.1f s, %d nodes left, %d voices" % [u, Time.get_ticks_msec() / 1000.0, _todo.size(), wander.size()])

func _step(dt: float) -> void:
	_wander(dt)
	if get_tree().paused: return
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0: _todo = [L]
		return
	if not _todo.is_empty(): _walk(); return
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.5
	_follow()
	_city(0.5)

# ------------------------------------------------------------------ 1. details
## the level's nodes, 80 a frame
func _walk() -> void:
	var n := 0
	while n < 80 and not _todo.is_empty():
		var x = _todo.pop_back()
		n += 1
		if not is_instance_valid(x): continue
		_look(x)
		for c in x.get_children(): _todo.append(c)
	if _todo.is_empty(): _built()

func _look(x: Node) -> void:
	var nm := String(x.name)
	if x.get_script() != null:
		var sc: String = (x.get_script() as Script).resource_path.get_file()
		if sc == "chaos.gd": _chaos.append(x)
		elif sc == "garden_life.gd": _garden = x
		elif sc == "terrace_audio.gd": _terrace_audio = x
		elif sc == "birds377.gd": _birds = x
	if not (x is Node3D) or not (x as Node3D).is_visible_in_tree(): return
	for d in DETAILS:
		for k in d.names:
			if nm == k or (nm.begins_with(k) and not d.get("exact", false)):
				_add(d.kind, _where(x), x, d.grid)
				return

static func _where(x: Node3D) -> Vector3:
	if x is MeshInstance3D and (x as MeshInstance3D).mesh != null: return x.global_transform * (x as MeshInstance3D).get_aabb().get_center()
	return x.global_position

func _add(kind: String, pos: Vector3, src: Node, grid: float, extra := {}) -> void:
	if ae == null: ae = AE.of(L)
	if ae == null: return
	for p in _found.get(kind, []): if (p as Vector3).distance_to(pos) < grid: return
	(_found.get_or_add(kind, []) as Array).append(pos)
	var k: Dictionary = KINDS[kind]
	var o := {tag = "sound495", radius = k.get("radius", 0.0), maxd = k.maxd, pitch_var = 0.07, pitch = randf_range(0.95, 1.05)}
	var b: Dictionary = ae.add_bed(k.bed, pos, k.db, k.unit, k.maxd, o) if k.has("bed") else ae.add_burst(k.burst, pos, k.db, k.every, o)
	if b.is_empty(): return
	var r := {src = src, kind = kind, b = b}
	r.merge(extra)
	recs.append(r)

func _built() -> void:
	for c in _chaos:
		for f in c.get("fires"):
			if is_instance_valid(f.light): _add("fire", (f.light as Node3D).global_position, f.light, 2.5, {chaos = c, f = f})
	if "islands" in L:
		for p in PLACES:
			if not L.islands.has(p[0]): continue
			var c: Vector2 = (L.islands[p[0]] as Rect2).get_center()
			_add(p[1], Vector3(c.x, float(L.heights.get(p[0], 0.0)) + float(p[2]), c.y), L, 3.0)
	_follow()
	if log_on:
		for k in _found: print("[sound495] %s x%d %s" % [k, _found[k].size(), _found[k].map(func(v): return (v as Vector3).snapped(Vector3.ONE))])

## an emitter is on only while its thing is there to be seen
func _follow() -> void:
	for r in recs:
		var up: bool = is_instance_valid(r.src) and r.src.is_inside_tree()
		if up and r.src is Node3D and r.src != L: up = (r.src as Node3D).is_visible_in_tree()
		if up and r.has("chaos"): up = is_instance_valid(r.chaos) and (r.chaos.fires as Array).has(r.f)     # liberation takes a dead fire off the list
		if up and _boss and YARD_WORK.has(r.kind): up = false
		if up and KINDS[r.kind].has("calm"): up = _at_peace(KINDS[r.kind].calm)
		r.b.on = up

func _at_peace(a: String) -> bool:
	var d = Snd.director
	return d != null and is_instance_valid(d) and (d.calm or (d.calm_areas as Dictionary).has(a))

# ------------------------------------------------------------------ 3. one-shots
func _shot_pos(n: String, pos: Vector3, ear: Vector3) -> Vector3:
	if BIRDS.has(n):
		var near: Array = []
		if _birds != null and is_instance_valid(_birds):
			for s in _birds.spots:
				var d: float = (s.p as Vector3).distance_to(ear)
				if d > 7.0 and d < 34.0: near.append(s.p)
		if near.is_empty(): return pos
		stats.perched += 1
		return near.pick_random()
	if not THINGS.has(n): return pos
	var ss := (L as Node3D).get_world_3d().direct_space_state
	var from := ear + Vector3(0, 1.6, 0)
	var a0 := atan2(pos.z - ear.z, pos.x - ear.x)
	for i in 6:
		var a := a0 + i * TAU / 6.0
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), randf_range(-0.05, 0.22), sin(a)) * 30.0, 1)
		var h := ss.intersect_ray(q)
		if h.is_empty() or (h.position as Vector3).distance_to(from) < 7.0: continue
		stats.anchored += 1
		return h.position + (h.normal as Vector3) * 0.3
	# nothing upright that way: something on the ground there instead (over the water or the drop: no sound)
	var g := PhysicsRayQueryParameters3D.create(Vector3(pos.x, ear.y + 3.0, pos.z), Vector3(pos.x, ear.y - 8.0, pos.z), 1)
	var f := ss.intersect_ray(g)
	if not f.is_empty(): stats.floor += 1; return f.position + Vector3(0, 0.4, 0)
	stats.skipped += 1
	return Vector3.INF

# ------------------------------------------------------------------ 5. the city around
func _city(dt: float) -> void:
	_city_t -= dt
	if _city_t > 0.0: return
	var d = Snd.director
	if d == null or not is_instance_valid(d) or Game.player == null or not is_instance_valid(Game.player): return
	if Game.input_locked or d.combat or _boss or Snd.talking() or float(d.cover) > 0.5 or not _at_peace(d.area): _city_t = 3.0; return
	_city_t = A672.city_wait(randf_range(26.0, 52.0))
	var c: Array = CITY.pick_random()
	if A672.silent(c[0]): return
	Snd.at(c[0], Game.player.global_position + Vector3(cos(c[1]) * 28.0, 9.0, sin(c[1]) * 28.0), 3.0, 0.03, 1.0)
	stats.city += 1

# ------------------------------------------------------------------ 2. wandering beds
const PITCH := 0.03
static var _hush: AudioStreamWAV
var wander: Array = []          # {p, real, v: [player, player], i, x (crossfade 0..1), hold, len}
var _known := {}                # player instance id -> true
var _beds_t := 0.0

## the silent clip an owner's player holds (named, so the mix loggers can tell it from a sound: rms.json has it at -200 dB)
static func hush() -> AudioStreamWAV:
	if _hush == null:
		_hush = AudioStreamWAV.new()
		_hush.format = AudioStreamWAV.FORMAT_8_BITS; _hush.mix_rate = 8000
		var d := PackedByteArray(); d.resize(8000 * 4); _hush.data = d
		_hush.loop_mode = AudioStreamWAV.LOOP_FORWARD; _hush.loop_end = 8000 * 4
		_hush.take_over_path("res://audio/sfx/s495_silence.wav")
	return _hush

func _beds() -> Array:
	var out: Array = []
	var d = Snd.director
	if d != null and is_instance_valid(d): out.append_array(d.beds.values())
	if Game.main:
		for c in Game.main.get_children():
			if c.get_script() and (c.get_script() as Script).resource_path.ends_with("audio_space.gd"): out.append_array(c.beds.values()); break
	for n in ["wind_loop", "city_loop"]: if Snd.loops.has(n): out.append(Snd.loops[n])
	if _garden != null and is_instance_valid(_garden): out.append(_garden.amb)
	if _terrace_audio != null and is_instance_valid(_terrace_audio): out.append(_terrace_audio.bed)
	return out

func _take(p: AudioStreamPlayer) -> void:
	var s: AudioStream = p.stream
	if s == null or s.get_length() < 3.0 or s == hush(): return
	_known[p.get_instance_id()] = true
	var w := {p = p, real = s, v = [], i = 0, x = 1.0, hold = 0.0, ahead = 0.0, len = s.get_length()}
	var was := p.playing
	var at := p.get_playback_position() if was else 0.0
	var host := _host(_runs_under_menu(p))
	for k in 2:
		var v := AudioStreamPlayer.new(); v.stream = s; v.bus = p.bus; v.volume_db = -80.0
		host.add_child(v); w.v.append(v)
	p.stream = hush()       # (stops it)
	if was:
		p.play()
		w.v[0].volume_db = p.volume_db; w.v[0].play(at); w.hold = _hold(w)
		w.v[1].play(); _run_ahead(w, w.v[1])
	wander.append(w)

## beds that run on under the pause menu keep their voices apart from those that stop with the game (pause457's probe
## holds the second kind to its "waits in place" check)
func _host(always: bool) -> Node:
	var nm := "Menu495" if always else "Game495"
	var h := get_node_or_null(nm)
	if h == null:
		h = Node.new(); h.name = nm; h.process_mode = Node.PROCESS_MODE_ALWAYS if always else Node.PROCESS_MODE_PAUSABLE
		add_child(h)
	return h

static func _runs_under_menu(p: Node) -> bool:
	var n := p
	while n != null and n.process_mode == Node.PROCESS_MODE_INHERIT: n = n.get_parent()
	return n != null and n.process_mode == Node.PROCESS_MODE_ALWAYS

func _give_back(w: Dictionary) -> void:
	if not is_instance_valid(w.p): return
	var was: bool = w.p.playing
	w.p.stream = w.real
	if was and w.p.is_inside_tree(): w.p.play(randf() * maxf(float(w.len) - 1.0, 0.0))

## how long a stretch plays before the next crossfade: under one pass of the file
static func _hold(w: Dictionary) -> float:
	return randf_range(0.45, 0.8) * float(w.len)

static func _fade_s(w: Dictionary) -> float:
	return clampf(float(w.len) * 0.28, 1.2, 3.0)

func _wander(dt: float) -> void:
	_beds_t -= dt
	if _beds_t <= 0.0:
		_beds_t = 1.0
		for p in _beds():
			if p != null and is_instance_valid(p) and not _known.has(p.get_instance_id()):
				_take(p); _beds_t = 0.05; break     # one a frame: each costs a seek
		wander = wander.filter(func(w): 
			if is_instance_valid(w.p): return true
			for v in w.v: v.queue_free()
			return false)
	var paused := get_tree().paused
	for w in wander:
		var p: AudioStreamPlayer = w.p
		if not is_instance_valid(p): continue
		var a: AudioStreamPlayer = w.v[w.i]
		var b: AudioStreamPlayer = w.v[1 - w.i]
		if paused and not a.can_process(): continue     # stopped in place by the tree, like its bed
		if not p.playing:
			if B520: _park(w, a, b); continue
			if a.playing: a.stop(); b.stop()
			continue
		if B520 and _go_on(w, a, b): continue
		if a.bus != p.bus: a.bus = p.bus; b.bus = p.bus
		if not a.playing:       # the owner has just started its bed
			w.x = 1.0; w.hold = _hold(w)
			a.pitch_scale = p.pitch_scale; a.volume_db = p.volume_db; a.play(randf() * float(w.len) * 0.9)
			b.volume_db = -80.0; b.play(); _run_ahead(w, b)
			continue
		if w.x < 1.0:
			w.x = minf(1.0, w.x + dt / _fade_s(w))
			if w.x >= 1.0: w.hold = _hold(w); b.volume_db = -80.0; _run_ahead(w, b)
			else: Snd.set_db(b, p.volume_db + linear_to_db(maxf(cos(w.x * PI * 0.5), 0.001)))
			Snd.set_db(a, p.volume_db + linear_to_db(maxf(sin(w.x * PI * 0.5), 0.001)))
			continue
		Snd.set_db(a, p.volume_db)
		if w.ahead > 0.0:
			w.ahead -= dt
			if w.ahead <= 0.0: b.stream_paused = true
		w.hold -= dt
		if w.hold > 0.0 or w.ahead > 0.0: continue
		w.i = 1 - w.i; w.x = 0.0; stats.swaps += 1
		b.pitch_scale = p.pitch_scale * randf_range(1.0 - PITCH, 1.0 + PITCH)
		b.stream_paused = false

## bed520: a bed that stops keeps its two voices waiting where they are, and they go on from there when it comes back: a
## start at a random spot searched the file (5-9 ms on the cloud box) at each area change and fight end.
## `--no-bed520` = stop and start as before.
static var B520: bool = not OS.get_cmdline_user_args().has("--no-bed520")
static func _park(w: Dictionary, a: AudioStreamPlayer, b: AudioStreamPlayer) -> void:
	if not a.playing: return
	w.parked = b.playing     # (the silent one may be waiting already)
	a.stream_paused = true; b.stream_paused = true

static func _go_on(w: Dictionary, a: AudioStreamPlayer, b: AudioStreamPlayer) -> bool:
	if not w.has("parked"): return false
	var b_ran: bool = w.parked
	w.erase("parked")
	if not a.has_stream_playback(): return false     # never got going: started as before
	Snd.set_db(a, w.p.volume_db if w.x >= 1.0 else -80.0)     # (mid-crossfade: the next frame sets both)
	a.stream_paused = false
	if b_ran: b.stream_paused = false
	stat520 += 1
	for i in 3: randf()     # the draws a start makes, so nothing else in the game rolls differently
	return true
static var stat520 := 0

## the silent voice runs fast for a random moment, then waits: that puts it at another spot of the file without a seek (an
## Ogg seek costs the frame several ms)
static func _run_ahead(w: Dictionary, v: AudioStreamPlayer) -> void:
	v.pitch_scale = 4.0
	w.ahead = randf_range(0.05, 0.25) * float(w.len)
