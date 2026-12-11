extends Node
## On-screen touch controls for phones and tablets (installed by main.gd like every system).
##
## Left side: a floating move stick (put a thumb down anywhere on the left and push).
## Right side: drag anywhere to look; buttons for JUMP (jetpack in the air, hold to glide), FIRE
## (drag while holding it to aim), DASH, MELEE, USE (swing hooks, talk to Gizmart), the weapon button
## (tap: next weapon, hold and slide: weapon wheel), PING (Dodger Ping, once unlocked; a ring shows its charge)
## and pause. A light aim assist pulls the view toward
## the bot nearest the crosshair while FIRE is held.
##
## Everything goes through the normal input actions, so the rest of the game doesn't know about touch.
## Shows on touch devices (see device.gd), or as soon as the screen is touched.

const Device := preload("res://scripts/device.gd")
const C24 := preload("res://scripts/combat24.gd")
const HD := preload("res://scripts/ui/hud_draw.gd")

const LOOK_SENS := 0.0058          # radians per screen unit dragged
const STICK_R := 118.0
const HOLD_WHEEL := 0.28           # seconds on the weapon button before the wheel opens
const ASSIST_CONE := 0.16          # radians off the crosshair that aim assist reaches
const ASSIST_RANGE := 70.0
const MIN_TAP := 0.07              # seconds a button stays pressed however quick the tap (see _touch_up)

var layer := CanvasLayer.new()
var pad := Control.new()
var enabled := false
var in_cutscene := false

# stick
var stick_id := -1
var stick_origin := Vector2.ZERO
var stick_vec := Vector2.ZERO
# look (a free drag, or the finger holding FIRE)
var look_ids := {}                  # touch index -> last position
# buttons: id -> { label, actions, pos (offset from a corner), corner, r, held (touch index or -1), t, hold }
var buttons := {}
var touch_btn := {}                 # touch index -> button id
var wheel_open := false
var last_size := Vector2.ZERO
var subs_ctl: Control
var subs_base := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer.layer = 40
	add_child(layer)
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	layer.add_child(pad)
	_add("jump", "JUMP", ["jump"], Vector2(-122, -142), Vector2(1, 1), 74)
	_add("fire", "FIRE", ["fire"], Vector2(-300, -222), Vector2(1, 1), 82)
	_add("dash", "DASH", ["dash"], Vector2(-128, -328), Vector2(1, 1), 54)
	_add("melee", "HIT", ["melee"], Vector2(-462, -112), Vector2(1, 1), 52)
	_add("use", "USE", ["hook", "interact"], Vector2(-300, -400), Vector2(1, 1), 48)
	_add("weapon", "GUN", [], Vector2(-470, -300), Vector2(1, 1), 50)
	_add("ping", "PING", ["dodger_ping"], Vector2(-140, -462), Vector2(1, 1), 42)
	_add("pause", "II", ["pause"], Vector2(-52, 178), Vector2(1, 0), 32)
	_add("close", "BACK", ["dash"], Vector2(-120, -140), Vector2(1, 1), 60)
	Game.cutscene_started.connect(func(_id): in_cutscene = true; _release_all())
	Game.cutscene_finished.connect(func(_id): in_cutscene = false)
	if Device.touch(): _enable()
	else: pad.visible = false
	if OS.get_cmdline_user_args().has("--touch-selftest"): _selftest.call_deferred()
	if OS.get_cmdline_user_args().has("--touch-selftest=fire"): _selftest_fire.call_deferred()
	if OS.get_cmdline_user_args().has("--touch-selftest=shop"): _selftest_shop.call_deferred()

## Debug: `-- --touch=1 --touch-selftest` drives the on-screen pad with fake touches (stick forward, then
## DASH held down) at the slide-under sign on the viaduct and prints whether Vesk slid under it, then quits.
func _selftest() -> void:
	while Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 90:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var p = Game.player
	p.global_position = Vector3(-2.1, 0.1, 52); p.velocity = Vector3.ZERO; p.face_yaw = 0.0; Game.cam.yaw = 0.0
	for i in 20:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var to_screen := pad.get_global_transform_with_canvas()
	var s := pad.size
	var stick0 := Vector2(250, s.y - 230)
	_fake_touch(0, to_screen * stick0, true)
	_fake_drag(0, to_screen * (stick0 + Vector2(0, -110)))
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.25): return
	_fake_touch(1, to_screen * _btn_pos(buttons.dash), true)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.35): return
	var held_ok := Input.is_action_pressed("dash")
	var slid: bool = p.sliding
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.3): return
	_fake_touch(1, to_screen * _btn_pos(buttons.dash), false)
	_fake_touch(0, to_screen * stick0, false)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.8): return
	var z: float = p.global_position.z
	var ok := held_ok and slid and z > 63.4 and not Input.is_action_pressed("dash")
	print("[touch-selftest] %s  dash held=%s slid=%s end z=%.1f (sign ends at 63.1)" % ["PASS" if ok else "FAIL", held_ok, slid, z])
	get_tree().quit()

## Debug: `-- --touch=1 --touch-selftest=fire` checks the FIRE button with the weapon secondaries: a tap
## whose press and release land in the same frame still fires (Thump Lobber), a second quick tap sets off the
## Airburst, and holding FIRE on the Arc Lancer then letting go fires the Vent Lance. Prints PASS/FAIL, quits.
func _selftest_fire() -> void:
	while Game.player == null or Game.combat == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 90:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var c = Game.combat
	var to_screen := pad.get_global_transform_with_canvas()
	var fire_at: Vector2 = to_screen * _btn_pos(buttons.fire)
	Game.cam.pitch = 0.25   # lob upward so the bomb stays in the air
	for id in ["thump_lobber"]: Game.unlock(id); c.wdata[id].ammo = c.max_ammo(id)
	c.equip("thump_lobber")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.4): return
	var ammo0: int = c.wdata.thump_lobber.ammo
	var ab0: int = c.airbursts
	_fake_touch(3, fire_at, true); _fake_touch(3, fire_at, false)   # press + release inside one frame
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.35): return
	var tap_fired: bool = c.wdata.thump_lobber.ammo < ammo0
	_fake_touch(3, fire_at, true); _fake_touch(3, fire_at, false)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.2): return
	var burst: bool = c.airbursts > ab0
	c.equip("arc_lancer")
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.4): return
	var v0: int = c.vents
	_fake_touch(3, fire_at, true)
	var w := 0.0
	while w < 8.0 and not (c.secondary_state().ready and c.heat > 0.6):   # (a margin over the vent heat)
		await get_tree().process_frame; w += get_process_delta_time()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.1): return
	_fake_touch(3, fire_at, false)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.3): return
	var vent: bool = c.vents > v0
	if not vent: print("[touch-selftest] lancer heat %.2f held %.2f waited %.1f s ready %s" % [c.heat, c.fire_held, w, c.secondary_state().ready])
	var ok := tap_fired and burst and vent and not Input.is_action_pressed("fire")
	print("[touch-selftest] fire %s  quick tap fired=%s airburst=%s vent lance=%s" % ["PASS" if ok else "FAIL", tap_fired, burst, vent])
	get_tree().quit()

## Debug: `-- --touch=1 --touch-selftest=shop --rich` opens the first Gizmart and taps its rows the way a
## phone does (mouse events emulated from touch): one tap only picks a row, a second tap buys it, a drag
## across a row never buys. Prints PASS/FAIL and quits.
func _selftest_shop() -> void:
	while Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 60:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var g: Node = Game.main.get_node_or_null("Gizmart")
	if g == null or g.kiosks.is_empty(): print("[touch-selftest] shop FAIL  no kiosk"); get_tree().quit(); return
	Game.add_nuts(5000)
	g._open(0, false)
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var rows: Array = g.rows.filter(func(r): return not Game.has(r.id))
	if rows.size() < 2: print("[touch-selftest] shop FAIL  needs two unowned rows"); get_tree().quit(); return
	var vp := get_viewport()
	var tap := func(b: Control, move := Vector2.ZERO):
		var at: Vector2 = b.get_global_rect().get_center()
		var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; vp.push_input(m, true)
		var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = at; e.global_position = at
		vp.push_input(e, true)
		if move != Vector2.ZERO:
			var m2 := InputEventMouseMotion.new(); m2.position = at + move; m2.global_position = at + move; m2.button_mask = MOUSE_BUTTON_MASK_LEFT
			m2.relative = move; vp.push_input(m2, true)
		var u: InputEventMouseButton = e.duplicate(); u.pressed = false; vp.push_input(u, true)
	var a: Dictionary = rows[0]; var b: Dictionary = rows[1]
	tap.call(a.button)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var picked_only := not Game.has(a.id)
	tap.call(a.button)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var bought := Game.has(a.id)
	tap.call(b.button, Vector2(0, 40))   # a drag (scrolling)
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	tap.call(b.button, Vector2(0, -40))
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var drag_safe := not Game.has(b.id)
	# the real shop pauses the game: its BACK button must still show and close it
	g._close()
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	g._open(0, true)
	for i in 10:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var back_shown := _visible_buttons().has("close")
	var to_screen := pad.get_global_transform_with_canvas()
	_fake_touch(5, to_screen * _btn_pos(buttons.close), true)
	for i in 4:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_fake_touch(5, to_screen * _btn_pos(buttons.close), false)
	for i in 4:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var back_closes: bool = g.open_i < 0 and not get_tree().paused
	if not back_closes: g._close()
	var ok := picked_only and bought and drag_safe and back_shown and back_closes
	print("[touch-selftest] shop %s  first tap picks only=%s second tap buys=%s drag never buys=%s paused BACK shown=%s closes=%s" % ["PASS" if ok else "FAIL", picked_only, bought, drag_safe, back_shown, back_closes])
	get_tree().quit()

func _fake_touch(i: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = at; e.pressed = down
	_input(e)   # straight into the pad handler (headless runs have no window to route screen events)

func _fake_drag(i: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = at
	_input(e)

func _add(id: String, label: String, actions: Array, pos: Vector2, corner: Vector2, r: float) -> void:
	buttons[id] = { label = label, actions = actions, pos = pos, corner = corner, r = r, held = -1, t = 0.0, hold = false }

func _enable() -> void:
	if enabled: return
	enabled = true
	Device.set_touch(true)
	pad.visible = true
	# taps also arrive as emulated mouse clicks (so menus work); keep those from firing or dashing
	for a in ["fire", "dash"]:
		if not InputMap.has_action(a): continue
		for ev in InputMap.action_get_events(a):
			if ev is InputEventMouseButton: InputMap.action_erase_event(a, ev)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_make_room_in_hud()

## the HUD's weapon panel, level-up card and toasts sit where the right thumb goes: move them clear
func _make_room_in_hud() -> void:
	var hud = Game.hud
	if hud == null: return
	for n in ["weapon", "wstrip"]:
		var c = hud.get(n) if n in hud else null
		if not (c is Control): continue
		var w: float = c.offset_right - c.offset_left
		c.anchor_left = 0.5; c.anchor_right = 0.5
		c.offset_left = -w * 0.5 + 20.0; c.offset_right = w * 0.5 + 20.0
	# the level-up card sat bottom right (under FIRE / DASH): top centre, under the wave counter
	var lv = hud.get("lvup") if "lvup" in hud else null
	if lv is Control:
		lv.anchor_left = 0.5; lv.anchor_right = 0.5; lv.anchor_top = 0.0; lv.anchor_bottom = 0.0
		lv.offset_left = -260.0; lv.offset_right = 300.0; lv.offset_top = 140.0; lv.offset_bottom = 310.0
	# toasts stack down the right edge: keep them left of the pause button and at most two deep so they
	# stop above PING / USE (Dodger Ping, side jobs and upgrades all toast)
	var tb = hud.get("toast_box") if "toast_box" in hud else null
	if tb is Control:
		tb.offset_left = -552.0; tb.offset_right = -130.0
		if "toast_max" in hud: hud.toast_max = 2
	var subs = hud.get("subs") if "subs" in hud else null
	if subs is Control: subs_ctl = subs; subs_base = Vector2(subs.offset_top, subs.offset_bottom)

## during play, subtitles sit higher to clear the weapon panel; in cutscenes they go back to the bottom
func _place_subs() -> void:
	if subs_ctl == null or not is_instance_valid(subs_ctl): return
	var lift := 150.0 if _mode() == "play" else 0.0
	subs_ctl.offset_top = subs_base.x - lift; subs_ctl.offset_bottom = subs_base.y - lift

## which buttons show right now
func _mode() -> String:
	# Gizmart pauses the game while it is open: its BACK button has to show then (it was hidden: no way out on touch)
	if get_tree().paused and not in_cutscene and _shop_open(): return "shop"
	if in_cutscene or get_tree().paused: return "off"
	if Game.input_locked: return "shop"
	if Game.player == null: return "off"
	return "play"

func _visible_buttons() -> Array:
	match _mode():
		"play": return ["jump", "fire", "dash", "melee", "use", "weapon", "pause"] + (["ping"] if _ping_on() else [])
		"shop": return ["close"]
	return []

var _shop_node: Node
func _shop_open() -> bool:
	if _shop_node == null or not is_instance_valid(_shop_node):
		_shop_node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	return _shop_node != null and int(_shop_node.get("open_i")) >= 0

## systems/dodger_ping.gd, once Dodger is flying with Vesk
var _ping_node: Node
func _ping() -> Node:
	if _ping_node == null or not is_instance_valid(_ping_node):   # looked up once, not several times a frame
		_ping_node = Game.main.get_node_or_null("DodgerPing") if Game.main else null
	return _ping_node

func _ping_on() -> bool:
	var p := _ping()
	return p != null and p.has_method("is_unlocked") and p.is_unlocked()

func _btn_pos(b: Dictionary) -> Vector2:
	var s := pad.size
	var safe := 34.0   # keep clear of rounded corners and notches
	return Vector2(b.corner.x * s.x, b.corner.y * s.y) + b.pos + Vector2(-safe if b.corner.x > 0.5 else safe, 0)

# ------------------------------------------------------------------ input
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if not enabled: _enable()
	if not enabled: return
	# browsers can't lock the pointer on phones; the camera must only turn from our look drags
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if e is InputEventScreenTouch:
		var p: Vector2 = _to_pad(e.position)
		if e.pressed: _touch_down(e.index, p)
		else: _touch_up(e.index)
	elif e is InputEventScreenDrag:
		_touch_move(e.index, _to_pad(e.position))

func _to_pad(p: Vector2) -> Vector2:
	return pad.get_global_transform_with_canvas().affine_inverse() * p

func _touch_down(i: int, p: Vector2) -> void:
	var mode := _mode()
	if mode == "off": return
	for id in _visible_buttons():
		var b: Dictionary = buttons[id]
		if b.held == -1 and p.distance_to(_btn_pos(b)) < b.r * 1.22:
			b.held = i; b.t = 0.0; b.hold = false; b.down_ms = Time.get_ticks_msec(); b.serial = int(b.get("serial", 0)) + 1
			touch_btn[i] = id
			_press_button(id, true)
			if id == "fire": look_ids[i] = p
			get_viewport().set_input_as_handled()
			pad.queue_redraw()
			return
	if mode != "play": return
	var s := pad.size
	if p.x < s.x * 0.42 and p.y > s.y * 0.18 and stick_id == -1:
		stick_id = i; stick_origin = p; stick_vec = Vector2.ZERO
		get_viewport().set_input_as_handled()
	elif p.x >= s.x * 0.42:
		look_ids[i] = p
		get_viewport().set_input_as_handled()
	pad.queue_redraw()

func _touch_move(i: int, p: Vector2) -> void:
	if i == stick_id:
		var d := p - stick_origin
		# the stick follows a thumb that slides past its edge, so it never feels stuck
		if d.length() > STICK_R:
			stick_origin = p - d.normalized() * STICK_R
			d = p - stick_origin
		stick_vec = d / STICK_R
		_apply_stick()
		get_viewport().set_input_as_handled()
	if look_ids.has(i) and not wheel_open:
		var d: Vector2 = p - look_ids[i]
		look_ids[i] = p
		var cam = Game.cam
		drag_acc += d
		# cam57 (`--no-cam57`): tiny drags are a touch finer, quick flicks a little faster (up to x1.4)
		var gain := 1.0
		if cam and "c57" in cam and cam.c57: gain = 0.85 if d.length() < 2.0 else 1.0 + 0.4 * clampf((d.length() - 6.0) / 30.0, 0.0, 1.0)
		d *= gain
		if cam and "yaw" in cam:
			cam.yaw -= d.x * LOOK_SENS
			cam.pitch = clampf(cam.pitch - d.y * LOOK_SENS * 0.8 * (-1.0 if cam.invert_y else 1.0), -0.7, 0.55)
			cam.look_idle = 0.0
		get_viewport().set_input_as_handled()
	pad.queue_redraw()

func _touch_up(i: int) -> void:
	if i == stick_id:
		stick_id = -1; stick_vec = Vector2.ZERO; _apply_stick()
	look_ids.erase(i)
	if touch_btn.has(i):
		var id: String = touch_btn[i]
		touch_btn.erase(i)
		var b: Dictionary = buttons[id]
		b.held = -1
		if id == "weapon":
			if wheel_open: _action("weapon_wheel", false); wheel_open = false
			elif b.t < HOLD_WHEEL: _tap("weapon_next")
		else:
			# a quick tap can start and end inside one frame (the browser hands both over together), and the
			# game polls held buttons in physics (FIRE, the glide): keep it down for a moment so it still lands
			# (a tap-again Airburst, a short burst). A new press of the same button cancels the late release.
			var held_s := (Time.get_ticks_msec() - int(b.get("down_ms", 0))) / 1000.0
			if held_s >= MIN_TAP or not is_inside_tree():
				_press_button(id, false)
			else:
				var ser: int = b.serial
				get_tree().create_timer(MIN_TAP - held_s, true, false, true).timeout.connect(func():
					if b.serial == ser and b.held == -1: _press_button(id, false))
	pad.queue_redraw()

func _press_button(id: String, on: bool) -> void:
	for a in buttons[id].actions: _action(a, on)

func _apply_stick() -> void:
	var v := stick_vec.limit_length(1.0)
	# a small dead zone, then full range
	var m := clampf((v.length() - 0.12) / 0.88, 0.0, 1.0)
	v = v.normalized() * m if m > 0.0 else Vector2.ZERO
	_axis("move_right", "move_left", v.x)
	_axis("move_back", "move_forward", v.y)

func _axis(pos_a: String, neg_a: String, v: float) -> void:
	if v > 0.0: Input.action_press(pos_a, v); Input.action_release(neg_a)
	elif v < 0.0: Input.action_press(neg_a, -v); Input.action_release(pos_a)
	else: Input.action_release(pos_a); Input.action_release(neg_a)

## press or release an action as a real event, so code listening in _input sees it too
func _action(a: String, on: bool) -> void:
	if not InputMap.has_action(a): return
	var ev := InputEventAction.new(); ev.action = a; ev.pressed = on; ev.strength = 1.0 if on else 0.0
	Input.parse_input_event(ev)

func _tap(a: String) -> void:
	_action(a, true)
	get_tree().create_timer(0.06, true, false, true).timeout.connect(func(): _action(a, false))

func _release_all() -> void:
	for i in touch_btn.keys(): _touch_up(i)
	stick_id = -1; stick_vec = Vector2.ZERO; _apply_stick()
	look_ids.clear()
	if wheel_open: _action("weapon_wheel", false); wheel_open = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and enabled: _release_all()

# ------------------------------------------------------------------ per frame
var _pad_sig := 0
func _process(dt: float) -> void:
	if not enabled: return
	var mode := _mode()
	pad.visible = mode != "off"
	_place_subs()
	if mode != "play" and (stick_id != -1 or not look_ids.is_empty()):
		stick_id = -1; stick_vec = Vector2.ZERO; _apply_stick(); look_ids.clear()
	# buttons that vanished (a menu opened) let go of their actions
	var vis := _visible_buttons()
	for i in touch_btn.keys():
		if not vis.has(touch_btn[i]): _touch_up(i)
	var wb: Dictionary = buttons.weapon
	if wb.held != -1:
		wb.t += dt / maxf(Engine.time_scale, 0.05)
		if not wheel_open and wb.t >= HOLD_WHEEL:
			wheel_open = true; _action("weapon_wheel", true)
	if buttons.fire.held != -1 and mode == "play": _aim_assist(dt)
	if pad.size != last_size: last_size = pad.size
	# redraw only when what the pad shows changes (or now and then), not every frame: phones need the time
	var held := []
	for k in buttons: held.append(buttons[k].held)
	var sig := hash([mode, snappedf(_ping().frac(), 0.02) if _ping_on() else -1.0, Game.player != null and Game.player.is_on_floor(), stick_id, stick_vec, held, pad.size, wheel_open, _visible_buttons()])
	if sig != _pad_sig or Engine.get_process_frames() % 10 == 0:
		_pad_sig = sig; pad.queue_redraw()

## pull the view gently toward the bot closest to the crosshair
var drag_acc := Vector2.ZERO        # look drag since the last assist step (combat24)
var assist_bot: Node3D = null       # the bot the assist pulls toward (combat24)
var assist_free := 0.0              # combat24: > 0 after a drag away from the bot, no pull
var assist_los_t := 0.0
var assist_los := true
func _aim_assist(dt: float) -> void:
	var cam = Game.cam
	if cam == null or not cam.has_method("aim_dir"): return
	var st: float = cam.assist_strength if "assist_strength" in cam else 1.0   # settings: off / low / full / strong
	if st <= 0.0: return
	if C24.assist_break: _aim_assist24(dt, cam, st); return
	var from: Vector3 = cam.camera.global_position
	var fwd: Vector3 = cam.aim_dir()
	var best: Node3D = null
	var best_a := ASSIST_CONE * (1.3 if st > 1.0 else 1.0)
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.is_in_group("dead") or not b.has_method("center"): continue
		var to: Vector3 = b.center() - from
		var dist := to.length()
		if dist > ASSIST_RANGE or dist < 1.0: continue
		var a := fwd.angle_to(to)
		if a < best_a: best_a = a; best = b
	if best == null: return
	var to2: Vector3 = (best.center() - from).normalized()
	var want_yaw := atan2(to2.x, to2.z)   # the rig looks along (sin yaw, cos yaw)
	var want_pitch := asin(clampf(to2.y, -1.0, 1.0))
	var k := 1.0 - exp(-6.0 * st * dt)
	cam.yaw += angle_difference(cam.yaw, want_yaw) * k
	cam.pitch = lerpf(cam.pitch, clampf(want_pitch, -0.7, 0.55), k * 0.6)

## combat24 (`--no-assist-break`): the bot nearest the crosshair, nearer bots weighing more (as on the pad), the
## one already pulled toward kept unless another is clearly closer to the crosshair; no pull toward a bot behind a
## wall; and a drag away from the bot lets go of it for 0.3 s so the thumb wins straight away.
func assist_pick(cam) -> Node3D:
	var from: Vector3 = cam.camera.global_position
	var fwd: Vector3 = cam.aim_dir()
	var st: float = cam.assist_strength if "assist_strength" in cam else 1.0
	var best: Node3D = null
	var best_a := ASSIST_CONE * (1.3 if st > 1.0 else 1.0)
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or not b.has_method("center"): continue
		var to: Vector3 = b.center() - from
		var dist := to.length()
		if dist > ASSIST_RANGE or dist < 1.0: continue
		var a := fwd.angle_to(to)
		if a > best_a: continue
		a *= clampf(dist / 12.0, 0.6, 1.0)
		if b == assist_bot: a -= 0.025
		if a < best_a: best_a = a; best = b
	return best

func _aim_assist24(dt: float, cam, st: float) -> void:
	var drag := drag_acc; drag_acc = Vector2.ZERO
	var best := assist_pick(cam)
	if best != assist_bot: assist_bot = best; assist_los_t = 0.0; assist_free = 0.0
	if best == null: return
	var from: Vector3 = cam.camera.global_position
	assist_los_t -= dt
	if assist_los_t <= 0.0:
		assist_los_t = 0.1
		var q := PhysicsRayQueryParameters3D.create(from, best.center()); q.collision_mask = 1
		if Game.player: q.exclude = [Game.player.get_rid()]
		assist_los = get_viewport().get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if not assist_los: return
	var to2: Vector3 = (best.center() - from).normalized()
	var want_yaw := atan2(to2.x, to2.z)
	var dy := angle_difference(cam.yaw, want_yaw)
	# the drag turns the view by -drag.x * LOOK_SENS: away from the bot when that has the other sign to dy
	# (as a turn rate, so it doesn't depend on the frame rate: 0.3 rad/s is a slow, deliberate drag)
	if absf(drag.x) * LOOK_SENS > 0.3 * dt and -drag.x * dy < 0.0: assist_free = 0.3
	assist_free -= dt
	if assist_free > 0.0: return
	var want_pitch := asin(clampf(to2.y, -1.0, 1.0))
	var k := 1.0 - exp(-6.0 * st * dt)
	cam.yaw += dy * k
	cam.pitch = lerpf(cam.pitch, clampf(want_pitch, -0.7, 0.55), k * 0.6)

# ------------------------------------------------------------------ drawing
func _draw_pad() -> void:
	var mode := _mode()
	if mode == "off": return
	var font: Font = HD.head_font()
	if mode == "play":
		# the stick: faint where it will appear, solid while a thumb is on it
		var s := pad.size
		var base := stick_origin if stick_id != -1 else Vector2(250, s.y - 230)
		var a := 0.55 if stick_id != -1 else 0.22
		pad.draw_circle(base, STICK_R, Color(0.08, 0.1, 0.18, a * 0.6))
		pad.draw_arc(base, STICK_R, 0, TAU, 64, Color(1, 1, 1, a), 3.0, true)
		var knob := base + stick_vec.limit_length(1.0) * STICK_R
		pad.draw_circle(knob, 50, Color(1, 1, 1, a * 0.9))
	var on_ground: bool = Game.player != null and Game.player.is_on_floor()
	for id in _visible_buttons():
		var b: Dictionary = buttons[id]
		var c := _btn_pos(b)
		var held: bool = b.held != -1
		var col := Color(1.0, 0.78, 0.25) if id == "fire" else Color(1, 1, 1)
		if id == "ping": col = Color(0.62, 1.0, 0.35) if _ping().frac() >= 1.0 else Color(0.6, 0.66, 0.6)
		pad.draw_circle(c, b.r, Color(0.08, 0.1, 0.18, 0.55 if held else 0.32))
		pad.draw_arc(c, b.r, 0, TAU, 48, Color(col, 0.95 if held else 0.6), 4.0 if held else 2.5, true)
		if held: pad.draw_circle(c, b.r * 0.82, Color(col, 0.22))
		if id == "ping": pad.draw_arc(c, b.r + 6, -PI / 2, -PI / 2 + TAU * _ping().frac(), 40, Color(0.62, 1.0, 0.35, 0.85), 4.0, true)
		var label: String = b.label
		if id == "jump" and not on_ground: label = "JET"
		if id == "weapon" and wheel_open: label = "PICK"
		var fs := int(clampf(b.r * 0.42, 18, 34))
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		pad.draw_string(font, c + Vector2(-w * 0.5, fs * 0.36), label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color(col, 0.95 if held else 0.8))
