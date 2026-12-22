extends RefCounted
## a11y500 (2026-12-22, `--no-a11y500` = off): a citizen's words get a subtitle wherever they can be made out.
## Citizens (crowd.gd, life77, liberation.gd) and shopkeepers (vend227) were captioned within a flat 12 m of Vesk. Their voices
## carry further than that: at 13-20 m a line is only 1-7 dB quieter than at 12, so in a fight, where people run, whole
## sentences went by with no text. Now each voice is captioned down to the level at which the evacuation PA (panic.gd) stops being
## captioned, 60 m from its speaker. Who may take the box is still subs322's: a citizen's line never covers the cast.
## Second gap: the citizens' whoas and cheers (panic_<who>_whoa_ / _cheer_, 20 worded lines, art/voice_crowd_react.py) had no text at all,
## so crowd_audio, life77 and liberation played them bare. The one-breath gasps and the _6 screams stay sounds, as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a11y500")
const OLD := 12.0
const FLOOR_DB := -16.3      # panic.gd's PA at its 60 m
static var stats := { near = 0, far = 0, quiet = 0 }      # captioned within OLD, captioned past it, too quiet

## how loud Godot plays `p` at `d` metres: the inverse distance model and the fade to max_distance. `db` = its volume without vo282's trim
## (that only evens the recordings out)
static func level(p: AudioStreamPlayer3D, d: float, db: float) -> float:
	var k := 1.0 - d / p.max_distance if p.max_distance > 0.0 else 1.0
	return -80.0 if k <= 0.0 else minf(db - linear_to_db(maxf(d, 0.01) / p.unit_size), p.max_db) + linear_to_db(k)

static func heard(p: AudioStreamPlayer3D, d: float, db: float) -> bool:
	var ok := d < OLD or (ON and level(p, d, db) >= FLOOR_DB)
	stats["quiet" if not ok else ("near" if d < OLD else "far")] += 1
	return ok

## what the recordings say (art/voice_crowd_react.py)
const TEXT := {
	"panic_frog_whoa_1": "Whoaaa!", "panic_frog_whoa_2": "Did you see that?!", "panic_frog_cheer_1": "Yeah! Get 'em!", "panic_frog_cheer_2": "Woo-hoo!", "panic_frog_cheer_3": "Ha! Scrap 'em all!",
	"panic_bird_whoa_1": "Ooooh!", "panic_bird_whoa_2": "My word!", "panic_bird_cheer_1": "Bravo! Bravo!", "panic_bird_cheer_2": "Oh, splendid!", "panic_bird_cheer_3": "Hooray!",
	"panic_mole_whoa_1": "Whoa there!", "panic_mole_whoa_2": "Would you look at that!", "panic_mole_cheer_1": "Hooray for the mechanic!", "panic_mole_cheer_2": "Ha ha! Yes!", "panic_mole_cheer_3": "That's the stuff!",
	"panic_goat_whoa_1": "Whoa, dude!", "panic_goat_whoa_2": "Sick moves!", "panic_goat_cheer_1": "Woooo! Yeah!", "panic_goat_cheer_2": "Best! Vacation! Ever!", "panic_goat_cheer_3": "Encore! Encore!",
}
const WHO := {"frog": "dockhand", "bird": "traveler", "mole": "shopkeeper", "goat": "tourist"}

## a citizen line's words: script.json's (`have`), else the whoas' and cheers'
static func words(id: String, have := "") -> String:
	return have if have != "" or not ON else str(TEXT.get(id, ""))

## crowd_audio._react: `p` has just started saying `id` at `db` (before its trim)
static func react(p: AudioStreamPlayer3D, id: String, db: float) -> void:
	var pl: Node3D = Game.player
	if not ON or not TEXT.has(id) or pl == null or not is_instance_valid(pl): return
	if heard(p, pl.global_position.distance_to(p.global_position), db): Snd.line_started.emit(id, WHO[id.get_slice("_", 1)], TEXT[id])
