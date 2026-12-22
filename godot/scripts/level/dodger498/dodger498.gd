extends RefCounted
## dodger498 (`--no-dodger498` = off): Dodger on a City Run (roam496, free roam after the boss). His calm spot over Vesk's shoulder
## swung across the next ring, close to the lens or out of the picture on every turn of a course. While a run's clock is going he
## flies his fight spot instead (dodger235: beside Vesk, on the side away from the crosshair, inside the picture), with dodger497's
## quicker follow, no trips off (dodger495), and the next ring is something to stay off. The hooks only ask: running(), extra().
static var ON := not OS.get_cmdline_user_args().has("--no-dodger498")
const CITY := "res://scripts/level/roam496/roam496.gd"
const RING := 1.0                # m round the ring's middle, where Vesk goes through
static var _city: Script = null
static var _looked := false

static func _run() -> Dictionary:
	if not _looked:
		_looked = true
		if ResourceLoader.exists(CITY): _city = load(CITY)
	if not ON or _city == null or not is_instance_valid(_city.inst): return {}
	return _city.inst.run

## the 3-2-1 and the clock
static func running() -> bool: return _run().get("phase", "") in ["count", "go"]

## the next ring, for dodge464.threats(): [point, radius]
static func extra() -> Array:
	var r := _run()
	if r.get("phase", "") != "go": return []
	var c: Array = _city.course(_city.def(r.id))
	return [[c[int(r.next)].pos, RING]] if int(r.next) < c.size() else []
