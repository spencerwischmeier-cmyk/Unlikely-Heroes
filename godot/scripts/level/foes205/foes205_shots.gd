extends Node
## foes205 dev stills (`--foes205-shots=<prefix>`): with xvfb and gl_compatibility, in a fight without the autoplayer:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility \
##     --resolution 1920x1080 --fixed-fps 30 --path . -- --no-title --no-cutscenes --enemy-test=zone --story-from=plaza \
##     --foes205-shots=/tmp/f205
## Holds a live bot straight ahead of the camera at 6, 20 and 40 m, lands a real blaster hit (combat._hit) or a kill on it
## and saves the frame of the hit and the next one: <prefix>_<name>_a.png / _b.png. Far shots are taken with foes205 off
## and on, so the two can be compared. Quits when done. Dev only.
var prefix := ""
var shots := [["near6_hit", 6.0, false, true], ["d20_hit_off", 20.0, false, false], ["d20_hit", 20.0, false, true],
	["d40_hit_off", 40.0, false, false], ["d40_hit", 40.0, false, true],
	["d20_kill_off", 20.0, true, false], ["d20_kill", 20.0, true, true], ["d40_kill", 40.0, true, true]]
var i := 0
var f := 0
var bot: Node3D
var fired := -1

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes205-shots="): prefix = a.get_slice("=", 1)
	process_priority = 3000
	process_physics_priority = 3000

func _pick() -> Node3D:
	var best: Node3D = null
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") or not b.has_method("kind") or b.is_in_group("boss"): continue
		if not String(b.kind()) in ["roller", "hornet", "crew_roller"]: continue
		if best == null or String(b.kind()) == "roller": best = b
	return best

var cam: Camera3D

## A camera of our own, 1 m over Vesk's head, looking down the longest clear lane (needs 45 m of open floor).
func _setup() -> bool:
	var pl: Node3D = Game.get("player")
	var gc := get_viewport().get_camera_3d()
	if pl == null or gc == null: return false
	var ss := get_viewport().world_3d.direct_space_state
	var base := pl.global_position
	var best := -1.0; var bo := Vector3.ZERO; var by := 0.0
	for r: float in [0.0, 8.0, 16.0]:
		for ka in (1 if r == 0.0 else 8):
			var o := base + Vector3(cos(ka * TAU / 8.0), 0, sin(ka * TAU / 8.0)) * r
			var og := ss.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, 6, 0), o + Vector3(0, -6, 0), 1))
			if og.is_empty() or absf(og.position.y - base.y) > 1.0: continue
			o = og.position + Vector3(0, 3.2, 0)
			for k in 48:
				var y := k * TAU / 48.0
				var d := Vector3(sin(y), 0, cos(y)); var rt := Vector3(cos(y), 0, -sin(y))
				var ok := 0
				for m: float in [6.0, 20.0, 40.0]:
					var p: Vector3 = o + d * m - rt * m * 0.13
					p.y = base.y
					var g := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 4, 0), p + Vector3(0, -4, 0), 1))
					if g.is_empty() or absf(g.position.y - base.y) > 0.8: continue
					var los := ss.intersect_ray(PhysicsRayQueryParameters3D.create(o, g.position + Vector3(0, 0.6, 0), 1))
					if los.is_empty(): ok += 1
				if ok > best: best = ok; bo = o; by = y
	cam = Camera3D.new(); cam.fov = gc.fov; add_child(cam)
	var dir := Vector3(sin(by), 0, cos(by))
	cam.global_position = bo
	cam.look_at(bo + dir * 30.0 + Vector3(0, -3.2, 0), Vector3.UP)
	cam.current = true
	print("[foes205-shots] camera at %s yaw %.0f, %d of 3 spots clear" % [bo, rad_to_deg(by), best])
	return true

func _place() -> void:
	if cam == null or bot == null or not is_instance_valid(bot): return
	var fwd := -cam.global_transform.basis.z; fwd.y = 0; fwd = fwd.normalized()
	var rt := cam.global_transform.basis.x; rt.y = 0; rt = rt.normalized()
	var p := cam.global_position + fwd * float(shots[i][1]) + rt * float(shots[i][1]) * 0.13   # ~7 deg right: clear of the crosshair
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, cam.global_position.y - 1.2, p.z), Vector3(p.x, cam.global_position.y - 8.0, p.z)); q.collision_mask = 1
	q.exclude = [bot.get_rid()] if bot is CollisionObject3D else []
	var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
	if not h.is_empty(): p.y = h.position.y + (1.2 if String(bot.kind()) == "hornet" else 0.05)
	bot.global_position = p
	if bot.get("velocity") != null: bot.set("velocity", Vector3.ZERO)

func _physics_process(_dt: float) -> void:
	if bot and fired < 0: _place()

func _process(_dt: float) -> void:
	if prefix == "" or i >= shots.size(): return
	f += 1
	if Game.combat: Game.combat.hull = maxi(Game.combat.hull, 6)
	if f < 90: return
	if cam == null and not _setup(): return
	if not cam.current: cam.current = true
	var F := get_parent().get_node_or_null("Foes205")
	if bot == null or not is_instance_valid(bot) or bot.get("dead"):
		bot = _pick(); fired = -1
		if bot == null: return
		f = 90
	if F: F.set("enabled", bool(shots[i][3]))
	if f == 90 + 40 and fired < 0:
		var c: Vector3 = bot.center()
		var dir := (c - cam.global_position).normalized()
		var dmg: float = 99.0 if shots[i][2] else 0.2
		if not shots[i][2]: bot.set("hp", maxf(float(bot.get("hp")), 2.0))
		if bot.get("armor") != null: bot.set("armor", 0.0)
		Game.combat._hit(bot, dmg, c - dir * 0.4, dir, "blaster")
		fired = f
		await RenderingServer.frame_post_draw
		_save("a")
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		await RenderingServer.frame_post_draw
		_save("b")
		print("[foes205-shots] %s done (%.1f m)" % [shots[i][0], cam.global_position.distance_to(c)])
		i += 1; f = 90; fired = -1
		if shots[i - 1][2]: bot = null
		if i >= shots.size(): get_tree().quit()

func _save(tag: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s_%s.png" % [prefix, shots[i][0], tag])
