extends RefCounted
## Signal Mast fights and touches (2026-12-04, "mast22"). Final world coordinates; runs after the w_/x_ files (the
## sky zones and their polish, the yard polish, the encounter mix) and y_late_flow.gd, whose cues, objectives and
## spawn waits it keeps. It only changes a fight while it is still the one it was balanced against.
## The dish deck (8 x 8 m, railed, 20 m up) takes only Scrap / Plated Rollers and Tin Hornets: a Spot Welder (or
## anything else that needs a wide floor) sinks off it to the level below.
##   pylon       JUNCTION OPENER  the Relay Pylon's opener (two rollers and a hornet, the same "rollers and a hornet"
##               as every fight round it) becomes two rollers and a Plated Roller dropped in and round the live cable
##               junction's ring, the hornet out past the counterweight (story.gd `at` marks): one shot at the
##               junction as they land shorts the lot, the trick the Crew Chief needs a minute later, and the Plated
##               Roller is a wrench job on a railed deck. Same weight of fight (weak autoplayer ~0.7-0.8 hull).
##               `--no-m22-pylon`
##   dish        CRANK BEATS  the dish fight was the same "roller and hornets" three times and over in half a minute
##               (weak autoplayer, Normal: ~0.7 hull against the 1.1 it was set for). Each crank now brings its own
##               problem: the first crank's broadcast ping drops a Plated Roller and a roller (no hornets: bolts glance
##               off the shell, so it's a wrench fight on the railed deck), and the second sends three hornets up
##               after Vesk as he climbs the spire, so the fine-tune crank is turned under fire, in the gusts.
##               Weak autoplayer, Normal, 6 runs each: 0.67 -> 1.13 hull (fights 25-44 s -> 40-69 s). Tried and
##               dropped: Plated Roller + two hornets then three hornets (~1.45), with two hornets last (~0.8).
##               `--no-m22-dish`
##   mast PA     SHIFT TWO  a slow-build touch before the broadcast: as Vesk reaches the pylon top, the mast's
##               loudspeaker (the voice from the shift cutscene's bot speaker; its owner shows his face in the
##               broadcast) tells shift two the dish stays pointed at nothing until "the big broadcast": hands off
##               the cranks. Then Dodger, on the deck, says to turn them. Once, when nobody is talking.
##               `--no-m22-mastpa`
##   pit stop    Dodger says it: the Container Row pit stop (y_late_flow.gd) gets a short voiced line
##               ("m22_pitstop"), queued behind Vesk's clear call; Grudd's arena PA (yard_life.gd, 3.5 s after the
##               clear) waits for it in turn. `--no-m22-pitline`
##   yard PA     the yard's ambient PA jokes wait until the dish is aligned (yard_life.gd): the yard's box, in its
##               own coordinates, takes in the relay pylon after the Spread pass, so "Employee of the Month: me",
##               subtitled FOREMAN GRUDD, played on the pylon top before the broadcast. `--no-m22-yardpa`
## `--no-mast22` turns all of it off; `--mast22-log` prints what it changed.

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on(part := "") -> bool:
	if args().has("--no-mast22"): return false
	return part == "" or not args().has("--no-m22-" + part)

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

## the dish deck's squads as w_skyzones_polish.gd left them (another pass may have changed them since: then hands off)
const DISH_SQUADS := [{ after = 1, island = "dish_deck", y = 20.0, hornet = 2, roller = 1 },
	{ after = 2, island = "dish_deck", y = 20.0, hornet = 1 }]

## the pylon's opener as w_yard_polish.gd left it
const PYLON_WAVES := [{ roller = 2, hornet = 1 }, { chief = 1 }]

static func build(L) -> void:
	if not on(): return
	var py := _zone(L, "mast_pylon")
	if on("pylon") and str(py.get("waves", [])) == str(PYLON_WAVES):
		# Relay Pylon deck (final rect 10.5 m square; Vesk comes off the cable at the south edge, about (-2, +5) from
		# the centre): the cable junction's ring is at (-3, -1), the counterweight's at (2, 0.5) (hazards.gd). Marks
		# in spawn order: roller, roller, plated, hornet: the ground bots land in and round the junction's ring, the
		# hornet beyond the counterweight
		py.waves = [{ roller = 2, plated = 1, hornet = 1,
			at = [Vector2(-3.6, -3.0), Vector2(-1.4, -2.6), Vector2(-4.4, -1.0), Vector2(2.8, -2.0)] }, PYLON_WAVES[1]]
		if args().has("--mast22-log"): print("[mast22] pylon waves: ", py.waves)
	var m := _zone(L, "mast")
	if on("dish") and m.get("driver", "") == "SkyZones" and str(m.get("squads", [])) == str(DISH_SQUADS):
		m.squads = [{ after = 1, island = "dish_deck", y = 20.0, plated = 1, roller = 1 },
			{ after = 2, island = "dish_deck", y = 20.0, hornet = 3 }]
		if args().has("--mast22-log"): print("[mast22] dish squads: ", m.squads)
	if on("mastpa") and L.islands.has("mast_pylon_top") and not m.is_empty():
		var live := Live.new(); live.name = "Mast22"
		live.top = L.islands.mast_pylon_top; live.top_y = float(L.heights.get("mast_pylon_top", 23.0))
		L.add_child(live)

## The live half: the mast loudspeaker's "shift two" call, once, when Vesk is up on the pylon top (on the way to the
## dish) and nobody is talking. Not on Continue past the mast, never in a cutscene.
class Live extends Node:
	const ID := "m22_mast_pa"
	var top := Rect2()
	var top_y := 23.0
	var said := false
	var _t := 0.0
	var _log := OS.get_cmdline_user_args().has("--mast22-log")

	func _ready() -> void:
		set_physics_process(Snd.has_voice(ID))

	## ~4 checks a second
	func _physics_process(dt: float) -> void:
		_t -= dt
		if _t > 0.0: return
		_t = 0.25
		var st: Node = Game.story
		var pl: Node3D = Game.player
		if st == null or pl == null or Game.input_locked: return
		if Game.is_complete("mast"): set_physics_process(false); return
		if st.current_id() != "mast" or st.active: return
		var p := pl.global_position
		if not top.grow(2.5).has_point(Vector2(p.x, p.z)) or absf(p.y - top_y) > 2.5: return
		if Snd.voice_player and Snd.voice_player.playing or not Snd.voice_queue.is_empty(): return
		said = true; set_physics_process(false)
		Snd.play("yard_pa_chime", -6, 0.0, 0.0)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.8): return
		if Game.input_locked or st.active: return
		Game.say(ID)
		if _log: print("[mast22] the mast loudspeaker: shift two")
