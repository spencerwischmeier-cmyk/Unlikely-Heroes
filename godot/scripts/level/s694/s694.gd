extends RefCounted
## s694 (2026-12-22, `--no-s694` turns it off): a rail with nothing left to ride doesn't catch Vesk off the floor. Running
## past the very tip of a line the way it runs out, he was put on it for one tick and thrown off its end at 12 m/s: by the
## crate at the foot of the Gardens Express, (-17.5, 0, 18.5), a run at the crate's side sent him 8 m sideways across the
## plaza once stuck497's gap filler there nudged him into the rail's reach. Rides from the tip up the line, and any catch in
## the air, are as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-s694")
const LEFT := 0.5      # m of line still ahead

## player.gd _catch_rail: `along` is his speed along the line at `off`
static func tail(p: CharacterBody3D, r: Dictionary, off: float, along: float) -> bool:
	if not ON or not p.grounded: return false
	return (float(r.length) - off if along > 0.0 else off) < LEFT
