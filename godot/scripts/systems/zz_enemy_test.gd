extends Node
## Enemy / boss test harness. Does nothing unless the game is started with `-- --enemy-test[=mode]`
## (add --no-bots so the story doesn't run alongside). Modes:
##   boss    (default) Vesk at the Crane Yard arena entrance, the Crane Bot drops in
##   boss2   as boss, then knocks it to 50% after the intro: watch the jib rip and phase 2
##   crew    a Work Crew of three marches at Vesk in the empty arena and builds barricades
##   bots    Scrap Rollers and Tin Hornets in the arena
##   chief   the Crew Chief mini-boss and its squad (boss bar; fight time printed when done), on the Relay
##           Pylon deck with its hazards as in the story (`--et-yard`: in the empty Crane Yard arena as before)
##   welder  two Spot Welders and a Scrap Roller (the autoplayer hops the weld beads)
##   skirmish  with --at=lantern|gangway|cableway: no arena, the route skirmish there is fought (use --et-bot)
##   patch   two Patch Drones with a Spot Welder, a Plated Roller and a Scrap Roller to look after
##   mix     a Work Crew plus a Scrap Roller, a Plated Roller, a Tin Hornet and a Scrap Hoarder (foes41: the level's
##           roster applies, so on level 1 the hoarder comes as a Plated Roller; `--et-all-foes` for the hoarder)
##   hoarder two Scrap Hoarders and a Scrap Roller (the autoplayer flanks the scrap wall, leaves the
##           landing rings and hits a hoarder while its magnet is empty)
##   plated  three Plated Rollers (armoured: bolts glance off, a wrench/stomp/slam cracks the shell)
##   zone    with --story-from=<zone id> (no --no-bots): Vesk is put into that story zone and fights its real
##           waves where they really happen (the boss zone too); ends when the zone clears (balance runs)
##   tour    the whole boss fight in order: intro, a magnet slam, the phase change, a jib sweep that
##           Vesk double-jumps over, then a ride up the track rail into the cab (good with --et-snap)
## Extra flags:
##   --et-all-foes        (foes41) every enemy type spawns as asked, whatever the level's roster (welder, patch and
##                        hoarder modes do this by themselves)
##   --et-force=<attack>  boss always picks this attack (slam, spray, crew, sweep, quake; deck once Overtime is done)
##   --et-spec=<s>        (boss33) fight the Crane Bot with that spec from chars/crane_spec.gd: skyharbor, mk2, legacy
##   --et-god             Vesk's hull is refilled every frame
##   --et-grind           (phase 2) put Vesk on the track rail each time it unlocks: tests the cab strike
##   --et-wrench          Vesk wrenches any roller that gets close (tests Return to Sender)
##   --et-kill            chips the boss down steadily (tests the phase change and death)
##   --et-fast            allow many physics steps per rendered frame (slow software renders reach the
##                        interesting part sooner)
##   --et-skip1           tour: skip the phase 1 slam and go straight to the phase change
##   --et-cam             a fixed overview camera on the fight (for screenshots); --et-close[=kind]: close-up on the nearest bot
##   --et-jump            Vesk double-jumps over the sweeping jib (on in tour mode)
##   --et-nojump          the autoplayer doesn't hop Spot Welder beads
##   --et-notrip          zone mode on turbines / mast: travel between switches is instant (no trip time)
##   --et-noedge          the autoplayer doesn't step back from the arena edge (tests the boss arena lip)
##   --et-oldedge         zone mode on a raised fight deck (the Roof Gardens): the old edge rule (walk at the target,
##                        which may hover out over the drop) and no put-back after a fall (a fall off the Gardens
##                        respawned Vesk on a terrace checkpoint below, and he walked off it again and again)
##   --et-bot             a simple autoplayer fights: aims at the nearest bot, fires, strafes, dashes away
##                        (a bot it can't see from the camera counts as 6 m further off, so it shoots the hornet
##                        in view rather than a roller behind a stall; `--et-blind` keeps plain nearest-first)
##                        from fusing rollers and locked-on hornets, wrenches rollers that get close
##   --et-noflank         the autoplayer keeps shooting a Scrap Hoarder's wall from where it is (the old way) instead
##                        of closing in round the side and wrenching it
##   --et-diag            every few seconds print where each live bot is relative to Vesk (range, height, line of sight)
##   --et-style=<s>       which weapons the strong autoplayer uses (lancer, scatter, lobber, hive, mix, mix4, bloom: see _ap_style)
##   --et-wlv=<n>         (weapons25) every weapon starts at V-level n (1-5) with a full magazine: checks upgraded weapons
##   --et-weaker          (pace287) weaker still: a new player (slower, shakier aim, shorter bursts, stands still longer)
##   --et-weak            handicap the autoplayer toward an average player: slow, wobbly aim, fires in bursts,
##                        no dodge dashes, no Vent Lance / Dodger ping / boss-kit tricks (balance runs)
##   --et-secs=<s>        quit after s game seconds (headless runs default to 240) with a summary line
##   --et-stay            don't quit by itself when the fight is over
##   --et-nokit           the autoplayer ignores the boss finale kit (crane_finale.gd); by default it shoots the
##                        rivet buzzers, drops the counterweight and works the yard magnets when the crane is
##                        under them, vents the Arc Lancer into the shutters and pings when Dodger is charged
##   --et-trick=short,airburst  stage the finale kit's weapon tricks through combat's own code: a Petal Punch
##                        on the grounded slam magnet, a lobber bomb airbursting among the rivet buzzers
##   --et-snap=a@t,b@t    save a screenshot t seconds into each boss state a, b... to --et-out=<prefix>
##                        (<prefix>_<state>.png), then quit after the last one. Needs a rendering run.
## Prints "[enemy-test]" lines for boss state changes, hits on Vesk and kills.

const CraneBot := preload("res://scripts/cranebot.gd")
const CraneSpec := preload("res://scripts/chars/crane_spec.gd")
const Roster := preload("res://scripts/level/enemy_roster.gd")   # foes41
const ChiefKit := preload("res://scripts/chars/chief_kit.gd")

var mode := ""
var flags := {}
var boss: Node3D
var last := ""
var n := 0
var cam: Camera3D
var kill_t := 0.0
var grind_done := 0.0
var arena := Rect2()
var state_t := 0.0
var snaps: Array = []        # [state, delay, taken]
var snapping := false
var seen := {}
var jump_phase := 0
var kills := 0
var hurts := 0
var max_shake := 0.0      # settings check: peak camera trauma
var flash_jump := 0.0     # biggest one-frame jump in a boss lamp / Chief beacon glow (flashing lights setting)
var flash_last := {}
var downs := 0
var last_kill_t := 0.0
var bot_hits := 0         # hits Vesk landed on bots (Game.bot_hit), in the summary line
var flash_n := 0          # frames where a glow jumped by more than 2 (a strobe makes many)
## intro37: the wide strobe count. The line above only watches each bot's lamp_mat / beacon_mat; this one watches every
## emissive material and light the bots and the boss keep (eyes, lamps, the crane's gold rail, its alarm lights, the
## crew's hat lamps...) plus the explosions' flash lights, and prints the jumps > 2 per source on a "[enemy-test] strobe"
## line, so a reduce-flash pass can see what still strobes.
const STROBE_MATS := ["lamp_mat", "beacon_mat", "eye_mat", "eye_m", "rail_glow", "cab_glow", "mag_mat", "bulb_mat", "tip_mat",
	"bottle_mat", "lip_mat", "plate_mat", "lane_mat", "visor"]
const STROBE_ARRS := ["flash_mats", "lamp_mats", "eyes", "alarm_lights"]
const STROBE_LIGHTS := ["eye_light", "tip_light"]
var strobe := {}          # source -> [jumps > 2, biggest jump]
var strobe_last := {}     # material / light instance id -> last value
var strobe_seen := {}     # ids sampled this frame (a shared material counts once)

## l765: Dodger up and flying, as the story's launch leaves him. Setting only his state left his jets cold and his eye dim for the whole fight.
func _fly(dg: Node) -> void:
	dg.set("state", "follow")
	var dr: Node3D = dg.get("drone")
	if dr: dr.set("tilt", Vector3.ZERO); dr.set("hover", 1.0); dr.set("dim", 0.0)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--enemy-test": mode = "boss"
		elif a.begins_with("--enemy-test="): mode = a.substr(13)
		elif a.begins_with("--et-"):
			var kv := a.substr(5).split("=")
			flags[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if mode == "":
		set_physics_process(false); set_process(false)
		return
	if mode == "tour": flags["god"] = "1"; flags["jump"] = "1"
	# foes41: the modes built round a type level 1's roster leaves out field it as asked; `--et-all-foes` makes any
	# mode (mix, zone, boss...) field every type as written (the level's roster otherwise applies, as in the story)
	if mode in ["welder", "patch", "hoarder"] or flags.has("all-foes"): Roster.force_all = true
	if flags.has("fast"): Engine.max_physics_steps_per_frame = 30
	if flags.has("snap"):
		for part in String(flags.snap).split(","):
			var kv := part.split("@")
			snaps.append([kv[0], float(kv[1]) if kv.size() > 1 else 0.5, false])
	print("[enemy-test] mode ", mode, " flags ", flags)
	weak = flags.has("weak") or flags.has("weaker")
	weaker = flags.has("weaker")
	Engine.set_meta("et_log", true)
	Snd.line_started.connect(func(id, _sp, txt): if String(id).begins_with("dodger_call"): print("[enemy-test] dodger: ", txt))
	Game.player_fell.connect(func():
		falls += 1
		print("[enemy-test] vesk fell off, last pos ", ap_last, " respawn ", Game.player.respawn_pos, " arena ", arena)
		_zone_putback())
	Game.player_downed.connect(func(): downs += 1; print("[enemy-test] vesk knocked out"))
	Game.player_hurt.connect(func(h): hurts += 1; print("[enemy-test] vesk hurt, hull ", h, " t=", snappedf(float(n) / Engine.physics_ticks_per_second, 0.01)))
	Game.bot_killed.connect(func(b, _p, k): kills += 1; last_kill_t = float(n) / Engine.physics_ticks_per_second; print("[enemy-test] killed ", k, " returned_to_sender=", b.get_meta("returned_to_sender", false)))
	Game.bot_hit.connect(func(_b, _a): bot_hits += 1)
	Game.slam_landed.connect(func(hit): print("[enemy-test] slam landed hit=", hit, " t=", snappedf(float(n) / Engine.physics_ticks_per_second, 0.01)))
	Game.shot_parried.connect(func(): print("[enemy-test] parry t=", snappedf(float(n) / Engine.physics_ticks_per_second, 0.01)))
	Game.close_call.connect(func(): print("[enemy-test] close call t=", snappedf(float(n) / Engine.physics_ticks_per_second, 0.01)))
	Game.boss_health.connect(func(nm, f): print("[enemy-test] boss_health ", nm, " ", snappedf(f, 0.01)))
	_setup.call_deferred()

func _setup() -> void:
	arena = Game.level.islands.get("arena", Rect2(-18, -112, 36, 30))
	if flags.has("wlv") and Game.combat:
		var cb = Game.combat
		var lv := clampi(int(flags.wlv), 1, 5)
		for id in cb.ORDER:
			cb.wdata[id].xp = 0 if lv <= 1 else int(cb.XP_STEPS[lv - 2])
			cb.wdata[id].ammo = cb.max_ammo(id)
		cb.weapon_changed.emit(cb.current)
	if flags.has("probe"): _probe_edges.call_deferred()
	var c := arena.get_center()
	if mode == "skirmish": print("[enemy-test] vesk starts at ", Game.player.global_position.snapped(Vector3(0.1, 0.1, 0.1))); return
	if mode == "zone": _zone_setup(); return     # --enemy-test=skirmish --at=<route>: the autoplayer fights a route skirmish where Vesk starts
	_place_player(Vector3(c.x, 0.1, arena.end.y - 3.0), PI)
	if mode == "tour": _place_player(Vector3(c.x + 3.5, 0.1, c.y + 3.0), PI)
	match mode:
		"boss", "boss2", "tour":
			# by the Crane Yard Dodger always flies with Vesk (so his ping works as it does in the story)
			var dg: Node = Game.main.get_node_or_null("Dodger")
			if dg and dg.get("state") == "crashed": _fly(dg)
			boss = CraneBot.new(); boss.combat = Game.combat; boss.player = Game.player
			if flags.has("spec"): boss.spec = CraneSpec.apply_flags(CraneSpec.by_id(String(flags.spec)))     # (boss33)
			boss.spawn_roller = func(p: Vector3): Game.main.spawn_bot("roller", p, arena)
			Game.main.add_child(boss)
			boss.spawn(Vector3(c.x, 0, c.y - 5.0), arena)
			if flags.has("force"): boss.force_next = flags.force
			if mode == "tour": boss.force_next = "slam"
			Game.boss_started.emit("CRANE BOT")
		"crew", "mix":
			Game.main.spawn_bot("crew", Vector3(c.x, 0, c.y - 10.0), arena)
			if mode == "mix":
				for i in 2: Game.main.spawn_bot("roller" if i == 0 else "plated", Vector3(c.x - 6 + i * 12, 0, c.y + 4), arena)
				Game.main.spawn_bot("hornet", Vector3(c.x + 6, 0, c.y), arena)
				Game.main.spawn_bot("hoarder", Vector3(c.x - 6, 0, c.y - 2), arena)
		"hoarder":
			for i in 2: Game.main.spawn_bot("hoarder", Vector3(c.x - 5 + i * 10, 0, c.y - 5), arena)
			Game.main.spawn_bot("roller", Vector3(c.x, 0, c.y - 8), arena)
		"chief":
			var L: Node3D = Game.level
			if not flags.has("yard") and L.islands.has("mast_pylon"):
				var pr: Rect2 = L.islands.mast_pylon; var py: float = L.heights.get("mast_pylon", 13.0)
				var pc := pr.get_center()
				deck_spot = Vector3(pc.x - 2.5, py + 0.1, pc.y + 0.5)     # (clear of the cable's rail end)
				deck = pr; deck_y = py
				_place_player(deck_spot, PI * 0.5)
				var dg: Node = Game.main.get_node_or_null("Dodger")
				if dg and dg.get("state") == "crashed": _fly(dg)
				Game.main.spawn_bot("chief", Vector3(pc.x + 1.0, py, pc.y - 2.0), pr)
				arena = pr.grow(1.5)     # (the autoplayer's edge rule: the deck is railed, only 10.5 m across)
			else:
				Game.main.spawn_bot("chief", Vector3(c.x, 0, c.y - 6), arena)
		"welder":
			for i in 2: Game.main.spawn_bot("welder", Vector3(c.x - 5 + i * 10, 0, c.y - 4), arena)
			Game.main.spawn_bot("roller", Vector3(c.x, 0, c.y - 8), arena)
		"patch":
			Game.main.spawn_bot("welder", Vector3(c.x - 5, 0, c.y - 6), arena)
			Game.main.spawn_bot("plated", Vector3(c.x + 5, 0, c.y - 5), arena)
			Game.main.spawn_bot("roller", Vector3(c.x, 0, c.y - 8), arena)
			for i in 2: Game.main.spawn_bot("patch", Vector3(c.x - 3 + i * 6, 0, c.y - 9), arena)
		"plated":
			for i in 3: Game.main.spawn_bot("plated", Vector3(c.x - 5 + i * 5, 0, c.y - 4), arena)
		"bots":
			for i in 3: Game.main.spawn_bot("roller", Vector3(c.x - 5 + i * 5, 0, c.y - 4), arena)
			for i in 2: Game.main.spawn_bot("hornet", Vector3(c.x - 4 + i * 8, 0, c.y - 8), arena)

## Ends the run (exit code 0) once the fight is over: the boss gone after dying, or every bot and crew
## cleared. A time cap (--et-secs, 240 s by default when headless) ends it too, with exit code 0 as long
## as no script went wrong; the summary line says which.
func _check_done() -> void:
	if snaps.size() > 0 or flags.has("stay"): return
	var t := float(n) / Engine.physics_ticks_per_second
	var cap := float(flags.get("secs", "240" if DisplayServer.get_name() == "headless" else "0"))
	var why := ""
	if mode == "zone" and zone_done: why = "zone cleared"
	elif boss:
		if not is_instance_valid(boss) or (seen.has("dying") and boss.state == "off"): why = "boss defeated"
	elif mode == "skirmish" and t > 3.0:
		var rs: Node = Game.main.get_node_or_null("RouteSkirmish")
		if rs and (rs.get("active") as Dictionary).is_empty() and int(rs.get("started")) > 0: why = "skirmish over"
	elif mode in ["crew", "mix", "bots", "plated", "welder", "chief", "patch", "hoarder"] and t > 2.0:
		if get_tree().get_nodes_in_group("bots").filter(func(b): return not b.dead).is_empty() \
				and get_tree().get_nodes_in_group("crews").is_empty():
			why = "all bots cleared"
	if why == "" and cap > 0.0 and t >= cap: why = "time cap"
	if why == "": return
	if mode == "zone" and Game.combat:
		print("[balance] zone %s diff %s weak %s upg %s result %s fight_t %.1f dmg %d downs %d hits %d kills %d max_hull %d sprockets %d" % [zone_id, Game.combat.diff().name,
			flags.has("weak"), not Game.data.unlocked.keys().filter(func(k): return String(k).begins_with("hull_plate")).is_empty(), why,
			t - zone_t0 if zone_t0 >= 0.0 else -1.0, Game.combat.dmg_taken, downs, hurts, kills, Game.combat.max_hull, Game.nuts()] + (" deck_exits %d" % deck_exits) + (" travels %d" % travels) + (" falls %d" % falls))
	var us: Node = Game.main.get_node_or_null("Unstick")
	print("[enemy-test] done (%s) t=%.2f kills %d bot hits %d vesk hits %d hops %d flanks %d zone exits %d unstick moves %d calls %d%s" % [why, t, kills, bot_hits, hurts, ap_hops, ap_flanks, ap_outs,
		int(us.moves) if us else 0, int(us.calls) if us else 0, (" deck exits %d" % deck_exits) if deck.size.x > 0.0 else ""])
	if why == "time cap" and Game.player:     # what was left (a stalled fight: where the last bots are stuck)
		var pp0: Vector3 = Game.player.global_position
		for b in get_tree().get_nodes_in_group("bots"):
			if b.dead: continue
			print("[enemy-test] left: %s at %s d=%.1f seen=%s state=%s (last kill %.0f s before the cap)" % [b.kind(), b.global_position.snapped(Vector3(0.1, 0.1, 0.1)), (b.global_position - pp0).length(), _ap_sees(b), b.get("state"), t - last_kill_t])
	if not pol_stats.is_empty(): print("[enemy-test] boss polish: ", pol_stats)
	if not kit_stats.is_empty(): print("[enemy-test] boss kit: ", kit_stats, " vents ", Game.combat.vents, " airbursts ", Game.combat.airbursts, " punches ", Game.combat.punches, " locked volleys ", Game.combat.locked_volleys)
	if Game.combat:
		var c = Game.combat
		print("[enemy-test] settings: difficulty %s max_hull %d hull %d damage taken %d knockouts %d shots fired %d | shake x%.2f peak trauma %.2f | hit-stop %s, hit-stop %.2f s slow-mo %.2f s | flashing %s (biggest glow jump %.2f, %d jumps > 2) | aim assist %.2f | subs large %s solid %s" % [
			c.diff().name, c.max_hull, c.hull, c.dmg_taken, downs, c.shots_fired, Game.shake_scale, max_shake,
			"reduced" if Game.hitstop_reduced else "on", FX.stop_total, FX.slow_total, "reduced" if Game.reduce_flash else "on", flash_jump, flash_n,
			Game.cam.assist_strength if Game.cam and "assist_strength" in Game.cam else -1.0,
			Game.hud.sub_large if Game.hud else false, Game.hud.sub_solid if Game.hud else false])
		print("[enemy-test] strobe: ", strobe_line())
	set_physics_process(false)
	get_tree().quit.call_deferred(0)

func _strobe_one(src: String, o: Object) -> void:
	var v := 0.0
	if o is StandardMaterial3D: v = (o as StandardMaterial3D).emission_energy_multiplier if (o as StandardMaterial3D).emission_enabled else 0.0
	elif o is Light3D: v = (o as Light3D).light_energy if (o as Node).is_inside_tree() and (o as Light3D).visible else 0.0
	else: return
	var id := o.get_instance_id()
	if strobe_seen.has(id): return
	strobe_seen[id] = true
	var last: float = strobe_last.get(id, 0.0 if o is Light3D else v)   # a light that pops in jumps from dark
	strobe_last[id] = v
	var j := absf(v - last)
	if not strobe.has(src): strobe[src] = [0, 0.0]
	if j > 2.0: strobe[src][0] += 1
	strobe[src][1] = maxf(strobe[src][1], j)

func _strobe_sample() -> void:
	strobe_seen.clear()
	for b in get_tree().get_nodes_in_group("bots") + ([boss] if boss and is_instance_valid(boss) else []):
		if not is_instance_valid(b): continue
		var cls: String = (b.get_script().resource_path.get_file().get_basename() if b.get_script() else "node")
		for k in STROBE_MATS:
			var m = b.get(k)
			if is_instance_valid(m) and m is Object: _strobe_one(cls + "." + k, m)
		for k in STROBE_LIGHTS:
			var l = b.get(k)
			if is_instance_valid(l) and l is Object: _strobe_one(cls + "." + k, l)
		for k in STROBE_ARRS:
			var arr = b.get(k)
			if not (arr is Array): continue
			for e in arr:
				var o = e.get("mat") if e is Dictionary else e
				if is_instance_valid(o) and o is Object: _strobe_one(cls + "." + k, o)
	for c in FX.get_children():
		if c is OmniLight3D: _strobe_one("fx.explosion_light", c)

func strobe_line() -> String:
	var keys := strobe.keys().filter(func(k): return strobe[k][0] > 0)
	keys.sort_custom(func(a, b): return strobe[a][0] > strobe[b][0])
	var tot := 0
	var parts := []
	for k in keys: tot += strobe[k][0]; parts.append("%s %d (max %.1f)" % [k, strobe[k][0], strobe[k][1]])
	return "flashing %s: %d glow jumps > 2 over %d sources | %s" % ["reduced" if Game.reduce_flash else "on", tot, strobe.size(), ", ".join(parts) if parts.size() > 0 else "none"]

func _place_player(p: Vector3, yaw: float) -> void:
	var pl := Game.player
	pl.global_position = p; pl.velocity = Vector3.ZERO; pl.respawn_pos = p
	pl.face_yaw = yaw; Game.cam.yaw = yaw

func _physics_process(dt: float) -> void:
	n += 1
	if Game.cam and "shake" in Game.cam: max_shake = maxf(max_shake, Game.cam.shake)
	for b in get_tree().get_nodes_in_group("bots") + ([boss] if boss and is_instance_valid(boss) else []):
		for k in ["lamp_mat", "beacon_mat"]:
			var m = b.get(k) if is_instance_valid(b) else null
			if m is StandardMaterial3D:
				var id: int = m.get_instance_id()
				if flash_last.has(id):
					var j := absf(m.emission_energy_multiplier - flash_last[id])
					flash_jump = maxf(flash_jump, j); if j > 2.0: flash_n += 1
				flash_last[id] = m.emission_energy_multiplier
	_strobe_sample()
	if mode == "zone": _zone_step()
	if flags.has("diag") and n % 30 == 0 and not nan_seen:     # --et-diag: name the first node whose transform went non-finite
		for nd in Game.main.find_children("*", "Node3D", true, false):
			var gp: Vector3 = (nd as Node3D).global_position
			if not gp.is_finite() or not (nd as Node3D).global_basis.x.is_finite():
				nan_seen = true; print("[diag] non-finite transform: ", nd.get_path(), " parent ", nd.get_parent().get_script().resource_path if nd.get_parent().get_script() else nd.get_parent().name); break
	if flags.has("diag") and n % 240 == 0 and Game.player:     # --et-diag: every 4 s, where the live bots are relative to Vesk
		var pp0: Vector3 = Game.player.global_position
		var cb = Game.combat
		print("[diag] t=%d vesk at %s locked %s weapon %s cool %.2f heat %.2f over %s fire %s" % [n / 60, pp0.snapped(Vector3(0.1, 0.1, 0.1)), Game.input_locked, cb.current, cb.cool, cb.heat, cb.overheated, Input.is_action_pressed("fire")])
		var sp := Game.main.get_world_3d().direct_space_state
		for b in get_tree().get_nodes_in_group("bots"):
			if b.dead: continue
			var q := PhysicsRayQueryParameters3D.create(pp0 + Vector3(0, 1.2, 0), b.center()); q.collision_mask = 1
			var h := sp.intersect_ray(q)
			# and from the camera (where the crosshair ray starts): what blocks it, if anything
			var qc := PhysicsRayQueryParameters3D.create(Game.cam.camera.global_position, b.center()); qc.collision_mask = 1
			var hc := sp.intersect_ray(qc)
			var cam_los: String = "true" if hc.is_empty() else "blocked by %s" % (hc.collider as Node).name
			var mv := ""
			if b is CharacterBody3D: mv = " v=%.1f wall=%s" % [Vector2(b.velocity.x, b.velocity.z).length(), (b as CharacterBody3D).is_on_wall()]
			print("[diag] t=%d %s at %s d=%.1f dy=%.1f hp=%.1f los=%s cam=%s state=%s%s" % [n / 60, b.kind(), b.global_position.snapped(Vector3(0.1, 0.1, 0.1)), (b.global_position - pp0).length(), b.global_position.y - pp0.y, b.hp, h.is_empty(), cam_los, b.get("state"), mv])
	_check_done()
	if flags.has("god") and Game.combat: Game.combat.hull = Game.combat.max_hull
	if boss and is_instance_valid(boss):
		var s := "%s p%d" % [boss.state, boss.phase]
		state_t += dt
		if boss.get("fin") and is_instance_valid(boss.fin): kit_stats = boss.fin.stats
		if boss.get("pol") and is_instance_valid(boss.pol): pol_stats = boss.pol.stats
		if s != last:
			last = s; state_t = 0.0; seen[boss.state] = true
			print("[enemy-test] t=%.2f boss %s hp %.0f" % [float(n) / Engine.physics_ticks_per_second, s, boss.hp])
		if mode == "boss2" and boss.phase == 1 and boss.state == "idle" and boss.hp > boss.BOSS_HP * 0.5:
			boss._hurt(boss.hp - boss.BOSS_HP * 0.5 + 1.0)
		if mode == "tour": _tour()
		if flags.has("trick"): _trick(dt)
		if flags.has("jump") and boss.state in ["sweep", "sweep_end"]: _jump_over()
		elif jump_phase != 0: jump_phase = 0; Input.action_release("jump")
		if flags.has("kill") and boss.state not in ["off", "intro", "rip", "dying", "overtime", "deck"]:     # (lets the polish beats play out)
			kill_t -= dt
			if kill_t <= 0.0: kill_t = 0.25; boss.damage(4.0, boss.center(), Vector3.ZERO)
		if flags.has("grind") and boss.phase == 2 and not boss.rail.locked and not Game.player.riding and boss.state in ["idle", "spray", "crew", "jib_stuck"]:
			grind_done -= dt
			if grind_done <= 0.0:
				grind_done = 3.0
				var r: Dictionary = boss.rail
				var p0: Vector3 = r.path.to_global(r.curve.sample_baked(0.3))
				var p1: Vector3 = r.path.to_global(r.curve.sample_baked(1.3))
				Game.player.global_position = p0 + Vector3(0, 0.1, 0)
				Game.player.velocity = (p1 - p0).normalized() * 13.0
				Game.player.rail_cool = 0.0
				print("[enemy-test] put vesk on the track rail")
		if flags.has("cam"): _overview(boss.global_position)
	elif flags.has("cam"):
		_overview(Vector3(arena.get_center().x, 0, arena.get_center().y - 6))
	for c in get_tree().get_nodes_in_group("crews"):
		var cs := "%s %d/%d builds %d barricades %d" % [c.state, c.members.size(), 3, c.builds, c.barricades.size()]
		if c.get_meta("et_last", "") != cs:
			c.set_meta("et_last", cs); print("[enemy-test] t=%.2f crew %s" % [float(n) / Engine.physics_ticks_per_second, cs])
	if flags.has("bot"): _autoplay(dt)
	else: _deck_check()
	if flags.has("stomp"):
		stomp_t -= dt
		if stomp_t <= 0.0:
			stomp_t = 2.5
			for b in get_tree().get_nodes_in_group("bots"):
				if not b.dead and b.has_method("_launch") and b.state == "chase":
					print("[enemy-test] drop vesk on a roller, hp ", b.hp)
					Game.player.global_position = b.global_position + Vector3(0, 3.5, 0); Game.player.velocity = Vector3.ZERO
					break
	if flags.has("wrench"):
		for b in get_tree().get_nodes_in_group("bots"):
			if b.dead or not b.has_method("_launch"): continue
			var d: Vector3 = b.global_position - Game.player.global_position
			if Vector2(d.x, d.z).length() < 2.4 and absf(d.y) < 1.0 and b.state != "drop":
				var face := Vector3(d.x, 0, d.z).normalized()
				Game.combat.melee(Game.player.global_position, face)
				print("[enemy-test] wrenched a roller")
				break

var stomp_t := 3.0
var weak := false
var weaker := false       # pace287 (`--et-weaker`): a newer player than --et-weak: slower and shakier aim, shorter bursts, longer still spells
var nan_seen := false
var weak_t := 0.0
var zone_id := ""
var zone_done := false
var zone_t0 := -1.0
var zone_placed := false
var zone_spot := Vector3.ZERO     # where zone mode put Vesk in (and puts him back if he wanders out for good)

## zone mode: wait for the story to head to the zone, then put Vesk in it (the story starts it as he enters)
func _zone_setup() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--story-from="): zone_id = a.substr(13)
	Game.zone_cleared.connect(func(id): if id == zone_id: zone_done = true)
	Game.zone_entered.connect(func(id): if id == zone_id: zone_t0 = float(n) / Engine.physics_ticks_per_second)
	var dg: Node = Game.main.get_node_or_null("Dodger")
	if dg and dg.get("state") == "crashed" and zone_id not in ["junkyard"]: _fly(dg)

func _zone_step() -> void:
	var st: Node = Game.story
	if st == null or st.index < 0 or st.index >= st.zones.size(): return
	var z: Dictionary = st.zones[st.index]
	if not zone_placed and z.id == zone_id:
		zone_placed = true
		var r: Rect2 = z.rect
		arena = r
		print("[balance] zone %s kind '%s' waves %s rect %s" % [zone_id, z.get("kind", ""), z.get("waves", z.get("guards", [])), r])
		var cr := get_tree().get_nodes_in_group("crate")
		print("[balance] crates in the level: %d (big %d)" % [cr.size(), cr.filter(func(x): return x.get("big")).size()])
		var c := r.get_center()
		zone_spot = Vector3(c.x, float(z.get("y", 0.0)) + 0.3, c.y + r.size.y * 0.25)
		_place_player(zone_spot, PI)
		if zone_id == "mast_pylon":     # the railed pylon deck: as chief mode, put the autoplayer back if it walks off
			var pc := r.get_center()
			deck = r; deck_y = float(z.get("y", 0.0)); deck_spot = Vector3(pc.x - 2.5, deck_y + 0.1, pc.y + 0.5)
			_place_player(deck_spot, PI * 0.5)
			arena = r.grow(1.5)
	if zone_placed and boss == null and st.get("boss") and is_instance_valid(st.boss) and st.boss_dropped: boss = st.boss
var kit_stats := {}
var pol_stats := {}
var ap_ping := 0
var ap_strafe := 1.0
var ap_strafe_t := 0.0
var ap_dash_cd := 0.0
var ap_slam := 0
var ap_slam_t := 0.0
func _ap_hold(a: String, on: bool) -> void:
	if on and not Input.is_action_pressed(a): Input.action_press(a)
	elif not on and Input.is_action_pressed(a): Input.action_release(a)

## chief mode: the autoplayer backs off the deck's open edges or grabs the cable now and then: back on the deck
func _deck_check() -> bool:
	var pl := Game.player
	var pp := pl.global_position
	if deck.size.x <= 0.0 or (pp.y > deck_y - 3.0 and deck.grow(1.5).has_point(Vector2(pp.x, pp.z))): return false
	deck_exits += 1; print("[enemy-test] left the deck at ", pp.snapped(Vector3(0.1, 0.1, 0.1)), ": put back")
	pl.respawn_pos = deck_spot; pl.respawn()     # (respawn() also drops a cable ride)
	return true

var ap_qjump := 0
var deck := Rect2()           # chief mode: the pylon deck (the autoplayer is put back on it if it leaves)
var deck_y := 0.0
var deck_spot := Vector3.ZERO
var deck_exits := 0
var ap_hops := 0
var ap_last := Vector3.ZERO
## Camera line of sight to a bot (world geometry only), cached for a few frames.
var ap_seen := {}
func _ap_sees(b: Node3D) -> bool:
	if flags.has("blind"): return true
	var id := b.get_instance_id()
	var e: Array = ap_seen.get(id, [-100, true])
	if n - int(e[0]) < 12: return e[1]
	var q := PhysicsRayQueryParameters3D.create(Game.cam.camera.global_position, b.center()); q.collision_mask = 1
	var ok: bool = Game.main.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	ap_seen[id] = [n, ok]
	return ok

func _autoplay(dt: float) -> void:
	var pl := Game.player
	var pp := pl.global_position
	if pp.y > -2.0: ap_last = pp
	if _deck_check(): return
	# quake rings (boss last stand): hop each one as it arrives
	if boss and is_instance_valid(boss) and not boss.quake_rings.is_empty():
		var dq := Vector2(pp.x - boss.global_position.x, pp.z - boss.global_position.z).length()
		var soon := false
		for q in boss.quake_rings:
			var gap: float = dq - float(q.r)
			if gap > 0.4 and gap < 2.2: soon = true
		if soon and ap_qjump == 0 and pl.is_on_floor():
			Input.action_press("jump"); ap_qjump = 1; print("[enemy-test] jump a quake ring")
	# Spot Welder seams: hop the bead as it arrives (it runs at 9 m/s), step off a chalk line under us
	for s in get_tree().get_nodes_in_group("weld_seams"):
		if flags.has("nojump"): break
		var rel: Vector3 = pp - s.a; rel.y = 0
		var along: float = rel.dot(s.dir)
		var side: float = (rel - s.dir * along).length()
		if side > 0.9 or pp.y - s.a.y > 0.4: continue
		var ahead: float = along - float(s.front)
		if s.state == "run" and ahead > 0.2 and ahead < 2.2 and ap_qjump == 0 and pl.is_on_floor():
			Input.action_press("jump"); ap_qjump = 1; ap_hops += 1
	if ap_qjump > 0:
		ap_qjump += 1
		if ap_qjump > 12: Input.action_release("jump"); ap_qjump = 0
	var best: Node3D = null
	var bd := INF
	var threat := false
	for b in get_tree().get_nodes_in_group("bots"):
		if b.dead: continue
		var d: float = (b.global_position - pp).length()
		# a tethered Patch Drone counts as much nearer (the autoplayer hits it first, as a player should)
		var pri := d - (6.0 if b.get("state") == "tether" and b.has_method("shielding") else 0.0) + (6.0 if not _ap_sees(b) else 0.0)
		# a Scrap Hoarder with its wall turned this way: shoot something else first (a weak player is slower to notice)
		if b.has_method("walled_from") and b.walled_from(pp): pri += 2.0 if weak else 5.0
		if pri < bd: bd = pri; best = b
		if b.get("state") == "fuse" and d < 3.2: threat = true
		if b.get("aiming") and float(b.get("fire_t")) < 0.3: threat = true
	var kit: Node = boss.fin if boss and is_instance_valid(boss) and boss.get("fin") and is_instance_valid(boss.fin) and not flags.has("nokit") and not weak else null
	if kit:
		for b in get_tree().get_nodes_in_group("boss_parts"):
			if b.dead: continue
			var pri: float = (b.global_position - pp).length() - 5.0
			if pri < bd: bd = pri; best = b
	# the Crew Chief's pylon: set off the junction / counterweight when the Chief is in reach
	if (mode == "chief" or (mode == "zone" and zone_id == "mast_pylon")) and not flags.has("nokit") and not weak:
		var hz: Node3D = ChiefKit.ap_pick(get_tree(), pp)
		if hz: best = hz; bd = (hz.global_position - pp).length()
	if best == null and boss and is_instance_valid(boss) and not boss.dead and boss.state not in ["off", "intro", "dying"]:
		best = boss; bd = (boss.global_position - pp).length()
	if kit and best == boss:
		# the yard's machinery when the crane is under it
		if kit.cw and kit.cw.over and not kit.cw.dead: best = kit.cw
		for m in kit.magnets:
			if m.state == "ready" and m._steel_in() and (m.center() - pp).length() < 26.0: best = m
		# Dodger charged: ping
		var pn: Node = Game.main.get_node_or_null("DodgerPing")
		if ap_ping > 0:
			ap_ping -= 1
			if ap_ping == 0: Input.action_release("dodger_ping")
		elif pn and pn.is_unlocked() and pn.charge >= pn.MAX and boss.state not in ["rip", "intro"]:
			Input.action_press("dodger_ping"); ap_ping = 2; print("[enemy-test] ping")
	act_zone = mode == "zone" and Game.story and Game.story.active and Game.story.current_id() == zone_id and Game.story.zones[Game.story.index].get("kind", "") == "activate"
	if act_zone:
		for sp in Game.story.zones[Game.story.index].switches:     # the pier Vesk is on is the arena (he may ride a rail on)
			var isl: String = sp.get("squad", {}).get("island", "")
			var ir: Rect2 = Game.level.islands.get(isl, Rect2())
			if ir.size.x > 0.0 and ir.has_point(Vector2(pp.x, pp.z)) and absf(pp.y - float(Game.level.heights.get(isl, 0.0))) < 2.0: arena = ir
		var sw_pick := _ap_switch(pp, best, bd)
		if sw_pick: best = sw_pick; bd = (best.global_position - pp).length()
		elif best and not _ap_engageable(best, pp): best = null; bd = INF
	if best: bd = (best.global_position - pp).length()
	if best == null:
		for a in ["fire", "move_left", "move_right", "move_back", "move_forward", "dash", "melee"]: _ap_hold(a, false)
		return
	var to: Vector3 = (best.center() - Game.cam.camera.global_position).normalized()
	var k := 1.0 - exp(-((1.6 if weaker else 2.5) if weak else 7.0) * dt)
	var wob := 0.0
	if weak: weak_t += dt; wob = (sin(weak_t * 1.7) * 0.07 + sin(weak_t * 4.3) * 0.04) * (1.7 if weaker else 1.0)     # a hand that drifts off target
	Game.cam.yaw += angle_difference(Game.cam.yaw, atan2(to.x, to.z) + wob) * k
	Game.cam.pitch = lerpf(Game.cam.pitch, asin(clampf(to.y, -1, 1)), k)
	var vent: bool = not weak and ((kit != null and float(kit.shut_t) > 0.0) or (mode == "chief" and not flags.has("nokit") and ChiefKit.ap_shielded(get_tree()))) and Game.combat.current == "arc_lancer" and Game.combat.heat >= Game.combat.VENT_MIN + 0.05 and Game.combat.fire_held >= Game.combat.VENT_HOLD
	var burst := fmod(weak_t, 1.9) < (0.9 if weaker else 1.25) if weak else true     # weak: fires in bursts, not non-stop
	_ap_hold("fire", not flags.has("dodge") and not flags.has("slam") and not vent and burst)
	ap_strafe_t -= dt
	if ap_strafe_t <= 0.0: ap_strafe_t = randf_range(1.2, 2.6); ap_strafe = -ap_strafe
	# a small deck (the dish deck): turn the strafe round before it carries Vesk over the side, as a player would
	var small := arena.size.x > 0.0 and (arena.size.x < 12.0 or arena.size.y < 12.0)
	if small:
		var rt: Vector3 = Game.cam.camera.global_basis.x; rt.y = 0.0
		var ahead := pp + rt.normalized() * ap_strafe * 1.6
		if not arena.grow(-0.9).has_point(Vector2(ahead.x, ahead.z)): ap_strafe = -ap_strafe; ap_strafe_t = randf_range(1.2, 2.6)
	var still := (weak and fmod(weak_t, 5.0) < (2.9 if weaker else 2.2)) or perch     # weak: plants its feet to aim for a while
	_ap_hold("move_left", ap_strafe < 0.0 and not still); _ap_hold("move_right", ap_strafe > 0.0 and not still)
	var roller_close: bool = best.has_method("_launch") and bd < 5.0
	# near the arena edge (circle-strafing drifts outward): step back in toward the fight
	if mode == "skirmish":     # the "arena" is the skirmish's own deck (the cableway station is only 8 m across)
		var rs: Node = Game.main.get_node_or_null("RouteSkirmish")
		if rs and not (rs.get("active") as Dictionary).is_empty(): arena = (rs.active.rect as Rect2).grow(3.5)
		elif Game.story and Game.story.index >= 0 and Game.story.index < Game.story.zones.size():   # a story fight (e.g. --story-from=mast_pylon)
			arena = (Game.story.zones[Game.story.index].rect as Rect2).grow(3.5)
	var em := minf(4.5, minf(arena.size.x, arena.size.y) * 0.3)
	if _raised_zone(): em = 2.0     # an open roof: a player notices the drop late, and steps back from it then
	var edge := arena.size.x > 0.0 and not small and not arena.grow(-em).has_point(Vector2(pp.x, pp.z)) and not flags.has("noedge")
	if perch:     # a small perch (the spire lookout): plant the feet, no strafing off the edge
		_ap_hold("move_left", false); _ap_hold("move_right", false); edge = false
	if edge and mode == "skirmish": _ap_hold("move_left", false); _ap_hold("move_right", false)
	# zone mode: wandered right out of the fight (backed off over the conveyor bridge, say): walk back to the
	# middle of the zone, as a player would, instead of pushing at the bots through a fence
	var out := edge and mode == "zone" and not act_zone and not arena.grow(2.0).has_point(Vector2(pp.x, pp.z))
	if out and not ap_out: ap_out = true; ap_outs += 1; print("[enemy-test] left the zone at ", pp.snapped(Vector3(0.1, 0.1, 0.1)), ": heading back in")
	elif not out and ap_out and arena.grow(-em).has_point(Vector2(pp.x, pp.z)): ap_out = false; ap_out_t = 0.0
	if ap_out:
		ap_out_t += dt
		if ap_out_t > 8.0:     # a fence in the way: the walk back is the traversal test's job, put it back in
			print("[enemy-test] still out of the zone after 8 s: put back")
			_place_player(zone_spot, Game.cam.yaw); ap_out = false; ap_out_t = 0.0
	if (edge and (act_zone or _raised_zone())) or ap_out:
		# activate zones spread over small piers: at the edge, step back in toward the middle of the pier
		# (not toward the target, which may be a hornet out over the drop)
		var cf: Vector3 = -Game.cam.camera.global_basis.z; cf.y = 0.0
		var cr: Vector3 = Game.cam.camera.global_basis.x; cr.y = 0.0
		var ac := arena.get_center()
		var toc := Vector3(ac.x - pp.x, 0, ac.y - pp.z).normalized()
		var f := cf.normalized().dot(toc); var r := cr.normalized().dot(toc)
		_ap_hold("move_forward", f > 0.3); _ap_hold("move_back", f < -0.3)
		_ap_hold("move_right", r > 0.3); _ap_hold("move_left", r < -0.3)
	else:
		_ap_hold("move_back", roller_close and best.get("state") != "fuse" and not edge)
		_ap_hold("move_forward", edge)
	if perch and act_zone and best in Game.story.switches:     # the windy lookout: lean into the crank so a gust doesn't carry Vesk off the perch
		var fl: Vector3 = best.global_position - pp; fl.y = 0.0
		_ap_hold("move_forward", fl.length() > 1.4)
	ap_dash_cd -= dt
	_ap_hold("dash", false)
	# --et-parry: swing the wrench just as an enemy shot arrives
	if flags.has("parry"):
		var incoming := false
		for sh in Game.combat.shots:
			var to_me: Vector3 = pp + Vector3(0, 0.9, 0) - sh.node.global_position
			if to_me.length() < 3.2 and to_me.dot(sh.vel) > 0.0 and not sh.get("reflected", false): incoming = true
			if incoming:
				var ty := atan2(-to_me.x, -to_me.z)
				pl.face_yaw = ty
				break
		_ap_hold("melee", incoming)
		_ap_hold("fire", false)
		return
	# --et-dodge: dash just as an enemy shot is about to arrive (exercises the close-call dodge)
	if flags.has("dodge"):
		threat = false
		for sh in Game.combat.shots:
			var to_me: Vector3 = pp + Vector3(0, 0.9, 0) - sh.node.global_position
			if to_me.length() < 3.0 and to_me.dot(sh.vel) > 0.0: threat = true
	if threat and ap_dash_cd <= 0.0 and not weak and not perch: Input.action_press("dash"); ap_dash_cd = 0.7     # no dodge dash off a perch
	# Scrap Hoarder: get out of the landing rings; flank a scrap wall (keep strafing one way, dash round it)
	if _ap_deck(pp): pass
	elif not edge and _ap_rings(pp, dt): pass
	elif best.has_method("walled_from") and best.walled_from(pp):
		ap_strafe_t = maxf(ap_strafe_t, 0.4)
		if not weak and ap_dash_cd <= 0.0 and bd < 10.0: Input.action_press("dash"); ap_dash_cd = 1.5; ap_flanks += 1
		if not flags.has("noflank") and not edge:
			# flank as a player is told to: close in while circling (up close a strafe outruns the wall's turn),
			# shooting as soon as the side opens, and wrench it if still facing it (the melee below scatters the scrap)
			_ap_hold("move_forward", bd > 3.2); _ap_hold("move_back", false)
			_ap_hold("move_left", ap_strafe < 0.0); _ap_hold("move_right", ap_strafe > 0.0)
			if not ap_walled: ap_walled = true; ap_flanks += 1
	else: ap_walled = false
	# --et-slam: every few seconds near a ground bot: jump, double jump, slam down onto it
	if flags.has("slam"):
		ap_slam_t -= dt
		match ap_slam:
			0:
				if ap_slam_t <= 0.0 and pl.grounded and bd < 6.0 and best.has_method("_launch"): Input.action_press("jump"); ap_slam = 1; ap_slam_t = 0.35
			1:
				if ap_slam_t <= 0.0: Input.action_release("jump"); Input.action_press("jump"); ap_slam = 2; ap_slam_t = 0.3
			2:
				if pl.velocity.y < 0.0:
					Input.action_release("jump"); Input.action_press("melee"); ap_slam = 3; ap_slam_t = 0.1
					print("[enemy-test] slam press, height %.1f" % pl._air_height())
			3:
				if ap_slam_t <= 0.0: Input.action_release("melee"); ap_slam = 0; ap_slam_t = 3.0
		return
	# a switch right under Vesk's nose (bolts would fly past it): whack it with the wrench, as a player would
	var sw_close: bool = act_zone and perch and best in Game.story.switches and bd < 1.8 and n % 30 < 6
	var mel: bool = sw_close or (best.has_method("_launch") and bd < 2.3 and best.get("state") == "chase") or (best.has_method("walled_from") and bd < 2.5)
	if flags.has("style"): mel = _ap_style(dt, best, bd, mel)
	_ap_hold("melee", mel)

## --et-style=<lancer|scatter|lobber|hive|mix> (combat24 measurements, with --all-weapons): which weapons the
## strong autoplayer fights with. A single weapon is kept in hand (and fired as the default autoplayer does);
## "mix" plays as a player who mixes: wrench whatever is in reach (a ground bot within 2.6 m), the Scatter Bloom for
## a bot within 5 m, the Thump Lobber for a Scrap Hoarder behind its wall or armoured plating at range, the Arc
## Lancer otherwise, letting go of fire for a Vent Lance once the heat is past 0.6. "mix4" (weapons25) is "mix" that
## also picks the Seeker Hive for a flier (hornet, welder, patch drone) more than 7 m off. "bloom" (weapons25) holds
## the Scatter Bloom as "scatter" does but closes in on a ground bot 2.5-7 m off, as a Bloom player is meant to.
var ap_style_t := 0.0
var ap_vent_rel := 0
func _ap_style(dt: float, best: Node3D, bd: float, mel: bool) -> bool:
	var c = Game.combat
	var style: String = flags.style
	ap_style_t -= dt
	if style != "mix" and style != "mix4":
		var want := { lancer = "arc_lancer", scatter = "scatter_bloom", bloom = "scatter_bloom", lobber = "thump_lobber", hive = "seeker_hive" }.get(style, "arc_lancer") as String
		if c.current != want and c.usable(want) and (c.ammo(want) > 0 or not c.uses_ammo(want)): c.equip(want)
		elif c.uses_ammo(c.current) and c.ammo(c.current) <= 0: c.equip("arc_lancer")
		if style == "bloom" and c.current == "scatter_bloom":
			var fl: bool = best.get("flier") == true or best.is_in_group("hornets") or String(best.call("kind") if best.has_method("kind") else "") in ["hornet", "welder", "patch"]
			if not fl and bd < 7.0 and bd > 2.5 and best.get("state") != "fuse": _ap_hold("move_forward", true); _ap_hold("move_back", false)
		return mel
	var flier: bool = best.get("flier") == true or best.is_in_group("hornets") or String(best.call("kind") if best.has_method("kind") else "") in ["hornet", "welder", "patch"]
	var plated: bool = float(best.get("armor") if best.get("armor") != null else 0.0) > 0.0
	var walled: bool = best.has_method("walled_from") and best.walled_from(Game.player.global_position)
	var pick := "arc_lancer"
	if bd < 5.0 and not flier and c.usable("scatter_bloom") and c.ammo("scatter_bloom") > 0: pick = "scatter_bloom"
	elif (walled or (plated and bd > 4.0)) and c.usable("thump_lobber") and c.ammo("thump_lobber") > 0: pick = "thump_lobber"
	elif style == "mix4" and flier and bd > 7.0 and c.usable("seeker_hive") and c.ammo("seeker_hive") > 0: pick = "seeker_hive"
	if c.current != pick and ap_style_t <= 0.0: c.equip(pick); ap_style_t = 0.5
	# wrench anything on the ground in reach (taps, so the combo runs)
	var close: bool = bd < 2.6 and not flier
	# close in on a ground bot a few metres off to wrench it (not a fusing roller), then fight on from there
	if not flier and bd < 6.5 and bd > 2.0 and best.get("state") != "fuse" and not walled:
		_ap_hold("move_forward", true); _ap_hold("move_back", false)
	# the Vent Lance: let go of fire for a frame once hot
	if ap_vent_rel > 0:
		ap_vent_rel -= 1; _ap_hold("fire", false)
	elif c.current == "arc_lancer" and c.heat >= 0.6 and c.fire_held >= c.VENT_HOLD and not c.overheated:
		ap_vent_rel = 2; _ap_hold("fire", false)
	return close and n % 14 < 3

## Crane Bot Live Deck (chars/crane_polish.gd): step sideways onto a dark plate while the plates under Vesk tell.
## The strong autoplayer moves at once; a weak one reacts 0.7 s into the tell, and misses one tell in four.
var ap_deck_skip := {}
func _ap_deck(pp: Vector3) -> bool:
	if boss == null or not is_instance_valid(boss) or boss.get("pol") == null or not is_instance_valid(boss.pol): return false
	var pol: Node = boss.pol
	var sx: float = pol.safe_x(pp)
	if sx == INF: return false
	if weak:
		if pol.ph == "tell" and float(pol.pt) < 0.7: return false
		var key := "%d_%d" % [int(pol.deck_n), int(pol.pulse)]
		if not ap_deck_skip.has(key): ap_deck_skip[key] = randf() < 0.25
		if ap_deck_skip[key]: return false
	if sx == pp.x:
		for k in ["move_forward", "move_back", "move_left", "move_right"]: _ap_hold(k, false)
		return true
	var e := Vector3(signf(sx - pp.x), 0, 0)
	var cf: Vector3 = -Game.cam.camera.global_basis.z; cf.y = 0.0
	var cr: Vector3 = Game.cam.camera.global_basis.x; cr.y = 0.0
	var f := cf.normalized().dot(e); var r2 := cr.normalized().dot(e)
	_ap_hold("move_forward", f > 0.3); _ap_hold("move_back", f < -0.3)
	_ap_hold("move_right", r2 > 0.3); _ap_hold("move_left", r2 < -0.3)
	return true

## Scrap Hoarder rings: if Vesk stands in one, step out (away from its centre). The strong autoplayer moves
## as soon as the rings show; a weak one only once the scrap is in the air, and only on most throws.
var ap_flanks := 0
var ap_out := false       # zone mode: outside the zone, walking back to its middle
var ap_outs := 0
var ap_out_t := 0.0
var ap_walled := false    # flanking a Scrap Hoarder's wall right now (counted once per approach)
var ap_ring_skip := {}
func _ap_rings(pp: Vector3, _dt: float) -> bool:
	var esc := Vector3.ZERO
	for h in get_tree().get_nodes_in_group("hoarders"):
		if h.dead: continue
		var flying: bool = h.state == "bare"
		if h.state != "wind" and not flying: continue
		if weak:
			if not flying: continue
			var key: int = h.get_instance_id()
			if not ap_ring_skip.has(key) or int(ap_ring_skip[key][0]) != int(h.tosses):
				ap_ring_skip[key] = [int(h.tosses), randf() < 0.35]
			if ap_ring_skip[key][1]: continue
		for p in h.plates:
			var r: Node3D = p.ring
			if not r.visible: continue
			var d := Vector3(pp.x - r.global_position.x, 0, pp.z - r.global_position.z)
			if d.length() < 1.3: esc += d.normalized() if d.length() > 0.05 else Vector3.RIGHT
	if esc == Vector3.ZERO: return false
	var cf: Vector3 = -Game.cam.camera.global_basis.z; cf.y = 0.0
	var cr: Vector3 = Game.cam.camera.global_basis.x; cr.y = 0.0
	var e := esc.normalized()
	var f := cf.normalized().dot(e); var r2 := cr.normalized().dot(e)
	_ap_hold("move_forward", f > 0.3); _ap_hold("move_back", f < -0.3)
	_ap_hold("move_right", r2 > 0.3); _ap_hold("move_left", r2 < -0.3)
	return true

## activate zones (--enemy-test=zone on turbines / mast): the autoplayer plays the objective like a player. It
## fights the bots that can reach it, whacks a switch it is standing at, and once nothing is left to fight it
## heads for the next switch: walks if it is close, else travels there (a teleport to the switch's `stand`
## spot: the rails and climbs in between are the traversal test's job, but the trip first costs the time a player
## would spend on them, standing exposed; --et-notrip skips that). It waits out a spin-up it started. On a perch
## (the spire lookout) it leans into the crank against the gusts, wrenches it at point blank and never dodge-dashes.
var perch := false
var act_zone := false

## zone mode: a story fight on a raised deck with open drops round it (the Roof Gardens, 8.8 m up)
func _raised_zone() -> bool:
	if mode != "zone" or flags.has("oldedge") or deck.size.x > 0.0 or not Game.story or not Game.story.active or Game.story.current_id() != zone_id: return false
	var z: Dictionary = Game.story.zones[Game.story.index]
	return z.get("kind", "") == "" and float(z.get("y", 0.0)) >= 2.0

## after a fall off a raised fight deck, a player climbs back up to the fight: the autoplayer is put back on it
## (the fall's hull point still counts) instead of fighting from wherever the last checkpoint was
func _zone_putback() -> void:
	if not _raised_zone() or zone_spot == Vector3.ZERO: return
	var z: Dictionary = Game.story.zones[Game.story.index]
	var rp: Vector3 = Game.player.respawn_pos
	if (z.rect as Rect2).grow(2.0).has_point(Vector2(rp.x, rp.z)) and absf(rp.y - float(z.get("y", 0.0))) < 2.0: return
	_place_player(zone_spot, Game.player.face_yaw)

var falls := 0
var travels := 0
var ap_wait := 0.0
var trip_sw: Node3D = null
var trip_t := 0.0
func _ap_engageable(b: Node3D, pp: Vector3) -> bool:
	var d: Vector3 = b.global_position - pp
	if Vector2(d.x, d.z).length() > 30.0: return false
	return b.get("flier") or absf(d.y) < 4.0

func _ap_switch(pp: Vector3, best: Node3D, bd: float) -> Node3D:
	var st: Node = Game.story
	var z: Dictionary = st.zones[st.index]
	var near_sw: Node3D = null
	var next_sw: Node3D = null
	var nd := INF
	for sw in st.switches:
		if not is_instance_valid(sw) or sw.dead: continue
		var d: float = (sw.global_position - pp).length()
		if d < 3.2 and absf(sw.global_position.y - pp.y) < 1.5: near_sw = sw
		if d < nd: nd = d; next_sw = sw
	if near_sw: return near_sw          # standing at it: whack it first
	if best and _ap_engageable(best, pp): return null
	var sz: Node = Game.main.get_node_or_null("SkyZones")
	if sz and not sz.off:
		for s in sz.tb: if s.state == "spin": ap_wait = 1.0
	ap_wait -= get_physics_process_delta_time()
	if ap_wait > 0.0 or next_sw == null: return null
	var dv: Vector3 = next_sw.global_position - pp
	if Vector2(dv.x, dv.z).length() < 12.0 and absf(dv.y) < 1.5: return next_sw
	# the trip takes the time a player would spend on the rails and climbs (Vesk stands where he is meanwhile, so the
	# bots still get their shots in); `--et-notrip` teleports at once as before
	if trip_sw != next_sw:
		trip_sw = next_sw
		trip_t = 0.0 if flags.has("notrip") else (Vector2(dv.x, dv.z).length() / 8.0 + absf(dv.y) / 2.5) * (1.3 if weak else 1.0)
	trip_t -= get_physics_process_delta_time()
	if trip_t > 0.0: return null
	trip_sw = null
	var i := int(next_sw.get_meta("index"))
	var spec: Dictionary = z.switches[i]
	var to: Vector3 = spec.get("stand", next_sw.global_position + next_sw.global_basis.z * 3.0 + Vector3(0, 0.3, 0))
	travels += 1
	print("[enemy-test] travel to switch %d at %s (from %s, best %s)" % [i, to.snapped(Vector3(0.1, 0.1, 0.1)), pp.snapped(Vector3(0.1, 0.1, 0.1)), best])
	_place_player(to, atan2(to.x - next_sw.global_position.x, to.z - next_sw.global_position.z))
	var sq: Dictionary = spec.get("squad", {})
	var L: Node = Game.level
	if sq.has("island") and L.islands.has(sq.island): arena = L.islands[sq.island]
	elif L.islands.has("dish_deck") and (L.islands.dish_deck as Rect2).has_point(Vector2(to.x, to.z)) and absf(to.y - 20.3) < 1.0: arena = L.islands.dish_deck
	else: arena = Rect2()
	perch = arena.size.x < 5.0 or arena.size.y < 5.0     # the spire lookout: plant the feet
	ap_wait = 0.6
	return null

func _overview(at: Vector3) -> void:
	if cam == null:
		cam = Camera3D.new(); cam.fov = 62; Game.main.add_child(cam)
	cam.current = true
	if flags.has("close"):
		# --et-close: a close-up on the nearest bot (for looking at models and hit reactions)
		var nb: Node3D = null
		for b in get_tree().get_nodes_in_group("bots"):
			if flags.close != "1" and b.kind() != flags.close: continue     # --et-close=<kind>: that kind only
			if not b.dead and (nb == null or b.global_position.distance_to(Game.player.global_position) < nb.global_position.distance_to(Game.player.global_position)): nb = b
		if nb:
			var bc: Vector3 = nb.center()
			cam.global_position = bc + Vector3(2.2, 1.3, 2.6) * (1.0 if flags.close == "1" else 2.0)
			cam.look_at(bc + Vector3(0, 0.3, 0))
			return
	var mid := (at + Game.player.global_position) * 0.5
	if deck.size.x > 0.0:
		# the pylon deck is small: from Vesk's side of the Chief, a little off his shoulder, so its front shows
		var ch: Node3D = null
		for b in get_tree().get_nodes_in_group("bots"): if not b.dead and b.get("kit") != null: ch = b
		if ch:
			var d: Vector3 = ch.kit.chief_fwd()
			cam.global_position = ch.global_position + d * 6.0 + d.cross(Vector3.UP) * 3.0 + Vector3(0, 3.2, 0)
			cam.look_at(ch.global_position + Vector3(0, 1.0, 0))
			return
	cam.global_position = mid + Vector3(15, 10, 9)
	cam.look_at(mid + Vector3(0, 1.2, 0))

var trick_t := 0.0
var trick_done := {}
func _trick(dt: float) -> void:
	var kit: Node = boss.get("fin")
	if kit == null or not is_instance_valid(kit): return
	var want: String = flags.trick
	trick_t -= dt
	if want.contains("short") and not trick_done.has("short") and boss.state == "hold" and state_t > 0.15:
		trick_done["short"] = true
		var m: Vector3 = boss.magnet.global_position
		var from := m + Vector3(2.2, 0.0, 0.0); from.y = boss.floor_y + 0.1
		Game.player.global_position = from
		Game.combat.wdata["scatter_bloom"].ammo = maxi(4, Game.combat.wdata["scatter_bloom"].ammo)
		var muzzle := from + Vector3(0, 1.2, 0)
		Game.combat._petal_punch(muzzle, (m + Vector3(0, 0.5, 0) - muzzle).normalized(), 1)
		print("[enemy-test] trick: petal punch on the magnet")
	if want.contains("airburst") and not trick_done.has("airburst"):
		var bz := get_tree().get_nodes_in_group("boss_parts")
		bz = bz.filter(func(b): return float(b.born) > 1.5)
		if bz.size() >= 2 and trick_t <= 0.0 and not trick_done.has("bomb"):
			var c := Vector3.ZERO
			for b in bz: c += (b as Node3D).global_position
			c /= bz.size()
			Game.combat._spawn_bomb(c + Vector3(0, 0.3, 0), Vector3.ZERO, 1, false)
			trick_done["bomb"] = true; trick_t = 0.15
		elif trick_done.has("bomb") and trick_t <= 0.0:
			trick_done["airburst"] = true
			print("[enemy-test] trick: airburst ", Game.combat._airburst())

## tour: slam first; after it, knock the boss to half; in phase 2 sweep, then ride the rail.
func _tour() -> void:
	if boss.phase == 1 and (seen.has("hold") or flags.has("skip1")) and boss.state == "idle" and boss.hp > boss.BOSS_HP * 0.5:
		boss._hurt(boss.hp - boss.BOSS_HP * 0.5 + 1.0)
	if boss.phase == 2:
		boss.force_next = "spray" if seen.has("sweep_end") else "sweep"
		if seen.has("sweep_end") and not seen.has("stunned"): flags["grind"] = "1"
		elif seen.has("stunned"): flags.erase("grind"); flags["kill"] = "1"

## Double-jump over the jib: jump when it is ~0.35 s away, boost near the top of the jump.
func _jump_over() -> void:
	var pl := Game.player
	var d := pl.global_position - boss.global_position
	var ap := atan2(d.x, d.z)
	var gap: float = angle_difference(boss.turn_yaw, ap) * boss.sweep_dir
	if gap < 0.0: gap += TAU
	var eta: float = gap / maxf(boss.spin_v, 2.6)
	match jump_phase:
		0:
			if eta < 0.5 and pl.is_on_floor(): Input.action_press("jump"); jump_phase = 1
		1:
			Input.action_release("jump"); jump_phase = 2
		2:
			if pl.velocity.y < 4.0: Input.action_press("jump"); jump_phase = 3; print("[enemy-test] double jump over the jib")
		3:
			if pl.is_on_floor(): Input.action_release("jump"); jump_phase = 0

var total_t := 0.0
var crew_state := ""
var crew_t := 0.0
func _process(dt: float) -> void:
	total_t += dt
	var st := ""
	var st_time := 0.0
	if boss and is_instance_valid(boss): st = boss.state; st_time = state_t
	else:
		var crews := get_tree().get_nodes_in_group("crews")
		if not crews.is_empty():
			if crews[0].state != crew_state: crew_state = crews[0].state; crew_t = 0.0
			crew_t += dt; st = crew_state; st_time = crew_t
	if snapping: return
	for sn in snaps:
		var hit_state: bool = (sn[0] == "t" and total_t >= sn[1]) or (st == sn[0] and st_time >= sn[1])
		if not sn[2] and hit_state:
			sn[2] = true; snapping = true
			await RenderingServer.frame_post_draw
			var path := "%s_%s.png" % [flags.get("out", "/tmp/claude-0/godot/enemy"), sn[0] if sn[0] != "t" else "t%d" % int(sn[1])]
			get_viewport().get_texture().get_image().save_png(path)
			print("[enemy-test] saved ", path)
			snapping = false
			if snaps.all(func(x): return x[2]): get_tree().quit()
			return

## --et-probe: which arena edges are walled (rays from inside to outside at knee height)
func _probe_edges() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var sp := Game.main.get_world_3d().direct_space_state
	var c := arena.get_center()
	for side in ["n", "s", "w", "e"]:
		var hits := 0; var tot := 0; var gaps: Array = []
		for i in 21:
			var u := lerpf(-0.95, 0.95, i / 20.0)
			var a: Vector3; var b: Vector3
			match side:
				"n": a = Vector3(c.x + u * arena.size.x * 0.5, 0.5, arena.position.y + 1.5); b = a + Vector3(0, 0, -3)
				"s": a = Vector3(c.x + u * arena.size.x * 0.5, 0.5, arena.end.y - 1.5); b = a + Vector3(0, 0, 3)
				"w": a = Vector3(arena.position.x + 1.5, 0.5, c.y + u * arena.size.y * 0.5); b = a + Vector3(-3, 0, 0)
				"e": a = Vector3(arena.end.x - 1.5, 0.5, c.y + u * arena.size.y * 0.5); b = a + Vector3(3, 0, 0)
			var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
			tot += 1
			var h := sp.intersect_ray(q)
			if h.is_empty(): gaps.append(snappedf(a.x if side in ["n", "s"] else a.z, 0.1))
			else: hits += 1
			# floor beyond?
		print("[enemy-test] edge %s walled %d/%d open at %s" % [side, hits, tot, gaps])
