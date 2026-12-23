extends RefCounted
## l765 (`--no-l765` = off, PC only): Dodger's jet flames stay short over a fight. A burst (a kick, a new face, a hard turn) made them up to four
## times as long as at rest, and in fights he flies close to the lens, so one could stand over a quarter of the picture's height, across bots and
## warnings his body was kept off (dodge464, dodger497). In a fight a flame now stands at most TALL of the picture's height; it still
## flickers, brightens and swings as before, and away from fights (and in cutscenes) nothing changes. Loggers: l765_log.gd.
const TALL := 0.06               # share of the picture's height
const LEAST := 0.4               # never shorter than this (jet power; about 1 at rest)
const LEN := 0.19                # g649's outer flame at power 1, metres in his own size
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l765") and preload("res://scripts/device.gd").tier() == "pc"

## the longest a flame may be (jet power) from where the lens is now; k: how much of a fight it is (0..1)
static func longest(drone: Node3D, k: float) -> float:
	if not ON or k <= 0.0 or Game.cam == null or Game.cam.get("camera") == null: return 99.0
	var cam: Camera3D = Game.cam.camera
	var z := -(cam.global_transform.affine_inverse() * drone.global_position).z
	if z <= 0.1: return 99.0
	var cap := maxf(LEAST, TALL * 2.0 * z * tan(deg_to_rad(cam.fov) * 0.5) / (LEN * drone.scale.y))
	return lerpf(4.0, cap, k)            # (4: about the longest a burst makes them)
