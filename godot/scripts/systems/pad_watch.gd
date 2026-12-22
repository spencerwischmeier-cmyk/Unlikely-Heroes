extends Node
## Controller support (2026-12-08): tracks which pad is in hand (for PlayStation / Xbox glyphs), puts the pad layout
## from scripts/pad.gd on the actions, rumbles on hits and big impacts, recenters the camera on R3, and pauses
## when the pad in use is unplugged. `--old-pad` keeps the earlier layout; `--no-rumble` turns vibration off.
## Test: `--pad-test` (headless) checks the layout, rebinding, swaps, tokens and the Triangle tap / hold.

const Pad := preload("res://scripts/pad.gd")

var _shake_last := 0.0
var _center_t := 0.0
var _center_from := 0.0
var _center_pitch := 0.0
const P495 := preload("res://scripts/level/pad495/pad495.gd")
const P498 := preload("res://scripts/level/pad498/pad498.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().has("--no-rumble"): Pad.vibration = false
	Pad.apply.call_deferred()
	get_tree().create_timer(1.6, true).timeout.connect(Pad.apply)   # actions some systems add a little later
	Input.joy_connection_changed.connect(_on_joy)
	Game.player_hurt.connect(func(_h): if preload("res://scripts/level/hurt495/hurt495.gd").live == null: Pad.rumble(0.55, 0.8, 0.28))   # hurt495 rumbles by the size of the hit
	Game.slam_landed.connect(func(hit): Pad.rumble(0.4, 0.75 if hit else 0.5, 0.2))
	Game.shot_parried.connect(func(): Pad.rumble(0.6, 0.2, 0.1))
	Game.close_call.connect(func(): Pad.rumble(0.35, 0.0, 0.12))
	Game.combat_event.connect(func(kind, _at):
		if kind in ["final_blow", "boss_quake", "plated_smash"]: Pad.rumble(0.7, 1.0, 0.45 if kind == "boss_quake" else 0.3))
	Game.boss_defeated.connect(func(_n): Pad.rumble(0.8, 1.0, 0.8))
	if OS.get_cmdline_user_args().has("--pad-test"): get_tree().create_timer(1.0, true).timeout.connect(_pad_test)

func _input(e: InputEvent) -> void:
	if P498.ON: P498.feed(e); return   # pad498: one answer to what is in hand
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.3):
		Pad.using = true; Pad.last_device = e.device
	elif e is InputEventKey or e is InputEventMouseButton or (e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() > 4.0):
		Pad.using = false

func _process(dt: float) -> void:
	var cam = Game.cam
	var p = Game.player
	if cam == null or p == null or get_tree().paused: return
	# impacts the camera feels (explosions, landings, boss stomps) come through the hands too
	var s: float = float(cam.get("shake")) if "shake" in cam else 0.0
	if s > _shake_last + 0.15 and not preload("res://scripts/level/rumble424/rumble424.gd").ON: Pad.rumble(clampf(s * 0.5, 0.1, 0.8), clampf((s - 0.3) * 0.6, 0.0, 0.9), 0.08 + minf(s, 1.0) * 0.18)
	_shake_last = s
	# R3: swing the camera back behind the hero
	if not Game.input_locked and InputMap.has_action("cam_center") and Input.is_action_just_pressed("cam_center") and "face_yaw" in p and "yaw" in cam:
		_center_t = 0.22; _center_from = cam.yaw; _center_pitch = cam.pitch
	if _center_t > 0.0 and P495.pushing(): _center_t = 0.0   # pad495: the look stick takes over
	if _center_t > 0.0:
		_center_t = maxf(0.0, _center_t - dt)
		var k := 1.0 - _center_t / 0.22
		cam.yaw = lerp_angle(_center_from, float(p.face_yaw), k * k * (3.0 - 2.0 * k))
		if P495.ON: cam.pitch = lerpf(_center_pitch, P495.LEVEL, k * k * (3.0 - 2.0 * k))

func _on_joy(device: int, connected: bool) -> void:
	var hud = Game.hud
	if connected:
		Pad.last_device = device
		if hud and hud.has_method("toast_small"): hud.toast_small("%s CONNECTED" % _short(Input.get_joy_name(device)), Color(0.6, 0.9, 1.0))
		return
	if device != Pad.last_device: return
	if hud and hud.has_method("toast_small"): hud.toast_small("CONTROLLER DISCONNECTED", Color(1.0, 0.6, 0.45))
	# the pad in use went away mid-play: stop the game until it's back (or the keyboard takes over)
	var menus := get_parent().get_node_or_null("Menus")
	if Pad.using and menus and menus.has_method("_can_pause") and menus._can_pause(): menus.open_pause()
	if P498.ON: P498.unplugged()
	Pad.using = false

static func _short(n: String) -> String:
	var l := n.to_lower()
	if l.contains("ps5") or l.contains("dualsense"): return "PS5 CONTROLLER"
	if l.contains("ps4") or l.contains("dualshock") or l.contains("wireless controller"): return "PS4 CONTROLLER"
	if l.contains("xbox") or l.contains("xinput"): return "XBOX CONTROLLER"
	return "CONTROLLER"

# ---------------------------------------------------------------- test
func _pad_test() -> void:
	var fails: Array = []
	var ok := func(cond: bool, what: String): if not cond: fails.append(what)
	Pad.pads.clear(); Pad.apply()
	var has := func(action: String, c: String) -> bool:
		return InputMap.has_action(action) and InputMap.action_get_events(action).any(func(e): return Pad.enc(e) == c or (e is InputEventJoypadMotion and c.begins_with("a:") and e.axis == c.substr(2).to_int()))
	if not Pad.old():
		ok.call(has.call("jump", "b:0"), "jump on Cross")
		ok.call(has.call("melee", "b:2"), "melee on Square")
		ok.call(has.call("dash", "b:1"), "dash on Circle")
		ok.call(has.call("weapon_wheel", "b:3"), "wheel on Triangle")
		ok.call(has.call("hook", "b:9") and has.call("interact", "b:9"), "grapple/use on L1")
		ok.call(has.call("dodger_ping", "b:10"), "ping on R1")
		ok.call(has.call("fire", "a:5"), "fire on R2")
		ok.call(has.call("aim", "a:4"), "aim on L2")
		ok.call(has.call("weapon_1", "b:11") and has.call("weapon_4", "b:13"), "weapons on D-pad")
		ok.call(has.call("pause", "b:6") and has.call("pause", "b:20"), "pause on Options + touchpad")
		ok.call(not has.call("hook", "b:3"), "old Triangle grapple removed")
		# keyboard stays
		ok.call(InputMap.action_get_events("jump").any(func(e): return e is InputEventKey), "jump keeps Space")
		# rebind with swap
		var from := Pad.bind("melee", "b:0")
		ok.call(from == "jump" and has.call("melee", "b:0") and has.call("jump", "b:2") and not has.call("jump", "b:0"), "swap melee/jump")
		Pad.reset()
		ok.call(has.call("jump", "b:0") and has.call("melee", "b:2"), "reset")
		# save / load
		Pad.bind("dash", "a:4")
		var cf := ConfigFile.new(); Pad.save_cfg(cf); Pad.pads.clear(); Pad.load_cfg(cf); Pad.apply()
		ok.call(has.call("dash", "a:4") and has.call("aim", "b:1"), "save/load swap")
		Pad.reset()
		# names
		ok.call(Pad.token("b:9", 1) == "L1" and Pad.token("b:9", 0) == "LB" and Pad.token("a:5", 1) == "R2", "tokens")
		ok.call(Pad.btn("interact") == Pad.btn("hook"), "interact row")
		Pad.style = 1
		ok.call(Pad.text("jump") == "CROSS" and Pad.text("weapon_1") == "D-PAD UP" and Pad.fill("{melee}: HIT") == "SQUARE: HIT", "ps words")
		Pad.style = 2
		ok.call(Pad.text("jump") == "A" and Pad.restyle("LB") == "LB", "xbox words")
		Pad.style = 0
		# Triangle: a tap swaps to the last weapon, a hold opens the wheel
		var w := get_parent().get_node_or_null("Weapons")
		var c = Game.combat
		if w and c and w.has_method("_quick_test"):
			var r: String = await w._quick_test()
			if r != "": fails.append(r)
	print("PAD TEST: ", "PASS" if fails.is_empty() else "FAIL " + ", ".join(fails))
	get_tree().quit(0 if fails.is_empty() else 1)
