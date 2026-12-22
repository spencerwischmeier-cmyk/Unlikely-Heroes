extends Node
## edge97: the Junkyard Lookout lift (z 165..176) and its north mouth, final coordinates. See zz_edge97.gd.
##  - Both long sides of the lift get a railing in the rail kit's look (white bar, cyan glow line, posts), riding on
##    the lift, and an invisible Vesk-only guard (rails31's ZONE_LAYER, 3.2 m tall) that follows it: the beta monkey
##    kept stepping or dashing off the lift's sides (about half of the falls at the Lookout's north end).
##  - The rope gate across the north mouth (fix87) is only 1.1 m high, so a jump carried Vesk over it while the lift
##    was away. It gets a tall Vesk-only twin (up to 9 m) across the mouth that is off while the lift is docked
##    (its south end within 2.2 m of the slab), so walking on and off the lift works as before.
const G553 := preload("res://scripts/level/guard553/guard553.gd")
const ZONE_LAYER := 1 << 10
var L: Node
var lift: Node3D
var guard: AnimatableBody3D
var gate_shape: CollisionShape3D
var _t := 0.0

func _process(dt: float) -> void:
	var g := get_node_or_null("/root/Game")
	if g == null or not is_instance_valid(g.player): return
	if lift == null:
		_t += dt
		if _t < 0.5: return
		_t = 0.0
		for m in L.movers: if m.id == "junk_lookout": lift = m.body
		if lift == null: return
		_build()
	if is_instance_valid(guard):
		guard.global_position = lift.global_position
	var docked: bool = lift.global_position.z + 2.25 > 173.8
	if gate_shape != null and gate_shape.disabled != docked: gate_shape.set_deferred("disabled", docked)

func _build() -> void:
	var size := Vector3(4.5, 0.6, 4.5)
	for sh in lift.get_children():
		if sh is CollisionShape3D and sh.shape is BoxShape3D: size = sh.shape.size
	var top := size.y * 0.5
	guard = AnimatableBody3D.new(); guard.sync_to_physics = true
	guard.collision_layer = ZONE_LAYER; guard.collision_mask = 0
	guard.set_meta("edge97_tall", true)
	L.add_child(guard); guard.global_position = lift.global_position
	var posts := CylinderMesh.new(); posts.top_radius = 0.05; posts.bottom_radius = 0.06; posts.height = 1.0; posts.radial_segments = 8; posts.rings = 1
	for sd in [-1.0, 1.0]:
		var x: float = sd * (size.x * 0.5 - 0.1)
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.25, 3.2, size.z)
		cs.shape = bx; cs.position = Vector3(x, top + 1.6, 0); guard.add_child(cs)
		var bar := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.1, 0.1, size.z)
		bar.mesh = bm; bar.material_override = L.mat_white; bar.position = Vector3(x, top + 1.0, 0); lift.add_child(bar); G553.bar(bar, false)
		var gl := MeshInstance3D.new(); var gm := BoxMesh.new(); gm.size = Vector3(0.04, 0.04, size.z)
		gl.mesh = gm; gl.material_override = L.glow_cyan; gl.position = Vector3(x, top + 0.88, 0); lift.add_child(gl); G553.bar(gl, false, true)
		for k in 3:
			var pm := MeshInstance3D.new(); pm.mesh = posts; pm.material_override = L.mat_white
			pm.position = Vector3(x, top + 0.5, (k - 1) * (size.z * 0.5 - 0.1)); lift.add_child(pm); G553.post(pm)
	# the tall twin of the north mouth rope gate (z 176.15, x -2.9..2.9; the fence guards beside it are 3 m)
	var sb := StaticBody3D.new(); sb.collision_layer = ZONE_LAYER; sb.collision_mask = 0
	gate_shape = CollisionShape3D.new(); var gb := BoxShape3D.new(); gb.size = Vector3(5.8, 9.0, 0.25)
	gate_shape.shape = gb; sb.add_child(gate_shape); L.add_child(sb); sb.global_position = Vector3(0, 4.5, 176.15)
