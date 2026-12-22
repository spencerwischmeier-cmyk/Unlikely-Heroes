extends Node
## pad498 (2026-12-22): swapping between a pad and keyboard / mouse in the middle of play. `--no-pad498` = off, PC only.
##   - One answer to "what is in hand". player.using_pad, Pad.using and menus.ui_dev each had their own rule, so they
##     could disagree. feed() is called by all three _input hooks (and by this node) and the first call for an event
##     sets all three: the very first press, stick push or mouse move switches everything in the same frame.
##   - No flicker. A press on the input that was put down takes over at once. When both are in use (it lost the hand less than
##     QUIET of rest ago, and the other hasn't had RUN presses in a row since) it waits until the other is quiet. A stick push or mouse move takes over only from an input that is quiet. Letting go of a key or button, a
##     key's auto-repeat and a stick that only trembles never count.
##   - What is already on screen changes too: the objective, the banner, cards showing or waiting, the shop's line and
##     the menus' hints are worded again when the device, a binding or the button style changes (`now()`).
const Device := preload("res://scripts/device.gd")
const Pad := preload("res://scripts/pad.gd")
const PCS := preload("res://scripts/pc_settings.gd")
const Mouse266 := preload("res://scripts/level/mouse266/mouse266.gd")
const P499 := preload("res://scripts/level/pad499/pad499.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad498") and Device.tier() == "pc"

# ---------------------------------------------------------------- the device in hand
const QUIET := 400        # ms without use = at rest
const RUN := 3            # presses in a row on one input = the player has moved over to it
const PUSH := 0.3         # a stick / trigger past this counts...
const FRESH := 0.12       # ...once it has moved this far since it last counted (a worn stick's tremble hasn't)
static var dev := 0                    # 0 keyboard and mouse, 1 pad
static var switches := 0               # (probe)
static var _used := [-100000, -100000] # ms each was last used
static var _lost := [-1, -1]           # when the other took over from it (ms), -1 once it has rested since
static var _run := 0                   # presses on the one in hand since the other was last touched
static var _wait := false              # the other one was pressed while the first was busy
static var _push := false              # pad499: a stick was pushed while the mouse or keys were busy
static var _axis := {}                 # stick / trigger axis (int) -> the value that last counted
static var _seen := 0                  # the event already judged this frame
static var _seen_f := -1
static var _menus: WeakRef = null

static func feed(e: InputEvent) -> void:
	var f := Engine.get_process_frames()
	if e.get_instance_id() == _seen and f == _seen_f: return
	_seen = e.get_instance_id(); _seen_f = f
	if e is InputEventJoypadButton:
		if e.pressed: Pad.last_device = e.device; _use(1, true)
	elif e is InputEventJoypadMotion:
		var v: float = e.axis_value; var a: int = e.device * 16 + e.axis
		if absf(v) <= PUSH - FRESH: _axis[a] = 0.0      # (let go: the next push counts)
		elif absf(v) > PUSH and absf(v - float(_axis.get(a, 0.0))) >= FRESH: _axis[a] = v; Pad.last_device = e.device; _use(1, false)
	elif e is InputEventKey:
		P499.key(e)
		if e.pressed and not e.echo: _use(0, true)
	elif e is InputEventMouseButton:
		if e.pressed and e.device != InputEvent.DEVICE_ID_EMULATION: _use(0, true)
	elif P499.mouse(e) if P499.ON else Mouse266.mouse_moved(e): _use(0, false)

static func _use(d: int, press: bool) -> void:
	var t := Time.get_ticks_msec()
	if t - maxi(int(_used[d]), int(_lost[d])) >= QUIET: _lost[d] = -1
	_used[d] = t
	if d == dev:
		if press: _run += 1
		_put()
	elif not press and P499.ON and (t - int(_used[dev]) < QUIET or P499.held(dev)):      # pad499: what is held keeps the hand
		_run = 0; _push = d == 1
	elif t - int(_used[dev]) >= QUIET or (press and (int(_lost[d]) < 0 or _run >= RUN)): _switch(d, press)
	else:
		_run = 0
		if press: _wait = true

static func _switch(d: int, press := false) -> void:
	_lost[dev] = Time.get_ticks_msec()
	dev = d; _wait = false; _push = false; _run = 1 if press else 0; switches += 1
	_put(); reword()

static func _put() -> void:
	Pad.using = dev == 1
	if Game.player != null and "using_pad" in Game.player: Game.player.using_pad = dev == 1
	var m = _menus.get_ref() if _menus != null else null
	if m != null and int(m.ui_dev) != dev:
		m.ui_dev = dev
		var at := [m.moves_scroll.scroll_vertical if m.moves_scroll else 0, m.progress_scroll.scroll_vertical if m.progress_scroll else 0]
		m._refresh_hints()
		_scroll_back.call_deferred(m, at)      # (the lists are built again: stay where the player was reading)

static func _scroll_back(m, at: Array) -> void:
	if not is_instance_valid(m): return
	await m.get_tree().process_frame
	if not is_instance_valid(m): return
	if m.moves_scroll: m.moves_scroll.scroll_vertical = at[0]
	if m.progress_scroll: m.progress_scroll.scroll_vertical = at[1]

## the pad in hand was unplugged
static func unplugged() -> void:
	_axis.clear(); _used[1] = -100000
	if dev == 1: _switch(0)

# ---------------------------------------------------------------- words that follow the device
static var _src := {}      # a finished text -> what it was made from (hint_devices variants, or a Callable that words it again)
static var banner := ""    # the banner's line as it was asked for
const KEEP := 96

static func keep(text: String, from: Variant) -> String:
	if ON and text != "":
		_src.erase(text); _src[text] = from
		if _src.size() > KEEP: _src.erase(_src.keys()[0])
	return text

## `text` as it should read now (the same text when nothing in it depends on the device or a binding)
static func now(text: String) -> String:
	if not ON or not _src.has(text): return text
	var from = _src[text]
	if from is Callable and not from.is_valid(): return text
	var s: String = from.call() if from is Callable else load("res://scripts/level/hint_devices.gd").pick(from)
	return s if s == text else keep(s, from)

## A line already holding button names: `toks` = [Callable giving a name now, ...]. Remembers it with the names cut out.
static func words(text: String, toks: Array) -> String:
	if not ON: return text
	var parts := text; var used := []
	for c: Callable in toks:
		var w: String = c.call()
		if w == "": continue
		var i := _find(parts, w)
		while i >= 0:
			parts = parts.substr(0, i) + char(0xE000 + used.size()) + parts.substr(i + w.length())
			i = _find(parts, w)
		used.append(c)
	return keep(text, _fill.bind(parts, used))

static func _fill(parts: String, toks: Array) -> String:
	for i in toks.size(): parts = parts.replace(char(0xE000 + i), toks[i].call())
	return parts

## where `w` stands as a word of its own ("A" in "Press A again", not in "Again")
static func _find(s: String, w: String) -> int:
	var i := s.find(w)
	while i >= 0:
		var j := i + w.length()
		if (i == 0 or not _letter(s.unicode_at(i - 1))) and (j >= s.length() or not _letter(s.unicode_at(j))): return i
		i = s.find(w, i + 1)
	return -1

static func _letter(c: int) -> bool:
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122)

## the move cards (player.gd _hint): JUMP, DASH and how to steer
static func move_words(p: Node, text: String) -> String:
	return words(text, [steer, p._btn.bind("stick"), p._btn.bind("jump"), p._btn.bind("dash")]) if ON else text

static func steer() -> String:
	if load("res://scripts/level/hint_devices.gd").device() != "kb": return "Push the stick left or right"
	return "Steer left or right (%s / %s)" % [PCS.label("move_left", "A"), PCS.label("move_right", "D")]

static func hook_key() -> String:
	return load("res://scripts/level/prompt291/prompt291.gd").miss_key(dev == 1)

## everything on screen, worded again
static func reword() -> void:
	if not ON: return
	var P496 := load("res://scripts/level/pad496/pad496.gd")
	if P496.ON: P496.refresh()                 # (a card's height depends on the button pictures)
	var hud = Game.hud
	if hud != null and is_instance_valid(hud) and "obj_raw" in hud:
		if hud.obj_raw != "":
			var t: float = hud.obj_t
			hud._set_objective(now(hud.obj_raw), true)
			hud.obj_t = t                       # the same goal in other words: the chip doesn't open again
		if hud.banner_t > 0.0 and banner != "":
			banner = now(banner); hud.banner_sub = hud._touch_words(banner)
		for c in hud.toast_box.get_children(): _card(hud, c)
	var g = Game.main.find_child("Gizmart", true, false) if Game.main != null else null
	if g != null and "info_text" in g: g.info_text = now(g.info_text)
	var m = _menus.get_ref() if _menus != null else null
	if m != null and m.title_info: m.title_info.text = now(m.title_info.text)

static func _card(hud: Node, c: Control) -> void:
	if c.is_queued_for_deletion() or not c.has_meta("raw"): return
	var raw: Array = c.get_meta("raw")
	var fresh := [now(raw[0]), now(raw[1])]
	if fresh == raw: return
	c.set_meta("raw", fresh)
	var tp: Array = hud.T264.toast_parts(hud.head, fresh[0], fresh[1], 342.0)
	var d: Dictionary = c.get_meta("d")
	d.title = tp[0]; d.sub = tp[1]
	c.custom_minimum_size.y = hud.toast_h(tp[1])
	c.queue_redraw()

# ---------------------------------------------------------------- the node
var _who := 0
var _binds := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	_binds = _hash()

func _input(e: InputEvent) -> void: feed(e)

static func _hash() -> int:
	return hash([PCS.keys, Pad.pads, Pad.style])

func _process(_dt: float) -> void:
	if _wait and Time.get_ticks_msec() - int(_used[dev]) >= QUIET: _switch(1 - dev)
	if _push and dev == 0 and Time.get_ticks_msec() - int(_used[0]) >= QUIET and not P499.held(0):
		if P499.stick(): _switch(1)
		else: _push = false
	if _menus == null or _menus.get_ref() == null:
		var m := get_tree().root.find_child("Menus", true, false)
		if m != null and "ui_dev" in m: _menus = weakref(m); if dev == 1: _put()
	if Game.player != null and Game.player.get_instance_id() != _who:      # a new level: the pad is still in hand
		_who = Game.player.get_instance_id()
		if dev == 1: _put()
	var h := _hash()
	if h != _binds: _binds = h; reword()
