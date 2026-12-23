extends Node
## i674: the middle of the picture stays clear in a fight (PC tier only; `--no-i674` = as before). Measured with i674_log.gd.
##   banner   the area and boss cards (DOCK PLAZA, JUMP THE JIB) hang under the wave count, over the middle, not in it
##   words    the words and numbers that pop off a bot (SHELL SMASH!, 24) are sized in the world, so one beside the lens filled up
##            to a third of the middle: they never draw taller than CAP of the screen, fade where the lens runs into them, and
##            two words in the same place stand one above the other. The same word said again there takes the old one's place
##   pins     the find pins of a Ping sent in a fight draw small and faint, without their distance, where they cross the middle
##   ammo     LOW AMMO stands under the crosshair for LOW_T seconds, not until the next refill (the weapon panel and the red arc
##            beside the crosshair keep saying it); EMPTY and OVERHEAT stay, the gun does nothing then
const Device := preload("res://scripts/device.gd")
const BANNER_Y := 150.0        # the card's top, was 286 (of 900)
const CAP := 0.034             # of the screen's height
const MID := Rect2(0.32, 0.28, 0.36, 0.44)
const LOW_T := 2.5
static var ON := not OS.get_cmdline_user_args().has("--no-i674")
static var _live: Array = []   # [label, its own pixel_size, is it a word, gave way to the same word]
static var _low := ["", 0]     # weapon that is low, ms when it got low

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()
static func banner_y() -> float: return BANNER_Y if on() else 286.0

## a1047 (`--no-a1047`): at LARGE a long card reached the corner of a long, open objective. While both are up it hangs just under that
## one, and stays there until it goes. `card`: what the objective last drew when it was open, in its own units.
static var card := Rect2()
static var _low_card := false
static var A1047: bool = not OS.get_cmdline_user_args().has("--no-a1047")
static func settle(h: CanvasLayer) -> void:
	if not on() or not A1047: return
	if h.banner_t <= 0.0: _low_card = false
	var y := BANNER_Y
	if h.banner_t > 0.0 and preload("res://scripts/level/a11y497/a11y497.gd").big():
		var b: Control = h.banner; var k: float = b.scale.y; var o: Control = h.objective
		var under: float = o.offset_top + card.end.y * o.scale.y + 8.0 - 10.0 * k      # (the card starts 10 down in its panel)
		if not _low_card and h.obj_text != "" and h.obj_k < 1.0 and under > BANNER_Y:
			_low_card = h.root.size.x * 0.5 - h.banner_w() * 0.5 * k < o.offset_left + card.end.x * o.scale.x + 8.0
		if _low_card: y = maxf(y, under)
	if not is_equal_approx(h.banner.offset_top, y): h.banner.offset_top = y; h.banner.offset_bottom = y + 150.0

## true while the LOW AMMO plate may stand under the crosshair for weapon `id`
static func low_plate(id: String) -> bool:
	if not on(): return true
	if _low[0] != id: _low = [id, Time.get_ticks_msec()]
	return Time.get_ticks_msec() - int(_low[1]) < LOW_T * 1000.0
static func not_low(id: String) -> void:
	if _low[0] == id: _low = ["", 0]

## a find pin at screen point `p` gives way: it stands in the middle while a fight is on
static func pin_yields(p: Vector2, vs: Vector2) -> bool:
	if not on() or Game.hud == null or Game.hud.get("h93") == null or not Game.hud.h93.in_combat(): return false
	return Rect2(MID.position * vs, MID.size * vs).has_point(p)

## combat.gd made a word or a number
static func popped(l: Label3D, word: bool) -> void:
	if not on(): return
	_live.append([l, l.pixel_size, word, false])

func _ready() -> void:
	process_priority = 150      # after the camera rig
	_live.clear()

func _process(_dt: float) -> void:
	if _live.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	_live = _live.filter(func(e): return is_instance_valid(e[0]) and not (e[0] as Label3D).is_queued_for_deletion())
	if cam == null: return
	var per_m := 1.0 / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))      # share of the screen's height that 1 m takes at 1 m
	var placed: Array = []
	for e in _live:
		var l: Label3D = e[0]
		var d := -(cam.global_transform.affine_inverse() * l.global_position).z
		l.transparency = clampf((1.8 - d) / 1.0, 0.0, 1.0)
		l.visible = true
		if d <= 0.8 or e[3]: l.visible = false; continue
		l.pixel_size = minf(e[1], CAP * d / per_m / l.font_size)
		if not e[2]: continue
		# a word goes above the older words it would cover
		var em := l.font_size * l.pixel_size * per_m / d
		var h := em * 1.35
		var w := em * 0.62 * l.text.length()
		var p := cam.unproject_position(l.global_position) / get_viewport().get_visible_rect().size.y
		if _again(l, p, w, h, cam): e[3] = true; l.visible = false; continue
		var y := p.y
		for q: Rect2 in placed:
			if absf(q.get_center().x - p.x) < (q.size.x + w) * 0.5 and absf(q.get_center().y - y) < (q.size.y + h) * 0.5: y = q.position.y - h * 0.5
		l.offset.y = (p.y - y) / em * l.font_size
		placed.append(Rect2(p.x - w * 0.5, y - h * 0.5, w, h))

## the same word popped again on top of this one (WEAK POINT! on every shot): the newer one is enough
func _again(l: Label3D, p: Vector2, w: float, h: float, cam: Camera3D) -> bool:
	for i in range(_live.size() - 1, -1, -1):
		var o: Label3D = _live[i][0]
		if o == l: return false
		if o.text != l.text or cam.is_position_behind(o.global_position): continue
		var q := cam.unproject_position(o.global_position) / get_viewport().get_visible_rect().size.y
		if absf(q.x - p.x) < w and absf(q.y - p.y) < h * 1.5: return true
	return false
