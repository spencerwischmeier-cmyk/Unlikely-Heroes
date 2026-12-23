extends Node
## Sound (made with ElevenLabs, in audio/sfx and audio/music). Autoloaded as Snd.
##   Snd.play("name")          a sound for UI and the hero (2D, dry)
##   Snd.at("name", pos)       a sound out in the world (3D, through the World bus reverb)
##   Snd.loop("name", on)      a held loop (grind, glide, ambience); fades in and out
##   Snd.music("track")        crossfade to audio/music/<track>; "skyharbor" hands the music to the
##                             adaptive director (per-area themes and a combat layer, see audio_director.gd)
##   Snd.loop3(n, node)    a looped 3D sound riding on a node (caller frees it)
##   Snd.sting("name")         a short musical stinger over the music (the music dips under it)
##   Snd.voice(id) / bark()    voice lines; music and ambience duck under them
##
## Variants: files named <name>_<n> (step_wood_1, bolt_hit_2 ...) are picked at random when "<name>" is
## played, never the same one twice in a row. Layers (LAYERS) add extra punch to some sounds.
## Files: .ogg and .mp3 both load (area agents' <area>_*.mp3 included). Each loads the first time it plays
## (streams holds its path until then; read sounds with stream(n)): ~800 files, ~10 MB that phones kept
## from boot whether or not the sound ever played. `--no-lazy-sfx` loads them all at boot.
##
## Buses (also in default_bus_layout.tres): Master (limiter) <- Music (duck), SFX (glue compressor)
## <- Amb (duck), World (reverb, duck) ; Voice (high-pass + compressor).

const E326 := preload("res://scripts/level/ears326/ears326.gd")
const Mix53 := preload("res://scripts/mix53.gd")
const S219 := preload("res://scripts/level/stack219/stack219.gd")   # stack219: story lines on their trigger
const T302 := preload("res://scripts/level/truth302/truth302.gd")   # truth302: a line that is no longer true is not said
const B388 := preload("res://scripts/level/bark388/bark388.gd")   # bark388: a line that no longer fits the moment is not said
const V282 := preload("res://scripts/level/vo282/vo282.gd")   # vo282: per-line voice trims
const S340 := preload("res://scripts/level/seams340/seams340.gd")   # seams340: no sound cut dead at a hand-over
const H517 := preload("res://scripts/level/hold517/hold517.gd")   # hold517: the voice hold's silence is one kept clip
const M518 := preload("res://scripts/level/music518/music518.gd")   # music518: a faded-out theme waits paused at its place (PC)
const S322 := preload("res://scripts/level/subs322/subs322.gd")   # subs322: reading time before the next queued line
const V176 := preload("res://scripts/level/voice176/voice176.gd")   # voice176: one budget for all voice lines (pacing, mission hold, Vesk gain, ducking)
const DIR := "res://audio/sfx/"
const MUSIC_DIR := "res://audio/music/"

## extra layers played with a sound: name -> [[layer, db offset, delay seconds], ...]
const LAYERS := {
	"blaster": [["blaster_tail", -7.0, 0.0]],
	"explode_big": [["explode_sub", -1.0, 0.0], ["debris", -5.0, 0.14]],
	"explode_small": [["debris", -11.0, 0.08]],
	"lobber_explode": [["explode_sub", -6.0, 0.0]],
	"relay_destroy": [["explode_sub", 0.0, 0.0], ["debris", -2.0, 0.2]],
	"crane_slam": [["explode_sub", -5.0, 0.0]],
	"boss_defeat": [["explode_sub", 0.0, 0.0], ["debris", 0.0, 0.3]],
	"hurt": [["hurt_armor", -3.0, 0.0]],
	"dash": [["dash_whoosh", -4.0, 0.0]],
	"double_jump": [["jet_ignite", -5.0, 0.0]],
	"sprocket_burst": [["coin_burst", -3.0, 0.05]],
	"hook_fire": [["rope_swing", -7.0, 0.06]],
	"crate_break": [["debris", -12.0, 0.06]],
	"melee_hit": [["explode_sub", -18.0, 0.0]],
	"scatter_fire": [["scatter_punch", -5.0, 0.0]],
	"lobber_fire": [["thump_launch", -4.0, 0.0]],
	"seeker_fire": [["seeker_whir", -6.0, 0.02]],
	"armor_crack": [["armor_clatter", -3.0, 0.22]],
	"quake_crash": [["explode_sub", -3.0, 0.0], ["debris", -6.0, 0.12]],
	"hz_volt_blast": [["explode_sub", -4.0, 0.0], ["debris", -10.0, 0.1]],
	"hz_cargo_crash": [["explode_sub", -9.0, 0.0]],
	"hz_magnet_clang": [["armor_clatter", -6.0, 0.18]],
}
## the Crane Bot fight's own cues (2026-11-28 round 2); `--no-boss-sfx` mutes them for before/after
const BOSS_SFX := ["boss_armor_clang", "crane_jam_sputter", "boss_hiccup", "boss_phase_roar", "crane_alarm_whoop",
	"crane_rearup_groan", "quake_crash", "quake_rumble", "armor_clatter"]
var boss_sfx_off := OS.get_cmdline_user_args().has("--no-boss-sfx")
## the Spot Welder's own cues and the new moves' (2026-11-28 round B). Their flags make has_sound() say no,
## so callers' fallbacks ("x" if Snd.has_sound("x") else old) play the old sound for before/after.
const WELDER_SFX := ["welder_torch_flare", "weld_bead_run", "weld_seam_cool", "welder_vent_steam", "welder_die"]
const MOVE_SFX := ["move_wall_kick", "move_rail_hop", "move_rail_pop", "move_perfect_land", "slide_stone", "slide_metal",
	"slide_wood", "slide_gravel"]
## the 2026-11-29 feature sounds (fight hazards hz_*, Patch Drone patch_*, side jobs job_*; art/sfx_new_features.py)
## and their voice lines (art/voice_new_features.py). `--no-new-sfx` mutes them all: callers written as
## Snd.alt("new", "old") then play the placeholder they had before, voice lines fall back to subtitles only.
const NEW_SFX := ["hz_", "patch_", "job_"]
const NEW_VOICE := ["mabbet_", "courier_", "dodger_patch", "dodger_job", "vesk_job"]
var new_sfx_off := OS.get_cmdline_user_args().has("--no-new-sfx")
## the 2026-12-04 voice pass (art/voice_junk_opening.py): the junkyard opening lines and Dodger's Scrap Hoarder
## callouts. `--no-new-voice2` leaves them as subtitles only (a chirp for Dodger), as before.
const NEW_VOICE2 := ["junk_", "dodger_hoarder", "dodger_scatter"]
var new_voice2_off := OS.get_cmdline_user_args().has("--no-new-voice2")
## Dodger's Spot Welder and Crew Chief callouts (2026-12-04, art/voice_dodger_fight_calls.py). `--no-new-voice3`
## leaves them as subtitles only, as before.
const NEW_VOICE3 := ["dodger_welder", "dodger_vent", "dodger_chief", "dodger_rally", "dodger_dazed", "dodger_down",
	"dodger_shield", "dodger_medic", "dodger_fried", "dodger_flattened"]
var new_voice3_off := OS.get_cmdline_user_args().has("--no-new-voice3")
## Dodger's unstick callouts (systems/unstick.gd) and Scrapline secret hints (level/areas/w_secrets.gd), 2026-12-04
## (art/voice_callouts13.py). `--no-new-voice4` leaves them as subtitles only, as before.
const NEW_VOICE4 := ["us_", "ws_"]
var new_voice4_off := OS.get_cmdline_user_args().has("--no-new-voice4")
## the second 2026-11-29 pass (art/sfx_new_features2.py): bot hit reactions and deaths (hr_*, chars/hit_react.gd)
## and the Market Terrace (mk_*, level/terrace/terrace_audio.gd and the spring awning). `--no-new-sfx2` mutes
## them; callers fall back to what they played before (Snd.alt).
const NEW_SFX2 := ["hr_", "mk_"]
var new_sfx2_off := OS.get_cmdline_user_args().has("--no-new-sfx2")
## The 2026-12-04 in-game sound pass (audio20; art/mix_audit.py on story-auto and enemy-test logs, art/sfx_audio20.py):
##  - MAX_INST is kept while the pool still has free players too (it only cut copies once all 20 were busy: the
##    lancer's 8 shots a second rang 5 blasters and 6 tails at once and filled the 2D pool in 17% of a mixed fight,
##    so the oldest sound of any kind, a hurt or a pickup, got cut)
##  - FILE_TRIM: a few files recorded far hotter than their family (the Crane Bot's roar ~11 dB over any other
##    call, the Spot Welder's steam, the overheat hiss over Vesk's own overheat line, skycar horns) and a few
##    variants that sat 3-6 dB off the rest of their set (one swing in five, one metal step in nine went quiet)
##  - variants (AUDIO20_FILES) for the most repeated single-file sounds: the blaster (345 plays in a boss fight),
##    bolt impacts, armour tinks, the Crane Bot's armour clang; and new sounds for the Fix-It Fund fireworks and
##    the wrench slam's landing (callers check has_sound, so they fall back to what they played before).
## `--no-audio20` turns all of it off (and drops the new files).
var audio20 := not OS.get_cmdline_user_args().has("--no-audio20")
const AUDIO20_FILES := ["blaster_1", "blaster_2", "blaster_3", "impact_stone_1", "impact_stone_2", "impact_metal_1",
	"impact_metal_2", "impact_wood_1", "impact_wood_2", "armor_tink_1", "armor_tink_2", "armor_tink_3", "boss_armor_clang_1",
	"boss_armor_clang_2", "fw_launch_1", "fw_launch_2", "fw_burst_1", "fw_burst_2", "fw_burst_3", "slam_impact_1", "slam_impact_2"]
## played file -> dB on top of the caller's level (audio20; levels from art/loudness_audit.py, mono files count +3)
const FILE_TRIM := {"chars_crane_roar": -7.0, "chars_grudd_steam": -5.0, "overheat": -5.0, "mast_dish_powerup": -3.0,
	"chars_dodger_worried": -3.0, "panic_skycar_honk_1": -5.0, "panic_skycar_honk_2": -6.0, "panic_skycar_zoom_2": -4.0,
	"melee_swing": 4.0, "step_metal": 5.5, "hz_cover_chip_1": 3.0, "crate_break_2": 3.0, "boss_hiccup_2": 3.0,
	"mk_awning_boing_2": 2.5, "slam_impact_1": 1.5}
var snd_log := OS.get_cmdline_user_args().has("--snd-log")   # print every one-shot that plays (checks/tests)
## `--mix-log` (audit): every 0.25 s, the one-shots ringing at once ("[mix] t count name@db ..."; 3D ones with
## their distance to the camera) and which loops are up, for art/mix_audit.py to find pile-ups and repeats.
var mix_log := OS.get_cmdline_user_args().has("--mix-log")
func is_new(n: String, prefixes: Array = NEW_SFX) -> bool:
	for p in prefixes: if n.begins_with(p): return true
	return false
## n if it can play, else the fallback (for before/after flags)
func alt(n: String, fallback: String) -> String:
	return n if has_sound(n) else fallback
## Where a voice line lives: the dome-suit hero's own recordings (audio/voice_pilot, art/voice_pilot.py) replace
## Vesk's lines of the same id while that hero is active (scripts/hero_pick.gd; --hero-vesk keeps Vesk's voice).
var _pilot := preload("res://scripts/hero_pick.gd").dome()
func vpath(id: String) -> String:
	if _pilot:
		var p := "res://audio/voice_pilot/%s.ogg" % id
		if ResourceLoader.exists(p): return p
	return "res://audio/voice/%s.ogg" % id

## a voice line file that exists and isn't switched off
func has_voice(id: String) -> bool:
	if new_sfx_off and is_new(id, NEW_VOICE): return false
	if new_voice2_off and is_new(id, NEW_VOICE2): return false
	if new_voice3_off and is_new(id, NEW_VOICE3): return false
	if new_voice4_off and is_new(id, NEW_VOICE4): return false
	return ResourceLoader.exists(vpath(id))
var muted := {}
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sets := []
	if a.has("--no-boss-sfx"): sets.append(BOSS_SFX)
	if a.has("--no-welder-sfx"): sets.append(WELDER_SFX)
	if a.has("--no-move-sfx"): sets.append(MOVE_SFX)
	if a.has("--no-secret-sting"): sets.append(["secret_found"])
	for st in sets: for n in st: muted[n] = true
## footstep sets recorded softer than the rest (loudness audit: concrete ~7 dB, tile ~5 dB under stone/wood/metal)
const STEP_TRIM := {"step_concrete": 5.0, "step_tile": 3.5}
## music lift (audio_director: FINAL WAVE and the boss's last stand): extra dB and a touch of speed on the playing track
var music_lift := 0.0
## big hits briefly push the music down (how many dB), so they land with weight
const IMPACTS := {"explode_big": 4.0, "crane_slam": 4.0, "relay_destroy": 5.0, "boss_defeat": 6.0, "lobber_explode": 2.0,
	"hurt": 2.5, "crate_break": 1.0, "hz_volt_blast": 4.0, "hz_cargo_crash": 3.0, "hz_magnet_clang": 2.0, "hz_cover_break": 1.0,
	"job_stamp": 1.0}
var impact := 0.0
func _impact(depth: float, pos) -> void:
	var near := 1.0
	if pos != null:
		var cam := get_viewport().get_camera_3d()
		if cam: near = clampf(1.0 - ((pos as Vector3).distance_to(cam.global_position) - 10.0) / 30.0, 0.0, 1.0)
	impact = maxf(impact, preload("res://scripts/level/musicint389/musicint389.gd").impact_cap(depth * near))   # musicint389

## how many copies of one sound may ring at once (the oldest is cut)
const MAX_INST := {"step": 2, "blaster": 3, "bolt_hit": 3, "nut_pickup": 3, "melee_hit": 3, "debris": 2,
	"explode_sub": 2, "hornet_buzz": 2, "roller_roll": 2, "crane_move": 2,
	"hz_cover_chip": 2, "hz_short_zap": 2, "patch_chirp": 2, "job_card_hit": 3,
	"hr_sputter": 1, "hr_panel_pop": 2, "hr_ledge_fall": 2, "hr_": 3, "mk_": 2,
	"blaster_tail": 3, "blaster_snap": 2, "impact_": 3, "armor_tink": 3, "boss_armor_clang": 3, "explode_small": 3, "fw_": 3,
	"a35_": 2}

var streams := {}         # name -> AudioStream, or its path until first used (read with stream(n))
var groups := {}          # name -> [variant names]
var last_pick := {}
var pool: Array[AudioStreamPlayer] = []
var pool3: Array[AudioStreamPlayer3D] = []
var loops := {}
var loop_extra := {}      # name -> extra db the director adds on top of a loop's wanted level
var last := {}
var director: Node        # systems/audio_director.gd registers itself here

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# --snd-log also lists every subtitled line (voiced or text-only), flagging one that starts over a voice
	if snd_log: line_started.connect(func(id, sp, t): print("[line] %.1f %s%s %s: %s" % [Time.get_ticks_msec() / 1000.0, id,
		" (over a voice)" if voice_player and voice_player.playing and voice_player.stream and not (voice_player.stream is AudioStreamWAV) and not voice_player.stream.resource_path.ends_with(id + ".ogg") else "", sp, t]))
	_setup_buses()
	for n in preload("res://scripts/level/phone495/res_dir.gd").files(DIR, ["ogg", "mp3"]):
		if not streams.has(n.get_basename()):
			streams[n.get_basename()] = DIR + n
	if not audio20:
		for n in AUDIO20_FILES: streams.erase(n)
	# audio35 (scripts/audio35.gd, art/sfx_audio35.py): the a35_* sounds for recent features; `--no-audio35` drops them
	if OS.get_cmdline_user_args().has("--no-audio35"):
		for n in streams.keys():
			if (n as String).begins_with("a35_"): streams.erase(n)
	if not preload("res://scripts/level/sound495/sound495.gd").ON:
		for n in preload("res://scripts/level/sound495/sound495.gd").FILES: streams.erase(n)
	if not preload("res://scripts/level/sound496/sound496.gd").ON:
		for n in preload("res://scripts/level/sound496/sound496.gd").FILES: streams.erase(n)
	S497.files(streams, DIR)   # sound497: more takes of Vesk's moves, late clips re-cut
	I786.files(streams)   # i786: the cloth steps, in or out
	if OS.get_cmdline_user_args().has("--no-lazy-sfx"):
		for n in streams.keys(): stream(n)
	_build_groups()
	for i in 20:
		var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); pool.append(p)
	var world := Node.new(); world.name = "World3D"; add_child(world)
	for i in 32:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 8.0; p.max_distance = 90.0; p.bus = "World"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_filter_db = -18.0
		world.add_child(p); pool3.append(p)
	_load_loop_points()
	# headless runs: hold the mixer lock over AudioServer.update() (engine use-after-free, see mix_guard.gd)
	var MixGuard: GDScript = load("res://scripts/mix_guard.gd")
	if MixGuard.wanted():
		var g: Node = MixGuard.new(); g.name = "MixGuard"; add_child(g)

## the sound called n (loaded on first use), or null
func stream(n: String) -> AudioStream:
	var v = streams.get(n)
	if v is String:
		v = load(v)
		if v == null: streams.erase(n); return null
		streams[n] = v
	return v

func _build_groups() -> void:
	var re := RegEx.create_from_string("^(.+)_(\\d+)$")
	for n in streams:
		var m := re.search(n)
		if m: (groups.get_or_add(m.get_string(1), []) as Array).append(n)
	for n in streams:
		if groups.has(n) and not (groups[n] as Array).has(n): groups[n].append(n)

## the name actually played for n: a random variant (not the last one), or n itself
func pick(n: String) -> String:
	var g: Array = groups.get(n, [])
	if g.size() <= 1: return n if streams.has(n) else (g[0] if g.size() == 1 else "")
	if S498.mine(n): return S498.pick(n, g)   # sound498: takes of Vesk's moves take turns
	var c: String = g.pick_random()
	if c == last_pick.get(n, ""): c = g[(g.find(c) + 1) % g.size()]
	last_pick[n] = c
	return c

func _dir() -> bool:
	return director != null and is_instance_valid(director)

func has_sound(n: String) -> bool:
	if muted.has(n) or (new_sfx_off and is_new(n)) or (new_sfx2_off and is_new(n, NEW_SFX2)): return false
	return streams.has(n) or groups.has(n)

func _ok(n: String, gap: float) -> bool:
	if not has_sound(n): return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - last.get(n, -9.0) < gap: return false
	last[n] = now
	if snd_log: print("[snd] ", n)
	return true

func _cap(n: String) -> int:
	if n == "mast_relay_click" and not OS.get_cmdline_user_args().has("--no-fix65"): return 2   # (fix65) 10 rang at once
	for k in MAX_INST:
		if n.begins_with(k): return MAX_INST[k]
	return 5

const P457 := preload("res://scripts/level/pause457/pause457.gd")
## a free player from a pool (or the one to cut: the oldest copy of this sound, else the oldest of all)
func _free_player(arr: Array, n: String):
	var same := []; var oldest = null; var oldest_t := -1.0; var idle = null
	for p in arr:
		if P457.held(p): continue   # pause457: held under the pause menu, goes on when it closes
		if not p.playing:
			if not audio20: return p
			if idle == null: idle = p
			continue
		if p.get_meta("n", "") == n: same.append(p)
		var t: float = p.get_playback_position()
		if t > oldest_t: oldest_t = t; oldest = p
	if same.size() >= _cap(n):
		var o = same[0]
		for p in same: if p.get_playback_position() > o.get_playback_position(): o = p
		return o
	return idle if idle != null else (oldest if oldest != null else arr[0])   # (pause457: every player held: cut the first)

const F353 := preload("res://scripts/level/foley353/foley353.gd")
const O363 := preload("res://scripts/level/occl363/occl363.gd")
const W365 := preload("res://scripts/level/windsnd365/windsnd365.gd")   # windsnd365: the shaders' wind clock
const B368 := preload("res://scripts/level/boom368/boom368.gd")
const W498 := preload("res://scripts/systems/web_audio_stream.gd")   # phone498: long sounds stream on the web
const L614 := preload("res://scripts/level/load614/load614.gd")   # mem616: probes are not loaded in a plain launch
static var SI433P = L614.dev("res://scripts/level/shotid433/shotid433_probe.gd")   # shotid433 probe hook
static var W455P = L614.dev("res://scripts/level/wrench455/wrench455_probe.gd")   # wrench455 probe hook
const V401 := preload("res://scripts/level/vesksnd401/vesksnd401.gd")   # vesksnd401: Vesk's own sounds in the mix
const S497 := preload("res://scripts/level/sound497/sound497.gd")   # sound497: Vesk's moves fit the floor
const I786 := preload("res://scripts/level/i786/i786.gd")   # i786: a cloth footstep set
const S498 := preload("res://scripts/level/sound498/sound498.gd")
const U374 := preload("res://scripts/level/uisnd374/uisnd374.gd")   # uisnd374: UI/feedback sounds as one family   # boom368: big hits (attack, low end, space tail, distance, stagger)
func play(n: String, db := 0.0, pitch_var := 0.06, gap := 0.03, pitch_base := 1.0) -> void:
	if n == "step_metal" and _dir(): n = "step_" + director.surface()
	if n.begins_with("step_"): db += STEP_TRIM.get(n, 0.0) + V401.step_db(n)   # vesksnd401: floor sets within 3.5 dB
	if n == "land" and _dir(): director.landed(db)
	if not _ok(n, gap): return
	if n == "nut_pickup": pitch_var = preload("res://scripts/level/grab400/grab400.gd").ladder(pitch_base, pitch_var); pitch_base = preload("res://scripts/level/grab400/grab400.gd").base   # grab400: one pitch ladder for every sprocket
	db = U374.at_play(n, db, pitch_base); if db <= -100.0: return   # uisnd374: UI/feedback family level, one sound per action (+ logger)
	db = preload("res://scripts/level/a889/a889.gd").at_play(n, db)   # a889: a menu click inside a cutscene
	if F353.LOG: F353.hear(n, db)   # foley353: movement sound logger
	if W455P and W455P.LOG: W455P.hear(n)   # wrench455 probe
	var pitch := pitch_base + randf_range(-pitch_var, pitch_var)
	if pitch_var > 0.0: db += randf_range(-1.0, 0.4)
	_play2(pick(n), db, pitch, n)
	_layers(n, db, pitch, null)
	if IMPACTS.has(n): _impact(IMPACTS[n], null)

func _play2(c: String, db: float, pitch: float, key: String) -> void:
	if c == "" or not streams.has(c): return
	var p: AudioStreamPlayer = _free_player(pool, key)
	if audio20: db += FILE_TRIM.get(c, 0.0)
	p.stream = stream(c); p.volume_db = db + U374.file_db(c) + V401.file_db(key, c) + S497.file_db(c) + I786.file_db(c); p.pitch_scale = pitch; p.set_meta("n", key); p.bus = V401.bus(key, U374.bus_for(key, c))   # vesksnd401: level inside the group, Vesk's panned bus
	if W498.POOLS: W498.pool_play(p)   # phone498: long sounds stream on the web
	p.play()
	if V401.LOG: V401.heard(p, key, c)   # vesksnd401 logger
	if SI433P and SI433P.LOG: SI433P.heard(p, key)   # shotid433 probe

func at(n: String, pos: Vector3, db := 0.0, pitch_var := 0.08, gap := 0.03) -> void:
	if W455P and W455P.LOG: W455P.hear3("at", n)   # wrench455 probe (whiff486)
	if preload("res://scripts/level/death407/death407.gd").spread(self, n, pos, db, pitch_var, gap): return   # death407: a multi-kill's deaths each heard
	if not _ok(n, gap): return
	var pitch := 1.0 + randf_range(-pitch_var, pitch_var)
	if pitch_var > 0.0: db += randf_range(-1.0, 0.4)
	_play3(pick(n), pos, db, pitch, n)
	_layers(n, db, pitch, pos)
	if IMPACTS.has(n): _impact(IMPACTS[n], pos)
	preload("res://scripts/level/blast393/blast393.gd").heard(n, pos)   # blast393: big hits push the air

func _play3(c: String, pos: Vector3, db: float, pitch: float, key: String) -> void:
	if c == "" or not streams.has(c): return
	var p: AudioStreamPlayer3D = _free_player(pool3, key)
	if audio20: db += FILE_TRIM.get(c, 0.0)
	p.stream = stream(c); p.volume_db = db; p.pitch_scale = pitch; p.set_meta("n", key)
	p.global_position = pos; E326.shape(p, key); O363.at_play(p)
	if W498.POOLS: W498.pool_play(p)   # phone498: long sounds stream on the web
	if not B368.at_play(p): p.play()   # ears326: off-screen enemy warnings roll off gentler; occl363: behind a wall
	P457.started3(p)   # pause457: under the pause menu it waits for the resume
	if V401.LOG: V401.heard(p, key, c)   # vesksnd401 logger
	if SI433P and SI433P.LOG: SI433P.heard(p, key)   # shotid433 probe

func _layers(n: String, db: float, pitch: float, pos) -> void:
	for l in LAYERS.get(n, []):
		var ln: String = l[0]
		if not has_sound(ln): continue
		var c := pick(ln)
		var lj := preload("res://scripts/level/vesksnd401/vesksnd401.gd").layer_jitter(ln)     # vesksnd401: a one-file layer varies per shot
		var ldb: float = db + l[1] + lj[0]; var lp: float = pitch * lj[1]; var ld: float = l[2] + lj[2]
		if ld <= 0.0: _layer_now(c, ldb, lp, ln, pos)
		else: get_tree().create_timer(ld, true, false, true).timeout.connect(_layer_now.bind(c, ldb, lp, ln, pos))

func _layer_now(c: String, db: float, pitch: float, key: String, pos) -> void:
	if pos == null: _play2(c, db, pitch, key)
	else: _play3(c, pos, db, pitch, key)

## A held loop (grind, glide, ambience). Fades in and out.
func loop(n: String, on: bool, db := 0.0) -> void:
	if F353.LOG: F353.hear(n, db if on else -200.0, "loop")   # foley353
	if not streams.has(n) or muted.has(n) or (new_sfx_off and is_new(n)) or (new_sfx2_off and is_new(n, NEW_SFX2)): return
	var p: AudioStreamPlayer = loops.get(n)
	if p == null:
		if not on: return
		var s: AudioStream = stream(n).duplicate()
		if "loop" in s: s.loop = true
		p = AudioStreamPlayer.new(); p.stream = s; p.volume_db = -40; p.bus = "SFX"; add_child(p); loops[n] = p
		p.set_meta("want", db)
	p.set_meta("on", on); p.set_meta("want", db)
	if on and not p.playing: p.play()

## A looped 3D sound riding on a node (a sprinkler's spray, a drone's hum): returns the player (already playing,
## from a random spot in the loop) or null when the sound is missing or muted. The caller frees it (queue_free).
## World bus, so it gets the reverb and ducks under dialogue like the one-shots.
var _loop_streams := {}
func loop3(n: String, parent: Node3D, db := 0.0, unit := 5.0, max_d := 40.0, pitch := 1.0) -> AudioStreamPlayer3D:
	if not has_sound(n) or parent == null: return null
	var c := pick(n)
	if not streams.has(c): return null
	var s: AudioStream = _loop_streams.get(c)
	if s == null:
		var base: AudioStream = stream(c)
		if base == null: return null  # not imported yet / failed to load
		s = base.duplicate()
		if "loop" in s: s.loop = true
		_loop_streams[c] = s
	if snd_log: print("[snd] loop3 ", n)
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.bus = "World"; p.volume_db = db; p.pitch_scale = pitch
	p.unit_size = unit; p.max_distance = max_d; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.attenuation_filter_cutoff_hz = 9000.0; p.attenuation_filter_db = -18.0
	parent.add_child(p)
	p.play(randf() * maxf(s.get_length() - 0.5, 0.0))
	return p

## Each volume_db write on a playing AudioStreamPlayer hands the audio thread a freshly allocated
## bus-volume block (the old one is freed a couple of frames later). Loops, music stems and beds were
## rewritten every frame even when nothing changed (headless runs hundreds of frames a second), so
## per-frame volumes go through set_db()/fade_db(): the player is only touched when the level moves
## by DB_STEP (an inaudible step) or reaches its target. This also stopped a rare worker-thread crash
## (a segfault copying a playback's bus names, about 4 in 45 long headless runs before, 0 in 150 after).
const DB_STEP := 0.2
func set_db(p: Node, db: float) -> void:
	var cur: float = p.volume_db
	if absf(cur - db) >= DB_STEP or (db <= -59.9 and cur != db): p.volume_db = db

## move_toward for a player's volume: the exact level is kept in a meta, the player gets set_db()
## (and the exact target once it gets there).
func fade_db(p: Node, target: float, step: float) -> float:
	var cur: float = move_toward(float(p.get_meta("_db", p.volume_db)), target, step)
	p.set_meta("_db", cur)
	if cur == target:
		if float(p.volume_db) != target: p.volume_db = target
	else: set_db(p, cur)
	return cur

func _process(dt: float) -> void:
	W365.tick_clock(dt)
	if mix_log: _mix_sample()
	for n in loops:
		var p: AudioStreamPlayer = loops[n]
		var target: float = (p.get_meta("want") + loop_extra.get(n, 0.0)) if p.get_meta("on") else -40.0
		var v := fade_db(p, target, dt * (F353.release(n) if not p.get_meta("on") else 60.0))   # foley353: rail/glide tails
		if not p.get_meta("on") and v <= -39.5 and p.playing: p.stop()
	_music_process(dt)
	_duck_process(dt)
	# a hold's silence ends on the clock, not on the clip (which a slow audio clock can stretch)
	if _hold_until > 0.0 and voice_player and voice_player.playing and voice_player.stream is AudioStreamWAV \
			and preload("res://scripts/level/f939/f939.gd").menu_sec() >= _hold_until:
		_hold_until = 0.0
		voice_player.stop()
		if not voice_queue.is_empty(): _voice_now(voice_queue.pop_front())

var _mix_t := 0.0
func _mix_sample() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _mix_t < 0.25: return
	_mix_t = now
	var cam := get_viewport().get_camera_3d()
	var out := []
	for p in pool: if p.playing: out.append("%s@%.0f" % [p.get_meta("n", "?"), p.volume_db])
	for p in pool3:
		if p.playing: out.append("%s@%.0f/%.0fm" % [p.get_meta("n", "?"), p.volume_db, p.global_position.distance_to(cam.global_position) if cam else -1.0])
	var lp := []
	for n in loops: if loops[n].playing and loops[n].volume_db > -30.0: lp.append(n)
	print("[mix] %.2f %d %s | %s | %s" % [now, out.size(), " ".join(out), ",".join(lp),
		voice_player.stream.resource_path.get_file() if voice_player and voice_player.playing and voice_player.stream else "-"])

# ---------- buses ----------
func _bus(name_: String, send: String) -> int:
	var i := AudioServer.get_bus_index(name_)
	if i < 0:
		AudioServer.add_bus(AudioServer.bus_count); i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name_)
	AudioServer.set_bus_send(i, send)
	return i

func _fx(bus: int, cls: String, props: Dictionary) -> AudioEffect:
	var e: AudioEffect = null
	for k in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, k).get_class() == cls: e = AudioServer.get_bus_effect(bus, k)
	if e == null:
		e = ClassDB.instantiate(cls); AudioServer.add_bus_effect(bus, e)
	for k in props: e.set(k, props[k])
	return e

func _setup_buses() -> void:
	_fx(0, "AudioEffectHardLimiter", {"ceiling_db": -0.8, "pre_gain_db": 2.5, "release": 0.12})
	var mu := _bus("Music", "Master")
	_fx(mu, "AudioEffectAmplify", {"volume_db": 0.0})
	_fx(mu, "AudioEffectLowPassFilter", {"cutoff_hz": 20500.0})
	var sfx := _bus("SFX", "Master")
	_fx(sfx, "AudioEffectAmplify", {"volume_db": 0.0})
	_fx(sfx, "AudioEffectCompressor", {"threshold": -14.0, "ratio": 2.5, "attack_us": 4000.0, "release_ms": 140.0, "gain": 0.0})
	var vo := _bus("Voice", "Master")
	_fx(vo, "AudioEffectHighPassFilter", {"cutoff_hz": 95.0})
	_fx(vo, "AudioEffectCompressor", {"threshold": -20.0, "ratio": 3.0, "attack_us": 2500.0, "release_ms": 160.0, "gain": 2.5})
	var amb := _bus("Amb", "SFX")
	_fx(amb, "AudioEffectAmplify", {"volume_db": 0.0})
	var w := _bus("World", "SFX")
	_fx(w, "AudioEffectAmplify", {"volume_db": 0.0})
	_fx(w, "AudioEffectReverb", {"room_size": 0.45, "damping": 0.6, "spread": 0.9, "hipass": 0.25, "dry": 1.0, "wet": 0.08,
		"predelay_msec": 45.0, "predelay_feedback": 0.25})

func bus_fx(bus: String, cls: String) -> AudioEffect:
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return null
	for k in AudioServer.get_bus_effect_count(i):
		var e := AudioServer.get_bus_effect(i, k)
		if e.get_class() == cls: return e
	return null

## ducking: music and ambience dip under dialogue
var duck := 0.0
var extra_voices: Array = []   # other systems' 2D voice players (the director routes them to Voice); duck for them too
var duck_depth := 4.0
var menu_duck := false     # set by the director while the pause menu is up (ambience dips, music muffles)
var menu_amt := 0.0
func _duck_process(dt: float) -> void:
	var talking := voice_player != null and voice_player.playing
	if not talking:
		for v in extra_voices:
			if is_instance_valid(v) and v.playing: talking = true; break
	duck = move_toward(duck, 1.0 if talking else 0.0, dt * (4.0 if talking else 1.2))
	# cutscene dialogue gets the full dip; quick in-game barks a lighter one (less pumping)
	duck_depth = move_toward(duck_depth, 6.5 if Game.input_locked else 4.0, dt * 4.0)
	var m := bus_fx("Music", "AudioEffectAmplify"); if m: m.volume_db = -duck_depth * duck
	menu_amt = move_toward(menu_amt, 1.0 if menu_duck else 0.0, dt * 3.0)
	# SFX (and Amb / World, which feed it) dip a little; ambience a little more
	var sf := bus_fx("SFX", "AudioEffectAmplify"); if sf: sf.volume_db = -2.5 * duck
	var a := bus_fx("Amb", "AudioEffectAmplify"); if a: a.volume_db = -3.5 * duck - 12.0 * menu_amt
	Mix53.process(self, dt)   # mix53: harder dialogue priority, burst sidechain (`--no-mix53`)
	V176.duck(self, dt)       # voice176: a further dip under a cast line, more in a fight (`--no-voice176`)
	preload("res://scripts/level/duck284/duck284.gd").process(self, dt)   # duck284: speech-band music dip under cast lines in fights (`--no-duck284`)

# ---------- music (crossfades between tracks in audio/music) ----------
var music_players: Array[AudioStreamPlayer] = []   # every music player (menus routes these to the Music bus)
var music_name := ""          # what was asked for ("skyharbor" = adaptive)
var music_db := -6.0
var adaptive := false         # the director picks the track (area themes / combat)
var track := ""               # the track playing now
var tracks := {}              # track -> {p, fade, rate, pos}
var loop_points := {}
var sting_player: AudioStreamPlayer
var sting_duck := 0.0
var sting_t := 0.0
var sting_depth := 9.0

func _load_loop_points() -> void:
	if FileAccess.file_exists(MUSIC_DIR + "loops.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string(MUSIC_DIR + "loops.json"))
		if d is Dictionary: loop_points = d

func has_music(t: String) -> bool:
	return ResourceLoader.exists(MUSIC_DIR + t + ".ogg") or ResourceLoader.exists(MUSIC_DIR + t + ".mp3")

func music(n: String, fade := 1.5) -> void:
	if n == "cutscene":   # each cutscene gets its own cue (audio/music/cut_<id>) when there is one
		var cue: String = director.cut_cue() if _dir() else ""
		music_name = n; adaptive = false
		set_track(cue if cue != "" and has_music(cue) else "cutscene", fade)
		return
	if n == music_name: return
	music_name = n
	adaptive = n == "skyharbor" and has_music("area_plaza")
	if adaptive and _dir(): director.pick_track(fade)
	elif adaptive: get_tree().create_timer(0.25, true, false, true).timeout.connect(_adaptive_start.bind(fade))
	else: set_track(n, fade)

## the level asked for adaptive music before the director was installed: wait a moment for it
func _adaptive_start(fade: float) -> void:
	if not adaptive: return
	if _dir(): director.pick_track(fade)
	else: set_track("skyharbor", fade)   # no director (another scene): the plain theme

## a track's player, silent and not started
func _make_track(t: String, db: float) -> Dictionary:
	var path := MUSIC_DIR + t + (".ogg" if ResourceLoader.exists(MUSIC_DIR + t + ".ogg") else ".mp3")
	if not ResourceLoader.exists(path): return {}
	var s: AudioStream = (load(path) as AudioStream).duplicate()
	if "loop" in s: s.loop = true
	if "loop_offset" in s and loop_points.has(t): s.loop_offset = float(loop_points[t])
	s = preload("res://scripts/level/music495/music495.gd").layer(t, s)   # music495: rhythm / melody layers locked to the theme
	var p := AudioStreamPlayer.new(); p.stream = s; p.volume_db = -60; p.bus = "Music"; add_child(p)
	music_players.append(p)
	var tr := {p = p, fade = 0.0, rate = 1.0, pos = 0.0, db = db}
	tracks[t] = tr
	return tr

## music519: set theme t up ahead of its first play: it starts unheard and _music_process parks it (music518)
func ready_track(t: String) -> void:
	if tracks.has(t): return
	var tr := _make_track(t, 0.0)
	if not tr.is_empty(): tr.p.play(0.0)

## crossfade to a track (fade seconds); area and combat themes resume where they left off
func set_track(t: String, fade := 1.5, db := 0.0) -> void:
	if preload("res://scripts/level/o1052/o1052.gd").wait(t, fade, db): return   # o1052: its files are still coming in; it is asked for again then
	if t == track: return
	track = t
	for k in tracks: tracks[k].rate = 1.0 / maxf(fade, 0.05)
	if t == "": return
	var tr: Dictionary = tracks.get(t, {})
	if tr.is_empty(): tr = _make_track(t, db)
	if tr.is_empty(): return
	tr.rate = 1.0 / maxf(fade, 0.05); tr.db = db
	if M518.go_on(tr.p): pass
	elif not tr.p.playing:
		var resume: bool = t.begins_with("area_") or t.begins_with("combat_") or t == "shop"
		tr.p.play(tr.pos if resume else 0.0)

func _music_process(dt: float) -> void:
	if sting_t > 0.0: sting_t -= dt
	sting_duck = move_toward(sting_duck, 1.0 if sting_t > 0.0 else 0.0, dt * (5.0 if sting_t > 0.0 else 0.8))
	impact = move_toward(impact, 0.0, dt * 6.0)
	for k in tracks:
		var tr: Dictionary = tracks[k]
		var want := 1.0 if k == track else 0.0
		tr.fade = move_toward(tr.fade, want, dt * tr.rate)
		var p: AudioStreamPlayer = tr.p
		set_db(p, music_db + tr.db + linear_to_db(maxf(tr.fade, 0.001)) - sting_depth * sting_duck - impact + Mix53.music_trim(k) \
			+ (2.5 * music_lift if k == track else 0.0))
		p.pitch_scale = 1.0 + (0.03 * music_lift if k == track else 0.0)
		if tr.fade <= 0.0 and p.playing and not M518.parked(p):
			tr.pos = p.get_playback_position()
			if not M518.resumes(k) or not M518.park(p): p.stop()

## a short musical stinger over the music
func sting(n: String, db := 0.0, duck_db := 9.0, duck_time := -1.0) -> void:
	var path := MUSIC_DIR + n + ".ogg"
	if not ResourceLoader.exists(path): return
	if sting_player == null:
		sting_player = AudioStreamPlayer.new(); sting_player.bus = "Music"; add_child(sting_player)
		music_players.append(sting_player)
	S340.handoff(sting_player, 0.25)   # seams340: a sting still ringing fades out, not cut dead
	sting_player.stream = load(path); sting_player.volume_db = music_db + 3.0 + db; sting_player.play()
	sting_t = duck_time if duck_time >= 0.0 else maxf(0.5, sting_player.stream.get_length() - 1.2)
	sting_depth = duck_db

# ---------- voice lines (audio/voice, text in audio/voice/script.json) ----------
signal line_started(id: String, speaker: String, text: String)
var voice_player: AudioStreamPlayer
var voice_queue: Array = []
var script_lines := {}

func _load_script() -> void:
	if not script_lines.is_empty(): return
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://audio/voice/script.json"))
	if d == null: return
	for k in d:
		if k.begins_with("_"): continue
		if d[k] is Array:
			for r in d[k]: script_lines[r[0]] = [r[1], r[2]]
		else:
			for kk in d[k]:
				var arr: Array = d[k][kk]
				for j in arr.size(): script_lines["%s_%s_%d" % [k, kk, j + 1]] = [k, arr[j]]

## Text with the [delivery tags] stripped, for subtitles.
func subtitle(id: String) -> String:
	_load_script()
	if not script_lines.has(id): return ""
	var re := RegEx.create_from_string("\\[[^\\]]*\\]\\s*")
	return re.sub(script_lines[id][1], "", true).strip_edges()

## Play a voice line now (interrupt = true) or after the current one.
func voice(id: String, interrupt := false) -> float:
	_load_script()
	id = preload("res://scripts/level/repeat271/repeat271.gd").voice_id(id, interrupt)   # repeat271: no pool line twice in 60 s ("" = unsaid)
	var path := vpath(id)
	if not has_voice(id) or (not interrupt and T302.stale(id)): return 0.0   # truth302: not a line about what is already done
	var secs := (load(path) as AudioStream).get_length()
	if not V176.line_ok(id, interrupt, secs): return 0.0   # voice176: dropped (low priority and too soon / busy, or a mission line during a fight)
	_ensure_voice()
	if P457.defer(id): return secs   # pause457: a line asked for under the pause menu waits for the resume (the held line reads as not playing)
	var g322 := S322.read_gap() if S322.on and not interrupt and not voice_player.playing else 0.0   # subs322: the line on screen is read first
	if g322 > 0.0: voice_queue.append(id); S219.queued(id); hold_voice(g322)
	elif interrupt or not voice_player.playing or S219.cut_bark(id): _voice_now(id)   # stack219: a story line cuts a bark that just began
	else: voice_queue.append(id); S219.queued(id)
	return secs

## A random line from a bark set like ("dodger", "spawn").
## (audio20) never the set's last line twice running, and the hit barks rest BARK_GAP seconds between lines: a
## story-auto boss fight on low hull had Dodger's three "low hull" lines 24 times and Vesk's "hurt" set 19 times.
const BARK_GAP := {"dodger_low": 22.0, "dodger_hurt": 10.0, "vesk_hurt": 7.0, "vesk_empty": 8.0, "vesk_overheat": 10.0,
	"dodger_fall": 6.0}
var _bark_t := {}
var _bark_last := {}
func bark(who: String, kind: String, chance := 1.0) -> void:
	if randf() > chance or (voice_player and voice_player.playing): return
	var set_ := who + "_" + kind
	var now := preload("res://scripts/level/f939/f939.gd").sec()
	if audio20 and now - float(_bark_t.get(set_, -99.0)) < float(BARK_GAP.get(set_, 0.0)): return
	_load_script()
	var ids := []
	var pre := "%s_%s_" % [who, kind]
	for k in script_lines: if k.begins_with(pre): ids.append(k)
	ids = load("res://scripts/level/l1082/l1082.gd").fit(ids)     # l1082: no talk of bots with none left
	if audio20 and ids.size() > 1: ids.erase(_bark_last.get(set_, ""))
	if ids.size() > 0:
		var id: String = preload("res://scripts/level/dodgerctx405/dodgerctx405.gd").pick(ids)   # dodgerctx405: an unheard line of the set first
		if voice(id) > 0.0: _bark_t[set_] = now; _bark_last[set_] = id

func _ensure_voice() -> void:
	if voice_player: return
	voice_player = AudioStreamPlayer.new(); voice_player.bus = "Voice"; add_child(voice_player)
	voice_player.finished.connect(func():
		if _play_hold(): return
		if not voice_queue.is_empty() and S322.on:   # subs322: the line on screen gets its reading time first
			var g := S322.read_gap()
			if g > 0.0: hold_voice(g); return
		if not voice_queue.is_empty(): _voice_now(voice_queue.pop_front()))

## Someone else has the floor on another player (Grudd's yard loudspeaker PA, level/yard/yard_life.gd): for `sec`
## seconds the voice channel counts as busy, so queued and new lines (and every "is anyone talking?" check, which
## all look at voice_player.playing) wait for it instead of talking over it. A line already playing finishes
## first, then the hold covers what is left. Interrupting lines (warnings, cutscenes) still cut in.
## `--no-voice-hold` turns it off (the PA and the cast overlap, as before).
var _hold_until := 0.0
var _hold_off := OS.get_cmdline_user_args().has("--no-voice-hold")
## (reset: the hold ends after `sec` from now, even if an earlier one ran longer)
func hold_voice(sec: float, reset := false) -> void:
	if _hold_off or sec <= 0.0: return
	var now := preload("res://scripts/level/f939/f939.gd").menu_sec()
	_hold_until = now + sec if reset else maxf(_hold_until, now + sec)
	if snd_log: print("[hold] %.1f voice held until %.1f (%d queued)" % [now, _hold_until, voice_queue.size()])
	_ensure_voice()
	if voice_player.stream_paused and P457.ON: return   # pause457: a line held under the pause menu is not cut for the hold's silence
	if not voice_player.playing or voice_player.stream is AudioStreamWAV: _play_hold()   # (re-cut to the new end)

## drop a hold (a cutscene takes the floor, or the PA it was for did not go out)
func release_hold() -> void:
	if snd_log and _hold_until > 0.0: print("[hold] %.1f released" % (preload("res://scripts/level/f939/f939.gd").menu_sec()))
	_hold_until = 0.0
	if voice_player and voice_player.playing and voice_player.stream is AudioStreamWAV: voice_player.stop()
	if voice_player and not voice_player.playing and not voice_queue.is_empty(): _voice_now(voice_queue.pop_front())

## a cast line is playing (not just a hold's silence)
func talking() -> bool:
	return voice_player != null and voice_player.playing and not (voice_player.stream is AudioStreamWAV)

## the rest of a hold as silence on the voice player (a tiny 8-bit, 4 kHz clip); false if there is none left
func _play_hold() -> bool:
	var rem := _hold_until - preload("res://scripts/level/f939/f939.gd").menu_sec()
	if rem <= 0.05: return false
	if H517.ON: H517.play(voice_player, rem); return true   # hold517: one kept clip, a new one waits for the mixer
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS; w.mix_rate = 4000
	var d := PackedByteArray(); d.resize(int(rem * 4000.0)); d.fill(0)
	w.data = d
	voice_player.stream = w; voice_player.play()
	return true

## f1038: the window is back; a line that came due while it was away starts now, unless one is still being spoken
func voice_go_on() -> void:
	await get_tree().create_timer(0.1).timeout   # (a line that was paused reads as playing again a moment after)
	if preload("res://scripts/level/focus329/focus329.gd").holding or voice_player == null or voice_player.playing or voice_queue.is_empty(): return
	_voice_now(voice_queue.pop_front())

func _voice_now(id: String) -> void:
	if P457.defer(id): return   # pause457: not under the pause menu; it starts as the menu closes
	if preload("res://scripts/level/focus329/focus329.gd").holding: voice_queue.push_front(id); return   # f1038: nor while a cutscene waits for the window
	if T302.stale(id) or B388.drop(id) or preload("res://scripts/level/dodgerctx405/dodgerctx405.gd").drop(id):   # truth302: it waited in the queue and is no longer true (bark388: or no longer fits; dodgerctx405: a Dodger line judged as it starts): on to the next
		if not voice_queue.is_empty(): _voice_now(voice_queue.pop_front())
		return
	if snd_log and voice_player.playing and voice_player.stream and not (voice_player.stream is AudioStreamWAV):
		print("[line-cut] %.1f %s at %.1f/%.1f s by %s" % [Time.get_ticks_msec() / 1000.0, voice_player.stream.resource_path.get_file(),
			voice_player.get_playback_position(), voice_player.stream.get_length(), id])
	if voice_player.playing and not (voice_player.stream is AudioStreamWAV): S340.handoff(voice_player, 0.12)   # seams340: a line cut in on fades out
	voice_player.stream = load(vpath(id)); voice_player.volume_db = V176.line_gain(id) + V282.db(id); voice_player.play()   # vo282: per-line trim
	var sp: String = script_lines.get(id, ["", ""])[0]
	line_started.emit(id, sp, subtitle(id))
