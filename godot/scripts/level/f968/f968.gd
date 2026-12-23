extends RefCounted
## f968 (`--no-f968` = off, PC only): Dodger goes round small drawn things too.
## His rules know colliders (dodger_life), fly339's map (fix354) and dodger199's prop boxes. Three things slipped through all of them:
## - whole houses, lanterns and generators: one see-through surface (a window, a glow) left the mesh out of the map. fly339._skip now leaves
##   a mesh out only when all of it is see-through. Hornets use the same map, so they keep out of those houses as well.
## - env451's pennants, left out as cloth. They are asked live (flag(), hit()), since they swing with the wind. All but the first of an
##   area used to stand stiff: Godot renamed the second "E451_flag" to "@Node3D@..", and env451_air finds them by name (env451_kit, env422_kit).
## - what is lower than 1.2 m over the ground under it. Every piece of MIN to MAX m that fly339 reads is kept here as a turned box, on a
##   CELL m grid. This one is for Dodger alone.
## fix354 asks hit() beside its map, so all its rules hold: his spot moves to the nearest open one, his way slides along, and he is let
## through after half a second or when Vesk is far, so he is never left behind.
const MIN := 0.4
const MAX := 3.0
const SECOND := 0.25         # a piece whose middle side is thinner than this is a post or a pipe: left out
const LOW := 0.4             # m over the ground under it: what ends below is under his flight
const BODY := 0.15
const CELL := 2.0
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f968") and preload("res://scripts/device.gd").tier() == "pc"
static var _grid := {}       # Vector3i -> [[centre, x, y, z (unit axes), half size + BODY], ...]
static var _flags := {}      # Vector3i -> [pennant, ...]
static var stats := { boxes = 0, flags = 0 }

static func clear() -> void: _grid = {}; _flags = {}; stats.boxes = 0; stats.flags = 0

## fly339, as it reads a piece; ground = the floor under it
static func piece(xf: Transform3D, ab: AABB, gab: AABB, ground: float) -> void:
	if not ON or gab.end.y < ground + LOW: return
	var b := xf.basis
	var s := ab.size * Vector3(b.x.length(), b.y.length(), b.z.length())
	var big := maxf(s.x, maxf(s.y, s.z))
	if big < MIN or big > MAX or s.x + s.y + s.z - big - minf(s.x, minf(s.y, s.z)) < SECOND: return
	var e := [xf * ab.get_center(), b.x.normalized(), b.y.normalized(), b.z.normalized(), s * 0.5 + Vector3.ONE * BODY]
	var g := gab.grow(BODY)
	var c0 := Vector3i((g.position / CELL).floor()); var c1 := Vector3i((g.end / CELL).floor())
	for x in range(c0.x, c1.x + 1):
		for y in range(c0.y, c1.y + 1):
			for z in range(c0.z, c1.z + 1):
				var k := Vector3i(x, y, z)
				if _grid.has(k): _grid[k].append(e)
				else: _grid[k] = [e]
	stats.boxes += 1

## fly339, at every mesh before it leaves cloth out: env451's pennants, which swing with the wind, so they are asked where they are now
static func flag(g: MeshInstance3D) -> void:
	if not ON or not String(g.get_parent().name).begins_with("E451_flag"): return
	var at: Vector3 = (g.get_parent() as Node3D).global_position
	var c0 := Vector3i(((at - Vector3.ONE * 1.7) / CELL).floor()); var c1 := Vector3i(((at + Vector3.ONE * 1.7) / CELL).floor())
	for x in range(c0.x, c1.x + 1):
		for y in range(c0.y, c1.y + 1):
			for z in range(c0.z, c1.z + 1):
				var k := Vector3i(x, y, z)
				if _flags.has(k): _flags[k].append(g)
				else: _flags[k] = [g]
	stats.flags += 1

static func hit(p: Vector3) -> bool:
	if not ON: return false
	var fl = _flags.get(Vector3i((p / CELL).floor()))
	if fl != null:
		for f in fl:
			if is_instance_valid(f) and (f as MeshInstance3D).get_aabb().grow(BODY).has_point((f as Node3D).to_local(p)): return true
	var l = _grid.get(Vector3i((p / CELL).floor()))
	if l == null: return false
	for e: Array in l:
		var d: Vector3 = p - e[0]; var h: Vector3 = e[4]
		if absf(d.dot(e[1])) <= h.x and absf(d.dot(e[2])) <= h.y and absf(d.dot(e[3])) <= h.z: return true
	return false
