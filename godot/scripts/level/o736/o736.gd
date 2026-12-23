extends RefCounted
## o736 (2026-12-23, PC): level machinery and dressing that kept moving with nobody looking sleeps while it is out of the
## picture, and is brought to where it would have been the moment it can be seen again. `--no-o736` = as before.
##   const Rest736 := preload("res://scripts/level/o736/rest736.gd")
##   var _rest := Rest736.new(self, step, nodes, grow)      then `_rest.run(dt)` in place of `step(dt)`
## A sleeping group's step isn't called; its time is saved up and handed over in one go on waking. So a step may only pose
## things from the owner's clock, turn them by dt or ease them: nothing the player can hear, touch or miss (sounds, colliders,
## pickups and story timers stay outside it). A group whose nodes hold a collider or a sound never sleeps.
## Asleep means: the group's whole box (with its reach of motion, and its sun shadow down to the ground) is outside the
## picture, and Vesk is NEAR metres or more from it. The look runs late, after the camera has moved, so a group that comes
## into the picture is posed in that same frame.
## In view but 90 m or more away, a group moves every other call.
## `--o736-check` looks at every sleeping group's own meshes each frame and counts any that are in the picture;
## `--o736-log` prints groups as they are measured and how long each slept.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o736") and not Device.phone()
static var CHECK: bool = OS.get_cmdline_user_args().has("--o736-check")
static var LOG: bool = CHECK or OS.get_cmdline_user_args().has("--o736-log")

static var late: Node        # late736.gd
static var checks := 0
static var misses := 0

## a mesh a sleeping owner poses (birds377 adds its own wing beat to some of them): true while it can be left alone
static func still(n: Node3D) -> bool:
	if not ON or not n.has_meta(&"o736"): return false
	var r: RefCounted = (n.get_meta(&"o736") as WeakRef).get_ref()
	return r != null and r.asleep
