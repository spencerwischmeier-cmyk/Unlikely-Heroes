extends Node3D
## Skyharbor's citizens, in a panic since the signal sent every bot haywire. Built by panic.gd.
## - Walkable ground comes from the level itself: once physics is up, each layer (a floor height and a
##   rect) is scanned with downward rays on a 1 m grid. A cell is walkable when the first thing under
##   head height is floor at that height, so props, fences and walls are avoided without hand-made paths.
##   Cells next to anything blocked cost more, so people keep off fences and walls where they can.
## - People: four species (models/citizens/cit_*.glb, Meshy rigs with clips idle, run, run2, wave, carry,
##   look, cower, hop, shout, sneak) with tints and sizes. They run between random spots of their home
##   area, stop to look around, wave, shout or hop, duck and flee when a bot gets close, and step aside
##   for Vesk. Evacuees walk to the docks with luggage, queue at the shuttle gangway and board it
##   (evac.gd opens and closes boarding); boarded people come back later as new evacuees out of sight.
## - Barks (audio/voice/panic_<species>_<n>.ogg) from people near Vesk, one at a time, positional.
## - Cheap at a distance: people more than ACTIVE_D from Vesk freeze (no animation), past SHOW_D they hide.
## Debug: `-- --panic-map=out.png` writes the walk grids as an image and quits.
## rails31 (beta pass 1: a shopper walked right through Vesk on the Freight Gangway): people on the move
## steer round Vesk when he is in their way within about 2.4 m (sidestep to the side away from him and slow
## down close up), and the push that keeps them out of him also covers people boarding the shuttle and
## slides them round him when the cell behind them is not walkable. Costs one distance check per moving
## person. `--no-rails31-crowd` (or `--no-rails31`) leaves the old push only.

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const R31 := preload("res://scripts/systems/rails31.gd")
const D105 := preload("res://scripts/level/docks105/fight_clear.gd")   # docks105: keep clear of an active fight and the camera line
const L1127 := preload("res://scripts/level/l1127/l1127.gd")
const T1128 := preload("res://scripts/level/t1128/t1128.gd")
const L1142 := preload("res://scripts/level/l1142/l1142.gd")   # l1142: freed areas calm down
const P209 := preload("res://scripts/level/panic209/panic209.gd")   # panic209: fight paths and steering clear of bots
const D364 := preload("res://scripts/level/danger364/danger364.gd")   # danger364: reactions to danger
const U371 := preload("res://scripts/level/use371/use371.gd")   # use371: calm people use the props round them
const F360 := preload("res://scripts/level/farlife360/farlife360.gd")   # farlife360: walkers step round standers
const S490 := preload("res://scripts/level/small490/small490.gd")
const C488 := preload("res://scripts/level/crowd488/crowd488.gd")   # crowd488: shoves keep off the props by edge cells
const CL495 := preload("res://scripts/level/citlook495/citlook495.gd")   # citlook495: outfits, hats, sizes
const CL496 := preload("res://scripts/level/citlook496/citlook496.gd")   # citlook496: how they walk
const O776 := preload("res://scripts/level/o776/o776.gd")            # o776: rarer still
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")   # crowd498: cheaper while off screen
const P500 := preload("res://scripts/level/perf500/perf500.gd")   # perf500: placed every drawn frame, so no smoothing
const O620 := preload("res://scripts/level/o620/o620.gd")   # o620: people at rest cost next to nothing
const L827 := preload("res://scripts/level/l827/l827.gd")   # l827: room to pass, round Vesk, gestures end
const L916 := preload("res://scripts/level/l916/l916.gd")   # l916: only places that can be walked to
const L763 := preload("res://scripts/level/l763/l763.gd")   # l763: nobody walks on the spot or hops for ever
const SF493 := preload("res://scripts/level/sitfight493/sitfight493.gd")   # sitfight493: sitters get up before the fight reactions take them
var d105: Dictionary = {}
var _d105_t := 0.0
var _r31 := R31.on("crowd")
var _pp := Vector3(1e6, 0, 1e6)   # Vesk's position this frame (rails31 steering)
const SPECIES := ["cit_frog", "cit_bird", "cit_mole", "cit_goat"]
const BARK := {"cit_frog": "frog", "cit_bird": "bird", "cit_mole": "mole", "cit_goat": "goat"}
const WHO := {"frog": "dockhand", "bird": "traveller", "mole": "shopkeeper", "goat": "tourist"}

## the words of every panic line (audio/voice/panic_lines.json, written by art/voice_panic.py), for subtitles
static func line_text(id: String) -> String:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://audio/voice/panic_lines.json")) if FileAccess.file_exists("res://audio/voice/panic_lines.json") else null
	return d.get(id, "") if d is Dictionary else ""
const TINTS := [Color(1, 1, 1), Color(1.0, 0.92, 0.86), Color(0.88, 0.95, 1.0), Color(0.95, 1.0, 0.9), Color(1.0, 0.95, 1.0)]
const ACTIVE_D_PC := 70.0
const SHOW_D_PC := 105.0
## browsers and phones animate and show people over a shorter distance (Device.reach(); `--no-lite-extra` keeps the PC distances)
static var _lite_k: float = 1.0 if OS.get_cmdline_user_args().has("--no-lite-extra") else Device.reach()
## `--crowd-time`: prints the average cost of the people-vs-people push every 300 frames
var _time_it := OS.get_cmdline_user_args().has("--crowd-time")
## people far out of range (frozen anyway) are looked at every 5-8 frames instead of every frame;
## `--no-crowd-skip` checks them all every frame, as before
var _no_skip := OS.get_cmdline_user_args().has("--no-crowd-skip")
var _sep_us := 0
var _sep_n := 0
static var ACTIVE_D: float = ACTIVE_D_PC * _lite_k
static var SHOW_D: float = SHOW_D_PC * _lite_k
const L1006 := preload("res://scripts/level/l1006/l1006.gd")
const L1065 := preload("res://scripts/level/l1065/l1065.gd")
var l1006 := {}      # l1006: where the townsfolk outside the crowd stand
const CELL := 1.0
## mem89 (phone memory): the layers are bounding boxes of far-apart islands, and most cells are void, yet an
## AStarGrid2D costs ~70 B a cell. On phones each connected walkable patch gets its own small grid (same
## paths, 4-connected patches are exactly what the search could reach); a goal on another patch gives no
## path (the person looks around instead). `--no-mem89` keeps one grid per layer.
static var _m89: bool = Device.phone() and not OS.get_cmdline_user_args().has("--no-mem89")
const SCAN_PER_FRAME := 6000

var L: Node3D
var layers: Array = []        # { name, y, rect: Rect2, w, h, hgt: PackedFloat32Array, walk: PackedByteArray, astar, scan: int }
var people: Array = []        # see _spawn()
var zones: Array = []         # { name, layer, rect, count, roles }
var scenes := {}
var mats := {}                # "<species>:<tint>:<surface>" -> Material (shared by everyone with that look)
var ready_ := false
var paused := false
var calm := false              # after the boss: no more fleeing, cheering instead
var t := 0.0
var bots: Array = []          # bot positions, refreshed a few times a second
var bot_t := 0.0
var bark_t := 6.0
var bark_player: AudioStreamPlayer3D
var heard := {}               # lines already played recently
var special_done := {}
var rng := RandomNumberGenerator.new()
var ray := PhysicsRayQueryParameters3D.new()
var path_budget := 0

# queue and boarding (driven by evac.gd)
var queue_slots: Array = []   # Vector3, slot 0 at the gangway foot
var queue: Array = []         # people, by slot
var board_path: Array = []    # Vector3 points from the gangway foot to the hatch
var boarding := false
var board_t := 0.0
var sources: Array = []       # [layer index, Rect2] where new evacuees appear (out of sight)
var crowd_spot := Rect2()     # where evacuees mill about when the queue is full
var evacuees_wanted := 14

func setup(level: Node3D) -> void:
	L = level
	rng.seed = 2611
	ray.collision_mask = 1
	ray.hit_from_inside = true   # a ray starting inside something tall (a container) counts as blocked
	for s in SPECIES:
		var p := Model54.path("res://models/citizens/%s.glb" % s)
		if ResourceLoader.exists(p): scenes[s] = load(p)
	preload("res://scripts/level/close499/close499.gd").warm()   # close499: smooth bodies, before citlook495 copies them
	CL495.warm(scenes); CL496.warm()

## a walk layer: everything at floor height y inside r
func add_layer(name_: String, y: float, r: Rect2) -> int:
	var w := int(ceil(r.size.x / CELL)); var h := int(ceil(r.size.y / CELL))
	var hg := PackedFloat32Array(); hg.resize(w * h)
	var wk := PackedByteArray(); wk.resize(w * h)
	layers.append({ name = name_, y = y, rect = r, w = w, h = h, hgt = hg, walk = wk, astar = null, scan = 0 })
	return layers.size() - 1

## a home area: `count` people of the given roles ("roam", "evac") start in it
func add_zone(name_: String, layer: int, r: Rect2, count: int, roles := ["roam"]) -> void:
	count = Device.scale(count)   # fewer people on phones and in browsers
	zones.append({ name = name_, layer = layer, rect = r, count = count, roles = roles })

func _ready() -> void:
	bark_player = AudioStreamPlayer3D.new(); bark_player.bus = "World"; bark_player.unit_size = 7.0
	bark_player.max_distance = 45.0; bark_player.volume_db = -2.0
	add_child(bark_player)

func _exit_tree() -> void:
	O869.stop()

# ------------------------------------------------------------------ the walk grid
func _scan(dt: float) -> bool:
	var space := get_world_3d().direct_space_state
	var budget := SCAN_PER_FRAME
	for ly in layers:
		var n: int = ly.w * ly.h
		if O869.ON and ly.scan < n and budget > 0: budget = O869.scan(space, ray, ly, budget, CELL)      # o869: the same cells, less work round each
		if preload("res://scripts/level/o801/o801.gd").ON: budget = _scan_cells(ly, space, budget)
		while ly.scan < n and budget > 0:
			var i: int = ly.scan
			var cx := i % int(ly.w); var cz := i / int(ly.w)
			var x: float = ly.rect.position.x + (cx + 0.5) * CELL
			var z: float = ly.rect.position.y + (cz + 0.5) * CELL
			ray.from = Vector3(x, ly.y + 2.2, z); ray.to = Vector3(x, ly.y - 0.8, z)
			var hit := space.intersect_ray(ray)
			var ok := false
			if hit and hit.normal.y > 0.85 and absf(hit.position.y - ly.y) < 0.45: ok = true
			if ok and not preload("res://scripts/level/belt295/belt295.gd").walkable(hit): ok = false   # belt295: not on running belts
			ly.walk[i] = 1 if ok else 0
			ly.hgt[i] = hit.position.y if ok else ly.y
			ly.scan += 1; budget -= 1
		if ly.scan < n: return false
	if O869.ON: return O869.finish(self)      # o869: the path grids on worker threads
	for ly in layers:
		if ly.astar == null:
			_finish_layer(ly)
			if preload("res://scripts/level/press561/press561.gd").ON and preload("res://scripts/level/press561/press561.gd").due(_tick_t): return false      # press561: the next layer's grid next tick
	return true

## o801: the same cells and rays as _scan's loop, with the layer's values and the ray at hand
func _scan_cells(ly: Dictionary, space: PhysicsDirectSpaceState3D, budget: int) -> int:
	const Belt := preload("res://scripts/level/belt295/belt295.gd")
	var w: int = ly.w; var i: int = ly.scan; var end := mini(w * int(ly.h), i + budget); var y: float = ly.y
	var x0: float = ly.rect.position.x; var z0: float = ly.rect.position.y
	var walk: PackedByteArray = ly.walk; var hgt: PackedFloat32Array = ly.hgt; var r := ray
	budget -= end - i
	while i < end:
		var at := Vector3(x0 + (i % w + 0.5) * CELL, y + 2.2, z0 + (i / w + 0.5) * CELL)
		r.from = at; at.y = y - 0.8; r.to = at
		var hit := space.intersect_ray(r)
		walk[i] = 0; hgt[i] = y
		if hit:
			var hy: float = hit.position.y
			if absf(hy - y) < 0.45 and hit.normal.y > 0.85 and Belt.walkable(hit): walk[i] = 1; hgt[i] = hy
		i += 1
	ly.scan = i; ly.walk = walk; ly.hgt = hgt
	return budget

func _finish_layer(ly: Dictionary) -> void:
	var w: int = ly.w; var h: int = ly.h
	var edge := PackedByteArray(); edge.resize(w * h)
	for i in w * h:
		if ly.walk[i] == 0: continue
		var cx := i % w; var cz := i / w
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + d.x; var nz: int = cz + d.y
			if nx < 0 or nz < 0 or nx >= w or nz >= h or ly.walk[nz * w + nx] == 0:
				edge[i] = 1; break
	for i in w * h: if edge[i]: ly.walk[i] = 2
	if _m89 and _finish_patches(ly): return
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, w, h); a.cell_size = Vector2(1, 1)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.update()
	for i in w * h:
		var c := Vector2i(i % w, i / w)
		if ly.walk[i] == 0: a.set_point_solid(c, true)
		elif ly.walk[i] == 2: a.set_point_weight_scale(c, 4.0)
	ly.astar = a

## mem89: one small AStarGrid2D per connected walkable patch; ly.patch maps a cell to its patch (1-based, 0 void)
func _finish_patches(ly: Dictionary) -> bool:
	var w: int = ly.w; var h: int = ly.h
	var pm := PackedByteArray(); pm.resize(w * h)
	var grids: Array = [null]
	var stack := PackedInt32Array()
	for i0 in w * h:
		if ly.walk[i0] == 0 or pm[i0] != 0: continue
		if grids.size() > 254: return false
		var id := grids.size()
		var x0 := w; var x1 := 0; var z0 := h; var z1 := 0
		var cells := PackedInt32Array()
		stack.append(i0); pm[i0] = id
		while not stack.is_empty():
			var i: int = stack[stack.size() - 1]; stack.resize(stack.size() - 1)
			cells.append(i)
			var cx := i % w; var cz := i / w
			x0 = mini(x0, cx); x1 = maxi(x1, cx); z0 = mini(z0, cz); z1 = maxi(z1, cz)
			if cx > 0 and ly.walk[i - 1] != 0 and pm[i - 1] == 0: pm[i - 1] = id; stack.append(i - 1)
			if cx < w - 1 and ly.walk[i + 1] != 0 and pm[i + 1] == 0: pm[i + 1] = id; stack.append(i + 1)
			if cz > 0 and ly.walk[i - w] != 0 and pm[i - w] == 0: pm[i - w] = id; stack.append(i - w)
			if cz < h - 1 and ly.walk[i + w] != 0 and pm[i + w] == 0: pm[i + w] = id; stack.append(i + w)
		var a := AStarGrid2D.new()
		a.region = Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1); a.cell_size = Vector2(1, 1)
		a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		a.update()
		a.fill_solid_region(a.region, true)
		for i in cells:
			var c := Vector2i(i % w, i / w)
			a.set_point_solid(c, false)
			if ly.walk[i] == 2: a.set_point_weight_scale(c, 4.0)
		grids.append(a)
	ly.patch = pm
	ly.astar = grids
	return true

func _cell(ly: Dictionary, p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x - ly.rect.position.x) / CELL)), int(floor((p.z - ly.rect.position.y) / CELL)))

func _walk_at(ly: Dictionary, c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= ly.w or c.y >= ly.h: return 0
	return ly.walk[c.y * ly.w + c.x]

func _world(ly: Dictionary, c: Vector2i) -> Vector3:
	var i: int = c.y * ly.w + c.x
	return Vector3(ly.rect.position.x + (c.x + 0.5) * CELL, ly.hgt[i], ly.rect.position.y + (c.y + 0.5) * CELL)

func _floor_y(ly: Dictionary, p: Vector3) -> float:
	var c := _cell(ly, p)
	if _walk_at(ly, c) == 0: return p.y
	return ly.hgt[c.y * ly.w + c.x]

## a random open (non-edge) cell inside r, or the zero cell (-1, -1) when there is none
var _piece := 0      # l916: while a goal is picked for someone, the piece of floor they stand on
func _random_cell(ly: Dictionary, r: Rect2, tries := 24) -> Vector2i:
	for k in tries:
		var p := Vector3(rng.randf_range(r.position.x, r.end.x), 0, rng.randf_range(r.position.y, r.end.y))
		var c := _cell(ly, p)
		if _walk_at(ly, c) == 1 and preload("res://scripts/level/trim530/vault574.gd").sealed(_world(ly, c)): continue      # vault574: nobody stands in the locked bank vault
		if _piece > 0 and _walk_at(ly, c) == 1 and not L916.ok(ly, _piece, c): continue
		if _walk_at(ly, c) == 1 and L1006.taken(self, _world(ly, c)): continue      # l1006: not on top of a stall keeper or a talker
		if _walk_at(ly, c) == 1 and not (not d105.is_empty() and D105.blocked(self, _world(ly, c))): return c
	return Vector2i(-1, -1)

## docks105: head for a spot outside the fight area (running), or hold and look when there is none
func d105_leave(p: Dictionary) -> void:
	_leave_queue(p)
	var ly: Dictionary = layers[p.layer]
	var to := Vector2i(-1, -1); var best := 1e9
	var wide := D105.wide()          # crowd123: the whole walk layer round the person, not only their home area (which can lie wholly inside the fight)
	for k in (12 if wide else 8):
		var r := Rect2(p.pos.x - 22, p.pos.z - 22, 44, 44).intersection((p.home as Rect2).grow(6))
		if wide: r = Rect2(p.pos.x - 40, p.pos.z - 40, 80, 80).intersection(ly.rect)
		var c := _random_cell(ly, r, 6)
		if c.x < 0: continue
		var d := _world(ly, c).distance_to(p.pos)
		if d < best: best = d; to = c
	if to.x < 0:
		p.d105_n = p.get("d105_n", 0) + 1
		if wide and p.d105_n >= 2 and L1065.unseen(p.pos):        # no way out: they leave the scene (come back later as new arrivals out of sight, as boarders do)
			p.state = "gone"; p.t = rng.randf_range(8.0, 14.0); p.node.visible = false; p.flee_from = Vector3.ZERO
			if p.luggage: p.luggage.visible = false
			return
		_react(p, "cower", 1.5); return
	p.d105_n = 0
	p.flee_from = Vector3.ZERO
	p.dest = to; p.want_path = true; p.state = "walk"
	if p.luggage: p.luggage.visible = false
	p.speed = rng.randf_range(4.2, 5.2)
	if not D364.startle(self, p, true): _play(p, p.run_clip, 0.2, p.speed / 5.0)   # danger364: look at the fight first

func _nearest_walk(ly: Dictionary, p: Vector3) -> Vector2i:
	var c := _cell(ly, p)
	if _walk_at(ly, c) != 0: return c
	for r in range(1, 6):
		for dx in range(-r, r + 1):
			for dz in [-r, r]:
				if _walk_at(ly, c + Vector2i(dx, dz)) != 0: return c + Vector2i(dx, dz)
				if _walk_at(ly, c + Vector2i(dz, dx)) != 0: return c + Vector2i(dz, dx)
	return Vector2i(-1, -1)

## a path of world points from p to cell `to` (thinned: points kept only where the direction changes)
func _path(ly: Dictionary, p: Vector3, to: Vector2i) -> PackedVector3Array:
	var out := PackedVector3Array()
	var from := _nearest_walk(ly, p)
	if from.x < 0 or to.x < 0 or to.x >= ly.w or to.y >= ly.h: return out
	var ids: Array[Vector2i]
	if ly.astar is Array:
		var pid: int = ly.patch[from.y * ly.w + from.x]
		if pid == 0 or pid != ly.patch[to.y * ly.w + to.x]: return out
		ids = (ly.astar[pid] as AStarGrid2D).get_id_path(from, to, true)
	else:
		ids = ly.astar.get_id_path(from, to, true)
	var last_d := Vector2i.ZERO
	for k in range(1, ids.size()):
		var d: Vector2i = ids[k] - ids[k - 1]
		if d != last_d and k > 1: out.append(_world(ly, ids[k - 1]))
		last_d = d
	if ids.size() > 0: out.append(_world(ly, ids[ids.size() - 1]))
	# jitter so a crowd heading the same way doesn't walk in single file
	for k in range(out.size() - 1):
		var q := out[k] + Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		if C488.jit_ok(self, ly, q): out[k] = q      # crowd488: not into edge or soft cells
	return out

# ------------------------------------------------------------------ people
func _material_for(species: String, tint: int, si: int, base: Material) -> Material:
	var key := "%s:%d:%d" % [species, tint, si]
	if mats.has(key): return mats[key]
	var m: Material = base
	if tint > 0 and base is StandardMaterial3D:
		m = base.duplicate(); (m as StandardMaterial3D).albedo_color = (base as StandardMaterial3D).albedo_color * TINTS[tint]
	mats[key] = m
	return m

func _make_body(species: String, tint: int) -> Node3D:
	var holder := Node3D.new()
	var sc: PackedScene = scenes.get(species)
	if sc == null:
		# placeholder: a capsule with a head (only if the models are missing)
		var cm := CapsuleMesh.new(); cm.radius = 0.3; cm.height = 1.5
		var mi := MeshInstance3D.new(); mi.mesh = cm; mi.position.y = 0.75; holder.add_child(mi)
		return holder
	var m: Node3D = sc.instantiate()
	holder.add_child(m)
	if not has_meta("looped_" + species):
		# the clips come in from glTF without looping: every one of them loops here (shared by all instances)
		set_meta("looped_" + species, true)
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		if ap:
			for n in ap.get_animation_list(): ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if tint > 0 and mm.mesh:
			for si in mm.mesh.get_surface_count():
				var base := mm.mesh.surface_get_material(si)
				if base: mm.set_surface_override_material(si, _material_for(species, tint, si, base))
	return holder

## (the bag and strap meshes and materials are shared by everyone; a bag is scaled to its carrier)
var _bag := {}
func _luggage(holder: Node3D, h: float) -> Node3D:
	if _bag.is_empty():
		for c in [Color(0.62, 0.3, 0.2), Color(0.2, 0.42, 0.6), Color(0.75, 0.6, 0.25), Color(0.5, 0.25, 0.45)]:
			var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.6
			(_bag.get_or_add("mats", []) as Array).append(m)
		_bag.strap = StandardMaterial3D.new(); (_bag.strap as StandardMaterial3D).albedo_color = Color(0.25, 0.18, 0.12)
		_bag.box = BoxMesh.new(); (_bag.box as BoxMesh).size = Vector3(0.62, 0.42, 0.26)
		_bag.band = BoxMesh.new(); (_bag.band as BoxMesh).size = Vector3(0.64, 0.06, 0.28)
		var b514: Array = preload("res://scripts/level/bags514/bags514.gd").carried(_bag.box, _bag.band); _bag.box = b514[0]; _bag.band = b514[1]   # bags514: a belted case on PC
	var b := Node3D.new(); holder.add_child(b)
	var mats: Array = _bag.mats
	var mi := MeshInstance3D.new(); mi.mesh = _bag.box; mi.material_override = mats[rng.randi() % mats.size()]; b.add_child(mi)
	var si := MeshInstance3D.new(); si.mesh = _bag.band; si.material_override = _bag.strap; b.add_child(si)
	b.scale = Vector3.ONE * (h / 1.7)
	b.position = Vector3(0, 0.95 * h / 1.7, 0.42 * h / 1.7)
	return b

## (species_: force a species, e.g. systems/liberation.gd's grateful citizens; returns the person, or {} when there was no room)
func _spawn(zone: Dictionary, role: String, species_ := "") -> Dictionary:
	var ly: Dictionary = layers[zone.layer]
	var c := _random_cell(ly, zone.rect, 60)
	if c.x < 0: return {}
	var species: String = species_ if species_ != "" else SPECIES[people.size() % SPECIES.size()]
	var tint := rng.randi() % TINTS.size()
	var node := _make_body(species, tint)
	P500.person(node)
	add_child(node)
	var s := rng.randf_range(0.9, 1.08)
	node.scale = Vector3.ONE * s
	var pos := _world(ly, c)
	node.position = pos
	CL495.crowd(node, species, pos, people.size())
	var ap: AnimationPlayer = node.find_child("AnimationPlayer", true, false)
	var p := { node = node, ap = ap, species = species, layer = zone.layer, home = zone.rect, pos = pos,
		yaw = rng.randf() * TAU, state = "react", t = rng.randf_range(0.2, 2.0), path = PackedVector3Array(), pi = 0,
		speed = 5.0, anim = "", role = role, active = true, d620 = 1e6, own620 = 0, rest506 = false, t506 = 0.0, luggage = null, slot = -1, flee_from = Vector3.ZERO,
		run_clip = "run" if rng.randf() < 0.6 else "run2", rate = rng.randf_range(0.9, 1.12), threat_t = rng.randf(), want_path = false,
		dest = Vector2i(-1, -1), react = "look",
		meshes = node.find_children("*", "MeshInstance3D", true, false), near = true, off = false, shad = true, adt = 0.0, phase = people.size() % 3, skip = 0 }
	CL496.crowd(p, people.size())
	if role == "evac":
		p.luggage = _luggage(node, 1.7); CL496.bag(p, p.luggage)
		p.luggage.visible = false
	people.append(p)
	_react(p, ["look", "idle", "wave"].pick_random(), rng.randf_range(0.3, 2.5))
	return p

func _play(p: Dictionary, clip: String, blend := 0.25, speed := 1.0) -> void:
	if p.ap == null: return
	p.ap.speed_scale = speed * p.rate
	if p.anim == clip: return
	if p.has("sl") and not clip.begins_with("sl/") and (U371.SL().keep(p) or SF493.keep_up(p)): return     # sitlean373: stays seated / leaning (sitfight493: or is getting up)
	p.anim = clip
	var c := CL496.clip(p, clip) if p.ap.has_animation(clip) else "idle"
	var was := String(p.ap.current_animation); var was_at := CL496.at(p)
	if S490.defer(p, c, blend): return      # small490: the same canned clip started by many at once ripples
	if p.ap.has_animation(c): p.ap.play(c, blend); preload("res://scripts/level/repeat271/repeat271.gd").phase(p.ap, c); CL496.phase(p, c, was, was_at)   # repeat271: not in step with the others

func _react(p: Dictionary, what: String, dur: float) -> void:
	p.state = "react"; p.t = dur; p.react = what
	_play(p, what)

## head off somewhere: evacuees to the queue (or the crowd by it), everyone else to a random spot of home
func _go(p: Dictionary, run := true) -> void:
	var ly: Dictionary = layers[p.layer]
	_piece = L916.of(self, p)
	if _piece > 0: L916.leave(self, p, p.home)
	if L1006.pen(self, p): return      # l1006: no pacing on a scrap of floor
	var to := Vector2i(-1, -1)
	if p.role == "evac" and p.state != "flee":
		var free := _free_slot()
		if free >= 0 and L1065.to_queue(self, ly, _nearest_walk(ly, p.pos), free):      # l1065: not from floor that doesn't lead there
			queue[free] = p; p.slot = free
			to = _nearest_walk(ly, queue_slots[free])
		else:
			to = _random_cell(ly, crowd_spot)
	if to.x < 0: to = U371.go(self, p)      # use371: sometimes a free spot by a prop (and any old spot is given back)
	if to.x < 0: to = preload("res://scripts/level/life495/life495.gd").go(self, p)      # life495: sometimes over to someone for a chat
	if to.x < 0:
		var area: Rect2 = p.home
		if p.flee_from != Vector3.ZERO:
			# pick the far one of a few candidates around, away from the threat
			var best := -1.0
			for k in 6:
				var r := Rect2(p.pos.x - 14, p.pos.z - 14, 28, 28).intersection(area.grow(6))
				var c := _random_cell(ly, r, 8)
				if c.x < 0: continue
				var d := D364.flee_score(self, p, _world(ly, c), k)   # danger364: away from it, out of Vesk's line, spread out
				if d > best: best = d; to = c
		if to.x < 0: to = L827.pick(self, p, ly, area, _random_cell(ly, area))
	if to.x < 0 and _piece > 0: to = _random_cell(ly, p.home, 96)
	if to.x < 0 and _piece > 0: to = L916.near(self, p, ly)
	_piece = 0
	if to.x < 0:
		_react(p, "look", 2.0); return
	p.dest = to; p.want_path = true
	p.state = "walk"
	var carrying: bool = p.role == "evac" and p.slot >= 0 and p.flee_from == Vector3.ZERO
	if p.luggage: p.luggage.visible = carrying; G1150.in_hand(p)
	if carrying: p.speed = rng.randf_range(2.3, 2.8); _play(p, "carry", 0.25, 1.3)
	elif p.get("creep", false): p.creep = false; p.speed = 1.3; _play(p, "sneak")   # back out of hiding (liberation.gd)
	elif run and not (calm or (p.get("lib", false) and not D364.flees(p))):   # danger364: freed people run from a threat too
		p.speed = rng.randf_range(4.2, 5.6)
		if not D364.startle(self, p): _play(p, p.run_clip, 0.2, p.speed / 5.0)   # danger364: a calm person looks first
	elif calm or p.get("lib", false): p.speed = rng.randf_range(2.4, 3.2); _play(p, "run2", 0.25, p.speed / 4.8)
	else: p.speed = 1.5; _play(p, "sneak")

func _free_slot() -> int:
	for i in queue.size():
		if queue[i] == null: return i
	return -1

# ------------------------------------------------------------------ per frame
var _tick_t := 0
const O772 := preload("res://scripts/level/o772/o772.gd")
const O869 := preload("res://scripts/level/o869/o869.gd")
const G1150 := preload("res://scripts/level/g1150/g1150.gd")
var _share := 0
var _share_f := -1
var _made := -1            # press561: people made so far (-1: the walk grid isn't done)
var _todo561: Array = []
func _physics_process(dt: float) -> void:
	if not ready_:
		if L == null or not L.is_inside_tree(): return
		t += dt
		if t < 0.2: return        # let the level's bodies register first
		_tick_t = Time.get_ticks_usec()
		if O772.ON:      # o772: a slow frame makes up to 8 ticks at once, and each took its share of the grid: four shares a frame, so it is still done behind the black picture
			_share = _share + 1 if _share_f == Engine.get_process_frames() else 1; _share_f = Engine.get_process_frames()
			if _share > 4: return
		if _made >= 0 or _scan(dt):
			if _made < 0:
				_made = 0; _todo561 = []
				for z in zones:
					for k in z.count: _todo561.append([z, z.roles[k % z.roles.size()]])
			while _made < _todo561.size():      # press561: a few people a tick, in the same order (they were all made in one)
				if preload("res://scripts/level/press561/press561.gd").ON and preload("res://scripts/level/press561/press561.gd").due(_tick_t): return
				_spawn(_todo561[_made][0], _todo561[_made][1]); _made += 1
			_todo561 = []
			ready_ = true
			Game.mem_mark("crowd walk grid")
			if OS.get_cmdline_user_args().has("--mem-layers"):
				for ly in layers:
					var wk := 0
					for i in ly.w * ly.h: if ly.walk[i] != 0: wk += 1
					print("[layers] %s %dx%d cells %d walkable %d" % [ly.name, ly.w, ly.h, ly.w * ly.h, wk])
			queue.resize(queue_slots.size()); queue.fill(null)
			Game.mem_mark("crowd people")
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--panic-map="): _dump_map(a.substr(12))

## People move once per drawn frame, not per physics step: they have no bodies, and at 120 Hz physics a
## slow frame ran the whole crowd (and its O(n^2) separation) four or five times over.
func _process(dt: float) -> void:
	if not ready_ or paused: return
	dt = F887.cap(dt)
	t += dt
	var pl: Node3D = Game.player
	var pp: Vector3 = pl.global_position if pl else Vector3(1e6, 0, 1e6)
	_pp = pp
	bot_t -= dt
	if bot_t <= 0.0:
		bot_t = 0.3
		bots.clear()
		for b in get_tree().get_nodes_in_group("bots"):
			if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead"): bots.append((b as Node3D).global_position)
	path_budget = 3
	_d105_t -= dt
	if _d105_t <= 0.0:
		_d105_t = 0.25
		D105.refresh(self)
	L1006.look(self, dt)
	_awake.clear(); _rest.clear()
	for p in people:
		if p.skip > 0 and O620.ON and p.state != "gone" and not p.has("s490"):      # o620: far off and standing still
			p.skip -= 1; _rest.append(p); continue
		_awake.append(p)
		var pdt := C506.turn(p, dt)      # crowd506: off screen every other frame
		if pdt >= 0.0: _step(p, pdt, pp)
	var _t0 := Time.get_ticks_usec() if _time_it else 0
	_separate(pp)
	L1006.apart(self, dt)
	if _time_it:
		_sep_us += Time.get_ticks_usec() - _t0; _sep_n += 1
		if _sep_n >= 300: print("[crowd-time] separate %.3f ms avg over %d people" % [_sep_us / 1000.0 / _sep_n, people.size()]); _sep_us = 0; _sep_n = 0
	_boarding(dt)
	_barks(dt, pp)

## Level of detail for people: past SHADOW_D they stop casting shadows, past NEAR_D their animation
## updates every other frame (staggered, with the time saved up so they don't slow down).
static var NEAR_D: float = 24.0 * _lite_k
## phones: people cast no shadows at all (the sun's shadow map is the costliest pass there)
static var SHADOW_D: float = 0.0 if (Device.phone() and _lite_k < 1.0) else 36.0 * _lite_k
func _lod(p: Dictionary, d: float, dt: float) -> void:
	var shad := d < SHADOW_D
	if shad != p.shad:
		p.shad = shad
		for mi in p.meshes:
			if is_instance_valid(mi): (mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shad else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if p.ap == null: return
	var near := d < NEAR_D
	var off: bool = (near or p.active) and C498.off(p.pos)
	if near != p.near or off != p.off:
		# off screen their own clock stops; coming back they first catch up on the time saved up
		if off != p.off and p.adt > 0.0 and p.active: p.ap.advance(p.adt)
		p.near = near; p.off = off
		p.ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE if near and not off else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		p.adt = 0.0
	if (off or not near) and p.active:
		p.adt += dt
		var ev := O776.gap(C498.EVERY) if off else 2
		if Engine.get_process_frames() % ev == p.phase % ev:
			p.ap.advance(p.adt); p.adt = 0.0

const C506 := preload("res://scripts/level/crowd506/crowd506.gd")
var _awake: Array = []        # o620: the people stepped this frame ...
var _rest: Array = []         # ... and those left alone
func _step(p: Dictionary, dt: float, pp: Vector3) -> void:
	if p.has("s490"): S490.tick(p, dt)
	if p.state == "gone":
		p.t -= dt
		if p.t <= 0.0: _respawn(p, pp)
		return
	if p.skip > 0: p.skip -= 1; return
	var d := Vector2(p.pos.x - pp.x, p.pos.z - pp.z).length()
	var act := d < ACTIVE_D and absf(p.pos.y - pp.y) < 30.0
	if act != p.active:
		p.active = act
		if p.ap: p.ap.active = act
	p.node.visible = d < SHOW_D
	p.d620 = d
	_lod(p, d, dt)
	# far away people stand still, except those on their way somewhere (evacuees must still reach the queue)
	if not act and p.state != "walk":
		# well out of range and standing still: look again in a few frames (staggered), not every frame
		if d > ACTIVE_D + 6.0 and not _no_skip: p.skip = 4 + (int(p.node.get_instance_id()) + Engine.get_process_frames()) % 4
		return
	# threats: a bot close by makes people duck and run (queuers just flinch)
	p.threat_t -= dt
	var up493: bool = p.has("sl") and SF493.hold(self, p)   # sitfight493: off the seat first
	if p.threat_t <= 0.0 and not up493:
		p.threat_t = 0.35
		var near := Vector3.ZERO; var nd := 8.0
		for b in bots:
			var bd: float = (b as Vector3).distance_to(p.pos)
			if bd < nd: nd = bd; near = b
		if near != Vector3.ZERO and not calm:
			if p.state == "queue" or p.state == "board":
				if p.anim != "cower" and rng.randf() < 0.3: _play(p, "cower")
			elif p.state != "cower" and p.flee_from.distance_to(near) > 3.0 and not D105.pushed_out(self, p):
				p.flee_from = near
				_leave_queue(p)
				p.state = "cower"; p.t = rng.randf_range(0.5, 0.9); _play(p, "cower", 0.12)
				if rng.randf() < 0.5: _scream(p)
		elif p.flee_from != Vector3.ZERO and p.flee_from.distance_to(p.pos) > 16.0:
			p.flee_from = Vector3.ZERO
	if not d105.is_empty() and not up493: D105.step(self, p)
	match p.state:
		"react", "cower":
			p.t -= dt
			if p.has("l1142"): L1142.settle(self, p, dt)
			L827.ease_off(self, p, dt)
			if T1128.ON: T1128.settle(self, p, dt)      # t1128: off or onto the step they stand on, also after a nudge
			elif p.has("l1127"): L1127.settle(p, dt)      # l1127: off or onto the step they stopped on
			_face(p, U371.face(p, (pp - p.pos) if d < 9.0 and p.state == "react" and not preload("res://scripts/level/afk301/afk301.gd").no_cheers() else Vector3.ZERO), dt, 3.0)     # afk301: they stop turning to a Vesk who isn't moving
			if p.t <= 0.0: _go(p, true)
		"walk":
			if D364.held(self, p, dt): return       # danger364: still taking in the danger
			if p.want_path:
				if path_budget <= 0: return
				path_budget -= 1
				p.want_path = false
				p.path = _path(layers[p.layer], p.pos, p.dest); p.pi = 0
				L916.walk(self, p)
				if P209.ON and P209.vet(self, p): return
				if p.path.is_empty():
					_leave_queue(p); _react(p, "look", 1.5); return
			_follow(p, dt)
		"queue":
			p.t -= dt
			var slot: Vector3 = queue_slots[p.slot]
			var to: Vector3 = slot - p.pos; to.y = 0
			if to.length() > 0.15:
				p.pos += to.normalized() * minf(to.length(), 1.6 * dt)
				_play(p, "carry" if to.length() > 0.4 else p.anim)
			if p.t <= 0.0:
				p.t = rng.randf_range(2.5, 6.0)
				_play(p, ["idle", "look", "wave", "shout", "hop", "idle", "wave"].pick_random())
			_face(p, (board_path[0] - p.pos) if board_path.size() > 0 else Vector3.ZERO, dt, 4.0)
			p.pos.y = _floor_y(layers[p.layer], p.pos)
		"board":
			if p.pi >= p.path.size():
				p.state = "gone"; p.t = rng.randf_range(10.0, 22.0); p.node.visible = false; return
			var tgt: Vector3 = p.path[p.pi]
			var v: Vector3 = tgt - p.pos
			if v.length() < 0.2: p.pi += 1; return
			if _r31: p.pos += _steer(p, v.normalized()) * minf(v.length(), 2.4 * dt) * _slow(p, v)
			else: p.pos += v.normalized() * minf(v.length(), 2.4 * dt)
			_face(p, v, dt, 8.0)
	if p.state == "queue" or p.state == "board": G1150.case(p, dt)
	if C498.same(p.node, p.pos, p.yaw): return
	p.node.position = p.pos
	p.node.rotation.y = p.yaw

func _follow(p: Dictionary, dt: float) -> void:
	if p.pi >= p.path.size():
		if U371.arrive(self, p): return       # use371: onto the spot, then use the prop
		if preload("res://scripts/level/life495/life495.gd").arrive(self, p): return       # life495: onto the spot, then chat
		if p.role == "evac" and p.slot >= 0 and not L1065.at_slot(self, p): _leave_queue(p)      # l1065: the way there ended early
		if p.role == "evac" and p.slot >= 0 and p.flee_from == Vector3.ZERO:
			p.state = "queue"; p.t = rng.randf_range(0.5, 2.0)
			G1150.queued(p)      # g1150: the case stays with them
			_play(p, "idle")
			return
		if L763.elbow(self, p): return       # l795: not on top of someone who already stands there
		var acts := ["look", "look", "shout", "hop", "wave", "cower", "idle"]
		if p.role == "evac": acts = ["wave", "wave", "shout", "hop", "look"]
		if calm: acts = ["hop", "wave", "hop", "idle"]
		elif p.get("lib", false): acts = ["idle", "look", "wave", "idle", "hop", "look"]   # their area is liberated (liberation.gd)
		acts = L1142.acts(self, p, L763.acts(self, p, acts))
		var act := D364.pick(self, p, acts)        # danger364: no waving by a bot; cower by cover
		if not (act == "cower" and D364.to_cover(self, p)): _react(p, act, L1142.stay(self, p, act, L1006.stay(p, L763.stay(p, rng.randf_range(1.2, 3.5))))); L1127.stop(self, p)
		return
	var tgt: Vector3 = p.path[p.pi]
	var v: Vector3 = tgt - p.pos; v.y = 0
	if v.length() < 0.45 or L827.under_vesk(self, p, tgt, _pp):
		p.pi += 1; return
	if (p.get(&"o805", 0.0) <= t or not L763.O805) and L763.stalled(self, p, tgt, dt): return      # (o805: 8 looks a second each)
	var step: Vector3 = v.normalized() * p.speed * dt
	if _r31: step = _steer(p, v.normalized()) * p.speed * dt * _slow(p, v)
	if P209.ON: step = P209.steer(self, p, step, dt)
	step = L1006.round_them(self, p, step)      # l1006: and round the townsfolk who are not in the crowd
	step = L1142.set_off(self, p, v, step)      # l1142: turn first
	var np: Vector3 = p.pos + step
	var ly: Dictionary = layers[p.layer]
	if not d105.is_empty() and D105.hold(self, p, np):
		_react(p, "look", 1.2); return   # docks105: a fight is on ahead, wait at the edge
	var fi := -1                      # o620: the grid cell under them, looked up once
	if O620.ON:
		var o: Vector2 = (ly.rect as Rect2).position
		var fx := floori((np.x - o.x) / CELL); var fz := floori((np.z - o.y) / CELL)
		if fx >= 0 and fz >= 0 and fx < ly.w and fz < ly.h:
			fi = fz * int(ly.w) + fx
			if ly.walk[fi] == 0: fi = -1
		if O620.CHECK: O620.count("cell under a walker", (fi >= 0) == (_walk_at(ly, _cell(ly, np)) != 0) and (fi < 0 or ly.hgt[fi] == _floor_y(ly, np)))
	if fi < 0 and _walk_at(ly, _cell(ly, np)) == 0 and not (P209.ON and _walk_at(ly, _cell(ly, p.pos)) == 0):   # (panic209: a step off a blocked spot is fine)
		# something moved in the way (or the path cut a corner): ask for a new one
		p.want_path = true; return
	p.pos = np
	p.pos.y = lerpf(p.pos.y, ly.hgt[fi] if fi >= 0 else _floor_y(ly, np), 1.0 - exp(-12.0 * dt))
	_face(p, v, dt, 10.0)

## rails31: a walking direction bent round Vesk when he stands in the way ahead (side away from him)
func _steer(p: Dictionary, dir: Vector3) -> Vector3:
	var dp: Vector3 = _pp - p.pos
	if absf(dp.y) > 2.0: return dir
	dp.y = 0.0
	var d2 := dp.length_squared()
	if d2 > 5.76 or d2 < 0.0001: return dir
	var d := sqrt(d2)
	var ahead := dir.dot(dp / d)
	if ahead < 0.0: return dir
	var side := Vector3(-dir.z, 0, dir.x)
	if side.dot(dp) > 0.0: side = -side
	side = L827.side(self, p, side, dir)
	var w := clampf((2.4 - d) / 1.4, 0.0, 1.0) * (0.4 + ahead)
	return (dir + side * w * 1.6).normalized()

## rails31: slow down when about to bump into Vesk
func _slow(p: Dictionary, dir: Vector3) -> float:
	var dp: Vector3 = _pp - p.pos
	if absf(dp.y) > 2.0: return 1.0
	dp.y = 0.0
	var d2 := dp.length_squared()
	if d2 > 1.44: return 1.0
	return 0.35 if dir.normalized().dot(dp) > 0.0 else 1.0

func _face(p: Dictionary, dir: Vector3, dt: float, rate: float) -> void:
	if dir.length_squared() < 0.01: return
	p.yaw = L1142.turn(self, p, lerp_angle(p.yaw, atan2(dir.x, dir.z), 1.0 - exp(-rate * dt)), dt)

## keep people out of each other and out of Vesk's way
## People are bucketed on a 0.75 m grid first so each only checks the 3x3 cells round it, not everyone
## (it was O(n^2): ~1 ms a frame for the PC's 80 people here, several times that on a phone's CPU).
## `--no-crowd-grid`: the old all-pairs loop.
var _no_grid := OS.get_cmdline_user_args().has("--no-crowd-grid")
var _grid := {}
func _separate(pp: Vector3) -> void:
	if not _no_grid: _separate_grid(pp); return
	var n := people.size()
	for i in n:
		var a: Dictionary = people[i]
		if not a.active or a.state == "gone" or a.state == "board": continue
		var ly: Dictionary = layers[a.layer]
		var push := Vector3.ZERO
		var dp: Vector3 = a.pos - pp; dp.y = 0
		var pd := dp.length()
		if pd < 1.1 and absf(a.pos.y - pp.y) < 2.0 and not G1150.seated(self, a):      # g1150
			push += (dp / maxf(pd, 0.05)) * (1.1 - pd) * 0.6
			if a.state == "react" or a.state == "queue":
				if a.anim != "cower" and a.anim != "hop" and L763.may_hop(self, a): _play(a, "hop")
		for j in range(i + 1, n):
			var b: Dictionary = people[j]
			if not b.active or b.layer != a.layer or b.state == "gone" or b.state == "board": continue
			var dv: Vector3 = a.pos - b.pos; dv.y = 0
			var dd := dv.length()
			if dd < 0.75 and dd > 0.001:
				var k := dv / dd * (0.75 - dd) * 0.5
				if a.state != "queue": push += k
				if b.state != "queue":
					var nb: Vector3 = b.pos - k
					if C488.sep_ok(self, ly, nb, b.pos): b.pos = nb
		if push != Vector3.ZERO:
			var na: Vector3 = a.pos + push
			if C488.sep_ok(self, ly, na, a.pos): a.pos = na

func _separate_grid(pp: Vector3) -> void:
	const G := 0.75
	if not _grid.is_empty(): _grid.clear()
	var n := people.size()
	var live := PackedInt32Array()      # o620: only those go through the second pass
	var close := PackedByteArray()      # o620: 1 = somebody else within about 2 m
	if O620.ON: close = O620.close(people)
	for i in n:
		var a: Dictionary = people[i]
		if not a.active or a.state == "gone": continue
		live.append(i)
		if a.state == "board" or (O620.ON and close[i] == 0): continue
		var key := Vector3i(a.layer, floori(a.pos.x / G), floori(a.pos.z / G))
		if _grid.has(key): (_grid[key] as Array).append(i)
		else: _grid[key] = [i]
	for i in live:
		var a: Dictionary = people[i]
		if a.state == "board":
			if _r31: _keep_off(a, pp)
			continue
		var ly: Dictionary = layers[a.layer]
		var push := Vector3.ZERO
		var dp: Vector3 = a.pos - pp; dp.y = 0
		var pd := dp.length()
		if pd < 1.1 and absf(a.pos.y - pp.y) < 2.0 and not G1150.seated(self, a):      # g1150
			push += (dp / maxf(pd, 0.05)) * (1.1 - pd) * 0.6
			if a.state == "react" or a.state == "queue":
				if a.anim != "cower" and a.anim != "hop" and L763.may_hop(self, a): _play(a, "hop")
			if _r31 and pd < 0.8:
				# right inside him: out to 0.8 m at once, round him if straight back is not walkable
				var away := (dp / pd) if pd > 0.05 else Vector3(cos(i), 0, sin(i))
				var out_p: Vector3 = pp + away * 0.8; out_p.y = a.pos.y
				if _walk_at(ly, _cell(ly, out_p)) == 0:
					var tang := Vector3(-away.z, 0, away.x)
					for sgn in [1.0, -1.0]:
						var alt: Vector3 = pp + (away + tang * sgn * 1.2).normalized() * 0.8; alt.y = a.pos.y
						if _walk_at(ly, _cell(ly, alt)) != 0: out_p = alt; break
				if _walk_at(ly, _cell(ly, out_p)) != 0: a.pos = out_p; push = Vector3.ZERO
		var cx := floori(a.pos.x / G); var cz := floori(a.pos.z / G)
		if O620.CHECK: O620.check_alone(people, i, close[i] == 0)
		for gx in (range(cx - 1, cx + 2) if not O620.ON or close[i] == 1 else []):
			for gz in range(cz - 1, cz + 2):
				var cell = _grid.get(Vector3i(a.layer, gx, gz))
				if cell == null: continue
				for j in cell:
					if j <= i: continue
					var b: Dictionary = people[j]
					var dv: Vector3 = a.pos - b.pos; dv.y = 0
					var dd := dv.length()
					if dd < 0.75 and dd > 0.001:
						var k := dv / dd * (0.75 - dd) * 0.5
						if a.state != "queue": push += F360.give(a, b, k)   # farlife360: a walker steps round a stander, not shoves it along
						if b.state != "queue":
							var nb: Vector3 = b.pos + F360.give(b, a, -k)
							if C488.sep_ok(self, ly, nb, b.pos): b.pos = nb
		if push != Vector3.ZERO:
			var na: Vector3 = a.pos + push
			if C488.sep_ok(self, ly, na, a.pos): a.pos = na

## rails31: people boarding the shuttle walk a set path (off the walk grid): just keep them out of Vesk
func _keep_off(a: Dictionary, pp: Vector3) -> void:
	var dp: Vector3 = a.pos - pp
	if absf(dp.y) > 2.0: return
	dp.y = 0.0
	var pd := dp.length()
	if pd >= 0.8: return
	var away := (dp / pd) if pd > 0.05 else Vector3(1, 0, 0)
	a.pos = Vector3(pp.x, a.pos.y, pp.z) + away * 0.8
	a.node.position = a.pos

# ------------------------------------------------------------------ the queue and boarding (evac.gd)
func _leave_queue(p: Dictionary) -> void:
	if p.slot >= 0 and p.slot < queue.size() and is_same(queue[p.slot], p): queue[p.slot] = null
	p.slot = -1
	if p.luggage: p.luggage.visible = false

## evac.gd: open or close the gangway. `path` runs from the gangway foot to inside the hatch.
func set_boarding(open: bool, path: Array) -> void:
	boarding = open; board_path = path; board_t = 0.8

func _boarding(dt: float) -> void:
	# shuffle forward: anyone in a later slot moves up into a free earlier one
	for i in queue.size():
		if queue[i] != null: continue
		for j in range(i + 1, queue.size()):
			var q = queue[j]
			if q != null and q.state == "queue":
				queue[j] = null; queue[i] = q; q.slot = i; break
	if not boarding or board_path.is_empty() or queue.is_empty(): return
	board_t -= dt
	if board_t > 0.0: return
	var p = queue[0]
	if p == null or p.state != "queue" or p.pos.distance_to(queue_slots[0]) > 1.0: return
	board_t = rng.randf_range(0.7, 1.2)
	queue[0] = null; p.slot = -1
	p.state = "board"; p.path = PackedVector3Array(board_path); p.pi = 0
	if p.luggage: p.luggage.visible = true
	_play(p, "carry", 0.2, 1.3)

func _respawn(p: Dictionary, pp: Vector3) -> void:
	# come back as a new evacuee somewhere in a source area, out of Vesk's sight
	for k in 6:
		if sources.is_empty(): break
		var s: Array = sources[rng.randi() % sources.size()]
		var ly: Dictionary = layers[s[0]]
		var c := _random_cell(ly, s[1], 12)
		if c.x < 0: continue
		var pos := _world(ly, c)
		if pos.distance_to(pp) < 26.0: continue
		if not L1065.to_queue(self, ly, c, 0) or pos.distance_to(pp) < 60.0 and not L1065.unseen(pos): continue
		p.layer = s[0]; p.pos = pos; p.flee_from = Vector3.ZERO
		p.node.position = p.pos; p.node.visible = true
		p.home = s[1]
		_go(p, false)
		return
	p.t = 3.0

# ------------------------------------------------------------------ voices
func _barks(dt: float, pp: Vector3) -> void:
	bark_t -= dt
	if bark_t > 0.0 or bark_player.playing: return
	if Game.input_locked or preload("res://scripts/level/walla376/walla376.gd").hush_barks(self): return   # walla376: no panic barks once calm
	# a story line is playing: stay quiet under it
	if Snd.get("voice_player") and Snd.voice_player and Snd.voice_player.playing:
		bark_t = 1.5; return
	var cands: Array = []
	for p in people:
		if not p.active or p.state == "gone" or p.get("lib", false): continue   # liberated people have stopped panicking
		var d: float = p.pos.distance_to(pp)
		if d > 3.0 and d < 16.0: cands.append(p)
	bark_t = rng.randf_range(3.0, 6.5)
	if cands.is_empty(): return
	var p: Dictionary = cands.pick_random()
	var who: String = BARK[p.species]
	var close: bool = p.pos.distance_to(pp) < 6.0
	var n := rng.randi_range(1, 4)
	# lines 5 are about Vesk: only when he's close, and each one once in a while
	if close and not special_done.has(who): n = 5; special_done[who] = true
	elif n == 1 and p.role == "evac": n = 2
	var id := "panic_%s_%d" % [who, n]
	if heard.get(id, -100.0) > t - 40.0: return
	heard[id] = t
	_say(p, id)

func _scream(p: Dictionary) -> void:
	if bark_player.playing or not preload("res://scripts/level/repeat271/repeat271.gd").rest_ok("panic_%s_6" % BARK[p.species], 30.0): return   # repeat271
	_say(p, "panic_%s_6" % BARK[p.species])

func _say(p: Dictionary, id: String) -> void:
	var path := "res://audio/voice/%s.ogg" % id
	if not ResourceLoader.exists(path) or not preload("res://scripts/level/bark388/bark388.gd").world_ok(id): return   # bark388
	var stream: AudioStream = load(path)
	if not preload("res://scripts/level/voice176/voice176.gd").world_ok("citizen", minf(stream.get_length(), 3.0) if stream else 3.0): return   # (fix186: the real length, so a plaza fight lets a short shout through)
	bark_player.stream = stream; bark_player.volume_db = -2.0 + preload("res://scripts/level/vo282/vo282.gd").of(stream)   # vo282
	bark_player.pitch_scale = rng.randf_range(0.96, 1.05)
	bark_player.global_position = p.pos + Vector3(0, 1.5, 0)
	bark_player.play()
	# subtitles for the full lines (not the screams), when they're close enough to hear the words
	if not id.ends_with("_6") and preload("res://scripts/level/a11y500/a11y500.gd").heard(bark_player, p.pos.distance_to(Game.player.global_position if Game.player else p.pos), -2.0):   # a11y500: was < 12 m
		var who: String = id.split("_")[1]
		Snd.line_started.emit(id, WHO.get(who, "citizen"), line_text(id))
	if p.state == "react" or p.state == "queue": _play(p, "shout" if rng.randf() < 0.5 else "wave")

# ------------------------------------------------------------------ debug
func _dump_map(path: String) -> void:
	var r := Rect2()
	for ly in layers: r = ly.rect if r.size == Vector2.ZERO else r.merge(ly.rect)
	var s := 4
	var img := Image.create(int(r.size.x) * s, int(r.size.y) * s, false, Image.FORMAT_RGB8)
	img.fill(Color(0.1, 0.1, 0.14))
	var cols := [Color(0.85, 0.85, 0.8), Color(0.5, 0.8, 1.0), Color(0.6, 1.0, 0.6), Color(1.0, 0.8, 0.5), Color(1.0, 0.6, 0.9), Color(0.8, 0.7, 1.0)]
	for li in layers.size():
		var ly: Dictionary = layers[li]
		for i in ly.w * ly.h:
			if ly.walk[i] == 0: continue
			var x: int = int((ly.rect.position.x - r.position.x) / CELL) + i % int(ly.w)
			var z: int = int((ly.rect.position.y - r.position.y) / CELL) + i / int(ly.w)
			var c: Color = cols[li % cols.size()] * (1.0 if ly.walk[i] == 1 else 0.6)
			img.fill_rect(Rect2i(x * s, z * s, s, s), c)
	for z in zones:
		var zr: Rect2 = z.rect
		_rect_outline(img, Rect2i(int((zr.position.x - r.position.x) * s), int((zr.position.y - r.position.y) * s), int(zr.size.x * s), int(zr.size.y * s)), Color(1, 0.3, 0.2))
	for q in queue_slots:
		img.fill_rect(Rect2i(int((q.x - r.position.x) * s) - 2, int((q.z - r.position.y) * s) - 2, 4, 4), Color(1, 0, 1))
	for p in people:
		img.fill_rect(Rect2i(int((p.pos.x - r.position.x) * s) - 1, int((p.pos.z - r.position.y) * s) - 1, 3, 3), Color(1, 0.1, 0.1))
	# grid lines every 10 m, labelled by position in the console
	for gx in range(int(ceil(r.position.x / 10.0)) * 10, int(r.end.x), 10):
		for zz in range(0, img.get_height(), 3): img.set_pixel(int((gx - r.position.x) * s), zz, Color(0.3, 0.3, 0.4) if gx != 0 else Color(0.9, 0.2, 0.2))
	for gz in range(int(ceil(r.position.y / 10.0)) * 10, int(r.end.y), 10):
		for xx in range(0, img.get_width(), 3): img.set_pixel(xx, int((gz - r.position.y) * s), Color(0.3, 0.3, 0.4) if gz != 0 else Color(0.9, 0.2, 0.2))
	img.save_png(path)
	print("[panic] map ", path, " origin ", r.position, " size ", r.size, " px/m ", s, " people ", people.size())
	get_tree().quit()

func _rect_outline(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, 1), c)
	img.fill_rect(Rect2i(r.position.x, r.end.y - 1, r.size.x, 1), c)
	img.fill_rect(Rect2i(r.position.x, r.position.y, 1, r.size.y), c)
	img.fill_rect(Rect2i(r.end.x - 1, r.position.y, 1, r.size.y), c)
