extends Node
## hurt298 (`--no-hurt298` = off): knowing when Vesk is hurt. The hit logger (hurt298_log.gd) over story-auto, zone and boss fights
## found every hit already has the hurt sound, the red screen edge, the hull ring and (with a source point) the direction arrow;
## falls and the deck zap carry no point, by design. What it fixes, with what is already there (no new sounds, lines or art):
##  - GRAZES  a hit the difficulty curve scales to 0 cells (gentle38's carry) fired the full hit tells, ring pop included, with no
##            cell lost: a third of the plaza hits looked like damage that never came off the ring. Now a graze is told as one: the
##            hurt sound 6 dB down, a half-strength screen edge, no ring pop, a lighter shake and rumble.
##  - MASKED  the hurt sound plays at -2 dB; in a busy fight 3+ other sounds as loud were playing at most hits. With 3 or more, the
##            hurt sound is lifted 3 dB (the one cue that says "that was you").
##  - LOW     the first time the hull reaches the low mark, Dodger's low-hull bark (combat.gd: a 60% roll, and dropped outright
##            when any voice line is talking) is made sure of: if it didn't start, one of the same lines is queued behind the line
##            that is talking (Snd.voice queue, same 22 s rest as the bark). reduce-flash and the shake setting are untouched.
const LOW_GAP := 22.0
const Pad := preload("res://scripts/pad.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hurt298")
static var ensuring := false     # set only around the queued low-hull warning (voice176 gives it mission priority: queued, not dropped)
var _last := -1
var _low_said := -99.0
var stats := { hits = 0, grazes = 0, lifted = 0, low_queued = 0, low_runs = 0 }
var log_on := OS.get_cmdline_user_args().has("--hurt298-debug")

func _ready() -> void:
	process_priority = 250
	Game.player_hurt.connect(_on_hurt)

## the hull as it was before this frame's hits (repair cells, revives and checkpoint refills set it in several ways)
func _process(_dt: float) -> void:
	if Game.combat: _last = int(Game.combat.hull)

func _on_hurt(hull: int) -> void:
	var prev := _last if _last >= 0 else hull
	_last = hull
	stats.hits += 1
	var graze := hull >= prev and hull > 0
	# the hurt sound that just started (combat.hurt_player plays it before this signal)
	var hp: AudioStreamPlayer = null
	for p in Snd.pool:
		if p.playing and String(p.get_meta("n", "")) == "hurt" and p.get_playback_position() < 0.1: hp = p
	if hp:
		if graze: hp.volume_db -= 6.0
		else:
			var loud := 0
			var pl: Node3D = Game.player
			for p in Snd.pool: if p != hp and p.playing and p.volume_db >= hp.volume_db - 3.0: loud += 1
			for p in Snd.pool3: if p.playing and pl and p.global_position.distance_to(pl.global_position) < 12.0 and p.volume_db >= hp.volume_db - 3.0: loud += 1
			if loud >= 3: hp.volume_db += 3.0; stats.lifted += 1
	if graze:
		stats.grazes += 1
		_soften.call_deferred()
	if hull > 0 and hull <= 2 and prev > 2:
		stats.low_runs += 1
		_low_check.call_deferred()
	if log_on: print("[hurt298] hit hull %d (was %d)%s" % [hull, prev, " graze" if graze else ""])

## after the frame's tells: a graze keeps a half screen edge and no ring pop, and a lighter shake / rumble
func _soften() -> void:
	var h = Game.hud
	if h:
		if "vig_a" in h: h.vig_a = minf(float(h.vig_a), 0.38)
		if "hull_pop" in h: h.hull_pop = 0.0
	FX.shake_request *= 0.5
	Pad.rumble(0.25, 0.3, 0.12)

func _low_check() -> void:
	await get_tree().create_timer(0.15, not preload("res://scripts/level/f973/f973.gd").ON).timeout
	var now: float = preload("res://scripts/level/f973/f973.gd").sec()      # f973: the same clock as Snd.bark's rests
	var said: float = float(Snd._bark_t.get("dodger_low", -99.0))
	if now - said < LOW_GAP or now - _low_said < LOW_GAP: return     # (the bark played, or a warning did not long ago)
	Snd._load_script()
	var ids := []
	for k in Snd.script_lines: if String(k).begins_with("dodger_low_"): ids.append(k)
	if ids.is_empty(): return
	ensuring = true
	var secs := Snd.voice(ids.pick_random())
	ensuring = false
	if secs > 0.0:
		_low_said = now; Snd._bark_t["dodger_low"] = now
		stats.low_queued += 1
		if log_on: print("[hurt298] low-hull warning queued")
