extends RefCounted
## cvd272: colour-blind readability of level 1's signals. `--no-cvd272` turns it off. (Findings in the header below.)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cvd272")

## crane magnet box lamp per state (crane_finale.gd MagnetPost): Look.mat key
static func lamp(state: String) -> String:
	match state:
		"ready": return "glow:#4cff6a:5"
		"fire": return "glow:#ffd23a:6"
	# cooling: green "ready" and red "cooling" both drew as a white-cored ball with only a coloured halo, and the halos
	# merge for deuteranopia/protanopia (ΔE 4 / 10). Cooling now glows low, so the lamp reads lit vs dark as well.
	return "glow:#ff3a2a:1.2" if ON else "glow:#ff3a2a:5"

## Crew Chief beacon while winding the fan (enemy_chief.gd)
static func chief_tell() -> Color:
	return Color(1, 0.12, 0.08)

## side_jobs.gd: a finished job's pad (and a lit stamp plate). Both pad states drew as the same near-white disc in the
## level's light (open GOLD x2.5 and done GREEN x2.0 emission clip): ΔE 1 even for normal vision. The done pad is now
## a dim, clearly green plate (value: spent / lit), so open vs done reads by brightness for every kind of colour vision.
static func pad_done(m: StandardMaterial3D) -> StandardMaterial3D:
	if not ON: return m
	m.albedo_color = Color(0.2, 0.55, 0.25); m.emission = Color(0.4, 1.0, 0.45); m.emission_energy_multiplier = 0.45
	return m

## cranebot.gd: the boss rail's glow while locked (red) vs open (gold, x7 / x5 reduced flashing). At x3 the locked red
## bar clipped nearly as bright as the open one (core ΔE 5-7 for every vision type); locked now glows low.
static func lock_e() -> float:
	return 0.9 if ON else 3.0
