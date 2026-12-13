extends CanvasLayer
## seams340: the black held over a level reload (lives on the root, so it outlives the old scene). Once the new
## scene's title (or play) is up and a few frames have drawn, it fades out and frees itself. Gives up after 30 s.
var _t := 0.0
var _up := 0
var _going := false
var old_main := 0                         # the scene being left: wait for a new one
var buses := {}                           # bus -> its volume before the fade (put back as the black lifts)

func _process(dt: float) -> void:
	_t += dt
	if _going: return
	var r := get_child(0) as ColorRect
	if r.color.a < 0.999: return          # (still fading in)
	var m: Node = Game.main.get_node_or_null("Menus") if Game.main and is_instance_valid(Game.main) else null
	var ready := m != null and Game.main.get_instance_id() != old_main and m.is_inside_tree() and str(m.get("state")) in ["title", ""] and Game.main.get_tree().current_scene == Game.main
	_up = _up + 1 if ready else 0
	if _up >= 3 or _t > 30.0:             # (three frames drawn under the black: the title camera and HUD settled)
		_going = true
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(r, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)
		for bus in buses:
			var i := AudioServer.get_bus_index(bus)
			if i >= 0: tw.parallel().tween_method(func(v: float): AudioServer.set_bus_volume_db(i, v), AudioServer.get_bus_volume_db(i), float(buses[bus]), 0.5)   # (from wherever the new scene left it)
		tw.tween_callback(queue_free)
