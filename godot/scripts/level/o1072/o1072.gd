extends RefCounted
## o1072 (`--no-o1072` = as before; PC only): menus that drew themselves anew every frame. The pause page rebuilt its whole card (4 to 5 times what
## the HUD costs in play) only because an emblem bobs and a gear turns, and every button and shop row was drawn again whether it had changed or not.
##  - Pause card: drawn when it opens, while it pops in, when the device in hand changes and once a second. The emblem is a piece of its own that
##    is moved, not redrawn; the turning gear is the only thing drawn every frame.
##  - Menu buttons: only while they change or have the focus (the light sweep), else once a second.
##  - Shop rows: the picked one, and any that slides in or shakes, every frame; the others ROW_HZ times a second, in turn. Their gear turns
##    0.3 radians a second, so a step is under half a pixel.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1072") and Device.tier() == "pc"
const HD := preload("res://scripts/ui/hud_draw.gd")
const REST := 1.0         # s: whatever was missed shows after this long at most
const POP := 0.4          # s: the page's way in (menus.gd open_pause, 0.25 s)
const ROW_HZ := 12.0

static var _emblem: Node2D
static var _gear: Node2D
static var _gear_at := Vector2.INF
static var _gear_col := Color.WHITE
static var _key := []
static var _next := 0.0       # menu clock (ui_t) of the card's next drawing
static var _until := 0.0      # drawn every frame up to here

## the two moving pieces, over the card and under its buttons
static func build(m) -> void:
	if not ON: return
	_emblem = Node2D.new(); _gear = Node2D.new(); _gear_at = Vector2.INF; _next = 0.0; _until = 0.0; _key = []
	m.pause_art.add_child(_emblem); m.pause_art.add_child(_gear)
	_emblem.draw.connect(func() -> void: m._draw_emblem(_emblem, Vector2.ZERO))
	_gear.draw.connect(func() -> void: if _gear_at != Vector2.INF: HD.icon(_gear, "sprocket", _gear_at, 14, _gear_col, 1.0, m.ui_t * 0.8))
	m.pause_art.visibility_changed.connect(func() -> void: _until = m.ui_t + POP; _emblem.queue_redraw())

## where the card leaves room for the gear
static func gear(at: Vector2, col: Color) -> void:
	_gear_at = at; _gear_col = col

## every frame the pause page is up
static func card(m) -> void:
	if not ON or not is_instance_valid(_emblem): m.pause_art.queue_redraw(); return
	_emblem.position = Vector2(56, 46 + sin(m.ui_t * 2.2) * 2.0)
	_gear.queue_redraw()
	var key := [m.ui_dev, Game.player != null and "using_pad" in Game.player and Game.player.using_pad]
	if key == _key and m.ui_t > _until and m.ui_t < _next: return
	_key = key; _next = m.ui_t + REST
	m.pause_art.queue_redraw()

## a menu button in view, its highlight going from `was` to `now`
static func button(b: Button, was: float, now: float, t: float) -> void:
	if ON and was == now and not b.has_focus() and t < float(b.get_meta("o1072", 0.0)): return
	b.set_meta("o1072", t + REST + 0.01 * (b.get_instance_id() % 40))      # not all in one frame
	b.queue_redraw()

## the shop's rows, `open_t` s after it opened
static func rows(shop) -> void:
	var n: int = shop.rows.size()
	if not ON or shop.open_t < 0.5 + 0.07 * n:
		for r in shop.rows: r.button.queue_redraw()
		shop.set_meta("o1072", 0)
		return
	var turn := int(shop.open_t * ROW_HZ * n)
	var from := maxi(int(shop.get_meta("o1072", turn - 1)), turn - n); shop.set_meta("o1072", turn)
	for i in n:
		var b: Button = shop.rows[i].button
		var sel := b.has_focus()
		if sel or bool(b.get_meta("o1072", true)) or shop.shake.has(shop.rows[i].id) or posmod(turn - i, n) < turn - from: b.queue_redraw()
		b.set_meta("o1072", sel)       # one more drawing once the focus has gone
