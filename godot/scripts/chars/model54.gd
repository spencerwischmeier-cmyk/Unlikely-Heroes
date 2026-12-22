class_name Model54
## model54: phone-budget versions of the Meshy bots and citizens (godot/models/m54/, built by art/meshy/build_model54.py).
## Roller, Plated Roller, Work Crew rollers and Hornet are about 8.5-9k triangles (were 14-15k); the four crowd
## species about 5.2k (were 8.3k). Same textures, same node names (ball, cap, wing_L/R, the rig and its clips), same
## sizes, so hitboxes, tells and timing are untouched. `--no-model54` falls back to the original models.
static var off: bool = OS.get_cmdline_user_args().has("--no-model54") or preload("res://scripts/level/close499/close499.gd").ON   # close499: the PC draws the full bodies (the light ones crack along their seams)

## The model path to load for `path`: the m54 copy when there is one, otherwise `path` itself.
static func path(p: String) -> String:
	if off: return p
	var q := "res://models/m54/" + p.get_file()
	return q if ResourceLoader.exists(q) else p
