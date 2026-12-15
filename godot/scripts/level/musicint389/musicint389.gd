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
## Hooks (one line each): audio_director.gd _update_combat (fight_db), _on_zone_cleared and the fight-end sting (end_duck),
## the unlock and find stings (fight_sting_duck).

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
var area_track := ""      # the last area theme played (the one a fight hands back to)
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

## audio_director _update_combat: the level the playing fight theme moves toward. It rises as fast as the director
## lets it, but falls at most FALL_DBS dB/s (fix-back, beta pass 52: six kills on one tick dropped the Container Row
## theme 6.7 dB in 0.5 s together with the lift release and the end-sting duck; the end of a fight eases down)
const FALL_DBS := 0.8
const FLOOR_UNDER := 1.0
static var _fd := NAN
static var _fd_us := 0
static func fight_db(near: int, old: float) -> float:
	if inst == null or not is_instance_valid(inst) or not String(Snd.track).begins_with("combat_"): _fd = NAN; return old
	# a final wave's lift (Snd.music_lift, +2.5 dB) lets go of the fight theme once one bot or none is left
	var want: float = FIGHT_DB[clampi(near, 0, FIGHT_DB.size() - 1)] - (2.5 * Snd.music_lift if near <= 1 else 0.0)
	# (fix-back: the settled fight theme never sits under the area theme it hands back to, less FLOOR_UNDER dB: the
	# mast fight settled to -17 dB and the area theme then came in at -10.5)
	var at := String((inst as Node).get("area_track"))
	if near == 0 and Snd.tracks.has(at):
		var M53 := preload("res://scripts/mix53.gd")
		want = maxf(want, float(Snd.tracks[at].db) + M53.music_trim(at) - M53.music_trim(Snd.track) - 2.5 * Snd.music_lift - FLOOR_UNDER)
	var now := Time.get_ticks_usec()
	var dt := clampf(float(now - _fd_us) / 1e6, 0.0, 0.1)
	_fd_us = now
	# the fall waits while a fight-end sting ducks the music: the two never stack into one sudden drop
	if not is_nan(_fd) and want < _fd and Snd.sting_t > 0.0: return _fd
	_fd = want if is_nan(_fd) or want >= _fd else move_toward(_fd, want, FALL_DBS * dt)
	return _fd

## audio_director: how far the music ducks under the fight-end stingers (zone clear 9 dB, the "phew" 5 dB): the
## fight theme has already settled (FIGHT_DB[0]), so a smaller dip lets it resolve under the sting instead of dropping out
static func end_duck(old: float) -> float:
	if inst == null or not is_instance_valid(inst): return old
	return minf(old, END_DUCK)

## audio_director: the unlock sting and the find sting (9 dB duck each) land on a fight's clear too (the mast's lift and its
## five sprockets): under a fight theme they duck like the other fight-end stings (fix-back, beta pass 52: the mast fight
## dropped 9 dB on its clear)
static func fight_sting_duck(old: float) -> float:
	if inst == null or not is_instance_valid(inst) or not String(Snd.track).begins_with("combat_"): return old
	return minf(old, END_DUCK)

## Snd._impact: big hits push the music down up to 4-6 dB at once. At a fight's end (one bot or none left near, or a
## fight-end sting ducking) the final kill's blast lands on top of the clear sting's duck: under a fight theme it dips at
## most END_IMPACT dB there, so the two never add up to one sudden drop (fix-back, beta pass 56: the plaza fight's end
## fell 6.8 dB in 0.5 s, a 4 dB blast plus the 3 dB sting duck; Container Row's last kill had no blast)
const END_IMPACT := 1.5
static func impact_cap(depth: float) -> float:
	if inst == null or not is_instance_valid(inst) or not String(Snd.track).begins_with("combat_"): return depth
	if Snd.sting_t > 0.0 or (Snd.director != null and not bool(Snd.director.combat)): return minf(depth, END_IMPACT)
	# (the blast comes on the kill's own tick, before the director counts again: count the live bots near now)
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return depth
	var pp: Vector3 = (pl as Node3D).global_position
	var n := 0
	for b in (inst as Node).get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead"): continue
		var d: Vector3 = (b as Node3D).global_position - pp
		if absf(d.y) < 14.0 and Vector2(d.x, d.z).length() < 30.0:
			n += 1
			if n > 1: return depth
	return minf(depth, END_IMPACT)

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
	# (fix-back, beta pass 52: a fight theme playing with no bot near, the mast fight's hornets overhead, is still a
	# fight: it calmed to -16 dB and then rose when the fight ended)
	var idle: bool = still >= IDLE_AFTER and not d.combat and not Game.input_locked and not get_tree().paused \
		and not String(Snd.track).begins_with("boss") and not String(Snd.track).begins_with("combat_") and Snd.adaptive
	idle_k = move_toward(idle_k, 1.0 if idle else 0.0, dt / (IDLE_IN if idle else IDLE_OUT))
	var tr: Dictionary = Snd.tracks.get(Snd.track, {})
	if String(Snd.track).begins_with("area_"): area_track = Snd.track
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
