extends Node
## Audio space pass (2026-11-28), on top of the adaptive director (audio_director.gd):
## - Route beds: the walkways between the areas get their own ambience, crossfaded by distance to the deck:
##   wind, banner flutter and rope creaks on the open viaducts, bridges and gantries (sfx/amb_route_wind),
##   far machinery and chain clanks on the freight gangways and the yard approach (sfx/amb_route_freight).
##   `--no-route-amb` turns them off.
## - Cover: rays up from the hero find roofs, awnings, arches and tunnels; under cover the ambience beds are
##   muffled (a low-pass on the Amb bus), the wind drops and the World reverb gets wetter. `--no-cover-audio`.
## - Enemy wind-ups: every attack telegraph has a sound (sfx/enemy_windup_*), so attacks can be read by ear:
##   the crew roller's riveter cocks (rivet), the hornet's eye charges (hornet), the Crane Bot's slam and sweep
##   strain (slam) and its spray charges (charge). `--no-windup-sfx`. Unused so far: enemy_windup_lunge
##   (a motor rev before a lunge) and enemy_windup_throw (a spring-arm creak before a throw).
## - Crane Bot cues (round 2), read off its state like the wind-ups: a fury roar when it rips its jib off for
##   phase two (boss_phase_roar), an alarm whoop when the red alarm lights come on and now and then after
##   (crane_alarm_whoop), the Quake Stomp's rear-up groan, ground crash and a rolling rumble with every
##   shockwave ring (crane_rearup_groan, quake_crash, quake_rumble). cranebot.gd itself plays the armour clang
##   on big hits, the JAMMED sputter and the death hiccups. All of them: `--no-boss-sfx` (snd.gd BOSS_SFX).
## - Skyline Cableway: a low bullwheel / machine hum from the two cable towers over the station and the
##   terminal (positions as in scripts/level/routes/routes_look.gd _cableway). `--no-cableway-hum`.
## - Spot Welder seams (scripts/weld_seam.gd): a crackling bead loop that rides along with the bead while it
##   runs (weld_bead_run), then a sizzle with cooling ticks where it stopped (weld_seam_cool). `--no-welder-sfx`.
## - Crew Chief (enemy_chief.gd), read off its moves: a beacon strobe alarm on the rivet-fan tell, an engine
##   rev then a skid as the bulldoze charge goes, a dazed bonk when it hits a railing, megaphone orders in a
##   library robot voice (audio/voice/chief_<rally|weld|everybody|line|medic>_<n>, art/voice_chief.py) and a deflating
##   flop when it's beaten. `--no-chief-sfx`.
## - Docks (scripts/level/docks/docks_look.gd): a motor whine on each named crane that swells as it slews,
##   fish-market murmur at the two sky-fish stalls, rope creaks at the mooring posts and seabird flocks
##   overhead. `--no-docks-amb`.
## - Signal Mast (scripts/level/mast/mast_look.gd): a transformer buzz over the line crew's yard, antenna hum
##   at the antenna farm and up the spire, relay clicks from the junction cabinets and the station office,
##   and short radio-chatter bleeps from the office and the kiosks. `--no-mast-amb`.
## `--no-audio-space` turns all of it off. `--space-debug` prints the state every 2 s; `--space-at=x,y,z` drops Vesk on a spot; `--space-probe` visits the
## ground tour spots (scripts/level/ground/ground.gd TOUR), prints island / surface / route beds / cover there, and quits.

## bed -> [island name prefixes, dB at full weight]
const ROUTE_BEDS := {
	"amb_route_wind": [["junk_viaduct", "plaza_viaduct", "plaza_bridge", "junk_halt_gantry", "junk_works_gantry",
		"causeway", "cableway", "bridge", "viaduct"], -8.0],
	"amb_route_freight": [["pier_gangway", "yard_approach", "yard_checkpoint", "yard_liftbridge", "pier_barge", "haul"], -9.0],
}
const COVER_RAYS := [Vector3(0, 1, 0), Vector3(0.45, 1, 0), Vector3(-0.45, 1, 0), Vector3(0, 1, 0.45), Vector3(0, 1, -0.45)]
const COVER_H := 9.0

var route_on := true
var cover_on := true
var windup_on := true
var debug := false
var beds := {}            # bed name -> AudioStreamPlayer
var bed_w := {}
var bed_islands := {}     # bed name -> [island names]
var island_count := -1
var cover := 0.0
var cover_want := 0.0
var ray_t := 0.0
var prev := {}            # bot instance id -> last telegraph key
var dbg_t := 2.0
var cable_on := true
var cable_done := false
const CABLE_TOWERS := [Vector3(-24.5, 10.6, -40.0), Vector3(3.0, 10.6, -53.5)]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	var all_off := args.has("--no-audio-space")
	route_on = not all_off and not args.has("--no-route-amb")
	cover_on = not all_off and not args.has("--no-cover-audio")
	windup_on = not all_off and not args.has("--no-windup-sfx")
	debug = args.has("--space-debug")
	cable_on = not all_off and not args.has("--no-cableway-hum")
	chief_on = not all_off and not args.has("--no-chief-sfx")
	docks_on = not all_off and not args.has("--no-docks-amb")
	mast_on = not all_off and not args.has("--no-mast-amb")
	if chief_on: Game.combat_event.connect(func(kind: String, at: Vector3):
		if kind == "chief_down":
			Snd.at("chief_defeat_deflate", at + Vector3(0, 1, 0), -1.0, 0.03, 0.5)
			if debug: print("[audio-space] chief deflate"))
	if debug: Snd.line_started.connect(func(id, sp, _t): print("[audio-space] line %s (%s) voiced=%s" % [id, sp, Snd.voice_player != null and Snd.voice_player.playing]))
	if debug: print("[audio-space] route=%s cover=%s windup=%s" % [route_on, cover_on, windup_on])
	if args.has("--space-probe"): _probe.call_deferred()
	for a in args: if a.begins_with("--space-at="): _place.call_deferred(a.substr(11))
	get_tree().node_added.connect(_on_node_added)
	if cover_on:
		Snd._fx(AudioServer.get_bus_index("Amb"), "AudioEffectLowPassFilter", {"cutoff_hz": 20500.0, "resonance": 0.5})

func _director() -> Node:
	return Snd.director if Snd.director != null and is_instance_valid(Snd.director) else null

func _level_ok() -> bool:
	return Game.level != null and is_instance_valid(Game.level) and "islands" in Game.level \
		and Game.player != null and is_instance_valid(Game.player)

var _route_acc := 0.0
var _every_frame := OS.get_cmdline_user_args().has("--audio-space-every-frame")
var _lite: bool = preload("res://scripts/device.gd").lite()
const A674 := preload("res://scripts/level/a674/a674.gd")   # a674: exposure on the route wind, walls on the muffle
const A308 := preload("res://scripts/level/audio308/audio308.gd")

func _process(dt: float) -> void:
	if not _level_ok(): return
	# the route beds fade over seconds: 10 updates a second is plenty (they looped every island each frame).
	# Browsers/phones also check enemy wind-ups every other frame. `--audio-space-every-frame` restores both.
	_route_acc += dt
	if route_on and (_route_acc >= 0.1 or _every_frame): _update_routes(_route_acc); _route_acc = 0.0
	if cover_on: _update_cover(dt)
	if windup_on and (_every_frame or not _lite or Engine.get_process_frames() % 2 == 0): _update_windups()
	if windup_on: _update_boss(dt)
	if cable_on and not cable_done: _cableway()
	_update_seams()
	if chief_on: _update_chief()
	if docks_on: _update_docks(dt)
	if mast_on: _update_mast(dt)
	if debug:
		dbg_t -= dt
		if dbg_t <= 0.0:
			dbg_t = 2.0
			if Snd.music_lift > 0.01: print("[audio-space] music lift %.2f track=%s" % [Snd.music_lift, Snd.track])
			var w := {}
			for b in bed_w: w[b] = snappedf(bed_w[b], 0.01)
			var d := _director()
			print("[audio-space] island=%s routes=%s cover=%.2f surface=%s" % [d.cur_island if d else "?", w, cover, d.surface() if d else "?"])

# ------------------------------------------------------------------ route beds
func _map() -> void:
	var isl: Dictionary = Game.level.islands
	island_count = isl.size()
	bed_islands.clear()
	for b in ROUTE_BEDS:
		var names := []
		for n in isl:
			for p in ROUTE_BEDS[b][0]:
				if String(n).begins_with(p): names.append(n); break
		bed_islands[b] = names
	if debug: print("[audio-space] route islands ", bed_islands)

func _update_routes(dt: float) -> void:
	if island_count != Game.level.islands.size(): _map()
	var pos: Vector3 = Game.player.global_position
	var cam := get_viewport().get_camera_3d()
	if Game.input_locked and cam and cam.global_position.distance_to(pos) > 15.0: pos = cam.global_position
	var p2 := Vector2(pos.x, pos.z)
	var hs: Dictionary = Game.level.heights if "heights" in Game.level else {}
	var d := _director()
	var quiet := 0.4 if d and d.combat else 0.0
	for b in ROUTE_BEDS:
		if not Snd.streams.has(b): continue
		var best := INF
		for n in bed_islands.get(b, []):
			var r: Rect2 = Game.level.islands[n]
			var dx := maxf(maxf(r.position.x - p2.x, 0.0), p2.x - r.end.x)
			var dz := maxf(maxf(r.position.y - p2.y, 0.0), p2.y - r.end.y)
			var dd := Vector2(dx, dz).length() + maxf(absf(pos.y - float(hs.get(n, 0.0))) - 4.0, 0.0)
			best = minf(best, dd)
		var want := pow(clampf(1.0 - best / 14.0, 0.0, 1.0), 1.4) * (1.0 - quiet)
		bed_w[b] = move_toward(bed_w.get(b, 0.0), want, dt * 0.5)
		var p: AudioStreamPlayer = beds.get(b)
		if bed_w[b] > 0.01:
			if p == null:
				var s: AudioStream = Snd.stream(b).duplicate()
				if "loop" in s: s.loop = true
				p = AudioStreamPlayer.new(); p.stream = s; p.bus = "Amb"; p.volume_db = -60.0; p.name = b
				add_child(p); beds[b] = p
			if not p.playing: p.play(randf() * maxf(p.stream.get_length() - 1.0, 0.0))
			Snd.set_db(p, float(ROUTE_BEDS[b][1]) + linear_to_db(bed_w[b]) + (preload("res://scripts/level/windsnd365/windsnd365.gd").route_db() if b == "amb_route_wind" else 0.0) + A674.route_db(b))   # only on a real change (snd.gd); windsnd365: exposure + gust
		elif p and p.playing:
			p.stop()

# ------------------------------------------------------------------ cover
func _update_cover(dt: float) -> void:
	var d := _director()
	ray_t -= dt
	if ray_t <= 0.0:
		ray_t = 0.12
		cover_want = 0.0
		var pl: Node3D = Game.player
		if not Game.input_locked and not get_tree().paused:
			var space := pl.get_world_3d().direct_space_state
			var from := pl.global_position + Vector3(0, 1.9, 0)
			var hits := 0
			for r in COVER_RAYS:
				var q := PhysicsRayQueryParameters3D.create(from, from + (r as Vector3).normalized() * COVER_H, 1, [pl.get_rid()])
				var h := space.intersect_ray(q)
				if not h.is_empty() and (h.normal as Vector3).y < -0.3: hits += 1
			cover_want = clampf((hits - 1) / 3.0, 0.0, 1.0)   # one stray beam overhead isn't a roof
			cover_want = maxf(cover_want, preload("res://scripts/level/space386/space386.gd").awning_cover(pl))   # space386: awnings fix186 made passable
	cover = move_toward(cover, cover_want, dt * (2.5 if cover_want > cover else 1.5))
	var lp := Snd.bus_fx("Amb", "AudioEffectLowPassFilter")
	# muffled beds under a roof (log-spaced from open air to about 1.6 kHz); the pause menu's own dip still applies
	if lp: lp.cutoff_hz = 20500.0 * pow(1600.0 / 20500.0, A674.muffle(cover))   # a674: partly between walls too
	if d:
		d.cover = cover
		d.verb_extra = 0.12 * cover

# ------------------------------------------------------------------ enemy wind-ups
func _update_windups() -> void:
	var seen := {}
	for b: Node in (A308.windup_nodes(get_tree()) if A308.ON else get_tree().get_nodes_in_group("targets")):   # audio308: enemies + boss only
		if not (b is Node3D) or b.get("dead") == true: continue
		var key := _telegraph(b)
		var id := b.get_instance_id()
		seen[id] = true
		var was: String = prev.get(id, "")
		if key != "" and key != was: _windup(b as Node3D, key)
		prev[id] = key
	for id in prev.keys():
		if not seen.has(id): prev.erase(id)

## what attack (if any) the enemy is winding up: a key into _windup
func _telegraph(b: Node) -> String:
	var sc: Script = b.get_script()
	if sc == null: return ""
	var path := sc.resource_path
	if path.ends_with("enemy_crew_roller.gd"):
		return "rivet" if float(b.get("shoot_t")) >= 0.0 else ""
	if path.ends_with("enemy_hornet.gd"):
		return "hornet" if b.get("aiming") == true else ""
	if path.ends_with("cranebot.gd"):
		match String(b.get("state")):
			"slam": return "crane_slam"
			"sweep_wind": return "crane_sweep"
			"spray": return "crane_spray"
	return ""

func _windup(b: Node3D, key: String) -> void:
	var c: Vector3 = b.center() if b.has_method("center") else b.global_position + Vector3(0, 0.8, 0)
	if debug: print("[audio-space] windup %s at %s" % [key, c.snapped(Vector3(0.1, 0.1, 0.1))])
	match key:
		"rivet": Snd.at("enemy_windup_rivet", c, -5.0, 0.1, 0.12)
		"hornet": Snd.at("enemy_windup_hornet", c, -6.0, 0.1, 0.12)
		"crane_slam": Snd.at("enemy_windup_slam", c, 2.0, 0.04, 0.3)
		"crane_sweep": Snd.at("enemy_windup_slam", c, 3.0, 0.04, 0.3)
		"crane_spray": Snd.at("enemy_windup_charge", c, 0.0, 0.04, 0.3)

# ------------------------------------------------------------------ probe
## `--space-at=x,y,z`: drops Vesk there after a second (to listen to one spot's ambience)
func _place(xyz: String) -> void:
	while not _level_ok():
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	var v := xyz.split_floats(",")
	if v.size() != 3: return
	for k in 10:   # a few frames: the start-of-level placement can still be settling
		Game.input_locked = false
		Game.player.global_position = Vector3(v[0], v[1], v[2]); Game.player.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if debug: print("[audio-space] placed at ", Game.player.global_position)

func _probe() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	if not _level_ok(): print("[audio-space] probe: no level"); get_tree().quit(1); return
	Game.input_locked = false
	# where is there cover? per island: how much of it is under a roof (same rays as in play)
	var space := Game.player.get_world_3d().direct_space_state
	for n in Game.level.islands:
		var r: Rect2 = Game.level.islands[n]
		var h: float = float(Game.level.heights.get(n, 0.0)) if "heights" in Game.level else 0.0
		var tot := 0; var cov := 0
		for x in range(int(r.position.x) + 1, int(r.end.x), 2):
			for z in range(int(r.position.y) + 1, int(r.end.y), 2):
				var from := Vector3(x, h + 1.9, z)
				var hits := 0
				for ry in COVER_RAYS:
					var hh := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (ry as Vector3).normalized() * COVER_H, 1))
					if not hh.is_empty() and (hh.normal as Vector3).y < -0.3: hits += 1
				tot += 1; if hits >= 2: cov += 1
		if cov > 0: print("[audio-space] cover %s %d/%d" % [n, cov, tot])
	for t in preload("res://scripts/level/ground/ground.gd").TOUR:
		Game.player.global_position = t[1] + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.6): return
		Game.input_locked = false
		var d := _director()
		var w := {}
		for b in bed_w: if bed_w[b] > 0.01: w[b] = snappedf(bed_w[b], 0.01)
		print("[audio-space] probe %-16s island=%-18s surface=%-8s cover=%.2f routes=%s" % [t[0], d.cur_island if d else "?", d.surface() if d else "?", cover, w])
	get_tree().quit()

# ------------------------------------------------------------------ Crane Bot cues
var boss_state := ""
var boss_rings := 0
var boss_alarm := false
var whoop_t := 0.0
var whoops_left := 0

func _update_boss(dt: float) -> void:
	var b: Node = null
	for n in get_tree().get_nodes_in_group("boss"):
		if n.get("quake_rings") != null: b = n; break
	if b == null or not (b is Node3D): boss_state = ""; boss_alarm = false; return
	var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 2, 0)
	var base: Vector3 = (b as Node3D).global_position
	var st := String(b.get("state"))
	if st != boss_state:
		match st:
			"rip": Snd.at("boss_phase_roar", c, 2.0, 0.03, 1.0)
			"quake_wind": Snd.at("crane_rearup_groan", base + Vector3(0, 1, 0), 2.0, 0.05, 0.5)
			"quake": Snd.at("quake_crash", base + Vector3(0, 0.5, 0), 3.5, 0.05, 0.5)
		if debug: print("[audio-space] boss state ", st)
		boss_state = st
	var rings: int = (b.get("quake_rings") as Array).size()
	if rings > boss_rings:
		Snd.at("quake_rumble", base + Vector3(0, 0.5, 0), 2.0, 0.08, 0.3)
		if debug: print("[audio-space] quake ring %d" % rings)
	boss_rings = rings
	var al = b.get("alarm_lights")
	var lit: bool = al is Array and not (al as Array).is_empty() and not b.get("dead") and st != "dying"
	if lit and not boss_alarm:
		whoops_left = 2; whoop_t = 0.0
		if debug: print("[audio-space] alarm lights on")
	boss_alarm = lit
	if not lit: return
	whoop_t -= dt
	if whoop_t <= 0.0:
		if whoops_left > 0:
			whoops_left -= 1; whoop_t = 1.35
			Snd.at("crane_alarm_whoop", c + Vector3(0, 1.5, 0), 0.0, 0.0, 0.5)
		else:
			whoop_t = randf_range(10.0, 15.0)
			Snd.at("crane_alarm_whoop", c + Vector3(0, 1.5, 0), -9.0, 0.03, 0.5)

# ------------------------------------------------------------------ cableway hum
func _cableway() -> void:
	cable_done = true
	if not Game.level.islands.has("mast_cable_station") or not Snd.streams.has("cableway_hum"): return
	for i in CABLE_TOWERS.size():
		var s: AudioStream = Snd.stream("cableway_hum").duplicate()
		if "loop" in s: s.loop = true
		var p := AudioStreamPlayer3D.new(); p.name = "CablewayHum%d" % i; p.stream = s; p.bus = "World"
		p.volume_db = -4.0; p.unit_size = 5.0; p.max_distance = 45.0; p.pitch_scale = 1.0 + i * 0.06
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		Game.level.add_child(p); p.global_position = CABLE_TOWERS[i]
		p.play(randf() * maxf(s.get_length() - 1.0, 0.0))
	if debug: print("[audio-space] cableway hum at ", CABLE_TOWERS)

# ------------------------------------------------------------------ weld seams
var seams := {}            # seam instance id -> [seam, AudioStreamPlayer3D, last state]

func _update_seams() -> void:
	for id in seams.keys():
		var e: Array = seams[id]
		var n = e[0]
		if not is_instance_valid(n):
			if e[1] and is_instance_valid(e[1]): (e[1] as Node).queue_free()
			seams.erase(id); continue
		var st := String(n.get("state"))
		var p: AudioStreamPlayer3D = e[1]
		if st == "run":
			if p == null:
				var s: AudioStream = Snd.stream("weld_bead_run").duplicate()
				if "loop" in s: s.loop = true
				p = AudioStreamPlayer3D.new(); p.stream = s; p.bus = "World"; p.unit_size = 4.0; p.max_distance = 35.0
				p.volume_db = -4.0; p.pitch_scale = randf_range(0.95, 1.08)
				add_child(p); e[1] = p; p.play(randf() * 1.5)
				if debug: print("[audio-space] weld bead run")
			p.global_position = n.bead_pos() + Vector3(0, 0.15, 0)
		elif p:
			p.queue_free(); e[1] = null
		if st == "cool" and e[2] == "run": Snd.at("weld_seam_cool", n.bead_pos() + Vector3(0, 0.1, 0), -1.5, 0.1, 0.1)
		e[2] = st

func _on_node_added(n: Node) -> void:
	if not (n is Node3D) or n.get_script() == null: return
	if (n.get_script() as Script).resource_path.ends_with("weld_seam.gd") and Snd.has_sound("weld_bead_run"):
		seams[n.get_instance_id()] = [n, null, ""]

# ------------------------------------------------------------------ Crew Chief
var chief_on := true
var chiefs := {}             # instance id -> [last brain, reinforced]
var chief_voice: AudioStreamPlayer3D

## t1112: the Crew Chief finishes one shout before the next. "EVERYBODY IN!" was cut after 0.2 to 0.6 s by the rally that comes
## right behind it. The next one waits its turn, 2.2 s at most; backup and medic calls are never pushed out (`--no-t1112`).
var chief_turns := not OS.get_cmdline_user_args().has("--no-t1112")
var chief_next: Array = []   # [chief's instance id, kind, seconds waited], or empty

func _chief_call(b: Node3D, kind: String) -> void:
	if not chief_turns or chief_voice == null or not chief_voice.playing: chief_next = []; _chief_say(b, kind)
	elif chief_next.is_empty() or not chief_next[1] in ["everybody", "medic"]: chief_next = [b.get_instance_id(), kind, 0.0]

func _chief_turn() -> void:
	if chief_next.is_empty(): return
	chief_next[2] += get_process_delta_time()
	var b = instance_from_id(chief_next[0])
	if b == null or b.get("dead") == true or not b.is_inside_tree() or chief_next[2] > 2.2: chief_next = []
	elif not chief_voice.playing: var k: String = chief_next[1]; chief_next = []; _chief_say(b, k)

func _update_chief() -> void:
	_chief_turn()
	for b in get_tree().get_nodes_in_group("bots"):
		var sc: Script = b.get_script()
		if sc == null or not sc.resource_path.ends_with("enemy_chief.gd") or b.get("dead") == true: continue
		var id: int = b.get_instance_id()
		var e: Array = chiefs.get(id, ["", false])
		var br := String(b.get("brain"))
		var c: Vector3 = b.center()
		if br != e[0]:
			match br:
				"fan_wind": Snd.at("chief_beacon_alarm", c + Vector3(0, 1.2, 0), 0.0, 0.03, 0.3)
				"rev": Snd.at("chief_engine_rev", c, -1.0, 0.05, 0.3)
				"charge": Snd.at("chief_skid_charge", c, -1.5, 0.05, 0.3)
				"dazed": Snd.at("chief_bonk", c + Vector3(0, 0.8, 0), 0.0, 0.05, 0.3)
				"order": _chief_call(b, "weld" if String(b.get("order_kind")) == "weld" else "rally")
				"shield": _chief_call(b, "line")     # its hoarding panel goes up (chars/chief_kit.gd)
			if debug: print("[audio-space] chief ", br)
		var rf: bool = b.get("reinforced") == true
		if rf and not e[1]: _chief_call(b, "everybody")
		var kit = b.get("kit")
		var md: bool = kit != null and kit.patch_called
		if md and not (e.size() > 2 and e[2]): _chief_call(b, "everybody" if kit.get("backup_called") == true else "medic")   # (foes41)
		chiefs[id] = [br, rf, md]

func _chief_say(b: Node3D, kind: String) -> void:
	var ids := []
	for i in range(1, 5):
		if ResourceLoader.exists("res://audio/voice/chief_%s_%d.ogg" % [kind, i]): ids.append("chief_%s_%d" % [kind, i])
	if ids.is_empty(): return
	if chief_voice == null:
		chief_voice = AudioStreamPlayer3D.new(); chief_voice.bus = "World"; chief_voice.unit_size = 9.0; chief_voice.max_distance = 60.0
		chief_voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(chief_voice)
	chief_voice.stream = load("res://audio/voice/%s.ogg" % preload("res://scripts/level/repeat271/repeat271.gd").pick_line(ids, ids.pick_random()))   # repeat271
	chief_voice.volume_db = 2.0 + preload("res://scripts/level/vo282/vo282.gd").of(chief_voice.stream); chief_voice.pitch_scale = randf_range(0.97, 1.03)
	chief_voice.global_position = b.center() + Vector3(0, 1.0, 0)
	chief_voice.play()
	preload("res://scripts/level/a11y440/a11y440.gd").chief_sub(chief_voice.stream.resource_path.get_file().get_basename(), chief_voice.global_position)   # a11y440: its subtitle
	if debug: print("[audio-space] chief says ", chief_voice.stream.resource_path.get_file())

# ------------------------------------------------------------------ docks
var docks_on := true
var docks_done := false
var crane_snd: Array = []    # [crane node, player, last yaw, level]
var rope_t := 6.0
var birds_t := 10.0
const FISH_STALLS := [Vector3(69.6, 1.4, 41.6), Vector3(104.4, 7.4, -36.6)]
const MOORING := [Vector3(79.2, 1.6, 18.8), Vector3(95.3, 5.6, -13.6), Vector3(105.4, 7.6, -40.2)]

## an ambient loop at a spot: on the Amb bus, so it ducks under dialogue, dips in the pause menu and muffles under cover
func _loop3(n: String, pos: Vector3, db: float, unit: float, maxd: float, parent: Node) -> AudioStreamPlayer3D:
	if not Snd.streams.has(n): return null
	var s: AudioStream = Snd.stream(n).duplicate()
	if "loop" in s: s.loop = true
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.bus = "Amb"; p.volume_db = db; p.unit_size = unit; p.max_distance = maxd
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	parent.add_child(p); p.global_position = pos
	p.play(randf() * maxf(s.get_length() - 1.0, 0.0))
	return p

func _update_docks(dt: float) -> void:
	if not docks_done:
		docks_done = true
		var dl: Node = Game.level.get_node_or_null("DocksLook")
		if dl == null: docks_on = false; return
		for c in dl.get("cranes"):
			var node: Node3D = c[0]
			var p := _loop3("docks_crane_motor", node.global_position + Vector3(0, 9.0, 0), -40.0, 10.0, 70.0, self)
			if p: crane_snd.append([node, p, node.rotation.y, 0.0])
		for f in FISH_STALLS: _loop3("docks_fish_market", f, -5.0, 6.0, 38.0, self)
		if debug: print("[audio-space] docks: %d cranes" % crane_snd.size())
	for e in crane_snd:
		var node: Node3D = e[0]
		if not is_instance_valid(node): continue
		var w := absf(angle_difference(float(e[2]), node.rotation.y)) / maxf(dt, 0.001)
		e[2] = node.rotation.y
		e[3] = move_toward(float(e[3]), clampf(w / 0.07, 0.0, 1.0), dt * 1.5)
		var p: AudioStreamPlayer3D = e[1]
		p.volume_db = -12.0 + linear_to_db(maxf(float(e[3]), 0.02))
		p.pitch_scale = 0.85 + 0.25 * float(e[3])
	var pp: Vector3 = Game.player.global_position
	var d := _director()
	if debug and d and d.area == "docks" and Engine.get_process_frames() % 180 == 0:
		print("[audio-space] docks area=%s cranes=%s" % [d.area if d else "?", crane_snd.map(func(e): return "%.2f" % e[3])])
	var at_docks: bool = d != null and d.area == "docks"
	rope_t -= dt
	if rope_t <= 0.0:
		rope_t = randf_range(5.0, 11.0)
		var m: Vector3 = MOORING.pick_random()
		if m.distance_to(pp) < 32.0:
			Snd.at("docks_rope_creak", m, -2.0, 0.1, 0.5)
			if debug: print("[audio-space] rope creak ", m)
	birds_t -= dt
	if birds_t <= 0.0:
		birds_t = randf_range(14.0, 26.0)
		if at_docks and not (d and d.combat):
			var a := randf() * TAU
			Snd.at("docks_skybirds", pp + Vector3(cos(a) * 14.0, randf_range(8.0, 14.0), sin(a) * 14.0), -4.0, 0.1, 1.0)
			if debug: print("[audio-space] skybirds")

# ------------------------------------------------------------------ Signal Mast
var mast_on := true
var mast_done := false
var relay_t := 3.0
var chatter_t := 6.0
# final coordinates, from mast_look.gd (the yard, the antenna farm, the office, the kiosks)
const MAST_YARD := Vector3(2.9, 6.6, -41.0)
const MAST_FARM := Vector3(4.0, 11.0, -63.5)
const MAST_RELAYS := [Vector3(2.4, 6.0, -41.0), Vector3(37.4, 4.0, -48.0), Vector3(26.0, 10.0, -57.7)]
const MAST_RADIOS := [Vector3(26.0, 10.5, -57.0), Vector3(6.6, 7.0, -41.0), Vector3(1.6, 8.0, -61.2), Vector3(37.0, 5.0, -50.6)]

func _update_mast(dt: float) -> void:
	if not mast_done:
		mast_done = true
		if Game.level.get_node_or_null("MastLook") == null:
			if debug: print("[audio-space] no MastLook under ", Game.level.name)
			mast_on = false; return
		_loop3("mast_transformer_buzz", MAST_YARD, -4.0, 3.5, 26.0, self)
		_loop3("mast_antenna_hum", MAST_FARM, -6.0, 6.0, 45.0, self)
		# the antenna spire (mast_build.gd's SPIRE, carried along by the Spread pass), up near its top
		var sp: Vector3 = preload("res://scripts/level/layout/spread.gd").at(Vector3(20.6, 0.0, -40.6))
		_loop3("mast_antenna_hum", Vector3(sp.x, 30.0, sp.z), -2.0, 10.0, 60.0, self)
		if debug: print("[audio-space] mast: spire at ", sp)
	var pp: Vector3 = Game.player.global_position
	relay_t -= dt
	if relay_t <= 0.0:
		relay_t = randf_range(3.5, 8.0)
		var r: Vector3 = MAST_RELAYS.pick_random()
		if r.distance_to(pp) < 24.0:
			Snd.at("mast_relay_click", r, 1.0, 0.08, 0.3)
			if debug: print("[audio-space] relay click ", r)
	chatter_t -= dt
	if chatter_t <= 0.0:
		chatter_t = randf_range(7.0, 15.0)
		var c: Vector3 = MAST_RADIOS.pick_random()
		var d := _director()
		if c.distance_to(pp) < 28.0 and not (d and d.combat):
			Snd.at("mast_radio_chatter", c, -5.0, 0.12, 1.0)
			if debug: print("[audio-space] radio chatter ", c)
