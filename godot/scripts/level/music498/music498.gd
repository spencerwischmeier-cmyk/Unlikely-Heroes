extends Node
## music498: the fight music against the 12-21 sounds (`--no-music498`; PC only). Measured in the real mix the music and the effects
## sit about level in every fight, with or without the new sounds, so no theme's level is touched. The one weak spot: the Crane Bot's
## new double-slam and rivet-loading warnings are short and quiet, and from across the yard they landed under the boss themes. The
## music now steps back DIP dB while one of them plays (a few times a fight; an enemy's ordinary warnings don't move it).
## Tools: `--music498-log=<file>` (any fight run), `--music498-bench`.
const Device := preload("res://scripts/device.gd")
const TELLS := ["s496_pair_tell", "s496_rivet_load"]
const DIP := 4.0

static var ON := not OS.get_cmdline_user_args().has("--no-music498")

var last := {}

static func usable() -> bool:
	return ON and not Device.phone()

func _process(_dt: float) -> void:
	for n in TELLS:
		var at: float = Snd.last.get(n, -9.0)
		if at == last.get(n, -9.0): continue
		last[n] = at
		if Snd.sting_t > 0.0 or Snd.stream(n) == null: continue      # a sting has the music down already
		Snd.sting_t = Snd.stream(n).get_length(); Snd.sting_depth = DIP
