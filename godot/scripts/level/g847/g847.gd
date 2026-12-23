extends RefCounted
## g847 (`--no-g847` = as before; PC only): what Vesk picks up and breaks, up close.
##   badge   the brass sprocket on every loot crate lay flat and stuck out of the crate like a shelf: pick505 turned its own cog
##           upright, then cele533 swapped in one that is built lying down. It stands on the face again
##   round   the rings of the sprockets, washers and nuts were shaded facet by facet; now they turn smoothly
##   nut     its top was a fan of odd dark triangles between the round washer face and the six corners; now one flat face
##   pieces  a broken loot crate left only a few teal or orange shards. Now lengths of its dark frame and its brass corners fly out too,
##           bounce and shrink away like a bot's scrap (scrap_burst.gd does the flying)
## Looks only: no sizes, places, colours, reach or values.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g847") and Device.tier() == "pc"

## `ring` = the badge on the face looking along `side` (+-Z) of a crate `size` high
static func badge(ring: MeshInstance3D, size: float, side: float) -> void:
	if not ON or not preload("res://scripts/level/cele533/cele533.gd").ON: return
	ring.rotation.x = side * PI / 2.0; ring.scale = Vector3.ONE
	ring.position.z = side * size * 0.505      # its back on the panel, which lies 4 cm behind the frame

static var _made := {}

static func _box(key: String, size: Vector3, bevel: float) -> Mesh:
	if not _made.has(key):
		const J535 := preload("res://scripts/level/jib535/jib535.gd")
		var st := J535._tool(); J535._box(st, size, Vector3.ZERO, bevel); _made[key] = st.commit()
	return _made[key]

## the crate at `crate` (its middle, `size` high) comes apart: four lengths of its frame and three corners, from where they sat
static func pieces(crate: Node3D, model: Node3D, size: float) -> void:
	if not ON or model == null or not crate.is_inside_tree(): return
	var steel: Material = null; var brass: Material = null
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh.get_surface_count() < 5: continue      # paint, frame, corners, stripes, lamp (the names are gone by now)
		steel = mi.mesh.surface_get_material(1); brass = mi.mesh.surface_get_material(2)
	if steel == null or brass == null: return
	var parts := []; var home := crate.get_parent()
	var put := func(mesh: Mesh, mat: Material, at: Vector3, turn: Vector3) -> void:
		var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = mat
		n.set_meta(&"g847", mesh.get_aabb().size * 0.5)
		home.add_child(n)
		n.global_transform = crate.global_transform * Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * size), at * size)
		parts.append(n)
	var bar := _box("bar", Vector3(0.42, 0.09, 0.09), 0.015); var corner := _box("corner", Vector3.ONE * 0.13, 0.02)
	put.call(bar, steel, Vector3(0, 0.95, 0.45), Vector3.ZERO); put.call(bar, steel, Vector3(0.45, 0.95, 0), Vector3(0, PI / 2, 0))
	put.call(bar, steel, Vector3(-0.45, 0.5, 0.45), Vector3(0, 0, PI / 2)); put.call(bar, steel, Vector3(0.45, 0.5, -0.45), Vector3(0, 0, PI / 2))
	for at in [Vector3(-0.45, 0.95, 0.45), Vector3(0.45, 0.95, 0.45), Vector3(0.45, 0.95, -0.45)]: put.call(corner, brass, at, Vector3.ZERO)
	preload("res://scripts/chars/scrap_burst.gd").burst(home, crate.global_position + Vector3(0, size * 0.5, 0), size * 0.4, [], 0, parts)

## how far the middle of a thrown piece is above its lowest point as it lies now (4 cm for anything that isn't one of ours, as before)
static func low(n: Node3D) -> float:
	if not n.has_meta(&"g847"): return 0.04
	var half: Vector3 = n.get_meta(&"g847"); var b := n.global_basis
	return absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z

## a piece that has stopped bouncing tips over onto its nearest long side
static func settle(n: Node3D, dt: float) -> void:
	if not n.has_meta(&"g847"): return
	var b := n.global_basis.orthonormalized()
	var side := b.y if absf(b.y.y) >= absf(b.z.y) else b.z
	if side.y < 0.0: side = -side
	var angle := side.angle_to(Vector3.UP)
	if angle < 0.01: return
	n.global_rotate(side.cross(Vector3.UP).normalized(), minf(angle, 9.0 * dt))
