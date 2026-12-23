extends Node
## Dodger, the drone sidekick. Starts crashed on the junkyard scrap pile (level.dodger_crash_pos) and becomes
## Vesk's shoulder follower when the "dodger_launch" zone is cleared. Runs the combo meter (kills chained
## within 3 s, bonus sprockets when a chain of 3+ ends), rates great shots out of ten (air kills, long shots,
## multi-kills) and barks: taunts, falls, grinds, Vesk's kills and overheats. His eye flickers orange
## when Shard 1 is read off the relay dish.
## Debug: --combo-demo fakes a chain of kills a second after the start (for screenshots).
## Life layer (scripts/dodger_life.gd, `--no-dodger-life` for the old shoulder spring): organic follow that
## keeps out of walls, Vesk's face and the camera's view of him, reactions to Vesk's big moments, and an idle
## look-around. `--dodger-test` (systems/zz_dodger_test.gd) measures it against the old follow.

const DroneActor := preload("res://scripts/cutscene/drone_actor.gd")
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")   # a11y497: LARGE text grows this too
const DodgerLife := preload("res://scripts/dodger_life.gd")
const COMBO_TIME := 3.0
const RATE_SCORES := [3, 5, 6, 7, 8, 9, 10]   # dodger_rate_1..7

var drone: Node3D
var state := "crashed"      # crashed | launch | follow
var crash_pos := Vector3(-12.5, 2.4, 74.5)
var vel := Vector3.ZERO
var t := 0.0
var spark_t := 2.0

# combo + ratings
var combo := 0
var combo_t := 0.0
var combo_peak := 0
var pending: Array = []      # kills waiting to be rated together (multi-kills)
var pending_t := 0.0
var rate_cd := 0.0
var bark_cd := 0.0
var taunt_t := 25.0
var grind_cd := 0.0
var was_riding := false
var was_hot := false
var orange_t := 0.0
var demo := false
## Hooks for in-play lines (lines61): emitted for every body beat; `kind` is one of dodger_life.gd's REACTIONS
## (hop roll spin flinch cheer peek curious duck point happy_loop), `at` is Dodger's position.
signal reacted(kind: String, at: Vector3)
var life: RefCounted = null      # dodger_life.gd (null with --no-dodger-life)

# UI
var layer: CanvasLayer
var meter: Control
var meter_a := 0.0
var pop_label: Label
var pop_sub: Label
var pop_t := 0.0
var bonus_label: Label
var bonus_t := 0.0
var font: Font

func _ready() -> void:
	var v = Game.level.get("dodger_crash_pos") if Game.level else null
	if v is Vector3: crash_pos = v
	drone = DroneActor.new(); drone.name = "DodgerDrone"; drone.scale = Vector3.ONE * 0.75
	preload("res://scripts/level/jitter263/jitter263.gd").per_frame(drone)   # jitter263: moved every drawn frame
	Game.main.add_child.call_deferred(drone)
	var args := OS.get_cmdline_user_args()
	var at_other := false
	for a in args: if a.begins_with("--at=") and a != "--at=start": at_other = true
	if args.has("--no-bots") or at_other or Game.is_complete("dodger_launch"):
		state = "follow"
	_place_start.call_deferred()
	Game.zone_cleared.connect(_on_zone_cleared)
	Game.progress_restored.connect(func(ids: Array):
		if ids.has("dodger_launch") and state == "crashed":
			state = "follow"; drone.tilt = Vector3.ZERO; drone.hover = 1.0; drone.dim = 0.0; drone.global_position = _target())
	Game.zone_entered.connect(_on_zone_entered)
	Game.bot_killed.connect(_on_kill)
	Game.player_fell.connect(func(): if state == "follow": _bark("dodger", "fall", 0.8); _emote("surprised", 1.4))
	Game.player_hurt.connect(func(h):
		if state != "follow": return
		_emote("surprised" if h > 2 else "sad", 1.2)
		if h <= 2: Snd.at("chars_dodger_worried", drone.global_position, -8, 0.05, 4.0)
		if h > 2: _bark.call_deferred("dodger", "hurt", 0.2))
	Game.combat_event.connect(_on_combat_event)
	Game.item_unlocked.connect(func(id): if id == "shard_1": orange_t = 7.0; _emote("angry", 6.0))
	Game.cutscene_started.connect(func(_id): if drone: drone.visible = false)
	Game.cutscene_finished.connect(func(_id): if drone: drone.visible = true)
	_build_ui()
	if not args.has("--no-dodger-life"): life = DodgerLife.new(self)
	if args.has("--combo-demo"): _combo_demo()

func _place_start() -> void:
	if state == "crashed":
		drone.global_position = crash_pos + Vector3(0, 0.25, 0)
		drone.tilt = Vector3(0.9, 0.4, 1.2); drone.hover = 0.0; drone.dim = 0.6
	elif Game.player:
		drone.global_position = _target()

func _on_zone_entered(id: String) -> void:
	if id == "junk_crash" and state == "crashed":
		# perks up when Vesk climbs over
		drone.dim = 0.2
		_emote("surprised", 1.2)
		var tw := drone.create_tween()
		tw.tween_property(drone, "tilt", Vector3(0.5, 0.2, 0.6), 0.25).set_trans(Tween.TRANS_BACK)
		tw.tween_property(drone, "tilt", Vector3(0.9, 0.4, 1.2), 0.4)

func _on_zone_cleared(id: String) -> void:
	if id == "dodger_launch" and state == "crashed": _launch()

func _launch() -> void:
	state = "launch"
	var p := drone.global_position
	_emote("happy", 2.5)
	Snd.at("chars_dodger_happy", p, -4, 0.0)
	FX.sparks(p + Vector3(0, 0.3, 0), Color(1, 0.75, 0.3), 16, 5.0)
	FX.ring(p, Color(0.4, 0.9, 1.0), 1.2)
	Snd.at("double_jump", p, -2)
	var tw := drone.create_tween().set_parallel()
	tw.tween_property(drone, "tilt", Vector3.ZERO, 0.6).set_trans(Tween.TRANS_BACK)
	tw.tween_property(drone, "global_position", p + Vector3(0, 3.0, 0), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(drone, "hover", 1.0, 0.8)
	tw.tween_property(drone, "dim", 0.0, 0.4)
	tw.tween_property(drone, "rotation:y", drone.rotation.y + TAU * 2.0, 1.0).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(func(): state = "follow"; vel = Vector3.ZERO)

func _target() -> Vector3:
	var pl := Game.player
	var yaw: float = pl.get("face_yaw") if pl.get("face_yaw") != null else 0.0
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(-cos(yaw), 0, sin(yaw))
	return pl.global_position + Vector3(0, 1.9 + sin(t * 1.1) * 0.08, 0) + right * -0.85 - fwd * 0.2

func _process(dt: float) -> void:
	t += dt
	if Game.player == null or drone == null or not drone.is_inside_tree(): return
	bark_cd -= dt; rate_cd -= dt; grind_cd -= dt
	match state:
		"crashed":
			spark_t -= dt
			if spark_t <= 0.0:
				spark_t = randf_range(2.0, 4.5)
				FX.sparks(drone.global_position + Vector3(0, 0.2, 0), Color(1, 0.75, 0.3), 5, 2.5)
		"follow":
			_follow(dt)
			_poll_barks(dt)
	# orange flicker after reading the shard
	if orange_t > 0.0:
		orange_t -= dt
		drone.orange = clampf(orange_t / 1.5, 0.0, 1.0)
	elif drone.orange > 0.0 and not Game.input_locked:
		drone.orange = 0.0
	_tick_combo(dt)
	_tick_ui(dt)

## Dodger Ping (systems/dodger_ping.gd): fly to a spot for a moment, then back to the shoulder.
var zip_t := 0.0
var zip_to := Vector3.ZERO
func ping_zip(to: Vector3, secs: float) -> void:
	if state != "follow": return
	zip_to = to; zip_t = secs

func _follow(dt: float) -> void:
	if life: life.follow(dt); return
	zip_t -= dt
	var zipping := zip_t > 0.0
	var goal := zip_to if zipping else _target()
	var p := drone.global_position
	# too far behind (a respawn, a long zip target, or the state went bad): pop back next to Vesk
	if not (p.is_finite() and vel.is_finite()) or p.distance_to(goal) > (40.0 if zipping else 16.0):
		FX.puff(goal, Color(0.6, 0.9, 1.0)); drone.global_position = goal; vel = Vector3.ZERO; return
	# critically damped spring toward the shoulder spot, solved exactly over the frame. (The old explicit
	# step blew up past dt ~0.24 s with the zip stiffness; set pieces re-zip Dodger every tick, so one long
	# frame - a hitch, a slow phone, --et-fast - sent him off to infinity and the renderer spammed
	# "instance_set_transform: !v.is_finite()".)
	var w := sqrt(70.0 if zipping else 38.0)
	var x0 := p - goal
	var j := vel + x0 * w
	var e := exp(-w * dt)
	drone.global_position = goal + (x0 + j * dt) * e
	vel = (vel - j * (w * dt)) * e
	# look at the nearest bot in a fight, else the way Vesk faces
	var look_yaw: float = Game.player.get("face_yaw") if Game.player.get("face_yaw") != null else drone.rotation.y
	var b := _nearest_bot(22.0)
	if b:
		var d: Vector3 = b.global_position - drone.global_position
		look_yaw = atan2(d.x, d.z)
	drone.rotation.y = lerp_angle(drone.rotation.y, look_yaw, 1.0 - exp(-6.0 * dt))
	var side := vel.dot(Vector3(cos(drone.rotation.y), 0, -sin(drone.rotation.y)))
	var ahead := vel.dot(Vector3(sin(drone.rotation.y), 0, cos(drone.rotation.y)))
	drone.tilt = drone.tilt.lerp(Vector3(clampf(ahead * 0.06, -0.4, 0.4), 0, clampf(side * 0.08, -0.5, 0.5)), 1.0 - exp(-8.0 * dt))

func _nearest_bot(r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead"): continue
		var d: float = (b as Node3D).global_position.distance_to(Game.player.global_position)
		if d < bd: bd = d; best = b
	return best

func _poll_barks(dt: float) -> void:
	if Game.input_locked: return
	var pl := Game.player
	var riding: bool = pl.get("riding") == true
	if riding and not was_riding and grind_cd <= 0.0:
		grind_cd = 25.0; _bark("dodger", "grind", 0.5)
	was_riding = riding
	var hot: bool = Game.combat != null and Game.combat.get("overheated") == true
	if hot and not was_hot:
		if Game.combat.has_method("heat_bark"): Game.combat.heat_bark(0.6)
		_emote("smug", 1.5)
	was_hot = hot
	taunt_t -= dt
	if taunt_t <= 0.0:
		taunt_t = randf_range(20.0, 35.0)
		if _nearest_bot(25.0): _bark("dodger", "taunt", 0.6); _emote("smug", 2.0)

## Dodger's eye pulls a face (scripts/cutscene/drone_actor.gd emote()).
func _emote(m: String, secs: float) -> void:
	if drone and drone.has_method("emote"): drone.emote(m, secs)

func _bark(who: String, kind: String, chance: float) -> void:
	if bark_cd > 0.0 and who == "dodger": return
	if Game.input_locked or (Snd.voice_player and Snd.voice_player.playing): return   # (not as a cutscene starts)
	if randf() > chance: return
	Snd.bark(who, kind)
	if who == "dodger": bark_cd = 4.0

## Fight reactions (Plated Rollers, Spot Welders, the Crane Bot's phase change and Quake Stomp): text barks in the
## subtitle strip, voiced, and a face. `--no-dodger-calls` turns them off.
var call_cd := {}
var calls_seen := {}
const CALLS := {
	"plated_seen": [["Plated one! Bolts just bounce off. Wrench it, or stomp it!"],
		["Another tin can. Wrench it!", "Armored roller! Crack the shell!", "That one's wearing a saucepan. Wrench!"]],
	"plated_crack": [["Shell's off! Now it's just a regular grumpy ball."],
		["Cracked it!", "Peeled like a tin of beans!", "Ha! No more armor for you."]],
	"boss_phase2": [["It ripped its own arm off. That's... commitment. Grind the track rail!"], ["Here we go again!"]],
	"welder_seen": [["Spot Welder! It torches a line across the floor. Hop the bead when it gets to you!"],
		["Welder! Watch the chalk line!", "Hot bead coming! Hop!", "Sparky's back. Jump!"]],
	"patch_seen": [["Patch Drone! It's taping that bot back together. Swat the drone first!"],
		["Patcher! Get the little one!", "Cut the tape!", "Medic bot! Hit it first!"]],
	"hoarder_seen": [["Scrap Hoarder! Bolts bounce off that junk wall. Get round the side, or wait till it throws!"],
		["Hoarder! Go round it!", "It's hiding behind its junk! Flank it!", "Wait for the throw, then smack it!"]],
	"hoarder_scatter": [["Ha! Its junk's all over the floor. Hit it now!"], ["It's bare! Go!", "Scrap's down, get in!"]],
	"welder_vent": [["It's overheated and venting! Smack it while it cools off!"],
		["Steam's up! Wrench it!", "It's cooling off, get in there!", "Overheated! Now!"]],
	"chief_seen": [["That's the Crew Chief! Knock out the boss and the whole crew falls apart!"], ["The Chief again!"]],
	"chief_rally": [["He's rallying them! Go for the Chief!"], ["Rally call! Hit the boss!", "He's whipping them up again!", "Megaphone! Ugh."]],
	"chief_dazed": [["Ha! Bulldozed a railing. Hit him while he's seeing stars!"], ["He's dizzy! Now!", "Wall one, Chief nil!", "Seeing stars! Hit him!"]],
	"chief_down": [["The Chief's down! Look at them run!"], ["Crew's scattering!"]],
	"chief_shield": [["He's hiding behind a sign! Get round the side, or vent a lance right through it!"],
		["Panel's up! Flank him!", "Round the side!", "Lance it!"]],
	"chief_medic": [["He's called a medic! Swat that Patch Drone before it tapes him back up!"], ["Medic drone! Get it!"]],
	"chief_fried": [["Ha! Fried his circuits on the junction! Hit him now!"], ["Zapped! Now!", "Extra crispy!", "Crackly! Get him!"]],
	"chief_flattened": [["Dropped the counterweight on him! He's seeing stars!"], ["Squashed! Hit him!", "Pancaked!"]],
	"boss_quake": [["It's rearing up! Jump the shockwaves, jump!"], ["Jump! Jump!", "Shockwaves! Up, up!", "Rings again! Hop!"]],
	# crane_polish.gd (--no-boss-polish): the last stand's Live Deck, and the blown fuse after it
	"boss_deck": [["The deck's going live! Get on a dark plate, or jump up on a block!"], ["Deck's sparking! Dark plates!", "The floor is live! Get up high!"]],
	"boss_drained": [["It blew its own fuse! Hit it now!"], ["Fuse is out! Now!"]],
}
const CALL_GAP := {"chief_seen": 999.0, "chief_rally": 9.0, "chief_dazed": 8.0, "chief_down": 999.0, "chief_shield": 14.0, "chief_medic": 999.0, "chief_fried": 8.0, "chief_flattened": 8.0, "welder_seen": 25.0, "patch_seen": 25.0, "hoarder_seen": 25.0, "hoarder_scatter": 12.0, "welder_vent": 10.0, "plated_seen": 25.0, "plated_crack": 12.0, "boss_phase2": 999.0, "boss_quake": 6.0, "boss_deck": 6.0, "boss_drained": 8.0}
const CALL_FACE := {"chief_seen": "surprised", "chief_rally": "angry", "chief_dazed": "happy", "chief_down": "happy", "chief_shield": "angry", "chief_medic": "surprised", "chief_fried": "happy", "chief_flattened": "happy", "welder_seen": "surprised", "patch_seen": "surprised", "hoarder_seen": "surprised", "hoarder_scatter": "happy", "welder_vent": "happy", "plated_seen": "surprised", "plated_crack": "happy", "boss_phase2": "surprised", "boss_quake": "surprised", "boss_deck": "surprised", "boss_drained": "happy"}
static var _no_calls := OS.get_cmdline_user_args().has("--no-dodger-calls")
## voice file kind per call (`--no-call-voice`: text only, as before). The Spot Welder and Crew Chief calls are
## art/voice_dodger_fight_calls.py (`--no-new-voice3` leaves just those as text).
## combat events Vesk also has a line for (vesk_calls.gd kind)
const VESK_SHARED := {"plated_crack": "crack"}
const CALL_VOICE := {"boss_deck": "deck", "boss_drained": "drained", "plated_seen": "plated", "plated_crack": "crack", "boss_phase2": "phase2", "boss_quake": "quake", "patch_seen": "patch", "hoarder_seen": "hoarder", "hoarder_scatter": "scatter",
	"welder_seen": "welder", "welder_vent": "vent", "chief_seen": "chief", "chief_rally": "rally", "chief_dazed": "dazed",
	"chief_down": "down", "chief_shield": "shield", "chief_medic": "medic", "chief_fried": "fried", "chief_flattened": "flattened"}
static var _no_call_voice := OS.get_cmdline_user_args().has("--no-call-voice")

func _on_combat_event(kind: String, _at: Vector3) -> void:
	if _no_calls or state != "follow" or not CALLS.has(kind): return
	var now := preload("res://scripts/level/f939/f939.gd").sec()
	if now < float(call_cd.get(kind, -1.0)): return
	var first := not calls_seen.has(kind) and not preload("res://scripts/level/truth302/truth302.gd").first_heard("dodger_%sFirst" % CALL_VOICE.get(kind, kind))   # truth302: not the whole lesson again after Continue
	# a moment Vesk reacts to as well: they take turns leading (systems/vesk_calls.gd); on his turn Dodger
	# holds back, and now and then chips in with a short line after him
	if VESK_SHARED.has(kind) and not first and Game.main:
		var vc: Node = Game.main.get_node_or_null("VeskCalls")
		if vc and vc.has_method("leads") and vc.leads(VESK_SHARED[kind]):
			call_cd[kind] = now + float(CALL_GAP.get(kind, 10.0))
			if randf() < 0.4: get_tree().create_timer(3.4, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_follow_up.bind(kind))
			return
	if not first and kind not in ["boss_quake", "boss_deck"] and randf() > 0.6: return
	# a warning always gets through; chatter waits for a quiet moment
	if kind not in ["boss_quake", "boss_deck"] and (Game.input_locked or (Snd.voice_player and Snd.voice_player.playing)):
		# the phase change is worth waiting for: try again once the current line is over
		# (so is the first sighting of a new enemy: the "how to beat it" line)
		var rk := "retry_" + kind
		if (kind == "boss_phase2" or (first and kind.ends_with("_seen"))) and int(call_cd.get(rk, 0)) < (4 if kind == "boss_phase2" else 16):
			call_cd[rk] = int(call_cd.get(rk, 0)) + 1
			get_tree().create_timer(1.2, not preload("res://scripts/level/f939/f939.gd").ON).timeout.connect(_on_combat_event.bind(kind, _at))
		return
	call_cd[kind] = now + float(CALL_GAP.get(kind, 10.0)); calls_seen[kind] = true
	var set_: Array = CALLS[kind][0 if first else 1]
	var i := randi() % set_.size()
	# voiced (audio/voice/dodger_<kind>_<n>, art/voice_dodger_calls.py): Snd.voice shows the same line as the subtitle
	var vid := "dodger_%s%s_%d" % [CALL_VOICE.get(kind, kind), "First" if first else "", i + 1]
	if not _no_call_voice and Snd.has_voice(vid): Snd.voice(vid, kind == "boss_quake" or (kind == "boss_deck" and not first))   # (the first waits for Grudd)
	else: Snd.line_started.emit("dodger_call_" + kind, "dodger", set_[i])
	_emote(CALL_FACE.get(kind, "surprised"), 1.6)
	if kind not in ["boss_quake", "boss_deck"]: bark_cd = maxf(bark_cd, 3.0)
	# a first sighting's "how to beat it" line is a teaching moment: the director spaces hints after it
	if first and kind.ends_with("_seen"): preload("res://scripts/systems/teach.gd").note("call_" + kind, 4.5)

## Dodger's short line after Vesk led a shared moment (only if the air is clear by then)
func _follow_up(kind: String) -> void:
	if state != "follow" or Game.input_locked or (Snd.voice_player and Snd.voice_player.playing): return
	var n: int = (CALLS[kind][1] as Array).size()
	var vid := "dodger_%s_%d" % [CALL_VOICE.get(kind, kind), randi() % n + 1]
	if not _no_call_voice and Snd.has_voice(vid): Snd.voice(vid)

# ---------------------------------------------------------------- combo meter and shot ratings
func _on_kill(_bot: Node, pos: Vector3, _kind: String) -> void:
	if state != "follow" or Game.player == null: return
	if not preload("res://scripts/level/rate305/rate305.gd").counts(_bot): return     # rate305: a self-destruct / story clean-up isn't Vesk's kill
	combo = combo + 1 if combo_t > 0.0 else 1
	combo_t = COMBO_TIME
	combo_peak = maxi(combo_peak, combo)
	if combo >= 2: Snd.play("combo_up", -8, 0.0)
	_emote("happy", 0.9 + minf(combo, 6) * 0.2)
	if combo in [3, 6, 10]: Snd.at("chars_dodger_happy", drone.global_position, -8, 0.05, 1.0)
	meter.set_meta("pop", 1.0)
	if combo in [3, 6, 10]: _bark("dodger", "combo", 0.8)
	if life and combo in [3, 6, 10]: life.react("cheer" if combo >= 10 else "roll" if combo >= 6 else "hop")
	var pl := Game.player
	var air: bool = not pl.is_on_floor() and pl.get("riding") != true
	pending.append({ air = air, dist = pl.global_position.distance_to(pos) })
	pending_t = 0.35

func _tick_combo(dt: float) -> void:
	if pending_t > 0.0:
		pending_t -= dt
		if pending_t <= 0.0: _rate(pending); pending = []
	if demo: combo_t = maxf(combo_t, 2.1); pop_t = maxf(pop_t, 1.0)
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0: _combo_end()

func _combo_end() -> void:
	if combo >= 3:
		var bonus := combo * 5
		Game.add_nuts(bonus)
		bonus_label.text = "CHAIN OF %d   +%d SPROCKETS" % [combo, bonus]
		bonus_t = 2.5
		_bark("dodger", "comboEnd", 0.7)
	combo = 0

func _rate(kills: Array) -> void:
	if kills.is_empty(): return
	var n := kills.size()
	var air := false
	var dist := 0.0
	for k in kills:
		air = air or k.air
		dist = maxf(dist, k.dist)
	var far := dist > 18.0
	if not (air or far or n >= 2): return
	var score := 4.0
	if air: score += 2.0
	if far: score += 1.0 + minf(2.0, (dist - 18.0) / 8.0)
	if n >= 2: score += 1.0 + n
	if combo >= 5: score += 1.0
	var s := clampi(int(round(score)), 3, 10)
	var tags := []
	if n >= 2: tags.append("%s KILL" % ["DOUBLE", "TRIPLE", "QUAD"][mini(n - 2, 2)] if n <= 4 else "MULTI KILL")
	if air: tags.append("AIR SHOT")
	if far: tags.append("LONG SHOT  %d m" % int(dist))
	pop_label.text = "%d/10" % s
	pop_sub.text = "  ·  ".join(tags)
	pop_t = 2.2
	pop_label.pivot_offset = pop_label.size * 0.5
	pop_label.scale = Vector2(1.6, 1.6)
	# Dodger's verdict: a rating line for big scores, otherwise a bark for the kind of shot
	if s >= 7 and rate_cd <= 0.0 and not Game.input_locked and not (Snd.voice_player and Snd.voice_player.playing):
		var idx := 0
		for i in RATE_SCORES.size(): if RATE_SCORES[i] <= s: idx = i
		Snd.voice("dodger_rate_%d" % (idx + 1)); rate_cd = 10.0; bark_cd = 4.0
	elif n >= 2: _bark("dodger", "multi", 0.8)
	elif air: _bark("dodger", "air", 0.6)
	elif far: _bark("dodger", "far", 0.6)
	elif randf() < 0.15: _bark("vesk", "kill", 1.0)

# ---------------------------------------------------------------- UI
func _build_ui() -> void:
	font = preload("res://scripts/ui/hud_draw.gd").head_font()
	layer = CanvasLayer.new(); layer.layer = 5; add_child(layer)
	meter = Control.new(); meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.draw.connect(_draw_meter); meter.set_meta("pop", 0.0); meter.modulate.a = 0.0   # hidden until a combo starts (also while paused on the title)
	layer.add_child(meter)
	_anchor(meter, Vector2(1, 0.5), Rect2(-190, -150, 160, 160))
	pop_label = _label(54, Color(1, 0.85, 0.3)); pop_sub = _label(20, Color(0.6, 0.95, 1))
	for l in [pop_label, pop_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.modulate.a = 0.0; layer.add_child(l)
	_anchor(pop_label, Vector2(1, 0.5), Rect2(-270, 20, 320, 62))
	_anchor(pop_sub, Vector2(1, 0.5), Rect2(-330, 82, 440, 30))
	bonus_label = _label(22, Color(1, 0.85, 0.35))
	bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; bonus_label.modulate.a = 0.0
	layer.add_child(bonus_label)
	_anchor(bonus_label, Vector2(1, 0.5), Rect2(-470, 116, 440, 30))

## Pin a control to a screen anchor point (0..1 on each axis) with a rect offset from it.
static func _anchor(c: Control, a: Vector2, r: Rect2) -> void:
	c.anchor_left = a.x; c.anchor_right = a.x; c.anchor_top = a.y; c.anchor_bottom = a.y
	c.offset_left = r.position.x; c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x; c.offset_bottom = r.position.y + r.size.y

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0.05, 0.1, 0.9))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _tick_ui(dt: float) -> void:
	var show := combo >= 2 and not Game.input_locked
	meter_a = move_toward(meter_a, 1.0 if show else 0.0, dt * (6.0 if show else 2.0))
	meter.modulate.a = meter_a
	meter.set_meta("pop", maxf(0.0, float(meter.get_meta("pop")) - dt * 5.0))
	preload("res://scripts/level/hudrest510/hudrest510.gd").tick(meter, meter_a > 0.0)
	pop_t -= dt
	var pa := clampf(pop_t / 0.5, 0.0, 1.0) if not Game.input_locked else 0.0
	pop_label.scale = pop_label.scale.lerp(Vector2.ONE, 1.0 - exp(-14.0 * dt))
	pop_label.modulate.a = pa; pop_sub.modulate.a = preload("res://scripts/level/nodes296/nodes296.gd").sub_alpha(pa, pop_label.scale.y)
	bonus_t -= dt
	bonus_label.modulate.a = clampf(bonus_t / 0.5, 0.0, 1.0)

static var H512: bool = not OS.get_cmdline_user_args().has("--no-heap512")

func _draw_meter() -> void:
	var c := meter.size * 0.5
	var pop := float(meter.get_meta("pop"))
	var r := 58.0 + pop * 8.0
	var frac := clampf(combo_t / COMBO_TIME, 0.0, 1.0)
	var hot := Color(1, 0.55, 0.2).lerp(Color(1, 0.25, 0.3), clampf((combo - 2) / 8.0, 0, 1))
	var HD = preload("res://scripts/ui/hud_draw.gd")
	HD.badge(meter, c, r + 4, hot)
	meter.draw_arc(c, r - 8, 0, TAU, 48, Color(0, 0, 0, 0.45), 9, true)
	meter.draw_arc(c, r - 8, -PI / 2, -PI / 2 + TAU * frac, 48, hot.lightened(0.2), 7, true)
	# little Dodger eye in the middle top
	meter.draw_circle(c + Vector2(0, -r - 4), 9, Color(0.02, 0.04, 0.08), true, -1, true)
	meter.draw_circle(c + Vector2(0, -r - 4), 6.5, Color(0.35, 0.95, 1), true, -1, true)
	var txt := "x%d" % combo
	# heap512: a font keeps its own glyph pictures for every size it was ever drawn at. The pop ran through eleven sizes, plain and
	# outlined: megabytes for good at the first combo, and a hitch while they were made. Now one size, stretched while it pops.
	var fs := 46 if H512 else 46 + int(pop * 10)
	if H512: meter.draw_set_transform(c, 0.0, Vector2.ONE * (1.0 + pop * 10.0 / 46.0)); c = Vector2.ZERO
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	meter.draw_string_outline(font, c + Vector2(-w / 2, 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(0, 0.05, 0.1, 0.9))
	meter.draw_string(font, c + Vector2(-w / 2, 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.92, 0.6))
	if H512: meter.draw_set_transform(Vector2.ZERO); c = meter.size * 0.5
	var lw := font.get_string_size("COMBO", HORIZONTAL_ALIGNMENT_LEFT, -1, A497.fs(16)).x
	meter.draw_string(font, c + Vector2(-lw / 2, 38), "COMBO", HORIZONTAL_ALIGNMENT_LEFT, -1, A497.fs(16), Color(0.6, 0.95, 1))

# ---------------------------------------------------------------- debug
func _combo_demo() -> void:
	state = "follow"
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.0): return
	var p: Vector3 = Game.player.global_position
	for i in 3:
		_on_kill(null, p + Vector3(3, 0, -4), "roller")
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.6): return
	_on_kill(null, p + Vector3(6, 0, -26), "hornet")
	_on_kill(null, p + Vector3(-5, 0, -27), "roller")
	demo = true
