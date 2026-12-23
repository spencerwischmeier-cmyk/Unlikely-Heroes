extends RefCounted
## impactfx336 (`--no-impactfx336` = off): shots and wrench hits react to what they hit.
## Measured with impactfx336_probe.gd (every mesh in level 1 shot from four sides; report in manager/impactfx336):
##  - weapon_feel._surface() picked the surface from the floor materials of the collider's PARENTS' CHILDREN and from the
##    names of up to four parents. A prop's parents are its area (Spread_docks, Spread_yard, Spread_junk, RoofGardens), so
##    almost everything in an area got that area's floor: steel, brass and containers in the docks splintered like wood,
##    in the yard they puffed like concrete, the whole Roof Gardens (brass, painted steel, bots) answered like a lawn,
##    awnings sparked like metal and trees like stone. The junkyard's scrap heaps (kitbash steel) threw floor dust.
##  - Now `surface()` reads the thing itself first: the look (texture / shader) of the collider's OWN mesh, its model's mesh
##    names, its own node names (never the area's). Unknown looks fall back to the old rule.
##  - New answers from existing effects and sounds only: foliage (leaf-green puff, foliage rustle), cloth (cloth-coloured
##    puff, soft flap), scrap (sparks + dust, metal clank), rubber (dark puff, dull thud), lawn/soil dust in the colour of
##    what was hit (FX.dust used the colour of the floor under VESK). No scorch mark on leaves, cloth, water, moving or
##    reactive things, and a mark is shrunk (or dropped) where it would hang over an edge.
##  - A shot into the fountain pool hit the pool floor UNDER the water: splash218's splash plus stone sparks, a stone
##    clink and a scorch mark under water. Now the splash alone.
##  - The wrench hit walls in silence: a swing that meets no bot but scenery within reach now knocks on it (that surface's
##    impact sound and a small puff or spray).
## Enemies and the Crane Bot are machines: combat's sparks and bolt_hit stay (checked, correct). vfx255 caps and the
## impact267 ladder are untouched (no hit-stop or shake here).
const S204 := preload("res://scripts/level/step204/step204.gd")
const GP := preload("res://scripts/level/ground/ground.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-impactfx336")
static var stats := { own = 0, old = 0, water = 0, nomark = 0, shrunk = 0, wrench = 0 }

## look key / mesh name / node name word -> surface. First match wins: specific words before general ones.
const WORDS := [
	["scrap", "scrap"], ["junk_pile", "scrap"], ["junk_heap", "scrap"], ["junk_hull", "scrap"],
	["tire", "rubber"], ["tyre", "rubber"], ["rubber", "rubber"],
	["flagstone", "stone"], ["cloth", "cloth"], ["canvas", "cloth"], ["awning", "cloth"], ["tarp", "cloth"], ["spice_goods", "cloth"], ["bunting", "cloth"], ["flag", "cloth"], ["sack", "cloth"],
	["leaf", "foliage"], ["garden_tree", "foliage"], ["topiary", "foliage"], ["hedge", "foliage"], ["bush", "foliage"], ["gull_nest", "foliage"], ["vine", "foliage"], ["ivy", "foliage"],
	["lawn", "grass"], ["garden_surface", "grass"], ["grass", "grass"], ["moss", "grass"], ["soil", "grass"],
	["deck_fill", "stone"], ["arenafloor", "stone"], ["flagstone", "stone"], ["painted_steel", "metal"], ["container", "metal"], ["brass", "metal"], ["tread", "metal"], ["deck", "metal"], ["hazard", "metal"],
	["steel", "metal"], ["skycar", "metal"], ["dock_bot", "metal"], ["garden_bot", "metal"], ["robot", "metal"], ["floodlight", "metal"],
	["fuel_tank", "metal"], ["pipe", "metal"], ["crane", "metal"], ["crew_roller", "metal"], ["gizmart", "metal"], ["smelter", "metal"],
	["flatbed", "metal"], ["forklift", "metal"], ["barrel", "metal"], ["bollard", "metal"], ["vent_stack", "metal"], ["lamp_post", "metal"],
	["generator", "metal"], ["turbine", "metal"], ["antenna", "metal"], ["water_tower", "metal"], ["gantry", "metal"], ["control_hut", "metal"],
	["vault", "metal"], ["dish", "metal"], ["shack", "metal"], ["grate", "metal"], ["girder", "metal"],
	["sandstone", "stone"], ["plaster", "stone"], ["limestone", "stone"], ["fountain", "stone"], ["chimney", "stone"], ["rock", "stone"], ["planter", "stone"], ["brick", "stone"],
	["crate", "wood"], ["wood", "wood"], ["plank", "wood"], ["timber", "wood"], ["bench", "wood"], ["porch_chair", "wood"],
	["cable_spool", "wood"], ["tea_house", "wood"], ["spice_stall", "wood"], ["pier", "wood"], ["boardwalk", "wood"],
]
## ground.gd styles (DECK, JUNK, COBBLE, TERRA, FLAG, PLANKS, TREAD, CONCRETE, CURB, SAND, TIMBER)
const GROUND := { deck = "metal", junk = "gravel", cobble = "stone", terracotta = "stone", flagstone = "stone", planks = "wood",
	tread = "metal", concrete = "stone", curb = "stone", sand = "gravel", timber = "wood", side = "stone" }

static var _cache := {}

## ---- what you SEE at the hit point: a grid of every level mesh's box (built once, in slices, after the level is up).
## A collider often has no link to its mesh (kit pieces sit side by side in an area node; merged bodies cover many meshes),
## so the hit point decides: the smallest mesh box around it. Its class may be "" (unknown look): then the collider decides.
const CELL := 4.0
const M500 := preload("res://scripts/level/mem500/mem500.gd")
static var _grid := {}          # Vector2i -> Array of [AABB, class, volume]
static var ready := false
## phone496 (`--no-phone496-index` = off): a mesh's record is shared by every cell it covers (it was a new copy in each, up to
## 400), and meshes of unknown look are left out (at() never answers with them). Same answers, less memory.
static var SHARE: bool = not OS.get_cmdline_user_args().has("--no-phone496-index")
static var _level: Object = null

static func index_slices(n: Node) -> void:
	_grid.clear(); ready = false; _level = Game.level
	var found: Variant = await preload("res://scripts/level/load501/load501.gd").walk(Game.level, _look, n)
	if found == null: return
	var all: Array = found
	if preload("res://scripts/level/load498/load498.gd").ON and not await preload("res://scripts/level/flake265/flake265.gd").frame(n): return
	var k := 0
	var ts := Time.get_ticks_usec()
	for gi in all:
		k += 1
		if not is_instance_valid(gi): continue
		var mi := gi as MeshInstance3D
		var bb: AABB = mi.global_transform * mi.get_aabb()
		var v := bb.size.x * bb.size.y * bb.size.z
		if bb.size.length() < 0.05 or bb.size.length() > 300.0: continue
		var cl := of_mesh(mi)
		var a := Vector2i(floori(bb.position.x / CELL), floori(bb.position.z / CELL))
		var b := Vector2i(floori(bb.end.x / CELL), floori(bb.end.z / CELL))
		if (b.x - a.x + 1) * (b.y - a.y + 1) > 400: continue
		if SHARE and cl == "": continue
		var rec := [bb.grow(0.15), cl, v]
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				var key := Vector2i(x, z)
				if not _grid.has(key): _grid[key] = []
				(_grid[key] as Array).append(rec if SHARE else [bb.grow(0.15), cl, v])
		if preload("res://scripts/level/load498/load498.gd").due(ts, k % 800 == 0):
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(n): return
			ts = Time.get_ticks_usec()
	ready = true
	print("[impactfx336] index %d meshes, %d cells" % [all.size(), _grid.size()])

static func _look(n: Node) -> int:
	if n.is_in_group("targets"): return 0
	return 2 if n is MeshInstance3D and (n as MeshInstance3D).mesh else 1

static func at(p: Vector3) -> String:
	if not ready or _level != Game.level: return ""
	var cell: Array = _grid.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), [])
	# the smallest box around the point that knows what it is made of and whose side is near the point (a hit is on a
	# surface: a building box with the point deep inside is not what was hit, a thin rope through a post is not either)
	var best := ""; var bv := INF
	for e in cell:
		var bb: AABB = e[0]
		if e[1] == "" or not bb.has_point(p) or float(e[2]) >= bv: continue
		var d := minf(minf(minf(p.x - bb.position.x, bb.end.x - p.x), minf(p.y - bb.position.y, bb.end.y - p.y)), minf(p.z - bb.position.z, bb.end.z - p.z))
		if d > 0.35: continue
		bv = e[2]; best = e[1]
	return best

## the surface at a hit: what you see there, else the collider's own mesh / names; "" = the old rule
static func resolve(col: Object, p: Vector3) -> String:
	if not ON: return ""
	var s := at(p)
	if s != "": stats.own += 1; return s
	return surface(col)

## what the collider is made of, from the thing itself; "" = no opinion (the old rule decides)
static func surface(col: Object) -> String:
	if not ON or col == null or not (col is Node): return ""
	var id := col.get_instance_id()
	if _cache.has(id): return _cache[id]
	var s := _surface(col as Node)
	if _cache.size() > 1024: _cache.clear()
	_cache[id] = s
	return s

static func _surface(n: Node) -> String:
	for gi in own_meshes(n):
		var s := of_mesh(gi)
		if s != "": return s
	# its own names (never past a node that holds a whole area: many children)
	var p := n
	for i in 3:
		if p == null or p == Game.level or p.get_child_count() > 24: break
		var nm := String(p.name).to_lower()
		if not nm.begins_with("@"):
			var w := word(nm)
			if w != "": return w
		p = p.get_parent()
	return ""

## the meshes that belong to this collider: its meta mesh, its parent mesh, its own child meshes, and its siblings when the
## parent is a model (few children), not an area
static func own_meshes(n: Node) -> Array:
	var out: Array = []
	if n.has_meta("mesh") and n.get_meta("mesh") is GeometryInstance3D: out.append(n.get_meta("mesh"))
	var par := n.get_parent()
	if par is MeshInstance3D: out.append(par)
	for c in n.get_children(): if c is MeshInstance3D: out.append(c)
	if par and par.get_child_count() <= 12:
		for c in par.get_children(): if c is MeshInstance3D and not out.has(c): out.append(c)
	return out

## what a mesh is made of: its look, then its mesh's name, then its own node name
static func of_mesh(gi: Node) -> String:
	if not (gi is MeshInstance3D): return ""
	var mi := gi as MeshInstance3D
	var m: Material = S204._mat(mi)
	if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path.ends_with("kitbash.gdshader"):
		# junk retrofit boxes (crates, trestles, posts, tanks, walls): the shader's own wood / metal flag
		return "wood" if float((m as ShaderMaterial).get_shader_parameter("wood")) > 0.5 else "metal"
	if m:
		var k := S204._key(m)
		if k.begins_with("ground:"): return GROUND.get(k.substr(7), "")
		if k != "plain" and k != "tex:paint" and k != "shader:inline":
			var w := word(k.to_lower())
			if w != "": return w
		elif m is BaseMaterial3D and (m as BaseMaterial3D).metallic >= 0.5: return "metal"     # a plain / painted box made as metal
	if mi.mesh:
		var r := String(mi.mesh.resource_name).to_lower()
		if r == "" and mi.mesh.resource_path != "": r = mi.mesh.resource_path.get_file().to_lower()
		var w2 := word(r)
		if w2 != "": return w2
	var nm := String(mi.name).to_lower()
	if not nm.begins_with("@"): return word(nm)
	return ""

static func word(s: String) -> String:
	if s == "": return ""
	for k in WORDS:
		if s.contains(k[0]): return k[1]
	return ""

## should a scorch mark go here? (not on leaves, cloth, moving or reactive things)
static func markable(col: Object, s: String) -> bool:
	if not ON: return true
	if s in ["foliage", "cloth", "grass"]: return false
	if col is AnimatableBody3D or col is CharacterBody3D or col is RigidBody3D: return false
	var p := col as Node
	for i in 4:
		if p == null or p == Game.level: break
		var nm := String(p.name)
		if nm.begins_with("React") or nm.begins_with("Life"): return false
		p = p.get_parent()
	return true

## the biggest mark (size, size/2) that sits on the surface at all four corners; 0 = none fits
static func fit(space: PhysicsDirectSpaceState3D, p: Vector3, n: Vector3, size: float) -> float:
	if not ON: return size
	var up := Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD
	var t1 := n.cross(up).normalized(); var t2 := n.cross(t1).normalized()
	for sz in [size, size * 0.5]:
		var ok := true
		for o in [t1 + t2, t1 - t2, -t1 + t2, -t1 - t2]:
			var a: Vector3 = p + o * sz * 0.5 * 0.7071 + n * 0.15
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a - n * 0.22))
			if h.is_empty(): ok = false; break
		if ok:
			if sz < size: stats.shrunk += 1
			return sz
	stats.nomark += 1
	return 0.0

const TINT := { grass = Color(0.5, 0.56, 0.36), gravel = Color(0.62, 0.56, 0.47), foliage = Color(0.42, 0.58, 0.32),
	cloth = Color(0.82, 0.76, 0.66), rubber = Color(0.3, 0.29, 0.28), scrap = Color(0.6, 0.55, 0.48) }

## the new answers; false = weapon_feel's own match plays (wood / stone / metal)
static func play(pos: Vector3, n: Vector3, s: String, kind: String) -> bool:
	if not ON: return false
	var pel := kind == "pellet"
	var big := kind in ["bomb", "lance"]
	match s:
		"foliage":
			FX.puff(pos + n * 0.1, TINT.foliage)
			Snd.at("s50_foliage_rustle", pos, -8 if pel else -3, 0.15, 0.08)
		"cloth":
			if not pel: FX.puff(pos + n * 0.08, TINT.cloth)
			Snd.at("s83_kite_flap", pos, -14 if pel else -9, 0.15, 0.1)
		"scrap":
			FX.hit_sparks(pos, -n, Color(1.0, 0.85, 0.5), 2 if pel else 4)
			if not pel: _dust(pos + n * 0.05, TINT.scrap, 3, 0.5 if not big else 1.2)
			Snd.at("impact_metal", pos, -10 if pel else -6, 0.15, 0.06)
		"rubber":
			if not pel: FX.puff(pos + n * 0.08, TINT.rubber)
			Snd.at("s50_crate_thud", pos, -14 if pel else -9, 0.15, 0.08)
		"grass", "gravel":
			if not pel: _dust(pos + n * 0.05, TINT[s], 4, 0.5 if not big else 1.2)
			Snd.at("step_grass" if s == "grass" and Snd.has_sound("step_grass") else "impact_stone", pos, -9 if s == "grass" else -11, 0.15, 0.08)
		_:
			return false
	return true

## FX.dust in this colour (FX.dust_tint is the floor under Vesk: kick216)
static func _dust(p: Vector3, c: Color, n: int, size: float) -> void:
	var keep: Color = FX.dust_tint
	FX.dust_tint = c
	FX.dust(p, n, size)
	FX.dust_tint = keep

## a shot into the fountain pool: splash218 splashes; nothing else (no stone spray / mark under water)
static func water(pos: Vector3, n: Vector3) -> bool:
	if preload("res://scripts/level/water351/water351.gd").shot(pos, n): return true   # water351: puddles and garden water splash
	if not ON: return false
	if n.y >= 0.5 and preload("res://scripts/level/splash218/splash218.gd").in_water(pos, 0.25):
		stats.water += 1
		return true
	return false

## the wrench met no bot: does the swing knock on scenery in front? (combat.melee, Vesk's own swings only)
static func wrench(origin: Vector3, facing: Vector3, fin: bool) -> void:
	if not ON or Game.player == null or origin.distance_to(Game.player.global_position) > 0.5: return
	var feel: Node = Game.combat.feel if Game.combat else null
	if feel == null: return
	var space := Game.player.get_world_3d().direct_space_state
	var reach := 1.5 if not fin else 1.8
	for hy in [1.0, 0.55]:
		var a := origin + Vector3(0, hy, 0)
		var q := PhysicsRayQueryParameters3D.create(a, a + facing.normalized() * reach, 1, [Game.player.get_rid()])
		var h := space.intersect_ray(q)
		if h.is_empty() or h.collider == null: continue
		if h.collider is Node and ((h.collider as Node).is_in_group("targets") or (h.collider as Node).get_parent() and (h.collider as Node).get_parent().is_in_group("targets")): return
		var p: Vector3 = h.position; var n: Vector3 = h.normal
		var s: String = resolve(h.collider, p)
		if s == "": s = feel._surface(h.collider)
		s = preload("res://scripts/level/hitsurf381/hitsurf381.gd").surf(h.collider, p, s, n)   # hitsurf381: glass, plain boxes by look
		stats.wrench += 1
		if preload("res://scripts/level/fx496/fx496.gd").wrench(p, n, s, fin, h.collider): return   # fx496
		if preload("res://scripts/level/hitsurf381/hitsurf381.gd").play(p, n, s, "bolt") or play(p, n, s, "bolt"): return
		match s:
			"wood":
				FX.hit_sparks(p, -n, Color(0.75, 0.55, 0.3), 5)
				Snd.at("impact_wood", p, -4, 0.12, 0.08)
			"stone":
				FX.puff(p + n * 0.1, Color(0.7, 0.68, 0.64))
				Snd.at("impact_stone", p, -4, 0.12, 0.08)
			_:
				FX.hit_sparks(p, -n, Color(1.0, 0.85, 0.5), 6 if not fin else 9)
				Snd.at("impact_metal", p, -4 if not fin else -2, 0.12, 0.08)
		return
