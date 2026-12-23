extends "res://scripts/level/lod500/lod500.gd"
## o740 (`--no-o740` leaves it out; PC only): the prop groups over 100 m wide that lod500 and zone585 left whole. Vesk stands inside nearly
## all of them, so they were drawn in full in every direction and no far version was ever picked.
##   far city      the towers' domes and rings, the dressing of the far islands, the engines under the decks: lod500 stops at squares of
##                 200 m, because far versions broke the domes and rings up. The cause: the engine picks a version by the node's scale
##                 and never looks at the copies' own (measured in Forward+, o740_check.gd). A dome of radius 1 drawn 30 m wide was thinned
##                 out 30 times too soon. Each square's lod_bias now makes up for that, so one pixel is one pixel, and squares may be
##                 as large as they need to be. Rings are cut into squares but still get no far versions.
##   faded groups  the ones pop222 dithers out. Their fade is worked out per pixel, so the squares fade as the group did, and they
##                 go with zone585's stand-in where the group went.
## o982 (`--no-o982`)  the dithered groups from NEAR_SPAN up as well: Look68's bolts, bales, tires and nuts, Env361's hedges and lamps. Small copies
##                 over 30 to 100 m, always drawn in full because Vesk stands among them.
## Not taken: groups with the engine's own fade (it runs by the group's middle), ones a script moves, ones that share their copies with a
## shadow twin. atmos500's far ships use far_ship(). `--o740-log` prints what it did, `--o740-census` lists what is left.
const Z585 := preload("res://scripts/level/zone585/zone585.gd")
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON740 := not OS.get_cmdline_user_args().has("--no-o740")
const SPAN := 100.0            # m, the longest side of a group's box
const NEAR_SPAN := 40.0       # m, for those
const MAX_WAIT := 240.0        # s
const SHIP := "res://scripts/level/o740/o740_ship.res"
var taken: Array[int] = []     # the groups cut up, for the checks
var _z = Z585.new()            # for its stand-in

static func on() -> bool: return ON740 and L511.on()
static func wanted() -> bool: return on() and ON

## the far exodus ships (atmos500: 30-48 m long, never nearer than 500 m, 7 of them always drawn): a light model, or null
static func far_ship() -> Mesh: return load(SHIP) if on() and ResourceLoader.exists(SHIP) else null

func _init() -> void:
	log_on = OS.get_cmdline_user_args().has("--o740-log")
	take_hidden = false
	max_cell = 1000.0; min_tris = 3400
	wait_s = 44.0

func _exit_tree() -> void: _z.free()

func _process(dt: float) -> void:
	if not _begun and t + dt >= wait_s and t < MAX_WAIT:      # after the passes that take groups or give them a fade
		var l: Node = Game.level
		if l:
			for nm in ["Zone585", "O641"]:
				var n: Node = l.get_node_or_null(nm)
				if n and not n.done: t += dt; return
	super(dt)

func _range_ok(g: MultiMeshInstance3D) -> bool:
	if (g.global_transform * g.get_aabb()).get_longest_axis_size() < (NEAR_SPAN if O982 and g.has_meta(&"pop222") else SPAN) or not g.visibility_parent.is_empty() or g.visibility_range_begin > 0.0: return false
	return g.visibility_range_end <= 0.0 or g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func _split(g: MultiMeshInstance3D) -> void:
	min_tris = 3400 if (g.global_transform * g.get_aabb()).get_longest_axis_size() >= SPAN else 5000
	await super(g)

func _far(m: Mesh) -> Mesh:
	if m is TorusMesh or not m is ArrayMesh: return m      # plain spheres have theirs from sph557
	if not L511.made.has(m.get_instance_id()) and RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", []).is_empty(): L511.far(m)
	return m

func _added(g: MultiMeshInstance3D, made: Array[MultiMeshInstance3D]) -> void:
	taken.append(g.get_instance_id())
	for n in made:
		var big := 0.0; var mm := n.multimesh
		for i in mm.instance_count: var q := mm.get_instance_transform(i).basis.get_scale().abs(); big = maxf(big, maxf(q.x, maxf(q.y, q.z)))
		n.lod_bias = clampf(g.lod_bias * big, 0.02, 128.0)
		for k in [&"pop222", &"pop493"]: if g.has_meta(k): n.set_meta(k, true)
	if g.visibility_range_end > 0.0: _z._added(g, made)
