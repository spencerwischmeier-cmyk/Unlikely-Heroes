extends RefCounted
## cam496 (`--no-cam496` = off; PC / web, the phone build is not touched): second round on the follow camera in tight places.
##  1. body414's "after a drop the boom comes straight back out" (drop_ease) counted its 1.5 s on the wall clock. A pause, a hitch
##     or a test stepping the rig itself made it any number of camera frames long. now() is the rig's own clock. And with the pivot
##     already against (or in) a solid its clear check sees nothing, so it pushed the lens out through it: blind() stops that.
const Device := preload("res://scripts/device.gd")
const C495 := preload("res://scripts/level/cam495/cam495.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam496") and not Device.phone()

## seconds the rig has been stepped (call once per rig step)
static func now(rig: Node3D, dt: float) -> float:
	if not ON: return Time.get_ticks_msec() * 0.001
	var t: float = float(rig.get_meta(&"c496_t", 0.0)) + dt
	rig.set_meta(&"c496_t", t)
	return t

## the boom's casts start in contact: they report a clear way whatever is there
static func blind(rig: Node3D) -> bool:
	return ON and not C495._touch(rig, rig.pitch_node.global_position, 0.16).is_empty()
