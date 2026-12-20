extends Node
## small490 dev tools (on with either flag, also under --no-small490):
##   `--small490-who=x,z[,r]`    every collision shape within r m (2) of (x, z) at knee height: path, layer, shape, box
##   `--small490-still=ex,ey,ez,tx,ty,tz[;...]` with `--small490-out=<prefix>`: a still from each eye toward each
##                               target (needs a renderer: xvfb + gl_compatibility), then quits
var _a := OS.get_cmdline_user_args()
var _f := 0
var _stills: Array = []
var _out := "/tmp/small490"
var _cam: Camera3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in _a:
		if a.begins_with("--small490-still="):
			for s in a.substr(17).split(";"):
				var v := s.split(",")
				if v.size() >= 6: _stills.append([Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5]))])
		if a.begins_with("--small490-out="): _out = a.substr(15)

func _process(_dt: float) -> void:
	_f += 1
	if _f == 200:
		for a in _a: if a.begins_with("--small490-who="): _who(a.substr(15))
	if _stills.is_empty() or _f < 240: return
	var k := (_f - 240) / 30
	if k >= _stills.size(): get_tree().quit(); return
	if (_f - 240) % 30 == 0:
		if _cam == null:
			_cam = Camera3D.new(); _cam.fov = 60.0; Game.main.add_child(_cam)
		_cam.global_position = _stills[k][0]; _cam.look_at(_stills[k][1]); _cam.current = true
	if (_f - 240) % 30 == 20:
		await RenderingServer.frame_post_draw
		var p := "%s_%d.png" % [_out, k]
		get_viewport().get_texture().get_image().save_png(p)
		print("[small490] still ", p)

func _who(arg: String) -> void:
	var v := arg.split(",")
	var c := Vector3(float(v[0]), 0.4, float(v[1]))
	var r := float(v[2]) if v.size() > 2 else 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new(); sp.radius = r; q.shape = sp
	q.transform = Transform3D(Basis(), c + Vector3(0, float(Game.player.global_position.y) * 0.0, 0))
	q.collision_mask = 0xFFFFFFFF
	for h in Game.main.get_world_3d().direct_space_state.intersect_shape(q, 64):
		var col: Object = h.collider
		if col == null: continue
		var owner_id: int = (col as CollisionObject3D).shape_find_owner(int(h.shape))
		var cs: Node = (col as CollisionObject3D).shape_owner_get_owner(owner_id) as Node
		var s: Shape3D = (cs as CollisionShape3D).shape if cs is CollisionShape3D else null
		var xf: Transform3D = (cs as Node3D).global_transform if cs is Node3D else Transform3D()
		var desc := str(s)
		if s is BoxShape3D: desc = "box %s" % [(s as BoxShape3D).size]
		elif s is CylinderShape3D: desc = "cyl r %.2f h %.2f" % [(s as CylinderShape3D).radius, (s as CylinderShape3D).height]
		print("[small490 who] %s layer %d %s at %s yaw %.1f" % [(col as Node).get_path(), (col as CollisionObject3D).collision_layer, desc, xf.origin, rad_to_deg(xf.basis.get_euler().y)])
