extends RefCounted
## mix491 (H291): the relay-click rate (health487 issue 6). `--no-mix491` turns it off.
## ridefeel391's "about to leave" tell clicks at a held ride every time it is about to go, wherever it is. The mast
## lift and the two yard pallets cycle all level long, so about half of the level's mast_relay_click starts played
## 100-240 m from the camera, past the World pool's 90 m reach: unheard, but each took a pool player and one of
## fix65's two copies of the name (snd.gd _cap), so it could cut a click close by, and mix233 counted 373 of 393 as
## "the same sample again within 4 s". heard() keeps the tell to rides within TELL_M of the camera; a ride you can
## hear still clicks once each time it is about to leave, as meant.
## The calm-bed jumps of the same issue were measured, not changed: see /mnt/project-files/manager/mix491/report.md
## (almost all are the voice duck, one-shots and camera moves; the bed's own steps are 2 a story run).

static var ON := not OS.get_cmdline_user_args().has("--no-mix491")
const TELL_M := 60.0

## ridefeel391's ride tell: worth a click only within earshot of the camera
static func heard(pos: Vector3) -> bool:
	if not ON: return true
	var tree := Engine.get_main_loop() as SceneTree
	var cam: Camera3D = tree.root.get_viewport().get_camera_3d() if tree else null
	var ear: Vector3 = cam.global_position if cam else (Game.player.global_position if Game.player else pos)
	return ear.distance_to(pos) < TELL_M
