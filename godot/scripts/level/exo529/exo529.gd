extends RefCounted
## exo529 (`--no-exo529` leaves it out; PC only): the ships fleeing overhead (panic/traffic.gd) each had a plain glowing
## ball stuck on the tail, 1.8 to 4.8 m across. Now evac525's engine: a bell facing back with a flame streaming from it, as
## wide as the ball was, in the same place, with the same flicker. Two draws more per ship in view.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-exo529") and preload("res://scripts/device.gd").tier() == "pc"
const E525 := preload("res://scripts/level/evac525/evac525.gd")

## `holder` is the ship (tail toward +Z), `r` the ball's radius. Returns the flame, which traffic.gd scales to flicker.
static func thruster(holder: Node3D, at: Vector3, r: float) -> MeshInstance3D:
	if E525._kept.is_empty(): E525._build()
	var k := r / 0.9
	var back := Node3D.new(); back.position = at; back.rotation.x = -PI / 2; back.scale = Vector3.ONE * k; holder.add_child(back)
	var bell := MeshInstance3D.new(); bell.mesh = E525._kept.bell; back.add_child(bell)
	var fl := MeshInstance3D.new(); fl.mesh = E525._kept.flame; fl.material_override = E525._kept.fire; fl.position.y = -0.36
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.set_instance_shader_parameter("room", 1.15 * k)
	back.add_child(fl)
	return fl
