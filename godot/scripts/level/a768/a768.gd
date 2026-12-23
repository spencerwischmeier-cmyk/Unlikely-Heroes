extends RefCounted
## a768: FLASHING LIGHTS REDUCED against the 2026-12-22 visuals (`--no-a768` leaves it out; with the setting off nothing changes).
##   Dodger's jets       their brightness and length jumped at random every frame, "angry" pulsed them 7 times a second and
##                       bright bands ran down the plumes 5 a second: now one steady flame that breathes and still leans and sways
##   far billboards      atmos509's flicker (up to 11 changes a second) as a tower loses or regains power: now one even fade
## The searchlights (atmos510: slow sweeps and fades) and the smoke plume (g650: slow noise) never flash. Checks: a768_bench.gd.
const A495 := preload("res://scripts/level/a11y495/a11y495.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a768")

static func still() -> bool:
	return ON and A495.calm()

## a per-frame random value lo..hi; reduced, its middle
static func flicker(lo: float, hi: float) -> float:
	return (lo + hi) * 0.5 if still() else randf_range(lo, hi)

## the angry jets' hard pulses; reduced, the same average swelling slowly
static func roar(t: float) -> float:
	return 1.12 + 0.12 * sin(t * A495.SLOW) if still() else 0.8 + 0.5 * absf(sin(t * 23.0))
