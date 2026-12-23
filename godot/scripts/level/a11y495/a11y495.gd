extends RefCounted
## a11y495: the accessibility options against everything in the level on 2026-12-21. `--no-a11y495` turns it all off.
## Defaults (FLASHING ON, every HOLD / TOGGLE row on HOLD) play and look exactly as before.
##   FLASHING LIGHTS REDUCED   fast blinks that a11y217 / a11y440 had not reached (fight tells written straight to a material,
##                             square waves Game.glow's limiter only made smaller, on / off visibility blinks). Every tell keeps
##                             its colour, place and timing: it rises steadily or swells at SLOW rad/s instead of blinking.
##   HOLD / TOGGLE             a11y495_hold.gd: FIRE, AIM, WEAPON WHEEL and HOVER can each be a press instead of a hold.
##   KEY REMAPPING             the shop's CHOOSE / BUY hints name the keys as bound (hint signs are left as they are).
## Census: `--a11y495-log` (a11y495_probe.gd).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-a11y495")
const SLOW := 5.0        # rad/s, 0.8 swells a second: reduced, the fastest a tell may pulse (the usual limit is 3 flashes a second)

static func calm() -> bool:
	return ON and Game.calm()

## sin(t * w); reduced, never faster than SLOW
static func wave(t: float, w: float) -> float:
	return sin(t * (minf(w, SLOW) if calm() else w))

## i678 (`--no-i678` leaves it out): three quick flickers that still ran with flashing reduced: the cable junction's coils
## (10 a second), the mast's neon letters (23) and the ripple in a shot's or rocket's tail (9.5)
static var _i678: bool = not OS.get_cmdline_user_args().has("--no-i678")
static func still678() -> bool:
	return _i678 and calm()

## an on / off blink; reduced, it stays on
static func blink(on: bool) -> bool:
	return on or calm()

## a square blink's speed; reduced, `slow` (0 = a still pattern: a jammed breaker's strip shows every other bulb, not a color alone)
static func rate(r: float, slow: float) -> float:
	return slow if calm() else r

## per-frame random flicker 0..1; reduced, its average
static func flicker() -> float:
	return 0.5 if calm() else randf()

## a Roller's fuse, k 0 -> 1 as it burns: the blink between `lo` and `hi`; reduced, one steady climb
static func fuse(is_on: bool, k: float, lo: float, hi: float) -> float:
	if calm(): return lerpf(lo, hi, clampf(k, 0.0, 1.0))
	return hi if is_on else lo

## a scrap fire's light (chaos.gd); reduced, the same average breathing slowly
static func fire(t: float, ph: float) -> float:
	if calm(): return 0.75 + 0.1 * sin(t * 1.7 + ph) * sin(t * 1.1 + ph * 2.0)
	return 0.75 + 0.25 * sin(t * 13.0 + ph) * sin(t * 7.3 + ph * 2.0) + 0.1 * sin(t * 31.0 + ph)

## the white pop where a shot lands (fx59.gd), once per shot; reduced, dimmer (the sparks still show the hit)
static func pop_e(e: float) -> float:
	return e * 0.4 if calm() else e

## the gun's muzzle flash (weapon_feel.gd, once a shot after muzzle385 set its colors); reduced, dimmed like the shot pop.
## The materials are the flash's own; the full color is kept on each, so it comes back when the setting does.
static func muzzle(f: Dictionary) -> void:
	for part in [f.core, f.a, f.b]:
		var m := (part as MeshInstance3D).material_override as StandardMaterial3D
		if m == null or not (calm() or m.has_meta(&"a495_full")): continue
		if not m.has_meta(&"a495_full"): m.set_meta(&"a495_full", m.albedo_color)
		var c: Color = m.get_meta(&"a495_full")
		var k := pop_e(1.0)
		m.albedo_color = Color(c.r * k, c.g * k, c.b * k, c.a)

## a1047 (`--no-a1047`): and the short lamp that lights the floor and Vesk beside that flash; it blinked in full at the fire rate
static var _a1047: bool = not OS.get_cmdline_user_args().has("--no-a1047")
static func muzzle_lamp(e: float) -> float:
	return pop_e(e) if _a1047 else e
## a shot lamp's stutter, how far it dims (react167.gd, 14 a second); reduced, one dip that fades back
static func stutter(low: bool) -> float:
	return 0.5 if calm() else (0.85 if low else 0.15)

## how far a bot's eyes go white on a hit (a11y217's share): a stream of hits still flashed them at the fire rate
static func eye_k(share: float) -> float:
	return 0.0 if ON else share

## a full-screen white-out's strength (cutscenes.gd's reduced share)
static func whiteout(a: float) -> float:
	return a * 0.35 if calm() else a

# ---------------------------------------------------------------- keys as bound
## the names of these actions' keys, "/" between them, or `default` while none was rebound
static func keys(rows: Array, default: String) -> String:
	var P := preload("res://scripts/pc_settings.gd")
	if not ON or not rows.any(func(r): return P.keys.has(r)): return default
	return "/".join(rows.map(func(r): return P.label(r, "-")))
