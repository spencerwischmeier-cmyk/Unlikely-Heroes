extends "res://scripts/level/life48/life48.gd"
## life70: ambient life for the places life43/life48 left out: Container Row and the Crane Yard gate island, the turbine
## piers (B and C), the Signal Mast gallery, and the sky between the areas. Built by areas/zzzz_life70.gd (final
## coordinates). It reuses life48's machinery (spot picking by ray, people models, worker bots, perching birds that
## scatter, cowering when a bot is near, cheering when a fight ends) and adds:
##   Container Row / gate island  rust worker bots hauling crates along the walls, a forklift shuttling a crate, a
##                    welder, sparrows on the container tops and gantry legs; once the Row (or the gate) is CLEARED, dock
##                    workers walk out of hiding, cheer and settle into a chat (`after` = the zone that frees them)
##   Turbine piers / mast gallery  maintenance bots hauling and welding, birds on rails that scatter, a washing line
##   Sky routes       calm-time sky traffic passing close to the routes (cars, a slow blimp; hidden while the city
##                    panics, the panic's own traffic takes over), gull flocks circling the cableway and balloon line,
##                    flags on the route landings (life70_extras.gd)
## Everything is scenery without bodies (nothing can block a route or a fight); it sleeps when Vesk is far away.
## Flags: --no-life70 (all), --no-life70-people, --no-life70-bots, --no-life70-birds, --no-life70-sky, --life70-log,
## --life70-calm / --life70-panic force the sky traffic state, --life70-shots=<prefix> --life70-cam=... for stills.

const Props := preload("res://scripts/level/life/life_props.gd")
const F566 := preload("res://scripts/level/fork566/fork566.gd")
const Extras := preload("res://scripts/level/life70/life70_extras.gd")

static func on70() -> bool: return not OS.get_cmdline_user_args().has("--no-life70")

static func build70(L) -> void:
	var n := Node3D.new(); n.set_script(load("res://scripts/level/life70/life70.gd")); n.name = "Life70"
	L.add_child(n)
	if _flag("--no-life70-sky"):
		var ex := Node3D.new(); ex.set_script(Extras); ex.name = "Life70Sky"; L.add_child(ex)

const L1065 := preload("res://scripts/level/l1065/l1065.gd")
var gated: Array = []                  # items shown only once their zone is done

func _ready() -> void:
	log_on = OS.get_cmdline_user_args().has("--life70-log")
	super()
	rng.seed = 7070
	F566.warm()

func _plan() -> void:
	if _flag("--no-life70-bots"):
		# Container Row (final x -58..-30, z -140..-102): along the walls, the middle ring stays open for the waves
		jobs.append(func(): _haul(Rect2(-53, -107, 21, 5), 0.0, 8.0, "bot", Color(1.0, 0.72, 0.5)))
		jobs.append(func(): _haul(Rect2(-35, -138, 4.5, 17), 0.0, 9.0, "bot", Color(1.0, 0.8, 0.6)))
		jobs.append(func(): _haul(Rect2(-56, -137, 20, 3.5), 0.0, 8.0, "forklift"))
		if Device.scale(2, 1) > 1: jobs.append(func(): _haul(Rect2(-35, -106, 4, 5), 0.0, 3.0, "bot", Color(1.0, 0.72, 0.5)))
		# the Crane Yard gate island, the last stop before the arena
		jobs.append(func(): _haul(Rect2(-15, -110, 12, 12), 0.0, 8.0, "bot", Color(1.0, 0.72, 0.5)))
		jobs.append(func(): _haul(Rect2(4, -110, 12, 6), 0.0, 8.0, "forklift"))
		# turbine piers B and C, the mast gallery: maintenance crew in teal-white paint
		var mt := Color(0.78, 0.95, 1.0)
		jobs.append(func(): _haul(Rect2(82, -14, 12, 12), 4.0, 6.0, "bot", mt))
		jobs.append(func(): _welder70(Rect2(82, -14, 12, 12), 4.0))
		jobs.append(func(): _haul(Rect2(92, -44, 12, 12), 6.0, 6.0, "bot", mt))
		jobs.append(func(): _welder70(Rect2(92, -44, 12, 12), 6.0))
		jobs.append(func(): _haul(Rect2(13, -55, 14, 14), 8.0, 7.0, "bot", mt))
		jobs.append(func(): _haul(Rect2(31, -53, 6, 10), 3.0, 4.0, "bot", mt))
	if _flag("--no-life70-people"):
		# after the Row is cleared the dock workers come out; after the gate is cleared a few more
		jobs.append(func(): _crew(["frog", "goat"], Rect2(-52, -132, 18, 24), 0.0, "yard_row", 1))
		jobs.append(func(): _crew(["mole", "bird"], Rect2(-46, -138, 14, 10), 0.0, "yard_row", 2))
		jobs.append(func(): _crew(["goat", "frog"], Rect2(-12, -110, 22, 12), 0.0, "yard_gate", 3))
		# the gallery's technician, calm once the climb is done
		jobs.append(func(): _crew(["bird", "mole"], Rect2(14, -56, 14, 16), 8.0, "mast_climb", 0))
	if _flag("--no-life70-birds"):
		for i in Device.scale(6, 2): jobs.append(func(): _bird(Rect2(-58, -139, 28, 36), 0.0, 1.0, 6.0))          # container tops
		for i in Device.scale(2, 1): jobs.append(func(): _bird(Rect2(-59, -140, 30, 38), 0.0, 9.5, 11.5))        # gantry beams
		for i in Device.scale(3, 1): jobs.append(func(): _bird(Rect2(-18, -111, 36, 14), 0.0, 0.5, 4.0))         # gate island
		for i in Device.scale(3, 1): jobs.append(func(): _bird(Rect2(80, -16, 16, 16), 4.0, 0.4, 3.0))          # pier B
		for i in Device.scale(3, 1): jobs.append(func(): _bird(Rect2(90, -46, 16, 16), 6.0, 0.4, 3.0))          # pier C
		for i in Device.scale(3, 1): jobs.append(func(): _bird(Rect2(11, -57, 18, 18), 8.0, 0.4, 3.5))           # mast gallery
		jobs.append(func(): _bird(Rect2(30, -54, 8, 12), 3.0, 0.4, 3.0))
	if _flag("--no-life70-people") and not Device.phone():
		jobs.append(func(): _washing(Rect2(82, -14, 12, 12), 4.0))
		jobs.append(func(): _washing(Rect2(13, -55, 14, 14), 8.0))

# ------------------------------------------------------------------ people who come out after a zone is cleared
func _crew(species: Array, r: Rect2, y: float, zone: String, tint: int) -> void:
	var p = _spot(r, y, 1.4)
	if p == null:
		if log_on: print("[life70] crew found no spot in %s" % r)
		return
	var yaw := rng.randf() * TAU
	var spots: Array = []
	for i in species.size():
		var q: Vector3 = p + Vector3(cos(yaw), 0, sin(yaw)) * (0.0 if i == 0 else 1.15)
		spots.append(q)
	for i in species.size():
		var face := atan2(spots[1 - i].x - spots[i].x, spots[1 - i].z - spots[i].z) if species.size() > 1 else yaw
		_person(species[i], spots[i], face, "idle", "chat", (tint + i) % 4, 0, false)
		if items[-1].k == "person": items[-1].zone = zone; gated.append(items[-1])

# ------------------------------------------------------------------ worker bots, forklifts, welders
## like life48's hauler along a clear lane; kind "forklift" drives a small lift truck with a crate instead of a bot
func _haul(r: Rect2, y: float, len_: float, kind: String, tint := Color(1, 1, 1)) -> void:
	var a = _spot(r, y, 1.0 if kind == "bot" else 1.5)
	if a == null:
		if log_on: print("[life70] %s found no spot in %s %s" % [kind, r, _diag(r, y)])
		return
	var b = null
	for i in 30:
		var ang := rng.randf() * TAU
		var c: Vector3 = a + Vector3(cos(ang), 0, sin(ang)) * len_
		var f = _floor(c, y)
		if f == null or not _clear(f, 1.0 if kind == "bot" else 1.5): continue
		var ok := true
		for k in range(1, 8):
			var m: Vector3 = a.lerp(f, k / 8.0)
			if _floor(m, y) == null or not _clear(m, 0.7): ok = false; break
		if ok: b = f; break
	if b == null:
		if log_on: print("[life70] %s found no lane in %s" % [kind, r])
		return
	var holder := Node3D.new()
	var crate := MeshInstance3D.new()
	var body: Node3D = null
	if kind == "bot":
		body = _model(BOT, tint, "bot70_%s" % tint.to_html()); body.scale = Vector3.ONE * 0.9; holder.add_child(body)
		crate.mesh = preload("res://scripts/level/drop536/drop536.gd").crate(_box(Vector3(0.5, 0.4, 0.5))); crate.material_override = _mat("crate", Color(0.52, 0.4, 0.26))
	else:
		var f := _forklift(); f.scale = Vector3.ONE * 1.1; holder.add_child(f)
		crate.mesh = _box(Vector3(0.9, 0.8, 0.9)); crate.material_override = _mat("crate70", Color(0.85, 0.62, 0.2))
		F566.dress(f, crate)
	holder.add_child(crate)
	_add(holder, a, 0.0)
	var it := { k = "bot", n = holder, body = body, crate = crate, a = a, b = b, u = rng.randf(), dir = 1, pause = 0.0, sp = rng.randf_range(0.9, 1.3) if kind == "bot" else rng.randf_range(1.4, 1.9),
		pos = (a + b) * 0.5, side = 0.0, step = 0.0, fork = kind != "bot" }
	items.append(it)
	if log_on: print("[life70] %s %s -> %s" % [kind, a, b])

func _diag(r: Rect2, y: float) -> String:
	var fl := 0; var cl := 0; var hy := []
	for i in 40:
		var p := Vector3(rng.randf_range(r.position.x, r.end.x), y, rng.randf_range(r.position.y, r.end.y))
		var h := _ray(Vector3(p.x, y + 3.0, p.z), Vector3(p.x, y - 1.0, p.z))
		if not h.is_empty(): hy.append(snappedf(h.position.y, 0.1))
		var f = _floor(p, y)
		if f != null:
			fl += 1
			if _clear(f, 1.0): cl += 1
	return "floor %d clear %d hits %s" % [fl, cl, hy.slice(0, 6)]

func _forklift() -> MeshInstance3D:
	var o := Color(0.95, 0.62, 0.16); var d := Color(0.28, 0.27, 0.3); var g := Color(0.7, 0.72, 0.78)
	var parts := [
		["box", Vector3(1.0, 0.5, 1.5), Props.T(Vector3(0, 0.55, -0.1)), o],
		["box", Vector3(0.9, 0.12, 0.5), Props.T(Vector3(0, 0.9, -0.55)), d],           # seat
		["box", Vector3(0.08, 1.0, 0.08), Props.T(Vector3(-0.42, 1.4, 0.0)), d],         # cage posts
		["box", Vector3(0.08, 1.0, 0.08), Props.T(Vector3(0.42, 1.4, 0.0)), d],
		["box", Vector3(0.08, 1.0, 0.08), Props.T(Vector3(-0.42, 1.4, -0.7)), d],
		["box", Vector3(0.08, 1.0, 0.08), Props.T(Vector3(0.42, 1.4, -0.7)), d],
		["box", Vector3(1.0, 0.08, 0.84), Props.T(Vector3(0, 1.92, -0.35)), o],          # cage roof
		["box", Vector3(0.12, 1.5, 0.1), Props.T(Vector3(-0.3, 0.85, 0.82)), g],         # mast
		["box", Vector3(0.12, 1.5, 0.1), Props.T(Vector3(0.3, 0.85, 0.82)), g],
		["box", Vector3(0.1, 0.06, 0.9), Props.T(Vector3(-0.3, 0.2, 1.3)), d],           # forks
		["box", Vector3(0.1, 0.06, 0.9), Props.T(Vector3(0.3, 0.2, 1.3)), d],
		["cyl", Vector3(0.28, 0.2, 0), Props.T(Vector3(-0.55, 0.28, -0.5), Vector3(0, 0, PI / 2)), d],
		["cyl", Vector3(0.28, 0.2, 0), Props.T(Vector3(0.55, 0.28, -0.5), Vector3(0, 0, PI / 2)), d],
		["cyl", Vector3(0.24, 0.2, 0), Props.T(Vector3(-0.55, 0.24, 0.5), Vector3(0, 0, PI / 2)), d],
		["cyl", Vector3(0.24, 0.2, 0), Props.T(Vector3(0.55, 0.24, 0.5), Vector3(0, 0, PI / 2)), d],
	]
	return Props.inst("forklift70", parts, not Device.phone())

func _welder70(r: Rect2, y: float) -> void:
	_welder(r, y)

# ------------------------------------------------------------------ a washing line on a landing
func _washing(r: Rect2, y: float) -> void:
	var a = _spot(r, y, 0.7)
	if a == null: return
	var b = null
	for i in 20:
		var ang := rng.randf() * TAU
		var f = _floor(a + Vector3(cos(ang), 0, sin(ang)) * 4.0, y)
		if f != null and _clear(f, 0.7): b = f; break
	if b == null: return
	var root := Node3D.new(); add_child(root); root.position = a
	var dir: Vector3 = (b - a); var len_ := dir.length()
	root.rotation.y = atan2(dir.x, dir.z) - PI / 2
	var cols := [Color(0.95, 0.72, 0.2), Color(0.2, 0.62, 0.78), Color(0.9, 0.32, 0.28), Color(0.95, 0.95, 0.9)]
	for e in [0.0, len_]:
		var pole := Props.pole(); pole.scale = Vector3(1, 0.6, 1); root.add_child(pole)
		pole.position = Vector3(0, 0, -e)    # local -z runs from a to b after the yaw above
	var line := MeshInstance3D.new(); line.mesh = _box(Vector3(0.02, 0.02, len_)); line.material_override = _mat("line70", Color(0.25, 0.22, 0.2))
	line.position = Vector3(0, 2.1, -len_ / 2.0); root.add_child(line)
	for i in 4:
		var cl := Props.flag(cols[(i + int(a.x)) % 4], true); root.add_child(cl)
		cl.scale = Vector3(0.65, 0.9, 1.0); cl.rotation.y = PI / 2
		cl.position = Vector3(0, 1.7, -len_ * (i + 0.7) / 4.4)
	var it := { k = "static", n = root, pos = a }
	items.append(it)

# ------------------------------------------------------------------ per frame
func _bot_step(it: Dictionary, dt: float, pp: Vector3, d: float) -> void:
	super(it, dt, pp, d)
	if it.get("fork", false):   # the crate rides on the forks
		var c: Node3D = it.crate
		c.position = Vector3(0, 0.5, 1.45) if (it.dir < 0 and it.pause <= 0.0) else Vector3(0, 0.12 + 0.4, 1.45)
		c.visible = it.dir < 0 or it.pause > 0.0

func _process(dt: float) -> void:
	if preload("res://scripts/level/cont505/cont505.gd").ticks(self) < 150: return   # the level's colliders must be in the physics space before spots are picked
	super(dt)
	if not shown: return
	# workers step out of sight when a bot comes near and come back when it is quiet again (scenery: no bodies)
	var pp := (Game.player as Node3D).global_position if Game.player != null else Vector3.ZERO
	for it in items:
		if it.k != "bot": continue
		var n0: Node3D = it.n
		if (it.pos as Vector3).distance_to(pp) > ACT: continue
		it.sh = move_toward(it.get("sh", 1.0), 0.0 if _near_bot(it.pos, 18.0) else 1.0, dt * 2.5)
		var sc := Vector3.ONE * maxf(it.sh, 0.01)
		if n0.scale != sc: n0.scale = sc   # perf193: no transform update (and child notifications) when nothing changed
		if it.sh < 0.03: n0.visible = false
	for it in gated:
		var n: Node3D = it.n
		if n.visible and not Game.is_complete(it.zone): n.visible = false
		elif n.visible and not it.has("l1065"):      # l1065: first seen there once nobody looks
			if L1065.first(it, n.global_position): it.l1065 = true
			else: n.visible = false
