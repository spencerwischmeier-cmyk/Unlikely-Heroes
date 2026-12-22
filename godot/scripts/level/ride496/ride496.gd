extends RefCounted
## ride496: the Tow Line lift is really back at Pier C after a reset. `--no-ride496` = off. Probe: ride496_probe.gd.
## setpieces.gd put the lift back with `body.position = a`. The lift is an AnimatableBody3D synced to physics: its node
## keeps its old position until the next physics step has run, so the very next line of code that moved it on from
## `body.position` (the park, the boarding wait) started from the old place and undid the reset. After a knockout that
## happened every time: the lift stayed out over the sky and flew home at 14 m/s while Vesk stood where its deck should
## have been. For HOLD ticks after a reset the code now reads the pier instead.
static var ON := not OS.get_cmdline_user_args().has("--no-ride496")
const HOLD := 3

static func snapped(m: Dictionary) -> void:
	if not ON: return
	m["_snap496"] = HOLD
	m["_pk391"] = true; m["_pv391"] = Vector3.ZERO      # ridefeel391's park step: at rest

## where the lift is, for code that moves it on from there
static func at(m: Dictionary) -> Vector3:
	var k: int = m.get("_snap496", 0)
	if k > 0:
		m["_snap496"] = k - 1
		return m.a
	return (m.body as Node3D).position
