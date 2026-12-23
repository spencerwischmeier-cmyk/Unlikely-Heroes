extends Node
## sharp182 (look audit #12 and #14; `--no-sharp182` = off, `--sharp182-log` prints what it changed):
##  - CONTAINERS: every cargo container skinned from models/docks/container.glb (DocksDressing.skin_box: the yard,
##    the docks, the depot, the sky berth) gets a clean low-poly container mesh (container_mesh.gd: real corrugation,
##    frame rails, posts and castings, same bounds and mesh space as the Meshy model) painted by container_crisp.gdshader.
##    The Meshy atlas is 512 px for the whole box, so the door ends smeared, and the model's triangulation drew diagonal
##    creases down the long sides. The shader paints each face from the container's own scaled box space (the same
##    detail size on every face, i.e. re-tiled per face) and keeps the colour each container was given. Found by the
##    tinted material DocksDressing gave it. Not on the phone tier (the phone keeps the Meshy model).
##  - CATWALK DECKS: the Crane Yard's gate deck and Container Row concrete (ground.gd CONCRETE on yard_gate/yard_row)
##    went near-black navy with a purple haze on the shadow side (the sky ambient on grey), so the hazard stripes
##    lost their contrast. Those floors get their own copy of the concrete (deck_fill.gdshader: ground.gdshader plus a
##    light() that gives back a warm share of the sun only where it is shadowed) and a slightly warmer tint. The conveyor belt into the Row (yard_life.belt_material)
##    gets a lighter slat colour and the same warm lift, and the yard's hazard bands a little warm lift so the yellow
##    still reads in shade. The arena floor is not touched (its own pass).

const Device := preload("res://scripts/device.gd")
const DocksDressing := preload("res://scripts/level/docks_dressing.gd")
const Ground := preload("res://scripts/level/ground/ground.gd")
const K := preload("res://scripts/level/yard/yard_kit.gd")
const SHADER := "res://scripts/level/sharp182/container_crisp.gdshader"
const CMesh := preload("res://scripts/level/sharp182/container_mesh.gd")
## the deck copies (see the header): fill = share of the sun given back (warm) where it is shadowed; belt/hazard lifts are emission
const DECK_TINT := Color(1.05, 1.0, 0.9)
const DECK_FILL := 0.13
const DECK_SHADER := "res://scripts/level/sharp182/deck_fill.gdshader"
const BELT_LIFT := 0.3
const HAZARD_LIFT := 0.12
const DECK_ISLANDS := ["yard_gate", "yard_row"]

const S504 := preload("res://scripts/level/spike504/spike504.gd")   # spike504: the second sweep is spread over frames (--no-spike504)
var log_on := false
var swapped := 0
var decks := 0
var _cmap := {}      # old container material -> ShaderMaterial

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-sharp182")

func _ready() -> void:
	log_on = OS.get_cmdline_user_args().has("--sharp182-log")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sharp182-probe="):
			var xz := a.substr(17).split(",")
			get_tree().create_timer(8.0).timeout.connect(_probe.bind(float(xz[0]), float(xz[1])))
	get_tree().create_timer(0.5).timeout.connect(_decks)
	# the floors are reskinned while the level is entering the tree: look for them a moment later
	# containers are skinned during the build and by a few late files: sweep after they have all run
	get_tree().create_timer(1.0).timeout.connect(_containers)
	get_tree().create_timer(6.0).timeout.connect(_containers.bind(true))

## ShaderMaterial for one tinted container material (cached per source material)
static var _cache := {}
static func crisp(src: StandardMaterial3D) -> ShaderMaterial:
	if _cache.has(src): return _cache[src]
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/rust585/rust585.gd").patch(load(SHADER))   # ragged rust (PC)
	m.set_shader_parameter("tint", src.albedo_color)
	m.set_shader_parameter("belly", 1.0 if preload("res://scripts/level/g874/g874.gd").ON else 0.0)
	_cache[src] = m
	return m

func _containers(late := false) -> void:
	if Device.phone(): return
	for k in DocksDressing._tinted:
		if not String(k).begins_with("container|"): continue
		var s = DocksDressing._tinted[k]
		if s is StandardMaterial3D and not _cmap.has(s): _cmap[s] = crisp(s)
	if _cmap.is_empty(): return
	var n0 := swapped
	var all: Array
	if S504.ON and (late or preload("res://scripts/level/first506/first506.gd").ON):       # spike504: find the skins over a few frames, swap them all in one
		all = await _hits()
		if not is_inside_tree(): return
	else: all = get_parent().find_children("*", "GeometryInstance3D", true, false)
	for node in all:
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.material_override and _cmap.has(mi.material_override):
				mi.material_override = _cmap[mi.material_override]; swapped += 1
			if mi.mesh == null or mi.mesh == CMesh.get_mesh(): continue
			for i in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(i)
				if m and _cmap.has(m):
					mi.mesh = CMesh.get_mesh(); mi.set_surface_override_material(0, preload("res://scripts/level/g812/g812.gd").paint(mi, _cmap[m])); swapped += 1
					break
		elif node is MultiMeshInstance3D:
			var mmi := node as MultiMeshInstance3D
			if mmi.material_override and _cmap.has(mmi.material_override):
				mmi.material_override = _cmap[mmi.material_override]; swapped += 1
	if log_on: print("[sharp182] containers: %d tints, %d surfaces swapped this sweep (%d total)" % [_cmap.size(), swapped - n0, swapped])

## spike504: the pieces the sweep below would swap
func _hits() -> Array:
	var got = await S504.search(self, get_parent(), ["GeometryInstance3D"])
	if got == null: return []
	var hits: Array = []
	var t0 := Time.get_ticks_usec()
	for node in got[0]:
		if S504.due(t0):
			if not await S504.F.frame(self): return []
			t0 = Time.get_ticks_usec()
		if is_instance_valid(node) and _hit(node): hits.append(node)
	if S504.CHECK: S504.same(self, "hits", hits, get_parent().find_children("*", "GeometryInstance3D", true, false).filter(_hit))
	return hits.filter(func(n): return is_instance_valid(n))

func _hit(node: Node) -> bool:
	if not (node is MeshInstance3D or node is MultiMeshInstance3D): return false
	if node.material_override and _cmap.has(node.material_override): return true
	if node is MeshInstance3D and node.mesh != null:
		for i in node.get_surface_override_material_count():
			var m: Material = node.get_surface_override_material(i)
			if m and _cmap.has(m): return true
	return false

func _decks() -> void:
	var L := get_parent()
	# the yard gate and Row concrete
	var g: Node = L.get_node_or_null("Ground")
	if g == null:
		for c in get_tree().root.find_children("Ground*", "", true, false):
			if c.get("floors") is Array and c.get("mats") is Dictionary: g = c; break
	if g != null:
		var src: ShaderMaterial = g.mats.get(Ground.CONCRETE)
		if src:
			var dm := ShaderMaterial.new(); dm.shader = load(DECK_SHADER)   # ground.gdshader's uniforms, plus the shadow fill
			for u in src.shader.get_shader_uniform_list(): dm.set_shader_parameter(u.name, src.get_shader_parameter(u.name))
			dm.set_shader_parameter("tint", DECK_TINT)
			dm.set_shader_parameter("fill", DECK_FILL)
			for f in g.floors:
				if f.style != Ground.CONCRETE or not is_instance_valid(f.node): continue
				var c: Vector3 = (f.node as Node3D).global_position
				if f.rect is Rect2 and (f.rect as Rect2).get_area() > 0.0:
					var rc: Vector2 = (f.rect as Rect2).get_center(); c = Vector3(rc.x, c.y, rc.y)
				var isl: String = String(g.island_at(Vector3(c.x, float(f.top), c.z))[0])
				if not (isl in DECK_ISLANDS): continue
				(f.node as GeometryInstance3D).material_override = dm; decks += 1
				if log_on: print("[sharp182] deck %s on %s" % [f.node.name, isl])
	# the conveyor belt into the Row
	var life: Node = L.find_child("YardLife", true, false)
	if life and life.get("belt_mat") is StandardMaterial3D:
		var b: StandardMaterial3D = life.belt_mat
		b.albedo_color = Color(1.55, 1.5, 1.42)   # the slats were 0.13 grey: lift them to a worn rubber, chevrons clip to bright
		b.emission_enabled = true; b.emission = Color(1, 0.92, 0.8); b.emission_energy_multiplier = BELT_LIFT
		b.emission_texture = b.albedo_texture; b.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	# hazard bands (the yard's shared copy)
	var hz := K.mat("hazard") as StandardMaterial3D
	if hz and not hz.emission_enabled:
		hz.emission_enabled = true; hz.emission = Color(1, 0.9, 0.75); hz.emission_energy_multiplier = HAZARD_LIFT
		hz.emission_texture = hz.albedo_texture
		hz.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if log_on: print("[sharp182] decks: %d concrete floors on %s, belt %s" % [decks, DECK_ISLANDS, life != null and life.get("belt_mat") != null])

## dev: `--sharp182-probe=x,z` prints every mesh whose box covers that world point near the floor, with its material
func _probe(x: float, z: float) -> void:
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var ab: AABB = gi.global_transform * gi.get_aabb()
		if ab.position.x <= x and ab.end.x >= x and ab.position.z <= z and ab.end.z >= z and ab.end.y > -1.5 and ab.position.y < 1.5:
			var m: Material = gi.material_override
			if m == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh: m = (gi as MeshInstance3D).get_active_material(0)
			print("[sharp182] probe %s %s aabb %s mat %s %s" % [gi.get_path(), gi.get_class(), ab, m, (m as StandardMaterial3D).albedo_color if m is StandardMaterial3D else ""])
