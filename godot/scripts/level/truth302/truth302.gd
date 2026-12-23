extends RefCounted
## truth302: the lines say true things (`--no-truth302` = off; `--truth302-log[=out.tsv]` logs every line / card / toast
## with the game state, truth302_log.gd). Found by logging every voice line, subtitle, hint card, toast and banner of a
## story-auto run (fast, and player-paced with --teach-pace) against the world, a Continue and free roam. No new
## recordings: a false line is not said (gated on the story state it talks about), or says its key the way the player
## has it bound.
##
## 1. STALE LINES (stale()). A line waits in the voice queue behind other talk (or is asked for late), and by the time it
##    is said the thing it talks about is done or behind the player: "One spinning! The next breaker's out on the far
##    pier" after all three turbines are on, "The plaza's down the old tram line" with Vesk already in the plaza, "Hop
##    the gaps" after the Terrace is cleared, the Crane Yard's idle chatter about a crane that is already scrap. stale()
##    answers "no longer true" for such a line; Snd.voice() drops it when asked and Snd._voice_now() skips it when its
##    turn comes (the queue moves on to the next line). Rules:
##      - a zone's enter_lines (story.gd zones) are stale once that zone is cleared (a "reach" zone: once the next one is)
##      - a zone's enter_lines already said in this save are not said again (Continue into a zone that was started before)
##      - a zone's clear_lines are stale once the zone AFTER it is cleared (they point at what to do next)
##      - EXTRA: per-id rules below (a breaker line once the turbines are on, the plaza route once Vesk is in the plaza ...)
## 2. ONCE PER SAVE (once_heard / note_line). One-shot place quips (the depot's canyon / belt / berth, the Roof Gardens'
##    and the Terrace's spot quips) only knew "once per session", so every Continue said them again as if new. They are
##    remembered in the save (Game.data.collected "t302:<id>") and not said again.
## 3. FIRST VISIT. "Back again? I knew you couldn't resist" is one of Gizmart's three hellos; it is not said until Vesk
##    has heard him once.
## 4. KEYS AS BOUND. The objective, hint cards and hint words that name a keyboard key (Space, Shift, F, click, WASD) read the
##    PC rebinding (pc_settings.gd) when the player changed that action (kb()); the defaults read as before.

static var off := OS.get_cmdline_user_args().has("--no-truth302")
static var _map := {}          # line id -> [zone index, "enter" | "clear"]
static var _map_n := -1
static var _map_story := 0
static var _now_said := {}     # enter lines said in this session
static var dropped := {}       # id -> times dropped (the log / test)

static func on() -> bool:
	return not off

# ---------------------------------------------------------------- stale lines
static func _story() -> Node:
	var st = Game.story
	return st if st != null and is_instance_valid(st) else null

static func _done(id: String) -> bool:
	return Game.is_complete(id)

static func _build_map() -> void:
	var st := _story()
	if st == null: return
	var zs: Array = st.zones
	if zs.size() == _map_n and st.get_instance_id() == _map_story: return
	_map_n = zs.size(); _map_story = st.get_instance_id(); _map.clear()
	for i in zs.size():
		var first := ""
		for l in (zs[i] as Dictionary).get("enter_lines", []):
			if first == "": first = l
			if not _map.has(l): _map[l] = [i, "enter", first]
		for l in (zs[i] as Dictionary).get("clear_lines", []): if not _map.has(l): _map[l] = [i, "clear"]

## Vesk is standing on this island (level.islands rect, any floor above it)
static func _on_island(name_: String) -> bool:
	var L = Game.level
	var pl = Game.player
	if L == null or pl == null or not ("islands" in L) or not (L.islands as Dictionary).has(name_): return false
	var p: Vector3 = pl.global_position
	return (L.islands[name_] as Rect2).has_point(Vector2(p.x, p.z)) and p.y < float(L.heights.get(name_, 0.0)) + 6.0

static var log_on := OS.get_cmdline_user_args().has("--truth302-print")

## true when `id` is no longer true to say (see the header)
static func stale(id: String) -> bool:
	var r := _stale(id)
	if r:
		dropped[id] = int(dropped.get(id, 0)) + 1
		if log_on: print("[truth302] not said (no longer true): %s  zone=%s" % [id, Game.story.current_id() if Game.story != null else "-"])
	return r

static func _stale(id: String) -> bool:
	if off or Game.level == null or Game.data == null: return false
	if once_heard(id): return true
	if id == "gizmart_hello_3" and not bool(Game.data.collected.get("t302:gizmart", false)): return true
	var st := _story()
	if st != null and st.zones.size() > 0:
		_build_map()
		if _map.has(id):
			var zi: int = _map[id][0]
			var z: Dictionary = st.zones[zi]
			if _map[id][1] == "enter":
				# the zone's talk was heard in an earlier session (all of its lines go, so an exchange is never cut to its tail)
				var f: String = _map[id][2]
				if bool(Game.data.collected.get("t302:said:" + f, false)) and not _now_said.has(f): return true
				if z.get("kind", "") == "reach":
					if zi + 1 < st.zones.size() and _done(st.zones[zi + 1].id): return true
				elif _done(z.id): return true
			elif zi + 1 < st.zones.size() and _done(st.zones[zi + 1].id): return true
	return _extra(id)

static func _boss_on() -> bool:
	var st := _story()
	return st != null and st.get("active") == true and st.index >= 0 and st.index < st.zones.size() and st.zones[st.index].get("kind", "") == "boss"

static func _extra(id: String) -> bool:
	if load("res://scripts/level/l1082/l1082.gd").untrue(id): return true     # l1082: about bots, with none left in the city
	if id.begins_with("l61_idle") and _boss_on(): return true     # "peace and quiet" / "that crane is enormous" with the Crane Bot up
	match id:
		"sky_turbines_next_1", "sky_turbines_jam_1": return _done("turbines")          # the breakers
		"sky_mast_spire_1", "sky_mast_dish_1", "sky_mast_dish_2": return _done("mast")  # the dish
		"junk_route_1": return _done("plaza") or _on_island("plaza") or _on_island("pier_gangway")   # Vesk is already there
		"junk_hornet_1": return _done("junkyard")                                        # "a flyer!" in a fight that is over
		"sky_junk_clear_1": return _done("dodger_launch")                                # "now whack my launch crank"
		"sky_turbines_done_1": return _done("sp_lift")                                   # "that's our ride home"
		"sky_turbines_done_3": return _done("terrace")                                   # "climb the Terrace"
		"sky_terrace_clear_1": return _done("gardens") or preload("res://scripts/level/story495/story495.gd").past(id)                                   # "big gap ahead: glide"
		"swing_hint": return _done("mast_climb")                                         # "grab a ring and swing"
		"yp_row_half": return _done("yard_row")                                          # "half of them down!"
		"yp_perch_1", "yp_perch_2", "l61_idle_yard_1_1", "l61_idle_yard_1_2":
			return _done("yard") or _on_island("arena")                                  # the crane is scrap / has already started
		"l61_idle_junkyard_1_1", "l61_idle_junkyard_1_2": return true                    # "...and a chair": the roller bot ate it
	return false

## an exchange list (lines61 manifest) with at least one exchange whose first line is still true to say
static func has_true(exs: Array) -> bool:
	for e in exs: if not _stale(String((e as Array)[0])): return true
	return false

# ---------------------------------------------------------------- once per save
const ONCE_PRE := ["depot_", "gardens_dome", "gardens_tree", "gardens_crown", "gardens_zip", "gardens_hive", "gardens_bot", "gardens_look",
	"terrace_tea", "terrace_fan", "terrace_perch", "terrace_nook"]

static func _once_id(id: String) -> bool:
	for p in ONCE_PRE: if id.begins_with(p): return true
	return false

static func once_heard(id: String) -> bool:
	return _once_id(id) and bool(Game.data.collected.get("t302:" + id, false))

## Dodger's "how to beat it" first-sighting call of a kind (dodger_platedFirst_1 ...) already said in this save: after a
## Continue the next sighting gets the short call, not the whole lesson again (systems/dodger.gd _on_combat_event)
static func first_heard(stem: String) -> bool:
	return not off and Game.data != null and bool(Game.data.collected.get("t302:" + stem, false))

## Snd.line_started: remember a one-shot quip (and Gizmart's first words) in the save
static func note_line(id: String) -> void:
	if off or Game.data == null: return
	_build_map()
	if _map.has(id) and _map[id][1] == "enter":
		Game.data.collected["t302:said:" + id] = true; _now_said[id] = true
	if id.contains("First_"): Game.data.collected["t302:" + id.substr(0, id.rfind("_"))] = true
	if _once_id(id): Game.data.collected["t302:" + id] = true
	elif id.begins_with("gizmart_") and not id.begins_with("gizmart_hello_3"): Game.data.collected["t302:gizmart"] = true

# ---------------------------------------------------------------- keys as bound
const PCS := preload("res://scripts/pc_settings.gd")
const P497 := preload("res://scripts/level/pad497/pad497.gd")
## [text, action, default key word, replacement ("%s" = the key now)]
const KB := [
	["(WASD to run, Space to jump)", "", "", ""],      # handled by hud_words()
	["(F to swing)", "melee", "F", "(%s to swing)"], ["swing first (F)", "melee", "F", "swing first (%s)"], ["F: WRENCH IT", "melee", "F", "%s: WRENCH IT"],
	["Space to jump", "jump", "SPACE", "%s to jump"], ["SPACE: JUMP", "jump", "SPACE", "%s: JUMP"], ["Press SPACE or ENTER", "jump", "SPACE", "Press %s or ENTER"],
	["Click to fire", "fire", "LMB", "Press %s to fire"], ["(click to fire)", "fire", "LMB", "(%s to fire)"],
	["the mouse button", "fire", "LMB", "%s"],
]
const ROW := { melee = "melee", jump = "jump", dash = "dash", fire = "fire" }

## the key name an action is bound to NOW when the player changed it, else `default`
static func key(action: String, default: String) -> String:
	if off or PCS.keys.is_empty() or not PCS.keys.has(ROW.get(action, action)): return default
	var k: String = PCS.label(action, "")
	return default if k == "" or k == "-" else k

static func _moves_changed() -> bool:
	for r in ["move_forward", "move_left", "move_back", "move_right"]: if PCS.keys.has(r): return true
	return false

## the words of a keyboard hint (HUD objective, hint cards, hint signs' wording) with the keys as bound
static func kb(text: String) -> String:
	if off or PCS.keys.is_empty(): return text
	text = P497.kb(text)
	if text == "F": return key("melee", text)
	if text == "Shift": return key("dash", text)
	if text == "Click": return "Press %s" % key("fire", "Click") if PCS.keys.has("fire") else text
	if text.contains("(WASD to run, Space to jump)"):
		var mv := "WASD"
		if _moves_changed():
			var ks: Array = [key("move_forward", "W"), key("move_left", "A"), key("move_back", "S"), key("move_right", "D")]
			var long := ks.any(func(s): return String(s).length() > 1)
			mv = "/".join(ks) if long else "".join(ks)
		text = text.replace("(WASD to run, Space to jump)", "(%s to run, %s to jump)" % [mv, key("jump", "Space")])
	for e in KB:
		if e[1] == "" or not text.contains(e[0]): continue
		var k := key(e[1], "")
		if k != "": text = text.replace(e[0], String(e[3]) % k)
	return text
