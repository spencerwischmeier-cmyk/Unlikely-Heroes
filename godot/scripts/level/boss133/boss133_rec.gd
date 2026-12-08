extends Node
## boss133 recorder (dev tool): frames of the Crane Bot fight, see areas/zzzzzzzzzzzzzzzz_boss133.gd.
var prefix := ""
var every := 0.7
var _acc := 0.0
var _n := 0
var _last_state := ""
var _boss: Node = null
func _process(dt: float) -> void:
	if _boss == null or not is_instance_valid(_boss):
		for b in get_tree().get_nodes_in_group("targets"):
			var sc: Script = b.get_script()
			if sc and sc.resource_path.ends_with("cranebot.gd"): _boss = b
		return
	if _boss.get("state") == "off": return
	_acc += dt
	var st := str(_boss.get("state"))
	if _acc >= every or (st != _last_state):
		_acc = 0.0
		var tag := st if st != _last_state else st
		_last_state = st
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%03d_%s_hp%d.png" % [prefix, _n, tag, int(_boss.get("hp"))])
		_n += 1
