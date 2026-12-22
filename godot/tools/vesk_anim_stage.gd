extends Node
## Vesk on a bare test stage (floor, a wall, a training dummy), driven by a scripted input timeline, with a
## side camera that saves a frame every few ticks: before/after frame strips of his animation without
## loading Skyharbor. The real player.gd runs; the camera, level and combat are small stand-ins.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 480x400 --fixed-fps 60 \
##       res://tools/vesk_anim_stage.tscn -- --scene=startstop --out=/abs/dir [--every=4] [--no-anim-polish]
## `--log` adds vesk278's logger (foot slide, pops); with `--headless` it only logs and saves no frames.
## Scenes: startstop (walk tilt, run, sudden stop), turn (skid reversal), jump (jump + double jump + land),
##         runjump (one jump, lands running), runwrench, slope, aimturn (aims and turns on the spot), walk, back (aims, backs away),
##         curve (runs a circle), combo (three wrench swings), strafe (aim and run sideways), wallkick, hit, idle.

const CAM_SRC := """
extends Node3D
var yaw := 0.0
var pitch := -0.08
var camera := Camera3D.new()
func _ready() -> void: add_child(camera)
func aim_dir() -> Vector3: return Vector3(sin(yaw), 0.0, cos(yaw))
func update(_dt: float, _p: Node3D) -> void: pass
func snap() -> void: pass
"""
const LEVEL_SRC := """
extends Node3D
var rails := []
var hooks := []
var bouncers := []
var checkpoints := []
"""
const DUMMY_SRC := """
extends StaticBody3D
var dead := false
func center() -> Vector3: return global_position
"""
const STAGE_SRC := """
extends Node3D
var level: Node3D
"""
const COMBAT_SRC := """
extends Node3D
var current := "arc_lancer"
var heat := 0.0
var fire_kick := 0.3
var invuln := 0.0
var dummy: Node3D
var shots := false
var ticks := 0
func try_fire(_dt, held, m, a, d) -> bool:
	ticks += 1
	var go: bool = held and ticks % 9 == 0
	if shots and held: print("SHOT t=%d fires=%s from=%.5v aim=%.5v dir=%.5v" % [ticks, go, m, a, d])
	return go
func level(_id) -> int: return 1
func weapon_color(_id) -> Color: return Color(0.4, 0.9, 1.0)
func nearest_target(o: Vector3, r: float) -> Node3D: return dummy if dummy and o.distance_to(dummy.global_position) < r else null
func melee(_a, _b, _c) -> void: pass
func slam_wave(_a = null, _b = null, _c = null) -> void: pass
func damage_number(_a = null, _b = null, _c = null) -> void: pass
func hurt_player(_a = null, _b = null, _c = null) -> void: pass
"""

var scene := "startstop"
var out_dir := "/tmp/vesk_stage"
var every := 4
var n := 0
var pl: CharacterBody3D
var cam_node: Node3D
var side: Camera3D
var timeline := []     # [frame, action, pressed]
var end_frame := 120
var shot_from := 10
var follow_x := true

func _mk(src: String) -> Node3D:
	var s := GDScript.new(); s.source_code = src; s.reload()
	var nd := Node3D.new(); nd.set_script(s)
	return nd

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="): scene = a.substr(8)
		elif a.begins_with("--out="): out_dir = a.substr(6)
		elif a.begins_with("--every="): every = int(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out_dir)
	RenderingServer.directional_shadow_atlas_set_size(1024, true)     # software GL: a small shadow map ...
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	RenderingServer.render_loop_enabled = false                       # ... and only the saved frames are drawn
	var stage := _mk(STAGE_SRC); stage.name = "Stage"; add_child(stage)
	var lvl := _mk(LEVEL_SRC); lvl.name = "Level"; stage.add_child(lvl); stage.set("level", lvl)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.82)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.7, 0.75, 0.85); env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new(); we.environment = env; stage.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_energy = 1.3; sun.rotation = Vector3(-0.8, 0.5, 0); sun.shadow_enabled = true; stage.add_child(sun)
	_box(stage, Vector3(0, -0.5, 0), Vector3(200, 1, 30), Color(0.6, 0.57, 0.52))
	for i in 40: _box(stage, Vector3(-40 + i * 2.0, 0.005, 2.0), Vector3(0.05, 0.01, 1.0), Color(0.3, 0.3, 0.32))   # distance ticks
	cam_node = _mk(CAM_SRC); stage.add_child(cam_node)
	var combat := _mk(COMBAT_SRC); stage.add_child(combat)
	pl = CharacterBody3D.new(); pl.name = "Vesk"
	pl.set_script(load("res://scripts/player.gd"))
	pl.set("cam", cam_node); pl.set("combat", combat)
	stage.add_child(pl)
	pl.global_position = Vector3(0, 0.05, 0)
	cam_node.set("yaw", PI * 0.5)       # "forward" runs along +X
	pl.set("face_yaw", PI * 0.5)
	side = Camera3D.new(); side.fov = 40; stage.add_child(side); side.current = true
	var F := 60
	match scene:
		"startstop":
			timeline = [[10, "move_forward", true], [10 + F * 2, "move_forward", false]]
			end_frame = 10 + F * 2 + 50
		"turn":
			timeline = [[10, "move_forward", true], [70, "move_forward", false], [70, "move_back", true], [130, "move_back", false]]
			end_frame = 140; shot_from = 50
		"jump":
			timeline = [[10, "move_forward", true], [40, "jump", true], [52, "jump", false], [70, "jump", true], [80, "jump", false], [150, "move_forward", false]]
			end_frame = 150; shot_from = 34
		"runjump":
			timeline = [[10, "move_forward", true], [70, "jump", true], [82, "jump", false], [170, "move_forward", false]]
			end_frame = 230; shot_from = 66
		"runwrench":
			timeline = [[10, "move_forward", true], [60, "melee", true], [62, "melee", false], [130, "move_forward", false]]
			end_frame = 170; shot_from = 58
		"slope":     # up a 20 degree ramp, stops on it, turns round and runs down
			var ramp := _box(stage, Vector3(9.0, 0.0, 0), Vector3(14, 0.4, 3), Color(0.5, 0.55, 0.6)); ramp.rotation.z = deg_to_rad(20); ramp.position.y = 2.2
			timeline = [[10, "move_forward", true], [100, "move_forward", false], [150, "move_back", true], [220, "move_back", false]]
			end_frame = 240; shot_from = 40
		"walk":
			timeline = [[10, "move_forward", true, 0.3], [130, "move_forward", false]]
			end_frame = 200
		"aimturn":
			timeline = [[5, "fire", true], [170, "fire", false]]
			end_frame = 180
		"back":
			timeline = [[5, "fire", true], [10, "move_back", true], [130, "move_back", false], [150, "fire", false]]
			end_frame = 170; shot_from = 30
		"curve":
			timeline = [[10, "move_forward", true], [230, "move_forward", false]]
			end_frame = 260; shot_from = 30
		"combo":
			var d := _box(stage, Vector3(2.2, 0.8, 0), Vector3(0.6, 1.6, 0.6), Color(0.85, 0.7, 0.2)); d.add_to_group("dummy")
			combat.set("dummy", d)
			timeline = [[20, "melee", true], [22, "melee", false], [40, "melee", true], [42, "melee", false], [60, "melee", true], [62, "melee", false]]
			end_frame = 110; follow_x = false
		"strafe":
			var d := _box(stage, Vector3(0, 0.8, -12), Vector3(0.6, 1.6, 0.6), Color(0.85, 0.7, 0.2))
			combat.set("dummy", d)
			cam_node.set("yaw", PI)   # aim toward -Z, run sideways (+X)
			pl.set("face_yaw", PI)
			timeline = [[5, "fire", true], [10, "move_left", true], [90, "move_left", false], [100, "fire", false]]
			end_frame = 100; shot_from = 30
		"wallkick":
			_box(stage, Vector3(6.0, 3.0, 0), Vector3(0.5, 6, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [30, "jump", true], [36, "jump", false], [46, "jump", true], [50, "jump", false], [62, "jump", true], [66, "jump", false]]
			end_frame = 120; shot_from = 50; every = 3
		"hit":
			timeline = []
			end_frame = 70; follow_x = false
		"ledge":     # a double jump that comes up short: the ledge catch
			_box(stage, Vector3(10.0, 1.45, 0), Vector3(10, 2.9, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [28, "jump", true], [36, "jump", false], [50, "jump", true], [60, "jump", false], [130, "move_forward", false]]
			end_frame = 160; shot_from = 50; every = 3
		"ledgeslow":     # the same from a standing start right at the face
			_box(stage, Vector3(6.0, 1.5, 0), Vector3(10, 3.0, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true, 0.5], [45, "jump", true], [55, "jump", false], [70, "jump", true], [80, "jump", false], [160, "move_forward", false]]
			end_frame = 190; shot_from = 60; every = 3
		"kerb":     # runs up a 0.36 m block and off it again
			_box(stage, Vector3(7.0, 0.18, 0), Vector3(4, 0.36, 6), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [110, "move_forward", false]]
			end_frame = 140; shot_from = 40; every = 2
		"stairs":     # 0.2 m stairs up, then back down
			for i in 10: _box(stage, Vector3(4.0 + i * 0.35 + 5.0, 0.1 + i * 0.2 - 1.0, 0), Vector3(10, 2.2, 4), Color(0.5, 0.55 - 0.02 * (i % 2), 0.6))
			timeline = [[10, "move_forward", true], [110, "move_forward", false], [130, "move_back", true], [230, "move_back", false]]
			end_frame = 240; shot_from = 40; every = 3
		"vault":     # dashes into a waist-high crate
			_box(stage, Vector3(6.0, 0.45, 0), Vector3(0.7, 0.9, 3), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [40, "dash", true], [44, "dash", false], [100, "move_forward", false]]
			end_frame = 130; shot_from = 40; every = 2
		"wallglide":     # presses into a wall and glides down it
			_box(stage, Vector3(5.0, 4.0, 0), Vector3(1.0, 8, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [28, "jump", true], [36, "jump", false], [46, "jump", true], [150, "jump", false], [170, "move_forward", false]]
			end_frame = 190; shot_from = 44; every = 4
		"walllean":     # runs along a wall while pushing into it, then straight at it
			_box(stage, Vector3(10.0, 1.5, -1.2), Vector3(30, 3, 1), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [10, "move_left", true, 0.4], [110, "move_forward", false], [110, "move_left", false], [112, "move_left", true], [170, "move_left", false]]
			end_frame = 190; shot_from = 40
		"wallshot":     # leans on a wall, then fires; three times
			_box(stage, Vector3(3.0, 1.5, 0), Vector3(1.0, 3, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [60, "fire", true], [75, "fire", false], [160, "fire", true], [162, "fire", false], [250, "fire", true], [252, "fire", false]]
			end_frame = 270; shot_from = 54; every = 2
		"airshot":     # fires as he touches a wall in the air, gliding, and in a wall kick
			_box(stage, Vector3(5.0, 4.0, 0), Vector3(1.0, 8, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [28, "jump", true], [36, "jump", false], [46, "jump", true], [100, "fire", true], [104, "fire", false], [118, "jump", false], [170, "move_forward", false]]
			end_frame = 190; shot_from = 94; every = 2
		"kickshot":     # a wall kick half way through a flip, firing 6 frames later
			_box(stage, Vector3(6.0, 3.0, 0), Vector3(0.5, 6, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [30, "jump", true], [36, "jump", false], [46, "jump", true], [50, "jump", false], [62, "jump", true], [66, "jump", false], [68, "fire", true], [80, "fire", false]]
			end_frame = 120; shot_from = 60; every = 2
		"kerbshot":     # runs up a 0.36 m block firing
			_box(stage, Vector3(7.0, 0.18, 0), Vector3(4, 0.36, 6), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [30, "fire", true], [90, "fire", false], [110, "move_forward", false]]
			end_frame = 120; shot_from = 40; every = 2
		"ledgeshot":     # fires half way up a ledge catch
			_box(stage, Vector3(10.0, 1.45, 0), Vector3(10, 2.9, 2.4), Color(0.5, 0.55, 0.6))
			timeline = [[10, "move_forward", true], [28, "jump", true], [36, "jump", false], [50, "jump", true], [60, "jump", false], [76, "fire", true], [90, "fire", false], [130, "move_forward", false]]
			end_frame = 160; shot_from = 70; every = 2
		"idle":
			end_frame = 60 * 12; every = 60
	if OS.get_cmdline_user_args().has("--log"):
		var lg: Node = load("res://scripts/level/vesk278/vesk278_log.gd").new(); lg.name = "Vesk278Log"; stage.add_child(lg); lg.set("case", scene)
	combat.set("shots", OS.get_cmdline_user_args().has("--shots"))      # prints every fire tick: where the shot leaves from and what it is aimed at
	if OS.get_cmdline_user_args().has("--log496"): stage.add_child(load("res://scripts/level/move496/move496_log.gd").new())
	Game.player = pl; Game.cam = cam_node; Game.combat = combat
	print("stage ", scene)

func _box(parent: Node, pos: Vector3, size: Vector3, c: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	var ds := GDScript.new(); ds.source_code = DUMMY_SRC; ds.reload(); b.set_script(ds)
	parent.add_child(b); b.position = pos
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; b.add_child(cs)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = c; mi.material_override = m; b.add_child(mi)
	return b

func _process(_d: float) -> void:
	n += 1
	for ev in timeline:
		if ev[0] == n:
			if ev[2]: Input.action_press(ev[1], ev[3] if ev.size() > 3 else 1.0)
			else: Input.action_release(ev[1])
	if scene == "hit" and n == 20: pl.set("hurt_t", 0.35); Game.player_hurt.emit(1)
	if scene == "aimturn" and n > 30 and n < 150: cam_node.set("yaw", PI * 0.5 + (n - 30) * 0.025)
	if scene == "curve" and n > 60 and n < 220: cam_node.set("yaw", PI * 0.5 + (n - 60) * 0.03)
	var p := pl.global_position
	if scene.ends_with("shot"): cam_node.global_position = p + Vector3(-3.6, 1.9, 0.5)      # the crosshair ray from behind his shoulder
	side.global_position = Vector3(p.x if follow_x else 0.6, 1.05, 4.6)
	side.look_at(Vector3(side.global_position.x, 0.85 + (p.y * 0.6), 0))
	if scene in ["ledge", "ledgeslow", "stairs", "wallglide", "wallkick", "airshot", "kickshot", "ledgeshot"]: side.global_position = Vector3(p.x, p.y + 1.1, 4.8); side.look_at(p + Vector3(0, 0.8, 0))
	if scene == "slope": side.global_position = p + Vector3(0, 1.4, 4.6); side.look_at(p + Vector3(0, 0.75, 0))
	if DisplayServer.get_name() != "headless" and n >= shot_from and (n - shot_from) % every == 0:
		RenderingServer.force_draw()
		get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [out_dir, n])
	if n >= end_frame:
		print("done ", n)
		get_tree().quit()
