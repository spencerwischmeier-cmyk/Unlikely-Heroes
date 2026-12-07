extends Node
## snd114 (2026-12-07, "bring the world to life"): subtle positional sound for the life the earlier passes added in silence.
## Nothing here makes a new actor or object. It watches the item lists of life48/life70/life102 (porter and worker bots, perched
## birds, chat groups, the people who step out after a zone is cleared) and plays short, quiet, distance-gated one-shots:
##   - the Scrapline Halt porter's wheels trundle while it hauls (its servo is snd83's)
##   - pigeons and sparrows: a wing-clap and a coo when a perched bird flushes, a soft coo from the perches near Vesk now and then
##   - townsfolk who step out after the Junkyard / Row / gate / Crane Bot is cleared: a far cheer and a little chatter as they appear
##   - dock crews (the yard people): a tap and a clank now and then, between their murmur
##   - chat pairs: a low murmur now and then while Vesk stands within ~12 m
## What already had sound is left alone: inter101's gull startle (gull_call) and crate creak (os_creak), life77's cheer voices,
## snd83's bot servos / forklifts / welders.
## Routing: Snd.at -> the 3D pool on the World bus, so mix63's dips under dialogue and the master limiter apply. Quiet in a
## fight (life48's `fight` flag), while a line is spoken and in cutscenes; every sound has a distance gate (x0.6 on phones) and a
## global gap; there are no timers or nodes created per event (a small fixed pending list). 5 mono clips, art/sfx_snd114.py.
## `--no-snd114` turns it all off. `--snd114-log` prints each event. `--snd114-test` runs a headless check and quits.

const Device := preload("res://scripts/device.gd")

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-snd114")

var lives: Array = []          # life48-family nodes found under the level
var scan_t := 0.0
var tick := 0.0
var coo_t := 6.0
var murmur_t := 5.0
var clank_t := 9.0
var seen_zone := {}            # zone -> true once it was seen incomplete
var done_zone := {}            # zone -> true once its appearance was played
var pending: Array = []        # [time left, sound, pos, db, maxd]
var log_on := OS.get_cmdline_user_args().has("--snd114-log")
var stats := {flaps = 0, coos = 0, trundles = 0, cheers = 0, murmurs = 0, clanks = 0}
var reach := 0.6 if Device.phone() else 1.0

func _ready() -> void:
	process_priority = 110

func _find() -> void:
	lives.clear()
	var lv := get_parent()
	if lv == null: return
	for c in lv.get_children():
		if c.name in ["Life48", "Life70", "Life102"] and "items" in c: lives.append(c)

func _play(n: String, pos: Vector3, db: float, maxd: float, gap: float, pp: Vector3) -> bool:
	if not Snd.has_sound(n) or pp.distance_to(pos) > maxd * reach: return false
	Snd.at(n, pos, db, 0.07, gap)
	if log_on: print("[snd114] %s %.1fm" % [n, pp.distance_to(pos)])
	return true

func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	for i in range(pending.size() - 1, -1, -1):
		pending[i][0] -= dt
	tick -= dt
	if tick > 0.0: return
	var step := 0.2
	tick = step
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	if lives.is_empty():
		scan_t -= step
		if scan_t <= 0.0: scan_t = 2.0; _find()
		if lives.is_empty(): return
	var pp := pl.global_position
	var quiet: bool = Game.input_locked or Snd.talking()
	var fighting := false
	for l in lives:
		if l.fight: fighting = true
	# delayed parts (the chatter after a far cheer)
	var keep: Array = []
	for e in pending:
		if e[0] > 0.0: keep.append(e)
		elif not quiet and not fighting: _play(e[1], e[2], e[3], e[4], 0.5, pp)
	pending = keep
	coo_t -= step; murmur_t -= step; clank_t -= step
	var best_coo = null; var best_coo_d := 1e9
	var best_chat = null; var best_chat_d := 1e9
	var best_crew = null; var best_crew_d := 1e9
	for l in lives:
		if not l.visible: continue
		for it in l.items:
			var d: float = (it.pos as Vector3).distance_to(pp)
			if d > 45.0: continue
			match it.k:
				"bird":
					var st: int = it.state
					var was: int = it.get("s114", 0)
					if st != was:
						it.s114 = st
						if was == 0 and st == 1 and not fighting:
							if _play("s114_wing_flap", (it.n as Node3D).global_position, -8.0, 28.0, 0.35, pp): stats.flaps += 1
							if randf() < 0.5: pending.append([randf_range(0.4, 0.9), "s114_pigeon_coo", (it.n as Node3D).global_position + Vector3(0, 2, 0), -13.0, 24.0])
					if st == 0 and d < best_coo_d and d > 3.0: best_coo = it; best_coo_d = d
				"bot":
					# the porter's wheels (life102 hauls; forklifts have their putt from snd83)
					if l.name == "Life102" and not it.get("fork", false) and it.pause <= 0.0 and d < 16.0 and not quiet and not fighting:
						it.s114 = it.get("s114", 0.0) - step
						if it.s114 <= 0.0:
							it.s114 = 2.0
							if _play("a35_haul_trundle", (it.n as Node3D).global_position, -17.0, 16.0, 1.5, pp): stats.trundles += 1
				"person":
					if it.kind == "chat" and (it.n as Node3D).visible and d < 12.0:
						var z: String = it.get("zone", "")
						var crew := z.begins_with("yard")
						if crew:
							if d < best_crew_d: best_crew = it; best_crew_d = d
						elif d < best_chat_d: best_chat = it; best_chat_d = d
			# the people who step out once their zone is done (life70/102 `gated`)
		var gl = l.get("gated")
		if gl == null: continue
		for it in gl:
			var z: String = it.zone
			if done_zone.has(z): continue
			if not Game.is_complete(z): seen_zone[z] = true; continue
			if not seen_zone.has(z): continue   # already complete when the level loaded: stay quiet
			var d2: float = (it.pos as Vector3).distance_to(pp)
			if d2 < 42.0:
				done_zone[z] = true; stats.cheers += 1
				var at: Vector3 = it.pos + Vector3(0, 1.6, 0)
				pending.append([1.2, "s114_cheer_far", at, -9.0, 42.0])
				pending.append([3.4, "s114_murmur", at, -11.0, 20.0])
	if quiet or fighting: return
	if coo_t <= 0.0:
		coo_t = randf_range(8.0, 15.0)
		if best_coo != null and best_coo_d < 14.0 and _play("s114_pigeon_coo", (best_coo.n as Node3D).global_position, -14.0, 14.0, 2.0, pp): stats.coos += 1
	if murmur_t <= 0.0:
		murmur_t = randf_range(6.0, 11.0)
		if best_chat != null and _play("s114_murmur", best_chat.pos + Vector3(0, 1.4, 0), -14.0, 12.0, 3.0, pp): stats.murmurs += 1
		elif best_crew != null and _play("s114_murmur", best_crew.pos + Vector3(0, 1.4, 0), -14.0, 12.0, 3.0, pp): stats.murmurs += 1
	if clank_t <= 0.0:
		clank_t = randf_range(7.0, 13.0)
		if best_crew != null and _play("s114_crew_clank", best_crew.pos + Vector3(0, 0.8, 0), -13.0, 16.0, 3.0, pp): stats.clanks += 1
