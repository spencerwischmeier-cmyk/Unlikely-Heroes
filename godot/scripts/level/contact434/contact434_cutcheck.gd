extends Node
## `--contact434-cutcheck` (dev, headless story run with cutscenes): every 0.5 s while a cutscene camera is current and
## Vesk is hidden, prints where the game's own Dodger drone is relative to that camera and whether it is drawn
## (sky429's black disc was Dodger-related; this checks whether he is ever in a cutscene's picture). Quits after 300 s.
var t := 0.0
var n := 0
func _process(dt: float) -> void:
	t += dt
	if t > 300.0: print("[cutcheck] done, %d samples" % n); get_tree().quit(); return
	if fmod(t, 0.5) > dt: return
	var cam := get_viewport().get_camera_3d()
	var pl = Game.player
	if cam == null or pl == null or pl.visible or cam.name != "CutsceneCam": return
	var dg: Node3D = Game.main.get_node_or_null("DodgerDrone") if Game.main else null
	if dg == null: return
	n += 1
	var inview := not cam.is_position_behind(dg.global_position) and get_viewport().get_visible_rect().has_point(cam.unproject_position(dg.global_position))
	print("[cutcheck] t %.1f drone drawn %s, %.1f m from the cutscene camera, in its picture %s" % [t, dg.is_visible_in_tree(), dg.global_position.distance_to(cam.global_position), inview])
