extends RefCounted
## s692 (`--no-s692` = off): the last swings that still missed from a press a player can really make.
## Found with the ways-in probe (swing380_probe.gd `--swing495-more --swing501-more --swing495-path`), on batch-149:
##  1. The Hive Grove hook after an air dash or a fast fall (4 cases). swing495 lets go late in the arc (k 0.88-0.95), slow and
##     high, so that he comes down on the grove. It judged that flight with the stick at rest. A player holds forward: player.gd's
##     air control then takes him from 5 m/s back up to a run on the way down, and he flew 5-9 m further, over the far edge (with
##     the stick let go 3 of the 4 land). steer() adds the held stick to swing495's flight, and swing495._pick takes a release that
##     lands with the stick held AND at rest. Only which moment of the same arc lets go changes, never the arc or its speed; if no
##     moment does both, the release is the one swing495 / swing608 picked before.
##  2. The Roof Gardens' second hook after an air dash. The release brought him in over the Vesk-only curb in the station's west gap
##     (late197, there to keep him ON the station) from the outside: he stopped dead against it, slid along and fell. grind315
##     already lets him in past a guard he meets from its outside just off a rail; now also just off a hook. From the inside every
##     guard and curb holds him as before.
## No hook, reach, prompt or speed limit changes.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s692")
const PULL := 2.2 * 0.4   # player.gd's air control after a release (long_jump): this share of the wished velocity per second
const HELD_MARGIN := 1.0   # m inside the far edge the flight with the stick held must come down

## the stick now as a wished velocity (player.gd wish_dir), or zero when it is at rest
static func held(p) -> Vector3:
	return p.wish_dir() if ON and not Game.input_locked else Vector3.ZERO

## one step of player.gd's air control on a predicted flight
static func steer(v: Vector3, wish: Vector3, run: float, dt: float) -> Vector3:
	var h := Vector2(v.x, v.z)
	var cap := maxf(run, h.length())
	h = (h + Vector2(wish.x, wish.z) * PULL * dt).limit_length(cap)
	return Vector3(h.x, v.y, h.y)

## swing608.early's pick (the landing phase whose reach is nearest the middle of the area), nearest first, so that the first one
## that lands is it: most presses then fly one or two level-checked flights instead of up to 35
static func early(base: float, reach: Callable, lands: Callable, near: float, far: float, margin: float) -> float:
	var S608 := preload("res://scripts/level/swing608/swing608.gd")
	if not S608.ON: return base
	var mid := (near + far) * 0.5
	var tries: Array = []
	var kk := base - 0.01
	while kk >= S608.K_EARLY - 0.0001:
		var rk: float = reach.call(kk)
		if rk <= far - margin and rk >= near: tries.append([absf(rk - mid), kk])
		kk -= 0.01
	tries.sort_custom(func(a, b): return a[0] < b[0])
	for t in tries:
		if lands.call(t[1]): return t[1]
	return base
