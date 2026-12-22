extends RefCounted
## sound499 (2026-12-22; `--no-sound499` = off, PC only with sound497): the takes of a floor's step set are as loud as each other.
## vesksnd401 evened the files by plain RMS, which counts bass the ear hardly hears: one metal step rang 5.7 dB over its set and one
## sat 4.5 dB under it (gravel -1.8..+2.9). Every take over 1.2 dB off its set's A-weighted middle is brought to it (at most +3 dB, so
## a bassy take doesn't boom). Hook: sound497.file_db. Numbers: tools/sound499_trims.py. Walk check: --sound499-walk (sound498_drive.gd).
static var ON := not OS.get_cmdline_user_args().has("--no-sound499")
const TRIM := {"step_metal": 1.9, "step_metal_1": -5.7, "step_metal_2": -1.5, "step_metal_4": -1.9, "step_metal_7": 3.0,
	"step_gravel_5": 1.8, "step_gravel_6": 1.5, "step_gravel_7": 1.6, "step_gravel_8": -2.9, "step_concrete_6": -2.3,
	"step_stone_2": 1.6, "step_stone_8": 1.6}

static func file_db(c: String) -> float: return float(TRIM.get(c, 0.0)) if ON else 0.0
