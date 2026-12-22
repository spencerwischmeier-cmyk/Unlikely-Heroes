extends Node
## windsnd365 (H164, 2026-12-13): the wind you see is the wind you hear. `--no-windsnd365` = off (phones: off, like wind225).
## See /mnt/project-files/manager/windsnd365/report.md.
##
## wind225 moves every flag, awning, tree and tuft with one wind: a broad gust band (~84 m apart) rolls downwind at 6 m/s.
## The sound did not follow it: one 2D wind bed played at the same level everywhere on the ground (only height and a
## roof changed it), and snd148's heard gust came on its own random timer. Now, from the same maths (wind225.strength_at,
## on the same clock as the shaders' TIME, kept by Snd's _process):
##   bed     the director's wind_loop level follows how exposed the listener is: open sky (audio_space's cover), open
##           sides (8 short rays, so a narrow alley or a walled yard is calm), height (roofs, the Mast, the viaduct) and
##           swaying things nearby; then it swells by a few dB as the visible band passes the listener. Under a deck or
##           in a closed alley with nothing moving it drops to a whisper (no constant wind where nothing moves).
##   route   audio_space's route wind bed (viaducts, bridges, gantries) gets the same exposure and gust (one shared line).
##   swell   one 3D wind loop (Amb bus) sits on the nearest gust band crest, along the wind line through the listener:
##           the gust is heard coming from upwind, passes over and goes on downwind, as the flags show it.
##   gust    snd148's heard gust (os_gust, the cloth bell `wind_gust`) is started so that its peak lands when the band
##           crest reaches the listener (was a random 11-24 s timer); it still plays only where it is exposed.
##   cloth   up to 2 pooled 3D loops (canvas for awnings/bunting/parasols, flag flap for banners/pennants/flags) on the
##           nearest big swaying cloth within 20 m; level = the visible gust at that cloth, so the near flag swells
##           before the bunting behind it. The existing fixed flag/canvas loops (Mast flags, Parasol Lane) follow it too.
##   cables  snd50's cable-wind beds swell and settle with the band at their spot (-6.5 dB calm .. +1.5 dB on a crest).
##   leaves  trees and big bushes within 18 m rustle (os_leaves one-shots) more often and louder as the band reaches them.
## Existing sounds only. Cost: one scan of swaying meshes after the build (sliced), then 4 Hz work (8 short rays, a few
## sums) and 3 3D players at most. Fights: swell and cloth sit back. Cutscenes: left to the cutscene's own wind.
const Device := preload("res://scripts/device.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const FL := preload("res://scripts/level/flake265/flake265.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-windsnd365")
static var inst: Node = null
## the shaders' TIME: Snd adds each frame's (scaled) process step, the same step the renderer adds (Godot main.cpp)
static var clk := 0.0
static var _roll := -1.0

static func tick_clock(dt: float) -> void:
	if _roll < 0.0: _roll = float(ProjectSettings.get_setting("rendering/limits/time/time_rollover_secs", 3600.0))
	clk = fmod(clk + dt, _roll)

## dB added to audio_space's route wind bed (viaducts, bridges, gantries): calm under a deck, swelling with the band
static func route_db() -> float:
	return float(inst.route_off) if inst != null and is_instance_valid(inst) else 0.0

static func usable() -> bool:
	return ON and W225.on() and not Device.phone()

## how hard the visible wind blows at p right now, 0 (between bands) .. 1 (on a band crest)
static func gust01(p: Vector3) -> float:
	return clampf((W225.strength_at(p, clk) / W225.STRENGTH - 0.7) / W225.GUSTY, 0.0, 1.0)

## signed distance (m, along the wind) from p to the nearest band crest: < 0 upwind (coming), > 0 downwind (gone)
static func crest_offset(p: Vector3) -> float:
	var d := W225.dir()
	var u := p.x * d.x + p.z * d.y
	var lam := TAU / W225.BAND
	var c0 := (PI * 0.5) / W225.BAND + clk * W225.SPEED      # a crest's position along the axis
	return wrapf(c0 - u, -lam * 0.5, lam * 0.5)

static func down3() -> Vector3:
	var d := W225.dir()
	return Vector3(d.x, 0.0, d.y)

const SIDE := 14.0
const KINDS := {"flag": ["mast_flag_loop", -15.0, 5.0, 26.0], "cloth": ["mk_wind_canvas", -17.0, 5.0, 24.0]}
const FIXED := ["mast_flag_loop", "mk_wind_canvas"]    # existing fixed wind loops that now follow the gust

var L: Node
var log_on := OS.get_cmdline_user_args().has("--windsnd365-log")
var recs: Array = []          # {p, kind ("flag"/"cloth"/"leaf"), w}
var scanned := false
var expo := 0.7               # last exposure (0 under a deck .. ~1 open roof)
var open := 1.0
var movers := 0.0
var bed_db := 0.0
var route_off := 0.0
var _t := 0.0
var _tick := 0.0
var _ray_i := 0
var _open_hits := []
var swell: AudioStreamPlayer3D
var pool: Array = []          # [player, rec or null, kind]
var fixed: Array = []         # existing players we lift and lower: [player, base db]
var last_fire := -100.0
var cost_us := 0
var frames := 0
var stats := {fires = 0, rustles = 0, assigns = 0}
var last_cross := 99.0

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 300          # after the director has written its wind_loop level this frame
	_open_hits.resize(8); _open_hits.fill(false)
	get_tree().node_added.connect(_added)
	_scan.call_deferred()

func _exit_tree() -> void:
	if inst == self: inst = null   # the director writes wind_loop's level again next frame

# ---------------------------------------------------------------- swaying things
func _scan() -> void:
	# after the late passes have swapped their materials and wind225 has patched them (it does so at frame 90)
	# (spike504: 12 s of this level, not of the launch: after a Continue it looked while the level was still being built
	# and missed things; --no-spike504 = the old way)
	var from := Engine.get_physics_frames() if preload("res://scripts/level/spike504/spike504.gd").ON else 0
	while Engine.get_physics_frames() - from < 12 * Engine.physics_ticks_per_second:
		if not await FL.frame(self, true): return
	if L == null or not is_instance_valid(L): return
	var au: Variant = await preload("res://scripts/level/load501/load501.gd").all(L, "AudioStreamPlayer3D", self)
	if au == null: return
	for a in au: if is_instance_valid(a): _fixed_check(a)
	if preload("res://scripts/level/load498/load498.gd").ON and not await FL.frame(self): return
	var cells := {}
	var n := 0
	var gis: Variant = await preload("res://scripts/level/load501/load501.gd").all(L, "GeometryInstance3D", self)
	if gis == null: return
	var ts := Time.get_ticks_usec()
	for gi in gis:
		n += 1
		if preload("res://scripts/level/load498/load498.gd").due(ts, n % 400 == 0):
			if not await FL.frame(self): return
			ts = Time.get_ticks_usec()
		if not is_instance_valid(gi) or not (gi as GeometryInstance3D).is_visible_in_tree(): continue
		var kind := _kind(gi)
		if kind == "": continue
		var ab := (gi as GeometryInstance3D).get_aabb()
		var xf := (gi as Node3D).global_transform
		var pts: Array = []
		if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			var mm := (gi as MultiMeshInstance3D).multimesh
			var xs = gi.get_meta("xforms") if gi.has_meta("xforms") else null
			var cnt := mini(mm.instance_count, 600)
			var same := true
			for i in cnt:
				var t: Transform3D = xs[i] if xs is Array and i < (xs as Array).size() else mm.get_instance_transform(i)
				if i > 0 and t != mm.get_instance_transform(0): same = false
				pts.append([xf * t.origin, (mm.mesh.get_aabb().size * t.basis.get_scale()).length() if mm.mesh else 1.0])
			if same and cnt > 1 and not (xs is Array): pts = [[xf * ab.get_center(), (ab.size * xf.basis.get_scale()).length()]]   # headless reads identity
		else:
			pts.append([xf * ab.get_center(), (ab.size * xf.basis.get_scale()).length()])
		for q in pts:
			var sz: float = q[1]
			if kind == "leaf" and sz < 1.6: continue
			if kind == "cloth" and sz < 1.2: continue
			if kind == "flag" and sz < 0.6: continue
			var p: Vector3 = q[0]
			var key := Vector3i(int(floor(p.x / 6.0)), int(floor(p.y / 6.0)), int(floor(p.z / 6.0)))
			var ck := "%s|%s" % [key, kind]
			if cells.has(ck):
				var r: Dictionary = cells[ck]
				r.w += sz; r.p = r.p.lerp(p, sz / r.w)
			else:
				cells[ck] = {p = p, kind = kind, w = sz}
	recs = cells.values()
	scanned = true
	if log_on:
		var c := {}
		for r in recs: c[r.kind] = int(c.get(r.kind, 0)) + 1
		print("[windsnd365] swaying things: %s" % c)

static func _kind(gi: Node) -> String:
	if gi.has_meta("life144_banner"): return "flag"
	var fam := ""
	var g := gi as GeometryInstance3D
	var mats: Array = []
	if g.material_override: mats.append(g.material_override)
	if g is MeshInstance3D and (g as MeshInstance3D).mesh:
		for s in mini((g as MeshInstance3D).mesh.get_surface_count(), 4): mats.append((g as MeshInstance3D).get_active_material(s))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
		var m := (g as MultiMeshInstance3D).multimesh.mesh
		for s in mini(m.get_surface_count(), 4): mats.append(m.surface_get_material(s))
	for m in mats:
		if m is ShaderMaterial and (m as ShaderMaterial).shader and W225.patched.has((m as ShaderMaterial).shader):
			fam = W225.patched[(m as ShaderMaterial).shader]; break
	match fam:
		"leaf_clump", "garden_foliage": return "leaf"
		"route_pennant", "mast_flag": return "flag"
		"terrace_cloth": return "cloth"
		"life144":
			var nm := String(gi.name).to_lower()
			if nm.contains("flower") or nm.contains("plant") or nm.contains("leaf") or nm.contains("bush") or nm.contains("tree") or nm.contains("hedge"): return "leaf"
			if nm.contains("pennant") or nm.contains("flag") or nm.contains("banner"): return "flag"
			return "cloth"
	return ""

## the fixed wind loops other passes play (Mast flags, Parasol Lane canvas): they follow the gust at their spot
func _added(n: Node) -> void:
	if n is AudioStreamPlayer3D: _fixed_check.call_deferred(n)

func _fixed_check(n) -> void:
	if not is_instance_valid(n) or n.get_parent() == self: return
	var a: AudioStreamPlayer3D = n
	if a.stream == null or a.has_meta("bed") or a.has_meta("n"): return
	if _fixed_name(a) == "": return
	for f in fixed: if f[0] == a: return
	fixed.append([a, a.volume_db])

## the sound an existing looping player plays, by the stream object itself (Snd.loop3's copies, the Mast's own copies)
static func _fixed_name(a: AudioStreamPlayer3D) -> String:
	var s := a.stream
	for k in FIXED:
		if s.resource_path.get_file().get_basename() == k: return k
		var ls = Snd._loop_streams.get(k)
		if ls is AudioStream and ls == s: return k
	var par := a.get_parent()
	if par and "streams" in par and par.streams is Dictionary:
		for k in FIXED:
			var v = par.streams.get(k + "_loop")
			if v is AudioStream and v == s: return k
	return ""

# ---------------------------------------------------------------- per frame / 4 Hz
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_t += dt
	var cam := get_viewport().get_camera_3d()
	var pl: Node3D = Game.player
	if cam == null or pl == null or not is_instance_valid(pl) or not pl.is_inside_tree():
		return
	var ear := cam.global_position
	var locked: bool = Game.input_locked or get_tree().paused
	var fight: bool = Snd.director != null and bool(Snd.director.get("combat"))
	# one side ray a frame (8 directions), so the exposure reads the space around the listener
	_side_ray(pl)
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		_slow(ear, pl, locked, fight)
	# the bed (a 2D loop): exposure + the visible gust at the listener, written after the director every frame
	if not locked and Snd.director:
		var g := gust01(ear)
		var hgt := clampf((pl.global_position.y - 4.0) / 16.0, 0.0, 1.0)
		var e := clampf(expo, 0.0, 1.0)
		var want := clampf(_bed_base() + (g - 0.4) * 8.0 * e * (0.6 + 0.4 * hgt), -22.0, 8.0)
		bed_db = move_toward(bed_db, want, dt * 10.0)
		Snd.loop_extra["wind_loop"] = bed_db + preload("res://scripts/level/a674/a674.gd").wind_db()   # a674: open drops and height
	# the swell rides the crest
	if swell and swell.playing:
		var off := crest_offset(ear)
		swell.global_position = ear + down3() * clampf(off, -32.0, 32.0) + Vector3(0, 5.0, 0)
	cost_us += Time.get_ticks_usec() - t0
	frames += 1

func _bed_base() -> float:
	var hgt := clampf((Game.player.global_position.y - 4.0) / 16.0, 0.0, 1.0)
	var x := expo * (0.45 + 0.35 * hgt + 0.2 * movers)
	return 20.0 * log(maxf(x, 0.03) / 0.55) / log(10.0)

func _side_ray(pl: Node3D) -> void:
	var a := float(_ray_i) * TAU / 8.0
	var from := pl.global_position + Vector3(0, 1.6, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(cos(a), 0.0, sin(a)) * SIDE, 1)
	if pl is CollisionObject3D: q.exclude = [(pl as CollisionObject3D).get_rid()]
	_open_hits[_ray_i] = not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	_ray_i = (_ray_i + 1) % 8

func _slow(ear: Vector3, pl: Node3D, locked: bool, fight: bool) -> void:
	var hits := 0
	for h in _open_hits: if h: hits += 1
	open = lerpf(open, 1.0 - float(hits) / 8.0, 0.5)
	var cover: float = float(Snd.director.get("cover")) if Snd.director and Snd.director.get("cover") != null else 0.0
	var pp := pl.global_position
	var mv := 0.0
	for r in recs:
		var d: float = (r.p as Vector3).distance_to(pp)
		if d < 24.0: mv += minf(float(r.w), 6.0) / (6.0 * (1.0 + d / 6.0))
	movers = clampf(mv, 0.0, 1.0)
	expo = (1.0 - cover) * (0.1 + 0.9 * open * open)   # walls on half the sides: about a third
	var want_r := 0.0 if locked else linear_to_db(maxf(0.08, 0.25 + 0.75 * expo)) + (gust01(ear) - 0.4) * 6.0 * clampf(expo, 0.0, 1.0)
	route_off = snappedf(move_toward(route_off, want_r, 3.0), 0.25)
	_swell(ear, locked, fight)
	_gust(ear, locked)
	_cloth(ear, locked, fight)
	_leaves(ear, locked, fight)
	for f in fixed:
		if not is_instance_valid(f[0]): continue
		var a: AudioStreamPlayer3D = f[0]
		var g := gust01(a.global_position)
		Snd.set_db(a, float(f[1]) + linear_to_db(0.35 + 0.65 * pow(g, 1.5)) + 2.0)
	var keep: Array = []
	for f in fixed: if is_instance_valid(f[0]): keep.append(f)
	fixed = keep
	# snd50's cable-wind beds (wind singing in the cables) swell and settle with the band at their spot
	var ae: Node = L.get_node_or_null("AmbientEmitters") if L else null
	if ae and "beds" in ae:
		for b in ae.beds:
			if not (b.s as Array).has("s50_cable_wind"): continue
			if not b.has("w365"): b.w365 = float(b.db)
			b.db = float(b.w365) + linear_to_db(0.4 + 0.6 * pow(gust01(b.pos), 1.5)) + 1.5

func _swell(ear: Vector3, locked: bool, fight: bool) -> void:
	if swell == null:
		var s: AudioStream = Snd.stream("wind_loop")
		if s == null: return
		s = s.duplicate()
		if "loop" in s: s.loop = true
		swell = AudioStreamPlayer3D.new(); swell.name = "Swell"; swell.stream = s; swell.bus = "Amb"
		swell.unit_size = 12.0; swell.max_distance = 70.0; swell.pitch_scale = 0.82; swell.volume_db = -40.0
		swell.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(swell)
	var hgt := clampf((Game.player.global_position.y - 4.0) / 16.0, 0.0, 1.0)
	var e := clampf(expo * (0.7 + 0.5 * hgt), 0.0, 1.2)
	var want := -40.0 if locked or e < 0.08 else -10.0 + linear_to_db(e * (0.35 + 0.65 * gust01(ear))) - (8.0 if fight else 0.0)
	var v := Snd.fade_db(swell, want, 0.25 * 16.0)
	if v > -39.5 and not swell.playing: swell.play(randf() * 5.0)
	elif v <= -39.5 and swell.playing: swell.stop()

## snd148's heard gust starts so its bell peaks (gust_len / 2 in) as the band crest reaches the listener
func _gust(ear: Vector3, locked: bool) -> void:
	var s148: Node = L.get_node_or_null("Snd148") if L else null
	if s148 == null or s148.get("next_gust") == null: return
	s148.next_gust = float(s148.t) + 1.0e6          # its own timer is retired; the visible band times it now
	var arrive := -crest_offset(ear) / W225.SPEED    # s until the crest is here (< 0: passed)
	var lead := float(s148.gust_len) * 0.5
	if last_cross > lead and arrive <= lead and arrive > 0.0 and float(s148.gust_t) < 0.0 and _t - last_fire > 9.0 and not locked:
		if randf() < 0.75:
			last_fire = _t; stats.fires += 1
			s148._start_gust()
			s148.wind_dir = -down3()                  # upwind, as wind225 sets it (its random pick would last a frame)
			var gp: AudioStreamPlayer3D = s148.gust_p
			if gp and gp.playing: gp.global_position = Game.player.global_position - down3() * 7.0 + Vector3(0, 3.0, 0)
			if log_on: print("[windsnd365] gust at %.1fs (crest %.1f s away)" % [_t, arrive])
	last_cross = arrive

func _cloth(ear: Vector3, locked: bool, fight: bool) -> void:
	if pool.is_empty():
		for i in 2:
			var p := AudioStreamPlayer3D.new(); p.name = "Cloth%d" % i; p.bus = "Amb"; p.volume_db = -40.0
			p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			add_child(p); pool.append([p, null, ""])
	# the two nearest big cloth/flag spots (not where an existing flag/canvas loop already plays)
	var best: Array = []
	if not locked:
		for r in recs:
			if r.kind == "leaf": continue
			var d: float = (r.p as Vector3).distance_to(ear)
			if d < 20.0 and not _has_fixed(r.p): best.append([d, r])
		best.sort_custom(func(a, b): return a[0] < b[0])
	var want: Array = []
	for i in mini(best.size(), 2): want.append(best[i][1])
	for e in pool:
		var p: AudioStreamPlayer3D = e[0]
		var r = e[1]
		if r != null and not want.has(r):
			# fade out, then free the slot
			var v := Snd.fade_db(p, -40.0, 0.25 * 40.0)
			if v <= -39.5: p.stop(); e[1] = null
			continue
		if r != null: want.erase(r)
	for e in pool:
		if e[1] == null and not want.is_empty():
			var r: Dictionary = want.pop_front()
			var k: Array = KINDS[r.kind]
			var s: AudioStream = _loop_stream(k[0])
			if s == null: continue
			var p: AudioStreamPlayer3D = e[0]
			p.stream = s; p.unit_size = k[2]; p.max_distance = k[3]; p.global_position = r.p
			p.volume_db = -40.0; p.set_meta("_db", -40.0); p.pitch_scale = randf_range(0.94, 1.06)
			p.play(randf() * maxf(s.get_length() - 0.3, 0.0))
			e[1] = r; e[2] = r.kind; stats.assigns += 1
	for e in pool:
		if e[1] == null: continue
		var r: Dictionary = e[1]
		var g := gust01(r.p)
		var big := clampf(float(r.w) / 6.0, 0.4, 1.0)
		var v: float = float(KINDS[r.kind][1]) + linear_to_db(big * (0.25 + 0.75 * pow(g, 1.5))) - (6.0 if fight else 0.0)
		Snd.fade_db(e[0], v, 0.25 * 20.0)

var _lstreams := {}
func _loop_stream(n: String) -> AudioStream:
	if _lstreams.has(n): return _lstreams[n]
	var s: AudioStream = Snd.stream(n) if Snd.streams.has(n) else null
	if s == null and ResourceLoader.exists("res://audio/sfx/%s.mp3" % n): s = load("res://audio/sfx/%s.mp3" % n)
	if s != null:
		s = s.duplicate()
		if "loop" in s: s.loop = true
	_lstreams[n] = s
	return s

func _has_fixed(p: Vector3) -> bool:
	for f in fixed:
		if is_instance_valid(f[0]) and (f[0] as AudioStreamPlayer3D).playing and (f[0] as Node3D).global_position.distance_to(p) < 8.0: return true
	return false

## trees and big bushes rustle with the gust that is on them
func _leaves(ear: Vector3, locked: bool, fight: bool) -> void:
	if locked or fight or not Snd.has_sound("os_leaves"): return
	var bd := 18.0; var br = null
	for r in recs:
		if r.kind != "leaf": continue
		var d: float = (r.p as Vector3).distance_to(ear)
		if d < bd: bd = d; br = r
	if br == null: return
	var g := gust01(br.p)
	if randf() < 0.03 + 0.22 * clampf((g - 0.45) / 0.55, 0.0, 1.0):
		Snd.at("os_leaves", br.p + Vector3(randf_range(-1.5, 1.5), 1.0, randf_range(-1.5, 1.5)), -21.0 + 9.0 * g, 0.12, 0.8)
		stats.rustles += 1
