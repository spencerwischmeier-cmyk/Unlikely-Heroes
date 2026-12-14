extends Node
## musicint389: the music swells and settles with what the player is doing (`--no-musicint389`; PC only).
## music239 fixed the handoffs between themes; this is the level inside a theme. Level 1's music is one track per
## area / fight / boss (no stems), so intensity is the playing track's level (Snd.tracks[t].db), the Music low-pass
## and Snd.music_lift, all through the existing music system:
##   fight size   the fight theme follows the bots still near Vesk (FIGHT_DB): a big fight swells, one roller left
##                is lighter, and once the last bot is down the theme settles before music239's hold hands it back
##                to the area theme (a resolve tail instead of full level until the switch);
##   idle         standing still (within half a metre, no press) for IDLE_AFTER s outside a fight: the theme sinks IDLE_DB and
##                darkens over IDLE_IN s; back in IDLE_OUT s on the first move or press;
##   boss         the Crane Bot's last stand (the director's boss_last, under a quarter health) adds BOSS_DB on top
##                of the director's lift, so the last phase is clearly the peak of the fight;
##   (final waves keep the director's own lift.)
##   fight end    the zone-clear and "phew" stingers duck the music END_DUCK dB (were 9 and 5): the settled fight
##                theme resolves under them instead of dropping out for the sting's length.
## Hooks (one line each): audio_director.gd _update_combat (fight_db), _on_zone_cleared and the fight-end sting (end_duck).

static var ON := not OS.get_cmdline_user_args().has("--no-musicint389")
static var inst: Node = null
const Device := preload("res://scripts/device.gd")

## live bots near Vesk (director's 30 m) -> the fight theme's level, dB (the director's old rule: 4+ = 2.5, else 1.0)
const FIGHT_DB := [-4.0, -2.0, 0.5, 1.0, 2.5]
const END_DUCK := 3.0
const BOSS_DB := 1.5
const IDLE_AFTER := 30.0
const IDLE_DB := 6.0
const IDLE_IN := 10.0
const IDLE_OUT := 1.5
const IDLE_CUT := 4500.0

var still := 0.0
var anchor := Vector3(1e9, 0, 0)
var idle_k := 0.0
var boss_k := 0.0
var base_track := ""
var base_db := 0.0
var us_sum := 0.0
var frames := 0

static func usable() -> bool:
	return ON and not Device.phone()

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 320   # after the director (track db, Music low-pass)

func _exit_tree() -> void:
	if inst == self: inst = null

## audio_director _update_combat: the level the playing fight theme moves toward
static func fight_db(near: int, old: float) -> float:
	if inst == null or not is_instance_valid(inst) or not String(Snd.track).begins_with("combat_"): return old
	# a final wave's lift (Snd.music_lift, +2.5 dB) lets go of the fight theme once one bot or none is left
	return FIGHT_DB[clampi(near, 0, FIGHT_DB.size() - 1)] - (2.5 * Snd.music_lift if near <= 1 else 0.0)

## audio_director: how far the music ducks under the fight-end stingers (zone clear 9 dB, the "phew" 5 dB): the
## fight theme has already settled (FIGHT_DB[0]), so a smaller dip lets it resolve under the sting instead of dropping out
static func end_duck(old: float) -> float:
	if inst == null or not is_instance_valid(inst): return old
	return minf(old, END_DUCK)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e as InputEventMouseMotion).relative.length() < 2.0: return
	if e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) < 0.3: return
	if e.is_pressed() or e is InputEventMouseMotion or e is InputEventJoypadMotion: still = 0.0

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	var pl = Game.player
	var d = Snd.director
	if pl == null or not is_instance_valid(pl) or d == null: return
	var gp: Vector3 = pl.global_position
	if gp.distance_to(anchor) > 0.5: anchor = gp; still = 0.0
	else: still += dt
	var idle: bool = still >= IDLE_AFTER and not d.combat and not Game.input_locked and not get_tree().paused \
		and not String(Snd.track).begins_with("boss") and Snd.adaptive
	idle_k = move_toward(idle_k, 1.0 if idle else 0.0, dt / (IDLE_IN if idle else IDLE_OUT))
	var tr: Dictionary = Snd.tracks.get(Snd.track, {})
	if Snd.track != base_track:
		base_track = Snd.track
		base_db = float(tr.get("db", 0.0))
	var last: bool = bool(d.get("boss_last")) and String(Snd.track).begins_with("boss")
	boss_k = move_toward(boss_k, 1.0 if last else 0.0, dt * (1.0 if last else 0.5))
	if not tr.is_empty() and not d.combat:
		tr.db = base_db - IDLE_DB * idle_k + BOSS_DB * boss_k
	elif not tr.is_empty():
		base_db = float(tr.db)   # the director owns a fight theme's level
	if idle_k > 0.001:
		var lp = Snd.bus_fx("Music", "AudioEffectLowPassFilter")
		if lp: lp.cutoff_hz = minf(lp.cutoff_hz, 20500.0 * pow(IDLE_CUT / 20500.0, idle_k))
	us_sum += float(Time.get_ticks_usec() - t0); frames += 1
