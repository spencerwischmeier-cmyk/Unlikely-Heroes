extends Node
## pad495: how level 1 plays on a PS5 pad. `--no-pad495` = off. PC tier only (mouse, keys and touch are unchanged).
## Measured with pad495_probe.gd (`--pad495-probe`: synthetic joypad events). Found, and what this does:
##  - SWING  with the right stick at rest the camera swung in behind the run at 1.2 x the angle off, at any angle. The run is
##           steered from the camera, so the angle never closed: holding the stick to the side ran Vesk round a 4.5 m circle
##           with the view turning at 107 deg/s (straight back but for a hair: 200 deg/s). Now it is capped (SWING_MAX),
##           eases in, and is only a slow drift for a run back toward the lens.
##  - SETTINGS  AUTO-CENTER CAMERA off did nothing on a pad, and STICK DEAD ZONE did nothing for the look stick
##           (stick270 reads the raw stick with its own dead zone). Both work now; 20 % is still stick270's tuned feel.
##  - WHEEL  picking a weapon with the right stick turned the view too (the mouse's pick never did). The view holds while the
##           wheel is open, and until the stick comes back (LET_GO at most) once it closes.
##  - R3     swung the view behind Vesk but kept it staring at the floor or the sky. It levels as well, and a push on the look stick
##           takes over at once.
##  - HOLD   a held d-pad or stick moved one row in every menu list and one notch on the scrolling pages (MOVES is 1940 px
##           long). Held, lists now step on (never wrapping round) and pages scroll; the right stick scrolls pages too.
##  - BENCH  Gizmart's bench read only the left stick. The d-pad works there as in the shop.
##  - RUMBLE a wall kick and a perfect landing get a light tick, like rail and hook catches (through rumble424's director).
##  - WORDS  the first fight's banner said "F to swing" with a pad in hand (the objective under it said SQUARE), and the
##           objective's one-line chip cut the button off ("(SQUARE to sw..."). Both name the button now.
## Aim assist is untouched.
const Device := preload("res://scripts/device.gd")
const Pad := preload("res://scripts/pad.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-pad495") and Device.tier() == "pc"

const SWING_K := 1.2         # per second of the angle off, as before (the small-angle feel)
const SWING_MAX := 0.7       # rad/s (40 deg/s)
const BACK := 0.3            # share of it left for a run back toward the lens (12 deg/s)
const LEVEL := -0.08         # camera_rig's resting pitch
const LET_GO := 0.35         # s
const FIRST := 0.4           # s held before a list steps on
const EVERY := 0.11          # s between steps
const SCROLL := 900.0        # px/s, a held page

# ---------------------------------------------------------------- camera (camera_rig.gd, pad_watch.gd)
## radians to add to the yaw this tick: `off` = angle from the view to the run, `idle` = s since the last look push
static func swing(off: float, idle: float, speed: float, dt: float) -> float:
	var a := absf(off)
	var w := minf(a * SWING_K, SWING_MAX) * lerpf(1.0, BACK, smoothstep(deg_to_rad(100.0), deg_to_rad(150.0), a))
	w *= 1.0 - smoothstep(deg_to_rad(170.0), deg_to_rad(178.0), a)      # (straight at the lens: no flipping between left and right)
	return signf(off) * w * smoothstep(0.5, 1.1, idle) * minf(1.0, (speed - 3.0) / 4.0) * dt

## stick270's inner dead zone, scaled by the STICK DEAD ZONE setting (0.15 = the action dead zone at the default 20 %)
static func inner(v: float) -> float:
	return v * InputMap.action_get_deadzone("look_left") / 0.15 if ON else v

static var _held := 0.0      # > 0: the look stick still belongs to the weapon wheel
## the look stick (x, y, ramp), zero while it is picking a weapon
static func look(v: Vector3, dt: float) -> Vector3:
	if not ON: return v
	if Game.combat and Game.combat.wheel_open: _held = LET_GO; return Vector3(0, 0, 1)
	if _held <= 0.0: return v
	_held -= dt
	if v.x == 0.0 and v.y == 0.0: _held = 0.0
	return Vector3(0, 0, 1)

## R3's swing: the player took the stick again
static func pushing() -> bool:
	return ON and Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down")).length() > 0.1

static func tick(weak: float, strong: float, dur: float) -> void:
	if ON: Pad.rumble(weak, strong, dur)

## bench_screen.gd: a movement key / left stick press, or the d-pad
static func nav(move: String, ui: String) -> bool:
	return Input.is_action_just_pressed(move) or (ON and Pad.using and Input.is_action_just_pressed(ui))

## hud.gd: how wide the objective's chip text may be; one that ends in its buttons gets room for them
static func chip_w(text: String) -> float:
	return 540.0 if ON and text.ends_with(")") else 400.0

# ---------------------------------------------------------------- held d-pad / stick in menus
var M: Node
var G: Node
var dir := 0
var t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_dt: float) -> void:
	var dt := minf(get_process_delta_time() / maxf(Engine.time_scale, 0.01), 0.05)
	if M == null or not is_instance_valid(M): M = get_tree().root.find_child("Menus", true, false)
	if G == null or not is_instance_valid(G): G = get_tree().root.find_child("Gizmart", true, false)
	var st: String = str(M.state) if M else ""
	var shop: bool = G != null and int(G.open_i) >= 0 and not (G.bench and G.bench.visible)
	if not Pad.using or (st == "" and not shop) or (M and not M.listening.is_empty()): dir = 0; return
	var page: ScrollContainer = M.moves_scroll if st == "moves" else (M.progress_scroll if st == "progress" else null)
	if page:
		var r := Input.get_axis("look_up", "look_down")
		if absf(r) > 0.1: _scroll(page, r * SCROLL * 1.4 * dt)
	var d := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	if d != dir: dir = d; t = 0.0; _part = 0.0; return
	if d == 0: return
	t += dt
	if t < FIRST: return
	if page: _scroll(page, d * SCROLL * dt); return
	t -= EVERY
	_step(d)

var _part := 0.0
func _scroll(p: ScrollContainer, px: float) -> void:
	_part += px
	var n := int(_part)
	_part -= n
	p.scroll_vertical += n

## one row on, as the d-pad would; stops at the ends of the list
func _step(d: int) -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not f.is_visible_in_tree(): return
	var n := f.find_valid_focus_neighbor(SIDE_BOTTOM if d > 0 else SIDE_TOP)
	if n == null or n == f or (n.global_position.y - f.global_position.y) * d <= 0.0: return
	n.grab_focus()
