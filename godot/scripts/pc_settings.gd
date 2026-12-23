extends RefCounted
## PC settings (2026-12-07, `--old-settings` keeps the single-page settings menu): what the tabbed settings page in
## menus.gd shows and does beyond sound and gameplay. Static helpers, no node of its own:
##   - GRAPHICS: a quality preset (LOW / MEDIUM / HIGH / ULTRA, ULTRA = the look as tuned) and every piece of it on its
##     own row: shadows, anti-aliasing, render scale + upscaler (FSR 1 / FSR 2), global illumination (SDFGI), ambient
##     occlusion (SSAO / SSIL), volumetric fog, reflections (SSR, which systems/area_mood.gd switches per area: it asks
##     ssr_allowed), bloom, texture filtering and level of detail. Changing a row on its own makes the preset CUSTOM.
##   - DISPLAY: window mode (windowed / borderless / exclusive fullscreen), window size, vsync (SMOOTH = mailbox, the
##     default systems/frame_pacing.gd picks), frame-rate cap, brightness and an FPS counter. `--vsync=` / `--max-fps=`
##     on the command line still win (tests).
##   - CAMERA extras for camera_rig.gd: field of view, distance, auto-centre and invert X.
##   - CONTROLS: keyboard / mouse rebinding, two slots per action (primary / secondary). Bindings are stored in
##     user://settings.cfg [keys] as "k:<physical keycode>" / "m:<mouse button>"; controller buttons stay as they are.
##     Rebinding a key that another action uses swaps the two. label() gives the bound key's name for prompts.
## Graphics and display only apply on the PC renderer (Device.tier() "pc", not gl_compatibility): the browser and phone
## builds keep systems/mobile_quality.gd's own quality tiers, and those tabs are hidden there.

const Device := preload("res://scripts/device.gd")

## a choice row cycles through these (the index is what's saved)
const CHOICES := {
	gfx_preset = ["LOW", "MEDIUM", "HIGH", "ULTRA", "CUSTOM"],
	shadows = ["LOW", "MEDIUM", "HIGH", "ULTRA"],
	aa = ["OFF", "FXAA", "SMAA", "MSAA 2X", "MSAA 4X", "TAA"],
	render_scale = ["50%", "67%", "75%", "85%", "100%", "125%", "150%"],
	upscaler = ["BILINEAR", "FSR 1.0", "FSR 2.2"],
	gi = ["OFF", "HALF-RES", "FULL"],
	ao = ["OFF", "SSAO", "SSAO + SSIL"],
	vfog = ["OFF", "ON"],
	ssr = ["OFF", "ON"],
	bloom = ["OFF", "ON"],
	aniso = ["OFF", "2X", "4X", "8X", "16X"],
	lod = ["LOW", "MEDIUM", "HIGH", "ULTRA"],
	window_mode = ["WINDOWED", "BORDERLESS", "FULLSCREEN"],
	vsync = ["OFF", "ON", "ADAPTIVE", "SMOOTH"],
	fps_cap = ["UNLIMITED", "30", "60", "90", "120", "144", "165", "240"],
	cam_dist = ["CLOSE", "NORMAL", "FAR"],
	pad_icons = ["AUTO", "PLAYSTATION", "XBOX"],
	hold_fire = ["HOLD", "TOGGLE"], hold_aim = ["HOLD", "TOGGLE"], hold_wheel = ["HOLD", "TOGGLE"], hold_jump = ["HOLD", "TOGGLE"],   # a11y495
}
const SCALES := [0.5, 0.67, 0.75, 0.85, 1.0, 1.25, 1.5]
const FPS_CAPS := [0, 30, 60, 90, 120, 144, 165, 240]
const SIZES := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160)]

## what each preset sets (rows not listed here are left alone by a preset)
const PRESET_ROWS := ["shadows", "aa", "render_scale", "upscaler", "gi", "ao", "vfog", "ssr", "bloom", "aniso", "lod"]
const PRESETS := [
	{ shadows = 0, aa = 1, render_scale = 3, upscaler = 1, gi = 0, ao = 0, vfog = 0, ssr = 0, bloom = 1, aniso = 1, lod = 0 },   # LOW
	{ shadows = 1, aa = 5, render_scale = 4, upscaler = 0, gi = 0, ao = 1, vfog = 1, ssr = 0, bloom = 1, aniso = 2, lod = 1 },   # MEDIUM
	{ shadows = 2, aa = 5, render_scale = 4, upscaler = 0, gi = 1, ao = 2, vfog = 1, ssr = 1, bloom = 1, aniso = 3, lod = 2 },   # HIGH
	{ shadows = 3, aa = 5, render_scale = 4, upscaler = 0, gi = 2, ao = 2, vfog = 1, ssr = 1, bloom = 1, aniso = 4, lod = 2 },   # ULTRA (as tuned)
]
## every new setting and its default (the game as it was tuned: ULTRA, windowed 1600x900, smooth vsync, no cap)
const DEFAULTS := {
	gfx_preset = 3, shadows = 3, aa = 5, render_scale = 4, upscaler = 0, gi = 2, ao = 2, vfog = 1, ssr = 1, bloom = 1, aniso = 4, lod = 2,
	window_mode = 0, window_size = "1600x900", vsync = 3, fps_cap = 0, brightness = 100.0, show_fps = false,
	pad_look = 100.0, invert_x = false, fov = 58.0, cam_dist = 1, recenter = true, bg_audio = true,
	pad_icons = 0, vibration = true, pad_deadzone = 20.0,
	hold_fire = 0, hold_aim = 0, hold_wheel = 0, hold_jump = 0,
}

## what the right-hand panel says about the focused row: [description, performance cost ("" = none)]
const INFO := {
	gfx_preset = ["Sets every graphics option at once. ULTRA is the game as it was tuned. Change any row below and this reads CUSTOM.", "VARIES"],
	shadows = ["Shadow map size, softness and how far out the sun casts sharp shadows.", "HIGH"],
	aa = ["Smooths jagged edges. TAA is the steadiest on fog, smoke and thin cables. SMAA and FXAA are cheap and a little softer. MSAA only smooths geometry edges.", "MEDIUM"],
	render_scale = ["The resolution the 3D world draws at, before it is scaled to the window. Under 100% runs faster; over 100% supersamples for a crisper picture.", "HIGH"],
	upscaler = ["How a render scale under 100% is brought back up. FSR 2.2 rebuilds detail over several frames and does its own anti-aliasing.", "LOW"],
	gi = ["Real-time bounced light (SDFGI): sun and sky light bouncing off the ground and walls. HALF-RES is lighter with nearly the same look.", "HIGH"],
	ao = ["Soft contact shadows in corners and under props (SSAO), plus colored light bleeding between nearby surfaces (SSIL).", "MEDIUM"],
	vfog = ["Light shafts and haze that the sun shines through.", "MEDIUM"],
	ssr = ["Shiny puddles and wet patches reflect the world around them.", "LOW"],
	bloom = ["Glow around bright lights, sparks and neon.", "LOW"],
	aniso = ["Keeps ground textures sharp at a distance and at low angles.", "LOW"],
	lod = ["How soon distant models switch to simpler versions. Lower runs faster on big views.", "MEDIUM"],
	window_mode = ["BORDERLESS fills the screen and alt-tabs instantly. FULLSCREEN takes over the display and can lower input lag a touch.", ""],
	window_size = ["The size of the game window. In borderless and fullscreen the game uses the screen's own resolution: use RENDER SCALE to trade sharpness for speed.", ""],
	vsync = ["Stops tearing. SMOOTH never tears and never waits for the next screen refresh when a frame runs late (recommended). ADAPTIVE tears only when the game drops under the refresh rate. OFF gives the lowest input lag.", ""],
	fps_cap = ["Holds the frame rate at or under this many frames a second: steadier pacing, a cooler and quieter laptop.", ""],
	brightness = ["Overall picture brightness.", ""],
	show_fps = ["Shows the frame rate in the top corner.", ""],
	look = ["How fast the camera turns with the mouse.", ""],
	pad_look = ["How fast the camera turns with the right stick.", ""],
	pad_icons = ["The button pictures in prompts. AUTO shows PlayStation shapes with a PlayStation controller and Xbox letters with anything else.", ""],
	vibration = ["Controller rumble on hits, slams, explosions and big boss moments.", ""],
	pad_deadzone = ["How far a stick must move before it counts. Raise it if the camera or Vesk drifts with the sticks at rest.", ""],
	invert_x = ["Turns the camera the other way left and right.", ""],
	invert_y = ["Up looks down, down looks up.", ""],
	aim_assist = ["Controller only: the view slows over a bot and leans onto it while you fire.", ""],
	fov = ["How wide the camera sees. Wider shows more around Vesk; narrower feels closer and bigger.", "LOW"],
	cam_dist = ["How far the camera hangs behind Vesk.", ""],
	recenter = ["While you run, the camera slowly swings back behind Vesk when you're not moving it.", ""],
	shake = ["Camera shake from hits, explosions and big landings.", ""],
	master = ["Everything you hear.", ""], music = ["The score and area themes.", ""], sfx = ["Weapons, bots, the city and the crowd.", ""],
	voice = ["Vesk, Dodger and everyone else talking.", ""],
	bg_audio = ["Keep playing sound when the game window isn't in front.", ""],
	difficulty = ["How hard the bots push back. Change it any time, even mid-fight.", ""],
	subtitles = ["Subtitles for every spoken line, in cutscenes and in play.", ""], sub_size = ["Subtitle text size.", ""],
	sub_bg = ["A solid box behind subtitles makes them easier to read over bright scenes.", ""],
	hitstop = ["The short freeze-frames and slow-motion on big hits and final blows.", ""],
	flashing = ["Turns fast blinking, strobes and full-screen flashes into slow, soft glows. Warnings keep their color, place and timing.", ""],
	hold_fire = ["HOLD: fires while the button is down. TOGGLE: press to keep firing, press again to stop.", ""],
	hold_aim = ["HOLD: aims while the button is down. TOGGLE: press to aim, press again to stop.", ""],
	hold_wheel = ["HOLD: the weapon wheel is up while the button is down. TOGGLE: press to open it, press again to pick. Two quick taps still swap to your last weapon.", ""],
	hold_jump = ["HOLD: hold jump to go higher and to glide. TOGGLE: one press gives the full jump, and the boost glides until you press again or land.", ""],
}

## rebindable actions: [row id, label, actions it sets (all get the same keys)]
const BINDS := [
	["move_forward", "MOVE FORWARD", ["move_forward"]], ["move_back", "MOVE BACK", ["move_back"]],
	["move_left", "MOVE LEFT", ["move_left"]], ["move_right", "MOVE RIGHT", ["move_right"]],
	["jump", "JUMP / JET", ["jump"]], ["dash", "DASH", ["dash"]], ["fire", "FIRE", ["fire"]], ["melee", "WRENCH HIT", ["melee"]],
	["hook", "USE / HOOK", ["hook", "interact"]], ["dodger_ping", "DODGER PING", ["dodger_ping"]],
	["weapon_wheel", "WEAPON WHEEL", ["weapon_wheel"]], ["weapon_next", "NEXT WEAPON", ["weapon_next"]], ["weapon_prev", "PREVIOUS WEAPON", ["weapon_prev"]],
	["weapon_1", "WEAPON 1", ["weapon_1"]], ["weapon_2", "WEAPON 2", ["weapon_2"]], ["weapon_3", "WEAPON 3", ["weapon_3"]], ["weapon_4", "WEAPON 4", ["weapon_4"]],
	["aim", "AIM / STRAFE", ["aim"]], ["cam_center", "CAMERA BEHIND", ["cam_center"]],
]
## the controller button shown beside each row before pad48 (`--old-pad`); now scripts/pad.gd owns the pad column
const PAD := { move_forward = "L-STICK", move_back = "L-STICK", move_left = "L-STICK", move_right = "L-STICK", jump = "A", dash = "B",
	fire = "RT", melee = "X", hook = "Y", dodger_ping = "RB", weapon_wheel = "LB", weapon_next = "D-PAD >", weapon_prev = "D-PAD <",
	weapon_1 = "-", weapon_2 = "-", weapon_3 = "-", weapon_4 = "-" }

static var ssr_allowed := true
static var _defaults := {}       # action -> Array of its keyboard / mouse events as the game set them up
static var keys := {}            # row id -> Array[String] of 2 slots ("" = empty), only rows the player changed

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--old-settings")

## the full PC renderer: graphics and display rows show and apply
static func pc() -> bool:
	if OS.get_cmdline_user_args().has("--set260-force-pc"): return true   # set260 probe: run the graphics path headless
	return Device.tier() == "pc" and RenderingServer.get_current_rendering_method() != "gl_compatibility" \
		and DisplayServer.get_name() != "headless"

static func _has_arg(prefix: String) -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with(prefix): return true
	return false

static func is_choice(k: String) -> bool:
	return CHOICES.has(k)

## the preset that matches the rows as they are, or CUSTOM
static func match_preset(s: Dictionary) -> int:
	for i in PRESETS.size():
		var same := true
		for k in PRESET_ROWS: if int(s[k]) != int(PRESETS[i][k]): same = false; break
		if same: return i
	return 4

static func set_preset(s: Dictionary, i: int) -> void:
	if i >= PRESETS.size(): return
	for k in PRESET_ROWS: s[k] = PRESETS[i][k]

static func sizes() -> Array:
	var scr := DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i(3840, 2160)
	var out: Array = []
	for v in SIZES: if v.x <= scr.x and v.y <= scr.y: out.append("%dx%d" % [v.x, v.y])
	if out.is_empty(): out.append("%dx%d" % [scr.x, scr.y])
	return out

# ---------------------------------------------------------------- apply
static func apply(s: Dictionary, tree: SceneTree) -> void:
	_apply_camera(s)
	if not pc(): return
	_apply_graphics(s, tree)

static func _apply_camera(s: Dictionary) -> void:
	preload("res://scripts/level/a11y495/a11y495_hold.gd").apply(s)   # a11y495: HOLD / TOGGLE rows
	# pad48: controller rows
	var Pad := preload("res://scripts/pad.gd")
	Pad.style = int(s.get("pad_icons", 0))
	Pad.vibration = bool(s.get("vibration", true)) and not OS.get_cmdline_user_args().has("--no-rumble")
	var dz := clampf(float(s.get("pad_deadzone", 20.0)) / 100.0, 0.05, 0.5)
	for a in ["move_forward", "move_back", "move_left", "move_right", "look_left", "look_right", "look_up", "look_down"]:
		if InputMap.has_action(a): InputMap.action_set_deadzone(a, dz * (0.75 if a.begins_with("look") else 1.0))   # 20% = the tuned 0.2 move / 0.15 look
	var c = Game.cam
	if c == null: return
	if "base_fov" in c: c.base_fov = float(s.fov)
	if "user_boom" in c: c.user_boom = [-0.8, 0.0, 1.1][int(s.cam_dist)]
	if "invert_x" in c: c.invert_x = s.invert_x
	if "recenter" in c and not OS.get_cmdline_user_args().has("--no-cam-recenter"): c.recenter = s.recenter
	if "pad_sens" in c: c.pad_sens = float(s.pad_look) / 100.0

static func _apply_graphics(s: Dictionary, tree: SceneTree) -> void:
	var vp := tree.root
	var aa := int(s.aa)
	var up := int(s.upscaler)
	if not OS.get_cmdline_user_args().has("--no-taa"):
		vp.use_taa = aa == 5 and up != 2           # FSR 2 brings its own temporal AA
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED][aa]
		vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA,
			Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED][aa]
	var sc: float = SCALES[int(s.render_scale)]
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2][up]
	if up == 1 and sc > 1.0: vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR   # FSR 1 only upscales
	vp.scaling_3d_scale = sc
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][int(s.aniso)]
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 0.5][int(s.lod)]
	# shadows: [sun atlas, splits, distance, soft filter quality, positional atlas]
	var sh: Array = [[2048, 2, 90.0, 1, 2048], [4096, 2, 120.0, 2, 4096], [4096, 4, 160.0, 2, 4096], [8192, 4, 160.0, 3, 4096]][int(s.shadows)]
	RenderingServer.directional_shadow_atlas_set_size(sh[0], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(sh[3])
	RenderingServer.positional_soft_shadow_filter_set_quality(sh[3])
	vp.positional_shadow_atlas_size = sh[4]
	RenderingServer.gi_set_use_half_resolution(int(s.gi) == 1)
	preload("res://scripts/level/set260/set260.gd").lifts(s, vp)   # set260: keep pc126's lifts after a live apply
	ssr_allowed = int(s.ssr) == 1
	var m = Game.main
	if m == null: return
	var sun: DirectionalLight3D = m.get("sun")
	if sun:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if sh[1] == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = sh[2]
		preload("res://scripts/level/g782/g782.gd").edges(s, sun)
	var env: Environment = m.get("env")
	if env:
		env.sdfgi_enabled = int(s.gi) > 0
		env.ssao_enabled = int(s.ao) > 0
		var w419: bool = preload("res://scripts/level/warn419/warn419.gd").compat()   # warn419: Forward+ only (an engine WARNING on gl_compatibility, nothing drawn)
		env.ssil_enabled = int(s.ao) > 1 and not w419
		env.volumetric_fog_enabled = int(s.vfog) == 1 and not w419
		env.glow_enabled = int(s.bloom) == 1
		if not ssr_allowed: env.ssr_enabled = false
		env.adjustment_brightness = float(s.brightness) / 100.0

## window mode, size, vsync and frame cap. Only when the player changes them or at launch (not on every apply).
static func apply_display(s: Dictionary, startup := false) -> void:
	if not pc(): return
	if startup and _window_from_cli(): s = s.duplicate(); s.window_mode = -1   # leave the window the command line asked for
	if int(s.window_mode) >= 0: _apply_window(s)
	if preload("res://scripts/level/set260/set260.gd").ON: preload("res://scripts/level/set260/set260.gd").display(s); return   # set260: the menu's (pc127) lists
	if not _has_arg("--vsync="):
		DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED, DisplayServer.VSYNC_ADAPTIVE, DisplayServer.VSYNC_MAILBOX][int(s.vsync)])
	if not _has_arg("--max-fps="):
		Engine.max_fps = FPS_CAPS[int(s.fps_cap)]

## a window size / mode on the command line (screenshot and capture runs) wins over the saved one at launch
static func _window_from_cli() -> bool:
	for a in OS.get_cmdline_args():
		if a in ["--resolution", "--fullscreen", "-f", "--maximized", "-m", "--windowed", "-w", "--position"]: return true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot") or a.begins_with("--cut") or a.begins_with("--capture") or a.begins_with("--rec"): return true
	return false

static func _apply_window(s: Dictionary) -> void:
	var wm: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][int(s.window_mode)]
	if DisplayServer.window_get_mode() != wm and not (wm == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
		DisplayServer.window_set_mode(wm)
	if wm == DisplayServer.WINDOW_MODE_WINDOWED:
		var p: PackedStringArray = str(s.window_size).split("x")
		if p.size() == 2:
			var want := Vector2i(p[0].to_int(), p[1].to_int())
			if want.x >= 640 and want.y >= 360 and DisplayServer.window_get_size() != want:
				DisplayServer.window_set_size(want)
				var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
				DisplayServer.window_set_position(scr.position + (scr.size - want) / 2)

# ---------------------------------------------------------------- key bindings
static func _kb_events(action: String) -> Array:
	var out: Array = []
	if not InputMap.has_action(action): return out
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton: out.append(e)
	return out

## remember how the game set each action up, before any of the player's bindings go on
static func capture_defaults() -> void:
	preload("res://scripts/pad.gd").ensure_actions()
	for b in BINDS:
		for a in b[2]:
			if not _defaults.has(a) and InputMap.has_action(a): _defaults[a] = _kb_events(a).map(func(e): return enc(e))

static func enc(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		return "k:%d" % (k.physical_keycode if k.physical_keycode != 0 else k.keycode)
	if e is InputEventMouseButton: return "m:%d" % (e as InputEventMouseButton).button_index
	return ""

static func dec(s: String) -> InputEvent:
	if s.begins_with("k:"):
		var k := InputEventKey.new(); k.physical_keycode = s.substr(2).to_int() as Key; return k
	if s.begins_with("m:"):
		var m := InputEventMouseButton.new(); m.button_index = s.substr(2).to_int() as MouseButton; return m
	return null

static func name_of(code: String) -> String:
	if code == "": return "-"
	if code.begins_with("m:"):
		var b := code.substr(2).to_int()
		return { 1: "LMB", 2: "RMB", 3: "MMB", 4: "WHEEL UP", 5: "WHEEL DOWN", 6: "WHEEL LEFT", 7: "WHEEL RIGHT", 8: "MOUSE 4", 9: "MOUSE 5" }.get(b, "MOUSE %d" % b)
	var pk := code.substr(2).to_int() as Key
	var shown := pk
	if DisplayServer.get_name() != "headless": shown = DisplayServer.keyboard_get_keycode_from_physical(pk)
	var n := OS.get_keycode_string(shown if shown != KEY_NONE else pk)
	return { "Escape": "ESC", "Space": "SPACE", "Shift": "SHIFT", "Ctrl": "CTRL", "Alt": "ALT", "Enter": "ENTER", "Tab": "TAB",
		"Backspace": "BKSP", "CapsLock": "CAPS", "Up": "UP", "Down": "DOWN", "Left": "LEFT", "Right": "RIGHT" }.get(n, n.to_upper())

## the two slots a row shows now
static func slots(row: String) -> Array:
	if keys.has(row): return keys[row]
	var a: String = _row(row)[2][0]
	var cur: Array = (_defaults.get(a, _kb_events(a).map(func(e): return enc(e))) as Array).duplicate()
	while cur.size() < 2: cur.append("")
	return cur.slice(0, 2)

static func _row(row: String) -> Array:
	for b in BINDS: if b[0] == row: return b
	return ["", "", []]

## the key name for a prompt ("E", "SHIFT"...), or `fallback` when nothing is bound / unknown
static func label(action: String, fallback: String) -> String:
	for b in BINDS:
		if action in b[2]:
			var sl := slots(b[0])
			return name_of(sl[0]) if sl[0] != "" else (name_of(sl[1]) if sl[1] != "" else fallback)
	return fallback

## put `code` on `row` slot `slot`. Another row using it gets this row's old key in its place (a swap).
## Returns the label of the row it was taken from, or "".
static func bind(row: String, slot: int, code: String) -> String:
	var mine := slots(row).duplicate()
	var old: String = mine[slot]
	var from := ""
	if code != "":
		for b in BINDS:
			var other: Array = slots(b[0]).duplicate()
			for i in 2:
				if other[i] == code and not (b[0] == row and i == slot):
					if b[0] == row: mine[i] = old
					else: other[i] = old; keys[b[0]] = other; _push(b[0])
					from = b[1]
	mine[slot] = code
	keys[row] = mine
	_push(row)
	return from

static func reset_keys() -> void:
	var rows := keys.keys()
	keys.clear()
	for r in rows: _push(r)

## write a row's slots onto its actions (keeping their controller events)
static func _push(row: String) -> void:
	for a in _row(row)[2]:
		if not InputMap.has_action(a): continue
		for e in _kb_events(a): InputMap.action_erase_event(a, e)
		var sl: Array = keys[row] if keys.has(row) else _defaults.get(a, [])
		for c in sl:
			var e := dec(c)
			if e: InputMap.action_add_event(a, e)

static func apply_keys() -> void:
	capture_defaults()
	(load("res://scripts/level/pad497/pad497.gd") as Script).untangle()   # pad497: no key on two actions
	for r in keys: _push(r)

static func load_keys(cf: ConfigFile) -> void:
	keys.clear()
	if not cf.has_section("keys"): return
	for r in cf.get_section_keys("keys"):
		var v = cf.get_value("keys", r, [])
		if v is Array and v.size() == 2 and _row(r)[0] != "": keys[r] = [str(v[0]), str(v[1])]

static func save_keys(cf: ConfigFile) -> void:
	for r in keys: cf.set_value("keys", r, keys[r])
