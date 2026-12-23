extends Node
## music495: level 1's music varies instead of looping (`--no-music495`; PC only). Every panic area theme and fight theme
## is one track that repeats every 42-53 s, so a five-minute area played the same loop six times and the plaza, gardens
## and mast fights all used combat_a. No new music:
##   layers    each of those ten themes also has its rhythm (drums + bass) and melody layers (audio/music/stems, split
##             from the theme by art/music_stems495.py). The three play locked together, and the weight moves between
##             them on the bar, so the full theme is still exactly today's file.
##   area      the first pass is the full theme; after that whole 8-bar phrases drop to melody or drums (AREA_PLAN).
##             After a fight the area theme comes back as melody only and the drums return on the next phrase (SETTLE).
##             Standing idle (musicint389) also takes the drums out.
##   fight     between two waves of a story fight only the drums and bass run, and the full theme hits as the next
##             wave comes in; once the last bot is down the drums stop and the melody resolves under the clear sting.
##             Fights longer than one pass get a drum break (FIGHT_PLAN) unless it's a crowd or a final wave.
##   rotation  a fight doesn't open with the theme the last fight used: it takes the area's second one (ALT), unless
##             it is the same fight picking up again (SAME_FIGHT).
##   stay      an area theme that came in less than STAY s ago isn't swapped for the next area's yet (after a fight near an
##             area's edge the calm theme used to play for 4-6 s and go).
## Hooks (one line each): music239.gd pick (stay), snd.gd set_track (layer), audio_director.gd _music_for (theme),
## spike294.gd (files). The web build leaves the stems out (web/build.sh) and plays the plain themes.

const Device := preload("res://scripts/device.gd")
const STEMS := "res://audio/music/stems/"
const BPM := {"area_plaza": 168.0, "area_junkyard": 172.0, "area_terrace": 166.0, "area_gardens": 164.0, "area_docks": 170.0,
	"area_mast": 174.0, "area_yard": 160.0, "combat_a": 180.0, "combat_b": 182.0, "combat_c": 176.0}
const PHRASE := 8           # bars
## pass -> phrase -> F full, M melody, R rhythm; the first row plays once, the rest go round
const AREA_PLAN := ["FFFF", "MFFR", "FMFF", "RFMF"]
const FIGHT_PLAN := ["FFFF", "FFRF", "FRFF", "FFFR"]
const SETTLE_MIN := 5.0     # s of melody at least after a fight
const GAP_S := 1.0          # s without a bot near before a fight thins out
const END_GAP := 0.3        # ... and before a finished fight does (its theme only stays a second or two more)
const OPEN_S := 8.0         # s a fight opens at full, whatever the plan says
const MIX := {"F": Vector3(1, 0, 0), "M": Vector3(0, 0, 1), "R": Vector3(0, 1, 0)}
const SLEW := 2.2           # weight per s (about half a second from one mix to another)
const SLEW_IN := 9.0        # ... when a wave comes in
const ALT := {"junkyard": "combat_a", "plaza": "combat_b", "terrace": "combat_a", "gardens": "combat_b", "docks": "combat_a",
	"mast": "combat_c", "yard": "combat_a"}
const SAME_FIGHT := 20.0    # s: the fight music leaving and coming back sooner than this, in the same story zone, is the same fight

const STAY := 14.0          # s

static var ON := not OS.get_cmdline_user_args().has("--no-music495")
static var layers := {}     # track -> {s = AudioStreamSynchronized, w, mode, pass, pos, off, bar}
static var fight := ""      # this fight's theme
static var last := ""       # the last fight's
static var live := false
static var end_ms := -1000000
static var end_zone := ""   # the story zone the last fight started in
static var on_t := 1e9       # s since the playing track changed

var gap := 0.0
var near := 0
var near_t := 0.0
var us := 0
var frames := 0
var open_t := 0.0
var settle := 0.0
var was := ""

static func usable() -> bool:
	return ON and not Device.phone()

## spike294 loads these on its worker threads, so a theme's first play doesn't read files
static func files() -> Array:
	var a := []
	if usable(): for t in BPM: a.append_array([STEMS + t + "_r.ogg", STEMS + t + "_m.ogg"])
	return a

## Snd.set_track: the stream to play for track t (s = its own file, looping)
static func layer(t: String, s: AudioStream) -> AudioStream:
	if not usable() or not BPM.has(t) or not ResourceLoader.exists(STEMS + t + "_r.ogg") or not ResourceLoader.exists(STEMS + t + "_m.ogg"): return s
	var y := AudioStreamSynchronized.new()
	y.stream_count = 3
	y.set_sync_stream(0, s)
	for i in 2:
		var l: AudioStreamOggVorbis = (load(STEMS + t + ["_r.ogg", "_m.ogg"][i]) as AudioStreamOggVorbis).duplicate()
		l.loop = true; l.loop_offset = s.loop_offset
		y.set_sync_stream(i + 1, l); y.set_sync_stream_volume(i + 1, -60.0)
	layers[t] = {s = y, w = MIX.F, mode = "F", n = 0, pos = 0.0, off = float(s.loop_offset), bar = 240.0 / float(BPM[t])}
	return y

static func _zone() -> String:
	var st = Game.story
	return String(st.current_id()) if st != null and st.has_method("current_id") else ""

## audio_director._music_for, while a fight is on: the theme for it (def = the area's own)
static func theme(area: String, def: String) -> String:
	if not usable(): return def
	if live: return fight
	live = true
	var z := _zone()
	if fight == "" or z != end_zone or preload("res://scripts/level/f939/f939.gd").ms() - end_ms > SAME_FIGHT * 1000.0:
		fight = def if def != last or not ALT.has(area) else String(ALT[area])
	last = fight; end_zone = z
	return fight

## music239.pick: keep the area theme that is playing for now
static func stay() -> bool:
	return usable() and on_t < STAY

## the mix the moment wants on track t; `now` = don't wait for the phrase, the next bar will do
func _want(t: String, l: Dictionary, bar: int) -> Array:
	var d = Snd.director
	var phrase := maxi(bar, 0) / PHRASE
	if t.begins_with("combat_"):
		var waves: bool = preload("res://scripts/level/music239/music239.gd").off_hold(d) > 0.0   # more to come
		if gap > (GAP_S if waves else END_GAP): return ["R" if waves else "M", true]
		if l.mode != "F" and l.get("thin", false): return ["F", true]
		if open_t > 0.0 or Snd.music_lift > 0.05 or near >= 4: return ["F", true]
		return [_plan(FIGHT_PLAN, l.n, phrase), false]
	var m496: String = _m496().mix()   # music496: full for a skirmish, no drums under a story beat
	if m496 != "": return [m496, true]
	if settle > 0.0: return ["M", true]
	var mi = preload("res://scripts/level/musicint389/musicint389.gd").inst
	if mi != null and is_instance_valid(mi) and float(mi.idle_k) > 0.5: return ["M", true]
	return [_plan(AREA_PLAN, l.n, phrase), false]

static var _m496s: GDScript = null
static func _m496() -> GDScript:
	if _m496s == null: _m496s = load("res://scripts/level/music496/music496.gd")   # (it preloads this file)
	return _m496s

static func _plan(p: Array, n: int, phrase: int) -> String:
	var row: String = p[n if n < p.size() else 1 + (n - 1) % (p.size() - 1)]
	return row[phrase] if phrase < row.length() else "F"

## live bots within the director's 30 m, counted 10 times a second
func _count() -> int:
	var d = Snd.director
	return int(d._bots_near(Game.player.global_position)) if d != null and Game.player != null and is_instance_valid(Game.player) else 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	live = false; on_t = 1e9; fight = ""; last = ""

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_step(dt)
	us += Time.get_ticks_usec() - t0; frames += 1

func _step(dt: float) -> void:
	var d = Snd.director
	if d == null or not is_instance_valid(d): return
	if live and not d.combat: live = false; end_ms = preload("res://scripts/level/f939/f939.gd").ms()
	var t: String = Snd.track
	on_t += dt
	if t != was:
		on_t = 0.0
		if was.begins_with("combat_") and t.begins_with("area_"): settle = SETTLE_MIN
		elif t.begins_with("combat_"): settle = 0.0; gap = 0.0; open_t = OPEN_S
		was = t
	settle = maxf(settle - dt, 0.0); open_t = maxf(open_t - dt, 0.0)
	if not layers.has(t) or not Snd.tracks.has(t): return
	var p: AudioStreamPlayer = Snd.tracks[t].p
	if not p.playing: return
	near_t -= dt
	if near_t <= 0.0: near_t = 0.1; near = _count() if t.begins_with("combat_") else 0
	gap = gap + dt if t.begins_with("combat_") and near == 0 else 0.0
	var l: Dictionary = layers[t]
	var pos := p.get_playback_position()
	if pos < l.pos - 10.0: l.n += 1
	var bar := floori((pos - l.off) / l.bar)
	var new_bar: bool = bar != l.get("b", -99)
	var new_phrase: bool = floori(float(bar) / PHRASE) != floori(float(l.get("b", -99)) / PHRASE)
	var fresh: bool = float(Snd.tracks[t].fade) < 0.2     # coming in: start in the right mix, no need to wait for a bar
	l.pos = pos; l.b = bar
	var w := _want(t, l, bar)
	if w[0] != l.mode and (fresh or (new_bar and (w[1] or new_phrase))):
		l.thin = t.begins_with("combat_") and gap > END_GAP
		l.slew = SLEW_IN if w[0] == "F" and t.begins_with("combat_") else SLEW
		l.mode = w[0]
		if fresh: l.w = MIX[l.mode]; _apply(l)
	var to: Vector3 = MIX[l.mode]
	if l.w != to:
		l.w = (l.w as Vector3).move_toward(to, float(l.get("slew", SLEW)) * dt)
		_apply(l)

static func _apply(l: Dictionary) -> void:
	for i in 3: (l.s as AudioStreamSynchronized).set_sync_stream_volume(i, linear_to_db(maxf(l.w[i], 0.001)))
