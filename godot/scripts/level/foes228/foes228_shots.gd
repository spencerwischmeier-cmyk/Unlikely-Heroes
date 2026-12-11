extends Node
## foes228 dev stills (`--foes228-shots=<prefix>`), in a fight without the autoplayer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 30 \
##     --path . -- --no-title --no-cutscenes --enemy-test=zone --story-from=plaza --quality=phone --touch=0 --save=foes228 --foes228-shots=/tmp/f228
## Frames the live bots from a camera of its own: <prefix>_idle_a/_b (carrying on, 1.2 s apart), _notice (the beat),
## _fight (0.9 s later). With --no-foes228 it saves just <prefix>_before_a/_b. Quits when done. Dev only.
const F := preload("res://scripts/level/foes228/foes228.gd")
var prefix := ""
var f := 0
var cam: Camera3D
var step := 0
var spot := Vector3.INF
var want_kind := ""      # --foes228-focus=hornet frames a hornet instead
var pl: Node3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes228-shots="): prefix = a.get_slice("=", 1)
		if a.begins_with("--foes228-focus="): want_kind = a.get_slice("=", 1)
	if not F.off: F.sight_mul = 0.1
	process_priority = 3000

func _bots() -> Array:
	return get_tree().get_nodes_in_group("bots").filter(func(b): return is_instance_valid(b) and not b.get("dead") and b.has_method("kind"))

func _aim() -> void:
	var bs := _bots()
	if want_kind != "": bs = bs.filter(func(b): return String(b.kind()) == want_kind)
	if bs.is_empty() or Game.player == null: return
	if cam == null:
		cam = Camera3D.new(); cam.fov = 55.0; add_child(cam)
	var c := Vector3.ZERO
	for b in bs: c += (b as Node3D).global_position
	c /= bs.size()
	var focus: Node3D = bs[0]
	for b in bs:
		if (b as Node3D).global_position.distance_to(c) < focus.global_position.distance_to(c): focus = b
	var fc := focus.global_position + Vector3(0, 0.9, 0)
	if spot == Vector3.INF or spot.distance_to(fc) > 14.0:
		var ss := get_viewport().world_3d.direct_space_state
		var best := -1.0
		for k in 16:
			for r: float in [6.0, 8.0]:
				var p := fc + Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * r + Vector3(0, 3.0, 0)
				var los := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p, fc, 1))
				var ceil_ := ss.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3(0, 3, 0), 1))
				var near_ := 0.0
				for o in bs: near_ += 1.0 / (1.0 + p.distance_to((o as Node3D).global_position))
				var sc := (10.0 if los.is_empty() else 0.0) + (5.0 if ceil_.is_empty() else 0.0) + near_
				if sc > best: best = sc; spot = p
	cam.global_position = spot
	cam.look_at(fc + Vector3(0, 0.3, 0), Vector3.UP)
	cam.current = true

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, tag])
	print("[foes228-shots] ", tag)

func _process(_dt: float) -> void:
	if prefix == "": return
	if want_kind != "" and _bots().filter(func(b): return String(b.kind()) == want_kind).is_empty(): f = 0; return
	f += 1
	if Game.combat: Game.combat.hull = maxi(Game.combat.hull, 8)
	if _bots().is_empty(): f = 0; return
	if f > 20: _aim()
	if F.off:
		if f == 150 and step == 0: step = 1; _shot("before_a")
		if f == 190 and step == 1: step = 2; await _shot("before_b"); get_tree().quit()
		return
	if f == 150 and step == 0: step = 1; _shot("idle_a")
	if f == 186 and step == 1: step = 2; _shot("idle_b")
	if f == 210 and step == 2:
		step = 3; F.sight_mul = 1.0
	if f == 216 and step == 3: step = 4; _shot("notice")
	if f == 250 and step == 4: step = 5; await _shot("fight"); get_tree().quit()
