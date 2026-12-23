extends Node3D
## life77: the ambient citizens notice Vesk (priorities 2 and 3, "the world comes to life and answers the player").
## A small shared hook: every ambient person that life43 (life/life.gd) and life48/life70 (life48/life48.gd) build is
## put in the group "ambient_citizens" with a meta "c77" entry (Life77.tag), so anything can find them, and their
## owner scripts give way (a `h77` hold time on the owner's own record) while a reaction plays. The director here then:
##   greet      in an area Vesk has freed, calm citizens within ~8 m glance round (turn toward him), some wave or hop,
##              now and then one calls out a short cheer (the existing citizen voice lines). Per-person cooldowns, only a
##              few at once, and about one in five never reacts, so it is not a wall of waving.
##   celebrate  when an area is freed (Game.objective_done, the same zones as liberation.gd) the citizens near him cheer
##              and hop one after another, peekers pop up, a few confetti and streamer bursts go off over them, a crowd
##              cheer plays; then everyone settles back into their own routines.
##   flinch     while bots fight near Vesk the citizens close to that fight duck (cower), turn away and shuffle a step
##              back from it (only if the spot is clear), and come back when it is over.
## Cheap: the group is read 4 times a second and only people within ~30 m count; a few reactions at a time; bursts are
## six pooled CPUParticles3D with one shared material each, made on the first celebration; no lights, no instance uniforms;
## phones react nearer and use smaller bursts (Device.scale / Device.reach). Existing SFX only.
## Flags: --no-life77 (off), --life77-test (headless check, areas/zzzzz_life77.gd + life77_test.gd), --life77-debug.

const Device := preload("res://scripts/device.gd")
const L1044 := preload("res://scripts/level/l1044/l1044.gd")   # l1044: they duck in place, no slide
const LibS := preload("res://scripts/systems/liberation.gd")
const S83 := preload("res://scripts/level/snd83/snd83.gd")
const GROUP := "ambient_citizens"
const GREET_R := 8.0
const AWAY_CLIPS := ["wave", "wave", "hop", "look"]

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-life77")
static func now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

## owners ask this about their own record: is a reaction holding this person?
static func held(it: Dictionary) -> bool: return float(it.get("h77", 0.0)) > now()

## put a person in the hook. n: the model/holder node, ap: its AnimationPlayer (may be null), src: "l43" or "l48",
## it: the owner's own record (given back to them through h77/h77c/h77f), sp: species key (frog, bird, mole, goat)
static func tag(n: Node3D, ap: AnimationPlayer, src: String, it: Dictionary, sp: String) -> void:
	if n == null or n.is_in_group(GROUP): return
	n.add_to_group(GROUP)
	n.set_meta("c77", {n = n, ap = ap, src = src, it = it, sp = sp, cd = randf() * 6.0, hold = 0.0, kind = "", clip = "", prev = "",
		yaw0 = n.rotation.y, face = 0.0, off = Vector3.ZERO, off_t = Vector3.ZERO, area = null, never = randf() < 0.2, cele = 0.0})

## life43 spots: tag the people that stand still (chat, vendor, ladder), not the ones that walk or run a route
static func tag_spot(g: Dictionary) -> void:
	if not on(): return
	var p: Dictionary = g.p
	match String(g.d.k):
		"chat":
			for a in p.who: tag(a.node, a.ap, "l43", a, String(g.d.sp[0]) if a == p.who[0] else String(g.d.sp[1]))
		"vendor", "ladder":
			var w: Dictionary = p.who
			tag(w.node, w.ap, "l43", w, String(g.d.get("sp", "mole")))

# ------------------------------------------------------------------ the director
var debug := OS.get_cmdline_user_args().has("--life77-debug")
var scan_t := 1.0
var act: Array = []                 # entries with a reaction or an offset in progress
var lib_node: Node
var voice: AudioStreamPlayer3D
var voice_gap := 0.0
var voice_cache := {}
var cele: Dictionary = {}           # the celebration in progress: { area, t, bursts: [[time, kind]], started: bool }
var burst_pool: Array = []
var burst_i := 0
var fights := false
var stats := {tagged = 0, greets = 0, cheers = 0, flinches = 0, celebrations = 0, bursts = 0}
var _ray := PhysicsRayQueryParameters3D.new()
var reach := Device.reach()

func _ready() -> void:
	_ray.collision_mask = 1
	Game.objective_done.connect(_on_done)

func _on_done(id: String) -> void:
	for a in LibS.AREAS:
		if LibS.AREAS[a].zone == id and a != "yard": celebrate(a, 2.2)

func _lib() -> Node:
	if lib_node == null or not is_instance_valid(lib_node): lib_node = Game.main.get_node_or_null("Liberation") if Game.main else null
	return lib_node

func _area(e: Dictionary) -> String:
	if e.area == null:
		var l := _lib()
		if l == null or l.get("L") == null: return ""       # not scanned yet: ask again next time
		e.area = l.area_at((e.n as Node3D).global_position)
	return e.area

func liberated(e: Dictionary) -> bool:
	var a := _area(e)
	if a == "" or not LibS.AREAS.has(a): return false
	return Game.is_complete(LibS.AREAS[a].zone)

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.25
		_scan()
	if not act.is_empty(): _drive(dt)
	if not cele.is_empty(): _cele(dt)

func _player() -> Node3D:
	var p: Node3D = Game.player
	return p if p and is_instance_valid(p) and p.is_inside_tree() else null

func _scan() -> void:
	var pl := _player()
	if pl == null or Game.input_locked or get_tree().paused: return
	var pp := pl.global_position
	# where bots fight near Vesk
	var bots: Array = []
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead") and b.get("dead") != true:
			var bp := (b as Node3D).global_position
			if bp.distance_to(pp) < 26.0: bots.append(bp)
	fights = not bots.is_empty()
	var busy := 0
	for e in act: if e.kind == "greet" or e.kind == "cheer": busy += 1
	var t := now()
	var total := 0
	for n in get_tree().get_nodes_in_group(GROUP):
		total += 1
		if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree() or not n.has_meta("c77"): continue
		var e: Dictionary = n.get_meta("c77")
		var gp := (n as Node3D).global_position
		var dx := gp.x - pp.x; var dz := gp.z - pp.z
		var d := sqrt(dx * dx + dz * dz)
		if d > 34.0 or absf(gp.y - pp.y) > 4.0: continue
		# a fight close to this person: duck and turn away from it
		var near_b := Vector3.ZERO; var nd := 11.0
		for b in bots:
			var bd: float = (b as Vector3).distance_to(gp)
			if bd < nd: nd = bd; near_b = b
		if near_b != Vector3.ZERO:
			var away := Vector3(gp.x - near_b.x, 0, gp.z - near_b.z)
			if away.length() < 0.1: away = Vector3(dx, 0, dz)
			away = away.normalized()
			if e.kind != "flinch": stats.flinches += 1
			_start(e, "cower", atan2(away.x, away.z), 1.6, "flinch", L1044.step(away * 0.8))      # l1044
			continue
		if e.kind == "flinch": continue          # holds until it runs out, then goes back
		# a calm greeting
		if e.never or t < e.cd or busy >= 3 or d > GREET_R * minf(reach, 1.0) or d < 1.0 or e.hold > t: continue
		if not liberated(e): continue
		if preload("res://scripts/level/afk301/afk301.gd").no_cheers(): continue     # afk301: they lose interest in a Vesk who isn't moving
		if randf() > 0.45: continue              # not everyone the moment he is in range
		var face := atan2(-dx, -dz)
		var r := randf()
		if r < 0.42: _start(e, "", face, randf_range(1.6, 2.6), "greet")                          # a glance round
		elif r < 0.72: _start(e, "wave", face, randf_range(1.8, 3.0), "greet")
		elif r < 0.88: _start(e, "hop", face, randf_range(1.2, 2.0), "greet")
		else:
			_start(e, "shout", face, randf_range(1.6, 2.4), "cheer")
			_cheer_voice(e)
		e.cd = t + randf_range(22.0, 45.0)
		stats.greets += 1
		busy += 1
	stats.tagged = total
	if debug and Engine.get_process_frames() % 120 < 8: print("[life77] ", stats, " active ", act.size())

## a reaction on one person. clip "" keeps what they were doing (just turns); off = a step away from a fight
func _start(e: Dictionary, clip: String, face: float, dur: float, kind: String, off := Vector3.ZERO) -> void:
	var t := now()
	var it: Dictionary = e.it
	e.hold = t + dur; e.kind = kind; e.face = face
	if off != Vector3.ZERO and e.off_t == Vector3.ZERO: e.off_t = _clear_step(e, off)
	if e.src == "l48":
		it.h77 = e.hold; it.h77c = clip if clip != "" else String(it.get("base", "idle")); it.h77f = face
	else:
		it.h77 = e.hold
		if clip != "" and it.ap != null and it.ap.has_animation(clip) and it.clip != clip:
			if e.prev == "": e.prev = String(it.clip)
			it.clip = clip
			if not preload("res://scripts/level/left492/left492.gd").hold(it, it.ap, clip, 0.2): it.ap.play(clip, 0.2); preload("res://scripts/level/repeat271/repeat271.gd").phase(it.ap, clip)   # repeat271
	if not act.has(e): act.append(e)

## the step back from a fight, kept only when there is floor there and nothing in the way
func _clear_step(e: Dictionary, off: Vector3) -> Vector3:
	var n: Node3D = e.n
	var sp := get_world_3d().direct_space_state
	if sp == null: return Vector3.ZERO
	var from := n.global_position + Vector3(0, 0.7, 0)
	_ray.from = from; _ray.to = from + off + off.normalized() * 0.5
	if not sp.intersect_ray(_ray).is_empty(): return Vector3.ZERO
	var q := n.global_position + off
	_ray.from = q + Vector3(0, 0.8, 0); _ray.to = q - Vector3(0, 0.6, 0)
	var h := sp.intersect_ray(_ray)
	if h.is_empty() or absf(h.position.y - n.global_position.y) > 0.3: return Vector3.ZERO
	return off

func _drive(dt: float) -> void:
	var t := now()
	var keep: Array = []
	for e in act:
		if not is_instance_valid(e.n):
			continue
		var n: Node3D = e.n
		var live: bool = e.hold > t
		# slide back from a fight and return again
		var tgt: Vector3 = e.off_t if live and e.kind == "flinch" else Vector3.ZERO
		if e.off != tgt:
			var nxt: Vector3 = (e.off as Vector3).move_toward(tgt, 1.6 * dt)
			n.global_position += nxt - e.off
			e.off = nxt
		if e.src == "l43":
			var par := n.get_parent() as Node3D
			var pyaw := par.global_rotation.y if par else 0.0
			var want: float = (e.face - pyaw) if live else e.yaw0
			n.rotation.y = lerp_angle(n.rotation.y, want, 1.0 - exp(-7.0 * dt))
		if live:
			keep.append(e)
			continue
		# over: put them back (their owner takes the clips again)
		e.kind = ""; e.off_t = Vector3.ZERO
		var it: Dictionary = e.it
		if e.src == "l43":
			it.h77 = 0.0
			if it.ap != null and e.prev != "" and it.ap.has_animation(e.prev):
				it.clip = e.prev; it.ap.play(e.prev, 0.25)
			e.prev = ""
			if e.off != Vector3.ZERO or absf(angle_difference(n.rotation.y, e.yaw0)) > 0.02: keep.append(e)
		else:
			it.h77 = 0.0
			if e.off != Vector3.ZERO: keep.append(e)
	act = keep

# ------------------------------------------------------------------ voice
func _cheer_voice(e: Dictionary) -> void:
	if voice_gap > now(): return
	var sn: Node = Snd
	if sn.get("voice_player") and sn.voice_player and sn.voice_player.playing: return
	var ids: Array = []
	for i in range(1, 4):
		for pre in ["lib_%s_thanks_%d", "panic_%s_cheer_%d"]:
			var id: String = pre % [e.sp, i]
			if not voice_cache.has(id): voice_cache[id] = ResourceLoader.exists(Snd.vpath(id))
			if voice_cache[id]: ids.append(id)
	ids = preload("res://scripts/level/l858/l858.gd").fresh(ids)     # l858
	if ids.is_empty(): return
	if voice == null:
		voice = AudioStreamPlayer3D.new(); voice.bus = "World"; voice.unit_size = 7.0; voice.max_distance = 40.0
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(voice)
	if voice.playing or not preload("res://scripts/level/voice176/voice176.gd").world_ok("citizen", 3.0): return
	var id: String = preload("res://scripts/level/repeat271/repeat271.gd").pick_line(ids, ids[randi() % ids.size()])   # repeat271
	voice.stream = load(Snd.vpath(id))
	voice.volume_db = -3.0 + preload("res://scripts/level/vo282/vo282.gd").db(id); voice.pitch_scale = randf_range(0.97, 1.05)   # vo282
	voice.global_position = (e.n as Node3D).global_position + Vector3(0, 1.4, 0)
	voice.play(); preload("res://scripts/level/l978/l978.gd").spoke(voice, id)     # l978: the others know, also when it is too far off for a subtitle
	voice_gap = now() + randf_range(7.0, 12.0)
	stats.cheers += 1
	var txt: String = preload("res://scripts/level/a11y500/a11y500.gd").words(id, Snd.subtitle(id) if Snd.has_method("subtitle") else "")   # a11y500: the cheers' words too
	var pl := _player()
	if txt != "" and pl and preload("res://scripts/level/a11y500/a11y500.gd").heard(voice, pl.global_position.distance_to(voice.global_position), -3.0):   # a11y500: was < 12 m
		Snd.line_started.emit(id, {frog = "dockhand", bird = "traveller", mole = "shopkeeper", goat = "tourist"}.get(e.sp, "citizen"), txt)

# ------------------------------------------------------------------ the liberation celebration
## an area has just been freed: its citizens near Vesk cheer one after another, confetti goes off, then it settles
func celebrate(area: String, delay := 2.2) -> void:
	if not on() or not cele.is_empty(): return
	cele = {area = area, t = -delay, started = false, bursts = []}
	stats.celebrations += 1
	if debug: print("[life77] celebrate ", area)

func _cele(dt: float) -> void:
	cele.t += dt
	var c: Dictionary = cele
	if c.t < 0.0: return
	var pl := _player()
	if pl == null: cele = {}; return
	var pp := pl.global_position
	if not c.started:
		c.started = true
		# the people near him (this area), each starting a moment apart; a few stay quiet
		var n := 0
		for node in get_tree().get_nodes_in_group(GROUP):
			if not is_instance_valid(node) or not (node as Node3D).is_visible_in_tree() or not node.has_meta("c77"): continue
			var e: Dictionary = node.get_meta("c77")
			var gp := (node as Node3D).global_position
			if Vector2(gp.x - pp.x, gp.z - pp.z).length() > 38.0 * minf(reach, 1.0) or absf(gp.y - pp.y) > 6.0: continue
			if _area(e) != c.area or e.never: continue
			e.cele = c.t + randf() * 3.0
			n += 1
			if n >= Device.scale(14, 6): break
		n += preload("res://scripts/level/l949/l949.gd").cheer(self, c.area, pp, Device.scale(14, 6) - n)      # l949: the panic crowd's people too
		c.n = n
		if preload("res://scripts/level/l949/l949.gd").quiet(n): cele = {}; return      # l949: nobody here, no confetti
		var pops: int = Device.scale(5, 2)
		for i in pops: c.bursts.append([0.4 + i * 1.3 + randf() * 0.4, "confetti" if i % 3 != 2 else "streamer"])
		Snd.at("crowd_walla_cheer", pp + Vector3(0, 2, 0), -6.0, 0.02)
	for node in get_tree().get_nodes_in_group(GROUP):
		if not is_instance_valid(node) or not node.has_meta("c77"): continue
		var e: Dictionary = node.get_meta("c77")
		if e.cele > 0.0 and c.t >= e.cele:
			e.cele = 0.0
			var gp := (node as Node3D).global_position
			var face := atan2(pp.x - gp.x, pp.z - gp.z)
			var cl: String = ["hop", "wave", "shout", "wave", "hop"][randi() % 5]
			_start(e, cl, face, randf_range(3.5, 6.0), "cheer")
			if cl == "shout" and randf() < 0.6: _cheer_voice(e)
	var left: Array = []
	for b in c.bursts:
		if c.t >= b[0]: _burst(c, b[1])
		else: left.append(b)
	c.bursts = left
	if c.t > 9.0 and left.is_empty(): cele = {}

## over a cheering person (or in front of Vesk when nobody is about)
func _burst(c: Dictionary, kind: String) -> void:
	var pl := _player()
	var pp := pl.global_position
	var spots: Array = []
	for node in get_tree().get_nodes_in_group(GROUP):
		if not is_instance_valid(node) or not node.has_meta("c77"): continue
		var e: Dictionary = node.get_meta("c77")
		if e.kind == "cheer" and e.hold > now(): spots.append((node as Node3D).global_position)
	spots.append_array(preload("res://scripts/level/l949/l949.gd").spots())      # l949
	var at: Vector3
	if spots.is_empty():
		var fw := -pl.global_transform.basis.z; fw.y = 0
		at = pp + fw.normalized() * 4.0 + Vector3(0, 2.2, 0)
	else:
		at = (spots[randi() % spots.size()] as Vector3) + Vector3(0, 2.4, 0)
	_emit(at, kind)

var _mats := {}
var _meshes := {}
func _emit(at: Vector3, kind: String) -> void:
	S83.pop(at)
	if burst_pool.is_empty():
		for i in 6:
			var p := CPUParticles3D.new(); p.one_shot = true; p.emitting = false; p.local_coords = false
			add_child(p); burst_pool.append(p)
	var p: CPUParticles3D = burst_pool[burst_i % burst_pool.size()]
	burst_i += 1
	if not _mats.has("m"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["m"] = m
		var g := Gradient.new(); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
		g.colors = PackedColorArray([Color(1.0, 0.45, 0.4), Color(1.0, 0.82, 0.3), Color(0.4, 0.82, 0.55), Color(0.4, 0.7, 1.0), Color(0.85, 0.55, 0.95)])
		_mats["g"] = g
		var q := QuadMesh.new(); q.size = Vector2(0.14, 0.09); _meshes["confetti"] = q
		var s := QuadMesh.new(); s.size = Vector2(0.05, 0.55); _meshes["streamer"] = s
	p.mesh = _meshes[kind]; p.material_override = _mats["m"]
	p.color_initial_ramp = _mats["g"]
	var streamer := kind == "streamer"
	p.amount = Device.scale(12 if streamer else 30, 6)
	p.lifetime = 2.4 if streamer else 2.0
	p.explosiveness = 0.96
	p.direction = Vector3.UP; p.spread = 38.0 if streamer else 75.0
	p.initial_velocity_min = 4.0 if streamer else 2.5; p.initial_velocity_max = 8.0 if streamer else 6.5
	p.gravity = Vector3(0, -5.5 if streamer else -4.0, 0)
	p.damping_min = 0.6; p.damping_max = 1.4
	p.angle_min = 0.0; p.angle_max = 360.0
	p.angular_velocity_min = -240.0; p.angular_velocity_max = 240.0
	p.scale_amount_min = 0.8; p.scale_amount_max = 1.5
	p.global_position = at
	p.restart(); p.emitting = true
	stats.bursts += 1
