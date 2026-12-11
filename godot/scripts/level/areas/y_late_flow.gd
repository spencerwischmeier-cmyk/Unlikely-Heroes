extends RefCounted
## Late-game encounter flow (2026-12-04, "late20"): the story fights from the Signal Mast to the Crane Bot. On the
## way to the boss it got samey and directionless: four fights in a row opened on a roller swarm (the pylon, the
## Chief's squad, the gate, the Row), the Row's waves dropped wherever Vesk happened to face (so the last fight
## before the boss circled the conveyor landing), nothing in the Row said the boss was close,
## and Vesk walked into the Crane Bot with whatever hull the Row had left him.
## Final world coordinates; runs after the w_/x_ files (fight polish, sky zones, mid-game mix), whose cues, breather
## and objectives it keeps. It only changes the Row's waves while they are still the ones it was balanced against.
##   row open   MAGNET OPENER  the Row opens with two Plated Rollers and two rollers dropped round the magnet crane
##              (was three rollers and a hornet, the fourth roller-swarm opener in a row): armour that bolts
##              barely scratch, right under the one hazard that heaps metal bots for a wrench. The third wave's
##              Plated Roller becomes a plain roller, so the armour check is the opener's. `--no-l20-row-open`
##   row push   GAUNTLET   the Row's four waves drop further down the Row each time (story.gd `at` marks): round the
##              magnet by the conveyor, the crew up the middle, the smelter half after the breather, and the last
##              wave in at the arena end by the catwalk, so the fight walks Vesk to the arena gate. `--no-l20-row-push`
##   row final  LAST STAND  the Row's final wave gets two Scrap Rollers that rush out ahead of the crew, so the last
##              fight before the boss ends on its biggest wave (with the push and the opener the Row measured under its
##              balance curve: weak player ~1.25 hull against 1.6). `--no-l20-row-final`
##   row roar   THE BOSS NEXT DOOR  as the Row's final wave drops, the Crane Bot roars behind the arena wall and the
##              yard shakes (the gate set piece's rumbles foreshadowed it): the last fight before the boss says so.
##              `--no-l20-row-roar`
##   pit stop   BREATHER   when the Row is clear and the arena gate grinds open, Dodger tops Vesk up (repair cells
##              up to full hull, an ammo canister if he is short: "PIT STOP!") before Grudd's PA calls the Crane Bot,
##              so the boss starts from the hull its balance curve assumes. `--no-l20-pitstop`
## `--no-late20` turns all of it off. `--late20-log` prints what the live part does; `--late20-shot=<prefix>` (a
## rendering run, e.g. the zone autoplayer on yard_row with xvfb) saves <prefix>_final.png as the Row's last wave
## lands and <prefix>_pitstop.png at the pit stop, then quits.

const M22 := preload("res://scripts/level/areas/y_mast_flow.gd")

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on(part := "") -> bool:
	if args().has("--no-late20"): return false
	return part == "" or not args().has("--no-l20-" + part)

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

## the Row's waves as w_yard_polish.gd left them (another pass may have changed them since: then hands off)
const ROW_WAVES := [{ roller = 3, hornet = 1 }, { crew = 1, roller = 2 }, { hornet = 2, plated = 1, hoarder = 1 },
	{ crew = 1, hornet = 2, welder = 1, patch = 1 }]

static func build(L) -> void:
	if not on(): return
	var row := _zone(L, "yard_row")
	if row.is_empty() or not L.islands.has("yard_row"): return
	var row_ok: bool = str(row.get("waves", [])) == str(ROW_WAVES)
	# Container Row (final x -58..-30, z -140..-102, centre (-44, -121)): Vesk comes off the conveyor at the
	# north-east corner (+14, +17), the arena catwalk leaves from the south-east corner (+14, -15); the magnet
	# crane is at (0, +3), the barrels at (+6, 0). Marks are offsets from the centre, checked against the floor
	# (story.gd falls back to an ordinary spot for a mark with no floor or within 6 m of Vesk).
	if row_ok and on("row-open"):
		row.waves[0] = { roller = 2, plated = 2 }
		row.waves[2] = { roller = 1, hornet = 2, hoarder = 1 }
	if row_ok and on("row-final"):
		row.waves[3] = { roller = 2, crew = 1, hornet = 2, welder = 1, patch = 1 }
	if row_ok and on("row-push"):
		# marks in spawn order: roller, plated, hornet, welder, crew, chief, patch, hoarder
		# (w_yard_polish.gd put its read-only const wave dictionaries in: copies take the marks)
		var w: Array = row.waves.map(func(x: Dictionary): return x.duplicate())
		row.waves = w
		# 1: round the magnet crane, ahead of the conveyor landing
		w[0].at = [Vector2(-3.0, 4.0), Vector2(0.0, 6.5), Vector2(3.0, 4.5), Vector2(-1.0, 1.0)]
		# 2: the crew comes up the middle from the south, its rollers ahead of it
		w[1].at = [Vector2(2.0, -4.0), Vector2(-2.0, -6.0), Vector2(0.0, -9.0)]
		# 3 (after the breather): the smelter half (the ground bot first, the hoarder last)
		w[2].at = [Vector2(-4.0, -9.0), Vector2(4.0, -9.0), Vector2(6.0, -8.0), Vector2(0.0, -11.0)]
		# 4 (final): out of the arena end, by the catwalk and the smelter trough
		var last := [Vector2(4.0, -15.0), Vector2(-1.0, -15.0), Vector2(11.0, -13.0), Vector2(8.0, -14.0), Vector2(9.0, -16.0)]
		# (row final's rollers first: by the catwalk mouth and the trough, ahead of the crew)
		if int(w[3].get("roller", 0)) == 2: last = [Vector2(12.0, -11.0), Vector2(-2.0, -12.0)] + last
		w[3].at = last
	if on("row-roar") or on("pitstop"):
		var live := Live.new(); live.name = "Late20Flow"
		live.roar = on("row-roar"); live.pitstop = on("pitstop")
		L.add_child(live)

## The live half: the Row's final-wave roar and the pit stop after it. Both only in a live Row fight (not on
## Continue past it).
class Live extends Node:
	var roar := true
	var pitstop := true
	var roared := false
	var stopped := false
	var _t := 0.0
	var _log := OS.get_cmdline_user_args().has("--late20-log")
	var _shot := ""

	func _enter_tree() -> void:
		for a in OS.get_cmdline_user_args(): if a.begins_with("--late20-shot="): _shot = a.substr(14)

	func _snap(tag: String, wait: float, quit := false) -> void:
		if _shot == "": return
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, wait): return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_shot, tag])
		print("[late20] saved %s_%s.png" % [_shot, tag])
		if quit: get_tree().quit()

	func _ready() -> void:
		if pitstop: Game.zone_cleared.connect(_on_cleared)
		set_physics_process(roar)

	## ~5 checks a second: the Row's last wave has just dropped -> the roar
	func _physics_process(dt: float) -> void:
		_t -= dt
		if _t > 0.0: return
		_t = 0.2
		var st: Node = Game.story
		if st == null or roared or not st.active or st.current_id() != "yard_row": return
		var n: int = (st.zones[st.index].get("waves", []) as Array).size()
		if n < 2 or st.wave < n: return
		roared = true; set_physics_process(false)
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.9): return   # as the bots land
		FX.shake(0.55)
		Snd.play("chars_crane_roar", -5)
		Snd.play("quake_rumble", -8)
		if _log: print("[late20] row: final wave, the crane roars")
		_snap("final", 1.2)

	func _on_cleared(id: String) -> void:
		if id != "yard_row" or stopped: return
		stopped = true
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.2): return   # under the ROW CLEAR banner, before Grudd's PA (3.5 s)
		var c: Node = Game.combat
		var pl: Node3D = Game.player
		if c == null or pl == null or not is_instance_valid(pl) or int(c.hull) <= 0: return
		var at := pl.global_position + Vector3(0, 2.4, 0)
		var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
		var dd: Node3D = dg.get("drone") if dg else null
		if dd and is_instance_valid(dd) and dd.global_position.distance_to(pl.global_position) < 8.0: at = dd.global_position
		var cells: int = int(c.max_hull) - int(c.hull)
		for i in cells: c.drop_cell(at + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)))
		var ammo: bool = int(c.ammo_missing()) > 0
		if ammo: c.drop_ammo(at)
		if cells > 0 or ammo:
			FX.ring(pl.global_position + Vector3(0, 0.05, 0), Color(0.4, 1.0, 0.6), 2.0)
			c.float_text(at + Vector3(0, 0.6, 0), "PIT STOP!", Color(0.5, 1.0, 0.65), 56)
			Snd.at("chars_dodger_happy", at, -6, 0.05)
			# (mast22) Dodger says it: queued, so it waits for Vesk's clear call, and Grudd's arena PA
			# (yard_life.gd _announce_soon, 3.5 s after the clear) waits for it in turn
			if M22.on("pitline") and Snd.has_voice("m22_pitstop"): Game.say("m22_pitstop")
		if _log: print("[late20] pit stop: %d cells, ammo %s" % [cells, ammo])
		_snap("pitstop", 0.5, true)
