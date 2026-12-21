extends Node
## keep494 stills (dev, `--keep494-shots=<dir>`, under a real renderer; `--keep494-only=a,b`): the main effects, before
## (`--no-keep494`) and after. For a level effect, Vesk is stood at the debug spot nearest the emitter (so the
## wake-on-approach ones run), then a camera of this tool's own frames the emitter from VIEW_D m. For FX's bursts, a
## still camera on the Dock Plaza and each burst fired 4 m in front of it, shot at frames 4 and 14 of the burst.
const VIEW_D := 7.0
var dir := ""
var only: PackedStringArray = []
## name, node-name pattern (or "@fx:<kind>" / "@vesk:<spot>"), camera height above the target, look height
var VIEWS := [
	["docks_haze", "@vesk:docks", 2.2, 1.2],
	["arena", "@vesk:arena", 2.4, 1.4],
	["gardens", "@vesk:gardens", 2.2, 1.4],
	["drum_fire", "Chaos_junk_drum_fire", 2.5, 1.8],
	["plume", "near_plume", 3.0, 2.5],
	["steam", "near_steam", 2.0, 1.5],
	["mist", "near_mist", 2.0, 1.2],
	["press_dust", "near_press_dust", 1.5, 0.8],
	["press_sparks", "near_press_sparks", 1.5, 0.8],
	["calm_smoke", "calm_smoke", 3.0, 2.5],
	["glint", "Glint", 1.2, 0.4],
	["fx_dust", "@fx:dust", 1.2, 0.3],
	["fx_puff", "@fx:puff", 1.2, 0.5],
	["fx_sparks", "@fx:sparks", 1.2, 0.5],
	["fx_hit_sparks", "@fx:hit_sparks", 1.2, 0.5],
	["fx_explosion", "@fx:explosion", 2.0, 1.0],
	["fx_death_burst", "@fx:death_burst", 2.0, 1.0],
	["fx_wisp", "@fx:wisp", 1.2, 0.8],
]
var cam: Camera3D
var tag := "after"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--keep494-shots="): dir = a.substr(16)
		if a.begins_with("--keep494-only="): only = a.substr(15).split(",")
	if OS.get_cmdline_user_args().has("--no-keep494"): tag = "before"
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()

func _process(_dt: float) -> void:
	if cam and is_instance_valid(cam): cam.current = true

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s_%s.png" % [dir, name, tag])
	print("[keep494-shots] %s_%s" % [name, tag])

func _find(pat: String) -> Node3D:
	for n in get_tree().root.find_children("*" + pat + "*", "GeometryInstance3D", true, false):
		if (n is CPUParticles3D or n is GPUParticles3D) and (n as Node3D).is_visible_in_tree(): return n
	for n in get_tree().root.find_children("*" + pat + "*", "Node3D", true, false):
		var e := (n as Node).find_children("*", "GPUParticles3D", true, false) + (n as Node).find_children("*", "CPUParticles3D", true, false)
		if not e.is_empty(): return e[0]
	return null

func _spot_near(p: Vector3) -> Vector3:
	var best := Vector3.INF
	for k in Game.level.debug_spots:
		var s: Array = Game.level.debug_spots[k]
		if s.is_empty(): continue
		if best == Vector3.INF or (s[0] as Vector3).distance_to(p) < best.distance_to(p): best = s[0]
	return best

func _put_vesk(p: Vector3) -> void:
	Game.player.global_position = p + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO

func _run() -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	cam = Camera3D.new(); cam.fov = 60.0; cam.far = 600.0
	Game.level.add_child(cam)
	for v in VIEWS:
		if not only.is_empty() and not (String(v[0]) in only): continue
		var pat := String(v[1])
		if pat.begins_with("@vesk:"):
			var s: Array = Game.level.debug_spots.get(pat.substr(6), [])
			if s.is_empty(): continue
			_put_vesk(s[0]); await get_tree().create_timer(1.0).timeout
			var vp: Vector3 = Game.player.global_position
			var back := Vector3(0, 0, 1).rotated(Vector3.UP, Game.player.global_rotation.y)
			cam.global_position = vp + back * 6.0 + Vector3(0, float(v[2]), 0)
			cam.look_at(vp + Vector3(0, float(v[3]), 0) - back * 4.0)
			await _frames(10); await _shot(v[0])
		elif pat.begins_with("@fx:"):
			var s: Array = Game.level.debug_spots.get("plaza", [])
			if s.is_empty(): continue
			_put_vesk(s[0] + Vector3(-8, 0, 0)); await get_tree().create_timer(0.5).timeout
			var at: Vector3 = (s[0] as Vector3) + Vector3(0, 0.1, 0)
			cam.global_position = at + Vector3(0, float(v[2]), 4.0)
			cam.look_at(at + Vector3(0, float(v[3]), 0))
			await _frames(10)
			match pat.substr(4):
				"dust": FX.dust(at, 9, 1.0)
				"puff": FX.puff(at + Vector3(0, 0.5, 0))
				"sparks": FX.sparks(at + Vector3(0, 0.5, 0))
				"hit_sparks": FX.hit_sparks(at + Vector3(0, 0.5, 0), Vector3(0, 0, 1))
				"explosion": FX.explosion(at + Vector3(0, 0.5, 0))
				"death_burst": FX.death_burst(at + Vector3(0, 0.5, 0))
				"wisp":
					for i in 6: FX.wisp(at + Vector3(0, 0.3, 0)); await _frames(8)
			await _frames(4); await _shot(String(v[0]) + "_f04")
			await _frames(10); await _shot(String(v[0]) + "_f14")
			await _frames(5)
		else:
			var e := _find(pat)
			if e == null: print("[keep494-shots] %s: no emitter" % v[0]); continue
			var sp := _spot_near(e.global_position)
			if sp != Vector3.INF: _put_vesk(sp)
			await get_tree().create_timer(1.0).timeout
			var t := e.global_position
			var off := (Game.player.global_position - t); off.y = 0
			off = off.normalized() * VIEW_D if off.length() > 0.5 else Vector3(0, 0, VIEW_D)
			cam.global_position = t + off + Vector3(0, float(v[2]), 0)
			cam.look_at(t + Vector3(0, float(v[3]), 0))
			await _frames(10); await _shot(v[0])
	print("[keep494-shots] done")
	get_tree().quit()
