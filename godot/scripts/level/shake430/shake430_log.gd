extends Node
## shake430 logger (`--shake430-log=<tsv>`, `--shake430-secs=<s>` quits after that long, `--shake430-quit=<s>` after a
## zone clear / boss down, `--shake430-setting=<0|0.5|1>` holds the Screen Shake setting): every camera shake request and, every frame, what the camera does with it.
##   REQ rows    each FX.shake request: size asked (before / after the Screen Shake setting), size after the budget,
##               its source (script:line:function from the call stack), distance to the effect drawn with it and to the
##               nearest live bot (none: -1), the setting
##   F rows      per frame: trauma (cam.shake), lens offset (cm), roll (deg), recoil kick, FOV offset (deg, from beats and
##               set-piece cameras, not the speed FOV), aim shift (deg the shaken lens' forward differs from the unshaken
##               one, and cm the aim ray's start moved), HUD wobble (px: hull meter, boss bar), and the state (play /
##               paused / locked / cutscene)
## Summarise with tools/shake430_sum.py.

var path := ""
var f: FileAccess
var secs := -1.0
var quit_after := -1.0
var t := 0.0
var _quit_at := -1.0
var setting := -1.0   # `--shake430-setting=0|0.5|1`: hold the Screen Shake setting there (tests)
static var I: Node = null

func _ready() -> void:
	I = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shake430-log="): path = a.substr(15)
		elif a.begins_with("--shake430-secs="): secs = float(a.substr(16))
		elif a.begins_with("--shake430-quit="): quit_after = float(a.substr(16))
		elif a.begins_with("--shake430-setting="): setting = float(a.substr(19))
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("t\tkind\ta\tb\tc\td\te\tf\tg\th\ti\tj")
	if quit_after >= 0.0:
		Game.zone_cleared.connect(func(_z): _quit_at = t + quit_after)
		Game.boss_defeated.connect(func(_b): _quit_at = t + quit_after)

static func source() -> String:
	for bt in Engine.capture_script_backtraces():
		for k in bt.get_frame_count():
			var fn := bt.get_frame_file(k)
			if fn.ends_with("fx.gd") or fn.contains("shake430") or fn.contains("impact267"): continue
			return "%s:%d:%s" % [fn.get_file().get_basename(), bt.get_frame_line(k), bt.get_frame_function(k)]
	return "?"

## raw: asked before the setting; asked: after it; got: what the budget passed on; fxd: distance to the effect drawn
## in the same moment (-1 none)
static func on_req(raw: float, asked: float, got: float, src: String, fxd: float) -> void:
	if I == null or I.f == null: return
	var d := -1.0
	var p = Game.player
	if p:
		for b in p.get_tree().get_nodes_in_group("bots"):
			if b is Node3D and not b.get("dead"):
				var dd: float = (b as Node3D).global_position.distance_to(p.global_position)
				d = dd if d < 0.0 else minf(d, dd)
	I.f.store_line("%.3f\tREQ\t%.2f\t%.2f\t%.2f\t%s\t%.1f\t%.1f\t%.2f" % [I.t, raw, asked, got, src, fxd, d, Game.shake_scale])

func _state() -> String:
	if get_tree().paused: return "paused"
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs and str(cs.get("playing")) != "": return "cutscene"
	if Game.input_locked: return "locked"
	return "play"

func _process(dt: float) -> void:
	t += dt
	if setting >= 0.0: Game.shake_scale = setting
	if f == null: return
	var c = Game.cam
	if c == null or not ("shake" in c): return
	var cam: Camera3D = c.camera
	var off: float = cam.position.length() * 100.0
	var roll := rad_to_deg(cam.rotation.z)
	var fov := float(c.extra_fov) + float(c._c136.fov) if "_c136" in c else float(c.extra_fov)
	# aim: the ray the game shoots along (aim_dir and its start) vs the steady lens with no shake / recoil on it
	# (aim_deg is the recoil climb, by design; aim_cm is the ray start's shift, from shake)
	var parent_xf: Transform3D = (cam.get_parent() as Node3D).global_transform
	var fwd_un := -parent_xf.basis.z.normalized()
	var fwd: Vector3 = (c.aim_dir() as Vector3).normalized()
	var aim_deg := rad_to_deg(fwd_un.angle_to(fwd))
	var aim_cm := (preload("res://scripts/level/shake430/shake430.gd").aim_from(c) - parent_xf.origin).length() * 100.0
	var hud_px := 0.0
	var h = Game.hud
	if h:
		hud_px = maxf(3.0 * float(h.get("hull_pop") if h.get("hull_pop") != null else 0.0), 4.0 * float(h.get("boss_hit") if h.get("boss_hit") != null else 0.0)) * preload("res://scripts/level/shake430/shake430.gd").hud_k()
	var p = Game.player
	var firing := 1 if p and Input.is_action_pressed("fire") else 0
	f.store_line("%.3f\tF\t%.3f\t%.2f\t%.3f\t%.3f\t%.2f\t%.3f\t%.2f\t%.1f\t%s\t%d" % [t, float(c.shake), off, roll, float(c.kick), fov, aim_deg, aim_cm, hud_px, _state(), firing])
	if secs > 0.0 and t > secs: f.flush(); get_tree().quit()
	if _quit_at > 0.0 and t > _quit_at: f.flush(); get_tree().quit()

func _exit_tree() -> void:
	if f: f.flush()
