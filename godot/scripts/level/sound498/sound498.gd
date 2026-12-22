extends RefCounted
## sound498 (2026-12-22; `--no-sound498` = off, PC only): the takes of one of Vesk's moves take turns.
## Snd.pick only kept a take from playing twice running, so with three or four takes the one before last came straight back
## (A B A) about every second or third time. For his moves and footsteps the half of the takes heard last now rests, and with
## three takes the one heard longest ago is favoured. Same clips, levels and pitch spread; one random draw a pick, as before.
## Hook: Snd.pick. Measured with tools/sound498_sum.py.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-sound498")
const MOVES := ["land", "land_heavy", "dash", "dash_whoosh", "hook_fire", "hook_latch", "rope_swing", "grind_start", "double_jump",
	"jet_ignite", "jump", "s497_grab", "s497_unhook", "s497_railoff"]

static var _order := {}          # sound -> its takes, the one heard longest ago first

static func mine(n: String) -> bool:
	return ON and (n.begins_with("step_") or MOVES.has(n)) and not Device.lite()

static func pick(n: String, g: Array) -> String:
	var o: Array = _order.get_or_add(n, [])
	if o.size() != g.size():
		o.assign(g); o.shuffle()
	var r := randf()
	var i := int(r * (o.size() - o.size() / 2))
	if o.size() == 3: i = 0 if r < 0.7 else 1
	var c: String = o[i]
	o.remove_at(i); o.append(c)
	return c
