extends Node
## cam285 probe (`--cam285-probe`, headless, with --no-title --no-bots --no-cutscenes --save=<name>): Vesk stands still at tight
## spots (backed against containers and crane legs) and the view is turned all the way round (every 30 degrees) at five pitches,
## level to full look-up, each pose held 0.5 s. Per pose: lens height above his feet, boom length, distance to his chest, and
## CLOSE-BELOW as cam269's probe counts it (lens within 2.3 m of his chest and more than 0.3 m below it). Also how far the aim
## line (screen centre) moved compared with the same pose with the fix off is checked by running both (`--no-cam285`).
## `--c285-spots=x,y,z;x,y,z` replaces the spot list. Prints `[cam285] <spot> yaw <deg> pitch <r> lens <h> boom <m> d <m> [CLOSE-BELOW]`
## and a RESULT line per spot. Dev only.
const SPOTS := { docks_a = Vector3(77.0, 0.1, 20.5), docks_b = Vector3(79.5, 0.1, 25.4) }
const PITCHES := [0.0, 0.2, 0.35, 0.45, 0.55]
var spots := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	spots = SPOTS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--c285-spots="):
			spots.clear()
			var i := 0
			for s in a.substr(13).split(";", false):
				var v := s.split(",")
				spots["spot%d" % i] = Vector3(float(v[0]), float(v[1]), float(v[2])); i += 1
	if not _live: _run.call_deferred()

var _yaw := 0.0
var _pitch := 0.0
var _hold := false

func _process(_dt: float) -> void:
	if _hold and Game.cam:
		Game.cam.yaw = _yaw; Game.cam.pitch = _pitch; Game.cam.look_idle = 0.0

func _physics_process(_dt: float) -> void:
	_process(0.0)
	if _live: _live_frame()

## `--cam285-live` (with a fight: --enemy-test=zone --story-from=docks --et-bot): no posing; every tick where the lens is
## close-below, what the rig was doing (pitch, boom, pivot lift, landing dip, slide drop, height follow lag)
var _live := OS.get_cmdline_user_args().has("--cam285-live")
var live_close := 0; var live_n := 0
func _live_frame() -> void:
	var pl = Game.player; var cam = Game.cam
	if pl == null or cam == null: return
	live_n += 1
	var lens: Vector3 = cam.camera.global_position
	var chest: Vector3 = pl.global_position + Vector3(0, 1.0, 0)
	if lens.distance_to(chest) < 2.3 and lens.y < chest.y - 0.3:
		live_close += 1
		print("[cam285-live] t%.1f lens %.2f pivot %.2f camy %.2f pitch %.2f boom %.2f lift %.2f dip %.2f slide %.2f gr %s vy %.1f hv %.1f aim %.1f" % [live_n / 60.0, lens.y - pl.global_position.y,
			cam.global_position.y - pl.global_position.y, cam.cam_y - pl.global_position.y, cam.pitch_node.rotation.x, cam.arm.spring_length, cam._lift187, cam.dip, cam.slide_drop,
			pl.grounded, pl.velocity.y, Vector2(pl.velocity.x, pl.velocity.z).length(), pl.aim_hold])

func _w(s: float) -> bool:
	return await preload("res://scripts/level/flake265/flake265.gd").wait(self, s)

func _run() -> void:
	for i in 600:
		if Game.player != null and Game.cam != null: break
		if not await _w(0.1): return
	if not await _w(6.0): return
	var pl: CharacterBody3D = Game.player
	var cam = Game.cam
	var all_close := 0; var all := 0
	for k in spots:
		var at: Vector3 = spots[k]
		pl.global_position = at; pl.velocity = Vector3.ZERO
		if cam.has_method("snap"): cam.snap(pl)
		if not await _w(1.0): return
		var close := 0; var n := 0; var minh := 99.0
		for yi in 12:
			for pt in PITCHES:
				_yaw = deg_to_rad(yi * 30.0); _pitch = pt; _hold = true
				if not await _w(0.5): return
				var lens: Vector3 = cam.camera.global_position
				var feet := pl.global_position.y
				var chest := pl.global_position + Vector3(0, 1.0, 0)
				var d := lens.distance_to(chest)
				var cb := d < 2.3 and lens.y < chest.y - 0.3
				var aim: Vector3 = cam.aim_dir()
				n += 1; all += 1
				if cb: close += 1; all_close += 1
				minh = minf(minh, lens.y - feet)
				print("[cam285] %s yaw %d pitch %.2f lens %.2f boom %.2f d %.2f aim %s%s" % [k, yi * 30, pt, lens.y - feet, cam.arm.spring_length, d, aim.snapped(Vector3(0.001, 0.001, 0.001)), "  CLOSE-BELOW" if cb else ""])
		print("[cam285] RESULT %s poses %d close-below %d lowest lens %.2f m" % [k, n, close, minh])
	print("[cam285] RESULT all poses %d close-below %d" % [all, all_close])
	_hold = false
	get_tree().quit()
