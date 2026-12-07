extends RefCounted
## fx115: crisp, soft textures for existing effects that still read as hard-edged or flat (no new effects, no
## extra particles or draw calls: only swaps textures on materials that already exist, built from card94's soft set).
##  - terrace updraft streaks: the old texture only faded along the streak, so the sides were hard-edged strips;
##    now a soft-edged streak (card94 style 32 px procedural, shared).
##  - the Dock Plaza fountain spill (plaza.gd _water_fx) already uses card94's drop card; this also gives the
##    drop card a slightly bluer, brighter tint and a touch more alpha so it reads as water, not grey.
## Late file; `--no-fx115` leaves everything as it was. Phone: no cost change.
const C94 := preload("res://scripts/level/card94/card94.gd")
static var _streak: Texture2D

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-fx115")

## soft vertical streak: bright core, soft sides, fades at both ends
static func streak() -> Texture2D:
	if _streak == null:
		var w := 16; var h := 64
		var img := Image.create(w, h, false, Image.FORMAT_LA8)
		for y in h:
			var v := (y + 0.5) / h
			var along := smoothstep(0.0, 0.3, v) * smoothstep(1.0, 0.6, v)
			for x in w:
				var u := absf((x + 0.5) / w * 2.0 - 1.0)
				var k := clampf(1.0 - u, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, k * k * (3.0 - 2.0 * k) * along))
		_streak = ImageTexture.create_from_image(img)
	return _streak

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fx115-shots="):
			var s := Shots.new(); s.prefix = a.substr(14); L.add_child(s)
	if not on(): return
	for p in L.find_children("*", "CPUParticles3D", true, false):
		var m := (p as CPUParticles3D).material_override as StandardMaterial3D
		if m == null or m.albedo_texture == null: continue
		var t := m.albedo_texture as GradientTexture2D
		if t != null and t.width == 8 and t.height == 64:   # terrace updraft streak
			m.albedo_texture = streak()
	if C94.on():
		var w := C94.water_mat("drop")
		w.albedo_color = Color(0.78, 0.94, 1.0, 1.0)

## still tool: `--fx115-shots=<prefix>` saves <prefix>_fountain / _updraft / _burst and quits
class Shots extends Node:
	var prefix := ""
	var _f := 0
	var _i := -1
	var _cam: Camera3D
	var _spots: Array = []
	func _ready() -> void:
		_spots.append(["fountain", Vector3(5, 3.0, 38.0), Vector3(0, 3.0, 28), 62.0])
		for p in get_parent().find_children("*", "CPUParticles3D", true, false):
			var m := (p as CPUParticles3D).material_override as StandardMaterial3D
			if m != null and m.billboard_mode == BaseMaterial3D.BILLBOARD_FIXED_Y and m.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
				var c: Vector3 = (p as CPUParticles3D).global_position
				_spots.append(["updraft", c + Vector3(4, 5, 6), c + Vector3(0, 4, 0), 60.0]); break
		_spots.append(["burst", Vector3(-1, 2.6, 78), Vector3(0, 2.4, 86), 60.0])
	func _process(_dt: float) -> void:
		var game := get_tree().root.get_node_or_null("Game")
		if game == null or game.get("player") == null: return
		_f += 1
		if _i < 0 and _f < 100: return
		if _i < 0 or _f > 70:
			_i += 1; _f = 0
			if _i >= _spots.size(): get_tree().quit(); return
			var s: Array = _spots[_i]
			game.player.global_position = s[1] + Vector3(0, 60, 0)
			if _cam == null:
				_cam = Camera3D.new(); get_parent().add_child(_cam)
			_cam.fov = s[3]; _cam.current = true
			_cam.global_position = s[1]; _cam.look_at(s[2])
			return
		if _spots[_i][0] == "burst" and _f == 50:
			var fx := get_tree().root.get_node("FX")
			var c: Vector3 = _spots[_i][2]
			fx.sparks(c, Color(0.7, 0.98, 1.0), 14, 6.0); fx.dust(c + Vector3(-1.5, -2.3, 0), 10, 1.2); fx.puff(c + Vector3(1.5, -1.0, 0))
		if _f == 60 + (1 if _spots[_i][0] != "burst" else -8):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, _spots[_i][0]])
			print("[fx115-shots] ", _spots[_i][0])
