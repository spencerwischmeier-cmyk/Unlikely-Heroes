extends Node
## a672 (2026-12-22): the city's sound follows its lights. atmos501 darkens the far districts when the panic begins and
## brings them back one by one after the Crane Bot; the sound of the city stayed the same all along. Now, from atmos501's
## own state (so the two can't drift apart):
##   loss()   how dark the city is around Vesk, 0..1: each district's dark windows, near districts counting for more.
##   beds     the area beds that are town and machinery sink with it (SHARE: the plaza most; the gardens' birds and the
##            mast's wind not at all), up to BED_DIP dB, and rise as each district's wave comes through.
##   hum      the far city's hum sinks up to HUM_DIP dB in the outage and ends HUM_UP dB fuller than before once the
##            city is back (atmos497's busier streets).
##   events   the first districts to fail are heard: a dull thump and a machine winding down, from their side. In quiet
##            moments of the panic a flickering district crackles now and then. After the boss each district that comes
##            back starts up from its own side, with lamps clicking on along its wave.
##   trams    need power: no far tram while it is dark around here, and sound495's far city is rarer in the outage and
##            busier once it is over.
##   outro    the recovery ran its 4 minutes from the boss's fall, and the outro takes the first 2.5 to 3 of them: whoever
##            watched it came back to a city that had already recovered. The clock (atmos497's, which the lights, the
##            smoke and the traffic share) now waits while a cutscene plays, so the lights and the sound come back around the player.
## Before the panic begins nothing differs. A Continue on a finished save has the full city at once, without the events.
## Existing sounds only. Events but the thump wait for a talking cast, are dropped if they get late, and keep quiet in the boss fight.
## PC only (needs atmos501). `--no-a672` = off; `--a672-log` = prints; `--a672-probe=<tsv>` = a672_probe.gd.
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a672")
static var inst: Node = null

const SHARE := { "plaza": 1.0, "terrace": 0.8, "yard": 0.7, "junkyard": 0.4, "docks": 0.4, "gardens": 0.0, "mast": 0.0 }
const BED_DIP := 6.0
const HUM_DIP := 10.0
const HUM_UP := 5.0
const FULL_HIT := 0.45           # atmos501's hardest-hit district: this share of its windows dark
const FAR := 26.0                # m from the ear, on the district's side, where its events play
const THUMP := "thump_launch"
const LATE := 6.0                # s an event may wait for a voice line (a lamp's click: CLICK_LATE, it belongs to its wave)
const CLICK_LATE := 0.6

var L
var log_on := OS.get_cmdline_user_args().has("--a672-log")
var stats := { fail = 0, back = 0, clicks = 0, crackle = 0, dropped = 0, trams = 0 }
var dark := 0.0                  # eased loss() at the ear
var full := 0.0                  # eased 0..1: how much of the city is back after the boss
var _a: Node
var _per: Array = []             # per district: [affected windows]
var _tick := 0.0
var _state := ""
var _seen := {}                  # district -> true: its return has been heard
var _due: Array = []             # {at, late, n, d, db, pitch, side, stat}
var _t := 0.0
var _crackle := 30.0
var _boss := false
var _rng := RandomNumberGenerator.new()      # own numbers: the level's draws stay as they were

static func usable() -> bool:
	return ON and not Device.phone()

# ------------------------------------------------------------------ one-line hooks (0 / as before without this node)
## audio_director _update_beds: dB on an area's bed
static func bed_db(area: String) -> float:
	return -BED_DIP * inst.dark * float(SHARE.get(area, 0.0)) if inst != null else 0.0

## audio_director _update_world: dB on the far city's hum
static func hum_db() -> float:
	return HUM_UP * inst.full - HUM_DIP * inst.dark if inst != null else 0.0

## sound495: a one-shot that needs power, while it is dark around here
static func silent(n: String) -> bool:
	if inst == null or inst.dark < 0.25 or not (n == "os_tram" or n == "s495_city_2"): return false
	inst.stats.trams += 1
	return true

## sound495 _city: the wait until the next sound of the far city
static func city_wait(s: float) -> float:
	return s * (1.0 + 0.8 * inst.dark - 0.3 * inst.full) if inst != null else s

## atmos497: how fast the recovery's clock runs
static func recovery_rate() -> float:
	return 0.0 if inst != null and Game.input_locked else 1.0

# ------------------------------------------------------------------
func _ready() -> void:
	inst = self
	_rng.randomize()
	Game.boss_started.connect(func(n: String): if n == "CRANE BOT": _boss = true)
	Game.boss_defeated.connect(func(n: String): if n == "CRANE BOT": _boss = false)

func _exit_tree() -> void:
	if inst == self: inst = null
	if log_on: print("[a672] ", stats)

func _process(dt: float) -> void:
	_t += dt
	_tick -= dt
	if _tick > 0.0: return
	var step := 0.25 - _tick; _tick = 0.25
	if _a == null or not is_instance_valid(_a):
		_a = L.get_node_or_null("Atmos501") if L else null
		return
	if (_a.get("_d") as Array).is_empty() or Game.player == null or not is_instance_valid(Game.player): return
	if _per.is_empty(): _sort()
	var st: String = _a.get("_state")
	if st != _state: _changed(_state, st)
	var ear := _ear()
	var snap := st == "end" and full == 0.0 and dark == 0.0        # a finished save: the whole city at once
	dark = move_toward(dark, loss(ear), step * 0.25)
	full = 1.0 if snap else move_toward(full, _back(ear, st), step * 0.1)
	if st == "back": _returns(ear)
	if st == "out": _crackles(step)
	_play_due(ear)

func _sort() -> void:
	for d in _a.get("_d"): _per.append([])
	for w in _a.get("_w"): (_per[int(w.d)] as Array).append(w)

func _ear() -> Vector3:
	var d = Snd.director
	return d.listen_pos if d != null and is_instance_valid(d) else (Game.player as Node3D).global_position

func centre(i: int) -> Vector3:
	var sw: Node3D = _a.get("_a496").get("_sw")
	return sw.global_transform * ((_a.get("_d") as Array)[i].c as Vector3)

## how much of district i is out: 0 lit, 1 = as dark as the hardest-hit one gets
func out_of(i: int) -> float:
	var ws: Array = _per[i]
	if ws.is_empty(): return 0.0
	var s := 0.0
	for w in ws: s += float(w.out)
	return s / ws.size() * clampf(float((_a.get("_d") as Array)[i].hit) / FULL_HIT, 0.0, 1.0)

func _near(ear: Vector3, f: Callable) -> float:
	var s := 0.0; var n := 0.0
	for i in _per.size():
		var c := centre(i)
		var k := 1.0 / maxf(400.0, Vector2(c.x - ear.x, c.z - ear.z).length_squared())
		s += k * float(f.call(i)); n += k
	return s / n if n > 0.0 else 0.0

func loss(ear: Vector3) -> float:
	return _near(ear, out_of)

func _back(ear: Vector3, st: String) -> float:
	if st == "end": return 1.0
	if st != "back": return 0.0
	return _near(ear, func(i): return 1.0 if float((_a.get("_d") as Array)[i].wave_t) >= 0.0 else 0.0)

# ------------------------------------------------------------------ events
func _changed(was: String, st: String) -> void:
	_state = st
	if log_on: print("[a672] %.1f s: atmos501 '%s' -> '%s'" % [_t, was, st])
	if st != "out": return
	# the three hardest-hit districts fail one after another inside the 8 s in which their windows go
	var ids := range(_per.size())
	ids.sort_custom(func(a, b): return out_of_full(a) > out_of_full(b))
	for k in mini(3, ids.size()):
		var at := 0.8 + 2.6 * k
		_add(at, THUMP, ids[k], 5.0, 0.5, 0.0, "fail")
		_add(at + 0.15, "s83_gen_start", ids[k], 7.0, 0.55, 0.0, "")

func out_of_full(i: int) -> float:
	return float((_a.get("_d") as Array)[i].hit)

func _returns(_ear_at: Vector3) -> void:
	var ds: Array = _a.get("_d")
	for i in ds.size():
		if float(ds[i].wave_t) < 0.0 or _seen.has(i): continue
		_seen[i] = true
		_add(0.0, "s83_gen_start", i, 9.0, 0.85, 0.0, "back")
		for k in 3: _add(0.9 + 1.6 * k, "s83_lamp_on", i, 5.0, 0.8, (k - 1) * 0.25, "clicks")     # along the wave (5 s)

func _crackles(step: float) -> void:
	_crackle -= step
	if _crackle > 0.0: return
	var d = Snd.director
	if d == null or d.combat or _boss or Snd.talking() or Game.input_locked: _crackle = 4.0; return
	_crackle = _rng.randf_range(28.0, 60.0)
	var fl: Array = []
	for i in _per.size():
		for w in _per[i]: if int(w.kind) == 2 and float(w.out) >= 1.0: fl.append(i); break
	if not fl.is_empty(): _add(0.0, "hz_short_zap", fl[_rng.randi() % fl.size()], 3.0, 0.7, 0.0, "crackle")

func _add(wait: float, n: String, i: int, db: float, pitch: float, side: float, stat: String) -> void:
	_due.append({ at = _t + wait, late = _t + wait + (CLICK_LATE if stat == "clicks" else LATE), n = n, d = i, db = db, pitch = pitch, side = side, stat = stat })

func _play_due(ear: Vector3) -> void:
	if _due.is_empty(): return
	var shut: bool = _boss or Game.input_locked
	var talk: bool = Snd.talking()
	var busy: bool = preload("res://scripts/level/a693/a693.gd").fight()     # a693: not over a fight
	var keep: Array = []
	for e in _due:
		if _t < float(e.at): keep.append(e); continue
		if shut or ((talk or busy) and e.n != THUMP):      # (the thump is all below the voices, and the first line starts as the lights go)
			if _t < float(e.late): keep.append(e)
			else: stats.dropped += 1
			continue
		var c := centre(int(e.d))
		var a := atan2(c.z - ear.z, c.x - ear.x) + float(e.side)
		var ok: bool = AE.play3(e.n, ear + Vector3(cos(a) * FAR, 5.0, sin(a) * FAR), float(e.db), float(e.pitch), 0.04, 0.0)
		if ok and String(e.stat) != "": stats[e.stat] += 1
		if log_on: print("[a672] %.1f s: %s district %d%s" % [_t, e.n, int(e.d), "" if ok else " (not played)"])
	_due = keep
