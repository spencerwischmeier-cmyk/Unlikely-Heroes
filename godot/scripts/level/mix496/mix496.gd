extends RefCounted
## mix496 (H352, 2026-12-21; `--no-mix496` = off, PC and phone alike: it only lowers sounds): the mix once the 12-21 sound layers
## were all in. Trims and caps only, no new sounds. Measured with `--mix496-log` (mix496_log.gd, tools/mix496_sum.py), mix233's
## logger and duck284's taps.
##  - mix233's rules and boom368's lead-in trims know a sound by its file name. sndpcm412 (12-14) plays the most used one-shots from
##    PCM copies that have no path, so since then the explosion, combo, rail unlock, melee and sky-car horn rules did nothing: those
##    sounds were back at full level over the cast's lines. The copies carry the name in resource_name: file_of() reads it.
##  - Vesk's own blaster (6 shots a second, each with a tail) is what covers fight lines most: under a cast line it dips a little.
##  - A shot at cloth (impactfx336) plays the kite's snap, a hot file, once per bullet: 8 a second when spraying a flag or an
##    awning. One every 0.4 s now, and 4 dB lower.
##  - The Crane Bot's two new tells nearly always land while someone talks, 15 dB down with the rest of the world: they lose less
##    of their level there, and the rivets' loading is a little louder at any time.
static var ON := not OS.get_cmdline_user_args().has("--no-mix496")

## more rules for mix233, same form: { trim dB, gap s, dip dB under a cast line (below 0 = lifted there) }
const RULES := {
	"blaster": { trim = 0.0, gap = 0.0, dip = 4.0 },
	"blaster_": { trim = 0.0, gap = 0.0, dip = 4.0 },     # shots 1-3, the tail and the snap
	"dash": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"dash_whoosh": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"dash_": { trim = 0.0, gap = 0.0, dip = 3.0 },            # sound497's further takes: the rule their first file has
	"land_heavy_": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"grind_start_": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"s497_grind_start": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"hz_volt_blast": { trim = 0.0, gap = 0.0, dip = 3.0 },
	"s83_kite_flap": { trim = -4.0, gap = 0.4, dip = 0.0 },
	"s496_rivet_load": { trim = 4.0, gap = 0.0, dip = -8.0 },
	"s496_pair_tell": { trim = 0.0, gap = 0.0, dip = -8.0 },
}

## the sound file a stream was made from ("" = unknown), PCM copies included
static func file_of(s: AudioStream) -> String:
	if s == null: return ""
	if s.resource_path != "": return s.resource_path.get_file().get_basename()
	return s.resource_name.get_basename() if ON else ""
