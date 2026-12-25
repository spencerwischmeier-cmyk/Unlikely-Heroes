extends Node3D
## life48: ambient life for the Junkyard, the Market Terrace + Spice Bazaar and the Roof Gardens (built by
## areas/x_life48.gd in final coordinates; Dock Plaza and Cargo Docks are life43's). All of it is scenery with no
## bodies, so it can never block a path or a fight, and it sleeps (hidden, no updates) while Vesk is far away.
##   Junkyard   worker bots (the garden bot model in rust paint) hauling crates between spots, two sorting scrap, a
##              patch-up welder with sparks, small birds on the heaps that flap off when Vesk comes near.
##   Market     a vendor at each of a few stalls who waves when Vesk passes, a pair of shoppers chatting, a stall
##              keeper who ducks behind his counter while bots are about and pops up to look when it is quiet,
##              pigeons on the canopies and rails that take off when he comes near.
##   Gardens    gardeners (citizen models) with a watering can and a spray of drops, a bot on the beds, sparrows.
## Everyone ducks (cower) when a bot is close, and when a fight ends nearby the people cheer and the peekers pop up.
## People are the existing citizen models (models/citizens/*.glb, clips idle/wave/carry/look/cower/hop/shout).
## Spots are picked at runtime: random cells of a rect are kept only if a ray finds flat floor at the right height
## and nothing blocks the standing circle, so a prop in the way just drops that spot. Counts shrink on phones
## (Device.scale), phone people cast no shadows, far people animate every few frames.
## Flags: --no-life48 (all), --no-life48-people, --no-life48-bots, --no-life48-birds, --life48-log (prints what was placed).

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const G518 := preload("res://scripts/level/gate518/gate518.gd")
const L949 := preload("res://scripts/level/l949/l949.gd")   # l949: who is shown 24 m below stays shown when Vesk jumps
const B513 := preload("res://scripts/level/bird513/bird513.gd")   # a bird in flight stays in sight however high it climbs (PC)
const Device := preload("res://scripts/device.gd")
const S83 := preload("res://scripts/level/snd83/snd83.gd")
const Life77 := preload("res://scripts/level/life77/life77.gd")   # life77: the people stand in the "ambient_citizens" group
const O620 := preload("res://scripts/level/o620/o620.gd")   # o620: far things
const O776 := preload("res://scripts/level/o776/o776.gd")
const L977 := preload("res://scripts/level/l977/l977.gd")   # l977: the spice and pots stalls get their keepers
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")   # crowd498: cheaper while off screen
const SPECIES := {frog = "res://models/citizens/cit_frog.glb", bird = "res://models/citizens/cit_bird.glb",
	mole = "res://models/citizens/cit_mole.glb", goat = "res://models/citizens/cit_goat.glb"}
const BOT := "res://models/gardens/garden_bot.glb"
const TINTS := [Color(1, 1, 1), Color(1.0, 0.92, 0.86), Color(0.88, 0.95, 1.0), Color(0.95, 1.0, 0.9)]

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-life48")
static func _flag(f: String) -> bool: return not OS.get_cmdline_user_args().has(f)

static func build(L) -> void:
	var n := Node3D.new(); n.set_script(load("res://scripts/level/life48/life48.gd")); n.name = "Life48"
	L.add_child(n)

var ACT := 60.0 * Device.reach()        # past this from Vesk everything is hidden and still
var NEAR := 24.0 * Device.reach()       # past this people animate every third frame
var items: Array = []
var jobs: Array = []                    # setup steps, one per frame (keeps the load spread out)
var rng := RandomNumberGenerator.new()
var scenes := {}
var mats := {}
var shared := {}
var t := 0.0
var wait := 1.2
var fight := false
var fight_t := 0.0                      # how long the current fight has run
var cheer_t := 0.0
var boss_n: Node3D = null                 # l1127: the living boss near Vesk
const L1127 := preload("res://scripts/level/l1127/l1127.gd")
var bots_pos: Array = []
var bot_clock := 0.0
var shown := true
var log_on := OS.get_cmdline_user_args().has("--life48-log")
var skin_shadows := not Device.phone()

func _ready() -> void:
	rng.seed = 4848
	Game.cutscene_started.connect(func(id: String): if id == "intro": _show(false))
	Game.cutscene_finished.connect(func(id: String): if id == "intro": _show(true))
	_plan()

func _show(v: bool) -> void:
	shown = v
	visible = v

# ------------------------------------------------------------------ the plan (final coordinates)
func _plan() -> void:
	if _flag("--no-life48-bots"):
		# Junkyard: the heap (west), the hull dock (east), the home yard (south), the yard edge lanes
		jobs.append(func(): _hauler(Rect2(-44, 116, 18, 28), 0.0, 9.0, 1))
		jobs.append(func(): _hauler(Rect2(26, 116, 18, 28), 0.0, 9.0, 2))
		jobs.append(func(): _hauler(Rect2(-12, 143, 24, 12), 0.0, 7.0, 3))
		for i in Device.scale(2, 1): jobs.append(func(): _hauler(Rect2(-44, 116, 18, 28) if i == 0 else Rect2(26, 116, 18, 28), 0.0, 2.2, 4 + i))
		jobs.append(func(): _welder(Rect2(24, 118, 20, 24), 0.0))
		jobs.append(func(): _hauler(Rect2(-90, 26, 60, 28), 0.0, 8.0, 7))   # a market porter on the terrace
		# Gardens bot on the beds
		jobs.append(func(): _hauler(Rect2(-85, -20, 30, 20), 8.8, 7.0, 8))
	if _flag("--no-life48-people"):
		# Market: stalls and the lanes between them (terrace x -80..-58, bazaar x -110..-80, y 0)
		jobs.append(func(): _person("mole", Vector3(-71.0, 0, 41.9), PI, "idle", "stall", 1, 0))
		if L977.ON: jobs.append(func(): pass)      # l977: comes last
		else: jobs.append(func(): _person("goat", Vector3(-104.6, 0, 53.9 if preload("res://scripts/level/closeup392/closeup392.gd").ON else 53.6), 0.0, "idle", "stall", 2, 0))   # closeup392 fix-back: out of the spice stall's drawn canopy (0.35 m clear)
		jobs.append(func(): _person("frog", Vector3(-82.9, 0, 45.3 if preload("res://scripts/level/closeup392/closeup392.gd").ON else 44.9), -PI / 2, "idle", "stall", 3, 0))   # closeup392 fix-back: out of the cloth stall's drawn counter (0.4 m clear)
		if L977.ON: jobs.append(func(): pass)
		else: jobs.append(func(): _person("bird", Vector3(-89.6, 0, 51.6), 0.0, "idle", "peek", 0, 0))
		jobs.append(func(): _person("goat", Vector3(-66.8, 0, 36.0), 2.0, "shout", "chat", 2, 0))
		jobs.append(func(): _person("frog", Vector3(-65.2, 0, 35.4), -1.2, "look", "chat", 1, 0))
		# Gardens: two gardeners watering
		jobs.append(func(): _gardener("frog", Rect2(-70, -12, 18, 14), 8.8, 3))
		jobs.append(func(): _gardener("mole", Rect2(-80, -48, 18, 16), 8.8, 2))
	if _flag("--no-life48-birds"):
		var nb := Device.scale(5, 2)
		for i in nb: jobs.append(func(): _bird(Rect2(-46, 114, 92, 40), 0.0, 1.0, 4.0))              # Junkyard heaps and gate
		for i in Device.scale(4, 2): jobs.append(func(): _bird(Rect2(-84, 25, 28, 24), 0.0, 1.4, 4.2))    # terrace canopies and rails
		for i in Device.scale(3, 1): jobs.append(func(): _bird(Rect2(-112, 30, 30, 24), 0.0, 1.4, 4.2))   # bazaar
		for i in Device.scale(4, 2): jobs.append(func(): _bird(Rect2(-90, -30, 50, 30), 8.8, 0.5, 3.0))   # garden hedges and beds
	if L977.ON and _flag("--no-life48-people"): jobs.append(func(): L977.keepers(self))

# ------------------------------------------------------------------ picking spots
func _space() -> PhysicsDirectSpaceState3D: return get_world_3d().direct_space_state

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	if Game.player is CollisionObject3D: q.exclude = [(Game.player as CollisionObject3D).get_rid()]
	return _space().intersect_ray(q)

## flat floor within tol of y under p, or null
func _floor(p: Vector3, y: float, tol := 0.35):
	var h := _ray(Vector3(p.x, y + 3.0, p.z), Vector3(p.x, y - 1.0, p.z))
	if h.is_empty() or absf(h.position.y - y) > tol or h.normal.y < 0.92: return null
	return h.position

## nothing tall within r of a standing spot (props, walls, rails)
func _clear(p: Vector3, r: float) -> bool:
	for k in 8:
		var a := k * TAU / 8.0
		for hy in [0.45, 1.2]:
			var o := p + Vector3(0, hy, 0)
			if not _ray(o, o + Vector3(cos(a), 0, sin(a)) * r).is_empty(): return false
	return true

func _spot(r: Rect2, y: float, rad: float, tries := 60):
	for i in tries:
		var p := Vector3(rng.randf_range(r.position.x, r.end.x), y, rng.randf_range(r.position.y, r.end.y))
		var f = _floor(p, y)
		if f != null and _clear(f, rad): return f
	return null

## the highest flat top within [lo, hi] above y under a random point of r (stall canopies, rails, crates, hedges)
func _perch(r: Rect2, y: float, lo: float, hi: float, tries := 80):
	for i in tries:
		var x := rng.randf_range(r.position.x, r.end.x); var z := rng.randf_range(r.position.y, r.end.y)
		var h := _ray(Vector3(x, y + hi + 1.5, z), Vector3(x, y - 0.5, z))
		if h.is_empty() or h.normal.y < 0.9: continue
		var up: float = h.position.y - y
		if up >= lo and up <= hi: return h.position
	return null

# ------------------------------------------------------------------ models and materials
func _scene(path: String) -> PackedScene:
	if not scenes.has(path): scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return scenes[path]

func _tint(mi: MeshInstance3D, key: String, c: Color) -> void:
	if mi.mesh == null: return
	for si in mi.mesh.get_surface_count():
		var base := mi.mesh.surface_get_material(si)
		if not (base is StandardMaterial3D): continue
		var k := "%s:%d" % [key, si]
		if not mats.has(k):
			var m := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.albedo_color = m.albedo_color * c
			mats[k] = m
		mi.set_surface_override_material(si, mats[k])

func _model(path: String, tint := Color(1, 1, 1), key := "") -> Node3D:
	var holder := Node3D.new()
	var sc := _scene(path)
	if sc == null: return holder
	var m: Node3D = sc.instantiate(); holder.add_child(m)
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	if ap:
		for n in ap.get_animation_list(): ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if skin_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tint != Color(1, 1, 1): _tint(mi, key if key != "" else path, tint)
	return holder

func _mat(key: String, c: Color, emit := 0.0) -> StandardMaterial3D:
	if shared.has(key): return shared[key]
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.8
	if emit > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shared[key] = m
	return m

func _box(sz: Vector3) -> BoxMesh:
	var k := "box%s" % sz
	if not shared.has(k): var b := BoxMesh.new(); b.size = sz; shared[k] = b
	return shared[k]

func _add(node: Node3D, pos: Vector3, yaw: float) -> void:
	add_child(node); node.position = pos; node.rotation.y = yaw

# ------------------------------------------------------------------ people
## kind: "stall" (works at a stall, waves when Vesk passes), "chat" (talks with a neighbour), "peek" (ducks behind a counter)
func _person(species: String, pos: Vector3, yaw: float, clip: String, kind: String, tint: int, _x: int, snap := true) -> void:
	var f = _floor(pos, pos.y, 0.6) if snap else pos
	if f == null:
		if log_on: print("[life48] person %s skipped at %s" % [kind, pos])
		return
	var n := _model(SPECIES[species], TINTS[tint], "%s%d" % [species, tint])
	_add(n, f, yaw); n.scale = Vector3.ONE * rng.randf_range(0.92, 1.05)
	preload("res://scripts/level/citlook495/citlook495.gd").spot(n, species, f)   # citlook495
	preload("res://scripts/level/citlook496/citlook496.gd").spot(n, species, f)   # citlook496
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
	var it := { k = "person", kind = kind, n = n, ap = ap, pos = f, yaw = yaw, base = clip, clip = "", greet = rng.randf() * 6.0, cd = 0.0,
		off = -1.1 if kind == "peek" else 0.0, ph = items.size() % 3, adt = 0.0, near = true, cur_yaw = yaw, w = null, cheer = "" }
	_clip(it, clip)
	items.append(it)
	if Life77.on(): Life77.tag(n, ap, "l48", it, species)
	if log_on: print("[life48] person %s at %s" % [kind, f])

func _gardener(species: String, r: Rect2, y: float, tint: int) -> void:
	var p = _spot(r, y, 1.0)
	if p == null:
		if log_on: print("[life48] gardener found no spot in %s" % r)
		return
	_person(species, p, rng.randf() * TAU, "carry", "water", tint, 0, false)
	if items.is_empty() or items[-1].kind != "water": return
	var it: Dictionary = items[-1]
	var can := Node3D.new(); it.n.add_child(can); can.position = Vector3(0.42, 0.95, 0.38)
	var body := MeshInstance3D.new(); body.mesh = _box(Vector3(0.22, 0.2, 0.28)); body.material_override = _mat("can", Color(0.35, 0.6, 0.55))
	can.add_child(body)
	var spout := MeshInstance3D.new(); spout.mesh = _box(Vector3(0.05, 0.05, 0.3)); spout.material_override = _mat("can", Color(0.35, 0.6, 0.55))
	spout.position = Vector3(0, 0.08, 0.26); spout.rotation.x = 0.4; can.add_child(spout)
	preload("res://scripts/level/drop536/drop536.gd").watering_can(body, spout)   # drop536
	var cp := CPUParticles3D.new(); cp.amount = 10; cp.lifetime = 0.7; cp.emitting = false
	cp.mesh = _drop(); cp.direction = Vector3(0, -0.3, 1); cp.spread = 14.0; cp.initial_velocity_min = 1.0; cp.initial_velocity_max = 1.6
	cp.gravity = Vector3(0, -7, 0); cp.position = Vector3(0, 0.12, 0.42); cp.local_coords = false
	can.add_child(cp); it.w = cp

func _drop() -> Mesh:
	if not shared.has("drop"):
		var q := SphereMesh.new(); q.radius = 0.035; q.height = 0.07; q.radial_segments = 5; q.rings = 3
		q.material = _mat("drop", Color(0.6, 0.85, 1.0), 0.8)
		shared["drop"] = q
	return shared["drop"]

func _clip(it: Dictionary, clip: String, blend := 0.25) -> void:
	if it.clip == clip or it.ap == null: return
	it.clip = clip
	var ap: AnimationPlayer = it.ap
	if ap.has_animation(clip) and preload("res://scripts/level/left492/left492.gd").hold(it, ap, clip, blend): return   # left492
	ap.play(clip if ap.has_animation(clip) else "idle", blend); preload("res://scripts/level/repeat271/repeat271.gd").phase(ap, clip)   # repeat271

# ------------------------------------------------------------------ bots (haulers, sorters, welder)
## walks between two spots `len` apart (len about 2 = sorting in place) carrying a crate and putting it down at the ends
func _hauler(r: Rect2, y: float, len_: float, tint_i: int) -> void:
	var a = _spot(r, y, 0.9)
	if a == null: return
	var b = null
	for i in 30:
		var ang := rng.randf() * TAU
		var c: Vector3 = a + Vector3(cos(ang), 0, sin(ang)) * len_
		var f = _floor(c, y)
		if f == null or not _clear(f, 0.9): continue
		var ok := true
		for k in range(1, 6):   # flat and open all the way along
			var m: Vector3 = a.lerp(f, k / 6.0)
			if _floor(m, y) == null or not _ray(m + Vector3(0, 0.6, 0), m + Vector3(0, 0.6, 0) + (f - a).normalized() * 0.01).is_empty(): ok = false; break
			if not _ray(a + Vector3(0, 0.6, 0), f + Vector3(0, 0.6, 0)).is_empty(): ok = false; break
		if ok: b = f; break
	if b == null:
		if log_on: print("[life48] hauler found no lane in %s" % r)
		return
	var n := _model(BOT, Color(1.0, 0.72, 0.5), "bot_rust")
	var holder := Node3D.new(); holder.add_child(n); n.scale = Vector3.ONE * 0.9
	var crate := MeshInstance3D.new(); crate.mesh = preload("res://scripts/level/drop536/drop536.gd").crate(_box(Vector3(0.5, 0.4, 0.5))); crate.material_override = _mat("crate", Color(0.52, 0.4, 0.26))
	holder.add_child(crate)
	_add(holder, a, 0.0)
	items.append({ k = "bot", n = holder, body = n, crate = crate, a = a, b = b, u = rng.randf(), dir = 1, pause = 0.0, sp = rng.randf_range(0.9, 1.3),
		pos = (a + b) * 0.5, side = 0.0, step = 0.0 })
	if log_on: print("[life48] hauler %s -> %s" % [a, b])

func _welder(r: Rect2, y: float) -> void:
	var p = _spot(r, y, 1.0)
	if p == null: return
	var n := _model(BOT, Color(1.0, 0.8, 0.6), "bot_rust")
	var holder := Node3D.new(); holder.add_child(n); n.scale = Vector3(0.9, 0.78, 0.9)
	_add(holder, p, rng.randf() * TAU)
	var cp := CPUParticles3D.new(); cp.amount = 14; cp.lifetime = 0.5; cp.one_shot = true; cp.explosiveness = 0.9; cp.emitting = false
	var q := SphereMesh.new(); q.radius = 0.025; q.height = 0.05; q.radial_segments = 4; q.rings = 2; q.material = _mat("spark", Color(1.0, 0.7, 0.25), 3.0)
	cp.mesh = q; cp.direction = Vector3(0, 1, 0.4); cp.spread = 55.0; cp.initial_velocity_min = 1.5; cp.initial_velocity_max = 3.2
	cp.gravity = Vector3(0, -9, 0); cp.position = Vector3(0, 0.15, 0.55); cp.local_coords = false
	holder.add_child(cp)
	items.append({ k = "weld", n = holder, p = cp, pos = p, tt = rng.randf() * 2.0 })
	if log_on: print("[life48] welder at %s" % p)

# ------------------------------------------------------------------ birds
func _bird(r: Rect2, y: float, lo: float, hi: float) -> void:
	var p = _perch(r, y, lo, hi)
	if p == null: return
	p = preload("res://scripts/level/l1045/l1045.gd").perch(p, items.filter(func(i): return i.k == "bird").map(func(i): return i.perch))   # l1045: on what is drawn
	if not shared.has("bird_parts"):
		var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 8; s.rings = 4
		shared["bird_parts"] = s
	var col: Color = [Color(0.55, 0.57, 0.62), Color(0.8, 0.78, 0.72), Color(0.45, 0.4, 0.36)][items.size() % 3]
	var bm := _mat("bird%d" % (items.size() % 3), col)
	var n := Node3D.new()
	var body := MeshInstance3D.new(); body.mesh = shared["bird_parts"]; body.material_override = bm; body.scale = Vector3(0.2, 0.18, 0.34); body.position.y = 0.1; n.add_child(body)
	var head := MeshInstance3D.new(); head.mesh = shared["bird_parts"]; head.material_override = bm; head.scale = Vector3(0.12, 0.11, 0.12); head.position = Vector3(0, 0.22, -0.15); n.add_child(head)
	var wings := []
	for s in [-1, 1]:
		var piv := Node3D.new(); piv.position = Vector3(0.09 * s, 0.15, 0); n.add_child(piv)
		var w := MeshInstance3D.new(); w.mesh = _box(Vector3(0.34, 0.02, 0.2)); w.material_override = bm; w.position = Vector3(0.17 * s, 0, 0); piv.add_child(w)
		wings.append(piv)
	_add(n, p, rng.randf() * TAU)
	items.append({ k = "bird", n = n, wl = wings[0], wr = wings[1], perch = p, state = 0, tt = 0.0, vel = Vector3.ZERO, pos = p, ph = rng.randf() * TAU, home_yaw = n.rotation.y })

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if not shown: return
	if wait > 0.0:
		wait -= dt; return
	if not jobs.is_empty():
		(jobs.pop_front() as Callable).call(); return
	dt = F887.cap(dt)
	t += dt
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp := pl.global_position
	bot_clock -= dt
	if bot_clock <= 0.0:
		bot_clock = 0.3
		bots_pos.clear()
		for b in get_tree().get_nodes_in_group("bots"):
			if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead") and b.get("dead") != true:
				bots_pos.append((b as Node3D).global_position)
		var f := false
		for q in bots_pos:
			if (q as Vector3).distance_to(pp) < 34.0: f = true; break
		boss_n = L1127.boss(get_tree(), pp)
		if boss_n: f = true
		if f: fight_t += 0.3
		else:
			if fight and fight_t > 5.0: cheer_t = 7.0
			fight_t = 0.0
		fight = f
	if cheer_t > 0.0: cheer_t -= dt
	var frame := Engine.get_process_frames()
	for it in items:
		if O620.ON and it.get("z620", 0) > 0:      # o620: far off and hidden: looked at again in a few frames
			it.z620 -= 1
			if O620.CHECK: O620.count("life48 far", (it.pos as Vector3).distance_to(pp) > ACT and not it.n.visible)
			continue
		var d: float = (it.pos as Vector3).distance_to(pp)
		var n: Node3D = it.n
		var far := d > ACT or (absf((it.pos as Vector3).y - pp.y) > (24.0 if not n.visible else L949.far_y()) and not B513.aloft(it))
		if far or G518.shut(it):     # gate518: not shown before their zone is won
			if n.visible: n.visible = false
			if d > ACT + 12.0: it.z620 = 4 + (frame + int(n.get_instance_id())) % 4
			continue
		if not n.visible and not (it.k == "bird" and it.state == 2): n.visible = true
		match it.k:
			"person": _person_step(it, dt, pp, d, frame)
			"bot": _bot_step(it, dt, pp, d)
			"weld": _weld_step(it, dt, d)
			"bird": if not it.has("b377"): _bird_step(it, dt, pp, d)   # birds377 flies it

func _near_bot(p: Vector3, r: float) -> bool:
	for q in bots_pos:
		if (q as Vector3).distance_to(p) < r: return true
	return false

func _person_step(it: Dictionary, dt: float, pp: Vector3, d: float, frame: int) -> void:
	var n: Node3D = it.n
	var ap: AnimationPlayer = it.ap
	if ap:
		var near := d < NEAR
		var off := C498.off(it.pos)       # crowd498: off screen their bones move every 6th frame
		if near != it.near or off != it.get("c498", false):
			if off != it.get("c498", false) and it.adt > 0.0: ap.advance(it.adt)
			it.near = near; it.c498 = off
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE if near and not off else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			it.adt = 0.0
		if off or not near:
			it.adt += dt
			if frame % (O776.gap(6) if off else 3) == it.ph: ap.advance(it.adt); it.adt = 0.0
	var scared := _near_bot(it.pos, 14.0)
	var want_off := 0.0
	var face := it.yaw as float
	var clip: String = it.base
	var hide: bool = it.kind == "peek"
	it.cd -= dt
	if scared:
		clip = "cower"
		if hide: want_off = -1.1
	elif cheer_t > 0.0 and d < 40.0:
		clip = ["wave", "hop", "shout"][int(it.ph + it.greet) % 3] if it.cheer == "" else it.cheer
		it.cheer = clip
		face = atan2(pp.x - it.pos.x, pp.z - it.pos.z)
	else:
		it.cheer = ""
		if hide:
			want_off = -1.1 if d > 11.0 else 0.0
			if want_off == 0.0: clip = "look"; face = atan2(pp.x - it.pos.x, pp.z - it.pos.z)
		elif it.kind != "water" or d < 3.0:
			if it.greet > 0.0: it.greet -= dt
			if d < 8.0 and it.cd <= 0.0 and it.greet <= 0.0 and not hide:
				it.greet = 2.6; it.cd = 22.0
			if it.greet > 0.0 and d < 12.0:
				clip = "wave" if it.kind != "chat" else "look"; face = atan2(pp.x - it.pos.x, pp.z - it.pos.z)
		if it.kind == "water" and d < 3.0: clip = "look"; face = atan2(pp.x - it.pos.x, pp.z - it.pos.z)
		if it.kind == "chat" and it.greet <= 0.0 and d >= 8.0: clip = it.base
	if boss_n != null and is_instance_valid(boss_n) and not scared and not hide:      # l1127
		var c := L1127.does(boss_n, it.pos, it.clip)
		if c != "":
			var bp := boss_n.global_position; var away := -1.0 if c == "cower" else 1.0
			scared = true; clip = c; face = atan2((bp.x - it.pos.x) * away, (bp.z - it.pos.z) * away)
	clip = preload("res://scripts/level/l763/l763.gd").shouter(clip, t, it.ph) if not scared and it.cheer == "" else clip      # l763
	if Life77.held(it) and not scared:       # life77: a greeting, a cheer or a duck from a fight
		clip = it.h77c; face = it.h77f; want_off = 0.0
	if it.kind == "stall" or it.kind == "chat" or it.kind == "peek" or it.kind == "water":
		it.cur_yaw = lerp_angle(it.cur_yaw, face, 1.0 - exp(-4.0 * dt))
		n.rotation.y = it.cur_yaw
	if hide or it.off != 0.0:
		it.off = move_toward(it.off, want_off, dt * 1.6)
		n.position.y = it.pos.y + it.off
	_clip(it, clip)
	if it.w != null:
		var cp: CPUParticles3D = it.w
		var on := clip == "carry" and not scared and d < NEAR
		if cp.emitting != on: cp.emitting = on

func _bot_step(it: Dictionary, dt: float, pp: Vector3, d: float) -> void:
	var n: Node3D = it.n
	var a: Vector3 = it.a; var b: Vector3 = it.b
	var len_ := maxf(a.distance_to(b), 0.5)
	var moving := false
	if it.pause > 0.0:
		it.pause -= dt
	else:
		it.u += it.dir * it.sp * dt / len_
		moving = true
		if it.u >= 1.0 or it.u <= 0.0:
			it.u = clampf(it.u, 0.0, 1.0); it.dir = -it.dir; it.pause = rng.randf_range(1.0, 2.4)
			(it.crate as Node3D).visible = it.dir < 0   # carries going back from b, sets it down at b, picks it up at a
	var p: Vector3 = a.lerp(b, it.u)
	# steps aside when Vesk walks close (cosmetic only: it has no body)
	var tp := p - pp; tp.y = 0
	var lat := Vector3(-(b - a).z, 0, (b - a).x).normalized()
	var want := 0.0
	if tp.length() < 2.4:
		want = signf(tp.dot(lat)) * (2.4 - tp.length()) * 0.6
	it.side = lerpf(it.side, want, 1.0 - exp(-6.0 * dt))
	n.position = p + lat * it.side + Vector3(0, 0.03 * absf(sin(t * 9.0 + it.u * 20.0)) if moving else 0.0, 0)
	if moving:
		var dir: Vector3 = (b - a) * float(it.dir)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-8.0 * dt))
	S83.bot(it, n.global_position, d, moving, dt)
	(it.crate as Node3D).position = Vector3(0, 0.95, 0.05) if (it.dir < 0 and it.pause <= 0.0) else Vector3(0, 0.2, 0.55)
	(it.crate as Node3D).visible = true

func _weld_step(it: Dictionary, dt: float, d: float) -> void:
	if d > NEAR: return
	it.tt -= dt
	if it.tt <= 0.0:
		it.tt = rng.randf_range(0.9, 2.4)
		(it.p as CPUParticles3D).restart(); (it.p as CPUParticles3D).emitting = not _near_bot(it.pos, 10.0)
		if (it.p as CPUParticles3D).emitting: S83.weld(it.pos, d)

# state 0 perched, 1 flying off, 2 away, 3 coming back
func _bird_step(it: Dictionary, dt: float, pp: Vector3, d: float) -> void:
	var n: Node3D = it.n
	var wl: Node3D = it.wl; var wr: Node3D = it.wr
	match it.state:
		0:
			var hop := fmod(t * 0.8 + it.ph, 6.0)
			n.position.y = it.perch.y + (0.04 * sin(hop * 40.0) if hop < 0.3 else 0.0)
			wl.rotation.z = 0.0; wr.rotation.z = 0.0
			var near_v := Vector2(pp.x - it.perch.x, pp.z - it.perch.z).length() < 4.5 and absf(pp.y - it.perch.y) < 6.0
			if near_v or _near_bot(it.perch, 7.0):
				it.state = 1; it.tt = 0.0
				var away: Vector3 = it.perch - pp; away.y = 0
				if away.length() < 0.1: away = Vector3(1, 0, 0)
				away = away.normalized().rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
				it.vel = away * rng.randf_range(4.5, 6.0) + Vector3(0, rng.randf_range(3.5, 5.0), 0)
				n.rotation.y = atan2(-it.vel.x, -it.vel.z)
		1:
			it.tt += dt
			n.position += it.vel * dt
			it.vel.y = maxf(it.vel.y - 2.0 * dt, 1.0)
			var w := 0.7 * sin(t * 26.0 + it.ph)
			wl.rotation.z = w; wr.rotation.z = -w
			if it.tt > 3.2: it.state = 2; it.tt = rng.randf_range(18.0, 34.0); n.visible = false
		2:
			it.tt -= dt
			if it.tt <= 0.0 and d > 12.0 and not _near_bot(it.perch, 14.0):
				it.state = 3; it.tt = 0.0
				n.position = it.perch + Vector3(rng.randf_range(-5, 5), 7.0, rng.randf_range(-5, 5)); n.visible = true
				n.rotation.y = atan2(-(it.perch.x - n.position.x), -(it.perch.z - n.position.z))
		3:
			it.tt += dt
			n.position = n.position.lerp(it.perch, 1.0 - exp(-2.2 * dt))
			var w := 0.6 * sin(t * 24.0 + it.ph)
			wl.rotation.z = w; wr.rotation.z = -w
			if n.position.distance_to(it.perch) < 0.12:
				n.position = it.perch; it.state = 0; n.rotation.y = it.home_yaw
