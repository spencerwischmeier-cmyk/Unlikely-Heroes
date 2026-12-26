extends RefCounted
## g1164: the Docks, Sky Berth and Lantern Loft up close, third look after g935 and g1033. PC only; each part has its own switch,
## `--no-g1164` = all off.
##  hung    `--no-g1164-hung`: react73 hangs awnings and bells on any upright solid. Two awnings hung on the round masts of the dock
##          turbines (one with a lamp post through its cloth). Two bells hung in the open air: they were hung on the first turbine's
##          solid box, which is much wider than its mast. Nothing hangs on a turbine now.
##  vend    `--no-g1164-vend`: the forklift by the dock crane was parked with two thirds of it inside a container, and a vending machine
##          stood with its back in its load, which it had taken for a wall. The forklift stands along the container now, and the
##          machine looks for a real wall.
##  cone    `--no-g1164-cone`: knocked-over traffic cones lay level, on the edge of their foot alone, with the tip 25 cm up in the air. They
##          rest on the foot and the tip.
##  foot    `--no-g1164-foot`: the yellow and black stripes on the turbines' round feet ran straight through the world, so on a round
##          thing they bent into blobs. They go round the foot now, evenly spaced.
##  rubble  `--no-g1164-rubble`: in the shade the broken concrete had the floor's own brightness and hard-edged pale patches, so the heaps
##          looked see-through. Sides are darker than tops, darker still towards the floor, and the patches are softer.
## Nothing runs per frame, no lights, no new textures.
const Device := preload("res://scripts/device.gd")
const SNAG := preload("res://scripts/level/snag320/snag320.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g1164")
static var HUNG: bool = _on("hung")
static var VEND: bool = _on("vend")
static var CONE: bool = _on("cone")
static var FOOT: bool = _on("foot")
static var RUBBLE: bool = _on("rubble")

static func _on(part: String) -> bool: return ON and not OS.get_cmdline_user_args().has("--no-g1164-" + part)

# ------------------------------------------------------------------ hung
## react73 _wall_spot(): is this wall the mast of a wind turbine?
static func mast(L: Node, wall: Object) -> bool:
	if not HUNG or not wall is Node: return false
	for t: Dictionary in L.get("turbines"):
		if is_instance_valid(t.node) and (t.node as Node).is_ancestor_of(wall): return true
	return false

# ------------------------------------------------------------------ vend
static var _met := false      # the prop being placed now met a parked machine

## react44 _place(): a prop has ten tries for a spot, one that met a forklift gets sixty
static func again(attempt: int) -> bool:
	if attempt == 0: _met = false
	return attempt < 10 or _met

## docks_dressing.gd build(): the parked forklift, just placed. Look64 and others look for free ground with one run of dice, and one body
## less sends most of the docks' stains and small things elsewhere (g744): its solid box is unseen where it was until the level is
## dressed, then it goes to the new place
static func fork(f: Node3D) -> void:
	if not VEND or f == null: return
	var was := f.transform; f.position = Vector3(34.0, 0, 35.5); f.rotation.y = PI; _fork = f
	for c in f.get_children():
		if c is StaticBody3D:
			var g := StaticBody3D.new(); g.name = "G1164Was"; g.collision_layer = c.collision_layer; g.collision_mask = c.collision_mask
			var s := CollisionShape3D.new(); s.shape = (c.get_child(0) as CollisionShape3D).shape; s.position = (c.get_child(0) as Node3D).position
			ghosts.clear()
			g.add_child(s); g.transform = was; f.get_parent().add_child(g); ghosts.append(g.get_rid()); (c.get_child(0) as CollisionShape3D).disabled = true; _drop(g, c.get_child(0)); break

static var _fork: Node3D

## react44 _clear(): does a prop of width w at p stand in the forklift, whose solid box isn't there yet?
static func taken(p: Vector3, w: float) -> bool:
	if _fork == null or not is_instance_valid(_fork) or not _fork.is_inside_tree(): return false
	var q := (_fork.global_position - p).abs(); return q.x < 1.55 + w * 0.5 and q.z < 0.95 + w * 0.5 and q.y < 2.0

static var ghosts: Array[RID] = []      # a vending machine may stand there

static func _drop(g: StaticBody3D, s: CollisionShape3D) -> void:
	if not g.is_inside_tree(): await g.tree_entered
	await g.get_tree().create_timer(20.0, false).timeout
	if is_instance_valid(g): ghosts.erase(g.get_rid()); g.queue_free()
	if not is_instance_valid(s): return
	s.disabled = false
	# the slots behind it and beside the vending machine are narrower than Vesk: closed as stuck497 closes such slots, which it did before
	var b := StaticBody3D.new(); b.name = "G1164Fill"; b.collision_layer = SNAG.SLOT_LAYER; b.collision_mask = 0
	for x: Array in [[Vector3(34.0, 1.15, 36.5), Vector3(2.6, 2.3, 0.6)], [Vector3(32.38, 0.94, 36.45), Vector3(0.75, 1.88, 0.7)]]:
		var c := CollisionShape3D.new(); var o := BoxShape3D.new(); o.size = x[1]; c.shape = o; c.position = x[0]; b.add_child(c)
	_fork.get_parent().add_child(b)

## react44 _wall_spot(): is this wall a parked machine?
static func parked(wall: Object) -> bool:
	if not VEND: return false
	var n := wall as Node
	while n != null:
		if String(n.name).contains("forklift") or String(n.name).contains("dock_crane"): _met = true; return true
		n = n.get_parent()
	return false

# ------------------------------------------------------------------ cone
## chaos.gd prop(): how far a cone leans over. Its foot is 0.42 wide and it is 0.73 long, so its axis dips by 0.24 rad
static func lie(name_: String, tilt: Vector2) -> Vector2:
	return Vector2(tilt.x, signf(tilt.y) * (PI * 0.5 + 0.24)) if CONE and name_ == "cone" and absf(tilt.y) > 1.0 else tilt

# ------------------------------------------------------------------ foot
const TURNS := 14.0      # pairs of stripes round the foot
static var _foot: ShaderMaterial

## look47 _turbines(): the hazard paint of a turbine's foot, from the paint it had
static func foot(old: ShaderMaterial) -> ShaderMaterial:
	if not FOOT: return old
	if _foot != null: return _foot
	var s := Shader.new(); var c := old.shader.code; var was := c
	c = c.replace("varying vec3 wn;", "varying vec3 wn;\nvarying vec3 lp1164;").replace("void vertex() {", "void vertex() {\n\tlp1164 = VERTEX;")
	c = c.replace("(h + wp.y) * 0.9", "atan(lp1164.z, lp1164.x) * %f + lp1164.y * 1.6" % (TURNS / TAU))
	# (not fwidth of the angle: it jumps once a turn)
	c = c.replace("fwidth(wp.x + wp.y + wp.z) * 0.9", "length(fwidth(lp1164)) / max(length(lp1164.xz), 0.05) * %f" % (TURNS / TAU))
	if c == was: return old
	s.code = c; _foot = old.duplicate(); _foot.shader = s; _foot.resource_name = "g1164_foot"
	return _foot
