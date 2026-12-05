extends RefCounted
## audio35 (2026-12-05): sound for the features that went in with a placeholder or nothing (art/sfx_audio35.py made
## the a35_* files; ElevenLabs, mono, vorbis q5, levelled with art/loudness_audit.py to the family each plays next
## to). Every cue here has a cooldown (Snd's per-name gap, plus a few of its own) so nothing machine-guns, and loads
## lazily (Snd.stream) the first time it plays. `--no-audio35` drops the files (snd.gd) and every caller goes back
## to what it played before (silence where there was nothing).
##   foes21    rivet glint: a bright ting as the glint goes white-hot (0.15 s before the rivet; the wind-up's
##             own cock sound, audio_space.gd, still marks the start) · roller pack: a little motor rev when a
##             roller takes its turn to rush · fuse warning: a fizz-beep with the HUD's off-screen "!" chevron
##   combat24  rattle stars: a dizzy twinkle on the bot · cash-in: a bonus clink (was the blaster snap) ·
##             coil quench: a steam tss (was lance_ready) · quick draw: a holster click when the swap saved a
##             reload · swing cancel: a short cut-off swish
##   weapons25 Hive BONK!: a cartoon bonk (was silent) · Scatter SWAT!: a swat thwack (was the wrench hit) ·
##             a light drone on plating or a Patch shield: its own small tink (was the bolt's armour tink)
##   teach27   a hint card appearing: a soft card flip and chime (combat24's WRENCH, THEN BLAST card too)
##   geo23/26/edges28  boom bars and lift gates: a motor whirr and clunk going up, a clack coming down (boom bars
##             within BAR_R of Vesk; lift gates, which cycle all the time, only within LIFT_R; never in a bar's first
##             second, so a loaded level doesn't clunk) · rope rails: a creak and a post knock when Vesk runs into
##             one, or wobbles off its top
##   rails31   guard bump: an elastic field bwomm (was a soft land) · rail-top wobble: a springy rail boing and
##             scuff (was a land)
##   story30   notices: a paper rustle at the board Dodger reads · crew chatter: two crew-bot voices in gruff and
##             nervous beeps (was Dodger's own happy chirp and a clank) · their scramble off (was a roller fuse) ·
##             the Haul: the file of crews trundles (a 3D loop on the middle hauler) and their loads creak (was a
##             lift motor) · OUTBOUND pile: a strap ratchet, wrap crinkle and stamp as the beat fires
##   boss33    JUMP!: a rising slide-whistle cue (was a crane warning at Vesk's feet) · the jib jamming in the
##             deck: a crunch and shriek on top of the slam · the crane straining: a held groaning loop while the
##             jib is stuck · the gold rail pulse: a soft chime with every other ring · GRIND!: a bright shing
## Phone: 44 short mono files (~570 KB of ogg on disk), loaded only when first played; two of them loop (the
## Haul's trundle, the crane's strain) and are freed with their scene / when the jib comes free.

static var on: bool = not OS.get_cmdline_user_args().has("--no-audio35")

const BAR_R := 30.0            # boom bars (they move once, when a rail unlocks) further from Vesk than this stay quiet
const LIFT_R := 10.0           # lift gates cycle with their lift all the time: heard only when Vesk is about to board
                               # (at 30 m the yard gate's pallet clunked every 3.5 s through the whole boss fight)
static var _ms := {}            # own cooldowns: key -> last ms

static func has(n: String) -> bool:
	return on and Snd.has_sound(n)

## true at most once per `ms` for `key` (the cooldowns Snd's per-name gap can't express)
static func every(key: String, ms: int) -> bool:
	var now := Time.get_ticks_msec()
	if now - int(_ms.get(key, -100000)) < ms: return false
	_ms[key] = now
	return true

static func _near(p: Vector3, r: float) -> bool:
	var pl = Game.player
	return pl != null and is_instance_valid(pl) and (pl as Node3D).global_position.distance_to(p) < r

# ---------------------------------------------------------------- foes21
static func glint(at: Vector3) -> void:
	if has("a35_glint"): Snd.at("a35_glint", at, -1.0, 0.06, 0.15)

static func roller_turn(at: Vector3) -> void:
	if has("a35_roller_rev") and every("roller_rev", 500): Snd.at("a35_roller_rev", at, -3.0, 0.1, 0.3)

static func fuse_warn() -> void:
	if has("a35_fuse_warn") and every("fuse_warn", 1500): Snd.play("a35_fuse_warn", -3.0, 0.03, 0.5)

# ---------------------------------------------------------------- combat24
static func rattle(at: Vector3) -> void:
	if has("a35_rattle"): Snd.at("a35_rattle", at, -2.0, 0.08, 0.45)

## the rattled bot's bonus hit; false: play the old sound
static func cash(at: Vector3) -> bool:
	if not has("a35_cash"): return false
	Snd.at("a35_cash", at, -4.0, 0.08, 0.1)
	return true

static func quick_draw(saved: float) -> void:
	if saved >= 0.25 and has("a35_quick_draw"): Snd.play("a35_quick_draw", -4.0, 0.05, 0.4)

static func swing_cancel() -> void:
	if has("a35_swing_cancel"): Snd.play("a35_swing_cancel", -5.0, 0.08, 0.25)

# ---------------------------------------------------------------- weapons25
static func bonk(at: Vector3) -> void:
	if has("a35_bonk"): Snd.at("a35_bonk", at, -2.0, 0.1, 0.35)

## a light drone capped on plating / a shield: its own tink, and the target's armour tink skips this hit
static func drone_tink(t: Node, at: Vector3) -> void:
	if not has("a35_drone_tink"): return
	Snd.at("a35_drone_tink", at, -2.0, 0.12, 0.08)
	if t: t.set_meta("a35_tink_ms", Time.get_ticks_msec())

## the plating's own glance sound should stay quiet (a drone just tinked it)
static func tinked(t: Node) -> bool:
	return on and t != null and Time.get_ticks_msec() - int(t.get_meta("a35_tink_ms", -100000)) < 100

# ---------------------------------------------------------------- teach27
static func hint_card() -> void:
	if has("a35_hint_card"): Snd.play("a35_hint_card", -3.0, 0.0, 1.0)

# ---------------------------------------------------------------- geo23 / geo26 / edges28
## a boom bar or lift gate (`lift`) starting to swing up (`up`) or down
static func bar(at: Vector3, up: bool, lift := false) -> void:
	if not _near(at, LIFT_R if lift else BAR_R): return
	var n := "a35_bar_up" if up else "a35_bar_down"
	if has(n): Snd.at(n, at, -2.0 if up else 0.0, 0.05, 0.3)

## Vesk's slide contacts this physics step: a rope rail run into (player.gd _post; a few collisions at most)
static func contacts(p: CharacterBody3D) -> void:
	if not on: return
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		var o := c.get_collider() as Object
		if o == null or not o.has_meta("a35_rope"): continue
		var n := c.get_normal()
		if absf(n.y) < 0.5 and -p.velocity.dot(n) > 2.5 and every("rope", 700): rope(c.get_position())
		return

static func rope(at: Vector3) -> void:
	if has("a35_rope_creak"): Snd.at("a35_rope_creak", at, -1.0, 0.1, 0.3)

# ---------------------------------------------------------------- rails31
## false: play the old sound
static func rail_hop(body: Object, at: Vector3) -> bool:
	if body != null and body.has_meta("a35_rope") and has("a35_rope_creak"):
		rope(at); return true
	if not has("a35_rail_wobble"): return false
	Snd.play("a35_rail_wobble", -3.0, 0.08, 0.6)
	return true

static func guard_bump(at: Vector3) -> bool:
	if not has("a35_guard_bump"): return false
	if every("guard", 1000): Snd.at("a35_guard_bump", at, -3.0, 0.1, 0.3)     # (leaning on it: once a second)
	return true

# ---------------------------------------------------------------- story30
static func notice(at: Vector3) -> void:
	if has("a35_notice"): Snd.at("a35_notice", at, 0.0, 0.05, 1.0)

## crew bot `i` says a line; false: play the old sound
static func crew_beep(i: int, at: Vector3) -> bool:
	var n := "a35_crew_beep_a" if i == 0 else "a35_crew_beep_b"
	if not has(n): return false
	Snd.at(n, at, -2.0, 0.05, 0.3)
	return true

static func scramble(at: Vector3) -> bool:
	if not has("a35_scramble"): return false
	Snd.at("a35_scramble", at, 0.0, 0.05, 1.0)
	return true

static func outbound(at: Vector3) -> void:
	if has("a35_outbound"): Snd.at("a35_outbound", at, 0.0, 0.03, 2.0)

# ---------------------------------------------------------------- boss33
static func jump_cue() -> bool:
	if not has("a35_jump_cue"): return false
	Snd.play("a35_jump_cue", -1.0, 0.03, 0.5)
	return true

static func jib_jam(at: Vector3) -> void:
	if has("a35_jib_jam"): Snd.at("a35_jib_jam", at, 0.0, 0.05, 0.5)

static func grind_cue() -> void:
	if has("a35_grind_cue"): Snd.play("a35_grind_cue", -2.0, 0.02, 1.0)

static func rail_pulse(at: Vector3) -> void:
	if has("a35_rail_pulse"): Snd.at("a35_rail_pulse", at, -3.0, 0.03, 1.0)

## the crane straining while its jib is stuck: a held 3D loop on the crane (null when off; the caller frees it)
static func strain(parent: Node3D) -> AudioStreamPlayer3D:
	if not has("a35_crane_strain"): return null
	return Snd.loop3("a35_crane_strain", parent, 2.0, 10.0, 70.0)
