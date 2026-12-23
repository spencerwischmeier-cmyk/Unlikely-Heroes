extends RefCounted
## g967: the routes between the areas up close (PC only, `--no-g967` = as before).
##  CABLES   Two trolleys of the Crane Yard carry their moving platforms on four cables. The cables were placed in world space with
##           numbers of the yard's own space, so they hung 40 m south of their cranes: the slider's four went to and fro through the
##           checkpoint on the Freight Approach, the pallet's four through the open air beside the haul span. The pallet's are back on
##           the pallet; the slider's are gone, because a walkway with carts on it now runs where they would sweep (w_routes.gd).
##  POSTS    The Freight Gangway's sign gantry kept the thin black posts poles184 took away at the other gates.
##  BREAKS   The slabs at the viaduct's gap were plain boxes with the floor's paving on them in miniature: broken cut stone now.
##  STEEL    The yard's worn paint wore 16 cm in from every edge, so the 28 cm legs of the lift bridge's towers had none left and looked
##           like coral. A bar now wears in proportion to its width (painted_steel.gdshader `slim`, all towers and girders of the yard).
##  STRIPS   bounds395 lays a yellow strip where a drawn floor runs past the solid one, square to the way it was found. Found at 45
##           degrees, the strip lay aslant with one end in the air (viaduct's gap): it now follows the edge. Two more finish that edge.
const Device := preload("res://scripts/device.gd")
const G637 := preload("res://scripts/level/g637/g637.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g967") and Device.tier() == "pc" and not Device.lite()

const GANGWAY := AABB(Vector3(24, -1, 26), Vector3(8, 8, 8))
## poles184, fix185: the bridges whose gates carry their own signs
static func bridges(old: Array) -> Array:
	return old + [GANGWAY] if ON else old

## yard_life: from the trolley's space to the world's
static func space(life: Node3D) -> Transform3D:
	return life.global_transform if ON and life.is_inside_tree() else Transform3D.IDENTITY

static var _broken: Array = []
## w_routes: a slab at the viaduct's broken ends
static func broken(mi: MeshInstance3D) -> void:
	if ON: _broken.append(mi)

## routes_look: the slabs in the viaduct's own stone
static func dress(stone: Material) -> void:
	for e in _broken:
		if not is_instance_valid(e): continue
		var mi: MeshInstance3D = e; var box := mi.mesh as BoxMesh
		if box == null: continue
		var parts := _split(G637.rubble(BoxMesh.new()), box.size, 0.45 + 0.4 * fposmod(mi.position.x * 0.37, 1.0))
		mi.mesh = parts[0]      # the paving stays the floor pass's
		var side := MeshInstance3D.new(); side.name = "Broken967"; side.mesh = parts[1]; side.material_override = stone; mi.add_child(side)
	_broken.clear()

## the block's top, and the rest, which tells g637_stone.gdshader its place in the block (worn edges) and its shade
static func _split(m: Mesh, size: Vector3, shade: float) -> Array:
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var top := SurfaceTool.new(); top.begin(Mesh.PRIMITIVE_TRIANGLES); top.set_smooth_group(-1)
	var rest := SurfaceTool.new(); rest.begin(Mesh.PRIMITIVE_TRIANGLES); rest.set_smooth_group(-1)
	var half := Color(sqrt(size.x / 36.0), sqrt(size.y / 36.0), sqrt(size.z / 36.0))
	for i in range(0, v.size(), 3):
		var up := v[i].y > 0.3 and v[i + 1].y > 0.3 and v[i + 2].y > 0.3 and absf((v[i + 1] - v[i]).cross(v[i + 2] - v[i]).normalized().y) > 0.6
		for k in 3:
			var p := v[i + k]
			if up: top.add_vertex(p * size); continue
			rest.set_uv(Vector2(p.x, p.y) * 2.0); rest.set_uv2(Vector2(p.z * 2.0, shade)); rest.set_color(half); rest.add_vertex(p * size)
	top.generate_normals(); rest.generate_normals()
	return [top.commit(), rest.commit()]

## bounds395: the way out of the edge at `rim`: straight where one of the diagonal's two halves alone still finds floor
static func square(ss: PhysicsDirectSpaceState3D, rim: Vector3, d: Vector3, y: float) -> Vector3:
	if not ON or absf(d.x) < 0.1 or absf(d.z) < 0.1: return d
	var far_x := _floor(ss, rim + Vector3(d.x * 0.3, 0, 0), y); var far_z := _floor(ss, rim + Vector3(0, 0, d.z * 0.3), y)
	if far_x == far_z: return d       # a corner, or an edge that really is aslant
	return Vector3(0, 0, signf(d.z)) if far_x else Vector3(signf(d.x), 0, 0)

static func _floor(ss: PhysicsDirectSpaceState3D, p: Vector3, y: float) -> bool:
	var hit := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 0.6, p.z), Vector3(p.x, y - 0.8, p.z), 1))
	return not hit.is_empty() and absf((hit.position as Vector3).y - y) <= 0.3

static func rims() -> Array:
	return [[[-3.0, 0.0, 65.0], [0.0, 0, 1.0]], [[-3.0, 0.0, 74.0], [0.0, 0, -1.0]]] if ON else []
