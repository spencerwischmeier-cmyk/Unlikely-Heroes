extends RefCounted
## text495: wording pass over what the player reads in level 1 (`--no-text495` = the old words where code shows them).
## Objectives, toasts, set-piece cards and shop lines ask v(new, old). Plain data tables (move list, bot file, shop
## blurbs, loading tips) were edited in place. The layout is text264 / ui495.
## House rules: an objective says what to do next, and counters read "(1 of 3 online)"; card titles are ALL CAPS with
## a sentence under them; one name per thing (thump-bomb, clamp, secret cache, hook, Crane Yard); no compass
## directions (the HUD has no compass); American spelling. An objective stays under 400 px at size 15 (about 50
## letters): after a few seconds the card shrinks to a chip (hud.gd _draw_objective) that cuts longer ones, counter first.

static var on := not OS.get_cmdline_user_args().has("--no-text495")

static func v(new: String, old: String) -> String:
	return new if on else old

## "1 more sprocket", "3 more sprockets"
static func more(n: int, one: String) -> String:
	return "%d more %s%s" % [n, one, "" if n == 1 and on else "s"]

static func nib_tip() -> String:
	return v("Secret caches, Gripes and side job golds pay nibs.", "Nibs hide in secret stashes, Gripes and side jobs.")

## "THE JUNKYARD IS", "ROOF GARDENS ARE"
static func area_verb(title: String) -> String:
	return "ARE" if on and title in ["CARGO DOCKS", "ROOF GARDENS"] else "IS"

## zone id -> { key: [old, new] }. A text is only replaced while it still reads as the old one, so a level or a
## `--no-<piece>` flag that sets its own objective keeps it.
const ZONES := {
	"junk_crash": { objective = ["Find Dodger on top of the scrap pile (WASD to run, Space to jump)", "Climb up to Dodger (WASD to run, Space to jump)"] },
	"sp_drum": { objective = ["Cross the Freight Gangway east to the Cargo Docks", "Cross the Freight Gangway to the Cargo Docks"] },
	"docks": { objective = ["Cross east to the Cargo Docks", "Head on into the Cargo Docks"] },
	"terrace": { objective = ["Head west from the plaza to the Market Terrace", "Cross the plaza and climb to the Market Terrace"] },
	"mast_climb": { objective = ["Swing from the promenade hooks to the Signal Mast", "Swing across the promenade hooks to the Signal Mast"] },
	"mast_pylon": { objective = ["Take the catwalk and the cable east to the relay pylon", "Take the catwalk and the cable to the relay pylon"] },
	"mast": {
		objective = ["Ride the pylon lift up and swing the hooks to the dish deck", "Ride the pylon lift, then swing to the dish deck"],
		objective_here = ["Turn the dish cranks, then climb the spire to the lookout's fine-tune crank", "Turn the three dish cranks"],
	},
	"yard_gate": {
		objective_here = ["Keep the crews behind the line while Dodger cuts the west gate lock", "Hold the bots back while Dodger cuts the gate lock"],
		banner = ["GATE CUT", "GATE OPEN"],
	},
	"yard_row": {
		objective = ["Ride the conveyor west and fight through Container Row", "Ride the conveyor into Container Row"],
		objective_here = ["Clear Container Row to open the arena gate", "Clear Container Row to open the Crane Yard"],
	},
}
## per number of switches thrown
const STEPS := {
	"turbines": [
		["Whack the turbine breakers, keep bots off them (%d of %d online)", "Whack a breaker, keep bots off it (%d of %d online)"],
		["Ride the rail out to the next breaker (%d of %d online)", "Ride the rail out to the next breaker (%d of %d online)"],
		["One turbine left (%d of %d online)", "Whack the last breaker (%d of %d online)"]],
	"mast": [
		["Turn the two deck cranks and the fine-tune crank up the spire (%d of %d)", "Turn the three dish cranks (%d of %d turned)"],
		["Relay dish: %d of %d cranks turned, two to go", "Turn the other two dish cranks (%d of %d turned)"],
		["One crank left (%d of %d)", "Turn the last crank on the deck (%d of %d turned)"]],
}
## the spire crank is the one left
const LAST := { "mast": { 2: ["Climb the spire catwalk to the lookout's fine-tune crank (%d of %d)", "Climb the spire to the last crank (%d of %d turned)"] } }

static func zones(L) -> void:
	if not on: return
	for z: Dictionary in L.zones:
		var id: String = z.id
		for k in ZONES.get(id, {}):
			var p: Array = ZONES[id][k]
			if z.get(k, "") == p[0]: z[k] = p[1]
		var steps: Array = z.get("progress_texts", [])
		for i in mini(steps.size(), STEPS.get(id, []).size()):
			if steps[i] == STEPS[id][i][0]: steps[i] = STEPS[id][i][1]
		var last: Dictionary = z.get("progress_last", {})
		for i in LAST.get(id, {}):
			if last.get(i, "") == LAST[id][i][0]: last[i] = LAST[id][i][1]

## the switch still to throw in the running zone, by its index (-1 = none or more than one)
static func last_switch() -> int:
	var left := []
	var st: Node = Game.story
	if st == null: return -1
	for sw in st.switches: if is_instance_valid(sw) and not sw.dead: left.append(int(sw.get_meta("index")))
	return left[0] if left.size() == 1 else -1
