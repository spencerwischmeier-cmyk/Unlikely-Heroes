extends RefCounted
## o621 (2026-12-22, `--no-o621` = off): what the 120 Hz physics tick spends on the scenery. At 60 fps two ticks run for each
## drawn frame. The physics engine's own step is cheap (phys303); the tick is script, and part of it moved things twice for one
## picture or asked again what can't have changed. Cut here:
##   stuck497      its fillers were each checked with both the solids they stand between, 24 a tick. Now every solid is
##                 looked at once: a breakable crate as often as before, anything else (it never moves by design) every half second
##   snag320_live  each fight cover is asked every 4th tick (33 ms); its filler's layer and Vesk's mask are written only when they change
##   craft452      the far airships are placed once a drawn frame, not twice (docks/anim.gd already moves them so)
##   docks/anim    forklifts, trolleys and jib cranes: once a drawn frame when Vesk is FAR or more away
##   level_skyharbor, mast_fx, side_jobs   hook rings, turbines, dish, wind socks, mast sprockets, job tokens and arrows: once a drawn frame
##   rail_bar      a bar that has finished swinging is left alone
## Lifts, belts and their riders, gusts, pads, hazards and everything Vesk can touch still run every tick.
## `--o621-check` looks at the old rule beside the new one and prints the differences every 10 s.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o621")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o621-check")
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const FAR2 := 30.0 * 30.0        # past this a tick of a forklift's drive is under a pixel

static var _n := {}
static var _t := 0
static var _dt := {}              # owner's instance id -> seconds since its last visual step

## Seconds of visual motion `o` has to step in this tick: `dt` when off, else 0 on every tick but a drawn frame's first,
## and there everything since the last one
static func step(o: Object, dt: float) -> float:
	if not ON: return dt
	var id := o.get_instance_id()
	var s: float = _dt.get(id, 0.0) + dt
	var now := P193.first_step(-id)          # (its own key: docks/anim.gd asks under its plain id)
	_dt[id] = 0.0 if now else s
	return s if now else 0.0

## (--o621-check) `same`: the old way gives the same
static func count(what: String, same: bool) -> void:
	var c: Array = _n.get_or_add(what, [0, 0])
	c[0] += 1
	if not same: c[1] += 1
	var now := Time.get_ticks_msec()
	if now - _t > 10000:
		_t = now
		print("[o621-check] ", ", ".join(_n.keys().map(func(k): return "%s %d of %d differ" % [k, _n[k][1], _n[k][0]])))
