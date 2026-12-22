extends Node
## finds497 (`--no-finds497` = off): the moment a washer or a page is picked up. It pays exactly what it did. Before, the find blinked out
## of the air the frame Vesk came within reach, card, counter, chime, sting and voice all fell in that one frame, and Dodger did the same
## loop and one of three lines for each of 17 washers.
##   POP      it hops up out of its place, spinning up, then flies to Vesk's chest and is caught (UP + FLY s) with a small spark
##   CHIME    at the touch as before, a step higher for each washer already found in that area; a soft tick as it lands
##   COUNT    the HUD number, its little jump and the card come as it lands, not before it (the find itself is saved at the touch)
##   DODGER   one spoken reaction an area, and no line twice in a save: LINES has as many as level 1 has areas. If somebody talks
##            on for 2.5 s, the area's next find gets it. The first find of an area has his full loop; later ones a silent hop or cheer.
##   CACHE    a washer lying on a secret cache waits until the cache's burst is over, also when it was touched first
##   GRIPE    a finished Gripe no longer has Dodger call out "A Lucky Washer!" (progress39)
## Reduced flashing: the light does not swell. Dev: `--finds497-test`.
const F290 := preload("res://scripts/level/find290/find290.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-finds497")

const UP := 0.18
const FLY := 0.24
const RISE := 0.55
const CACHE_WAIT := 0.7
const LINES := {
	"washer": ["dodger_washer_1", "dodger_washer_2", "l61_collect_washer_1_1", "l61_collect_washer_2_1", "dodger_washer_3", "l61_collect_washer_3_1", "l61_collect_washer_4_1"],
	"page": ["dodger_page_1", "dodger_page_2"],
}
static var inst: Node
static var _pop_kind := ""        # the counter that ticked last
static var _took_t := -99.0
static var _alt := false

var flights: Array = []           # { id, kind, node, from, t, wait, first, step, card, chimed }
var stats := { taken = 0, landed = 0, said = 0 }
var _owed := {}                   # a reaction waiting up to 2.5 s for a quiet moment
var _owed_t := 0.0
var _ask := 0.0
var said := ""                    # the last line picked
var said_in := {}                 # "kind:area" -> lines (for the test)

static func in_flight(id: String) -> bool:
	if inst == null or not is_instance_valid(inst): return false
	for f in inst.flights: if f.id == id: return true
	return false

## finds496: a find was taken just now, so its arrival chime would only double the pickup's
static func just_took() -> bool:
	return Time.get_ticks_msec() / 1000.0 - _took_t < 1.2

## hud: how far the number of this kind is jumping (0..1)
static func count_pop(kind: String, pop: float) -> float:
	if not ON or kind != _pop_kind or pop <= 0.0: return 0.0
	return sin(PI * clampf((1.0 - pop) * 2.2, 0.0, 1.0))

## dodger_life: his body beat for this find
static func body(id: String, was: String) -> String:
	if not in_flight(id): return was
	for f in inst.flights: if f.id == id and f.first: return "spin"
	_alt = not _alt
	return "hop" if _alt else "cheer"

## collectibles._pickup: true = this has the find from here on. The find is collected (and saved) at once.
static func take(it: Dictionary, card: Callable) -> bool:
	if inst == null or not is_instance_valid(inst) or it.id == "test": return false
	inst._take(it, card)
	return true

func _enter_tree() -> void: inst = self
func _exit_tree() -> void: if inst == self: inst = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _take(it: Dictionary, card: Callable) -> void:
	var pos: Vector3 = it.node.global_position
	var a := _area(pos)
	var step := _found_in(a, it.kind)
	var key := "f497:area:%s:%d" % [it.kind, a]
	flights.append({ id = it.id, kind = it.kind, node = it.node, from = pos, t = 0.0, wait = -1.0, step = step, card = card, key = key,
		first = not Game.data.collected.get(key, false), chimed = false })
	stats.taken += 1
	_took_t = Time.get_ticks_msec() / 1000.0
	Game.collect(it.kind, it.id)

func _area(p: Vector3) -> int:
	var mn: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	if mn == null: mn = get_tree().root.find_child("Menus", true, false)
	return mn._area_at(p) if mn and mn.has_method("_area_at") else -1

func _found_in(area: int, kind: String) -> int:
	var n := 0
	for s in Game.level.pickup_spots:
		if s.kind == kind and not s.get("reward", false) and Game.is_collected(kind, s.id) and _area(s.pos) == area: n += 1
	return n

func _process(dt: float) -> void:
	if not _owed.is_empty() and not get_tree().paused:
		_owed_t -= dt; _ask -= dt
		if _owed_t <= 0.0: _owed = {}
		elif _ask <= 0.0 and not Snd.talking() and Snd.voice_queue.is_empty() and not Game.input_locked: _ask = 0.25; _speak(_owed)
	for i in range(flights.size() - 1, -1, -1):
		var f: Dictionary = flights[i]
		if get_tree().paused or not is_instance_valid(f.node) or Game.player == null:      # the pause card shows the true count
			_land(f, i); continue
		if f.wait < 0.0: f.wait = CACHE_WAIT if F290.cache_delay() > 0.0 else 0.0
		if f.wait > 0.0:
			f.wait = maxf(0.0, f.wait - dt)
			if f.wait > 0.0: continue
		if not f.chimed: _touch(f)
		f.t += dt
		var n: Node3D = f.node
		var top: Vector3 = f.from + Vector3(0, RISE, 0)
		n.rotate_y(dt * 16.0)
		if f.t < UP:
			var k: float = f.t / UP
			n.global_position = (f.from as Vector3).lerp(top, 1.0 - (1.0 - k) * (1.0 - k))
			n.scale = Vector3.ONE * (1.0 + 0.3 * k)
		else:
			var k: float = clampf((f.t - UP) / FLY, 0.0, 1.0)
			n.global_position = top.lerp(_chest(), k * k)
			n.scale = Vector3.ONE * lerpf(1.3, 0.3, k * k)
			if k >= 1.0: _land(f, i)

func _chest() -> Vector3:
	return (Game.player as Node3D).global_position + Vector3(0, 1.1, 0)

func _color(kind: String) -> Color:
	return Color(1, 0.85, 0.4) if kind == "washer" else Color(1, 0.5, 0.75)

func _touch(f: Dictionary) -> void:
	f.chimed = true
	var semis: int = [0, 2, 4, 7, 9][mini(f.step, 4)]
	Snd.play("washer_pickup" if f.kind == "washer" else "page_pickup", F290.chime_db(-2.0), 0.0, 0.0, pow(2.0, semis / 12.0))
	F290.buzz(f.kind)
	FX.ring(f.from, _color(f.kind), 0.6)
	FX.sparks(f.from, _color(f.kind), 14, 4.0)
	for c in (f.node as Node3D).get_children():
		if c is CPUParticles3D: c.emitting = false
		elif c is OmniLight3D and not Game.reduce_flash: create_tween().tween_property(c, "light_energy", c.light_energy * 1.6, UP)

func _land(f: Dictionary, i: int) -> void:
	flights.remove_at(i)      # (first: in_flight is asked by what this sets off)
	if not f.chimed: _touch_quiet(f)
	if is_instance_valid(f.node): f.node.queue_free()
	stats.landed += 1
	if Game.hud:
		_pop_kind = f.kind
		Game.hud._refresh_collect(); Game.hud.collect_pop = 1.0; Game.hud.wallet_idle = 0.0
	if Game.player:
		FX.sparks(_chest(), _color(f.kind), 10, 3.0)
		Snd.play("ui_select", -10.0, 0.0, 0.0, 1.5)
	(f.card as Callable).call()
	if f.first: _owed = f; _owed_t = 2.5

## paused in the middle of it: no show, only the chime
func _touch_quiet(f: Dictionary) -> void:
	Snd.play("washer_pickup" if f.kind == "washer" else "page_pickup", F290.chime_db(-2.0), 0.0, 0.0)

func _speak(f: Dictionary) -> void:
	var seen: Dictionary = Game.data.collected
	for id: String in LINES[f.kind]:
		if heard(id) or not Snd.has_voice(id): continue
		if _speaker(id) == "dodger" and not Game.is_complete("dodger_launch"): continue      # he is not up yet
		if Snd.voice(id) <= 0.0: continue
		seen["f497:said:" + id] = true; seen[f.key] = true
		var twin := _l61(id)
		if twin != "": seen[twin] = true
		stats.said += 1; said = id; said_in[f.key] = int(said_in.get(f.key, 0)) + 1; _owed = {}
		return

## lines61 keeps its own list of what was said (side-job golds go through it): the two agree
static func _l61(id: String) -> String:
	return "l61h:collect_washer:%d" % (int(id.get_slice("_", 3)) - 1) if id.begins_with("l61_collect_washer_") else ""

static func heard(id: String) -> bool:
	return Game.data.collected.get("f497:said:" + id, false) or Game.data.collected.get(_l61(id), false)

## lines61: every one of its washer lines has been said in this save
static func l61_spent(kind: String) -> bool:
	return ON and kind == "washer" and LINES.washer.all(func(id): return _l61(id) == "" or heard(id))

static func _speaker(id: String) -> String:
	Snd._load_script()
	return str(Snd.script_lines.get(id, [""])[0])
