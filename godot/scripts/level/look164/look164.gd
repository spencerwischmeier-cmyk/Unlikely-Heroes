extends Node
## look164: crisp and clean surfaces (z-fighting). `--no-look164` turns it off. Nothing is added to the scene, nothing changes in physics.
## The audit tool (--look164-zfight, look164_zfight.gd) found faces of two different meshes lying in the same plane (same facing, overlapping)
## that flicker or shimmer from the play camera. The loose pieces among them are nudged 1 cm so one clearly sits in front:
##   - the two painted steel deck slabs that cross at the Spire gallery (the lower one drops 1 cm)
##   - the dock gate wall and its backing frame, the gate head beam (1.2 cm out), the two wall stubs on top of the pier wall (1 cm down)
##   - the signal mast's top deck (ground-shader box, 1.2 cm up over the steel frame top it shared a plane with)
##   - the small pale-blue square on the plaza's west terrace (1.2 cm up off the building top it was coplanar with)
##   - every React puddle disc and oil stain (they sat 3 mm to 1 cm off the floor and the stains/plaza plaster under them; now 1 cm higher)
## (Left alone on purpose: the gangway board 'ALL FLIGHTS BOARDING AT PIER A' is a sign; moving it covers its lettering.)
## Pieces are found by their world bounds (see TABLE), so renumbering of nodes does not matter. Runs once, 20 frames after the level is up.
const WAIT := 20
## [bounds position, bounds size, offset to move the node by]
const TABLE := [
	[Vector3(-24.5127, 10.97, -55.02757), Vector3(29.02541, 0.559992, 13.05514), Vector3(0, -0.01, 0)],
	[Vector3(119.5032, -0.300158, 18.15), Vector3(14.6163, 5.290694, 2.700001), Vector3(0, 0, -0.012)],
	[Vector3(121.5, 12.25, 15.05), Vector3(13.0, 3.200001, 0.299999), Vector3(0, 0, 0.012)],
	[Vector3(114.0, 5.2, 17.5), Vector3(0.600006, 3.8, 5.0), Vector3(0, -0.01, 0)],
	[Vector3(114.0, 5.2, 36.5), Vector3(0.600006, 3.8, 5.0), Vector3(0, -0.01, 0)],
	[Vector3(16.0, 19.2, -52.0), Vector3(8.0, 0.799999, 8.0), Vector3(0, 0.012, 0)],
	[Vector3(-19.17, 3.43, 53.83), Vector3(1.240002, 0.02, 1.239998), Vector3(0, 0.012, 0)],
]
static var X686 := not OS.get_cmdline_user_args().has("--no-x686")
var _f := 0
var moved := 0
var lifted := 0

const H241 := preload("res://scripts/level/hitch241/hitch241.gd")

func _ready() -> void:
	get_tree().node_added.connect(_added)   # puddles are built a few at a time while the level streams in

func _added(n: Node) -> void:
	if n is MeshInstance3D and n.get_parent() != null and String(n.get_parent().name).contains("React_puddle") and not n.has_meta(&"look164"):
		n.set_meta(&"look164", true); (n as MeshInstance3D).position.y += 0.01; lifted += 1

func _process(_dt: float) -> void:
	_f += 1
	if _f != WAIT: return
	set_process(false)
	var st := [get_tree().root.get_node("Main")]
	while not st.is_empty():
		if (H241.busy()) and not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return   # hitch241: the walk spread over frames
		var nv: Variant = st.pop_back()
		if not is_instance_valid(nv): continue
		var n: Node = nv
		for c in n.get_children(): st.append(c)
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		if mi.get_parent() != null and String(mi.get_parent().name).contains("React_puddle"):
			if not mi.has_meta(&"look164"): mi.set_meta(&"look164", true); mi.position.y += 0.01; lifted += 1
			continue
		if _f != WAIT: continue
		if not (mi.mesh is BoxMesh or mi.mesh is ArrayMesh): continue
		if X686 and not mi.is_inside_tree(): continue      # x686: the walk is spread over frames, so a piece may have left the level meanwhile
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		if wa.size.x > 40.0 or wa.size.y < 0.05: continue
		for t in TABLE:
			if wa.position.distance_to(t[0]) < 0.03 and wa.size.distance_to(t[1]) < 0.03:
				mi.global_position += t[2]; moved += 1
				break
	if OS.get_cmdline_user_args().has("--look164-stats"):
		print("[look164] moved ", moved, " pieces")
		get_tree().create_timer(30.0).timeout.connect(func(): print("[look164] lifted ", lifted, " puddle discs"))
