extends Node3D
## fix87: the Lookout's north rope gate (zz_fix87.gd). Down (flush with the deck) while the lift is docked at the lookout,
## up while it is away. Sleeps while Vesk is far off.
var _lift: Node3D
var _t := 0.0

func _process(dt: float) -> void:
	var g := get_node_or_null("/root/Game")
	if g == null or not is_instance_valid(g.player) or g.player.global_position.distance_to(Vector3(0, 0, 176.0)) > 40.0: return
	if _lift == null:
		_t += dt
		if _t < 0.5: return
		_t = 0.0
		var L: Node = get_parent()
		for m in L.movers: if m.id == "junk_lookout": _lift = m.body
		if _lift == null: return
	var docked: bool = _lift.global_position.z + 2.25 > 174.8      # its south end within about a metre of the lookout
	position.y = move_toward(position.y, -1.4 if docked else 0.0, 5.0 * dt)
