extends Node
## ping273 dev stills (`--ping273-shots=<prefix>` with `--ping273-spots="a b ..."`, then quits). Spots:
##   cam:<name>:x,y,z:lx,ly,lz     a free camera (the vault window, etc.)
##   trail:<find id>:<zone id>:<before|after>[:top]   Vesk on the route 30 m (path) from the find that Vesk would be led to from that
##                                 zone, a Ping trail laid (before = the old straight line, after = the route), the camera behind him
##                                 (or, with top, above the middle of the trail looking down)
## Writes <prefix>_<n>_<name>.png, prints the numbers, quits.
var prefix := ""
var spots: Array = []
var _i := -1
var _f := 0
var _cam: Camera3D
var _info := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ping273-shots="): prefix = a.substr(16)
		elif a.begins_with("--ping273-spots="): spots = a.substr(16).split(" ")

func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _process(_dt: float) -> void:
	if prefix == "" or Game.player == null or Game.level == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _i >= 0 and _f > 3:
		var dp = Game.main.get_node_or_null("DodgerPing")
		if dp != null and dp.trail_n > 0: dp.trail_t = 4.0      # hold the dots grown, not fading (the frames are slow here)
	if _f > 40:
		_i += 1; _f = 0
		if _i >= spots.size(): get_tree().quit(); return
		_setup(String(spots[_i]).split(":"))
		return
	if _f == 34 and _i >= 0:
		await RenderingServer.frame_post_draw
		var nm := String(spots[_i]).split(":")[1]
		get_viewport().get_texture().get_image().save_png("%s_%d_%s.png" % [prefix, _i + 1, nm])
		print("[ping273-shots] ", nm, " ", _info)

func _setup(sp: PackedStringArray) -> void:
	var P = load("res://scripts/level/ping273/ping273.gd")
	var pl: Node3D = Game.player
	if _cam == null:
		_cam = Camera3D.new(); Game.level.add_child(_cam)
	_cam.fov = 62.0; _cam.current = true
	_info = ""
	if sp[0] == "cam":
		_cam.global_position = _v(sp[2]); _cam.look_at(_v(sp[3]))
		return
	var g: Node = P.inst
	if g == null: return
	if not g.ready_: g.bake_now()
	for ri in Game.level.rails.size(): Game.level.set_rail_locked(ri, false)
	var to := Vector3.ZERO
	for s in Game.level.pickup_spots: if s.id == sp[1]: to = s.pos
	var zs := Vector3.ZERO
	for z in Game.level.zones:
		if String(z.id) == sp[2]:
			var c: Vector2 = z.rect.get_center(); zs = Vector3(c.x, float(z.get("y", 0.0)) + 0.1, c.y)
	var a: int = g.node_near(zs, 6, 3.0, 3.0); var b: int = g.node_near(to, 2, 2.0, 3.0)
	if b < 0: b = g._rail_goal(to)
	if b < 0: b = g.node_near(to, 6, 10.0, 3.0)
	var path: PackedInt32Array = g.find_path(a, b)
	# the node 30 m of path before the end (or the start)
	var acc := 0.0; var k := path.size() - 1
	while k > 0 and acc < 30.0:
		acc += g._pos(path[k]).distance_to(g._pos(path[k - 1])); k -= 1
	var from: Vector3 = g._pos(path[k])
	pl.global_position = from + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO
	var dp = Game.main.get_node_or_null("DodgerPing")
	var route = P.dots(from, to, 10, 2.2, 2.4, true) if sp[3] == "after" else null
	if dp != null: dp.call("_lay_trail", from, to, route)
	var look: Vector3 = (route[mini(5, route.size() - 1)] if route != null and route.size() > 0 else from + Vector3(to.x - from.x, 0, to.z - from.z).normalized() * 12.0)
	var dir := Vector3(look.x - from.x, 0, look.z - from.z).normalized()
	var o := from + Vector3(0, 2.0, 0)
	var want := from - dir * 6.0 + Vector3(0, 5.5, 0)
	var aim := look + Vector3(0, -0.5, 0)
	if sp.size() > 4 and sp[4] == "top":
		var mid: Vector3 = look if (route == null or route.is_empty()) else (route[route.size() / 2] as Vector3)
		o = mid + Vector3(0, 1.0, 0)
		want = mid + Vector3(0, 15.0, 0) - dir * 7.0
		aim = mid
	var q := PhysicsRayQueryParameters3D.create(o, want, 1)
	var hit := Game.level.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty(): want = o + (want - o) * maxf(0.15, ((hit.position as Vector3).distance_to(o) - 0.5) / o.distance_to(want))
	_cam.global_position = want
	_cam.look_at(aim)
	_info = "from %s to %s path %d nodes dots %d" % [from.snapped(Vector3(0.1, 0.1, 0.1)), to, path.size(), route.size() if route != null else -1]
