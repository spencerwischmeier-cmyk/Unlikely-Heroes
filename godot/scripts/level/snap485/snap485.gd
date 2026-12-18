extends RefCounted
## snap485 (`--no-snap485`): the swing camera's pivot through the low part of a first arc, where Vesk dips under the edge of
## the deck he swung off (docks, gardens, mast; k ~0.32-0.45).
## Measured (swing380 probe with `--swing380-ticks`, each lens jump > 0.45 m put down to a cause): the
## lens jumps that are the camera's own come from one place. feel18's _safe_pivot cuts the pivot sideways to his head when
## the deck edge comes between; swing471 slides that cut at 12 m/s, but only while the slid spot is clear. swing380 lets the
## drawn pivot drop at 12 m/s at the same time, so after a tick or two the sliding spot drops into the deck's top, is no
## longer clear, and swing471 falls back to the whole cut: a 0.5-1.4 m pivot jump in one tick.
## Here, when that happens, the pivot keeps last tick's height (or rises up to 0.1 m a tick, MAX_UP in all, where it would
## skim the deck top), so it slides out past the edge over the deck first and drops after, for at most MAX_HOLD s.
## Otherwise as before. Yaw, pitch, aim and the swing itself are not touched. Cost: his chest is hidden behind the deck
## edge a few ticks longer on those swings (docks unseen 310 -> 394 swing ticks over 27 attempts, ~3 ticks each).
## The other probe "snaps" were not the camera (swing380_probe: --swing380-tickcam, --swing380-yaw-rate).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-snap485")
const MAX_HOLD := 0.2
const MAX_UP := 0.4              # how far a hold may lift the pivot in all
static var stats := { held = 0, gave_up = 0 }
static var _q: PhysicsShapeQueryParameters3D = null

## swing471.pivot's fallback: cand is the slid spot (not clear at the height swing380 would draw it), g the cut.
static func hold(rig: Node3D, cand: Vector3, g: Vector3, y_use: float, dt: float) -> Vector3:
	if not ON: return g
	var f := Engine.get_physics_frames()
	var y_prev: float = rig.global_position.y
	if y_prev <= y_use + 0.001: return g
	if f - int(rig.get_meta(&"s485_last", -100)) > 1: rig.set_meta(&"s485_from", f); rig.set_meta(&"s485_up", 0.0)   # a new hold
	if float(f - int(rig.get_meta(&"s485_from", f))) / Engine.physics_ticks_per_second > MAX_HOLD:
		stats.gave_up += 1; return g
	var y := INF
	for up: float in [0.0, 0.1, 0.2]:   # a pivot skimming the deck top may rise a little (at most 0.1 m a tick, 12 m/s)
		if up > 0.0 and float(rig.get_meta(&"s485_up", 0.0)) + up > MAX_UP: break
		if _clear(rig, Vector3(cand.x, y_prev + up, cand.z)): y = y_prev + up; break
	if y == INF: return g
	if y > y_prev: rig.set_meta(&"s485_up", float(rig.get_meta(&"s485_up", 0.0)) + y - y_prev)
	rig.set_meta(&"s485_last", f)
	if rig.has_meta(&"s380_piv"):   # swing380's drop ease then keeps this height this tick
		rig.set_meta(&"s380_piv", y + preload("res://scripts/level/swing380/swing380.gd").PIV_EASE * dt)
	stats.held += 1
	return Vector3(cand.x, y, cand.z)

## the same clear test as swing471 (a 0.2 m ball, level geometry, the rig's own excludes)
static func _clear(rig: Node3D, at: Vector3) -> bool:
	if _q == null:
		_q = PhysicsShapeQueryParameters3D.new(); _q.collision_mask = 1
		var s := SphereShape3D.new(); s.radius = 0.2; _q.shape = s
	_q.transform = Transform3D(Basis(), at)
	var ex = rig.get("_ex")
	if ex != null: _q.exclude = ex
	return rig.get_world_3d().direct_space_state.intersect_shape(_q, 1).is_empty()
