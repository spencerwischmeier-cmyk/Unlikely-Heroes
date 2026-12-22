extends RefCounted
## a11y217: what the accessibility settings missed in the new effects (2026-12-10).
## Reduced flashing (Game.calm()): a bot's white hit flash jumped 0 -> 2 emission in one frame and back in
## 0.125 s, so steady fire strobed it at the fire rate (Game.glow's limiter never saw it: enemy.gd, cranebot.gd and
## crew_barricade.gd write the value straight). Reduced, the flash is a soft warm-up instead: it eases up to at
## most HIT_CAP and fades slowly, so a stream of hits reads as a steady glow. The eyes only tint a little toward
## white. With flashing ON nothing changes. `--no-a11y217` turns it off.

const HIT_CAP := 0.6     # reduced: brightest hit glow (ON peaks at 2.0, boss 1.5)
const RISE := 5.0        # reduced: emission gained per second
const FALL := 2.2        # reduced: emission lost per second
const EYE_K := 0.3       # reduced: how far the eyes go toward white

static var off := OS.get_cmdline_user_args().has("--no-a11y217")

static func on() -> bool:
	return not off and Game.calm()

## The hit glow for bot `b` this tick: `full` is what flashing ON shows (flash * 2, the boss flash * 1.5).
static func hit_glow(b: Object, full: float, dt: float) -> float:
	if not on(): return full
	var cur: float = b.get_meta(&"a217_g", 0.0)
	var want := minf(full, HIT_CAP)
	var v := minf(want, cur + RISE * dt) if want > cur else maxf(want, cur - FALL * dt)
	if v != cur: b.set_meta(&"a217_g", v)
	return v

## How far the eyes flash toward white.
static func eye_k(flash: float) -> float:
	return flash * preload("res://scripts/level/a11y495/a11y495.gd").eye_k(EYE_K) if on() else flash
