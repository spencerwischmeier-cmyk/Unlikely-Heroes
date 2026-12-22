extends RefCounted
## beat505 (PC): the frame rate has no cap, so above about 100 frames a second every script was asked more often than anyone can
## see. Scripts that only decide or fade things (camera cover checks, sound mix, lamp breath, drifting smoke) run every
## other frame there, with the time saved up: they get the same steps as at 50 fps or more, half of them on odd frames and half on even ones.
## At 95 fps and below nothing changes. Nothing that moves near the player, and no gameplay, belongs here.
## A script whose own work counts frames (get_process_frames() % n) can't use it: it would only see odd or even ones.
## `--no-beat505` = off. `--beat505-log`: calls and skips every 10 s.
const Device := preload("res://scripts/device.gd")
static var ON: bool = Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-beat505")
static var LOG: bool = OS.get_cmdline_user_args().has("--beat505-log")
## who is who (key): 0 cam187, 1 mix233, 2 lights226, 3 walla376, 4 audio_director, 5 traffic's smoke puffs

static var _acc: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
static var _frame := -1
static var _avg := 1.0 / 60.0
static var _fast := false
static var _n: PackedInt64Array = [0, 0]

## the time to step by, or -1 when it is not this script's turn
static func step(key: int, dt: float) -> float:
	if not ON: return dt
	var f := Engine.get_process_frames()
	if f != _frame:
		_frame = f
		if Engine.time_scale > 0.01:      # (a hit-stop slows dt, not the frames)
			_avg = lerpf(_avg, dt / Engine.time_scale, 0.05)
			_fast = _avg < (0.0105 if _fast else 0.0098)
	_acc[key] += dt
	if LOG: _log(f)
	if _fast and (f + key) % 2 == 1: _n[1] += 1; return -1.0
	var out := _acc[key]
	_acc[key] = 0.0
	return out

static var _said := -1
static func _log(f: int) -> void:
	_n[0] += 1
	if f % 1440 == 0 and f != _said: _said = f; print("[beat505] %.0f fps, fast %s: %d calls, %d skipped" % [1.0 / _avg, _fast, _n[0], _n[1]]); _n = [0, 0]
