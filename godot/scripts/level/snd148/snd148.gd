extends Node
## snd148 (2026-12-08): the moving world is heard, quietly. PC tier; phones get only the wind value (no extra players).
## One shared wind value, `wind_gust` (0..1, a global shader parameter), is read by life144's cloth shader (awnings, canopies,
## parasols, nets, bunting, pennants, flowers all lift harder) and by its banners (Snd148.gust). The same gust makes the sound:
##   gust       every 11-24 s a soft gust rolls through (2.6 s). Heard (os_gust, one 3D player upwind of Vesk, Amb bus, ~-15 dB)
##              only when he stands somewhere exposed: near a gust or cable-wind emitter of snd50 (roofs, piers, sky routes).
##              The old random gust bursts of snd50 are switched off so there is one gust, not two.
##   cloth      at the peak of a heard gust the nearest awning/parasol/net/banner within 16 m (up to 2) flaps once (kite flap,
##              canvas, flag snap; -17 dB, 3D, World bus) a beat after the gust arrives
##   rigging    at the docks (piers, berth, depot) a rope creak answers the gust from the nearest pier
##   murmur     one looping 3D player (Amb bus, ~-26 dB) rides the middle of the nearest group of 3+ townsfolk within 22 m,
##              fading in and out and moving with the group; none in fights, cutscenes or while a voice line plays
##   reactions  life134's events: a sidestep gets a soft double scuff, a startle a small gasp-like "hup" (the crowd's own gasp
##              voices, 1 in 2, -9 dB, 2.5 s apart), both only within 14 m of Vesk
## Cost: one timer at 4 Hz, 1 pool player for the murmur, 1 for the gust, up to 2 short one-shots per gust. No lights, nodes
## per event, instance uniforms, new files. Quiet in fights and cutscenes (calm bursts only).  `--no-snd148` turns it all off
## (the wind value then stays 0 and snd50's gusts keep playing), `--snd148-log` prints each event.

const Device := preload("res://scripts/device.gd")
const PARAM := "wind_gust"

static var g := 0.0               # the shared wind value, 0..1 (banners read this)
static var _reg := false

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-snd148")

## the global shader parameter must exist before any shader that names it compiles (life144's `_sh()` calls this)
static func ensure() -> void:
	if _reg: return
	_reg = true
	# warn419: only this adds it (once a session, `_reg`); global_shader_parameter_get_list() is editor-only (an engine ERROR in game)
	if preload("res://scripts/level/warn419/warn419.gd").ON or not RenderingServer.global_shader_parameter_get_list().has(StringName(PARAM)):
		RenderingServer.global_shader_parameter_add(PARAM, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)

var log_on := OS.get_cmdline_user_args().has("--snd148-log")
var L: Node
var ae: Node
var t := 0.0
var next_gust := 6.0
var gust_t := -1.0                # seconds into the running gust, -1 when none
var gust_len := 2.6
var heard := false
var flapped := false
var wind_dir := Vector3(1, 0, 0)
var gust_p: AudioStreamPlayer3D
var murmur_p: AudioStreamPlayer3D
var murmur_k := 0.0
var murmur_at := Vector3.ZERO
var cloth: Array = []             # Vector3 spots of awnings, parasols, nets, banners
var gust_spots: Array = []        # Vector3 spots where the wind is felt (snd50 gust bursts, cable-wind beds)
var dock_spots: Array = []
var open_isl: Array = []          # [Rect2 grown by 4 m, y] of piers and high decks (roofs, sky routes)
var tick := 0.0
var scan_t := 3.0
var react_cd := 0.0
var l134: Node
var last_steps := 0
var last_starts := 0
var pending: Array = []           # [time left, sound, pos, db, pitch]
var stats := {gusts = 0, heard = 0, flaps = 0, creaks = 0, scuffs = 0, haps = 0}
var gasp_ids: Array = []
var forced := -1.0               # `--snd148-gust=<0..1>` (stills): hold the wind at one value

func _ready() -> void:
	process_priority = 120
	ensure()
	L = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snd148-gust="): forced = float(a.substr(14))
	for f in ["panic_bird_gasp_1", "panic_bird_gasp_2", "panic_frog_gasp_1", "panic_frog_gasp_2", "panic_mole_gasp_1", "panic_goat_gasp_1"]:
		if ResourceLoader.exists("res://audio/voice/%s.ogg" % f): gasp_ids.append(f)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return   # snd50 has placed its emitters, life144 has swapped its shaders
	_collect()

func _exit_tree() -> void:
	g = 0.0
	if _reg: RenderingServer.global_shader_parameter_set(PARAM, 0.0)

## where things are: cloth (meshes wearing life144's wind shader, banners), the exposed spots and the docks
func _collect() -> void:
	if not is_instance_valid(L): return
	var cell := {}
	const L498 := preload("res://scripts/level/load498/load498.gd")
	const S504 := preload("res://scripts/level/spike504/spike504.gd")      # spike504: the search a few ms a frame (--no-spike504)
	var got = null
	if S504.ON:
		got = await S504.search(self, L, ["Node3D"])
		if got == null: return
	var ts := Time.get_ticks_usec()
	var found: Array = []
	for n in (got[0] if S504.ON else L.find_children("*", "Node3D", true, false)):
		if L498.due(ts):
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			ts = Time.get_ticks_usec()
		if not is_instance_valid(n) or not (n as Node).is_inside_tree(): continue
		var hit := false
		if n.has_meta("life144_banner"): hit = true
		elif n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.visible: continue
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.code.contains(PARAM):
					hit = true; break
			if hit and mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_surface_count() > 0 and mi.get_aabb().size.length() < 0.3: hit = false
		if not hit: continue
		var p: Vector3 = (n as Node3D).global_position
		if mi_is_plant(n): continue
		var key := Vector3i(int(floor(p.x / 4.0)), int(floor(p.y / 4.0)), int(floor(p.z / 4.0)))
		if cell.has(key): continue
		cell[key] = true
		found.append(p)
	cloth.append_array(found)
	ae = L.get_node_or_null("AmbientEmitters")
	if ae != null:
		for b in ae.bursts:
			if b.s == ["os_gust"]:
				gust_spots.append(b.pos); b.on = false   # snd148 owns the gusts now
		for b in ae.beds:
			if b.s.has("s50_cable_wind"): gust_spots.append(b.pos)
	if "islands" in L:
		for nm in L.islands:
			var hy := float(L.heights.get(nm, 0.0))
			if nm.begins_with("pier") or nm in ["berth", "depot"] or hy >= 7.0:
				open_isl.append([(L.islands[nm] as Rect2).grow(4.0), hy])
			if nm.begins_with("pier") or nm in ["berth", "depot"]:
				var r: Rect2 = L.islands[nm]
				dock_spots.append(Vector3(r.get_center().x, float(L.heights.get(nm, 0.0)) + 1.5, r.get_center().y))
	if log_on: print("[snd148] cloth ", cloth.size(), " wind spots ", gust_spots.size(), " dock spots ", dock_spots.size())

## flowers and leaves nod in the same shader but do not flap: keep them out of the cloth list
func mi_is_plant(n: Node) -> bool:
	var nm := String(n.name).to_lower()
	return nm.contains("flower") or nm.contains("leaf") or nm.contains("plant") or nm.contains("bush") or nm.contains("grass")

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	t += dt
	# the gust value runs every frame (a few float ops): a smooth bell, so the cloth rises, holds and settles
	if gust_t >= 0.0:
		gust_t += dt
		var k := clampf(gust_t / gust_len, 0.0, 1.0)
		g = sin(k * PI); g *= g
		if k >= 1.0: gust_t = -1.0; g = 0.0
	elif t >= next_gust:
		_start_gust()
	if forced >= 0.0: g = forced
	RenderingServer.global_shader_parameter_set(PARAM, g)
	for e in pending: e[0] -= dt
	tick -= dt
	if tick > 0.0: return
	tick = 0.25
	_slow(0.25)

func _start_gust() -> void:
	next_gust = t + randf_range(11.0, 24.0)
	gust_t = 0.0; flapped = false; heard = false
	stats.gusts += 1
	if log_on: print("[snd148] gust %d at %.0fs" % [stats.gusts, t])
	var pl: Node3D = Game.player
	if Device.phone() or pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var quiet: bool = Game.input_locked or _fighting()   # the Amb bus already dips under a spoken line
	if quiet:
		if log_on: print("[snd148] gust quiet (locked %s talking %s fight %s)" % [Game.input_locked, Snd.talking(), _fighting()])
		return
	var pp := pl.global_position
	var near := false
	for s in gust_spots:
		if Vector2(s.x - pp.x, s.z - pp.z).length() < 26.0 and absf(s.y - pp.y) < 14.0: near = true; break
	if not near:
		for o in open_isl:
			if (o[0] as Rect2).has_point(Vector2(pp.x, pp.z)) and absf(float(o[1]) - pp.y) < 8.0: near = true; break
	if not near:
		if log_on: print("[snd148] gust not exposed here")
		return
	heard = true; stats.heard += 1
	var a := randf() * TAU
	wind_dir = Vector3(cos(a), 0, sin(a))
	if gust_p == null:
		gust_p = AudioStreamPlayer3D.new(); gust_p.bus = "Amb"; gust_p.unit_size = 14.0; gust_p.max_distance = 50.0
		gust_p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(gust_p)
	var s: AudioStream = Snd.stream("os_gust")
	if s == null: return
	gust_p.stream = s; gust_p.volume_db = -15.0 + randf_range(-1.5, 0.5); gust_p.pitch_scale = randf_range(0.9, 1.05)
	gust_p.global_position = pp + wind_dir * 7.0 + Vector3(0, 3.0, 0)
	gust_p.play()
	if log_on: print("[snd148] gust heard")

func _fighting() -> bool:
	var d = Snd.director
	return d != null and is_instance_valid(d) and d.combat

func _slow(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	var quiet: bool = Game.input_locked or Snd.talking() or _fighting()
	if Device.phone(): return
	# the gust's moving source rides with him, then the cloth and the rigging answer at its peak
	if gust_p != null and gust_p.playing: gust_p.global_position = pp + wind_dir * 7.0 + Vector3(0, 3.0, 0)
	if heard and not flapped and gust_t > gust_len * 0.3 and not Game.input_locked and not _fighting():
		flapped = true
		_flaps(pp)
	# delayed one-shots
	var keep: Array = []
	for e in pending:
		if e[0] > 0.0: keep.append(e)
		elif not quiet: _one_shot(e)
	pending = keep
	_murmur(pp, dt, quiet)
	_reactions(pp, dt, quiet)

func _one_shot(e: Array) -> void:
	if Snd.has_sound(e[1]):
		Snd.at(e[1], e[2], e[3], 0.06, 0.2)
		if log_on: print("[snd148] ", e[1])

func _flaps(pp: Vector3) -> void:
	var best: Array = []
	for c in cloth:
		var d: float = c.distance_to(pp)
		if d < 16.0 and d > 1.5: best.append([d, c])
	best.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(best.size(), 2):
		var snds := ["s83_kite_flap", "mk_wind_canvas", "os_flagsnap"]
		var n: String = snds[randi() % snds.size()]
		var db := -17.0 if n != "mk_wind_canvas" else -22.0
		pending.append([randf_range(0.15, 0.5) + 0.35 * i, n, best[i][1], db, 1.0]); stats.flaps += 1
	# a creak from the nearest dock spot (every other gust)
	if randf() < 0.5: return
	var bd := 24.0; var bp := Vector3.ZERO
	for s in dock_spots:
		var d: float = (s as Vector3).distance_to(pp)
		if d < bd: bd = d; bp = s
	if bp != Vector3.ZERO:
		pending.append([randf_range(0.5, 1.0), "a35_rope_creak", bp, -12.0, 1.0]); stats.creaks += 1

## one looping murmur on the middle of the nearest group of townsfolk
func _murmur(pp: Vector3, dt: float, quiet: bool) -> void:
	scan_t -= dt
	var want := 0.0
	if scan_t <= 0.0:
		scan_t = 0.5
		var pts: Array = []
		for n in get_tree().get_nodes_in_group("ambient_citizens"):
			if n is Node3D and (n as Node3D).visible and (n as Node3D).is_inside_tree():
				var p: Vector3 = (n as Node3D).global_position
				if Vector2(p.x - pp.x, p.z - pp.z).length() < 24.0 and absf(p.y - pp.y) < 8.0: pts.append(p)
		var best := 0; var bc := Vector3.ZERO
		for a in pts:
			var cnt := 0; var sum := Vector3.ZERO
			for b in pts:
				if Vector2(a.x - b.x, a.z - b.z).length() < 4.5: cnt += 1; sum += b
			if cnt > best: best = cnt; bc = sum / float(cnt)
		if best >= 3 and not quiet:
			murmur_at = bc + Vector3(0, 1.3, 0); want = clampf(float(best - 2) / 3.0, 0.4, 1.0)
		murmur_want = want
	if murmur_p == null:
		if murmur_want <= 0.0: return
		var s: AudioStream = Snd.stream("plaza_crowd")
		if s == null: return
		s = s.duplicate(); if "loop" in s: s.loop = true
		murmur_p = AudioStreamPlayer3D.new(); murmur_p.stream = s; murmur_p.bus = "Amb"; murmur_p.unit_size = 4.0; murmur_p.max_distance = 26.0
		murmur_p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; murmur_p.volume_db = -60.0; murmur_p.pitch_scale = 1.06
		add_child(murmur_p)
	if quiet: murmur_want = 0.0
	murmur_k = move_toward(murmur_k, murmur_want, dt * 0.4)
	if murmur_k > 0.01:
		if not murmur_p.playing: murmur_p.play(randf() * 15.0)
		murmur_p.global_position = murmur_p.global_position.lerp(murmur_at, 0.5) if murmur_p.playing and murmur_p.global_position != Vector3.ZERO else murmur_at
		Snd.set_db(murmur_p, -26.0 + linear_to_db(murmur_k))
	elif murmur_p.playing: murmur_p.stop()

var murmur_want := 0.0

## life134's sidesteps and startles (it counts them in `stats`; the newest entries tell where)
func _reactions(pp: Vector3, dt: float, quiet: bool) -> void:
	react_cd -= dt
	if l134 == null or not is_instance_valid(l134):
		l134 = L.get_node_or_null("Life134") if L != null else null
		if l134 == null: return
		last_steps = l134.stats.steps; last_starts = l134.stats.startles
		return
	var ds: int = l134.stats.steps - last_steps
	var dh: int = l134.stats.startles - last_starts
	last_steps = l134.stats.steps; last_starts = l134.stats.startles
	if (ds <= 0 and dh <= 0) or quiet or react_cd > 0.0: return
	var at := Vector3.ZERO
	if l134.amb.size() > 0 and l134.amb.back().n is Node3D: at = (l134.amb.back().n as Node3D).global_position
	elif l134.steps.size() > 0 and l134.steps.back().p.get("node") is Node3D: at = (l134.steps.back().p.node as Node3D).global_position
	else: return
	if at.distance_to(pp) > 14.0: return
	react_cd = 2.5
	if dh > 0 and not gasp_ids.is_empty() and randf() < 0.5 and preload("res://scripts/level/voice176/voice176.gd").world_ok("citizen", 1.5):
		var gp := AudioStreamPlayer3D.new()
		gp.stream = load("res://audio/voice/%s.ogg" % gasp_ids.pick_random()); gp.bus = "World"; gp.unit_size = 6.0; gp.max_distance = 30.0
		gp.volume_db = -9.0; gp.pitch_scale = randf_range(1.05, 1.2)
		add_child(gp); gp.global_position = at + Vector3(0, 1.4, 0); gp.finished.connect(gp.queue_free); gp.play(); stats.haps += 1
		if log_on: print("[snd148] hup")
	if ds > 0 or dh > 0:
		for i in 2:
			pending.append([0.05 + 0.13 * i, "step_stone", at, -19.0, 1.0])
		stats.scuffs += 1
